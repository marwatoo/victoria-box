import QtQuick
import Quickshell
import Quickshell.Widgets
import "../core"
import "../services"
import "../wm"

// The window list of the Linux Mint style panel: one button per open window (or one per application, see below), the focused one highlighted.
//   left click    bring the window to the front (Openbox switches to its desktop first and restores it when it is minimised);
//                 on the focused window: minimise it, like Cinnamon
//   middle click  close the window
//   right click   menu: minimise / restore, maximise, move to a desktop, close
// Settings > Panel > "Group windows by application" (or the last entry of the right-click menu) makes one button per application with
// a number for its windows: one window behaves as above, several open a menu to pick from (right click = minimise all / close all).
// A minimised window is drawn faded, a window that asks for attention has a red line. Window source: wm/Toplevels.qml.
Item {
    id: list

    required property var bar                 // the panel window: its screen and position

    readonly property var wins: Toplevels.list ? Toplevels.list : []
    // what the buttons show: { key, windows: [..], first, activated, urgent, hidden }
    readonly property var items: {
        if (!Settings.taskGroup) return wins.map(w => ({ key: "win:" + w.id, windows: [w], first: w, activated: !!w.activated, urgent: !!w.urgent, hidden: !!w.hidden }));
        const order = [], by = {};
        for (const w of wins) {
            const k = String(w.appId || w.instance || w.id).toLowerCase();
            if (!by[k]) { by[k] = []; order.push(k); }
            by[k].push(w);
        }
        return order.map(k => {
            const ws = by[k];
            return { key: "app:" + k, windows: ws, first: ws.find(w => w.activated) || ws[0], activated: ws.some(w => w.activated),
                     urgent: ws.some(w => w.urgent), hidden: ws.every(w => w.hidden) };
        });
    }
    readonly property int count: items.length
    readonly property int gap: 4
    readonly property int maxW: 190
    // buttons share the room, but never get narrower than an icon
    readonly property real btnW: count > 0 ? Math.max(34, Math.min(maxW, (width - (count - 1) * gap) / count)) : maxW
    readonly property bool showTitle: btnW >= 92

    function openMenu(btn, key) {
        const x = btn.mapToItem(null, btn.width / 2, 0).x;
        Ui.openTaskMenu(key, x, list.bar.screen.height - ShellLayout.barH - 4, list.bar.screen.name);
    }

    clip: true

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: list.gap

        Repeater {
            model: list.items
            delegate: MouseArea {
                id: btn
                required property var modelData

                readonly property var win: modelData.first
                readonly property int n: modelData.windows.length
                readonly property bool active: modelData.activated
                readonly property var entry: AppEntries.entryForAppId(win.appId, win.instance)
                readonly property string label: n > 1 ? (entry && entry.name ? entry.name : String(win.appId))
                                                      : (win.title && win.title !== "" ? win.title : String(win.appId || ""))

                width: list.btnW
                height: 30
                opacity: modelData.hidden ? 0.55 : 1
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) list.openMenu(btn, modelData.key);
                    else if (mouse.button === Qt.MiddleButton) { if (n === 1) Toplevels.close(win); }
                    else if (n > 1) list.openMenu(btn, modelData.key);
                    else if (btn.active && !win.hidden) Toplevels.iconify(win);
                    else Toplevels.activateFromBar(win);
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(Theme.radius, 4)
                    color: btn.active ? Theme.selected : (btn.containsMouse ? Theme.hoverBg : "transparent")
                    border.width: btn.active ? 1 : 0
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6)
                    Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
                // a second, thinner plate behind a group of windows
                Rectangle {
                    visible: btn.n > 1
                    anchors.left: parent.left; anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 3; anchors.rightMargin: 3
                    height: 3
                    radius: 1
                    color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.25)
                }
                // the green line under the focused window, like Cinnamon's window list (red: a window wants attention)
                Rectangle {
                    visible: btn.active || modelData.urgent
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left; anchors.right: parent.right
                    anchors.leftMargin: 4; anchors.rightMargin: 4
                    height: 2
                    radius: 1
                    color: modelData.urgent ? Theme.red : Theme.accent
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    // icon only: centred. With a title: icon on the left, text beside it
                    x: list.showTitle ? 8 : Math.round((parent.width - implicitWidth) / 2)
                    spacing: 8

                    IconImage {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 20
                        source: Icons.path(btn.entry ? btn.entry.icon : "", "application-x-executable")
                    }
                    Text {
                        visible: list.showTitle
                        anchors.verticalCenter: parent.verticalCenter
                        width: btn.width - 8 - 20 - 8 - 8 - (btn.n > 1 ? 22 : 0)
                        text: btn.label
                        elide: Text.ElideRight
                        color: btn.active ? Theme.white : Theme.fg
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 1
                        font.bold: btn.active
                    }
                    // how many windows the group has
                    Rectangle {
                        visible: btn.n > 1 && list.showTitle
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16; height: 16; radius: 8
                        color: btn.active ? Theme.accent : Theme.border
                        Text {
                            anchors.centerIn: parent
                            text: btn.n
                            color: btn.active ? Theme.white : Theme.fg
                            font.family: Theme.font; font.pixelSize: Theme.fontSize - 3; font.bold: true
                        }
                    }
                }
                // without room for a title the number sits on the icon
                Rectangle {
                    visible: btn.n > 1 && !list.showTitle
                    anchors.right: parent.right; anchors.top: parent.top
                    anchors.rightMargin: 2; anchors.topMargin: 0
                    width: 14; height: 14; radius: 7
                    color: Theme.accent
                    Text {
                        anchors.centerIn: parent
                        text: btn.n
                        color: Theme.white
                        font.family: Theme.font; font.pixelSize: Theme.fontSize - 4; font.bold: true
                    }
                }
            }
        }
    }
}
