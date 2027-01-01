import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../core"
import "../components"
import "../../wm"

// Shortcuts: the key bindings of your Openbox rc.xml (<keyboard>), changed in place.
//  * "Change" asks for the new keys (typed, or captured by pressing them) and shows which shortcut already uses them
//    BEFORE anything is written. With a conflict you choose: cancel, or use the keys and switch the other shortcut off.
//  * Every change is written to rc.xml at once and Openbox reads it again (openbox --reconfigure). A copy of the original is
//    kept once as rc.xml.marwatu-bak. "Off" does not delete: the shortcut is parked and comes back with Restore.
//  * Openbox spells keys as  W-q  (Super+q),  C-A-Delete,  XF86AudioMute  - the page shows and takes the usual names too.
MwPage {
    id: page

    property string query: ""

    // ---- the shortcut being changed
    property var editing: null                // an entry of ObHotkeys.entries
    property var editMods: []
    property string editKey: ""
    property bool capturing: false
    readonly property var conflicts: editing ? ObHotkeys.conflictsFor(editMods, editKey, editing) : []

    // ---- a new shortcut
    property var newMods: ["Super"]
    property string newKey: ""
    property string newCmd: ""
    readonly property var newConflicts: ObHotkeys.conflictsFor(newMods, newKey, null)

    readonly property var modList: ["Super", "Ctrl", "Alt", "Shift"]

    Component.onCompleted: { ObRc.refresh(); ObRc.clearMessage(); }

    function has(list, m) { return list.indexOf(m) >= 0; }
    function toggled(list, m) { return has(list, m) ? list.filter(x => x !== m) : list.concat([m]); }
    function names(list) { return list.map(e => e.label).join(", "); }

    function startEdit(e) {
        ObRc.clearMessage();
        editing = e;
        editMods = e.mods.slice();
        editKey = e.kname;
        capturing = false;
    }
    function cancelEdit() { editing = null; capturing = false; }
    function fail(msg) { ObRc.failed = true; ObRc.message = msg; }

    // switch the shortcuts that use the same keys off first (each one is parked, not deleted), then do the change
    function offAll(list) { for (const c of list.slice().sort((a, b) => b.n - a.n)) ObRc.offKey(c.n); }

    function save() {
        if (!editing) return;
        if (!ObHotkeys.validKey(editKey)) { fail("“" + editKey + "” is not a key name (letters, digits, F5, Return, space, XF86AudioPlay ...)"); return; }
        offAll(conflicts);
        ObRc.setKey(editing.n, ObHotkeys.toKey(editMods, editKey));
        cancelEdit();
    }
    function addNew() {
        if (newKey.trim() === "" || newCmd.trim() === "") return;
        if (!ObHotkeys.validKey(newKey)) { fail("“" + newKey + "” is not a key name (letters, digits, F5, Return, space, XF86AudioPlay ...)"); return; }
        offAll(newConflicts);
        ObRc.addKey(ObHotkeys.toKey(newMods, newKey), newCmd.trim());
        newKey = ""; newCmd = "";
    }

    // ---------------------------------------------------------------- problems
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

    // ---------------------------------------------------------------- result of the last change
    MwGroup {
        visible: ObRc.message !== "" || ObRc.busy
        MwRow {
            title: ObRc.busy ? "Writing rc.xml…" : ObRc.message
            icon: ObRc.failed ? Theme.glyph(0xf02fd) : Theme.icCheck
            danger: ObRc.failed
            MwButton { visible: !ObRc.busy; text: "OK"; kind: "flat"; onClicked: ObRc.clearMessage() }
        }
    }

    // ---------------------------------------------------------------- change one shortcut
    MwGroup {
        visible: page.editing !== null
        title: page.editing ? "Change “" + page.editing.label + "”" : ""
        description: "Nothing is written until you press Save. If another shortcut already uses the keys, it is shown here first."

        MwRow {
            title: "Now"
            subtitle: page.editing ? page.editing.detail : ""
            Text {
                text: page.editing ? ObHotkeys.capsOf(page.editing.mods, page.editing.kname) : ""
                color: Theme.dim
                font.family: Theme.font; font.pixelSize: Theme.fontSize - 1
            }
        }
        MwRow {
            title: "Modifiers"
            Repeater {
                model: page.modList
                delegate: MwButton {
                    required property string modelData
                    text: modelData
                    kind: page.has(page.editMods, modelData) ? "suggested" : "default"
                    onClicked: page.editMods = page.toggled(page.editMods, modelData)
                }
            }
        }
        MwEntryRow {
            title: "Key"
            subtitle: "A key name: p, Return, space, Left, F5, Print, XF86AudioPlay …  (Openbox: W-p = Super + p)"
            fieldWidth: 200
            text: page.editKey
            placeholder: "p"
            commitOnFocusOut: true
            onAccepted: v => page.editKey = v.trim()
        }
        MwRow {
            title: "Or press the keys"
            subtitle: page.capturing ? "Press the new shortcut now…  (Esc stops)"
                                     : "A combination that Openbox already uses never reaches this window: type its key name above instead"
            MwButton {
                id: capBtn
                text: page.capturing ? "Listening…" : "Capture"
                kind: page.capturing ? "suggested" : "default"
                onClicked: { page.capturing = true; capBtn.forceActiveFocus(); }
                onActiveFocusChanged: if (!activeFocus) page.capturing = false
                Keys.onPressed: event => {
                    if (!page.capturing) return;
                    if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) { page.capturing = false; event.accepted = true; return; }
                    const r = ObHotkeys.fromEvent(event.key, event.modifiers, event.text);
                    if (r) { page.editMods = r.mods; page.editKey = r.key; page.capturing = false; }
                    event.accepted = true;
                }
            }
        }
        MwRow {
            title: "New keys"
            subtitle: ObHotkeys.toKey(page.editMods, page.editKey)
            Text {
                text: ObHotkeys.capsOf(page.editMods, page.editKey)
                color: Theme.accentLight
                font.family: Theme.font; font.pixelSize: Theme.fontSize; font.bold: true
            }
        }
        MwRow {
            visible: page.conflicts.length > 0
            danger: true
            title: "These keys are already used"
            subtitle: page.names(page.conflicts) + (page.conflicts.length > 0 ? "   —   " + page.conflicts[0].detail : "")
            icon: Theme.glyph(0xf02fd)
        }
        MwRow {
            title: page.conflicts.length > 0 ? "What now?" : "Apply"
            subtitle: page.conflicts.length > 0 ? "Use the keys and switch the other shortcut off (you can restore it below), or cancel" : ""
            MwButton { text: "Cancel"; onClicked: page.cancelEdit() }
            MwButton {
                text: page.conflicts.length > 0 ? "Use them, disable the other" : "Save"
                kind: page.conflicts.length > 0 ? "destructive" : "suggested"
                enabled: page.editKey.trim() !== "" && !ObRc.busy
                onClicked: page.save()
            }
        }
    }

    // ---------------------------------------------------------------- add
    MwGroup {
        title: "Add a shortcut"
        description: "Starts a command. Key names are the X11 ones: p, Return, space, Left, F5, XF86AudioPlay …"

        MwRow {
            title: "Modifiers"
            Repeater {
                model: page.modList
                delegate: MwButton {
                    required property string modelData
                    text: modelData
                    kind: page.has(page.newMods, modelData) ? "suggested" : "default"
                    onClicked: page.newMods = page.toggled(page.newMods, modelData)
                }
            }
        }
        MwEntryRow { title: "Key"; fieldWidth: 160; text: page.newKey; placeholder: "p"; onAccepted: v => page.newKey = v.trim() }
        MwEntryRow { title: "Command"; fieldWidth: 300; text: page.newCmd; placeholder: "firefox --private-window"; onAccepted: v => page.newCmd = v }
        MwRow {
            visible: page.newConflicts.length > 0
            danger: true
            icon: Theme.glyph(0xf02fd)
            title: "These keys are already used"
            subtitle: page.newConflicts.length > 0 ? page.names(page.newConflicts) + "   —   " + page.newConflicts[0].detail : ""
        }
        MwRow {
            title: page.newKey.trim() === "" ? "Shortcut" : ObHotkeys.capsOf(page.newMods, page.newKey)
            subtitle: page.newKey.trim() === "" ? "Fill in the key" : ObHotkeys.toKey(page.newMods, page.newKey) + "  →  " + page.newCmd.trim()
            MwButton {
                text: page.newConflicts.length > 0 ? "Add, disable the other" : "Add shortcut"
                kind: page.newConflicts.length > 0 ? "destructive" : "suggested"
                enabled: page.newKey.trim() !== "" && page.newCmd.trim() !== "" && !ObRc.busy
                onClicked: page.addNew()
            }
        }
    }

    // ---------------------------------------------------------------- all shortcuts
    MwGroup {
        title: "Your shortcuts"
        description: "Read from the <keyboard> section of " + Config.openboxRc.replace(Quickshell.env("HOME"), "~") + ". “Change” edits that one shortcut in place; “Off” parks it (restorable below)."

        MwEntryRow {
            title: "Search"
            fieldWidth: 260
            text: page.query
            placeholder: "name, key or command…"
            commitOnFocusOut: true
            onAccepted: v => page.query = v.trim().toLowerCase()
        }
        MwRow {
            title: "Victoria-Box shortcuts"
            subtitle: "Adds the usual ones whose keys are still free: Super+q launcher, volume and brightness keys, Print screenshots, Super+1…9 desktops, lock, power menu …"
            MwButton { text: "Add them"; kind: "suggested"; enabled: !ObRc.busy; onClicked: ObRc.addDefaults() }
        }
        MwRow {
            title: "Edit rc.xml by hand"
            MwButton { text: "Open"; onClicked: ObRc.editFile() }
            MwButton { text: "Reload Openbox"; onClicked: ObRc.reconfigure() }
            MwButton { text: "Read again"; onClicked: ObRc.refresh() }
        }
    }

    Repeater {
        model: ObHotkeys.grouped(page.query)
        delegate: MwGroup {
            id: sec
            required property var modelData
            title: modelData.title

            Repeater {
                model: sec.modelData.rows
                delegate: MwRow {
                    id: row
                    required property var modelData
                    title: modelData.label
                    subtitle: modelData.detail
                    Text {
                        text: modelData.caps.map(c => ObHotkeys.capLabel(c)).join("  +  ")
                        color: page.editing && page.editing.n === modelData.n ? Theme.yellow : Theme.accentLight
                        font.family: Theme.font; font.pixelSize: Theme.fontSize - 1
                    }
                    MwButton { text: "Change"; enabled: !modelData.chain; onClicked: page.startEdit(row.modelData) }
                    MwButton { text: "Off"; kind: "flat"; enabled: !ObRc.busy; onClicked: ObRc.offKey(row.modelData.n) }
                }
            }
        }
    }

    MwGroup {
        visible: ObHotkeys.disabledEntries.length > 0
        title: "Switched off here"
        description: "Comes back with Restore, unless another shortcut uses the same keys by now. Remove deletes it from rc.xml."

        Repeater {
            model: ObHotkeys.disabledEntries
            delegate: MwRow {
                id: drow
                required property var modelData
                readonly property var clash: ObHotkeys.conflictsFor(modelData.mods, modelData.kname, null)
                title: modelData.label
                subtitle: drow.clash.length > 0 ? "Its keys are now used by: " + page.names(drow.clash) : modelData.detail
                danger: drow.clash.length > 0
                Text {
                    text: modelData.caps.map(c => ObHotkeys.capLabel(c)).join("  +  ")
                    color: Theme.dim
                    font.family: Theme.font; font.pixelSize: Theme.fontSize - 1
                }
                MwButton { text: "Restore"; enabled: drow.clash.length === 0 && !ObRc.busy; onClicked: ObRc.onKey(drow.modelData.n) }
                MwButton { text: "Remove"; kind: "flat"; enabled: !ObRc.busy; onClicked: ObRc.delKey(drow.modelData.n) }
            }
        }
    }
}
