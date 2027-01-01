import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../core"
import "../components"
import "../../wm"

// Openbox's root menu: the menu a right click on the empty desktop opens (menu.xml). Add programs, separators and submenus, move
// them up or down, change or remove them. Every change is written at once and Openbox reads the menu again.
//  * Entries that Openbox builds itself (a pipe menu such as the application list from obamenu or a Debian menu) are shown but kept as they are.
//  * A copy of the original is kept once as menu.xml.marwatu-bak.
MwPage {
    id: page

    Component.onCompleted: { ObMenu.refresh(); ObMenu.clearMessage(); }

    // the entry being changed (its path), and the fields of "add"
    property string editPath: ""
    property string editLabel: ""
    property string editCmd: ""
    property string addIn: ""                // path of the submenu to add to ("" = the root menu)
    property string newLabel: ""
    property string newCmd: ""

    readonly property var menus: ObMenu.entries.filter(e => e.type === "menu")

    function startEdit(e) { editPath = e.path; editLabel = e.label; editCmd = e.command; }
    function cancelEdit() { editPath = ""; }
    function saveEdit(e) {
        if (editLabel.trim() === "") return;
        if (e.type === "item" || e.type === "pipe") ObMenu.setItem(e.path, editLabel.trim(), editCmd.trim());
        else ObMenu.setItem(e.path, editLabel.trim());
        cancelEdit();
    }
    function addItem() {
        if (newLabel.trim() === "" || newCmd.trim() === "") return;
        ObMenu.addItem(addIn, newLabel.trim(), newCmd.trim());
        newLabel = ""; newCmd = "";
    }
    function addMenu() {
        if (newLabel.trim() === "") return;
        ObMenu.addMenu(addIn, newLabel.trim());
        newLabel = "";
    }
    function indent(e) { return "    ".repeat(e.depth); }
    function glyphOf(e) {
        return e.type === "separator" ? "──" : e.type === "menu" || e.type === "pipe" ? Theme.glyph(0xf024b) : e.type === "ref" ? Theme.glyph(0xf024b) : Theme.icApps;
    }
    function titleOf(e) { return indent(e) + (e.type === "separator" ? "(separator)" : e.label || "(no label)"); }
    function subOf(e) {
        if (e.type === "menu") return indent(e) + "submenu";
        if (e.type === "pipe") return indent(e) + "built when opened:  " + e.command;
        return e.command !== "" ? indent(e) + e.command : "";
    }
    // can this entry move up / down inside its menu?
    function siblings(e) { return ObMenu.entries.filter(x => x.depth === e.depth && ObMenu.parentOf(x.path) === ObMenu.parentOf(e.path)); }
    function canUp(e) { const s = siblings(e); return s.length > 0 && s[0].path !== e.path; }
    function canDown(e) { const s = siblings(e); return s.length > 0 && s[s.length - 1].path !== e.path; }

    MwGroup {
        visible: ObMenu.missing
        MwRow {
            title: "menu.xml could not be read"
            subtitle: (ObMenu.error !== "" ? ObMenu.error + "\n" : "") + Config.openboxMenu
            icon: Theme.glyph(0xf02fd)
            danger: true
            MwButton { text: "Read again"; onClicked: ObMenu.refresh() }
        }
    }
    MwGroup {
        visible: ObMenu.message !== "" || ObMenu.busy
        MwRow {
            title: ObMenu.busy ? "Writing menu.xml…" : ObMenu.message
            icon: ObMenu.failed ? Theme.glyph(0xf02fd) : Theme.icCheck
            danger: ObMenu.failed
            MwButton { visible: !ObMenu.busy; text: "OK"; kind: "flat"; onClicked: ObMenu.clearMessage() }
        }
    }

    MwGroup {
        title: "Add"
        description: "To the root menu, or into a submenu."
        MwChoiceRow {
            title: "Into"
            options: [{ v: "", label: "The root menu" }].concat(page.menus.map(m => ({ v: m.path, label: "Submenu: " + m.label })))
            current: page.addIn
            onPicked: v => page.addIn = v
        }
        MwEntryRow { title: "Label"; fieldWidth: 240; text: page.newLabel; placeholder: "Web browser"; onAccepted: v => page.newLabel = v.trim() }
        MwEntryRow { title: "Command"; subtitle: "What it starts. Not needed for a submenu or a separator"; fieldWidth: 300; text: page.newCmd; placeholder: "firefox"; onAccepted: v => page.newCmd = v.trim() }
        MwRow {
            title: "Add"
            MwButton { text: "Separator"; enabled: !ObMenu.busy; onClicked: ObMenu.addSeparator(page.addIn) }
            MwButton { text: "Submenu"; enabled: page.newLabel.trim() !== "" && !ObMenu.busy; onClicked: page.addMenu() }
            MwButton { text: "Program"; kind: "suggested"; enabled: page.newLabel.trim() !== "" && page.newCmd.trim() !== "" && !ObMenu.busy; onClicked: page.addItem() }
        }
    }

    MwGroup {
        title: "The menu"
        description: "In the order Openbox shows it. Right click on the desktop to try it."

        MwInfoRow { visible: ObMenu.loaded && ObMenu.entries.length === 0; title: "The menu is empty" }
        Repeater {
            model: ObMenu.entries
            delegate: Item {
                id: line
                required property var modelData
                readonly property bool editing: page.editPath === modelData.path
                Layout.fillWidth: true
                implicitHeight: editing ? editCol.implicitHeight : normal.implicitHeight

                MwRow {
                    id: normal
                    visible: !line.editing
                    anchors.left: parent.left; anchors.right: parent.right
                    title: page.titleOf(line.modelData)
                    subtitle: page.subOf(line.modelData)
                    icon: page.glyphOf(line.modelData)
                    MwButton { text: "↑"; kind: "flat"; enabled: page.canUp(line.modelData) && !ObMenu.busy; onClicked: ObMenu.move(line.modelData.path, -1) }
                    MwButton { text: "↓"; kind: "flat"; enabled: page.canDown(line.modelData) && !ObMenu.busy; onClicked: ObMenu.move(line.modelData.path, 1) }
                    MwButton { text: "Change"; enabled: line.modelData.type !== "separator" && line.modelData.type !== "ref" && !ObMenu.busy; onClicked: page.startEdit(line.modelData) }
                    MwButton { text: "Remove"; kind: "flat"; enabled: !ObMenu.busy; onClicked: ObMenu.remove(line.modelData.path) }
                }
                ColumnLayout {
                    id: editCol
                    visible: line.editing
                    anchors.left: parent.left; anchors.right: parent.right
                    spacing: 0
                    MwEntryRow { title: "Label"; fieldWidth: 240; text: page.editLabel; onAccepted: v => page.editLabel = v.trim() }
                    MwEntryRow {
                        visible: line.modelData.type === "item" || line.modelData.type === "pipe"
                        title: line.modelData.type === "pipe" ? "Pipe menu command" : "Command"
                        fieldWidth: 300; text: page.editCmd; onAccepted: v => page.editCmd = v.trim()
                    }
                    MwRow {
                        title: "Save the change?"
                        MwButton { text: "Cancel"; kind: "flat"; onClicked: page.cancelEdit() }
                        MwButton { text: "Save"; kind: "suggested"; enabled: page.editLabel.trim() !== "" && !ObMenu.busy; onClicked: page.saveEdit(line.modelData) }
                    }
                }
            }
        }
    }

    MwGroup {
        title: "menu.xml"
        MwInfoRow { title: "File"; value: Config.openboxMenu.replace(Quickshell.env("HOME"), "~"); subtitle: ObMenu.exists ? "" : "Not there yet: it is made from the system copy at the first change" }
        MwRow {
            title: "Edit by hand"
            MwButton { text: "Open"; onClicked: ObMenu.editFile() }
            MwButton { text: "Reload Openbox"; onClicked: Openbox.reconfigure() }
            MwButton { text: "Read again"; onClicked: ObMenu.refresh() }
        }
    }
}
