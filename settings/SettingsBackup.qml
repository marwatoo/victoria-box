pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "../wm"

// Settings backup: copies settings.json (shell settings) and your Openbox files (rc.xml, menu.xml, autostart) to a folder, and back.
//   export  ->  ~/marwatu-backup/<date-time>/  (and ~/marwatu-backup/latest points to it)
//   import  <-  any folder that holds settings.json and / or openbox/ (default: ~/marwatu-backup/latest)
// Importing replaces the values and files that the backup holds; everything else stays as it is.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string baseDir: home + "/marwatu-backup"
    property string importDir: baseDir + "/latest"
    property string message: ""
    property bool ok: true
    property bool busy: false

    function expand(p) { p = String(p).trim(); return p.startsWith("~") ? home + p.slice(1) : p; }

    // ------------------------------------------------------------------ export
    function exportNow() {
        if (exporter.running) return;
        busy = true; message = "";
        exporter.command = ["sh", "-c", [
            'set -e',
            'd="$1/$(date +%Y%m%d-%H%M%S)"',
            'mkdir -p "$d/openbox"',
            '[ -f "$2" ] && cp "$2" "$d/settings.json"',
            'for f in rc.xml menu.xml autostart; do [ -f "$3/$f" ] && cp "$3/$f" "$d/openbox/$f"; done',
            'rmdir "$d/openbox" 2>/dev/null || true',
            'ln -sfn "$d" "$1/latest"',
            'echo "$d"'
        ].join("\n"), "sh", baseDir, Store.dir + "/settings.json", Config.openboxDir];
        exporter.running = true;
    }
    Process {
        id: exporter
        stdout: StdioCollector {
            onStreamFinished: { root.ok = text.trim() !== ""; if (root.ok) { root.importDir = root.baseDir + "/latest"; root.message = "Saved to " + text.trim(); } }
        }
        onExited: code => { root.busy = false; if (code !== 0) { root.ok = false; root.message = "Could not write the backup (is " + root.baseDir + " writable?)"; } }
    }

    // ------------------------------------------------------------------ import
    function importNow(dir) {
        const d = expand(dir !== undefined ? dir : importDir);
        if (d === "") return;
        busy = true; message = "";
        importer.dir = d;
        if (reader.path === d + "/settings.json") reader.reload(); else reader.path = d + "/settings.json";
    }
    function copyOpenbox() {
        importer.command = ["sh", "-c", 'n=0; mkdir -p "$2"; for f in rc.xml menu.xml autostart; do [ -f "$1/openbox/$f" ] && cp "$1/openbox/$f" "$2/$f" && n=$((n+1)); done; echo $n',
                            "sh", importer.dir, Config.openboxDir];
        importer.running = true;
    }
    FileView {
        id: reader
        printErrors: false
        onLoaded: {
            let n = 0;
            try { n = Settings.importObject(JSON.parse(text())); }
            catch (e) { root.busy = false; root.ok = false; root.message = "settings.json in that folder is not valid"; return; }
            root.nSettings = n;
            root.copyOpenbox();
        }
        onLoadFailed: {
            // no settings.json there: a folder with only the openbox files is still a backup
            root.nSettings = 0;
            root.copyOpenbox();
        }
    }
    property int nSettings: 0
    Process {
        id: importer
        property string dir: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const files = parseInt(text.trim()) || 0;
                root.busy = false;
                if (files === 0 && root.nSettings === 0) { root.ok = false; root.message = "No backup found in " + importer.dir; return; }
                root.ok = true;
                root.message = "Imported " + root.nSettings + " shell settings" + (files > 0 ? " and " + files + " Openbox file" + (files === 1 ? "" : "s") : "");
                if (files > 0) { ObRc.refresh(); ObMenu.refresh(); Autostart.refresh(); Openbox.reconfigure(); }
            }
        }
    }
}
