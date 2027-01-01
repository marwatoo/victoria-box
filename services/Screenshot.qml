pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"

// Screenshots on X11: flameshot when it is installed (its own region picker with annotation tools), else scrot.
//   full   = the whole screen (every monitor together)
//   region = flameshot gui (pick a rectangle, draw on it, save / copy there)  |  scrot -s
// Files go to  $XDG_PICTURES_DIR/Screenshots  (default ~/Pictures/Screenshots). The options of the screenshot popup apply to full shots:
// delay, save to a file, copy to the clipboard (xclip).
// Screen recording: the whole screen with ffmpeg (x11grab) into $XDG_VIDEOS_DIR/Recordings; call record() again to stop.
Singleton {
    id: root

    property int delay: 0              // seconds before the shot
    property bool saveFile: true
    property bool toClipboard: true
    readonly property bool busy: false
    readonly property bool recording: recProc.running

    function full(output)  { run("full"); }
    function region()      { run("region"); }
    function cancel()      { Quickshell.execDetached(["pkill", "-x", "scrot"]); }

    function run(mode) {
        Ui.close();                                             // the popup must not end up in the picture
        if (!saveFile && !toClipboard) toClipboard = true;      // a shot has to go somewhere
        Quickshell.execDetached(["sh", "-c", script, "sh", mode, String(delay), saveFile ? "1" : "0", toClipboard ? "1" : "0"]);
    }

    readonly property string script: [
        'mode=$1; delay=$2; save=$3; clip=$4',
        'sleep 0.35',                                           // let the popup disappear
        'dir="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"',
        'if command -v flameshot >/dev/null 2>&1; then',
        '  if [ "$mode" = region ]; then exec flameshot gui -d $((delay * 1000)); fi',
        '  args="-d $((delay * 1000))"',
        '  [ "$clip" = 1 ] && args="$args -c"',
        '  if [ "$save" = 1 ]; then mkdir -p "$dir"; args="$args -p $dir"; fi',
        '  exec flameshot full $args',
        'fi',
        'if command -v scrot >/dev/null 2>&1; then',
        '  mkdir -p "$dir"; f="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"',
        '  if [ "$mode" = region ]; then scrot -s -d "$delay" "$f"; else scrot -d "$delay" "$f"; fi || exit 0',
        '  [ -f "$f" ] || exit 0',
        '  [ "$clip" = 1 ] && command -v xclip >/dev/null 2>&1 && xclip -selection clipboard -t image/png -i < "$f"',
        '  msg="$f"; [ "$save" = 1 ] || { rm -f "$f"; msg="Copied to the clipboard"; }',
        '  notify-send -a screenshot -i camera-photo "Screenshot" "$msg"',
        '  exit 0',
        'fi',
        'notify-send -a screenshot -u critical "Screenshot failed" "Install flameshot (or scrot)"'
    ].join("\n")

    // ---- screen recording
    function record() {
        if (recProc.running) { recProc.signal(15); return; }     // SIGTERM: ffmpeg finishes the file. Not SIGINT: after "qs &" it is ignored
        Ui.close();
        recProc.command = ["sh", "-c", recScript, "sh"];
        recProc.running = true;
    }
    readonly property string recScript: [
        'fail() { notify-send -a screenrecord -u critical "Recording failed" "$1"; exit 1; }',
        'command -v ffmpeg >/dev/null 2>&1 || fail "ffmpeg is not installed"',
        'sleep 0.35',
        'dir="${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings"',
        'mkdir -p "$dir" || fail "cannot create $dir"',
        'f="$dir/$(date +%Y-%m-%d_%H-%M-%S).mp4"',
        'size=$(xdpyinfo 2>/dev/null | awk \'/dimensions:/ {print $2; exit}\'); [ -n "$size" ] || size=1920x1080',
        'notify-send -a screenrecord "Recording started" "Click the red icon in the panel to stop"',
        'ffmpeg -loglevel error -y -f x11grab -framerate 30 -video_size "$size" -i "${DISPLAY:-:0}" -c:v libx264 -preset ultrafast -pix_fmt yuv420p "$f" </dev/null &',
        'pid=$!',
        'trap \'kill -TERM "$pid" 2>/dev/null\' INT TERM',        // pass the stop click on to ffmpeg
        'while kill -0 "$pid" 2>/dev/null; do wait "$pid"; done',  // let it finish the file
        '[ -s "$f" ] && notify-send -a screenrecord -i video-x-generic "Recording saved" "$f"',
        'exit 0'
    ].join("\n")
    Process { id: recProc }
}
