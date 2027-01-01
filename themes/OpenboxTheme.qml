pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core"
import "../wm"

// Keeps Openbox in step with the colour theme picked in the settings window (Settings > Appearance, or the day / night schedule).
// scripts/marwatu-obtheme.py turns the palette into a real Openbox theme, ~/.themes/<Config.openboxThemeName>/openbox-3/themerc, so obconf lists
// it like any other theme, selects it in rc.xml (<theme><name>) and runs `openbox --reconfigure`: title bars, borders, buttons, the
// root menu and the Alt+Tab / desktop pop-ups all take the colours of the shell. Nothing is written when the theme is already right.
//
// Settings.openboxFollowTheme (Settings > Appearance, Settings > Openbox > Theme) switches this off; a theme you pick yourself in obconf or in
// the settings page then stays. Fonts are not touched (Settings > Openbox > Theme has them).
Singleton {
    id: root

    readonly property bool ready: true
    readonly property string themeName: Config.openboxThemeName
    property bool busy: false
    property string error: ""

    // re-evaluated by itself when Settings.theme or Settings.openboxFollowTheme changes (Theme.pal is read here)
    readonly property string wanted: (Settings.loaded && Settings.openboxFollowTheme) ? JSON.stringify(Theme.pal) : ""
    onWantedChanged: debounce.restart()
    Timer { id: debounce; interval: 400; onTriggered: root.sync() }

    function sync() { if (root.wanted !== "") apply(); }

    // make the theme now (also from the settings page's button)
    function apply() {
        if (busy) { again = true; return; }
        busy = true;
        proc.command = ["python3", Quickshell.shellPath("scripts/marwatu-obtheme.py"), themeName, JSON.stringify(Theme.pal),
                        "--rc", Config.openboxRc, "--dir", Config.openboxThemeDir];
        proc.running = true;
    }
    property bool again: false

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: {
                let o = null;
                try { o = JSON.parse(text); } catch (e) { }
                root.error = o && !o.ok ? (o.error || "") : "";
            }
        }
        onExited: {
            root.busy = false;
            ObRc.refresh();
            if (root.again) { root.again = false; root.sync(); }
        }
    }
    Component.onCompleted: debounce.start()
}
