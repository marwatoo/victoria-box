import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../core"
import "../services"
import "../wm"

// Right-click menu of the window list (placed at Ui.freeX / freeY when Ui.panel === "taskmenu"; Ui.taskMenuKey says what it is for):
//   "win:<id>"    one window: minimise / restore, maximise / restore, move to a desktop, close
//   "app:<class>" every window of one application (the grouped window list): pick one to bring it forward, or minimise / close all
Rectangle {
    id: card

    readonly property bool isGroup: Ui.taskMenuKey.indexOf("app:") === 0
    readonly property string ref: Ui.taskMenuKey.slice(4)
    readonly property var wins: Toplevels.list.filter(w => card.isGroup ? String(w.appId).toLowerCase() === card.ref : String(w.id) === card.ref)
    readonly property var win: !card.isGroup && wins.length > 0 ? wins[0] : null
    readonly property var entry: wins.length > 0 ? AppEntries.entryForAppId(wins[0].appId, wins[0].instance) : null
    readonly property string heading: card.isGroup ? (entry && entry.name ? entry.name : (wins.length > 0 ? String(wins[0].appId) : ""))
                                                   : (win ? (win.title || win.appId) : "")

    // the last window closed: nothing left to show
    onWinsChanged: if (wins.length === 0 && visible) Ui.close()

    width: 270
    height: col.implicitHeight + 16
    radius: Theme.radius + 2
    color: Theme.cardBg
    border.width: 1
    border.color: Theme.cardBorder

    MouseArea { anchors.fill: parent }

    component Entry: MouseArea {
        id: e
        property string label: ""
        property string glyph: ""
        property bool danger: false
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Rectangle { anchors.fill: parent; radius: Theme.radius; color: e.containsMouse ? Theme.hoverBg : "transparent" }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8; anchors.rightMargin: 8
            spacing: 8
            Text {
                Layout.preferredWidth: Theme.iconSize + 2
                horizontalAlignment: Text.AlignHCenter
                text: e.glyph
                color: e.danger ? Theme.red : Theme.accentLight
                font.family: Theme.font; font.pixelSize: Theme.iconSize
            }
            Text {
                Layout.fillWidth: true
                text: e.label
                elide: Text.ElideRight
                color: e.danger ? Theme.red : Theme.fg
                font.family: Theme.font; font.pixelSize: Theme.fontSize
            }
        }
    }
    component Rule: Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.border; opacity: 0.6 }

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: 8
        spacing: 2

        // header
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 6; Layout.rightMargin: 6; Layout.bottomMargin: 4
            spacing: 10
            IconImage {
                implicitSize: 26
                source: Icons.path(card.entry ? card.entry.icon : "", "application-x-executable")
            }
            Text {
                Layout.fillWidth: true
                text: card.heading
                elide: Text.ElideRight
                color: Theme.white
                font.family: Theme.font; font.pixelSize: Theme.fontSize + 1; font.bold: true
            }
        }

        // ---- a group: its windows
        Repeater {
            model: card.isGroup ? card.wins.slice(0, 12) : []
            delegate: Entry {
                required property var modelData
                glyph: modelData.activated ? Theme.icCheck : (modelData.hidden ? Theme.icChevR : Theme.icApps)
                label: modelData.title || "Window"
                opacity: modelData.hidden ? 0.6 : 1
                onClicked: { Toplevels.activateFromBar(modelData); Ui.close(); }
            }
        }
        Rule { visible: card.isGroup }
        Entry {
            visible: card.isGroup
            glyph: Theme.icChevD
            label: "Minimize all"
            onClicked: { const l = card.wins.slice(); Ui.close(); for (const w of l) Toplevels.iconify(w); }
        }
        Entry {
            visible: card.isGroup
            glyph: Theme.icClose
            danger: true
            label: card.wins.length > 1 ? "Close all " + card.wins.length + " windows" : "Close window"
            onClicked: { const l = card.wins.slice(); Ui.close(); Toplevels.closeAll(l); }
        }

        // ---- one window
        Entry {
            visible: card.win !== null
            glyph: card.win && card.win.hidden ? Theme.icChevU : Theme.icChevD
            label: card.win && card.win.hidden ? "Restore" : "Minimize"
            onClicked: { const w = card.win; Ui.close(); if (w.hidden) Toplevels.activateFromBar(w); else Toplevels.iconify(w); }
        }
        Entry {
            visible: card.win !== null
            glyph: Theme.icDesktop
            label: card.win && card.win.maximized ? "Unmaximize" : "Maximize"
            onClicked: { const w = card.win; Ui.close(); Openbox.maximize(w.id); }
        }
        Rule { visible: card.win !== null }
        Text {
            visible: card.win !== null
            Layout.leftMargin: 8
            text: "Move to desktop"
            color: Theme.dim
            font.family: Theme.font; font.pixelSize: Theme.fontSize - 2
        }
        Flow {
            visible: card.win !== null
            Layout.fillWidth: true
            Layout.leftMargin: 4; Layout.rightMargin: 4
            spacing: 4
            Repeater {
                model: Openbox.tagCount + 1
                delegate: MouseArea {
                    id: chip
                    required property int index
                    readonly property bool isAll: index === Openbox.tagCount
                    readonly property bool here: card.win ? (isAll ? card.win.desktop === -1 : card.win.desktop === index) : false
                    width: isAll ? 40 : 28
                    height: 26
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { const w = card.win; Ui.close(); Openbox.moveWindow(w.id, isAll ? "all" : index + 1); }
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius
                        color: chip.here ? Theme.selected : (chip.containsMouse ? Theme.hoverBg : "transparent")
                        border.width: 1
                        border.color: chip.here ? Theme.accent : Theme.border
                    }
                    Text {
                        anchors.centerIn: parent
                        text: chip.isAll ? "All" : String(chip.index + 1)
                        color: chip.here ? Theme.white : Theme.fg
                        font.family: Theme.font; font.pixelSize: Theme.fontSize - 1
                    }
                }
            }
        }
        Rule { visible: card.win !== null }
        Entry {
            visible: card.win !== null
            glyph: Theme.icClose
            danger: true
            label: "Close"
            onClicked: { const w = card.win; Ui.close(); Toplevels.close(w); }
        }

        Rule {}
        Entry {
            glyph: Theme.icApps
            label: Settings.taskGroup ? "Show every window separately" : "Group windows by application"
            onClicked: { Settings.set("taskGroup", !Settings.taskGroup); Ui.close(); }
        }
    }
}
