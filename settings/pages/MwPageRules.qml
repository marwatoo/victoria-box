import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../core"
import "../components"
import "../../wm"

// Window rules: the <applications> section of rc.xml. A rule says "when a window like this opens, do that": put it on a desktop, take
// off its title bar, open it maximized or above the others, keep it out of the window list ...
//  * A window is matched by its class (the name Openbox shows in obconf; "Firefox", "Alacritty", "Thunar" ...), and / or its name, role,
//    title or type. Wildcards * and ? work. Several fields must all match.
//  * "Use the focused window" fills the class and name in from the window you came from.
//  * Rules are read when a window opens: windows that are open already keep what they have.
MwPage {
    id: page

    Component.onCompleted: { ObRc.refresh(); ObRc.clearMessage(); }

    // ---- the rule being made
    property string mClass: ""
    property string mName: ""
    property string mRole: ""
    property string mTitle: ""
    property string mType: ""
    property string pDesktop: ""
    property string pDecor: ""
    property string pMax: ""
    property string pFull: ""
    property string pLayer: ""
    property string pFocus: ""
    property string pTaskbar: ""
    property string pPager: ""
    property string pIconic: ""
    property string pShade: ""
    property string pX: ""
    property string pY: ""
    property string pW: ""
    property string pH: ""

    readonly property var triState: [{ v: "", label: "As is" }, { v: "yes", label: "Yes" }, { v: "no", label: "No" }]
    readonly property bool hasMatch: [mClass, mName, mRole, mTitle, mType].some(x => x.trim() !== "")
    readonly property bool hasAction: [pDesktop, pDecor, pMax, pFull, pLayer, pFocus, pTaskbar, pPager, pIconic, pShade, pW, pH].some(x => x.trim() !== "")
                                      || (pX.trim() !== "" && pY.trim() !== "")

    function reset() {
        mClass = mName = mRole = mTitle = mType = "";
        pDesktop = pDecor = pMax = pFull = pLayer = pFocus = pTaskbar = pPager = pIconic = pShade = pX = pY = pW = pH = "";
    }
    function fromFocused() {
        const f = Openbox.focused;
        if (!f) return;
        mClass = f.appId || "";
        mName = f.instance || "";
        mRole = ""; mTitle = ""; mType = "";
    }
    function add() {
        const spec = {
            match: { class: mClass, name: mName, role: mRole, title: mTitle, type: mType },
            props: { desktop: pDesktop, decor: pDecor, maximized: pMax, fullscreen: pFull, layer: pLayer, focus: pFocus,
                     skip_taskbar: pTaskbar, skip_pager: pPager, iconic: pIconic, shade: pShade },
            position: { x: pX, y: pY },
            size: { width: pW, height: pH }
        };
        ObRc.addRule(spec);
        reset();
    }
    function matchText(m) {
        const k = Object.keys(m);
        return k.map(x => x + " = " + m[x]).join("  ·  ");
    }
    function actionText(p) {
        const out = [];
        for (const k in p) {
            const v = p[k];
            if (typeof v === "object") {
                if (k === "position") out.push("position " + v.x + "," + v.y);
                else if (k === "size") out.push("size " + (v.width || "-") + " × " + (v.height || "-"));
            } else out.push(k + " " + v);
        }
        return out.join("  ·  ");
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
        title: "New rule"
        description: "Which windows, then what to do with them. Leave a field empty to ignore it."

        MwRow {
            title: "Use the focused window"
            subtitle: Openbox.focused ? "Class “" + Openbox.focused.appId + "”, name “" + Openbox.focused.instance + "”" : "No window has the focus"
            MwButton { text: "Fill in"; enabled: !!Openbox.focused; onClicked: page.fromFocused() }
        }
        MwEntryRow { title: "Class"; subtitle: "Firefox, Thunar, Alacritty …"; fieldWidth: 220; text: page.mClass; placeholder: "any"; onAccepted: v => page.mClass = v.trim() }
        MwEntryRow { title: "Name"; subtitle: "The instance name of the window"; fieldWidth: 220; text: page.mName; placeholder: "any"; onAccepted: v => page.mName = v.trim() }
        MwEntryRow { title: "Role"; fieldWidth: 220; text: page.mRole; placeholder: "any"; onAccepted: v => page.mRole = v.trim() }
        MwEntryRow { title: "Title"; subtitle: "Part of the title: use * around it"; fieldWidth: 220; text: page.mTitle; placeholder: "any"; onAccepted: v => page.mTitle = v.trim() }
        MwSegRow {
            title: "Type"
            options: [{ v: "", label: "Any" }, { v: "normal", label: "Normal" }, { v: "dialog", label: "Dialog" }, { v: "utility", label: "Utility" }, { v: "splash", label: "Splash" }]
            current: page.mType
            onPicked: v => page.mType = v
        }

        MwEntryRow { title: "Desktop"; subtitle: "A number (1 = first) or  all  for every desktop"; fieldWidth: 120; text: page.pDesktop; placeholder: "as is"; onAccepted: v => page.pDesktop = v.trim() }
        MwSegRow { title: "Title bar and borders"; options: page.triState; current: page.pDecor; onPicked: v => page.pDecor = v }
        MwSegRow { title: "Maximized"; options: [{ v: "", label: "As is" }, { v: "yes", label: "Yes" }, { v: "no", label: "No" }, { v: "horizontal", label: "Wide" }, { v: "vertical", label: "Tall" }]; current: page.pMax; onPicked: v => page.pMax = v }
        MwSegRow { title: "Fullscreen"; options: page.triState; current: page.pFull; onPicked: v => page.pFull = v }
        MwSegRow { title: "Layer"; options: [{ v: "", label: "As is" }, { v: "above", label: "Above" }, { v: "normal", label: "Normal" }, { v: "below", label: "Below" }]; current: page.pLayer; onPicked: v => page.pLayer = v }
        MwSegRow { title: "Takes the focus when it opens"; options: page.triState; current: page.pFocus; onPicked: v => page.pFocus = v }
        MwSegRow { title: "Open minimized"; options: page.triState; current: page.pIconic; onPicked: v => page.pIconic = v }
        MwSegRow { title: "Open rolled up"; options: page.triState; current: page.pShade; onPicked: v => page.pShade = v }
        MwSegRow { title: "Hide from the window list"; options: page.triState; current: page.pTaskbar; onPicked: v => page.pTaskbar = v }
        MwSegRow { title: "Hide from the pager"; options: page.triState; current: page.pPager; onPicked: v => page.pPager = v }
        MwEntryRow { title: "Position X"; subtitle: "Pixels from the left, or center"; fieldWidth: 120; text: page.pX; placeholder: "as is"; onAccepted: v => page.pX = v.trim() }
        MwEntryRow { title: "Position Y"; subtitle: "Pixels from the top, or center"; fieldWidth: 120; text: page.pY; placeholder: "as is"; onAccepted: v => page.pY = v.trim() }
        MwEntryRow { title: "Width"; subtitle: "Pixels, or a percentage such as 60%"; fieldWidth: 120; text: page.pW; placeholder: "as is"; onAccepted: v => page.pW = v.trim() }
        MwEntryRow { title: "Height"; fieldWidth: 120; text: page.pH; placeholder: "as is"; onAccepted: v => page.pH = v.trim() }

        MwRow {
            title: "Add the rule"
            subtitle: !page.hasMatch ? "Say which windows first" : !page.hasAction ? "Choose at least one thing to do" : ""
            MwButton { text: "Clear"; kind: "flat"; onClicked: page.reset() }
            MwButton { text: "Add rule"; kind: "suggested"; enabled: page.hasMatch && page.hasAction && !ObRc.busy; onClicked: page.add() }
        }
    }

    MwGroup {
        title: "Your rules"
        description: "From the <applications> section of rc.xml. They apply to windows that open from now on."
        MwInfoRow { visible: ObRc.rules.length === 0; title: "No rules yet" }
        Repeater {
            model: ObRc.rules
            delegate: MwRow {
                id: row
                required property var modelData
                title: page.matchText(modelData.match)
                subtitle: page.actionText(modelData.props)
                MwButton { text: "Remove"; kind: "flat"; enabled: !ObRc.busy; onClicked: ObRc.delRule(row.modelData.n) }
            }
        }
        MwRow {
            title: "Edit rc.xml by hand"
            MwButton { text: "Open"; onClicked: ObRc.editFile() }
            MwButton { text: "Read again"; onClicked: ObRc.refresh() }
        }
    }
}
