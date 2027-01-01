#!/usr/bin/env python3
"""marwatu-ob.py - talks to Openbox (any EWMH window manager) through X11. python3 + libX11 only, no xdotool / wmctrl / xprop.

  Reading
    marwatu-ob.py watch                   one JSON line now, then one more whenever desktops, windows, titles or the focus change
    marwatu-ob.py get                     the same snapshot, once
  Doing
    marwatu-ob.py view <n>                go to desktop n (1 = first)
    marwatu-ob.py moveto <n> [<id>]       send the window <id> (default: the focused one) to desktop n; n = all : on every desktop
    marwatu-ob.py activate <id>           bring a window forward (switches desktop, restores a minimised window)
    marwatu-ob.py follow <id>              go to the window's desktop, then bring it forward
    marwatu-ob.py iconify <id>            minimise
    marwatu-ob.py close <id> [<id> ...]   ask windows to close (_NET_CLOSE_WINDOW: Openbox asks "kill it?" when one does not answer)
    marwatu-ob.py closeactive             close the focused window
    marwatu-ob.py maximize <id>           toggle maximised
    marwatu-ob.py showdesktop [on|off]    show the desktop (default: toggle)
    marwatu-ob.py desktops <n>            set the number of desktops now (rc.xml <desktops><number> is only read at start-up)
    marwatu-ob.py names <a> <b> ...       set the desktop names now (no argument = back to Openbox's own)
    marwatu-ob.py wm                      name of the running window manager (prints nothing when there is none)

Window ids are decimal or 0x... numbers. Snapshot:
  { ok, wm, desktops, current, names[], active, showing,
    windows: [{ id, appId, instance, title, desktop (-1 = all), hidden, urgent, fullscreen, maximized, shaded, x, y, w, h }] }
Only windows a task list should show are listed (no panels, desktops, menus, tooltips, skip-taskbar windows, nothing of Quickshell itself).
"""
import ctypes
import ctypes.util
import json
import select
import sys
import time

# ------------------------------------------------------------------ Xlib
PropertyNotify = 28
ClientMessage = 33
PropertyChangeMask = 1 << 22
SubstructureNotifyMask = 1 << 19
SubstructureRedirectMask = 1 << 20
ANY_TYPE = 0
XA_WINDOW = 33
XA_CARDINAL = 6
PropModeReplace = 0
ALL_DESKTOPS = 0xFFFFFFFF


class XPropertyEvent(ctypes.Structure):
    _fields_ = [('type', ctypes.c_int), ('serial', ctypes.c_ulong), ('send_event', ctypes.c_int),
                ('display', ctypes.c_void_p), ('window', ctypes.c_ulong), ('atom', ctypes.c_ulong),
                ('time', ctypes.c_ulong), ('state', ctypes.c_int)]


class XClientMessageEvent(ctypes.Structure):
    _fields_ = [('type', ctypes.c_int), ('serial', ctypes.c_ulong), ('send_event', ctypes.c_int),
                ('display', ctypes.c_void_p), ('window', ctypes.c_ulong), ('message_type', ctypes.c_ulong),
                ('format', ctypes.c_int), ('data', ctypes.c_long * 5)]


class XEvent(ctypes.Union):
    _fields_ = [('type', ctypes.c_int), ('xproperty', XPropertyEvent), ('xclient', XClientMessageEvent),
                ('pad', ctypes.c_long * 24)]


ERROR_HANDLER = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)


def _ignore_x_errors(display, event):      # a window that closes while it is being read is normal, not an error
    return 0


_handler = ERROR_HANDLER(_ignore_x_errors)


class X:
    def __init__(self):
        lib = ctypes.util.find_library('X11') or 'libX11.so.6'
        x = self.x = ctypes.CDLL(lib)
        c_ulong, c_int, c_void_p, POINTER = ctypes.c_ulong, ctypes.c_int, ctypes.c_void_p, ctypes.POINTER
        x.XOpenDisplay.restype = c_void_p
        x.XOpenDisplay.argtypes = [ctypes.c_char_p]
        x.XCloseDisplay.argtypes = [c_void_p]
        x.XDefaultRootWindow.restype = c_ulong
        x.XDefaultRootWindow.argtypes = [c_void_p]
        x.XInternAtom.restype = c_ulong
        x.XInternAtom.argtypes = [c_void_p, ctypes.c_char_p, c_int]
        x.XGetWindowProperty.restype = c_int
        x.XGetWindowProperty.argtypes = [c_void_p, c_ulong, c_ulong, ctypes.c_long, ctypes.c_long, c_int, c_ulong,
                                         POINTER(c_ulong), POINTER(c_int), POINTER(c_ulong), POINTER(c_ulong),
                                         POINTER(POINTER(ctypes.c_ubyte))]
        x.XChangeProperty.argtypes = [c_void_p, c_ulong, c_ulong, c_ulong, c_int, c_int, ctypes.c_char_p, c_int]
        x.XDeleteProperty.argtypes = [c_void_p, c_ulong, c_ulong]
        x.XFree.argtypes = [c_void_p]
        x.XSelectInput.argtypes = [c_void_p, c_ulong, ctypes.c_long]
        x.XPending.restype = c_int
        x.XPending.argtypes = [c_void_p]
        x.XNextEvent.argtypes = [c_void_p, POINTER(XEvent)]
        x.XConnectionNumber.restype = c_int
        x.XConnectionNumber.argtypes = [c_void_p]
        x.XSendEvent.restype = c_int
        x.XSendEvent.argtypes = [c_void_p, c_ulong, c_int, ctypes.c_long, POINTER(XEvent)]
        x.XFlush.argtypes = [c_void_p]
        x.XSync.argtypes = [c_void_p, c_int]
        x.XSetErrorHandler.argtypes = [ERROR_HANDLER]
        x.XTranslateCoordinates.restype = c_int
        x.XTranslateCoordinates.argtypes = [c_void_p, c_ulong, c_ulong, c_int, c_int, POINTER(c_int), POINTER(c_int),
                                            POINTER(c_ulong)]
        x.XGetGeometry.restype = c_int
        x.XGetGeometry.argtypes = [c_void_p, c_ulong, POINTER(c_ulong), POINTER(c_int), POINTER(c_int),
                                   POINTER(ctypes.c_uint), POINTER(ctypes.c_uint), POINTER(ctypes.c_uint),
                                   POINTER(ctypes.c_uint)]
        x.XSetErrorHandler(_handler)
        self.dpy = x.XOpenDisplay(None)
        if not self.dpy:
            raise SystemExit('cannot open the X display')
        self.root = x.XDefaultRootWindow(self.dpy)
        self._atoms = {}

    def atom(self, name):
        a = self._atoms.get(name)
        if a is None:
            a = self._atoms[name] = self.x.XInternAtom(self.dpy, name.encode(), 0)
        return a

    def prop(self, win, name, req_type=ANY_TYPE, length=4096):
        """-> bytes (format 8), list of ints (format 16 / 32) or None"""
        at, fmt, n, after = ctypes.c_ulong(), ctypes.c_int(), ctypes.c_ulong(), ctypes.c_ulong()
        data = ctypes.POINTER(ctypes.c_ubyte)()
        st = self.x.XGetWindowProperty(self.dpy, win, self.atom(name), 0, length, 0, req_type,
                                       ctypes.byref(at), ctypes.byref(fmt), ctypes.byref(n), ctypes.byref(after),
                                       ctypes.byref(data))
        if st != 0 or not data or at.value == 0:
            return None
        try:
            if fmt.value == 8:
                return ctypes.string_at(data, n.value)
            if fmt.value == 16:
                arr = ctypes.cast(data, ctypes.POINTER(ctypes.c_ushort))
            else:
                arr = ctypes.cast(data, ctypes.POINTER(ctypes.c_ulong))     # Xlib hands 32-bit items over as C longs
            return [int(arr[i]) & 0xFFFFFFFF for i in range(n.value)]   # a 32-bit item: drop the sign extension
        finally:
            self.x.XFree(data)

    def card(self, win, name, default=None):
        v = self.prop(win, name, XA_CARDINAL, 1)
        return v[0] if isinstance(v, list) and v else default

    def text(self, win, name):
        v = self.prop(win, name)
        if not isinstance(v, bytes):
            return ''
        return v.decode('utf-8', 'replace')

    def message(self, win, name, data, mask=SubstructureRedirectMask | SubstructureNotifyMask):
        ev = XEvent()
        ev.xclient.type = ClientMessage
        ev.xclient.window = win
        ev.xclient.message_type = self.atom(name)
        ev.xclient.format = 32
        for i in range(5):
            ev.xclient.data[i] = data[i] if i < len(data) else 0
        self.x.XSendEvent(self.dpy, self.root, 0, mask, ctypes.byref(ev))

    def geometry(self, win):
        root, bx, by = ctypes.c_ulong(), ctypes.c_int(), ctypes.c_int()
        w, h, bw, depth = ctypes.c_uint(), ctypes.c_uint(), ctypes.c_uint(), ctypes.c_uint()
        if not self.x.XGetGeometry(self.dpy, win, ctypes.byref(root), ctypes.byref(bx), ctypes.byref(by),
                                   ctypes.byref(w), ctypes.byref(h), ctypes.byref(bw), ctypes.byref(depth)):
            return 0, 0, 0, 0
        rx, ry, child = ctypes.c_int(), ctypes.c_int(), ctypes.c_ulong()
        self.x.XTranslateCoordinates(self.dpy, win, self.root, 0, 0, ctypes.byref(rx), ctypes.byref(ry),
                                     ctypes.byref(child))
        return rx.value, ry.value, w.value, h.value

    def flush(self):
        self.x.XSync(self.dpy, 0)


# ------------------------------------------------------------------ the snapshot
OWN_CLASSES = ('quickshell', 'org.quickshell')           # Quickshell windows: Victoria-Box's own, never a task
HIDE_TYPES = ('DOCK', 'DESKTOP', 'SPLASH', 'MENU', 'DROPDOWN_MENU', 'POPUP_MENU', 'TOOLTIP', 'NOTIFICATION', 'COMBO',
              'DND', 'TOOLBAR')


def wm_name(x):
    w = x.prop(x.root, '_NET_SUPPORTING_WM_CHECK', XA_WINDOW, 1)
    if not isinstance(w, list) or not w:
        return ''
    return x.text(w[0], '_NET_WM_NAME')


class Snapshot:
    def __init__(self, x):
        self.x = x
        self.watched = set()
        self.hide_atoms = {x.atom('_NET_WM_WINDOW_TYPE_' + t) for t in HIDE_TYPES}
        self.state_names = ('HIDDEN', 'DEMANDS_ATTENTION', 'SKIP_TASKBAR', 'FULLSCREEN', 'MAXIMIZED_VERT',
                            'MAXIMIZED_HORZ', 'SHADED')
        self.state_atoms = {x.atom('_NET_WM_STATE_' + s): s for s in self.state_names}
        self.root_atoms = {x.atom(n) for n in ('_NET_CLIENT_LIST', '_NET_ACTIVE_WINDOW', '_NET_CURRENT_DESKTOP',
                                               '_NET_NUMBER_OF_DESKTOPS', '_NET_DESKTOP_NAMES',
                                               '_NET_SHOWING_DESKTOP')}
        self.client_atoms = {x.atom(n) for n in ('_NET_WM_NAME', 'WM_NAME', '_NET_WM_DESKTOP', '_NET_WM_STATE',
                                                 'WM_HINTS', 'WM_CLASS', '_NET_WM_WINDOW_TYPE')}

    def interesting(self, window, atom):
        return atom in (self.root_atoms if window == self.x.root else self.client_atoms)

    def window(self, w, active):
        x = self.x
        types = x.prop(w, '_NET_WM_WINDOW_TYPE', 4, 16)
        if isinstance(types, list) and any(t in self.hide_atoms for t in types):     # a window that says it is also a panel / menu is one
            return None
        states = x.prop(w, '_NET_WM_STATE', 4, 32)
        flags = {self.state_atoms[a] for a in states if a in self.state_atoms} if isinstance(states, list) else set()
        if 'SKIP_TASKBAR' in flags:
            return None
        cls = x.prop(w, 'WM_CLASS')
        parts = cls.split(b'\0') if isinstance(cls, bytes) else []
        instance = parts[0].decode('utf-8', 'replace') if parts else ''
        app = parts[1].decode('utf-8', 'replace') if len(parts) > 1 else instance
        if app.lower() in OWN_CLASSES or instance.lower() in OWN_CLASSES:             # the shell's own panels, popups, OSD, lock screen
            return None
        title = x.text(w, '_NET_WM_NAME')
        if title == '':
            raw = x.prop(w, 'WM_NAME')
            title = raw.decode('utf-8', 'replace') if isinstance(raw, bytes) else ''
        desk = x.card(w, '_NET_WM_DESKTOP', 0)
        gx, gy, gw, gh = x.geometry(w)
        return {
            'id': str(w), 'appId': app, 'instance': instance, 'title': title,
            'desktop': -1 if desk == ALL_DESKTOPS else desk,
            'hidden': 'HIDDEN' in flags, 'urgent': 'DEMANDS_ATTENTION' in flags,
            'fullscreen': 'FULLSCREEN' in flags,
            'maximized': 'MAXIMIZED_VERT' in flags and 'MAXIMIZED_HORZ' in flags,
            'shaded': 'SHADED' in flags, 'activated': w == active,
            'x': gx, 'y': gy, 'w': gw, 'h': gh,
        }

    def take(self):
        x = self.x
        n = x.card(x.root, '_NET_NUMBER_OF_DESKTOPS', 1)
        cur = x.card(x.root, '_NET_CURRENT_DESKTOP', 0)
        raw = x.prop(x.root, '_NET_DESKTOP_NAMES')
        names = [s.decode('utf-8', 'replace') for s in raw.split(b'\0') if s != b''] if isinstance(raw, bytes) else []
        act = x.prop(x.root, '_NET_ACTIVE_WINDOW', XA_WINDOW, 1)
        active = act[0] if isinstance(act, list) and act else 0
        lst = x.prop(x.root, '_NET_CLIENT_LIST', XA_WINDOW, 4096)
        clients = lst if isinstance(lst, list) else []
        for w in clients:
            if w not in self.watched:
                x.x.XSelectInput(x.dpy, w, PropertyChangeMask)
                self.watched.add(w)
        self.watched &= set(clients)
        wins = []
        for w in clients:
            d = self.window(w, active)
            if d is not None:
                wins.append(d)
        show = x.card(x.root, '_NET_SHOWING_DESKTOP', 0)
        return {'ok': True, 'wm': wm_name(x), 'desktops': n, 'current': cur, 'names': names,
                'active': str(active) if active else '', 'showing': bool(show), 'windows': wins}


def emit(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False, separators=(',', ':')) + '\n')
    sys.stdout.flush()


def watch(x):
    snap = Snapshot(x)
    x.x.XSelectInput(x.dpy, x.root, PropertyChangeMask)
    last = None
    fd = x.x.XConnectionNumber(x.dpy)
    ev = XEvent()
    dirty = True
    while True:
        if dirty:
            time.sleep(0.03)                                    # let a burst of changes settle
            while x.x.XPending(x.dpy):
                x.x.XNextEvent(x.dpy, ctypes.byref(ev))
            cur = snap.take()
            line = json.dumps(cur, sort_keys=True)
            if line != last:
                last = line
                emit(cur)
            dirty = False
        ready, _, _ = select.select([fd], [], [], 10.0)         # the timeout is a safety net for a missed event
        if not ready:
            dirty = True
            continue
        while x.x.XPending(x.dpy):
            x.x.XNextEvent(x.dpy, ctypes.byref(ev))
            if ev.type == PropertyNotify and snap.interesting(ev.xproperty.window, ev.xproperty.atom):
                dirty = True


# ------------------------------------------------------------------ actions
def num(s):
    return int(s, 0)


def focused(x):
    v = x.prop(x.root, '_NET_ACTIVE_WINDOW', XA_WINDOW, 1)
    return v[0] if isinstance(v, list) and v else 0


def main(a):
    if len(a) < 2:
        print(__doc__)
        return 2
    cmd, args = a[1], a[2:]
    x = X()
    if cmd == 'watch':
        watch(x)
        return 0
    if cmd == 'get':
        emit(Snapshot(x).take())
        return 0
    if cmd == 'wm':
        print(wm_name(x))
        return 0
    if cmd == 'view' and args:
        x.message(x.root, '_NET_CURRENT_DESKTOP', [max(0, num(args[0]) - 1), 0])
    elif cmd == 'moveto' and args:
        win = num(args[1]) if len(args) > 1 else focused(x)
        d = ALL_DESKTOPS if args[0] == 'all' else max(0, num(args[0]) - 1)
        if win:
            x.message(win, '_NET_WM_DESKTOP', [d, 2])
    elif cmd == 'activate' and args:
        x.message(num(args[0]), '_NET_ACTIVE_WINDOW', [2, 0, 0])
    elif cmd == 'follow' and args:
        win = num(args[0])
        d = x.card(win, '_NET_WM_DESKTOP', ALL_DESKTOPS)
        if d != ALL_DESKTOPS and d != x.card(x.root, '_NET_CURRENT_DESKTOP', 0):
            x.message(x.root, '_NET_CURRENT_DESKTOP', [d, 0])
            x.flush()
            time.sleep(0.05)          # let Openbox show the desktop before the focus request
        x.message(win, '_NET_ACTIVE_WINDOW', [2, 0, 0])
    elif cmd == 'iconify' and args:
        x.message(num(args[0]), 'WM_CHANGE_STATE', [3])
    elif cmd == 'close' and args:
        for w in args:
            x.message(num(w), '_NET_CLOSE_WINDOW', [0, 2])
    elif cmd == 'closeactive':
        w = focused(x)
        if w:
            x.message(w, '_NET_CLOSE_WINDOW', [0, 2])
    elif cmd == 'maximize' and args:
        w = num(args[0])
        x.message(w, '_NET_WM_STATE', [2, x.atom('_NET_WM_STATE_MAXIMIZED_HORZ'), x.atom('_NET_WM_STATE_MAXIMIZED_VERT'), 2])
    elif cmd == 'showdesktop':
        v = 1 if (args and args[0] == 'on') else 0 if (args and args[0] == 'off') else \
            (0 if x.card(x.root, '_NET_SHOWING_DESKTOP', 0) else 1)
        x.message(x.root, '_NET_SHOWING_DESKTOP', [v])
    elif cmd == 'desktops' and args:
        x.message(x.root, '_NET_NUMBER_OF_DESKTOPS', [max(1, min(36, num(args[0])))])
    elif cmd == 'names':
        if args:
            data = ('\0'.join(args) + '\0').encode('utf-8')
            x.x.XChangeProperty(x.dpy, x.root, x.atom('_NET_DESKTOP_NAMES'), x.atom('UTF8_STRING'), 8,
                                PropModeReplace, data, len(data))
        else:
            x.x.XDeleteProperty(x.dpy, x.root, x.atom('_NET_DESKTOP_NAMES'))
    else:
        print(__doc__)
        return 2
    x.flush()
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
