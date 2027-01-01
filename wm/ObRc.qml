pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Openbox's rc.xml (what obconf edits too), through scripts/marwatu-obrc.py. Reading gives the settings pages everything in one go;
// every change is one command of that script: it keeps comments and layout, keeps one copy of the original as rc.xml.marwatu-bak,
// writes the file in one step and runs `openbox --reconfigure`, so a change is live as soon as it is saved.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/marwatu-obrc.py")
    readonly property string path: Config.openboxRc

    // ------------------------------------------------------------------ what is in the file
    property bool loaded: false
    property bool missing: false              // no rc.xml of your own and no system one to start from
    property string error: ""
    property var data: ({})

    readonly property var theme: data.theme || ({ name: "", titleLayout: "", keepBorder: "", animateIconify: "", fonts: ({}) })
    readonly property var desktops: data.desktops || ({ number: "4", firstdesk: "1", popupTime: "875", names: [] })
    readonly property var focus: data.focus || ({})
    readonly property var placement: data.placement || ({})
    readonly property var margins: data.margins || ({})
    readonly property var keybinds: data.keybinds || []
    readonly property var rules: data.rules || []
    readonly property var themes: data.themes || []
    readonly property string obconf: data.obconf || ""
    readonly property bool hasOwnFile: !!data.exists

    function opt(section, key, def) {
        const s = data[section];
        return s && s[key] !== undefined && s[key] !== "" ? s[key] : def;
    }
    function flag(section, key, def) { return opt(section, key, def ? "yes" : "no") === "yes"; }

    // ------------------------------------------------------------------ reading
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
                root.data = o;
            }
        }
    }
    Component.onCompleted: refresh()

    // ------------------------------------------------------------------ changing
    property bool busy: false
    property bool failed: false
    property string message: ""
    property var queue: []
    function clearMessage() { message = ""; failed = false; }

    // args: the script's arguments after the file name, e.g. ["setopt", "desktops/number", "6"]
    function run(args) {
        queue = queue.concat([args]);
        next();
    }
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

    function setOpt(path, value)   { run(["setopt", path, value]); }
    function setFont(place, name, size, weight, slant) { run(["font", place, name, size, weight, slant]); }
    function setNames(list)        { run(["names"].concat(list)); }
    function addKey(key, cmd)      { run(["addkey", key, cmd]); }
    function setKey(n, key)        { run(["setkey", n, key]); }
    function offKey(n)             { run(["offkey", n]); }
    function onKey(n)              { run(["onkey", n]); }
    function delKey(n)             { run(["delkey", n]); }
    // the shortcuts of openbox/shell-shortcuts.json whose keys are still free (launcher, volume, screenshot, desktops ...)
    function addDefaults()         { run(["adddefaults", Quickshell.shellPath("openbox/shell-shortcuts.json")]); }
    function addRule(spec)         { run(["addrule", JSON.stringify(spec)]); }
    function delRule(n)            { run(["delrule", n]); }
    function reconfigure()         { Openbox.reconfigure(); }
    function restart()             { Openbox.restart(); }
    function editFile()            { Quickshell.execDetached(["xdg-open", path]); }

    // desktops: rc.xml is only read at start-up, so the running Openbox is told as well
    function applyDesktops(n, names) {
        setOpt("desktops/number", n);
        setNames(names);
        Openbox.setDesktops(n);
        Openbox.setNames(names);
    }
    function openObconf() { Quickshell.execDetached([obconf !== "" ? obconf : "obconf"]); }
}
