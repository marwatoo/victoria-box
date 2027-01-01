import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import "../core"
import "../services"
import "../lock"
import "../themes"
import "../wm"

// Carries out what a browser asks for (services/Remote.qml receives it from scripts/remote.py) and pushes the shell's state back.
// shell.qml loads it only while the remote control is on (Settings > Remote control), so with the switch off none of this exists.
//
// What a browser can do: media keys, volume, brightness, mute (sound / microphone), do-not-disturb, night light, keep awake,
// the launcher, start an app, bring a window to the front or close it, lock / suspend / log out / restart / shut down, and every setting
// of the settings window (the "Settings" tab: web/settings.json lists them, scripts/gen_remote_settings.py makes that file).
// The touchpad and the keyboard do not pass through here: remote.py hands them to the input helper of scripts/kdc.py (xdotool). While the screen is locked only sound, brightness and media commands are carried out.
//
// The shell's state is only collected while a browser is connected (Remote.live): the lists below are empty strings otherwise.
Scope {
    id: root

    readonly property bool live: Remote.live

    // ---------------------------------------------------------------- helpers
    // an icon / picture as a plain file path (remote.py serves only files it was told about here)
    function fpath(u) {
        let s = String(u === undefined || u === null ? "" : u);
        if (s.startsWith("file://")) { try { s = decodeURIComponent(s.slice(7)); } catch (e) { return ""; } }
        return s.startsWith("/") ? s : "";
    }
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
    function num(v) { const n = Number(v); return isNaN(n) ? null : n; }

    function entryIcon(e) { return e ? root.fpath(Launcher.iconFor(e)) : ""; }

    // ---------------------------------------------------------------- windows
    // Toplevels.list entries: { id, appId, instance, title, activated, mon, desktop, hidden, urgent }
    function winId(w, i) { return w.id !== undefined ? String(w.id) : String(w.appId || "") + "|" + String(w.title || "") + "|" + i; }
    function findWindow(m) {
        const list = Toplevels.list;
        const n = list.length;
        const i = parseInt(m.i);
        if (i >= 0 && i < n && winId(list[i], i) === m.id) return list[i];          // the window the browser drew
        for (let k = 0; k < n; k++) if (winId(list[k], k) === m.id) return list[k];
        return null;
    }

    // ---------------------------------------------------------------- state pushed to the browsers (only while one is connected)
    readonly property string jAudio: live ? JSON.stringify({ volume: Audio.vol, muted: Audio.muted, sink: Audio.sinkName }) : ""
    readonly property string jMedia: {
        if (!live) return "";
        const p = Media.active;
        return JSON.stringify(p ? { title: p.trackTitle || "", artist: p.trackArtist || "", playing: !!p.isPlaying, name: p.identity || "" } : null);
    }
    readonly property string jBri: live ? JSON.stringify({ available: Brightness.available, level: Brightness.level }) : ""
    readonly property string jUi: {
        if (!live) return "";
        const u = Launcher.usage || ({});
        const recent = Object.keys(u).sort((a, b) => u[b] - u[a]).filter(id => AppEntries.entryById(id)).slice(0, 8);
        return JSON.stringify({ locked: Lock.locked, dnd: Notifs.dnd, night: NightLight.active, caffeine: Caffeine.on, micMuted: Audio.micMuted, recent: recent });
    }
    readonly property string jWindows: {
        if (!live) return "";
        const list = Toplevels.list;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            const e = AppEntries.entryForAppId(w.appId, w.instance);
            out.push({ i: i, id: root.winId(w, i), name: e ? e.name : String(w.appId || "?"), title: w.title || "",
                       icon: e ? root.entryIcon(e) : root.fpath(Icons.path(String(w.appId || "").toLowerCase(), "application-x-executable")),
                       focused: !!w.activated });
        }
        return JSON.stringify(out);
    }
    readonly property string jApps: {
        if (!live) return "";
        const list = Launcher.apps.slice().sort((a, b) => String(a.name || "").localeCompare(String(b.name || "")));
        return JSON.stringify(list.map(e => ({ id: e.id, name: e.name || e.id, sub: e.comment || e.genericName || "", icon: root.entryIcon(e) })));
    }

    // Remote.push() only writes when the text is not empty; the server forwards it only when it changed
    onJAudioChanged: Remote.push("audio", jAudio)
    onJMediaChanged: Remote.push("media", jMedia)
    onJBriChanged: Remote.push("bri", jBri)
    onJUiChanged: Remote.push("ui", jUi)
    onJWindowsChanged: Remote.push("windows", jWindows)
    onJAppsChanged: Remote.push("apps", jApps)


    // ---------------------------------------------------------------- settings (the Settings tab)
    // The keys are the ones of web/settings.json:  s.NAME = Settings.NAME  p.NAME / pg.GROUP.NAME = picom option
    // x.NAME = a value with a function of its own (below)   a.NAME = a button.  remote.py has checked type and range already; the checks
    // here are the second lock: only known keys, only the kind of value the setting has, only choices that exist.
    readonly property var modsAvail: Config.modules.filter(m => m !== "settings")
    readonly property string dimActiveMatch: "focused"
    readonly property string dimInactiveMatch: "window_type = 'normal' && !class_g = 'Rofi' && !focused"
    readonly property var profileNames: ({ "power-saver": PowerProfile.PowerSaver, "balanced": PowerProfile.Balanced, "performance": PowerProfile.Performance })
    readonly property var adapter: Bluetooth.defaultAdapter

    // picom animations: what the page keeps until "Apply"
    property string animStyle: ""
    property real animSecs: 0.28
    readonly property var picomAnims: Picom.animations
    readonly property string animCurrent: {
        const a = picomAnims;
        const open = a.find(x => x.triggers.indexOf("open") >= 0 || x.triggers.indexOf("show") >= 0);
        if (!open) return "none";
        if (open.preset === "appear") return "zoom";
        return open.props.indexOf("offset-y") >= 0 ? "slide" : "fade";
    }

    function profileName() {
        for (const k in profileNames) if (profileNames[k] === PowerProfiles.profile) return k;
        return "balanced";
    }
    function nodeOpts(list) { return list.map(n => ({ v: n.name, l: Audio.nodeName(n) || "?" })); }

    function sState() {
        const o = { s: Settings.snapshot(), p: {}, pg: {} };
        const ps = Picom.settings, gs = Picom.groups;
        for (const k in ps) o.p[k] = ps[k].v;
        for (const g in gs) { o.pg[g] = {}; for (const k in gs[g]) o.pg[g][k] = gs[g][k].v; }
        const mod = {};
        for (const n of root.modsAvail) mod[n] = Config.has(n);
        const bat = UPower.displayDevice;
        o.x = {
            wm: "openbox", desktop: Openbox.current + 1, desktops: Openbox.tagCount,
            bri: Brightness.percent, briAvail: Brightness.available,
            vol: Math.round(Audio.vol * 100), muted: Audio.muted, mic: Math.round(Audio.micVol * 100), micMuted: Audio.micMuted,
            sink: Audio.sink ? Audio.sink.name : "", source: Audio.source ? Audio.source.name : "",
            nlMode: NightLight.mode, nlTemp: NightLight.nightTemp, nlLoc: NightLight.useLocation,
            ntp: TimeCtl.ntp, ntpKnown: TimeCtl.ntpKnown, tz: TimeCtl.timezone, time: "",
            wifi: Net.radio,
            btAdapter: !!root.adapter, bt: !!root.adapter && root.adapter.enabled,
            btCanVis: !!root.adapter && root.adapter.discoverable !== undefined, btVisible: !!root.adapter && !!root.adapter.discoverable,
            profile: root.profileName(),
            hasBat: !!(bat && bat.ready && bat.isLaptopBattery),
            caffeine: Caffeine.on, barVisible: Wm.barVisible, dnd: Notifs.dnd, clipRec: !Clip.paused,
            avail: root.modsAvail, mod: mod,
            tagCount: Config.tagCount,
            dimActive: Picom.ruleValue(root.dimActiveMatch, "opacity", 1),
            dimInactive: Picom.ruleValue(root.dimInactiveMatch, "opacity", 1),
            picomRunning: Picom.running,
            animStyle: root.animStyle !== "" ? root.animStyle : root.animCurrent, animSecs: root.animSecs,
            animGeo: false
        };
        return o;
    }
    // the choices of the lists that change (themes, sound devices ...)
    function sOpts() {
        const themes = Theme.darkIds.map(id => ({ v: id, l: Theme.themes[id].name, g: "Dark" })).concat(Theme.lightIds.map(id => ({ v: id, l: Theme.themes[id].name, g: "Light" })));
        const profiles = [{ v: "power-saver", l: "Power saver" }, { v: "balanced", l: "Balanced" }];
        if (PowerProfiles.hasPerformanceProfile) profiles.push({ v: "performance", l: "Performance" });
        return { themes: themes, sinks: nodeOpts(Audio.sinks), sources: nodeOpts(Audio.sources), profiles: profiles };
    }

    readonly property string jSettings: live ? JSON.stringify(sState()) : ""
    readonly property string jSOpts: live ? JSON.stringify(sOpts()) : ""
    readonly property string jZones: live ? JSON.stringify(TimeCtl.zones) : ""
    // the Wi-Fi networks and the Bluetooth devices, as the two pages list them
    readonly property bool btScanning: !!root.adapter && root.adapter.discovering
    function btList() {
        const src = Bluetooth.devices ? Bluetooth.devices.values : [];
        const out = [];
        for (let i = 0; i < src.length; i++) {
            const d = src[i];
            if (d.connected || d.paired || root.btScanning) out.push(d);
        }
        out.sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || (a.name || "").localeCompare(b.name || ""));
        return out.map(d => {
            let sub = d.connected ? "Connected" : d.paired ? "Paired" : "Not paired";
            if (d.batteryAvailable === true) sub += " · battery " + Math.round((d.battery || 0) * 100) + "%";
            const btns = [{ l: d.connected ? "Disconnect" : d.paired ? "Connect" : "Pair", op: d.connected ? "disconnect" : d.paired ? "connect" : "pair", main: !d.connected }];
            if (d.paired && typeof d.forget === "function") btns.push({ l: "Forget", op: "forget", flat: true });
            return { id: d.address, title: d.name || d.address, sub: sub, on: !!d.connected, btns: btns };
        });
    }
    function apList() {
        return Net.aps.map(a => {
            const btns = [];
            if (a.active) btns.push({ l: "Disconnect", op: "disconnect" });
            if (a.saved && !a.active) btns.push({ l: "Forget", op: "forget", flat: true });
            return { id: a.ssid, title: a.ssid, on: !!a.active, signal: a.signal, btns: btns,
                     sub: (a.active ? "Connected · " : a.saved ? "Saved · " : "") + (a.secure ? "Secured · " : "Open · ") + a.signal + "%",
                     tap: a.active ? "" : "connect", pw: !!a.secure && !a.saved };
        });
    }
    readonly property string jLists: live ? JSON.stringify({ aps: apList(), bt: btList() }) : ""
    onJListsChanged: Remote.push("lists", jLists)
    function listop(m) {
        if (m.list === "aps") {
            const ap = Net.aps.find(a => a.ssid === m.id);
            if (!ap) return;
            if (m.op === "connect" && !ap.active) Net.connect(ap.ssid, ap.secure && !ap.saved ? String(m.pw || "") : "");
            else if (m.op === "disconnect" && ap.active) Net.disconnect();
            else if (m.op === "forget" && ap.saved && !ap.active) Net.forget(ap.ssid);
        } else if (m.list === "bt") {
            const src = Bluetooth.devices ? Bluetooth.devices.values : [];
            const d = src.find(x => x.address === m.id);
            if (!d) return;
            if (m.op === "connect" && d.paired && !d.connected) { if (typeof d.connect === "function") d.connect(); else d.connected = true; }
            else if (m.op === "disconnect" && d.connected) { if (typeof d.disconnect === "function") d.disconnect(); else d.connected = false; }
            else if (m.op === "pair" && !d.paired && typeof d.pair === "function") d.pair();
            else if (m.op === "forget" && d.paired && typeof d.forget === "function") d.forget();
        }
    }

    onJSettingsChanged: Remote.push("settings", jSettings)
    onJSOptsChanged: Remote.push("sopts", jSOpts)
    onJZonesChanged: Remote.push("zones", jZones)

    function setTag(key, i, v) {
        if (i < 0 || i >= 12) return;
        const a = (Settings[key] || []).slice();
        while (a.length < 12) a.push("");
        a[i] = String(v).trim();
        Settings.set(key, a);
    }
    function setS(name, v) {
        const mt = /^(tagIcons|tagNames)\.(\d+)$/.exec(name);
        if (mt) { setTag(mt[1], parseInt(mt[2]), v); return; }
        if (name.startsWith("remote") || Settings.keys.indexOf(name) < 0) return;
        const cur = Settings[name];
        if (typeof cur !== typeof v || Array.isArray(cur)) return;                 // a text stays text, a number a number, a switch a switch
        if ((name === "theme" || name === "themeDay" || name === "themeNight") && Theme.themeIds.indexOf(v) < 0) return;
        Settings.set(name, v);
        if (name === "wallpaperDir") Wallpaper.refresh();
    }
    function setP(k, v) {
        const g = /^pg\.(\w+)\.([\w-]+)$/.exec(k);
        if (g) { Picom.setIn(g[1], g[2], v); return; }
        const n = /^p\.([\w-]+)$/.exec(k);
        if (n) Picom.set(n[1], v);
    }
    function setModule(name, on) {
        if (root.modsAvail.indexOf(name) < 0) return;
        // the modules stay off until switched on (Settings.modulesOn); all the others are on unless switched off
        const optIn = Config.modulesOptIn.indexOf(name) >= 0;
        const key = optIn ? "modulesOn" : "modulesOff";
        const list = Settings[key].slice();
        const i = list.indexOf(name);
        const add = optIn ? on : !on;
        if (add && i < 0) list.push(name);
        else if (!add && i >= 0) list.splice(i, 1);
        Settings.set(key, list);
    }
    function byName(list, name) { return list.find(n => n.name === name) || null; }

    // x.NAME
    function setX(name, v) {
        switch (name) {
        case "barVisible": Wm.barVisible = v; break;
        case "dnd": Notifs.dnd = v; break;
        case "wifi": Net.setRadio(v); break;
        case "bt": if (root.adapter) root.adapter.enabled = v; break;
        case "btVisible": if (root.adapter) root.adapter.discoverable = v; break;
        case "bri": Brightness.set(clamp(v, 2, 100) / 100); break;
        case "nlMode": if (v === "auto" || v === "on" || v === "off") NightLight.setMode(v); break;
        case "nlTemp": NightLight.setTemp(v); break;
        case "nlLoc":
            if (v && !NightLight.useLocation) { Settings.set("nlLat", "33.57"); Settings.set("nlLon", "-7.59"); }
            if (!v) { Settings.set("nlLat", ""); Settings.set("nlLon", ""); }
            break;
        case "vol": Audio.setVolume(clamp(v, 0, 100) / 100); break;
        case "muted": if (Audio.out) Audio.out.muted = v; break;
        case "sink": { const n = byName(Audio.sinks, v); if (n) Audio.useSink(n); break; }
        case "mic": Audio.setMicVolume(clamp(v, 0, 100) / 100); break;
        case "micMuted": if (Audio.mic) Audio.mic.muted = v; break;
        case "source": { const n = byName(Audio.sources, v); if (n) Audio.useSource(n); break; }
        case "profile": if (root.profileNames[v] !== undefined) PowerProfiles.profile = root.profileNames[v]; break;
        case "caffeine": Caffeine.on = v; break;
        case "ntp": TimeCtl.setNtp(v); break;
        case "tz": if (TimeCtl.zones.indexOf(v) >= 0) TimeCtl.setZone(v); break;
        case "time": if (!TimeCtl.ntp && /^\d{4}-\d{2}-\d{2}( \d{2}:\d{2}(:\d{2})?)?$/.test(v)) TimeCtl.setTime(v); break;
        case "clipRec": Clip.paused = !v; break;
        case "dimActive": Picom.ruleProp(root.dimActiveMatch, "opacity", clamp(v, 0.3, 1)); break;
        case "dimInactive": Picom.ruleProp(root.dimInactiveMatch, "opacity", clamp(v, 0.3, 1)); break;
        case "animStyle": if (["slide", "fade", "zoom", "none"].indexOf(v) >= 0) root.animStyle = v; break;
        case "animSecs": root.animSecs = clamp(v, 0.1, 0.8); break;
        default:
            if (name.startsWith("mod.")) setModule(name.slice(4), v);
        }
    }

    function setting(m) {
        const k = String(m.k || ""), i = k.indexOf(".");
        if (i < 1) return;
        const ns = k.slice(0, i), name = k.slice(i + 1);
        if (ns === "s") setS(name, m.v);
        else if (ns === "p" || ns === "pg") setP(k, m.v);
        else if (ns === "x") setX(name, m.v);
    }

    // a.NAME
    readonly property var cleanWhat: ["tmp", "core", "cache", "trash", "all"]
    function action(id) {
        const a = String(id || "");
        if (a.startsWith("a.clean.")) { const w = a.slice(8); if (cleanWhat.indexOf(w) >= 0) Clean.clean(w); return; }
        switch (a) {
        case "a.reloadShell": Quickshell.reload(false); break;
        case "a.restartShell": Quickshell.reload(true); break;
        case "a.wallpaperRandom": Wallpaper.random(); break;
        case "a.notifsClear": Notifs.clear(); break;
        case "a.clipClear": Clip.clear(); break;
        case "a.shotRegion": Screenshot.region(); break;
        case "a.shotScreen": Screenshot.full(""); break;
        case "a.lockNow": Ui.lock(); break;
        case "a.kdcRestart": Kdc.restart(); break;
        case "a.lsScan": LocalSend.refresh(); break;
        case "a.lsRestart": LocalSend.restart(true); break;
        case "a.netScan": Net.rescan(); break;
        case "a.updatesCheck": Updates.check(); break;
        case "a.btScan": if (root.adapter) root.adapter.discovering = !root.adapter.discovering; break;
        case "a.obReload": Openbox.reconfigure(); break;
        case "a.picomStart": Picom.start(); break;
        case "a.picomReload": Picom.reloadPicom(); break;
        case "a.picomRestart": Picom.restart(); break;
        case "a.picomStop": Picom.stop(); break;
        case "a.animApply":
            Picom.animPreset(root.animStyle !== "" ? root.animStyle : root.animCurrent, root.animSecs, false);
            root.animStyle = "";
            break;
        }
    }
    // the settings pages ask the services to read again when they open: the same here when a browser opens the Settings tab
    function settingsOpened() {
        TimeCtl.refresh();
        if (Net.radio) Net.rescan();
        Picom.refresh();
        ObRc.refresh();
    }

    // ---------------------------------------------------------------- commands
    // a locked screen only takes these
    readonly property var whenLocked: ["volume", "volstep", "mute", "micmute", "media", "brightness"]

    function handle(m) {
        if (Lock.locked && whenLocked.indexOf(m.c) < 0) { Remote.toast("The screen is locked"); return; }
        switch (m.c) {
        case "volume": { const v = num(m.v); if (v !== null) Audio.setVolume(clamp(v, 0, 1)); break; }
        case "volstep": { const d = num(m.d); if (d !== null) Audio.setVolume(Audio.vol + clamp(d, -20, 20) / 100); break; }
        case "mute": Audio.toggleMute(); break;
        case "micmute": Audio.toggleMicMute(); break;
        case "brightness": { const v = num(m.v); if (v !== null) Brightness.set(clamp(v, 0, 1)); break; }
        case "media":
            if (!Media.active) { Remote.toast("No media player found"); break; }
            if (m.op === "toggle") Media.toggle();
            else if (m.op === "next") Media.next();
            else if (m.op === "prev") Media.prev();
            break;
        case "launch": {
            const e = Launcher.apps.find(x => x.id === m.id);
            if (e) Launcher.launch(e);
            break;
        }
        case "launcher": Launcher.toggleUi(); break;
        case "window": {
            const w = root.findWindow(m);
            if (!w) break;
            if (m.op === "show") Toplevels.activate(w);
            else if (m.op === "close") Toplevels.close(w);
            break;
        }
        case "toggle":
            if (m.what === "dnd") Notifs.toggleDnd();
            else if (m.what === "night") NightLight.toggle();
            else if (m.what === "caffeine") Caffeine.toggle();
            break;
        case "power":
            if (m.op === "lock") Ui.lock();
            else if (m.op === "suspend") Ui.suspend();
            else if (m.op === "logout") Ui.logout();
            else if (m.op === "reboot") Ui.reboot();
            else if (m.op === "shutdown") Ui.shutdown();
            break;
        case "refresh": Toplevels.refresh(); break;
        case "setting": root.setting(m); break;
        case "listop": root.listop(m); break;
        case "action": root.action(m.id); break;
        case "settingsopen": root.settingsOpened(); break;
        }
    }

    Connections {
        target: Remote
        function onCommand(m) { root.handle(m); }
    }
}
