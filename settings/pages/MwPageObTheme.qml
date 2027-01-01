import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../core"
import "../components"
import "../../wm"
import "../../themes"

// Openbox theme (what obconf calls Theme): the look of title bars, borders, buttons and the root menu.
//  * "Follow the shell theme": Victoria-Box makes the Openbox theme "Victoria-Box" from the colour theme (Settings > Appearance) and
//    selects it in rc.xml, so Openbox changes colour together with the shell. It is a normal theme: obconf lists it too.
//  * Every other theme installed in ~/.themes or /usr/share/themes can be picked here (that switches "Follow" off).
//  * Fonts and the order of the title bar buttons are in rc.xml as well.
MwPage {
    id: page

    Component.onCompleted: { ObRc.refresh(); ObRc.clearMessage(); }

    readonly property string current: ObRc.theme.name
    readonly property bool following: Settings.openboxFollowTheme
    readonly property var fonts: ObRc.theme.fonts || ({})
    readonly property var places: [
        { v: "ActiveWindow", label: "Active window title" }, { v: "InactiveWindow", label: "Inactive window title" },
        { v: "MenuHeader", label: "Menu title" }, { v: "MenuItem", label: "Menu items" },
        { v: "ActiveOnScreenDisplay", label: "On-screen display (active)" }, { v: "InactiveOnScreenDisplay", label: "On-screen display (other)" }
    ]
    property string fontPlace: "ActiveWindow"
    readonly property var font: fonts[fontPlace] || ({ name: "", size: "", weight: "", slant: "" })

    function setFont(k, v) {
        const f = page.font;
        const next = { name: f.name || Theme.font, size: f.size || "10", weight: f.weight || "normal", slant: f.slant || "normal" };
        next[k] = v;
        ObRc.setFont(page.fontPlace, next.name, next.size, next.weight, next.slant);
    }
    function pick(name) {
        if (page.following && name !== Config.openboxThemeName) Settings.set("openboxFollowTheme", false);
        ObRc.setOpt("theme/name", name);
    }
    // the title bar buttons: N icon, D all desktops, S shade, L label, I iconify, M maximize, C close
    readonly property var buttonNames: ({ N: "Window icon", D: "All desktops", S: "Roll up", L: "Title", I: "Minimize", M: "Maximize", C: "Close" })
    readonly property string layout: ObRc.theme.titleLayout || "NLIMC"
    function layoutHas(c) { return layout.indexOf(c) >= 0; }
    function layoutToggle(c) {
        let l = layout;
        if (layoutHas(c)) l = l.replace(c, ""); else l = l + c;
        // keep the order Openbox's default uses, so the title stays between the left and right buttons
        const order = "NDSLIMC";
        l = order.split("").filter(x => l.indexOf(x) >= 0).join("");
        if (l.indexOf("L") < 0) return;
        ObRc.setOpt("theme/titleLayout", l);
    }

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
        title: "Shell theme"
        description: "Openbox gets the colours of the theme chosen in Settings > Appearance: window borders and title bars, their buttons, the menu and the Alt+Tab pop-up."
        MwSwitchRow {
            title: "Follow the shell theme"
            subtitle: "Makes the Openbox theme “" + Config.openboxThemeName + "” in ~/.themes and selects it. Off = keep the theme you pick below"
            checked: Settings.openboxFollowTheme
            onToggled: v => Settings.set("openboxFollowTheme", v)
        }
        MwInfoRow {
            title: "Shell colour theme"
            value: Theme.themes[Settings.theme] ? Theme.themes[Settings.theme].name : Settings.theme
        }
        MwRow {
            visible: OpenboxTheme.error !== ""
            danger: true
            icon: Theme.glyph(0xf02fd)
            title: "The Openbox theme could not be made"
            subtitle: OpenboxTheme.error
        }
        MwRow {
            title: "Make it again now"
            subtitle: "Writes ~/.themes/" + Config.openboxThemeName + "/openbox-3/themerc from the current colours and reloads Openbox"
            MwButton { text: OpenboxTheme.busy ? "Working…" : "Apply"; kind: "suggested"; enabled: !OpenboxTheme.busy; onClicked: { Settings.set("openboxFollowTheme", true); OpenboxTheme.apply(); } }
        }
    }

    MwGroup {
        title: "Theme in use"
        description: "The same list obconf shows: every folder with an openbox-3/themerc in ~/.themes, ~/.local/share/themes or /usr/share/themes."
        MwInfoRow { title: "Now"; value: page.current !== "" ? page.current : "Openbox's default" }
        Repeater {
            model: ObRc.themes
            delegate: MwRow {
                required property var modelData
                title: modelData.name
                subtitle: modelData.dir.replace(Quickshell.env("HOME"), "~")
                icon: modelData.name === page.current ? Theme.icCheck : ""
                MwButton {
                    text: modelData.name === page.current ? "In use" : "Use"
                    kind: modelData.name === page.current ? "default" : "suggested"
                    enabled: modelData.name !== page.current && !ObRc.busy
                    onClicked: page.pick(modelData.name)
                }
            }
        }
        MwRow {
            title: "obconf"
            subtitle: ObRc.obconf !== "" ? "The classic Openbox configuration tool is installed: " + ObRc.obconf : "Not installed (obconf or obconf-qt). Install it to get more themes and options"
            MwButton { text: "Open obconf"; enabled: ObRc.obconf !== ""; onClicked: ObRc.openObconf() }
            MwButton { text: "Read themes again"; kind: "flat"; onClicked: ObRc.refresh() }
        }
    }

    MwGroup {
        title: "Title bar"
        description: "Which buttons a window has, left to right (the title is always there). Written to rc.xml as <titleLayout>."
        Repeater {
            model: ["N", "D", "S", "I", "M", "C"]
            delegate: MwSwitchRow {
                required property string modelData
                title: page.buttonNames[modelData]
                checked: page.layoutHas(modelData)
                onToggled: v => page.layoutToggle(modelData)
            }
        }
        MwInfoRow { title: "Layout"; value: page.layout }
        MwSwitchRow {
            title: "Keep the border when a window has no decorations"
            checked: ObRc.flag("theme", "keepBorder", true)
            onToggled: v => ObRc.setOpt("theme/keepBorder", v ? "yes" : "no")
        }
        MwSwitchRow {
            title: "Animate minimizing"
            checked: ObRc.flag("theme", "animateIconify", true)
            onToggled: v => ObRc.setOpt("theme/animateIconify", v ? "yes" : "no")
        }
    }

    MwGroup {
        title: "Fonts"
        description: "Openbox draws its own text, so its fonts are set in rc.xml, not by the theme."
        MwChoiceRow {
            title: "For"
            options: page.places
            current: page.fontPlace
            onPicked: v => page.fontPlace = v
        }
        MwEntryRow {
            title: "Font"
            subtitle: "A font family, for example " + Theme.font
            fieldWidth: 240
            text: page.font.name
            placeholder: Theme.font
            onAccepted: v => { if (v.trim() !== "") page.setFont("name", v.trim()); }
        }
        MwSpinRow {
            title: "Size"
            from: 6; to: 32; step: 1; unit: " pt"
            value: parseFloat(page.font.size) || 10
            onMoved: v => page.setFont("size", String(Math.round(v)))
        }
        MwSwitchRow {
            title: "Bold"
            checked: page.font.weight === "bold"
            onToggled: v => page.setFont("weight", v ? "bold" : "normal")
        }
        MwRow {
            title: "Use the shell font"
            subtitle: Theme.font + ", " + Theme.fontSize + " px, for every place"
            MwButton {
                text: "Apply"
                onClicked: { for (const p of page.places) ObRc.setFont(p.v, Theme.font, String(Math.max(6, Math.round(Theme.fontSize * 0.75))), p.v === "ActiveWindow" || p.v === "MenuHeader" ? "bold" : "normal", "normal"); }
            }
        }
    }
}
