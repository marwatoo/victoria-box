pragma Singleton
import QtQuick
import Quickshell
import "../core"

// Your Openbox key bindings (the <keyboard> section of rc.xml, read by ObRc.qml) in the shapes the shell needs:
//   * entries / sections  the cheat sheet (HotkeysCard) and the Shortcuts settings page
//   * key names and caps  "W-S-Right" <-> Super + Shift + →,  and capturing a key press (Qt event -> Openbox key name)
// Openbox writes a key as modifiers + keysym: S = Shift, C = Ctrl, A = Alt, W = Super, M = Meta, H = Hyper:  W-q   C-A-Delete   XF86AudioMute
Singleton {
    id: root

    readonly property bool loaded: ObRc.loaded
    readonly property bool missing: ObRc.missing
    function reload() { ObRc.refresh(); }

    // ------------------------------------------------------------------ key caps and names
    // What is drawn on a key cap. "Super" shows as the Windows icon (Nerd Font); delete a line to get the word back.
    readonly property var capLabels: ({
        "Super": "\ue70f",
        "Ctrl":  String.fromCodePoint(0xf0634),
        "Alt":   String.fromCodePoint(0xf0635),
        "Shift": String.fromCodePoint(0xf0636),
        "Vol+": Theme.icVolHigh, "Vol-": Theme.icVolLow, "Mute": Theme.icVolMute, "MicMute": Theme.icMicOff,
        "Bri+": String.fromCodePoint(0xf00e0), "Bri-": String.fromCodePoint(0xf00de),
        "Play": Theme.icPlay, "Pause": String.fromCodePoint(0xf03e4),
        "Next": String.fromCodePoint(0xf04ad), "Prev": String.fromCodePoint(0xf04ae), "Stop": String.fromCodePoint(0xf04db),
        "Power": String.fromCodePoint(0xf0425), "Sleep": String.fromCodePoint(0xf04b2)
    })
    function capLabel(c) { return capLabels[c] !== undefined ? capLabels[c] : c; }

    readonly property var keyNames: ({
        "Return": "Enter", "space": "Space", "Escape": "Esc", "BackSpace": "Bksp", "Left": "←", "Right": "→", "Up": "↑",
        "Down": "↓", "grave": "`", "minus": "-", "equal": "=", "comma": ",", "period": ".", "slash": "/",
        "backslash": "\\", "semicolon": ";", "apostrophe": "'", "bracketleft": "[", "bracketright": "]",
        "Prior": "PgUp", "Next": "PgDn", "Delete": "Del", "Insert": "Ins", "Print": "Print"
    })
    readonly property var xf86: ({
        "AudioRaiseVolume": ["Volume up", "Vol+"], "AudioLowerVolume": ["Volume down", "Vol-"], "AudioMute": ["Mute", "Mute"],
        "AudioMicMute": ["Mic mute", "MicMute"], "MonBrightnessUp": ["Brightness up", "Bri+"],
        "MonBrightnessDown": ["Brightness down", "Bri-"], "AudioPlay": ["Play / pause", "Play"],
        "AudioPause": ["Pause", "Pause"], "AudioNext": ["Next track", "Next"], "AudioPrev": ["Previous track", "Prev"],
        "AudioStop": ["Stop", "Stop"], "PowerOff": ["Power button", "Power"], "Sleep": ["Sleep", "Sleep"]
    })
    function keyName(k) {
        if (k.indexOf("XF86") === 0) { const x = xf86[k.slice(4)]; return x ? x[1] : k.slice(4); }
        if (keyNames[k]) return keyNames[k];
        return k.length === 1 ? k.toUpperCase() : k;
    }

    readonly property var modWords: ({ S: "Shift", C: "Ctrl", A: "Alt", W: "Super", M: "Meta", H: "Hyper" })
    readonly property var modLetters: ({ Shift: "S", Ctrl: "C", Alt: "A", Super: "W", Meta: "M", Hyper: "H" })
    readonly property var modOrder: ["Super", "Ctrl", "Alt", "Shift", "Meta", "Hyper"]

    // "C-A-Left" -> { mods: ["Ctrl", "Alt"], key: "Left" }        (a chain such as "C-x C-s" keeps only its first step apart: chain = true)
    function parseKey(k) {
        const steps = String(k).trim().split(/\s+/);
        const m = /^((?:[SCAWMH]-)*)(.+)$/.exec(steps[0]);
        const mods = m ? m[1].split("-").filter(x => x !== "").map(x => modWords[x]) : [];
        return { mods: mods, key: m ? m[2] : steps[0], chain: steps.length > 1, raw: String(k).trim() };
    }
    function canonMods(mods) { return modOrder.filter(x => mods.indexOf(x) >= 0).join("+"); }
    function toKey(mods, key) {
        return modOrder.filter(x => mods.indexOf(x) >= 0).map(x => modLetters[x] + "-").join("") + String(key).trim();
    }
    function validKey(k) { return /^[A-Za-z0-9_]+$/.test(String(k).trim()); }
    function capsOf(mods, key) {
        return modOrder.filter(m => mods.indexOf(m) >= 0).concat([keyName(String(key).trim())]).map(c => capLabel(c)).join("  +  ");
    }

    // ------------------------------------------------------------------ names of the actions
    readonly property var panelLabels: ({
        "wifi": "Wi-Fi", "bt": "Bluetooth", "kdc": "Phone (KDE Connect)", "localsend": "LocalSend", "notifs": "Notifications", "clip": "Clipboard",
        "emoji": "Emoji Picker", "shot": "Screenshot menu", "audio": "Audio panel", "clock": "Calendar",
        "battery": "Battery panel", "media": "Media panel", "brightness": "Brightness panel",
        "power": "Power menu", "launcher": "App Launcher", "browsers": "Web Browsers", "hotkeys": "Hotkeys",
        "files": "File Manager", "yt": "YouTube", "ytdl": "YouTube Download", "sysmon": "System monitor", "weather": "Weather"
    })
    readonly property var ipcLabels: ({
        "launcher toggle": "App Launcher", "launcher open": "App Launcher", "power toggle": "Power menu",
        "audio up": "Volume up", "audio down": "Volume down", "audio mute": "Mute", "audio micmute": "Mic mute",
        "brightness up": "Brightness up", "brightness down": "Brightness down",
        "screenshot region": "Screenshot (region)", "screenshot full": "Screenshot (full)", "screenshot record": "Screen recording",
        "nightlight toggle": "Night light", "caffeine toggle": "Keep awake", "bar toggle": "Toggle panel",
        "lock lock": "Lock screen", "brightness set": "Brightness", "yt toggle": "YouTube", "ytdl toggle": "YouTube Download",
        "yt play": "Play last YouTube link", "notifs dnd": "Do not disturb", "notifs clear": "Clear notifications",
        "tag next": "Next desktop", "tag prev": "Previous desktop", "settings toggle": "Settings"
    })
    readonly property var actionLabels: ({
        "Close": "Close window", "ToggleMaximize": "Maximize / restore", "Maximize": "Maximize", "Unmaximize": "Restore",
        "Iconify": "Minimize", "Shade": "Roll up", "ToggleShade": "Roll up / down", "Lower": "Lower window", "Raise": "Raise window",
        "ToggleFullscreen": "Fullscreen", "ToggleDecorations": "Window decorations", "ToggleAlwaysOnTop": "Always on top",
        "ToggleOmnipresent": "On all desktops", "Focus": "Focus window", "Unfocus": "Unfocus",
        "NextWindow": "Next window", "PreviousWindow": "Previous window", "DirectionalCycleWindows": "Window in a direction",
        "ToggleShowDesktop": "Show the desktop", "ShowDesktop": "Show the desktop", "Reconfigure": "Reload Openbox",
        "Restart": "Restart Openbox", "Exit": "Log out", "Move": "Move window", "Resize": "Resize window",
        "ShowMenu": "Menu", "ShowMenuAtPointer": "Menu", "MoveResizeTo": "Place window", "MoveToCenter": "Center window",
        "MoveRelative": "Nudge window", "ResizeRelative": "Resize window", "SendToDesktop": "Send window to a desktop",
        "GoToDesktop": "Go to a desktop", "AddDesktop": "Add a desktop", "RemoveDesktop": "Remove a desktop"
    })
    function humanize(cmd) {
        let first = (cmd.trim().split(/\s+/)[0] || cmd).split("/").pop();
        first = first.replace(/\.\w+$/, "").replace(/[_\-]+/g, " ");
        return first.charAt(0).toUpperCase() + first.slice(1) || "Run command";
    }
    function execLabel(cmd) {
        const a = cmd.trim();
        for (const al of Config.hotkeyAliases) if (a.indexOf(al[0]) >= 0) return al[1];
        let m = a.match(/ipc call panel toggle (\w+)/);
        if (m) return panelLabels[m[1]] || ("Panel " + m[1]);
        m = a.match(/ipc call (\w+) (\w+)/);
        if (m) return ipcLabels[m[1] + " " + m[2]] || (m[1] + " " + m[2]);
        return humanize(a);
    }
    function dir(s) { return s === "left" || s === "right" || s === "up" || s === "down" ? s : ""; }
    // one keybind (its list of actions) -> a readable name
    function labelOf(acts) {
        if (!acts || acts.length === 0) return "(nothing)";
        const a = acts[0];
        if (a.name === "Execute") return execLabel(a.command || "");
        const args = a.args || {};
        if (a.name === "GoToDesktop" && args.to) {
            const to = args.to;
            return /^\d+$/.test(to) ? "Go to desktop " + to : to === "left" || to === "right" ? "Desktop " + to : "Desktop: " + to;
        }
        if (a.name === "SendToDesktop" && args.to) return "Send window to desktop " + args.to;
        if (a.name === "ShowMenu" && args.menu) return args.menu === "root-menu" ? "Root menu" : args.menu === "client-list-combined-menu" ? "Window list menu" : "Menu: " + args.menu;
        return actionLabels[a.name] || a.name;
    }
    // what the shortcut does, for a line under its name
    function detailOf(acts) {
        return (acts || []).map(a => {
            if (a.name === "Execute") return a.command || "Execute";
            const args = a.args ? Object.keys(a.args).map(k => k + "=" + a.args[k]).join(" ") : "";
            return a.name + (args !== "" ? " " + args : "");
        }).join("  ·  ");
    }
    function sectionOf(acts, key) {
        const a = acts && acts.length ? acts[0] : null;
        if (key.indexOf("XF86") >= 0 && !/Power|Sleep/.test(key)) return "Media";
        if (!a) return "Other";
        if (a.name === "Execute") {
            const c = a.command || "";
            if (/ipc call (audio|brightness|nightlight)/.test(c) || /playerctl/.test(c)) return "Media";
            if (/ipc call (power|lock)|systemctl|loginctl/.test(c)) return "Session";
            return "Apps";
        }
        if (/Desktop/.test(a.name) && a.name !== "ToggleShowDesktop" && a.name !== "ShowDesktop") return "Desktops";
        if (/^(Exit|Restart|Reconfigure)$/.test(a.name)) return "Session";
        if (/Menu/.test(a.name)) return "Menus";
        return "Windows";
    }
    readonly property var sectionOrder: ["Apps", "Windows", "Desktops", "Menus", "Session", "Media", "Other"]

    // ------------------------------------------------------------------ the list
    // { n, key (as in rc.xml), mods, kname, keyNorm, off, label, detail, section, caps, chain }
    function describe(k) {
        const p = parseKey(k.key);
        return {
            n: k.n, key: k.key, mods: p.mods, kname: p.key, keyNorm: p.key.toLowerCase(), chain: p.chain, off: k.off,
            label: labelOf(k.actions), detail: detailOf(k.actions), section: sectionOf(k.actions, k.key),
            isExecute: k.actions.length > 0 && k.actions[0].name === "Execute",
            caps: p.chain ? [k.key] : p.mods.concat([keyName(p.key)])
        };
    }
    readonly property var all: ObRc.keybinds.map(describe)
    readonly property var entries: all.filter(e => !e.off)
    readonly property var disabledEntries: all.filter(e => e.off)

    function grouped(query) {
        const q = String(query || "").trim().toLowerCase();
        const by = {};
        for (const e of entries) {
            if (q !== "" && e.label.toLowerCase().indexOf(q) < 0 && e.caps.join(" ").toLowerCase().indexOf(q) < 0
                && e.detail.toLowerCase().indexOf(q) < 0 && e.key.toLowerCase().indexOf(q) < 0) continue;
            (by[e.section] = by[e.section] || []).push(e);
        }
        return sectionOrder.filter(s => by[s] && by[s].length > 0).map(s => ({ title: s, rows: by[s] }));
    }
    // the cheat sheet: [{ title, rows: [{ caps, label }] }]
    readonly property var sections: grouped("").map(s => ({ title: s.title, rows: s.rows.map(r => ({ caps: r.caps, label: r.label })) }))

    // the active shortcuts that already use this combination (`except` = the one being edited)
    function conflictsFor(mods, key, except) {
        const k = String(key).trim().toLowerCase();
        if (k === "") return [];
        const mk = canonMods(mods);
        return entries.filter(e => (!except || e.n !== except.n) && !e.chain && e.keyNorm === k && canonMods(e.mods) === mk);
    }

    // ------------------------------------------------------------------ key capture (Qt key event -> Openbox key names)
    readonly property var qtKeyNames: ({
        [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "Return", [Qt.Key_Space]: "space", [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab",
        [Qt.Key_Escape]: "Escape", [Qt.Key_Backspace]: "BackSpace", [Qt.Key_Delete]: "Delete", [Qt.Key_Insert]: "Insert",
        [Qt.Key_Home]: "Home", [Qt.Key_End]: "End", [Qt.Key_PageUp]: "Prior", [Qt.Key_PageDown]: "Next",
        [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down", [Qt.Key_Print]: "Print",
        [Qt.Key_Minus]: "minus", [Qt.Key_Equal]: "equal", [Qt.Key_Comma]: "comma", [Qt.Key_Period]: "period",
        [Qt.Key_Slash]: "slash", [Qt.Key_Backslash]: "backslash", [Qt.Key_Semicolon]: "semicolon",
        [Qt.Key_Apostrophe]: "apostrophe", [Qt.Key_BracketLeft]: "bracketleft", [Qt.Key_BracketRight]: "bracketright",
        [Qt.Key_QuoteLeft]: "grave",
        [Qt.Key_VolumeUp]: "XF86AudioRaiseVolume", [Qt.Key_VolumeDown]: "XF86AudioLowerVolume", [Qt.Key_VolumeMute]: "XF86AudioMute",
        [Qt.Key_MicMute]: "XF86AudioMicMute", [Qt.Key_MonBrightnessUp]: "XF86MonBrightnessUp", [Qt.Key_MonBrightnessDown]: "XF86MonBrightnessDown",
        [Qt.Key_MediaPlay]: "XF86AudioPlay", [Qt.Key_MediaTogglePlayPause]: "XF86AudioPlay", [Qt.Key_MediaNext]: "XF86AudioNext",
        [Qt.Key_MediaPrevious]: "XF86AudioPrev", [Qt.Key_MediaStop]: "XF86AudioStop"
    })
    readonly property var modifierKeys: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_AltGr, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R,
                                         Qt.Key_Hyper_L, Qt.Key_Hyper_R, Qt.Key_CapsLock, Qt.Key_NumLock, Qt.Key_ScrollLock]

    // -> { mods: ["Super", ...], key: "j" } or null while only a modifier is held
    function fromEvent(k, modifiers, text) {
        if (modifierKeys.indexOf(k) >= 0) return null;
        const mods = [];
        if (modifiers & Qt.MetaModifier) mods.push("Super");
        if (modifiers & Qt.ControlModifier) mods.push("Ctrl");
        if (modifiers & Qt.AltModifier) mods.push("Alt");
        if (modifiers & Qt.ShiftModifier) mods.push("Shift");
        let name = "";
        if (qtKeyNames[k] !== undefined) name = qtKeyNames[k];
        else if (k >= Qt.Key_F1 && k <= Qt.Key_F35) name = "F" + (k - Qt.Key_F1 + 1);
        else if (k >= Qt.Key_A && k <= Qt.Key_Z) name = String.fromCharCode(97 + k - Qt.Key_A);
        else if (k >= Qt.Key_0 && k <= Qt.Key_9) name = String(k - Qt.Key_0);
        else if (text && /^[A-Za-z0-9]$/.test(text)) name = text.toLowerCase();
        return name === "" ? null : { mods: mods, key: name };
    }
}
