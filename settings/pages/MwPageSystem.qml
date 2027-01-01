import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../core"
import "../../services"
import ".."
import "../components"
import "../../themes"
import "../../wm"

MwPage {
    id: page

    property bool armShell: false
    Timer { id: disarm; interval: 4000; onTriggered: { page.armShell = false; } }

    // The bigscreen shell is another Quickshell config (~/.config/quickshell/bigscreen). Offered only when its shell.qml exists.
    property bool hasBigscreen: false
    FileView {
        id: bigscreenFile
        path: Quickshell.env("HOME") + "/.config/quickshell/bigscreen/shell.qml"
        printErrors: false
        onLoaded: page.hasBigscreen = true
        onLoadFailed: page.hasBigscreen = false
    }
    onVisibleChanged: if (visible) bigscreenFile.reload()
    // Starts bigscreen after this shell has exited (so the two never fight over notifications or the lock), then quits.
    function switchToBigscreen() {
        Quickshell.execDetached(["sh", "-c", "sleep 0.7; exec setsid qs -c bigscreen >/dev/null 2>&1"]);
        Qt.quit();
    }

    MwGroup {
        title: "Package updates"

        MwSwitchRow {
            title: "Check for updates"
            subtitle: "The bar shows a badge while updates are waiting"
            checked: Settings.updatesOn
            onToggled: v => Settings.set("updatesOn", v)
        }
        MwSegRow {
            visible: Settings.updatesOn
            title: "Check every"
            options: [{ v: 1, label: "1 h" }, { v: 3, label: "3 h" }, { v: 6, label: "6 h" }, { v: 12, label: "12 h" }, { v: 24, label: "24 h" }]
            current: Settings.updatesHours
            onPicked: v => Settings.set("updatesHours", v)
        }
        MwInfoRow {
            title: "Status"
            value: Updates.checking ? "Checking…"
                 : Updates.unsupported ? "No supported package manager"
                 : Updates.lastChecked === 0 ? "First check runs shortly after start-up"
                 : Updates.count + " update" + (Updates.count === 1 ? "" : "s") + " (" + Updates.manager + "), "
                   + Qt.formatDateTime(new Date(Updates.lastChecked), "HH:mm")
        }
        MwRow {
            title: "Now"
            MwButton { text: "Check"; icon: Theme.icRefresh; onClicked: Updates.check() }
            MwButton { text: "Update"; icon: Theme.icDownload; kind: "suggested"; enabled: Updates.count > 0; onClicked: Updates.upgrade() }
        }
    }

    MwGroup {
        title: "Openbox and picom"
        description: "Openbox is configured in place: rc.xml, menu.xml and the autostart script are edited by the Openbox pages of this window (a copy of each file you change is kept as <name>.marwatu-bak)."
        MwInfoRow { title: "Window manager"; value: Openbox.online ? (Openbox.wmName !== "" ? Openbox.wmName : "answering") : "not answering"; valueColor: Openbox.isOpenbox ? Theme.green : Theme.red
                    subtitle: Openbox.online && !Openbox.isOpenbox ? "Another window manager is running: desktops, shortcuts and the theme only work with Openbox" : "" }
        MwInfoRow { title: "rc.xml"; value: Config.openboxRc.replace(Quickshell.env("HOME"), "~"); valueColor: ObRc.missing ? Theme.red : Theme.dim }
        MwInfoRow { title: "menu.xml"; value: Config.openboxMenu.replace(Quickshell.env("HOME"), "~"); valueColor: ObMenu.missing ? Theme.red : Theme.dim }
        MwInfoRow { title: "autostart"; value: Autostart.file.replace(Quickshell.env("HOME"), "~") }
        MwInfoRow { title: "Openbox theme"; value: ObRc.theme.name !== "" ? ObRc.theme.name : "default" }
        MwInfoRow { title: "picom config"; value: Picom.conf; valueColor: Picom.missing ? Theme.yellow : Theme.dim }
        MwRow {
            title: "Apply"
            MwButton { text: "Read everything again"; onClicked: { ObRc.refresh(); ObMenu.refresh(); Autostart.refresh(); Picom.refresh(); } }
            MwButton { text: "Reload Openbox"; onClicked: Openbox.reconfigure() }
            MwButton { text: "Restart Openbox"; onClicked: Openbox.restart() }
            MwButton { text: "Reload picom"; onClicked: Picom.reloadPicom() }
        }
    }

    MwGroup {
        title: "Diagnostics"
        description: "What the shell found at start-up. Install hints use the package manager of this machine (apt, dnf or pacman)."

        MwInfoRow {
            title: "Status"
            value: !Deps.checked ? "Checking…"
                 : (Deps.missing.length === 0 && !Deps.noLocker) ? "All required programs found"
                 : Deps.missing.length + " required program" + (Deps.missing.length === 1 ? "" : "s") + " missing"
            valueColor: !Deps.checked ? Theme.dim : (Deps.missing.length === 0 && !Deps.noLocker ? Theme.green : Theme.red)
        }
        Repeater {
            model: Deps.missing
            delegate: MwInfoRow {
                required property string modelData
                title: modelData
                subtitle: "Required"
                value: Deps.installHint(modelData)
                valueColor: Theme.red
            }
        }
        Repeater {
            model: Deps.missingOptional
            delegate: MwInfoRow {
                required property string modelData
                title: modelData
                subtitle: "Optional"
                value: Deps.installHint(modelData)
            }
        }
        MwRow {
            visible: Deps.missing.length > 0 || Deps.missingOptional.length > 0
            title: "Install"
            subtitle: "Copies one " + (Deps.manager === "dnf" ? "dnf" : Deps.manager === "pacman" ? "pacman" : "apt") + " command to the clipboard"
            MwButton {
                visible: Deps.missing.length > 0
                text: "Required"
                kind: "suggested"
                onClicked: Clip.copy(Deps.installCommand(Deps.missing))
            }
            MwButton {
                visible: Deps.missingOptional.length > 0
                text: "Everything"
                onClicked: Clip.copy(Deps.installCommand(Deps.missing.concat(Deps.missingOptional)))
            }
        }
        MwRow {
            title: "Check again"
            MwButton { text: "Check"; icon: Theme.icRefresh; onClicked: Deps.recheck() }
        }
    }

    MwGroup {
        title: "Programs"
        description: "The shell checks at start-up which programs it can use."

        MwInfoRow {
            title: "Missing (needed)"
            value: Deps.missing.length ? Deps.missing.join(", ") : "none"
            valueColor: Deps.missing.length ? Theme.red : Theme.green
        }
        MwInfoRow { title: "Not installed (optional)"; subtitle: Deps.missingOptional.length ? Deps.missingOptional.join(", ") : ""; value: Deps.missingOptional.length ? "" : "none" }
        MwInfoRow { visible: Deps.noLocker; title: "No screen locker found"; subtitle: "The built-in lock screen is off: install swaylock, gtklock, hyprlock or waylock, or turn it on in Power & Battery"; valueColor: Theme.red }
    }

    MwGroup {
        title: "Files"

        MwInfoRow { title: "Shell settings"; value: Store.dir + "/settings.json" }
        MwRow {
            title: "State folder"
            subtitle: "Clipboard, notifications, night light and these settings"
            MwButton { text: "Open"; onClicked: Quickshell.execDetached(["xdg-open", Store.dir]) }
        }
        MwRow {
            title: "Reload the shell"
            MwButton { text: "Reload"; onClicked: Quickshell.reload(false) }
            MwButton { text: "Full restart"; onClicked: Quickshell.reload(true) }
        }
    }

    MwGroup {
        title: "Backup"
        description: "Copies settings.json (the shell settings) and your Openbox files (rc.xml, menu.xml, autostart) to a folder, so you can try themes and come back."

        MwRow {
            title: "Export"
            subtitle: "Saves a dated copy in " + SettingsBackup.baseDir
            MwButton { text: "Export now"; kind: "suggested"; enabled: !SettingsBackup.busy; onClicked: SettingsBackup.exportNow() }
        }
        MwEntryRow {
            title: "Import from"
            subtitle: "A folder with settings.json and / or openbox/. Type it, press Enter, then Import"
            text: SettingsBackup.importDir
            placeholder: "~/marwatu-backup/latest"
            commitOnFocusOut: false
            onAccepted: v => SettingsBackup.importDir = v.trim()
            MwButton { text: "Import"; enabled: !SettingsBackup.busy; onClicked: SettingsBackup.importNow() }
        }
        MwInfoRow {
            visible: SettingsBackup.message !== ""
            title: SettingsBackup.ok ? "Done" : "Problem"
            value: SettingsBackup.message
            valueColor: SettingsBackup.ok ? Theme.green : Theme.red
        }
    }

    MwGroup {
        title: "Reset"

        MwRow {
            visible: page.hasBigscreen
            title: "Switch to bigscreen"
            subtitle: "Closes this shell and starts  qs -c bigscreen"
            MwButton { text: "Switch"; kind: "suggested"; onClicked: page.switchToBigscreen() }
        }

        MwRow {
            title: "Reset shell settings"
            subtitle: page.armShell ? "Click again to confirm" : "Theme, panel modules, clock, notifications ... back to the defaults"
            danger: page.armShell
            MwButton {
                text: page.armShell ? "Confirm" : "Reset"
                kind: "destructive"
                onClicked: {
                    if (page.armShell) { Settings.resetAll(); page.armShell = false; }
                    else { page.armShell = true; disarm.restart(); }
                }
            }
        }
    }
}
