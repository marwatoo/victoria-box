pragma Singleton
import QtQuick
import Quickshell
import "../lock"
import "../services"
import "../settings"
import "../wm"

// Which popup panel is open, and on which screen.
Singleton {
    id: root

    property string panel: ""        // "" | "wifi" | "power" | "kdc" | "localsend" | "notifs" | "clip" | "emoji" | "browsers" | "hotkeys" | "files" | "yt" | "ytdl" | "shot" | "tray" | "audio" | "clock" | "battery" | "media" | "brightness" | "bt" | "launcher" | "nightlight" | "keyboard" | "settings" | "quick" | "updates" | "wallpaper" | "sysmon" | "weather" | "qr" | "taskmenu"
    property string screenName: ""

    // The panel that is drawn. Equal to `panel`, except that after a close it stays for the fade-out
    // (Panels.qml plays it), so the cards are not hidden before they have faded away.
    property string shown: ""
    onPanelChanged: {
        if (panel === "") { hideTimer.restart(); return; }
        hideTimer.stop();
        if (shown === panel) {
            // re-opened while still fading out: hide and show it again so the card resets itself (search box, selection...)
            shown = "";
            Qt.callLater(() => { if (root.panel !== "") root.shown = root.panel; });
        } else shown = panel;
    }
    Timer { id: hideTimer; interval: 170; onTriggered: root.shown = "" }

    // The lock command lives in Config.qml
    readonly property string lockCmd: Config.lockCmd
    // runs the lock command in a subshell; if it fails, say so (a silent failure looks like "lock does nothing")
    readonly property string lockWrapper: '(eval "$1") || notify-send -a victoria-box -u critical "Lock failed" "The lock command exited with an error"'

    // every popup hangs under the bar module that opens it: screen x of that module's centre
    // (-1 = no module, e.g. emoji picker / files: the popup is centred under the bar)
    property real anchorX: -1
    // clock module shows the date instead of the time (left click toggles)
    property bool clockDate: false
    // the occasional modules (screenshot, clipboard) are folded away behind a chevron

    // bar modules register themselves here ("audio@eDP-1" -> {item, left}) so key-bound popups find them
    property var anchors: ({})
    function anchorFor(name, screen) {
        const a = anchors[name + "@" + screen];
        if (!a || !a.item || !a.item.visible) return -1;
        return a.left + a.item.mapToItem(null, 0, 0).x + a.item.width / 2;
    }

    // open / close a popup under the bar module at screen x (x < 0 = centred)
    function toggleAt(name, x, screen) {
        if (panel === name && screenName === screen) { close(); return; }
        if (panel === "notifs") Notifs.markRead();
        Net.pending = "";
        trayItem = null;
        anchorX = x;
        screenName = screen;
        panel = name;
        if (name === "wifi") Net.rescan();
        if (name === "kdc") Kdc.refresh();
        if (name === "localsend") LocalSend.refresh();
    }

    // system tray context menu
    property var trayItem: null      // the SystemTrayItem whose menu is open
    property var trayStack: []       // submenu entries entered so far
    property real trayX: 0           // screen x of the icon's centre

    function openTray(item, x, screen) {
        if (panel === "tray" && trayItem === item && screenName === screen) { close(); return; }
        if (panel === "notifs") Notifs.markRead();
        Net.pending = "";
        trayItem = item;
        trayStack = [];
        trayX = x;
        anchorX = x;          // the open / close animation grows out from the icon
        screenName = screen;
        panel = "tray";
    }
    function trayEnter(entry) { trayStack = trayStack.concat([entry]); }
    function trayBack()       { trayStack = trayStack.slice(0, -1); }

    // where a free-standing popup (the window list menu) hangs, in screen coordinates
    property real freeX: 0
    property real freeY: 0
    // window list menu (TaskMenuCard): `key` = "win:<window id>" or "app:<application class>"; x / y = where it hangs (the top of the panel)
    property string taskMenuKey: ""
    function openTaskMenu(key, x, y, screen) {
        if (panel === "notifs") Notifs.markRead();
        Net.pending = "";
        trayItem = null;
        taskMenuKey = key; freeX = x; freeY = y;
        anchorX = x;
        screenName = screen;
        panel = "taskmenu";
    }

    // new folder / new file / empty trash dialog (PromptCard), centred on the focused monitor
    property string promptKind: ""
    function openPrompt(kind) {
        if (panel === "notifs") Notifs.markRead();
        Net.pending = "";
        trayItem = null;
        promptKind = kind;
        anchorX = -1;
        screenName = focusedScreen();
        panel = "prompt";
    }

    // the monitor that has the focus (for panels opened from a key binding)
    function focusedScreen() {
        const names = [];
        for (let i = 0; i < Quickshell.screens.length; i++) names.push(Quickshell.screens[i].name);
        let scr = Wm.activeOutput;
        if (names.indexOf(scr) < 0) scr = names.length > 0 ? names[0] : "";
        return scr;
    }
    function togglePower() { toggleAt("power", -1, focusedScreen()); }      // key binding: centred tiles (the bar icon gives a dropdown)

    // any panel from a key binding:  qs ipc call panel toggle <name>
    readonly property var panelNames: ["wifi", "bt", "kdc", "localsend", "notifs", "clip", "emoji", "browsers", "hotkeys", "files", "yt", "ytdl", "shot", "audio", "clock", "battery",
                                       "media", "brightness", "nightlight", "keyboard", "power", "launcher", "settings", "quick", "updates", "wallpaper", "sysmon", "weather", "qr"]
    // popups that are always centred (the launcher, and pickers that have no bar module)
    readonly property var floatingNames: ["launcher", "emoji", "browsers", "hotkeys", "files", "yt", "ytdl", "wallpaper"]
    // popups whose module sits at the left end of the panel (the others are on the right)
    readonly property var leftNames: []

    function screenWidth(scr) {
        let w = 1920;
        for (let i = 0; i < Quickshell.screens.length; i++)
            if (Quickshell.screens[i].name === scr) w = Quickshell.screens[i].width;
        return w;
    }
    // x to hang the popup `name` at: the real module if it is visible, else a sensible spot
    function anchorOrFallback(name, scr) {
        if (floatingNames.indexOf(name) >= 0) return -1;
        if (name === "qr") return anchorFor(name, scr);      // under its bar module, centred under the bar when the module is off
        const ax = anchorFor(name, scr);
        if (ax >= 0) return ax;
        return leftNames.indexOf(name) >= 0 ? 120 : screenWidth(scr) - 220;
    }

    function toggleNamed(name) {
        if (panelNames.indexOf(name) < 0) return;
        const scr = focusedScreen();
        if (name === "power") { togglePower(); return; }       // from a key binding: centred
        if (name === "settings") { SettingsApp.toggle(); return; }   // the old settings popup is gone: key bindings open the settings window
        toggleAt(name, anchorOrFallback(name, scr), scr);
    }

    // open / close a popup under its own bar module (the position comes from the registered module)
    function toggle(name, screen) { toggleAt(name, anchorOrFallback(name, screen), screen); }

    function close() {
        if (panel === "notifs") Notifs.markRead();      // what was on screen counts as seen
        panel = "";
        Net.pending = "";
        trayItem = null;
        trayStack = [];
    }

    function lock()     { close(); Lock.lockNow(); }          // built-in lock screen (Lock.qml), or the external locker
    function suspend()  { close(); Lock.suspend(); }          // lock first so the session is locked when it wakes up
    function logout()   { close(); Wm.logout(); }
    function reboot()   { close(); Quickshell.execDetached(["systemctl", "reboot"]); }
    function shutdown() { close(); Quickshell.execDetached(["systemctl", "poweroff"]); }
}
