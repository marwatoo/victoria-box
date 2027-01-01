pragma Singleton
import QtQuick
import Quickshell

// Settings you change in the settings popup (qs ipc call panel toggle settings), kept in
// ~/.local/state/victoria-box/settings.json. Config.qml still holds the things you edit by hand.
// Change a value with Settings.set("name", value): it is applied at once and saved a moment later.
Singleton {
    id: root

    property string theme: "vimix"            // see Theme.themeIds
    property var modulesOff: []               // bar modules hidden from the settings popup (names from Config.modules)
    property var rightOrder: []               // order of the right-side panel modules ([] = default)
    property var modulesOn: []                // opt-in modules (Config.modulesOptIn) that were switched on

    // music bar animation: shown while any media player (music or video in a browser) is playing
    property bool taskGroup: false           // window list: one button per application (its windows in a menu) instead of one per window
    property bool taskFollow: true           // window list: a click on a window of another desktop goes there first
    property bool musicBar: true
    property int musicBars: 4
    property real musicSpeed: 1.0             // 0.5 .. 2
    property string musicColor: "accent"      // accent | light | yellow | rainbow

    // power profile follows the charger
    property bool powerAuto: false
    property string powerPlugged: "balanced"  // balanced | performance
    property string powerBattery: "balanced"  // balanced | power-saver
    property int powerLow: 20                 // % : on battery at or below this -> power-saver (0 = off)

    property bool updatesOn: true
    property int updatesHours: 6

    property bool reloadToast: true           // "Config reloaded" notification after a reload
    property bool clipImages: true            // keep copied images in the clipboard history

    property string wallpaper: ""             // the one picked in the wallpaper popup

    // ---- added by the MARWATU settings window (defaults = what Config.qml used to hold)
    property string fontFamily: ""            // empty = Theme default (a Nerd Font)
    property int fontSize: 14
    property int radius: 6
    property int barHeight: 36
    property bool openboxFollowTheme: true    // OpenboxTheme makes the Openbox theme "Victoria-Box" from the colour theme and selects it
    property bool footFollowTheme: false      // FootTheme writes ~/.config/foot/theme.ini from the theme
    property bool footLive: true              // ... and recolours terminals that are already open
    property bool stFollowTheme: true         // StTheme writes $XDG_RUNTIME_DIR/st-theme from the theme
    property bool microFollowTheme: false     // MicroTheme writes ~/.config/micro/colorschemes/mango.micro from the theme
    property bool barTranslucent: false       // panel: see-through background
    property int barOpacity: 70               // ... how opaque it is then, 20..100 %
    property bool cleanCoreStartup: false     // Clean.qml: remove core dumps from the home folder at every start
    property string cardMode: "follow"        // popup cards: follow (the bar's opacity) | solid (100 %) | custom (cardOpacity)
    property int cardOpacity: 90              // ... used when cardMode is "custom", 20..100 %

    property bool clock24: true
    property bool clockSeconds: false
    property string dateFormat: "ddd d MMM"
    property string weekStart: "mon"          // mon | sun

    property int volumeStep: 5                // percent, for `qs ipc call audio up | down`

    property bool dndSchedule: false          // do not disturb on a daily schedule (Notifs.qml)
    property string dndFrom: "22:00"
    property string dndTo: "07:00"
    property bool notifGroup: false           // notification center: group by app
    property bool lockNotifs: true            // lock screen: unread notification count (and names)
    property bool lockNotifNames: true        // ... with the app names; off = the count only. Content is never shown
    property bool lockShowMedia: true         // lock screen: media controls while something plays
    property bool lockShowBattery: true       // lock screen: battery level

    property int toastMs: 6000
    property int maxToasts: 4
    property string toastPosition: "top-right"    // top-left | top-right | bottom-left | bottom-right
    property int notifHistory: 100

    property int batteryWarn: 15
    property int batteryCritical: 5
    property int batterySuspend: 3
    property int chargeNotify: 0
    property bool lockBeforeSuspend: true

    // ---- built-in lock screen (Lock.qml)
    property bool lockBuiltin: true           // false = use an external locker (Config.lockCmd)
    property int lockIdleMin: 5               // lock after this many idle minutes (0 = never)
    property bool lockOnLogind: true          // react to `loginctl lock-session`, suspend and lid close
    property bool lockWallpaper: true         // show the picked wallpaper behind the clock
    property bool lockBlur: true              // ... blurred
    property string lockImage: ""             // a picture of your own for the lock screen (empty = the wallpaper)
    property int lockBlurAmount: 70           // 0..100
    property int lockDim: 60                  // 0..100: how much the tint covers the picture (100 = solid colour)
    property string lockTint: ""              // #rrggbb tint / background colour (empty = the theme background)
    property bool lockShowClock: true
    property int lockClockSize: 112
    property bool lockClockBold: true
    property bool lockClockSeconds: false
    property string lockClockColor: ""        // empty = the theme's strong text colour
    property bool lockShowDate: true
    property string lockDateFormat: "dddd, d MMMM"
    property string lockTextColor: ""         // date, user name, hints. Empty = the theme text colour
    property bool lockShowAvatar: true        // ~/.face.icon
    property int lockAvatarSize: 84
    property bool lockShowUser: true
    property string lockHint: "Password"      // text in the empty password field
    property bool lockShowBottom: true        // keyboard layout, battery, suspend / reboot / shut down

    // ---- desktops in the panel (Settings > Panel > Desktops). "" = the default for that tag.
    property var tagIcons: ["", "", "", "", "", "", "", "", "", "","",""]     // a glyph, or its code point (f0f94, U+F0F94, 0xf0f94)
    property var tagNames: ["", "", "", "", "", "", "", "", "", "","",""]     // short name, e.g. "web"
    property string tagDisplay: "auto"        // auto = icon on used tags, number on empty ones | icon | name | both

    // ---- brightness
    property bool briSmooth: true             // fade the backlight to the new value instead of jumping
    property int briStep: 5                   // percent per key press / wheel notch

    // ---- extra bar modules
    property string weatherCity: ""           // empty = wttr.in guesses from your IP address
    property string weatherUnits: "m"         // m = metric, u = US units
    property int weatherMinutes: 30
    property bool netspeedBits: false         // show Mbit/s instead of MB/s

    // ---- theme follows sunrise / sunset (ThemeSchedule.qml, uses the night light schedule)
    property bool themeAuto: false
    property string themeDay: "vimixlight"
    property string themeNight: "vimix"

    property string nlLat: ""
    property string nlLon: ""
    property string nlDay: "07:00"
    property string nlNight: "19:30"
    property int nlDayTemp: 6500
    property int nlFade: 1800

    property bool clipPersist: false
    property int clipTtlHours: 24
    property int clipMaxItems: 60

    property string terminal: "st -e"
    property string wallpaperDir: ""
    property string wallpaperTransition: "fade"   // (kept for old settings files; nothing uses it on X11)
    property real wallpaperDuration: 1.2
    property string filesStart: "~"
    property bool filesHidden: false
    property string filesSort: "name"
    property int emojiCols: 8
    property bool emojiTones: false
    property bool emojiSimple: false
    property string ytdlFolder: ""
    property bool kdcEnabled: true

    // ---- LocalSend (LocalSend.qml + localsend.py). Off until switched on in Settings > LocalSend
    property bool localsendEnabled: false
    property string localsendAlias: ""        // name other devices see (empty = this computer's host name)
    property int localsendPort: 53317         // the LocalSend default; change it only when the LocalSend app runs on this computer too
    property bool localsendHttps: true        // encrypted transfers (needs openssl once, to make this computer's certificate)
    property string localsendDir: ""          // where received files go (empty = ~/Downloads)
    property string localsendPin: ""          // empty = anyone on the network may ask to send you something; otherwise they must type it
    property string localsendAccept: "ask"    // ask | auto (save what is sent without asking, a PIN is still checked)

    // ---- Remote control: a browser on the network as remote (Remote.qml + remote.py + remote/RemoteBridge.qml). Off until switched on in Settings > Remote control
    property bool remoteEnabled: false
    property int remotePort: 8765
    property bool remoteHttps: false          // HTTPS with a self-signed certificate (needs openssl once); plain HTTP otherwise

    // time shown in the bar, from the two clock settings
    readonly property string timeFormat: (clock24 ? "HH:mm" : "h:mm") + (clockSeconds ? ":ss" : "") + (clock24 ? "" : " AP")

    readonly property var keys: ["theme", "rightOrder", "modulesOff", "modulesOn", "taskGroup", "taskFollow", "musicBar", "musicBars", "musicSpeed", "musicColor", "powerAuto",
                                 "powerPlugged", "powerBattery", "powerLow", "updatesOn", "updatesHours", "reloadToast",
                                 "clipImages", "wallpaper",
                                 "fontFamily", "fontSize", "radius", "barHeight", "openboxFollowTheme", "footFollowTheme", "footLive",
                                 "stFollowTheme", "microFollowTheme", "barTranslucent", "barOpacity", "cardMode", "cardOpacity", "cleanCoreStartup",
                                 "clock24", "clockSeconds", "dateFormat", "weekStart", "volumeStep",
                                 "dndSchedule", "dndFrom", "dndTo", "notifGroup", "lockNotifs", "lockNotifNames", "lockShowMedia", "lockShowBattery",
                                 "toastMs", "maxToasts", "toastPosition", "notifHistory",
                                 "batteryWarn", "batteryCritical", "batterySuspend", "chargeNotify", "lockBeforeSuspend",
                                 "lockBuiltin", "lockIdleMin", "lockOnLogind", "lockWallpaper", "lockBlur",
                                 "lockImage", "lockBlurAmount", "lockDim", "lockTint", "lockShowClock", "lockClockSize", "lockClockBold",
                                 "lockClockSeconds", "lockClockColor", "lockShowDate", "lockDateFormat", "lockTextColor", "lockShowAvatar",
                                 "lockAvatarSize", "lockShowUser", "lockHint", "lockShowBottom",
                                 "briSmooth", "briStep", "weatherCity", "weatherUnits", "weatherMinutes", "netspeedBits",
                                 "themeAuto", "themeDay", "themeNight", "nlLat", "nlLon", "nlDay", "nlNight", "nlDayTemp", "nlFade",
                                 "clipPersist", "clipTtlHours", "clipMaxItems",
                                 "terminal", "wallpaperDir", "wallpaperTransition", "wallpaperDuration",
                                 "filesStart", "filesHidden", "filesSort", "emojiCols", "emojiTones", "emojiSimple",
                                 "ytdlFolder", "kdcEnabled", "tagIcons", "tagNames", "tagDisplay",
                                 "localsendEnabled", "localsendAlias", "localsendPort", "localsendHttps", "localsendDir", "localsendPin", "localsendAccept",
                                 "remoteEnabled", "remotePort", "remoteHttps"]

    property var defaults: ({})               // the values above before settings.json was read
    Component.onCompleted: defaults = snapshot()
    // settings window > System > Reset (the picked wallpaper stays)
    function resetAll() {
        for (const k of keys) if (k !== "wallpaper" && defaults[k] !== undefined) root[k] = defaults[k];
        saveTimer.restart();
    }

    property bool loaded: false

    function set(key, value) {
        if (keys.indexOf(key) < 0) return;
        root[key] = value;
        if (loaded) saveTimer.restart();
    }

    // put some keys back to their defaults (Settings window > "Reset this page")
    function resetKeys(list) {
        for (const k of list) if (keys.indexOf(k) >= 0 && defaults[k] !== undefined) root[k] = defaults[k];
        saveTimer.restart();
    }
    // apply a settings.json object read from a backup: only the keys this version knows, nothing else
    function importObject(o) {
        let n = 0;
        for (const k of keys) if (o[k] !== undefined && o[k] !== null) { root[k] = o[k]; n++; }
        saveTimer.restart();
        return n;
    }

    function snapshot() {
        const o = {};
        for (const k of keys) o[k] = root[k];
        return o;
    }

    StateFile {
        id: file
        name: "settings.json"
        onLoaded: {
            try {
                const o = JSON.parse(text());
                for (const k of root.keys) if (o[k] !== undefined && o[k] !== null) root[k] = o[k];
            } catch (e) { }
            root.loaded = true;
        }
        onLoadFailed: root.loaded = true
    }
    Timer { id: saveTimer; interval: 400; onTriggered: file.save(root.snapshot()) }
}
