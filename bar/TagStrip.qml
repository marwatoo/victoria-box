import QtQuick
import QtQuick.Layouts
import "../core"
import "../wm"

// The desktops of the panel (Openbox's workspaces): click = go there, right click = send the focused window there.
// Scroll over it = previous / next desktop.
Item {
    id: strip

    required property var bar          // the Bar window: its monitor (mon), screen, centerOf() and stepTag()

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            strip.bar.wheelAcc += wheel.angleDelta.y;
            if (Math.abs(strip.bar.wheelAcc) >= 120) {
                strip.bar.stepTag(strip.bar.wheelAcc > 0 ? -1 : 1);
                strip.bar.wheelAcc = 0;
            }
        }
    }

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Repeater {
            model: Config.tagCount
            delegate: MouseArea {
                id: tag
                required property int index

                readonly property var info: bar.mon.tags[index] || ({ state: 0, clients: 0 })
                readonly property bool sel: (info.state & 1) !== 0
                readonly property bool urg: (info.state & 2) !== 0
                readonly property bool occ: info.clients > 0
                readonly property bool shown: sel || occ

                // what the desktop shows (Settings > Panel > Desktops; Config.tagLabels still works when nothing is customised)
                readonly property string icon: Theme.tagIcon(index)
                readonly property string tname: Theme.tagName(index)
                readonly property string mode: Settings.tagDisplay
                readonly property string label: {
                    if (mode === "icon") return icon;
                    if (mode === "name") return tname !== "" ? tname : String(index + 1);
                    if (mode === "both") return shown ? (tname !== "" ? icon + " " + tname : icon) : (tname !== "" ? tname : String(index + 1));
                    // auto
                    if (Config.tagLabels.length > index && Theme.customTagIcon(index) === "") return Config.tagLabels[index];
                    return shown ? icon : String(index + 1);
                }
                // the bare icon is drawn bigger than text
                readonly property bool iconOnly: label === icon

                Layout.preferredWidth: Math.max(34, tagText.implicitWidth + 16)
                Layout.preferredHeight: 28
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) Wm.moveToTag(index + 1);
                    else Wm.view(index + 1);
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius
                    color: tag.urg ? Theme.red : (tag.sel ? Theme.selected : (tag.containsMouse ? Theme.hoverBg : "transparent"))
                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }

                Text {
                    id: tagText
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -1
                    text: tag.label
                    font.family: Theme.font
                    font.pixelSize: tag.iconOnly ? Theme.iconSize : Theme.fontSize
                    font.bold: true
                    color: tag.urg ? Theme.accentText
                         : tag.sel ? Theme.accent
                         : tag.occ ? Theme.accentLight
                         : Theme.dim
                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }

                // underline: selected = blue, occupied = grey
                Rectangle {
                    visible: tag.shown
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 1
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width - 12
                    height: 2
                    radius: 1
                    color: tag.urg ? Theme.accentText : (tag.sel ? Theme.accent : Theme.dim)
                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
