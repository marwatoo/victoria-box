import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../core"
import "../components"
import "../../wm"

// Openbox: the autostart script (~/.config/openbox/autostart), the programs started with the session. Programs that Victoria-Box
// replaces can be switched off (commented out, never deleted).
MwPage {
    id: page

    Component.onCompleted: Autostart.refresh()

    MwGroup {
        title: "autostart"
        description: "Changes apply at the next login."
        MwInfoRow { title: "File"; value: Autostart.file.replace(Quickshell.env("HOME"), "~") }
        MwRow {
            visible: Autostart.error !== ""
            title: "Cannot read it"; subtitle: Autostart.error; icon: Theme.glyph(0xf02fd); danger: true
        }
        MwRow {
            visible: Autostart.loaded && !Autostart.exists
            title: "There is no autostart file yet"
            subtitle: "Openbox then runs the system one (/etc/xdg/openbox/autostart). Adding a line below makes yours."
            icon: Theme.glyph(0xf02fd)
        }
        MwRow {
            visible: Autostart.loaded && !Autostart.hasShell
            title: "The shell is not started here"
            subtitle: "No line starts qs. Without it there is no panel after login."
            icon: Theme.glyph(0xf02fd); danger: true
            MwButton { text: "Add  qs -c victoria-box"; kind: "suggested"; onClicked: Autostart.addShell() }
        }
        MwRow {
            visible: Autostart.replaced.length > 0
            title: Autostart.replaced.length + " program(s) are replaced by Victoria-Box"
            subtitle: Autostart.replaced.map(e => Autostart.progOf(e.cmd)).join(", ")
            MwButton { text: "Switch them off"; kind: "suggested"; onClicked: Autostart.setOff(Autostart.replaced) }
        }
        MwRow {
            title: "Edit by hand"
            MwButton { text: "Open"; onClicked: Quickshell.execDetached(["xdg-open", Autostart.file]) }
            MwButton { text: "Read again"; onClicked: Autostart.refresh() }
        }
    }

    MwGroup {
        title: "Programs"
        MwInfoRow { visible: Autostart.entries.length === 0; title: "Nothing found" }
        Repeater {
            model: Autostart.entries
            delegate: MwSwitchRow {
                required property var modelData
                readonly property var info: Autostart.infoOf(modelData.cmd)
                title: Autostart.progOf(modelData.cmd)
                subtitle: (info ? info.by + "\n" : "") + modelData.cmd.replace(/^#\s*\[MARWATU off\]\s*/, "")
                checked: modelData.enabled
                onToggled: v => { if (v) Autostart.setOn([modelData]); else Autostart.setOff([modelData]); }
            }
        }
    }
}
