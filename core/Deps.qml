pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// Looks for the programs the shell relies on and tells you once, at startup, what is missing. Install hints use the package
// manager found on this machine (apt, dnf or pacman).
Singleton {
    id: root

    // Openbox itself is talked to through python3 + libX11 (scripts/marwatu-ob.py): no xdotool / wmctrl / xprop needed for that
    readonly property var required: ["openbox", "nmcli", "notify-send", "python3"]
    readonly property var optional: ["picom", "flameshot", "scrot", "nitrogen", "feh", "setxkbmap", "xset", "redshift", "xclip", "xdotool", "obconf", "brightnessctl", "systemctl", "loginctl",
                                     "powerprofilesctl", "upower", "bluetoothctl", "wpctl", "xdg-open", "curl", "sqlite3", "celluloid", "yt-dlp", "ffmpeg", "ffprobe",
                                     "dbus-monitor", "systemd-inhibit", "openssl"]

    // screen lockers that can stand in for the built-in lock screen
    readonly property var lockers: ["xfce4-screensaver-command", "i3lock", "slock"]

    // ---- package names. A program not listed in a table is its own package.
    // Debian 13 (trixie):  sudo apt install <package>
    readonly property var debPackage: ({
        "nmcli": "network-manager", "notify-send": "libnotify-bin",
        "systemctl": "systemd", "loginctl": "systemd", "powerprofilesctl": "power-profiles-daemon",
        "bluetoothctl": "bluez", "wpctl": "wireplumber", "xdg-open": "xdg-utils", "ffprobe": "ffmpeg",
        "dbus-monitor": "dbus-bin", "systemd-inhibit": "systemd",
        "setxkbmap": "x11-xkb-utils", "xset": "x11-xserver-utils",
        "rsvg-convert": "librsvg2-bin", "qmllint": "qt6-declarative-dev-tools"
    })
    // Fedora:  sudo dnf install <package>
    readonly property var rpmPackage: ({
        "nmcli": "NetworkManager", "notify-send": "libnotify",
        "systemctl": "systemd", "loginctl": "systemd", "powerprofilesctl": "power-profiles-daemon",
        "bluetoothctl": "bluez", "wpctl": "wireplumber", "xdg-open": "xdg-utils", "sqlite3": "sqlite",
        "ffmpeg": "ffmpeg-free", "ffprobe": "ffmpeg-free", "dbus-monitor": "dbus-tools", "systemd-inhibit": "systemd",
        "setxkbmap": "setxkbmap", "xset": "xorg-x11-server-utils",
        "rsvg-convert": "librsvg2-tools", "qmllint": "qt6-qtdeclarative-devel"
    })
    // Arch:  sudo pacman -S <package>
    readonly property var archPackage: ({
        "nmcli": "networkmanager", "notify-send": "libnotify",
        "systemctl": "systemd", "loginctl": "systemd", "systemd-inhibit": "systemd", "powerprofilesctl": "power-profiles-daemon",
        "bluetoothctl": "bluez-utils", "wpctl": "wireplumber", "xdg-open": "xdg-utils", "sqlite3": "sqlite", "ffprobe": "ffmpeg",
        "dbus-monitor": "dbus", "setxkbmap": "xorg-setxkbmap", "xset": "xorg-xset",
        "rsvg-convert": "librsvg", "qmllint": "qt6-declarative", "python3": "python"
    })
    // notes for the programs that no package provides
    readonly property var note: ({})

    property string manager: ""           // apt | dnf | pacman | "" (not known yet)
    readonly property var table: manager === "dnf" ? rpmPackage : manager === "pacman" ? archPackage : debPackage
    readonly property string installPrefix: manager === "dnf" ? "sudo dnf install " : manager === "pacman" ? "sudo pacman -S " : "sudo apt install "

    function packageOf(prog) { return table[prog] !== undefined ? table[prog] : prog; }
    function installHint(prog) {
        if (note[prog] !== undefined) return note[prog];
        const p = packageOf(prog);
        return p === "" ? "" : installPrefix + p;
    }
    // one install line for a list of programs (duplicates and programs without a package left out)
    function installCommand(list) {
        const seen = {}, out = [];
        for (const prog of list) {
            if (note[prog] !== undefined) continue;
            const p = packageOf(prog);
            if (p !== "" && !seen[p]) { seen[p] = true; out.push(p); }
        }
        return out.length ? installPrefix + out.join(" ") : "";
    }

    property bool checked: false          // the start-up check has finished
    property var missing: []              // required programs not found
    property var missingOptional: []
    property bool noLocker: false
    function recheck() { if (!probe.running) probe.running = true; }       // Settings > System > Diagnostics > Check again

    Process {
        id: probe
        running: true
        command: ["sh", "-c", [
            "for m in apt dnf pacman; do command -v $m >/dev/null 2>&1 && { echo \"P:$m\"; break; }; done",
            "for t in " + root.required.join(" ") + "; do command -v $t >/dev/null 2>&1 || echo \"R:$t\"; done",
            "for t in " + root.optional.join(" ") + "; do command -v $t >/dev/null 2>&1 || echo \"O:$t\"; done",
            "for t in " + root.lockers.join(" ") + "; do command -v $t >/dev/null 2>&1 && exit 0; done; echo L:none"
        ].join("\n")]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n").map(s => s.trim()).filter(s => s !== "");
                const pm = lines.find(l => l.startsWith("P:"));
                root.manager = pm ? pm.slice(2) : "apt";
                root.missing = lines.filter(l => l.startsWith("R:")).map(l => l.slice(2));
                root.missingOptional = lines.filter(l => l.startsWith("O:")).map(l => l.slice(2));
                // the built-in lock screen needs an external locker only as the fallback if the panel dies while locked
                root.noLocker = lines.indexOf("L:none") >= 0;
                root.checked = true;
                if (root.missing.length > 0 || root.noLocker) {
                    console.warn("victoria-box: missing programs:", root.missing.join(", "), root.noLocker ? "(no screen locker)" : "");
                    warn.start();
                }
                if (root.missingOptional.length > 0)
                    console.warn("victoria-box: optional programs not found:", root.missingOptional.join(", "));
            }
        }
    }
    Timer {                                // wait until the notification server is up
        id: warn
        interval: 4000
        onTriggered: {
            const what = root.missing.concat(root.noLocker ? ["a screen locker"] : []).join(", ");
            Quickshell.execDetached(["notify-send", "-a", "victoria-box", "-u", "critical",
                                     "Missing programs", "Some shell features will not work: " + what]);
        }
    }
}
