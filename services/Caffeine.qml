pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// "Keep awake": while on, the screen does not blank / lock by idling.
// The screen saver and DPMS are switched off with xset (xset s off -dpms), and back on when you turn it off.
//   (xfce4-screensaver has its own idle timer: switch that one off in its settings if it still locks.)
// Toggle: panel icon (coffee cup) or  qs ipc call caffeine toggle
Singleton {
    id: root
    property bool on: false
    function toggle() { on = !on; }

    onOnChanged: {
        Quickshell.execDetached(["sh", "-c", on ? "xset s off -dpms" : "xset s on +dpms"]);
    }
}
