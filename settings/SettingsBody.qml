import QtQuick
import QtQuick.Layouts
import Quickshell
import "../core"
import "../wm"
import "components"
import "pages"

// Everything inside the Victoria-Box settings window (pages, sidebar, search); the window around it is SettingsWindowX11.qml.
// The "Openbox" group edits Openbox itself: desktops and focus, shortcuts and window rules (rc.xml), the root menu (menu.xml),
// the Openbox theme and the autostart script.
Item {
    id: win
    property real appear: 0
    Component.onCompleted: { SettingsApp.query = ""; appear = 1; }
    Behavior on appear { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }


    function g(cp) { return Theme.glyph(cp); }

    // id, title, sidebar group, icon, search keywords
    readonly property var allPages: [
        { id: "appearance",    title: "Appearance",          group: "Shell",        icon: g(0xf03d8), kw: "theme colors colours dark light font wallpaper cursor accent radius background lock screen openbox st foot micro" },
        { id: "panel",         title: "Panel",               group: "Shell",        icon: g(0xf056e), kw: "panel bar taskbar modules music equalizer widgets tray hide show weather cpu ram temperature network speed vpn window list desktops icons names" },
        { id: "notifications", title: "Notifications",      group: "Shell",        icon: Theme.icBell, kw: "notify popup do not disturb dnd toast history mute" },
        { id: "desktops",      title: "Desktops",            group: "Openbox",      icon: g(0xf05b0), kw: "openbox desktops workspaces number names focus follow mouse placement new windows rc.xml" },
        { id: "shortcuts",     title: "Shortcuts",           group: "Openbox",      icon: g(0xf0633), kw: "openbox keybindings hotkeys keys bind rebind change conflict super shortcut rc.xml" },
        { id: "rules",         title: "Window rules",        group: "Openbox",      icon: g(0xf0236), kw: "openbox window rules app class desktop decorations maximized layer position size applications rc.xml" },
        { id: "menu",          title: "Menu",                group: "Openbox",      icon: g(0xf035c), kw: "openbox menu root menu right click desktop menu.xml programs submenu separator" },
        { id: "obtheme",       title: "Theme",               group: "Openbox",      icon: g(0xf03d8), kw: "openbox theme obconf title bar borders buttons fonts follow shell theme colours themerc" },
        { id: "startup",       title: "Startup",             group: "Openbox",      icon: g(0xf0425), kw: "openbox startup autostart boot login programs apps run nitrogen replaced" },
        { id: "picom",         title: "Compositor",          group: "Compositor",   icon: g(0xf0379), kw: "picom blur shadow corners rounded fading opacity transparency vsync backend" },
        { id: "picomanim",     title: "Animations",          group: "Compositor",   icon: Theme.icPlay, kw: "picom animation slide fade zoom duration open close" },
        { id: "picomrules",    title: "Window rules",        group: "Compositor",   icon: g(0xf0236), kw: "picom rules window class blur shadow opacity per app" },
        { id: "network",       title: "Network",             group: "Connectivity", icon: g(0xf05a9), kw: "wifi wi-fi ethernet internet wireless connection" },
        { id: "bluetooth",     title: "Bluetooth",           group: "Connectivity", icon: Theme.icBt, kw: "bluetooth devices pair headset speaker" },
        { id: "kdeconnect",    title: "KDE Connect",         group: "Connectivity", icon: Theme.icPhone, kw: "phone android kde connect gsconnect pair notifications clipboard sync ping remote" },
        { id: "localsend",     title: "LocalSend",           group: "Connectivity", icon: Theme.icShare, kw: "local send localsend share files airdrop nearby transfer receive pin password folder text phone" },
        { id: "remote",        title: "Remote control",      group: "Connectivity", icon: Theme.icTablet, avail: Config.remoteAvailable, kw: "remote control browser web phone tablet touchpad mouse keyboard pin media volume brightness lan http https server" },
        { id: "display",       title: "Display & Night light", group: "Devices",    icon: g(0xf0379), kw: "brightness fade osd screen monitor night light warm redshift gammastep resolution xrandr" },
        { id: "sound",         title: "Sound",               group: "Devices",      icon: Theme.icVolHigh, kw: "audio volume microphone output input speaker pipewire mute" },
        { id: "power",         title: "Power & Battery",     group: "Devices",      icon: Theme.icBat[10], kw: "battery profile performance saver suspend lock lockscreen password idle charge caffeine" },
        { id: "datetime",      title: "Date & Time",         group: "System",       icon: Theme.icClock, kw: "clock time date timezone ntp 24 hour calendar week format" },
        { id: "privacy",       title: "Privacy & Clipboard", group: "System",       icon: Theme.icClipboard, kw: "clipboard history privacy microphone camera screenshot" },
        { id: "clean",         title: "Clean",               group: "System",       icon: Theme.icTrashAll, kw: "clean cleanup tmp temp temporary cache trash bin core dump free space delete disk" },
        { id: "apps",          title: "Applications",        group: "System",       icon: g(0xf08c6), kw: "terminal files emoji youtube default" },
        { id: "system",        title: "System",              group: "About",        icon: Theme.icSys, kw: "updates packages dependencies config reload reset openbox picom backup" },
        { id: "about",         title: "About",               group: "About",        icon: g(0xf02fd), kw: "version marwatu info kernel os" }
    ]

    readonly property var pages: allPages.filter(p => p.avail !== false)

    readonly property var pageById: {
        const m = {};
        for (const p of pages) m[p.id] = p;
        return m;
    }
    readonly property var current: pageById[SettingsApp.page] || pages[0]

    // sidebar entries: group headers + pages (a flat list of matches while searching)
    readonly property var sideModel: {
        const q = SettingsApp.query.trim().toLowerCase();
        const out = [];
        if (q !== "") {
            for (const p of pages)
                if ((p.title + " " + p.group + " " + p.kw).toLowerCase().indexOf(q) >= 0) out.push(p);
            return out;
        }
        let last = "";
        for (const p of pages) {
            if (p.group !== last) { out.push({ header: true, title: p.group }); last = p.group; }
            out.push(p);
        }
        return out;
    }

    function step(d) {
        const list = sideModel.filter(e => !e.header);
        if (list.length === 0) return;
        let i = list.findIndex(e => e.id === SettingsApp.page);
        i = i < 0 ? 0 : (i + d + list.length) % list.length;
        SettingsApp.page = list[i].id;
    }

    Shortcut { sequence: "Ctrl+F"; onActivated: search.forceActiveFocus() }
    Shortcut { sequences: ["Ctrl+W", "Ctrl+Q"]; onActivated: SettingsApp.hide() }
    Shortcut { sequence: "Ctrl+PgDown"; onActivated: win.step(1) }
    Shortcut { sequence: "Ctrl+PgUp"; onActivated: win.step(-1) }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: Theme.radius + 6
        color: Theme.bg
        clip: true
        opacity: win.appear
        scale: 0.97 + 0.03 * win.appear

    Item {
        id: root
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (SettingsApp.query !== "") SettingsApp.query = "";
            else if (search.activeFocus) root.forceActiveFocus();
            else SettingsApp.hide();
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // ================================================================ sidebar
            Item {
                Layout.preferredWidth: Marwatu.sideW
                Layout.fillHeight: true

                // rounded on the left (the dialog's corners), square on the right: a plain rectangle covers the right half's corners
                Rectangle { anchors.fill: parent; radius: card.radius; color: Qt.darker(Theme.bg, 1.3) }
                Rectangle { anchors.right: parent.right; width: card.radius + 2; height: parent.height; color: Qt.darker(Theme.bg, 1.3) }

                Rectangle {
                    anchors.right: parent.right
                    width: 1; height: parent.height
                    color: Theme.border
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    anchors.rightMargin: 13
                    spacing: 10

                    // name + version
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        spacing: 8
                        Text {
                            text: Theme.icSettings
                            color: Theme.accent
                            font.family: Theme.font; font.pixelSize: Theme.iconSize + 5
                        }
                        Text {
                            text: Marwatu.name
                            color: Theme.white
                            font.family: Theme.font; font.pixelSize: Theme.fontSize + 3; font.bold: true
                        }
                        Text {
                            visible: Marwatu.edition !== ""
                            text: Marwatu.edition
                            color: Theme.dim
                            font.family: Theme.font; font.pixelSize: Theme.fontSize - 2
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: 1
                        }
                    }

                    // search
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: 10
                        color: Theme.alt
                        border.width: 1
                        border.color: search.activeFocus ? Theme.accent : Theme.border
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10; anchors.rightMargin: 10
                            spacing: 8
                            Text {
                                text: Theme.icFind
                                color: Theme.dim
                                font.family: Theme.font; font.pixelSize: Theme.iconSize
                            }
                            TextInput {
                                id: search
                                Layout.fillWidth: true
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                selectByMouse: true
                                color: Theme.fg
                                selectionColor: Theme.accent
                                font.family: Theme.font; font.pixelSize: Theme.fontSize - 1
                                text: SettingsApp.query
                                onTextChanged: if (text !== SettingsApp.query) SettingsApp.query = text
                                Keys.onDownPressed: win.step(1)
                                Keys.onUpPressed: win.step(-1)
                                Keys.onReturnPressed: {
                                    const first = win.sideModel.find(e => !e.header);
                                    if (first) SettingsApp.page = first.id;
                                    SettingsApp.query = "";
                                    root.forceActiveFocus();
                                }
                                Text {
                                    visible: search.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Search  (Ctrl+F)"
                                    color: Theme.dim
                                    font: search.font
                                }
                            }
                        }
                    }

                    // pages
                    MwFlick {
                        id: sideFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: sideCol.implicitHeight
                        clip: true
                        wheelStep: 80

                        Column {
                            id: sideCol
                            width: parent.width
                            spacing: 2

                            Repeater {
                                model: win.sideModel
                                delegate: Item {
                                    id: it
                                    required property var modelData
                                    readonly property bool isHeader: it.modelData.header === true
                                    readonly property bool sel: !isHeader && SettingsApp.page === it.modelData.id
                                    width: sideCol.width
                                    height: isHeader ? 32 : 40
                                    // keep the selected page in view when it changes (Ctrl+PgDn, search, opening a given page)
                                    onSelChanged: if (sel) Qt.callLater(() => sideFlick.ensureVisible(it.y, it.height))
                                    Component.onCompleted: if (sel) Qt.callLater(() => sideFlick.ensureVisible(it.y, it.height))

                                    Text {
                                        visible: it.isHeader
                                        anchors.left: parent.left; anchors.leftMargin: 12
                                        anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                                        text: it.modelData.title
                                        color: Theme.dim
                                        font.family: Theme.font; font.pixelSize: Theme.fontSize - 3; font.bold: true
                                        font.capitalization: Font.AllUppercase
                                        font.letterSpacing: 1
                                    }
                                    MouseArea {
                                        id: ma
                                        visible: !it.isHeader
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: SettingsApp.page = it.modelData.id
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 10
                                            color: it.sel ? Theme.accent : (ma.containsMouse ? Theme.alt : "transparent")
                                            Behavior on color { ColorAnimation { duration: 120 } }
                                        }
                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12; anchors.rightMargin: 10
                                            spacing: 12
                                            Text {
                                                text: it.modelData.icon
                                                color: it.sel ? Theme.accentText : Theme.accentLight
                                                font.family: Theme.font; font.pixelSize: Theme.iconSize + 2
                                                Layout.preferredWidth: 22
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: it.modelData.title
                                                elide: Text.ElideRight
                                                color: it.sel ? Theme.accentText : Theme.fg
                                                font.family: Theme.font; font.pixelSize: Theme.fontSize - 1
                                                font.bold: it.sel
                                            }
                                        }
                                    }
                                }
                            }
                            Text {
                                visible: win.sideModel.length === 0
                                width: sideCol.width
                                topPadding: 20
                                horizontalAlignment: Text.AlignHCenter
                                text: "Nothing found"
                                color: Theme.dim
                                font.family: Theme.font; font.pixelSize: Theme.fontSize - 1
                            }
                        }
                    }
                }
            }

            // ================================================================ content
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // header bar (there is no title bar: the close button lives here)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width; height: 1
                        color: Theme.border
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 28; anchors.rightMargin: 14
                        spacing: 10
                        Text {
                            text: win.current.icon
                            color: Theme.accentLight
                            font.family: Theme.font; font.pixelSize: Theme.iconSize + 4
                        }
                        Text {
                            Layout.fillWidth: true
                            text: win.current.title
                            elide: Text.ElideRight
                            color: Theme.white
                            font.family: Theme.font; font.pixelSize: Theme.fontSize + 4; font.bold: true
                        }
                        MwButton {
                            visible: win.resettable
                            text: win.armPage ? "Click again to reset" : "Reset this page"
                            kind: win.armPage ? "destructive" : "flat"
                            onClicked: {
                                if (win.armPage) { win.resetPage(); win.armPage = false; }
                                else { win.armPage = true; armTimer.restart(); }
                            }
                        }
                        MwButton { icon: Theme.icClose; kind: "flat"; onClicked: SettingsApp.hide() }
                    }
                }

                Loader {
                    id: pageLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: win.comps[SettingsApp.page] || compAppearance
                    onItemChanged: fade.restart()
                    NumberAnimation {
                        id: fade
                        target: pageLoader; property: "opacity"
                        from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic
                    }
                }
            }
        }
        // the outline is drawn last so nothing (the sidebar, a page) covers it, and it follows the rounded corners
        Rectangle {
            anchors.fill: parent
            z: 100
            radius: card.radius
            color: "transparent"
            border.width: 1
            border.color: Theme.border
        }
    }
    }

    // ---------------------------------------------------------------- reset this page
    // the shell settings each page owns (Settings.qml)
    readonly property var pageKeys: ({
        appearance: ["barHeight", "fontFamily", "fontSize", "footFollowTheme", "footLive", "openboxFollowTheme", "radius", "theme", "themeAuto", "themeDay", "themeNight", "wallpaperDir"],
        panel: ["taskGroup", "taskFollow", "modulesOn", "modulesOff", "musicBar", "musicBars", "musicColor", "musicSpeed", "netspeedBits", "reloadToast", "tagDisplay", "tagIcons", "tagNames", "weatherCity", "weatherMinutes", "weatherUnits"],
        notifications: ["dndFrom", "dndSchedule", "dndTo", "maxToasts", "notifGroup", "notifHistory", "toastMs", "toastPosition"],
        display: ["briSmooth", "briStep", "nlDay", "nlFade", "nlLat", "nlLon", "nlNight"],
        sound: ["volumeStep"],
        power: ["batteryCritical", "batterySuspend", "batteryWarn", "chargeNotify", "lockAvatarSize", "lockBeforeSuspend", "lockBlur", "lockBlurAmount", "lockBuiltin", "lockClockBold", "lockClockColor", "lockClockSeconds", "lockClockSize", "lockDateFormat", "lockDim", "lockHint", "lockIdleMin", "lockImage", "lockNotifNames", "lockNotifs", "lockOnLogind", "lockShowAvatar", "lockShowBattery", "lockShowBottom", "lockShowClock", "lockShowDate", "lockShowMedia", "lockShowUser", "lockTextColor", "lockTint", "lockWallpaper", "powerAuto", "powerBattery", "powerLow", "powerPlugged"],
        datetime: ["clock24", "clockSeconds", "dateFormat", "weekStart"],
        privacy: ["clipImages", "clipMaxItems", "clipPersist", "clipTtlHours"],
        apps: ["emojiCols", "emojiSimple", "emojiTones", "filesHidden", "filesSort", "filesStart", "terminal", "ytdlFolder"],
        kdeconnect: ["kdcEnabled"],
        localsend: ["localsendEnabled", "localsendAlias", "localsendPort", "localsendHttps", "localsendDir", "localsendPin", "localsendAccept"],
        remote: ["remoteEnabled", "remotePort", "remoteHttps"]
    })
    readonly property bool resettable: (pageKeys[SettingsApp.page] || []).length > 0
    property bool armPage: false
    onResettableChanged: armPage = false
    Timer { id: armTimer; interval: 4000; onTriggered: win.armPage = false }

    function resetPage() { Settings.resetKeys(pageKeys[SettingsApp.page] || []); }

    // ---------------------------------------------------------------- pages
    readonly property var comps: ({
        appearance: compAppearance, panel: compPanel, notifications: compNotifications,
        desktops: compDesktops, shortcuts: compShortcuts, rules: compRules, menu: compMenu, obtheme: compObTheme, startup: compStartup,
        picom: compPicom, picomanim: compPicomAnim, picomrules: compPicomRules,
        network: compNetwork, bluetooth: compBluetooth, kdeconnect: compKdeConnect, localsend: compLocalSend, remote: compRemote,
        display: compDisplay, sound: compSound, power: compPower,
        datetime: compDatetime, privacy: compPrivacy, clean: compClean, apps: compApps,
        system: compSystem, about: compAbout
    })
    Component { id: compAppearance;    MwPageAppearance {} }
    Component { id: compPanel;         MwPagePanel {} }
    Component { id: compNotifications; MwPageNotifications {} }
    Component { id: compDesktops;      MwPageDesktops {} }
    Component { id: compShortcuts;     MwPageShortcuts {} }
    Component { id: compRules;         MwPageRules {} }
    Component { id: compMenu;          MwPageMenu {} }
    Component { id: compObTheme;       MwPageObTheme {} }
    Component { id: compStartup;       MwPageStartup {} }
    Component { id: compPicom;         MwPagePicom {} }
    Component { id: compPicomAnim;     MwPagePicomAnimations {} }
    Component { id: compPicomRules;    MwPagePicomRules {} }
    Component { id: compNetwork;       MwPageNetwork {} }
    Component { id: compBluetooth;     MwPageBluetooth {} }
    Component { id: compKdeConnect;    MwPageKdeConnect {} }
    Component { id: compLocalSend;     MwPageLocalSend {} }
    Component { id: compRemote;        MwPageRemote {} }
    Component { id: compDisplay;       MwPageDisplay {} }
    Component { id: compSound;         MwPageSound {} }
    Component { id: compPower;         MwPagePower {} }
    Component { id: compDatetime;      MwPageDateTime {} }
    Component { id: compPrivacy;       MwPagePrivacy {} }
    Component { id: compClean;         MwPageClean {} }
    Component { id: compApps;          MwPageApps {} }
    Component { id: compSystem;        MwPageSystem {} }
    Component { id: compAbout;         MwPageAbout {} }
}
