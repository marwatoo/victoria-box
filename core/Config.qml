pragma Singleton
import QtQuick
import Quickshell
import "../wm"

// Everything you may want to change, in one place.
Singleton {
    // ---- bar modules: remove a name to hide that module completely
    // (media, caffeine, shot, clip, notifs, nightlight, kdc, localsend, brightness, volume, bluetooth, keyboard, clock, battery, network, tray, power, privacy, updates, settings, sysmon, netspeed, vpn, weather, lock)
    // MARWATU adds: sysmon (CPU / RAM / temperature + popup), netspeed, vpn, weather, lock
    readonly property var modules: ["privacy", "updates", "media", "caffeine", "shot", "clip", "notifs", "nightlight", "kdc", "localsend",
                                    "sysmon", "netspeed", "vpn", "brightness", "volume", "bluetooth", "keyboard", "weather", "clock", "battery", "network", "tray",
                                    "quick", "qr", "lock", "power", "settings"]
    // new in 0.2 and OFF until you switch them on (settings window > Panel), so an upgrade does not fill your bar
    readonly property var modulesOptIn: ["sysmon", "netspeed", "weather", "lock", "quick", "qr"]
    // a module shows when it is listed here AND switched on (opt-in modules) / not switched off (all the others) in the settings window
    // right side of the panel, left to right; changed in Settings > Panel
    readonly property var rightDefault: ["media", "privacy", "caffeine", "shot", "clip", "nightlight", "notifs", "updates", "kdc", "localsend",
        "sysmon", "netspeed", "vpn", "brightness", "volume", "bluetooth", "keyboard", "weather", "battery", "network", "tray",
        "settings", "quick", "qr", "lock", "power", "clock"]
    readonly property var rightOrder: {
        const saved = Settings.rightOrder.filter(m => rightDefault.indexOf(m) >= 0);
        return saved.concat(rightDefault.filter(m => saved.indexOf(m) < 0));
    }
    function has(name) {
        if (modules.indexOf(name) < 0) return false;
        return modulesOptIn.indexOf(name) >= 0 ? Settings.modulesOn.indexOf(name) >= 0 : Settings.modulesOff.indexOf(name) < 0;
    }

    // ---- Openbox (core/Session.qml) and picom
    readonly property string wm: Session.wm
    readonly property string openboxDir: Quickshell.env("HOME") + "/.config/openbox"
    // the files of your Openbox setup that the Openbox pages of the settings window read and edit. rc.xml and menu.xml are started from
    // the system copy (/etc/xdg/openbox) the first time you change something; a copy of each file you change is kept as <name>.marwatu-bak
    property string openboxRc: openboxDir + "/rc.xml"
    property string openboxMenu: openboxDir + "/menu.xml"
    property string openboxAutostart: openboxDir + "/autostart"
    // the Openbox theme made from the shell's colour theme (OpenboxTheme.qml): ~/.themes/<name>/openbox-3/themerc, listed by obconf too
    property string openboxThemeName: "Victoria-Box"
    property string openboxThemeDir: Quickshell.env("HOME") + "/.themes"
    property string picomConf: Quickshell.env("HOME") + "/.config/picom/picom.conf"
    // what the bar starts if the built-in lock screen is switched off (Settings > Power & Battery > Lock screen)
    readonly property string x11LockCmd:
        "command -v xfce4-screensaver-command >/dev/null && exec xfce4-screensaver-command --lock; "
        + "command -v i3lock >/dev/null && exec i3lock; command -v slock >/dev/null && exec slock; "
        + "exec loginctl lock-session"

    // the external locker marwatu-xlock.py starts if the bar crashes while the built-in lock screen is up, and
    // the one used when the built-in one cannot grab the keyboard. It must work without a daemon: i3lock / slock / xsecurelock first.
    readonly property string x11FallbackLock:
        "command -v i3lock >/dev/null && exec i3lock -n -c 000000; command -v slock >/dev/null && exec slock; "
        + "command -v xsecurelock >/dev/null && exec xsecurelock; command -v xfce4-screensaver-command >/dev/null && exec xfce4-screensaver-command --lock; "
        + "exec loginctl lock-session"

    // ---- number of desktops shown in the panel: all the desktops of Openbox (Settings > Openbox > Desktops, or <desktops><number> in rc.xml)
    readonly property int tagCount: Openbox.tagCount

    // ---- desktops: labels shown instead of the Nerd Font icons (empty list = use the icons)
    // e.g. ["1","2","3","4","5","6","7","8","9"]  - handy when no Nerd Font v3 is installed
    readonly property var tagLabels: []

    // ---- keyboard layout names (as reported by marwatu-xkb.py) -> 2 letter code in the bar
    readonly property var keyboardCodes: ({ "french": "FR", "arabic (morocco)": "MA" })
    // layouts in the order the session switches through them (setxkbmap, see your autostart), for the keyboard popup:
    // code = the 2 letters shown in the bar, name = shown in the popup, sample = the first keys of the letter row
    readonly property var keyboardLayouts: [
        { code: "FR", name: "Français", sample: "A Z E R T Y U I O P" },
        { code: "MA", name: "العربية (المغرب)", sample: "ض ص ق ف غ ع ه خ ح ج" }
    ]
    readonly property string keyboardShortcut: "Caps Lock"       // what your session uses to switch (setxkbmap -option grp:caps_toggle)

    // ---- wallpaper setter
    //   empty = nitrogen (--save) or feh, whichever is installed. Your own command: %f is the picture, e.g. "feh --bg-fill %f"
    property string wallpaperCmd: ""
    // ---- wallpaper picker (qs ipc call panel toggle wallpaper)
    property string wallpaperDir: Settings.wallpaperDir !== "" ? Settings.wallpaperDir : Quickshell.env("HOME") + "/Pictures/Wallpapers"

    // ---- package updates (bar module "updates", settings popup). Empty = detect pacman / dnf / apt.
    // updateCmd: a command that prints one pending package per line; updateRunCmd: what "Update now" runs in the terminal
    property string updateCmd: ""
    property string updateRunCmd: ""

    // ---- privacy indicator ("privacy" in `modules`): apps to leave out, lower-case names as PipeWire reports them
    readonly property var privacyIgnore: []

    // ---- system monitor module ("sysmon" in `modules`)
    property int sysmonIntervalMs: 2000

    // ---- launcher
    // (foot is a Wayland terminal: a settings file from before Openbox that still says "foot -e" gets st instead)
    property var terminal: (Settings.terminal === "foot -e" ? "st -e" : Settings.terminal).split(" ").filter(s => s !== "")          // how apps with Terminal=true are started
    // typing "g something" in the launcher opens the URL ( %s = the search words )
    readonly property var webSearches: ({
        "g":  "https://duckduckgo.com/?q=%s",
        "yt": "https://www.youtube.com/results?search_query=%s",
        "w":  "https://en.wikipedia.org/w/index.php?search=%s"
    })

    // ---- power menu
    readonly property string lockCmd: x11LockCmd
    property bool lockBeforeSuspend: Settings.lockBeforeSuspend
    property int armTimeoutMs: 4000              // a "Confirm?" tile disarms itself after this long

    // ---- battery
    property int batteryWarn: Settings.batteryWarn                 // % : "Battery low"
    property int batteryCritical: Settings.batteryCritical              // % : sticky critical warning
    property int batterySuspend: Settings.batterySuspend               // % : suspend by itself (0 = never)
    property int chargeNotify: Settings.chargeNotify                 // % : tell me when charging reaches this (0 = off, e.g. 80)

    // ---- night light (empty latitude/longitude = use the fixed times)
    property string latitude: Settings.nlLat
    property string longitude: Settings.nlLon
    property string dayStart: Settings.nlDay
    property string nightStart: Settings.nlNight
    property int dayTemp: Settings.nlDayTemp
    property int nightTemp: 3500
    property int fadeSecs: Settings.nlFade

    // ---- phone (KDE Connect)
    property bool kdcEnabled: Settings.kdcEnabled   // switch in Settings > KDE Connect; uses xdotool and xclip
    property string kdcScript: Quickshell.shellPath("scripts/kdc.py")      // the kdc.py in this folder
    property var kdcArgs: []

    // ---- LocalSend: the bar module shows while Settings > LocalSend > "Enable LocalSend" is on (the daemon is localsend.py)
    property bool localsendEnabled: Settings.localsendEnabled

    // ---- Remote control: a browser as remote (media, volume, brightness, apps, windows, touchpad, keyboard, power)
    // remoteAvailable = false removes the feature completely (no page in Settings, nothing is started, remote.py never runs).
    // Otherwise it runs only while Settings > Remote control > "Enable remote control" is on (off by default).
    readonly property bool remoteAvailable: true
    property bool remoteEnabled: Settings.remoteEnabled
    property string remoteScript: Quickshell.shellPath("scripts/remote.py")
    property var remoteArgs: []              // extra arguments for remote.py, e.g. ["--host", "192.168.1.5"] to listen on one address only

    // ---- clipboard / notifications
    property bool clipPersist: Settings.clipPersist             // keep clipboard history on disk (plain text!) - off by default
    property int clipTtlHours: Settings.clipTtlHours                // unpinned entries older than this are dropped when loading (0 = keep)
    // entries matching one of these regular expressions are never recorded (tokens, keys...)
    readonly property var clipIgnore: ["^-----BEGIN [A-Z ]*PRIVATE KEY", "^WIFI:.*;;$", "^(ghp|gho|github_pat)_[A-Za-z0-9_]{20,}$", "^sk-[A-Za-z0-9_-]{20,}$"]
    property int clipMaxItems: Settings.clipMaxItems
    property int clipMaxChars: 30000             // one argument of a command is limited to ~128 KB (4 bytes x 30000)
    property int toastMs: Settings.toastMs

    // ---- emoji picker (qs ipc call panel toggle emoji)
    property int emojiCols: Settings.emojiCols                    // emojis per row
    property string emojiFont: "Noto Color Emoji"
    property int emojiMaxRecent: 36
    property bool emojiTones: Settings.emojiTones              // include skin-tone variants
    property bool emojiSimple: Settings.emojiSimple             // hide ZWJ sequences, flags and keycaps

    // ---- svg icons (launcher, tray, tray menus, notifications; see Icons.qml)
    // "auto" = draw svg files directly when Qt has its svg plugin (Debian: `apt install libqt6svg6`, Fedora: `dnf install qt6-qtsvg`), otherwise render each one to a
    // PNG first (needs rsvg-convert, inkscape or imagemagick: `apt install librsvg2-bin` / `dnf install librsvg2-tools`). "native" or "convert" forces one.
    property string svgMode: "auto"

    // foot colour section names: "auto" = ask `foot --version` (foot < 1.24 reads [colors], 1.24+ reads [colors-dark] / [colors-light])
    // "legacy" or "modern" forces one, if the detection ever guesses wrong
    property string footColorStyle: "auto"

    // ---- hotkeys list (qs ipc call panel toggle hotkeys): read from the <keyboard> section of rc.xml (openboxRc above)
    // a bind whose command contains the text on the left is shown with the name on the right (first match wins)
    readonly property var hotkeyAliases: [
        ["browsers.py", "Web Browsers"], ["fm.py", "File Manager"], ["emoji_tui", "Emoji Picker"],
        ["hotkeys", "Hotkeys"], ["btui.py", "Bluetooth"], ["thunar", "Thunar"], ["pavucontrol", "Volume Control"],
        ["flameshot", "Screenshot"]
    ]

    // ---- file manager (qs ipc call panel toggle files)
    property string filesStart: Settings.filesStart
    property bool filesHidden: Settings.filesHidden             // show dotfiles at start
    property string filesSort: Settings.filesSort            // name | size | mtime | ext
    // g + key jumps (gh, gd ...)
    readonly property var filesBookmarks: ({
        "h": "~", "d": "~/Downloads", "D": "~/Documents", "c": "~/.config", "p": "~/Pictures", "v": "~/Videos",
        "m": "~/Music", "r": "/", "t": "/tmp", "e": "/etc", "u": "/usr", "n": "/mnt"
    })

    // ---- YouTube picker (qs ipc call yt toggle, SUPER+CTRL+v)
    property int ytPerSource: 12                 // links listed per category (clipboard, each browser)

    // ---- YouTube downloader + converter (qs ipc call panel toggle ytdl): yt-dlp downloads, ffmpeg converts
    property string ytdlFolder: Settings.ytdlFolder !== "" ? Settings.ytdlFolder : Quickshell.env("HOME") + "/Videos"      // where the converted files go (editable in the popup)

    property int notifHistory: Settings.notifHistory
}
