pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Openbox's root menu (menu.xml, the menu a right click on the desktop opens), through scripts/marwatu-obmenu.py.
//   entries: [{ path, type: item | separator | menu | pipe | ref, label, command, depth }]   (a flat list, submenus follow their menu)
// Same rules as ObRc: comments and layout stay, a copy of the original is kept as menu.xml.marwatu-bak, Openbox reads it again.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/marwatu-obmenu.py")
    readonly property string path: Config.openboxMenu

    property bool loaded: false
    property bool missing: false
    property string error: ""
    property var entries: []
    property bool exists: true

    function refresh() { if (!reader.running) reader.running = true; }
    Process {
        id: reader
        command: ["python3", root.script, root.path, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                let o = null;
                try { o = JSON.parse(text); } catch (e) { }
                root.loaded = true;
                if (!o || !o.ok) { root.missing = true; root.error = o ? (o.error || "") : "python3 is missing"; return; }
                root.missing = false;
                root.error = "";
                root.exists = o.exists;
                root.entries = o.entries;
            }
        }
    }
    Component.onCompleted: refresh()

    property bool busy: false
    property bool failed: false
    property string message: ""
    property var queue: []
    function clearMessage() { message = ""; failed = false; }

    function run(args) { queue = queue.concat([args]); next(); }
    function next() {
        if (busy || queue.length === 0) return;
        const a = queue[0];
        queue = queue.slice(1);
        busy = true;
        writer.command = ["python3", root.script, root.path].concat(a.map(String));
        writer.running = true;
    }
    Process {
        id: writer
        stdout: StdioCollector {
            onStreamFinished: {
                let o = null;
                try { o = JSON.parse(text); } catch (e) { }
                root.failed = !o || !o.ok;
                root.message = root.failed ? (o ? o.error : "The change could not be made") : "";
            }
        }
        onExited: { root.busy = false; root.refresh(); root.next(); }
    }

    // parent: "-" = the root menu, or the path of a submenu
    function addItem(parent, label, cmd) { run(["additem", parent === "" ? "-" : parent, label, cmd]); }
    function addSeparator(parent)        { run(["addsep", parent === "" ? "-" : parent]); }
    function addMenu(parent, label)      { run(["addmenu", parent === "" ? "-" : parent, label]); }
    function setItem(path, label, cmd)   { run(cmd === undefined ? ["set", path, label] : ["set", path, label, cmd]); }
    function move(path, dir)             { run(["move", path, dir]); }
    function remove(path)                { run(["del", path]); }
    function editFile()                  { Quickshell.execDetached(["xdg-open", path]); }

    // the path of the menu an entry sits in ("" = the root menu)
    function parentOf(p) { const i = p.lastIndexOf("/"); return i < 0 ? "" : p.slice(0, i); }
}
