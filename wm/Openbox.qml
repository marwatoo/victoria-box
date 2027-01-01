pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Openbox, through the EWMH properties it publishes on the X server (scripts/marwatu-ob.py: python3 + libX11, nothing else).
// There is no "openbox-msg": desktops, windows and the focus are read from the root window, and the actions are the standard
// EWMH client messages, which Openbox answers (switch desktop, send a window to a desktop, focus, minimise, close).
//
// What the bar and the settings pages read (through Wm.outputs):
//   outputs[<screen name>] = { tags: [{ state, clients }], layout: "", layoutName: "", title, appid, ... }
//   tag state: bit 0 = this desktop is shown, bit 1 = a window on it wants attention.   clients: windows on the desktop.
// Openbox has one set of desktops for all monitors, so every screen reports the same thing.
Singleton {
    id: root

    readonly property string script: Quickshell.shellPath("scripts/marwatu-ob.py")

    // ------------------------------------------------------------------ raw state
    property bool online: false              // the helper answered and a window manager is running
    property string wmName: ""               // "Openbox" (anything else means another window manager owns the screen)
    property int desktopCount: 4
    property int current: 0                  // 0-based
    property var names: []                   // the names Openbox reports ("desktop 1", or the ones from rc.xml)
    property bool showing: false             // "show desktop" is on
    property var windows: []                 // see marwatu-ob.py

    readonly property int tagCount: Math.max(1, desktopCount)
    readonly property bool isOpenbox: wmName.toLowerCase() === "openbox"

    // ------------------------------------------------------------------ what the shell reads
    function monitorOf(w) {
        const s = Quickshell.screens;
        const cx = w.x + w.w / 2, cy = w.y + w.h / 2;
        for (let i = 0; i < s.length; i++)
            if (cx >= s[i].x && cx < s[i].x + s[i].width && cy >= s[i].y && cy < s[i].y + s[i].height) return i;
        return 0;
    }

    // the task list window list: { id, appId, instance, title, activated, mon, desktop, hidden, urgent }
    readonly property var list: windows.map(w => ({
        id: w.id, appId: w.appId, instance: w.instance, title: w.title, activated: w.activated,
        mon: monitorOf(w), desktop: w.desktop, hidden: w.hidden, urgent: w.urgent,
        maximized: w.maximized, fullscreen: w.fullscreen
    }))
    readonly property var focused: windows.find(w => w.activated) || null

    readonly property var shared: {
        const tl = [];
        for (let i = 0; i < tagCount; i++) {
            let urgent = false, n = 0;
            for (const w of windows) if (w.desktop === i) { n++; if (w.urgent) urgent = true; }
            tl[i] = { state: (i === current ? 1 : 0) | (urgent ? 2 : 0), clients: n };
        }
        const f = focused;
        return {
            tags: tl, layout: "", layoutName: "", layoutAddress: 0,
            title: f ? f.title : "", appid: f ? f.appId : "", floating: true,
            selected: true, clients: windows.length
        };
    }
    readonly property var outputs: {
        const o = {};
        for (const s of Quickshell.screens) o[s.name] = shared;
        return o;
    }
    readonly property string activeOutput: {
        const s = Quickshell.screens;
        if (s.length === 0) return "";
        return s[focused ? Math.min(monitorOf(focused), s.length - 1) : 0].name;
    }

    // the name to show for desktop i (0-based): what rc.xml / the pager named it, unless it is still Openbox's "desktop N"
    function desktopName(i) {
        const n = names[i] || "";
        return /^desktop \d+$/i.test(n) ? "" : n;
    }

    // ------------------------------------------------------------------ actions
    function run(args) { Quickshell.execDetached(["python3", script].concat(args.map(String))); }

    function view(n)            { run(["view", n]); }                    // 1-based
    function moveToDesktop(n)   { run(["moveto", n]); }                  // the focused window
    function moveWindow(id, n)  { run(["moveto", n, id]); }
    function activate(id)       { run(["activate", id]); }
    function follow(id)         { run(["follow", id]); }
    function iconify(id)        { run(["iconify", id]); }
    function maximize(id)       { run(["maximize", id]); }
    function close(ids)         { if (ids.length > 0) run(["close"].concat(ids)); }
    function closeActive()      { run(["closeactive"]); }
    function showDesktop(on)    { run(on === undefined ? ["showdesktop"] : ["showdesktop", on ? "on" : "off"]); }
    function setDesktops(n)     { run(["desktops", n]); }                // now, without a restart (rc.xml is changed by ObRc)
    function setNames(list)     { run(["names"].concat(list)); }

    function reconfigure() { Quickshell.execDetached(["openbox", "--reconfigure"]); }
    function restart()     { Quickshell.execDetached(["openbox", "--restart"]); }
    function exit()        { Quickshell.execDetached(["openbox", "--exit"]); }

    // ------------------------------------------------------------------ the watcher
    function got(line) {
        let o = null;
        try { o = JSON.parse(line); } catch (e) { return; }
        if (!o || !o.ok) return;
        wmName = o.wm || "";
        desktopCount = o.desktops || 1;
        current = o.current || 0;
        names = o.names || [];
        showing = !!o.showing;
        windows = o.windows || [];
        online = true;
    }

    Process {
        id: watcher
        running: true
        command: ["python3", root.script, "watch"]
        stdout: SplitParser { onRead: line => root.got(line) }
        onExited: { root.online = false; restart.start(); }
    }
    Timer { id: restart; interval: 2000; onTriggered: watcher.running = true }
}
