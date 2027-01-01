pragma Singleton
import QtQuick
import Quickshell

// The session Victoria-Box runs in: an X11 session with Openbox. Everything else (Wm.qml, the services, the lock screen)
// asks here instead of guessing, so the few things that depend on it stay in one place.
//
//   window manager : Openbox   (wm/Openbox.qml: EWMH over X11 through scripts/marwatu-ob.py; rc.xml / menu.xml / autostart / themes)
//   compositor     : picom     (optional, Settings > Compositor)
//   clipboard      : xclip, screenshots: flameshot / scrot, lock: the built-in client-side lock (scripts/marwatu-xlock.py)
Singleton {
    readonly property string platform: String(Qt.platform.pluginName || "")
    readonly property string wm: "openbox"
    readonly property bool x11: true
}
