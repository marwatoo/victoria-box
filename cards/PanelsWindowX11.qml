import QtQuick
import Quickshell
import "../core"
import "../wm"

// The overlay of the popup cards. No layer-shell here (its attached properties cannot be created on X11, the window would never load).
// Stretching by anchors is not applied reliably to a window created hidden and mapped later (it came up at Qt's default size,
// centred, so every card was cut off), so the screen's size is asked for explicitly. A focusable panel window takes the keyboard
// right away (arrows / Enter / Esc work without a click first).
//
// The window is never unmapped: showing and hiding a full-screen window made the screen flash black for a moment when a popup closed
// (the compositor redraws or unredirects the whole screen on every map / unmap). While no popup is open it keeps its place, draws
// nothing and has an empty input shape, so every click goes to the window below; it only takes the pointer while a card is shown.
PanelWindow {
    id: frame

    required property var modelData
    screen: modelData

    visible: true
    mask: body.shown ? null : idleMask
    Region { id: idleMask }
    anchors { top: true; left: true }
    implicitWidth: screen.width
    implicitHeight: screen.height
    focusable: body.active
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true

    // Because the window stays mapped, it is no longer given the keyboard by being mapped: ask for it when a popup opens (arrows / Enter /
    // Esc in the power menu, the lists and the launcher), and hand the focus back to the window that had it when the popup closes.
    property string previous: ""
    function takeFocus() {
        const w = body.Window.window;
        if (w && body.active) w.requestActivate();
    }
    Connections {
        target: body
        function onActiveChanged() {
            if (body.active) {
                frame.previous = Openbox.focused ? Openbox.focused.id : "";
                Qt.callLater(frame.takeFocus);
            } else if (frame.previous !== "") {
                Openbox.activate(frame.previous);
                frame.previous = "";
            }
        }
    }

    PanelsBody { id: body; anchors.fill: parent; screen: frame.screen }
}
