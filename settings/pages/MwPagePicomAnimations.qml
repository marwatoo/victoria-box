import QtQuick
import QtQuick.Layouts
import Quickshell
import "../components"
import "../../wm"

// picom: window animations. Pick a style and a speed and press Apply: the `animations = ( ... )` list of the picom file is replaced
// (a copy of the original file is kept once as <file>.marwatu-bak). Per-app animations inside rules are not touched.
MwPage {
    id: page

    // what the file has now
    readonly property var anims: Picom.animations
    readonly property string currentStyle: {
        const open = anims.find(a => a.triggers.indexOf("open") >= 0 || a.triggers.indexOf("show") >= 0);
        if (!open) return "none";
        if (open.preset === "appear") return "zoom";
        return open.props.indexOf("offset-y") >= 0 ? "slide" : "fade";
    }

    property string style: ""
    property real seconds: 0.28
    readonly property string shownStyle: style !== "" ? style : currentStyle

    Component.onCompleted: Picom.refresh()

    MwGroup {
        title: "Open and close"
        description: "How windows appear and disappear."
        MwSegRow {
            title: "Style"
            options: [{ v: "slide", label: "Slide" }, { v: "fade", label: "Fade" }, { v: "zoom", label: "Zoom" }, { v: "none", label: "None" }]
            current: page.shownStyle
            onPicked: v => page.style = v
        }
        MwSliderRow {
            visible: page.shownStyle !== "none"
            title: "Duration"
            from: 0.1; to: 0.8; step: 0.02; decimals: 2; unit: " s"
            value: page.seconds
            onMoved: v => page.seconds = v
        }
        MwRow {
            title: "Apply"
            subtitle: "Replaces the animations list of " + Picom.conf
            MwButton {
                text: "Apply"
                kind: "suggested"
                enabled: !Picom.busy
                onClicked: { Picom.animPreset(page.shownStyle, page.seconds, false); page.style = ""; }
            }
        }
    }

    MwGroup {
        title: "In the file now"
        MwInfoRow { visible: page.anims.length === 0; title: "No animations" }
        Repeater {
            model: page.anims
            delegate: MwInfoRow {
                required property var modelData
                title: modelData.triggers.join(", ")
                value: modelData.preset !== "" ? "preset " + modelData.preset : modelData.props.join(", ")
            }
        }
    }
}
