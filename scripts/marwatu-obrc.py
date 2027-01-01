#!/usr/bin/env python3
"""marwatu-obrc.py - reads and edits Openbox's rc.xml (what obconf edits too). python3 standard library only.

    marwatu-obrc.py <rc.xml> get                              everything the settings pages need, as JSON
    marwatu-obrc.py <rc.xml> setopt <section/key> <value>     one plain option: theme/name, desktops/number, focus/followMouse ...
    marwatu-obrc.py <rc.xml> font <place> <name> <size> <weight> <slant>      ActiveWindow, InactiveWindow, MenuHeader, MenuItem ...
    marwatu-obrc.py <rc.xml> names <name> <name> ...          desktop names (no names = Openbox's own "desktop 1" ...)
    marwatu-obrc.py <rc.xml> addkey <key> <command ...>       a new shortcut that starts a program
    marwatu-obrc.py <rc.xml> setkey <n> <key>                 the keys of shortcut n (its actions stay as they are)
    marwatu-obrc.py <rc.xml> offkey <n> | onkey <n> | delkey <n>
    marwatu-obrc.py <rc.xml> adddefaults <list.json>          add the shortcuts of that list (openbox/shell-shortcuts.json) whose keys are still free
    marwatu-obrc.py <rc.xml> addrule <json>                   {"match": {"class": "Firefox"}, "props": {"desktop": "2", "decor": "no"}, "size": {...}, "position": {...}}
    marwatu-obrc.py <rc.xml> delrule <n>
    marwatu-obrc.py <rc.xml> themes                           the Openbox themes that are installed (what obconf lists)
    marwatu-obrc.py <rc.xml> reconfigure                      openbox --reconfigure

Every change keeps comments and layout, keeps one copy of the original as rc.xml.marwatu-bak, writes the file in one step and asks
Openbox to read it again. Shortcuts are switched off by renaming <keybind> to <marwatu-off-keybind>, which Openbox ignores.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET

NS = 'http://openbox.org/3.4/rc'
OFF_TAG = 'marwatu-off-keybind'
SYSTEM_RC = ['/etc/xdg/openbox/rc.xml', '/usr/local/etc/xdg/openbox/rc.xml', '/usr/share/openbox/rc.xml']

YES_NO = ('yes', 'no')
OPTIONS = {          # path -> validator (a tuple of allowed words, or "int" / "int:lo:hi" / "str" / "layout")
    'theme/name': 'theme', 'theme/titleLayout': 'layout', 'theme/keepBorder': YES_NO, 'theme/animateIconify': YES_NO,
    'desktops/number': 'int:1:36', 'desktops/firstdesk': 'int:1:36', 'desktops/popupTime': 'int:0:60000',
    'focus/focusNew': YES_NO, 'focus/followMouse': YES_NO, 'focus/focusLast': YES_NO, 'focus/underMouse': YES_NO,
    'focus/raiseOnFocus': YES_NO, 'focus/focusDelay': 'int:0:10000',
    'placement/policy': ('Smart', 'UnderMouse'), 'placement/center': YES_NO, 'placement/monitor': 'str',
    'margins/top': 'int:0:2000', 'margins/bottom': 'int:0:2000', 'margins/left': 'int:0:2000', 'margins/right': 'int:0:2000',
    'resistance/strength': 'int:0:500', 'resistance/screen_edge_strength': 'int:0:500',
    'mouse/doubleClickTime': 'int:50:2000', 'mouse/dragThreshold': 'int:0:100',
}
FONT_PLACES = ('ActiveWindow', 'InactiveWindow', 'MenuHeader', 'MenuItem', 'ActiveOnScreenDisplay', 'InactiveOnScreenDisplay')
RULE_MATCH = ('name', 'class', 'groupname', 'groupclass', 'role', 'title', 'type')
RULE_PROPS = ('decor', 'shade', 'iconic', 'focus', 'desktop', 'layer', 'maximized', 'fullscreen', 'skip_pager', 'skip_taskbar')
RULE_WORDS = {
    'decor': YES_NO, 'shade': YES_NO, 'iconic': YES_NO, 'focus': YES_NO, 'fullscreen': YES_NO, 'skip_pager': YES_NO,
    'skip_taskbar': YES_NO, 'layer': ('above', 'normal', 'below'), 'maximized': ('yes', 'no', 'horizontal', 'vertical'),
}


def out(obj):
    print(json.dumps(obj, ensure_ascii=False))
    return 0 if obj.get('ok') else 1


class Fail(Exception):
    pass


# ------------------------------------------------------------------ the file
class Rc:
    ROOT = 'openbox_config'
    NS = NS
    SYSTEM = SYSTEM_RC

    def __init__(self, path):
        self.path = os.path.expanduser(path)
        self.exists = os.path.exists(self.path)
        self.source = self.path
        if not self.exists:                              # nothing of your own yet: start from the system rc.xml
            for p in self.SYSTEM:
                if os.path.exists(p):
                    self.source = p
                    break
        if not os.path.exists(self.source):
            raise Fail('rc.xml not found (looked for ' + self.path + ' and the system copy)')
        with open(self.source, encoding='utf-8') as f:
            self.text = f.read()
        m = re.search(r'<' + self.ROOT + r'\b', self.text)
        self.head = self.text[:m.start()] if m else '<?xml version="1.0" encoding="UTF-8"?>\n\n'
        self.has_xi = bool(re.search(r'<' + self.ROOT + r'[^>]*xmlns:xi=', self.text))
        parser = ET.XMLParser(target=ET.TreeBuilder(insert_comments=True))
        try:
            self.root = ET.fromstring(self.text, parser=parser)
        except ET.ParseError as e:
            raise Fail(os.path.basename(self.source) + ' is not valid XML: ' + str(e))
        self.ns = '{' + NS + '}' if self.root.tag.startswith('{') else ''
        if self.root.tag.startswith('{'):
            self.ns = self.root.tag[:self.root.tag.index('}') + 1]

    # ---- tree helpers
    def t(self, name):
        return self.ns + name

    def child(self, parent, name, create=False):
        for c in parent:
            if c.tag == self.t(name):
                return c
        if not create:
            return None
        e = ET.Element(self.t(name))
        self.add(parent, e)
        return e

    def kids(self, parent, name):
        return [c for c in parent if c.tag == self.t(name)]

    def depth(self, el):
        d, stack = 0, [(self.root, 0)]
        while stack:
            n, k = stack.pop()
            if n is el:
                return k
            stack.extend((c, k + 1) for c in n if isinstance(c.tag, str))
        return 0

    def add(self, parent, el, before=None):
        """append el to parent (or put it before `before`), keeping the layout tidy.
        rc.xml puts its top-level sections at column 0, so a child of the section <desktops> sits at 2 spaces ..."""
        pd = self.depth(parent)
        inner = '\n' + '  ' * pd                       # where a child of `parent` starts
        outer = '\n' + '  ' * (pd - 1) if pd > 0 else '\n'      # where `parent`'s closing tag starts
        ET.indent(el, space='  ', level=pd)
        kids = list(parent)
        if before is not None:
            el.tail = inner
            parent.insert(kids.index(before), el)
            return
        if not kids:
            parent.text = inner
            el.tail = outer
        else:
            last = kids[-1]
            el.tail = last.tail if last.tail and last.tail.strip() == '' else outer
            last.tail = inner
        parent.append(el)

    def remove(self, parent, el):
        kids = list(parent)
        i = kids.index(el)
        if i == len(kids) - 1 and i > 0:
            kids[i - 1].tail = el.tail
        elif i == 0 and len(kids) == 1:
            parent.text = el.tail
        parent.remove(el)

    def leaf(self, parent, name, value):
        e = self.child(parent, name, True)
        e.text = value
        return e

    # ---- saving
    def render(self):
        ET.register_namespace('', self.NS)
        ET.register_namespace('xi', 'http://www.w3.org/2001/XInclude')
        body = ET.tostring(self.root, encoding='unicode')
        m = re.search(r'<' + self.ROOT + r'\b[^>]*>', self.text)
        if m:                                           # the root tag exactly as it was (attribute order, line breaks)
            body = re.sub(r'<' + self.ROOT + r'\b[^>]*>', lambda _: m.group(0), body, count=1)
        # ElementTree writes <a /> where Openbox's own file has <a/>: put that back, but never inside a comment
        parts = re.split(r'(<!--.*?-->)', body, flags=re.S)
        body = ''.join(p if p.startswith('<!--') else re.sub(r'(?<=[\w"\']) />', '/>', p) for p in parts)
        return self.head + body + '\n'

    def save(self):
        new = self.render()
        ET.fromstring(new)                              # never write something Openbox cannot read
        if new == self.text and self.exists:
            return False
        os.makedirs(os.path.dirname(self.path) or '.', exist_ok=True)
        if self.exists and not os.path.exists(self.path + '.marwatu-bak'):
            shutil.copy2(self.path, self.path + '.marwatu-bak')
        tmp = self.path + '.tmp'
        with open(tmp, 'w', encoding='utf-8') as f:
            f.write(new)
        os.replace(tmp, self.path)
        self.exists = True
        reconfigure()
        return True


def reconfigure():
    try:
        subprocess.run(['openbox', '--reconfigure'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=8)
    except (OSError, subprocess.SubprocessError):
        pass


# ------------------------------------------------------------------ reading
def text_of(e, default=''):
    return (e.text or '').strip() if e is not None else default


def keybinds(rc):
    kb = rc.child(rc.root, 'keyboard')
    out_list = []
    if kb is None:
        return out_list
    n = 0
    for c in kb:
        if c.tag not in (rc.t('keybind'), rc.t(OFF_TAG)):
            continue
        acts = []
        for a in rc.kids(c, 'action'):
            d = {'name': a.get('name', '')}
            cmd = rc.child(a, 'command')
            if cmd is None:
                cmd = rc.child(a, 'execute')
            if cmd is not None:
                d['command'] = text_of(cmd)
            args = {}
            for x in a:
                if isinstance(x.tag, str) and x is not cmd and len(x) == 0 and (x.text or '').strip():
                    args[x.tag.replace(rc.ns, '')] = x.text.strip()
            if args:
                d['args'] = args
            acts.append(d)
        out_list.append({'n': n, 'key': c.get('key', ''), 'off': c.tag == rc.t(OFF_TAG), 'actions': acts})
        n += 1
    return out_list


def rules(rc):
    ap = rc.child(rc.root, 'applications')
    res = []
    if ap is None:
        return res
    for n, a in enumerate(rc.kids(ap, 'application')):
        props = {}
        for x in a:
            if not isinstance(x.tag, str):
                continue
            k = x.tag.replace(rc.ns, '')
            if k == 'position':
                props['position'] = {'force': x.get('force', 'no'),
                                     'x': text_of(rc.child(x, 'x')), 'y': text_of(rc.child(x, 'y')),
                                     'monitor': text_of(rc.child(x, 'monitor'))}
            elif k == 'size':
                props['size'] = {'width': text_of(rc.child(x, 'width')), 'height': text_of(rc.child(x, 'height'))}
            elif len(x) == 0:
                props[k] = text_of(x)
        res.append({'n': n, 'match': {k: a.get(k) for k in RULE_MATCH if a.get(k) is not None}, 'props': props})
    return res


def theme_info(rc):
    th = rc.child(rc.root, 'theme')
    info = {'name': '', 'titleLayout': '', 'keepBorder': '', 'animateIconify': '', 'fonts': {}}
    if th is None:
        return info
    for k in ('name', 'titleLayout', 'keepBorder', 'animateIconify'):
        info[k] = text_of(rc.child(th, k))
    for f in rc.kids(th, 'font'):
        info['fonts'][f.get('place', 'ActiveWindow')] = {k: text_of(rc.child(f, k)) for k in ('name', 'size', 'weight', 'slant')}
    return info


def themes():
    home = os.path.expanduser('~')
    data_home = os.environ.get('XDG_DATA_HOME') or os.path.join(home, '.local', 'share')
    data_dirs = (os.environ.get('XDG_DATA_DIRS') or '/usr/local/share:/usr/share').split(':')
    dirs = [(os.path.join(home, '.themes'), True), (os.path.join(data_home, 'themes'), True)]
    dirs += [(os.path.join(d, 'themes'), False) for d in data_dirs if d]
    found = {}
    for d, user in dirs:
        try:
            names = sorted(os.listdir(d))
        except OSError:
            continue
        for n in names:
            if os.path.isfile(os.path.join(d, n, 'openbox-3', 'themerc')) and n not in found:
                found[n] = {'name': n, 'dir': os.path.join(d, n), 'user': user}
    return sorted(found.values(), key=lambda t: t['name'].lower())


def get(rc):
    def leaf(section, key, default=''):
        s = rc.child(rc.root, section)
        return text_of(rc.child(s, key), default) if s is not None else default
    dn = rc.child(rc.root, 'desktops')
    names = [text_of(x) for x in rc.kids(rc.child(dn, 'names'), 'name')] if dn is not None and rc.child(dn, 'names') is not None else []
    return {
        'ok': True, 'path': rc.path, 'exists': rc.exists, 'source': rc.source,
        'theme': theme_info(rc),
        'desktops': {'number': leaf('desktops', 'number', '4'), 'firstdesk': leaf('desktops', 'firstdesk', '1'),
                     'popupTime': leaf('desktops', 'popupTime', '875'), 'names': names},
        'focus': {k: leaf('focus', k) for k in ('focusNew', 'followMouse', 'focusLast', 'underMouse', 'focusDelay', 'raiseOnFocus')},
        'placement': {k: leaf('placement', k) for k in ('policy', 'center', 'monitor')},
        'margins': {k: leaf('margins', k, '0') for k in ('top', 'bottom', 'left', 'right')},
        'keybinds': keybinds(rc), 'rules': rules(rc), 'themes': themes(),
        'obconf': shutil.which('obconf') or shutil.which('obconf-qt') or '',
    }


# ------------------------------------------------------------------ changing
def check(value, rule):
    value = str(value).strip()
    if isinstance(rule, tuple):
        if value not in rule:
            raise Fail('"' + value + '" is not one of: ' + ', '.join(rule))
    elif rule.startswith('int'):
        parts = rule.split(':')
        lo, hi = (int(parts[1]), int(parts[2])) if len(parts) == 3 else (-2 ** 31, 2 ** 31 - 1)
        if not re.fullmatch(r'-?\d+', value) or not lo <= int(value) <= hi:
            raise Fail('"' + value + '" is not a number from ' + str(lo) + ' to ' + str(hi))
    elif rule == 'layout':
        if not re.fullmatch(r'[NDSLIMC]{1,7}', value) or len(set(value)) != len(value):
            raise Fail('title layout: letters from NDSLIMC, each at most once')
    elif rule == 'theme':
        if not re.fullmatch(r'[^/<>&"\\\x00]+', value):
            raise Fail('not a theme name')
    return value


def setopt(rc, path, value):
    if path not in OPTIONS:
        raise Fail('unknown option ' + path)
    value = check(value, OPTIONS[path])
    section, key = path.split('/')
    rc.leaf(rc.child(rc.root, section, True), key, value)


def setfont(rc, place, name, size, weight, slant):
    if place not in FONT_PLACES:
        raise Fail('unknown font place ' + place)
    if not re.fullmatch(r'[^<>&"\\\x00]+', name):
        raise Fail('not a font name')
    if not re.fullmatch(r'\d{1,2}(\.\d)?', size):
        raise Fail('font size: a number such as 10')
    if weight not in ('normal', 'bold') or slant not in ('normal', 'italic'):
        raise Fail('weight: normal or bold, slant: normal or italic')
    th = rc.child(rc.root, 'theme', True)
    f = next((x for x in rc.kids(th, 'font') if x.get('place') == place), None)
    if f is None:
        f = ET.Element(rc.t('font'))
        f.set('place', place)
        rc.add(th, f)
    for k, v in (('name', name), ('size', size), ('weight', weight), ('slant', slant)):
        rc.leaf(f, k, v)


def setnames(rc, names):
    dn = rc.child(rc.root, 'desktops', True)
    nm = rc.child(dn, 'names', True)
    for x in list(nm):
        rc.remove(nm, x)
    nm.text = None
    for n in names:
        if not re.fullmatch(r'[^\x00]{1,64}', n):
            raise Fail('not a desktop name')
        e = ET.Element(rc.t('name'))
        e.text = n
        rc.add(nm, e)


KEY_TOKEN = r'(?:[SCAWMH]-)*[A-Za-z0-9_]+'
KEY_RE = re.compile('^' + KEY_TOKEN + '(?: ' + KEY_TOKEN + ')*$')           # W-t   C-A-Delete   XF86AudioMute   C-x C-s (chain)


def kb_nodes(rc):
    kb = rc.child(rc.root, 'keyboard', True)
    return kb, [c for c in kb if c.tag in (rc.t('keybind'), rc.t(OFF_TAG))]


def addkey(rc, key, command):
    if not KEY_RE.match(key):
        raise Fail('"' + key + '" is not an Openbox key (for example W-t, C-A-Delete, XF86AudioMute)')
    if not command.strip():
        raise Fail('no command')
    kb, _ = kb_nodes(rc)
    k = ET.Element(rc.t('keybind'))
    k.set('key', key)
    a = ET.SubElement(k, rc.t('action'))
    a.set('name', 'Execute')
    ET.SubElement(a, rc.t('command')).text = command.strip()
    rc.add(kb, k)


def keynorm(k):
    m = re.match(r'^((?:[SCAWMH]-)*)(.+)$', k.strip())
    mods = ''.join(sorted(m.group(1).replace('-', ''))) if m else ''
    return mods + '-' + (m.group(2).lower() if m else k.lower())


def adddefaults(rc, path):
    with open(path, encoding='utf-8') as f:
        items = json.load(f)
    kb, nodes = kb_nodes(rc)
    used = {keynorm(n.get('key', '')) for n in nodes if n.tag == rc.t('keybind')}
    added, skipped = [], []
    for it in items:
        key = it['key']
        if not KEY_RE.match(key):
            continue
        if keynorm(key) in used:
            skipped.append(key)
            continue
        k = ET.Element(rc.t('keybind'))
        k.set('key', key)
        for a in it['actions']:
            e = ET.SubElement(k, rc.t('action'))
            e.set('name', a['name'])
            if a.get('command'):
                ET.SubElement(e, rc.t('command')).text = a['command']
            for ak, av in (a.get('args') or {}).items():
                ET.SubElement(e, rc.t(ak)).text = str(av)
        rc.add(kb, k)
        used.add(keynorm(key))
        added.append(key)
    return added, skipped


def nth(nodes, n):
    if not 0 <= n < len(nodes):
        raise Fail('no such shortcut')
    return nodes[n]


def setkey(rc, n, key):
    if not KEY_RE.match(key):
        raise Fail('"' + key + '" is not an Openbox key (for example W-t, C-A-Delete, XF86AudioMute)')
    _, nodes = kb_nodes(rc)
    nth(nodes, n).set('key', key)


def offkey(rc, n, off):
    _, nodes = kb_nodes(rc)
    nth(nodes, n).tag = rc.t(OFF_TAG) if off else rc.t('keybind')


def delkey(rc, n):
    kb, nodes = kb_nodes(rc)
    rc.remove(kb, nth(nodes, n))


def addrule(rc, spec):
    match = {k: str(v).strip() for k, v in (spec.get('match') or {}).items() if k in RULE_MATCH and str(v).strip() != ''}
    if not match:
        raise Fail('a rule needs at least a class, name, role, title or type to match')
    for k, v in match.items():
        if re.search(r'["<>&]', v):
            raise Fail('no quotes, < > or & in the match text')
    ap = rc.child(rc.root, 'applications', True)
    app = ET.Element(rc.t('application'))
    for k in RULE_MATCH:
        if k in match:
            app.set(k, match[k])
    props = spec.get('props') or {}
    for k in RULE_PROPS:
        v = str(props.get(k, '')).strip()
        if v == '' or v == 'default':
            continue
        if k == 'desktop':
            if v != 'all' and not (v.isdigit() and 1 <= int(v) <= 36):
                raise Fail('desktop: a number or all')
        elif v not in RULE_WORDS[k]:
            raise Fail(k + ': ' + ', '.join(RULE_WORDS[k]))
        ET.SubElement(app, rc.t(k)).text = v
    pos = spec.get('position') or {}
    if str(pos.get('x', '')).strip() != '' and str(pos.get('y', '')).strip() != '':
        p = ET.SubElement(app, rc.t('position'))
        p.set('force', 'yes' if pos.get('force') else 'no')
        for k in ('x', 'y'):
            v = str(pos[k]).strip()
            if not re.fullmatch(r'-?\d+|center', v):
                raise Fail('position: a number or center')
            ET.SubElement(p, rc.t(k)).text = v
    size = spec.get('size') or {}
    if str(size.get('width', '')).strip() != '' or str(size.get('height', '')).strip() != '':
        s = ET.SubElement(app, rc.t('size'))
        for k in ('width', 'height'):
            v = str(size.get(k, '')).strip() or 'default'
            if not re.fullmatch(r'\d+%?|\d+/\d+|default', v):
                raise Fail('size: pixels, a percentage such as 80% or a fraction')
            ET.SubElement(s, rc.t(k)).text = v
    if len(app) == 0:
        raise Fail('a rule needs at least one thing to do')
    rc.add(ap, app)


def delrule(rc, n):
    ap = rc.child(rc.root, 'applications')
    apps = rc.kids(ap, 'application') if ap is not None else []
    rc.remove(ap, nth(apps, n))


# ------------------------------------------------------------------ main
def main(a):
    if len(a) < 3:
        print(__doc__)
        return 2
    path, cmd, args = a[1], a[2], a[3:]
    try:
        if cmd == 'themes':
            return out({'ok': True, 'themes': themes()})
        if cmd == 'reconfigure':
            reconfigure()
            return out({'ok': True})
        rc = Rc(path)
        if cmd == 'get':
            return out(get(rc))
        if cmd == 'setopt' and len(args) == 2:
            setopt(rc, args[0], args[1])
        elif cmd == 'font' and len(args) == 5:
            setfont(rc, *args)
        elif cmd == 'names':
            setnames(rc, args)
        elif cmd == 'addkey' and len(args) >= 2:
            addkey(rc, args[0], ' '.join(args[1:]))
        elif cmd == 'setkey' and len(args) == 2:
            setkey(rc, int(args[0]), args[1])
        elif cmd in ('offkey', 'onkey') and len(args) == 1:
            offkey(rc, int(args[0]), cmd == 'offkey')
        elif cmd == 'delkey' and len(args) == 1:
            delkey(rc, int(args[0]))
        elif cmd == 'adddefaults' and len(args) == 1:
            added, skipped = adddefaults(rc, args[0])
            return out({'ok': True, 'changed': rc.save(), 'added': added, 'skipped': skipped})
        elif cmd == 'addrule' and len(args) == 1:
            addrule(rc, json.loads(args[0]))
        elif cmd == 'delrule' and len(args) == 1:
            delrule(rc, int(args[0]))
        else:
            print(__doc__)
            return 2
        return out({'ok': True, 'changed': rc.save()})
    except Fail as e:
        return out({'ok': False, 'error': str(e)})
    except (OSError, ValueError, ET.ParseError) as e:
        return out({'ok': False, 'error': str(e)})


if __name__ == '__main__':
    sys.exit(main(sys.argv))
