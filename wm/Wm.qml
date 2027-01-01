pragma Singleton
import QtQuick
import Quickshell
import "../core"

// The window manager. This is the one place the rest of the shell asks about it: desktop / title state for the bar, the
// actions behind its clicks, the keyboard layout. The backend is Openbox (Openbox.qml over EWMH, XKb.qml for the layout).
//
// The bar still calls the desktops "tags" in its code: outputs[<screen name>] = { tags: [{ state, clients }], title, appid, ... }
Singleton {
    id: root

    property bool barVisible: true

    readonly property string name: Session.wm            // "openbox"
    readonly property string title: "Openbox"
    readonly property bool ready: Openbox.online

    // `qs ipc call wm get`
    function get(): string { return name; }

    // log out of the session
    function logout() { Openbox.exit(); }

    // ---- state
    readonly property var outputs: Openbox.outputs
    readonly property string kbName: XKb.name
    readonly property string activeOutput: Openbox.activeOutput      // the monitor with the focused window

    readonly property var emptyOutput: ({ tags: [], layout: "", layoutName: "", title: "", appid: "" })

    function forOutput(name) {
        const o = outputs;
        if (o[name]) return o[name];
        const k = Object.keys(o);
        return k.length ? o[k[0]] : emptyOutput;
    }

    // "French" / "fr" -> FR,  "Arabic (Morocco)" / "ma" -> MA
    readonly property string kbCode: {
        const l = kbName.toLowerCase();
        if (l === "") return "--";
        if (Config.keyboardCodes[l]) return Config.keyboardCodes[l];
        if (/^fr|french|france/.test(l)) return "FR";
        if (/^ma($|[^a-z])|morocc|arab|berber|tifinagh|amazigh/.test(l)) return "MA";
        return l.substring(0, 2).toUpperCase();
    }

    // ---- actions (desktop numbers are 1-based)
    function view(n)         { Openbox.view(n); }
    function moveToTag(n)    { Openbox.moveToDesktop(n); }
    // previous / next desktop, wrapping 1..number of desktops
    function stepTag(dir) {
        const n = Openbox.tagCount;
        view(((Openbox.current + dir + n) % n) + 1);
    }
    function switchKeyboard() { XKb.next(); }
    function setKeyboard(code) {
        const codes = Config.keyboardLayouts.map(l => l.code);
        const cur = codes.indexOf(kbCode), want = codes.indexOf(code);
        if (cur < 0 || want < 0 || cur === want) return;
        XKb.setIndex(want);
    }
}
