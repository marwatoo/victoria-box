import QtQuick
import Quickshell
import "../core"

// Small centred dialog: name for a new folder / file on the desktop, or "empty the trash?".
// Ui.promptKind = "newfolder" | "newfile" | "emptytrash"; the work is done by scripts/desktop-actions.sh.
// Enter = confirm, Esc / click outside = cancel. Empty trash: arrows / Tab choose, "No" is selected first.
Rectangle {
    id: card

    readonly property string kind: Ui.promptKind
    readonly property bool asks: kind === "emptytrash"
    property bool yes: false

    function reset() {
        yes = false;
        input.text = kind === "newfolder" ? "New folder" : kind === "newfile" ? "New file.txt" : "";
        Qt.callLater(card.grab);
    }
    function grab() {
        if (asks) keys.forceActiveFocus();
        else { input.forceActiveFocus(); input.selectAll(); }
    }
    readonly property bool valid: asks || (input.text !== "" && input.text !== "." && input.text !== ".." && input.text.indexOf("/") < 0)

    function accept() {
        if (Ui.panel !== "prompt" || !valid) return;      // already closing, or a bad name
        const cmd = ["sh", Quickshell.shellPath("scripts/desktop-actions.sh"), kind];
        if (!asks) cmd.push(input.text);
        Quickshell.execDetached(cmd);
        Ui.close();
    }

    onVisibleChanged: if (visible) reset()
    onKindChanged: if (visible) reset()

    width: 340
    height: col.implicitHeight + 32
    radius: Theme.radius + 4
    color: Theme.cardBg
    border.width: 1
    border.color: Theme.cardBorder

    MouseArea { anchors.fill: parent }   // swallow clicks inside the card

    Item {
        id: keys
        Keys.onPressed: event => {
            const k = event.key;
            if (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Tab || k === Qt.Key_Backtab) card.yes = !card.yes;
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (!event.isAutoRepeat) { if (card.yes) card.accept(); else Ui.close(); } }
            else return;
            event.accepted = true;
        }
    }

    Column {
        id: col
        x: 16; y: 16
        width: parent.width - 32
        spacing: 12

        Text {
            text: card.kind === "newfolder" ? "New folder" : card.kind === "newfile" ? "New file" : "Empty trash"
            color: Theme.fg
            font.family: Theme.font; font.pixelSize: Theme.fontSize + 1; font.bold: true
        }
        Text {
            width: parent.width
            wrapMode: Text.WordWrap
            text: card.asks ? "Permanently delete everything in the trash?" : card.valid || input.text === "" ? "Name, created on the desktop" : "A name cannot be . or .. or contain /"
            color: card.valid || input.text === "" ? Theme.dim : Theme.red
            font.family: Theme.font; font.pixelSize: Theme.fontSize - 2
        }
        Rectangle {
            visible: !card.asks
            width: parent.width; height: 36
            radius: Theme.radius
            color: Theme.field
            border.width: 1
            border.color: input.activeFocus ? Theme.accent : Theme.border
            TextInput {
                id: input
                anchors.fill: parent
                anchors.leftMargin: 10; anchors.rightMargin: 10
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                selectByMouse: true
                color: Theme.fg
                selectionColor: Theme.accent
                font.family: Theme.font; font.pixelSize: Theme.fontSize
                onAccepted: card.accept()
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Repeater {
                model: [false, true]          // cancel, confirm
                delegate: MouseArea {
                    id: btn
                    required property bool modelData
                    readonly property bool sel: card.asks ? card.yes === modelData : modelData
                    width: 90; height: 32
                    hoverEnabled: true
                    onPositionChanged: if (card.asks) card.yes = modelData
                    onClicked: { if (modelData) card.accept(); else Ui.close(); }
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius
                        color: btn.sel ? (card.asks && btn.modelData ? Theme.red : Theme.selected) : (btn.containsMouse ? Theme.hoverBg : "transparent")
                        border.width: 1
                        border.color: btn.sel ? Theme.accent : Theme.border
                        opacity: btn.modelData && !card.valid ? 0.5 : 1
                    }
                    Text {
                        anchors.centerIn: parent
                        text: card.asks ? (btn.modelData ? "Yes" : "No") : (btn.modelData ? "Create" : "Cancel")
                        color: card.asks && btn.sel && btn.modelData ? Theme.accentText : Theme.fg
                        font.family: Theme.font; font.pixelSize: Theme.fontSize; font.bold: btn.sel
                    }
                }
            }
        }
    }
}
