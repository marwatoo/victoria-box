pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Wallpaper picker data + setter. Pictures come from Config.wallpaperDir (or the folder in the picker),
// the chosen one is remembered (Settings.wallpaper) and put back after a reboot.
// Setter: nitrogen (--save, so it comes back after a login) or feh, whichever is installed.
// Config.wallpaperCmd ( %f = the file ) replaces that choice.
Singleton {
    id: root

    readonly property string dir: (Config.wallpaperDir || "").replace(/^~/, Quickshell.env("HOME"))
    property var files: []
    property bool pendingRandom: false
    property bool restored: false

    function refresh() { if (!lister.running) lister.running = true; }

    // nitrogen or feh. `--save` / ~/.fehbg make it come back after a login.
    readonly property string x11Script: [
        'f="$1"; custom="$2"; restore="$3"',
        '[ -f "$f" ] || exit 0',
        'if [ -n "$custom" ]; then eval "$custom"; exit $?; fi',
        'if command -v nitrogen >/dev/null 2>&1; then exec nitrogen --set-zoom-fill --save "$f"; fi',
        'if command -v feh >/dev/null 2>&1; then exec feh --bg-fill "$f"; fi',
        '[ "$restore" = 1 ] || notify-send -a victoria-box -u critical "No wallpaper tool" "Install nitrogen or feh"'
    ].join("\n")

    function apply(path, restore) {
        if (!path) return;
        const custom = Config.wallpaperCmd !== "" ? Config.wallpaperCmd.replace(/%f/g, '"$1"') : "";
        Quickshell.execDetached(["sh", "-c", x11Script, "sh", path, custom, restore ? "1" : "0"]);
        if (!restore) Settings.set("wallpaper", path);
    }

    function random() {
        if (files.length === 0) { pendingRandom = true; refresh(); return; }
        let p = files[Math.floor(Math.random() * files.length)];
        if (files.length > 1 && p === Settings.wallpaper) p = files[(files.indexOf(p) + 1) % files.length];
        apply(p, false);
    }

    Process {
        id: lister
        command: ["sh", "-c", 'find -L "$1" -maxdepth 3 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" -o -iname "*.bmp" -o -iname "*.gif" \\) 2>/dev/null | sort', "sh", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                root.files = text.split("\n").filter(s => s !== "");
                if (root.pendingRandom) { root.pendingRandom = false; root.random(); }
            }
        }
    }

    // after a reboot: put the remembered one back (only when no wallpaper program is running yet)
    Connections {
        target: Settings
        function onLoadedChanged() {
            if (Settings.loaded && !root.restored && Settings.wallpaper !== "") {
                root.restored = true;
                root.apply(Settings.wallpaper, true);
            }
        }
    }
}
