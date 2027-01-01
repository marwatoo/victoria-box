import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../core"
import "../components"
import "../../wm"

// Openbox: how many desktops there are and what they are called, and how windows get the focus and where they open.
// All of it is in rc.xml (<desktops>, <focus>, <placement>), the same place obconf edits. A change is written at once and Openbox
// reads it again; the number of desktops and their names are also sent to the running Openbox, so they change without a restart.
MwPage {
    id: page

    Component.onCompleted: { ObRc.refresh(); ObRc.clearMessage(); }

    readonly property int count: Math.max(1, parseInt(ObRc.desktops.number) || 4)
    readonly property var names: ObRc.desktops.names || []

    function nameAt(i) { return i < names.length ? names[i] : ""; }
    // every desktop up to the last one that has a name needs one in rc.xml (a gap would shift the names): fill with Openbox's own
    function namesWith(i, v) {
        const out = [];
        const last = Math.max(i, names.length - 1);
        for (let k = 0; k <= last; k++) out.push(k === i ? (v.trim() !== "" ? v.trim() : "desktop " + (k + 1)) : (k < names.length && names[k] !== "" ? names[k] : "desktop " + (k + 1)));
        // trailing default names are noise: drop them
        while (out.length > 0 && /^desktop \d+$/.test(out[out.length - 1])) out.pop();
        return out;
    }
    function yes(section, key, def) { return ObRc.flag(section, key, def); }
    function setYes(path, v) { ObRc.setOpt(path, v ? "yes" : "no"); }

    MwGroup {
        visible: ObRc.message !== "" || ObRc.busy
        MwRow {
            title: ObRc.busy ? "Writing rc.xml…" : ObRc.message
            icon: ObRc.failed ? Theme.glyph(0xf02fd) : Theme.icCheck
            danger: ObRc.failed
            MwButton { visible: !ObRc.busy; text: "OK"; kind: "flat"; onClicked: ObRc.clearMessage() }
        }
    }
    MwGroup {
        visible: ObRc.missing
        MwRow {
            title: "rc.xml could not be read"
            subtitle: (ObRc.error !== "" ? ObRc.error + "\n" : "") + Config.openboxRc
            icon: Theme.glyph(0xf02fd)
            danger: true
            MwButton { text: "Read again"; onClicked: ObRc.refresh() }
        }
    }

    MwGroup {
        title: "Desktops"
        description: "The desktops of Openbox (workspaces). They show in the panel; click one to go there, right click to send the focused window to it."
        MwSpinRow {
            title: "Number of desktops"
            subtitle: "From 1 to 36. Windows on a desktop that is removed move to the last one that stays"
            from: 1; to: 36; step: 1
            value: page.count
            onMoved: v => ObRc.applyDesktops(Math.round(v), page.names)
        }
        MwSpinRow {
            title: "Desktop pop-up"
            subtitle: "How long the name of the desktop stays on screen after a switch. 0 = no pop-up"
            from: 0; to: 5000; step: 125; unit: " ms"
            value: parseInt(ObRc.desktops.popupTime) || 0
            onMoved: v => ObRc.setOpt("desktops/popupTime", String(Math.round(v)))
        }
    }

    MwGroup {
        title: "Names"
        description: "Empty = Openbox's own “desktop 1”, which the panel shows as the number. A name given in Settings > Panel > Desktops wins over these in the panel only."
        Repeater {
            model: page.count
            delegate: MwEntryRow {
                required property int index
                title: "Desktop " + (index + 1)
                fieldWidth: 220
                text: page.nameAt(index)
                placeholder: "desktop " + (index + 1)
                onAccepted: v => ObRc.applyDesktops(page.count, page.namesWith(index, v))
            }
        }
    }

    MwGroup {
        title: "Focus"
        description: "Which window gets the keyboard."
        MwSwitchRow {
            title: "Focus new windows"
            subtitle: "A window that opens takes the focus"
            checked: page.yes("focus", "focusNew", true)
            onToggled: v => page.setYes("focus/focusNew", v)
        }
        MwSwitchRow {
            title: "Focus follows the mouse"
            subtitle: "Pointing at a window focuses it, without a click"
            checked: page.yes("focus", "followMouse", false)
            onToggled: v => page.setYes("focus/followMouse", v)
        }
        MwSwitchRow {
            visible: page.yes("focus", "followMouse", false)
            title: "Raise the window you point at"
            subtitle: "Brings it to the front when it gets the focus"
            checked: page.yes("focus", "raiseOnFocus", false)
            onToggled: v => page.setYes("focus/raiseOnFocus", v)
        }
        MwSwitchRow {
            visible: page.yes("focus", "followMouse", false)
            title: "Focus the last window when the pointer leaves"
            subtitle: "Otherwise the focus stays on the window you left"
            checked: page.yes("focus", "focusLast", true)
            onToggled: v => page.setYes("focus/focusLast", v)
        }
    }

    MwGroup {
        title: "Placement"
        description: "Where a new window opens."
        MwSegRow {
            title: "Windows open"
            options: [{ v: "Smart", label: "Where there is room" }, { v: "UnderMouse", label: "Under the mouse" }]
            current: ObRc.opt("placement", "policy", "Smart")
            onPicked: v => ObRc.setOpt("placement/policy", v)
        }
        MwSwitchRow {
            title: "Center windows that have no position"
            subtitle: "Smart placement still decides when there is no room in the middle"
            checked: page.yes("placement", "center", true)
            onToggled: v => page.setYes("placement/center", v)
        }
    }

    MwGroup {
        title: "rc.xml"
        MwInfoRow { title: "File"; value: Config.openboxRc.replace(Quickshell.env("HOME"), "~"); subtitle: ObRc.hasOwnFile ? "" : "Not there yet: it is made from the system copy at the first change" }
        MwRow {
            title: "Edit by hand"
            subtitle: "A copy of the original is kept once as rc.xml.marwatu-bak"
            MwButton { text: "Open"; onClicked: ObRc.editFile() }
            MwButton { text: "Reload Openbox"; onClicked: ObRc.reconfigure() }
        }
    }
}
