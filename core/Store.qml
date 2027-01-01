pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Where the shell keeps its state (~/.local/state/victoria-box). The folder is private (0700), so every
// file inside it (clipboard history, notifications...) is unreadable by other users.
Singleton {
    id: root

    // "file://" url of a path (spaces, # and ? escaped) for Image sources
    function fileUrl(p) { return "file://" + encodeURI(p).replace(/#/g, "%23").replace(/\?/g, "%3F"); }

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/victoria-box"

    // false until the folder exists (and the carry-over, if any, is done): StateFile waits for it, so nothing is read too early
    property bool ready: false

    Process {
        running: true
        command: ["sh", "-c", 'mkdir -p "$1" && chmod 700 "$1"', "sh", root.dir]
        onExited: root.ready = true
    }
}
