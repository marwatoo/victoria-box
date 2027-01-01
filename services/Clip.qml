pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Clipboard history: xclip, polled by marwatu-clipwatch.sh (xdotool pastes). If you also run an X11 clipboard manager
// (parcellite ...), switch it off in Settings > Openbox > Startup.
//
// The watcher prints every change followed by an ASCII record separator (0x1e) so multi-line text arrives in one piece.
// History is saved to ~/.local/state/victoria-box/clipboard.json (mode 600) so it survives a restart of
// the panel / the session (the state folder is private, mode 700); set `persist: false` to keep it in memory only. Clipboard managers can't tell
// passwords apart - use "pause" before copying secrets.
// "Clear" also empties the saved file (pinned entries stay).
//
// The clipboard belongs to the app that copied: when that app closes, the clipboard is emptied. The watcher reports that as an
// empty record, and we then put the newest entry back, so the last copy survives its source.
Singleton {
    id: root

    property int maxItems: Config.clipMaxItems   // unpinned entries kept
    property int maxChars: Config.clipMaxChars   // longer clips are ignored (they are re-copied through one command argument, limited to ~128 KB)
    property bool persist: Config.clipPersist   // keep the history on disk (Config.clipPersist)
    property bool paused: false          // true = stop recording
    property string error: ""
    property real skipUntil: 0           // nothing is recorded until this time (ms): the QR popup copies Wi-Fi passwords
    function skipFor(ms) { skipUntil = Date.now() + ms; }

    // newest first: {text, pinned, ts}
    property var items: []

    readonly property int count: items.length

    // ------------------------------------------------------------ persistence
    property bool loaded: false

    onItemsChanged: if (loaded && persist) saveTimer.restart()
    Timer {
        id: saveTimer
        interval: 800
        onTriggered: file.save(root.items)       // FileView write: no command line, so no 128 KB limit
    }
    StateFile {
        id: file
        name: "clipboard.json"
        onLoaded: {
            try {
                if (!root.persist) throw "persistence off";           // do not read an old file either; it is wiped below
                const saved = JSON.parse(text());
                // anything copied before the file was read stays on top
                const have = {};
                for (const i of root.items) have[i.text] = true;
                const old = saved.filter(i => i && typeof i.text === "string" && !have[i.text])
                                 .map(i => ({ text: i.text, pinned: !!i.pinned, ts: i.ts || 0, image: typeof i.image === "string" ? i.image : "" }))
                                 .filter(i => i.pinned || Config.clipTtlHours <= 0 || Date.now() - i.ts < Config.clipTtlHours * 3600000);
                root.items = root.items.concat(old);
            } catch (e) { }
            if (!root.persist) file.saveText("[]");                    // persistence off: remove what an older version saved
            root.loaded = true;
        }
        onLoadFailed: root.loaded = true
    }

    // ---------------------------------------------------------------- actions
    // images (copied pictures, screenshots) are kept as files here; the entry has `image` = the file
    readonly property string imgDir: Quickshell.env("HOME") + "/.cache/victoria-box/clip"

    function dropFiles(gone) {
        const files = gone.filter(i => i.image && i.image.indexOf(imgDir + "/") === 0).map(i => i.image);
        if (files.length > 0) Quickshell.execDetached(["rm", "-f"].concat(files));
    }

    function add(text, image) {
        if (Date.now() < skipUntil) { if (image) Quickshell.execDetached(["rm", "-f", image]); return; }
        if (paused || text.trim() === "" || text.length > maxChars) return;
        if (!image) for (const re of Config.clipIgnore) { try { if (new RegExp(re).test(text.trim())) return; } catch (e) { } }
        const old = items.find(i => i.text === text);
        const entry = { text: text, pinned: old ? old.pinned : false, ts: Date.now(), image: image || "" };
        const rest = items.filter(i => i.text !== text);
        let list = [entry].concat(rest);
        // trim the oldest unpinned entries (and delete their picture files)
        let unpinned = 0;
        list = list.filter(i => i.pinned || ++unpinned <= maxItems);
        dropFiles(rest.filter(i => list.indexOf(i) < 0));
        items = list;
    }

    // a copied picture: the watcher below saved it as <hash>.img
    function addImage(path) {
        if (!Settings.clipImages || path.indexOf(imgDir + "/") !== 0) return;
        const base = path.slice(path.lastIndexOf("/") + 1).replace(/\.img$/, "");
        add("Image " + base.slice(0, 8), path);
    }

    // put an entry back on the clipboard (it moves to the top via the watcher)
    function copy(text) {
        Quickshell.execDetached(["sh", "-c", "printf %s \"$1\" | xclip -selection clipboard -i >/dev/null 2>&1", "sh", text]);
    }

    // put a history entry (text or picture) back on the clipboard
    function copyItem(it) {
        if (it.image) Quickshell.execDetached(["sh", "-c", 'xclip -selection clipboard -t image/png -i < "$1" >/dev/null 2>&1', "sh", it.image]);
        else copy(it.text);
    }
    // copy it and press the paste keys in the focused window (needs `xdotool`).
    // plain = Ctrl+Shift+V (plain text in browsers, GTK / Qt apps and most terminals), else Ctrl+V
    function paste(it, plain) {
        copyItem(it);
        Ui.close();
        const tool = "xdotool";
        const keys = plain ? "xdotool key --clearmodifiers ctrl+shift+v" : "xdotool key --clearmodifiers ctrl+v";
        Quickshell.execDetached(["sh", "-c",
            "sleep 0.3; command -v " + tool + " >/dev/null 2>&1 && " + keys
            + ' || notify-send -a victoria-box "Paste needs ' + tool + '" "Install ' + tool + ' to paste straight from the clipboard history"']);
    }

    function togglePin(text) {
        items = items.map(i => i.text === text ? Object.assign({}, i, { pinned: !i.pinned }) : i);
    }
    function remove(text)  { dropFiles(items.filter(i => i.text === text)); items = items.filter(i => i.text !== text); }
    function clear()       { dropFiles(items.filter(i => !i.pinned)); items = items.filter(i => i.pinned); }     // pinned entries survive
    function togglePause() { paused = !paused; }

    // --------------------------------------------------------------- watcher
    Process {
        id: watch
        // each record: <state> 0x1f <text> 0x1e. State is data | sensitive (password managers) | nil (cleared)
        command: ["sh", Quickshell.shellPath("scripts/marwatu-clipwatch.sh"), "text"]
        stdout: SplitParser {
            splitMarker: "\x1e"
            onRead: data => {
                root.error = "";
                const cut = data.indexOf("\x1f");
                const state = cut >= 0 ? data.slice(0, cut) : "data";
                const text = cut >= 0 ? data.slice(cut + 1) : data;
                if (text === "") {
                    // an image was copied (no text): leave it alone. Otherwise the clipboard was emptied (usually: the source app closed)
                    if (state === "image") restore.stop();
                    else if (root.items.length > 0 && !root.paused) restore.restart();
                } else {
                    restore.stop();                       // somebody copied something new meanwhile
                    if (state !== "sensitive") root.add(text);
                }
            }
        }
        stderr: SplitParser {
            onRead: data => { if (data.indexOf("not found") >= 0) root.error = "xclip is not installed (" + Deps.installHint("xclip") + ")"; }
        }
        onExited: code => {
            if (root.error === "") root.error = "clipboard watcher stopped (exit " + code + ")";
            retry.restart();
        }
    }
    // short delay: some apps clear the clipboard right before setting a new value
    Timer {
        id: restore
        interval: 250
        onTriggered: if (root.items.length > 0 && !root.paused) root.copyItem(root.items[0])
    }
    // the watcher exits when the X server restarts or the first selection is empty: just start it again
    Timer {
        id: retry
        interval: 5000
        onTriggered: if (!watch.running && root.error.indexOf("not installed") < 0) watch.running = true
    }

    // ---- pictures: each copy of an image is saved as ~/.cache/victoria-box/clip/<hash>.img (max 12 MB)
    Process {
        id: imageWatch
        command: ["sh", Quickshell.shellPath("scripts/marwatu-clipwatch.sh"), "image", root.imgDir]
        stdout: SplitParser {
            splitMarker: "\x1e"
            onRead: data => root.addImage(data.trim())
        }
        onExited: code => { if (Settings.clipImages && code !== 127) imgRetry.restart(); }
    }
    Timer {
        id: imgRetry
        interval: 5000
        onTriggered: if (Settings.clipImages && !imageWatch.running) imageWatch.running = true
    }
    function syncImages() { imageWatch.running = Settings.clipImages; }
    Connections {
        target: Settings
        function onClipImagesChanged() { root.syncImages(); }
    }

    Component.onCompleted: {
        // old picture files: all of them when the history is not kept, else the ones older than 30 days
        Quickshell.execDetached(["sh", "-c",
            'mkdir -p "$1" && chmod 700 "$1"; if [ "$2" = 1 ]; then find "$1" -type f -mtime +30 -delete; else find "$1" -type f -delete; fi',
            "sh", imgDir, persist ? "1" : "0"]);
        watch.running = true;
        syncImages();
    }
}
