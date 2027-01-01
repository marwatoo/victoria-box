pragma Singleton
import QtQuick
import Quickshell
import "../core"

// The open windows, for the window list of the panel and the browser remote. One list shape:
//   { id, appId, instance, title, activated, mon, desktop (0-based, -1 = every desktop), hidden (minimised), urgent }
// They come from Openbox.qml (EWMH). Activating a window switches to its desktop and restores it when it is minimised.
Singleton {
    readonly property var list: Openbox.list

    function activate(w)   { if (w) Openbox.activate(w.id); }
    // the panel's window list: with Settings.taskFollow, go to the window's desktop before focusing it
    function activateFromBar(w) { if (w) { if (Settings.taskFollow) Openbox.follow(w.id); else Openbox.activate(w.id); } }
    function iconify(w)    { if (w) Openbox.iconify(w.id); }
    function closeAll(ws)  { if (ws) Openbox.close(ws.map(w => w.id)); }
    function close(w)      { if (w) Openbox.close([w.id]); }
    function refresh()     { }          // the list follows the X server by itself
}
