import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import "../core"
import "../services"
import "../settings"
import "../wm"

PanelWindow {
    id: bar

    required property var modelData
    screen: modelData

    // the panel: a flat strip across the bottom of the screen (core/ShellLayout.qml). Openbox keeps windows clear of it by itself
    // (the panel window reserves its space with _NET_WM_STRUT_PARTIAL).
    anchors { bottom: true; left: true; right: true }
    implicitHeight: ShellLayout.barH
    color: "transparent"

    // ---------------------------------------------------------------- state
    function column(name, off) { return Config.rightOrder.indexOf(name) * 2 + off; }
    readonly property var mon: Wm.forOutput(screen.name)
    readonly property string title: mon.title !== "" ? mon.title : mon.appid

    // audio (see Audio.qml)
    readonly property real vol: Audio.vol
    readonly property bool muted: Audio.muted

    // battery level of the connected bluetooth headset, when it is the default output (-1 = none)
    readonly property int btBattery: {
        const n = Audio.sink ? (Audio.sink.name || "") : "";
        if (!/^bluez/.test(n)) return -1;
        const devs = Bluetooth.devices ? Bluetooth.devices.values : [];
        for (let i = 0; i < devs.length; i++) {
            const d = devs[i];
            if (d.connected && d.batteryAvailable && n.indexOf(String(d.address).replace(/:/g, "_")) >= 0)
                return Math.round(d.battery * 100);
        }
        return -1;
    }

    // number of connected bluetooth devices
    readonly property int btCount: {
        const devs = Bluetooth.devices ? Bluetooth.devices.values : [];
        let n = 0;
        for (let i = 0; i < devs.length; i++) if (devs[i].connected) n++;
        return n;
    }
    readonly property bool btOn: !!Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled

    // x (screen coordinates) of a module's centre, for popups hanging under it
    function centerOf(item) { return item.mapToItem(null, 0, 0).x + item.width / 2; }
    // battery
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBat: !!(bat && bat.ready && bat.isLaptopBattery)
    readonly property int batPct: hasBat ? Math.round(bat.percentage * 100) : 0
    readonly property bool batCharging: hasBat && (bat.state === UPowerDeviceState.Charging
                                                  || bat.state === UPowerDeviceState.FullyCharged)

    // the occasional modules show when unfolded, or always when the fold chevron is disabled in Config.modules

    // popups opened from a key binding hang under the real module: tell Ui where each one is
    readonly property var anchorItems: ({ launcher: launcherItem, media: mediaItem, shot: shotItem, clip: clipItem, notifs: notifItem,
                                           kdc: kdcItem, localsend: lsItem, brightness: briItem, audio: volItem, bt: btItem, clock: clockItem, battery: batItem,
                                           wifi: netItem, power: powerItem, nightlight: nightItem, quick: quickItem, qr: qrItem,
                                           keyboard: kbItem, settings: settingsItem, updates: updatesItem, sysmon: sysItem, weather: weatherItem })
    function registerAnchors() {
        for (const k in anchorItems) Ui.anchors[k + "@" + screen.name] = { item: anchorItems[k], left: 0 };
    }
    Component.onCompleted: registerAnchors()

    // A module that opens a popup which another module also opens (the network speed opens the system monitor popup):
    // the popup must hang under the module that was clicked, not under the other one.
    property Item followItem: null
    property string followPanel: ""
    function openUnder(name, item) {
        followItem = item;
        followPanel = name;
        Ui.toggleAt(name, bar.centerOf(item), bar.screen.name);
    }
    Connections {
        target: Ui
        function onPanelChanged() { if (Ui.panel !== bar.followPanel) bar.followPanel = ""; }
    }
    // The bar re-flows while a popup is open (a label grows, a module shows up or folds away, the clock ticks over):
    // keep the popup centred under its module instead of leaving it where the module used to be.
    Timer {
        interval: 120
        repeat: true
        running: Ui.panel !== "" && Ui.screenName === bar.screen.name && Ui.anchorX >= 0
        onTriggered: {
            const it = (bar.followPanel === Ui.panel && bar.followItem) ? bar.followItem : bar.anchorItems[Ui.panel];
            if (!it || !it.visible) return;
            const x = bar.centerOf(it);
            if (Math.abs(x - Ui.anchorX) > 0.5) Ui.anchorX = x;
        }
    }

    SystemClock { id: clock; precision: Settings.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes }

    // scroll over the desktops = previous / next desktop (wraps around)
    property real wheelAcc: 0
    function stepTag(dir) { Wm.stepTag(dir); }

    // ------------------------------------------------------------------ panel
    // Settings > Panel > "Translucent panel": only the background and its edge fade, the icons and text stay solid.
    readonly property real bgAlpha: Theme.barAlpha
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, bar.bgAlpha)
    }
    // a flat panel has no frame, only a thin line on the side that faces the desktop
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 1
        color: Qt.rgba(Theme.border.r, Theme.border.g, Theme.border.b, Math.min(1, bar.bgAlpha + 0.25))
    }

    // ============================== LEFT: Menu button + desktops
    MouseArea {
        anchors.fill: left
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            bar.wheelAcc += wheel.angleDelta.y;
            if (Math.abs(bar.wheelAcc) >= 120) {
                bar.stepTag(bar.wheelAcc > 0 ? -1 : 1);
                bar.wheelAcc = 0;
            }
        }
    }
    RowLayout {
        id: left
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        // application launcher (also: SUPER+q -> qs ipc call launcher toggle): the green "Menu" button
        BarItem {
            id: launcherItem
            icon: Theme.icApps
            iconColor: Theme.accent
            label: "Menu"
            pill: Theme.accent
            Layout.rightMargin: 4
            onClicked: Ui.toggle("launcher", bar.screen.name)
        }

        // the desktops (bar/TagStrip.qml)
        TagStrip {
            id: leftTags
            bar: bar
        }
    }

    // ============================== CENTER
    // the window list fills the space between the left block and the modules
    TaskList {
        id: taskList
        bar: bar
        anchors.verticalCenter: parent.verticalCenter
        height: 34
        x: left.x + left.width + 12
        width: Math.max(0, right.x - 12 - x)
    }

    // the title of the focused window is only measured: the media module gives a long title the room first
    TextMetrics {
        id: titleMetrics
        text: bar.title
        font.family: Theme.font
        font.pixelSize: Theme.fontSize
        font.bold: true
    }

    // ============================== RIGHT: status modules
    GridLayout {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        rows: 1
        columnSpacing: 2

        // music bar: animated bars while any player (music, or a video in a browser) is playing; look = settings popup
        Equalizer {
            Layout.row: 0; Layout.column: bar.column("media", 0)
            id: eqItem
            visible: Settings.musicBar && Config.has("media") && Media.anyPlaying
            bars: Settings.musicBars
            speed: Settings.musicSpeed
            mode: Settings.musicColor
            onClicked: bar.openUnder("media", eqItem)
        }

        // media (MPRIS): click = player panel, right click = play / pause, middle = next, wheel = next / previous
        BarItem {
            Layout.row: 0; Layout.column: bar.column("media", 1)
            id: mediaItem
            visible: Config.has("media") && Media.active !== null
            icon: Media.playing ? Theme.icPlay : Theme.icPause
            label: Media.active ? (Media.active.trackTitle || Media.active.identity) : ""
            // a long window title gets the room first: the track name shrinks (the title measures itself, so no layout loop)
            maxLabelWidth: titleMetrics.width > bar.width * 0.3 ? 90 : 150
            iconColor: Media.playing ? Theme.accentLight : Theme.dim
            textColor: Media.playing ? Theme.fg : Theme.dim
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Media.toggle();
                else if (mouse.button === Qt.MiddleButton) Media.next();
                else Ui.toggleAt("media", bar.centerOf(mediaItem), bar.screen.name);
            }
            onWheeled: delta => { if (delta > 0) Media.prev(); else Media.next(); }
        }

        // screen recording in progress: click = stop
        BarItem {
            Layout.row: 0; Layout.column: bar.column("privacy", 0)
            visible: Screenshot.recording
            icon: Theme.icRecord
            label: "REC"
            pill: Theme.red
            onClicked: Screenshot.record()
        }

        // privacy: shows only while an app uses the microphone, a camera or a screen share
        // (red = camera / screen, amber = microphone only). Click = which apps, right click = same
        BarItem {
            Layout.row: 0; Layout.column: bar.column("privacy", 1)
            id: privacyItem
            visible: Config.has("privacy") && Privacy.active
            icon: Privacy.icons
            label: Privacy.label
            maxLabelWidth: 110
            pill: Privacy.serious ? Theme.red : Theme.amber
            onClicked: Privacy.notifyDetails()
        }

        // keep awake: click = on / off (stays visible while on)
        BarItem {
            Layout.row: 0; Layout.column: bar.column("caffeine", 1)
            visible: Config.has("caffeine")
            icon: Theme.icCoffee
            iconColor: Caffeine.on ? Theme.yellow : Theme.dim
            onClicked: Caffeine.toggle()
        }

        // screenshot: click = options, right click = region shot right away
        BarItem {
            Layout.row: 0; Layout.column: bar.column("shot", 1)
            id: shotItem
            visible: Config.has("shot")
            icon: Theme.icCamera
            iconColor: Screenshot.busy ? Theme.yellow : Theme.accentLight
            onClicked: mouse => {
                if (Screenshot.busy) Screenshot.cancel();            // yellow = running: click to cancel
                else if (mouse.button === Qt.RightButton) Screenshot.region();
                else Ui.toggle("shot", bar.screen.name);
            }
        }

        // clipboard history: click = open, right click = pause / resume recording
        BarItem {
            Layout.row: 0; Layout.column: bar.column("clip", 1)
            id: clipItem
            visible: Config.has("clip")
            icon: Clip.paused ? Theme.icEyeOff : Theme.icClipboard
            iconColor: Clip.paused ? Theme.yellow : Theme.accentLight
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Clip.togglePause();
                else Ui.toggle("clip", bar.screen.name);
            }
        }

        // night light (folded with the other occasional modules; stays visible while it is forced on / off or broken):
        // click = popup (auto / on / off, warmth), right click = switch on / off (a switch that matches the schedule goes back to auto), wheel = warmer / cooler
        BarItem {
            Layout.row: 0; Layout.column: bar.column("nightlight", 1)
            id: nightItem
            visible: Config.has("nightlight")
            icon: NightLight.active ? Theme.icNight : Theme.icDay
            iconColor: NightLight.mode !== "auto" ? Theme.yellow : (NightLight.active ? Theme.accentLight : Theme.dim)
            pill: NightLight.error !== "" ? Theme.red : "transparent"     // red = the night light program failed to start
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) NightLight.toggle();
                else Ui.toggle("nightlight", bar.screen.name);
            }
            onWheeled: delta => NightLight.adjustTemp(delta > 0 ? 250 : -250)     // wheel = how warm
        }

        // notification center: click = open, right click = do not disturb
        BarItem {
            Layout.row: 0; Layout.column: bar.column("notifs", 1)
            id: notifItem
            visible: Config.has("notifs")
            icon: Notifs.quiet ? Theme.icBellOff : Theme.icBell
            label: Notifs.unread > 0 ? String(Notifs.unread) : ""
            iconColor: Notifs.quiet ? Theme.yellow : (Notifs.unread > 0 ? Theme.white : Theme.accentLight)
            pill: Notifs.unread > 0 && !Notifs.quiet ? Theme.accent : "transparent"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Notifs.toggleDnd();
                else Ui.toggle("notifs", bar.screen.name);
            }
        }

        // package updates: shows only while updates are waiting. Click = list, right click = check again
        BarItem {
            Layout.row: 0; Layout.column: bar.column("updates", 1)
            id: updatesItem
            visible: Config.has("updates") && Settings.updatesOn && Updates.count > 0
            icon: Theme.icDownload
            label: String(Updates.count)
            iconColor: Theme.yellow
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Updates.check();
                else Ui.toggle("updates", bar.screen.name);
            }
        }

        // KDE Connect (kdc.py): click = phone panel, right click = send clipboard to the phone(s)
        BarItem {
            Layout.row: 0; Layout.column: bar.column("kdc", 1)
            id: kdcItem
            visible: Config.has("kdc") && Config.kdcEnabled
            icon: Kdc.icon
            label: Kdc.label
            maxLabelWidth: 110
            iconColor: Kdc.fatal !== "" || Kdc.lowBattery ? Theme.yellow : (Kdc.online.length > 0 ? Theme.accentLight : Theme.dim)
            pill: Kdc.pairRequests > 0 ? Theme.amber : "transparent"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Kdc.sendClipboard("");
                else Ui.toggle("kdc", bar.screen.name);
            }
        }

        // LocalSend (localsend.py): click = popup (devices, incoming requests, progress), right click = look for devices again.
        // Shown while Settings > LocalSend > "Enable LocalSend" is on
        BarItem {
            Layout.row: 0; Layout.column: bar.column("localsend", 1)
            id: lsItem
            visible: Config.has("localsend") && Config.localsendEnabled
            icon: LocalSend.icon
            label: LocalSend.label
            maxLabelWidth: 80
            iconColor: LocalSend.fatal !== "" ? Theme.yellow : (LocalSend.up ? Theme.accentLight : Theme.dim)
            pill: LocalSend.pending > 0 || LocalSend.needPin > 0 ? Theme.amber : "transparent"
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) LocalSend.refresh();
                else Ui.toggle("localsend", bar.screen.name);
            }
        }

        // system monitor (off until switched on in Settings > Panel): CPU, RAM and temperature.
        // click = popup with graphs, disk and network, right click = btop in the terminal
        BarItem {
            Layout.row: 0; Layout.column: bar.column("sysmon", 1)
            id: sysItem
            visible: Config.has("sysmon")
            icon: Theme.icChip
            label: SysInfo.cpu + "%  " + SysInfo.memPercent + "%" + (SysInfo.temp >= 0 ? "  " + SysInfo.temp + "°" : "")
            iconColor: SysInfo.cpu >= 90 || SysInfo.temp >= 85 ? Theme.yellow : Theme.accentLight
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Quickshell.execDetached(Config.terminal.concat(["btop"]));
                else Ui.toggle("sysmon", bar.screen.name);
            }
        }

        // network speed (off until switched on): download / upload, click = the same popup as the system monitor
        BarItem {
            Layout.row: 0; Layout.column: bar.column("netspeed", 1)
            id: netspeedItem
            visible: Config.has("netspeed")
            icon: Theme.glyph(0xf05a9)
            label: "↓" + SysInfo.rate(SysInfo.rxBps, Settings.netspeedBits) + " ↑" + SysInfo.rate(SysInfo.txBps, Settings.netspeedBits)
            maxLabelWidth: 150
            onClicked: bar.openUnder("sysmon", netspeedItem)
        }

        // VPN: shows only while a VPN / WireGuard / tailscale tunnel is up. Click = network settings
        BarItem {
            Layout.row: 0; Layout.column: bar.column("vpn", 1)
            visible: Config.has("vpn") && Vpn.active
            icon: Theme.glyph(0xf0582)
            label: Vpn.label
            maxLabelWidth: 100
            pill: Theme.green
            onClicked: SettingsApp.show("network")
        }

        // brightness (only when the machine has a backlight): click = slider, wheel = +/-5%
        BarItem {
            Layout.row: 0; Layout.column: bar.column("brightness", 1)
            id: briItem
            visible: Config.has("brightness") && Brightness.available
            icon: Theme.icBrightness
            label: Brightness.percent + "%"
            onClicked: Ui.toggleAt("brightness", bar.centerOf(briItem), bar.screen.name)
            onWheeled: delta => Brightness.step((delta > 0 ? 1 : -1) * Settings.briStep / 100)
        }

        // volume: click = sound panel (volume, mic), right click = mute, middle click = mute mic, wheel = +/-5%
        BarItem {
            Layout.row: 0; Layout.column: bar.column("volume", 1)
            id: volItem
            visible: Config.has("volume")
            icon: bar.muted ? Theme.icVolMute
                : bar.vol < 0.34 ? Theme.icVolLow
                : bar.vol < 0.67 ? Theme.icVolMed : Theme.icVolHigh
            label: Math.round(bar.vol * 100) + "%"
                   + (bar.btBattery >= 0 ? "  " + Theme.icHeadset + " " + bar.btBattery + "%" : "")
                   + (Audio.mic && Audio.micMuted ? "  " + Theme.icMicOff : "")
            iconColor: bar.muted ? Theme.dim : Theme.accentLight
            textColor: bar.muted ? Theme.dim : Theme.fg
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Audio.toggleMute();
                else if (mouse.button === Qt.MiddleButton) Audio.toggleMicMute();
                else Ui.toggleAt("audio", bar.centerOf(volItem), bar.screen.name);
            }
            onWheeled: delta => Audio.setVolume(bar.vol + (delta > 0 ? 0.05 : -0.05))
        }

        // bluetooth: click = devices, right click = on / off
        BarItem {
            Layout.row: 0; Layout.column: bar.column("bluetooth", 1)
            id: btItem
            visible: Config.has("bluetooth") && !!Bluetooth.defaultAdapter
            icon: !bar.btOn ? Theme.icBtOff : (bar.btCount > 0 ? Theme.icBtOn : Theme.icBt)
            label: bar.btCount > 0 ? String(bar.btCount) : ""
            iconColor: !bar.btOn ? Theme.dim : (bar.btCount > 0 ? Theme.accent : Theme.accentLight)
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                else Ui.toggle("bt", bar.screen.name);
            }
        }

        // keyboard layout (fr / ma): click = popup with the layouts, right click / wheel = next layout
        BarItem {
            Layout.row: 0; Layout.column: bar.column("keyboard", 1)
            id: kbItem
            visible: Config.has("keyboard") && XKb.name !== ""
            icon: Theme.icKeyboard
            label: Wm.kbCode
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Wm.switchKeyboard();
                else Ui.toggle("keyboard", bar.screen.name);
            }
            onWheeled: delta => Wm.switchKeyboard()
        }

        // weather (off until switched on; city and units in Settings > Panel): click = details, right click = refresh
        BarItem {
            Layout.row: 0; Layout.column: bar.column("weather", 1)
            id: weatherItem
            visible: Config.has("weather")
            icon: Weather.icon
            label: Weather.label
            maxLabelWidth: 80
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Weather.refresh();
                else Ui.toggle("weather", bar.screen.name);
            }
        }

        // clock: click = calendar and details, right click = switch time / date
        BarItem {
            Layout.row: 0; Layout.column: bar.column("clock", 1)
            id: clockItem
            visible: Config.has("clock")
            icon: Ui.clockDate ? Theme.icCalendar : Theme.icClock
            label: Ui.clockDate ? Qt.formatDateTime(clock.date, Settings.dateFormat) : Qt.formatDateTime(clock.date, Settings.timeFormat)
            iconColor: Theme.yellow
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Ui.clockDate = !Ui.clockDate;
                else Ui.toggleAt("clock", bar.centerOf(clockItem), bar.screen.name);
            }
        }

        // battery: click = details (time left, power draw, health, power profile), right click = next power profile
        BarItem {
            Layout.row: 0; Layout.column: bar.column("battery", 1)
            id: batItem
            visible: Config.has("battery") && bar.hasBat
            icon: bar.batCharging ? Theme.icBatCharge : Theme.icBat[Math.min(10, Math.round(bar.batPct / 10))]
            label: bar.batPct + "%"
            pill: bar.batCharging ? Theme.green : (bar.batPct <= 15 ? Theme.red : "transparent")
            iconColor: bar.batPct <= 30 ? Theme.yellow : Theme.accentLight
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    const order = PowerProfiles.hasPerformanceProfile
                        ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
                        : [PowerProfile.PowerSaver, PowerProfile.Balanced];
                    PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length];
                } else Ui.toggleAt("battery", bar.centerOf(batItem), bar.screen.name);
            }
        }

        // network (icon only): click = Wi-Fi panel, right click = Wi-Fi on / off
        BarItem {
            Layout.row: 0; Layout.column: bar.column("network", 1)
            id: netItem
            visible: Config.has("network")
            icon: Net.icon
            iconColor: Net.kind === "none" ? Theme.dim : Theme.accentLight
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Net.setRadio(!Net.radio);
                else Ui.toggle("wifi", bar.screen.name);
            }
        }

        // system tray
        RowLayout {
            Layout.row: 0; Layout.column: bar.column("tray", 1)
            spacing: 2
            visible: Config.has("tray") && SystemTray.items.values.length > 0
            Repeater {
                model: Config.has("tray") ? SystemTray.items : []
                delegate: MouseArea {
                    id: trayItem
                    required property var modelData

                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 28
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    // click = the item's menu, right click = activate (open the app), middle = secondary action
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton) {
                            modelData.secondaryActivate();
                        } else if (mouse.button === Qt.RightButton) {
                            if (!modelData.onlyMenu) modelData.activate();
                            else if (modelData.hasMenu) openMenu();
                        } else if (modelData.hasMenu) {
                            openMenu();
                        } else {
                            modelData.activate();
                        }
                    }
                    function openMenu() {
                        // the menu is drawn by TrayMenu.qml in the panel overlay (full-screen, so
                        // x is in screen coordinates: the bar window starts at its left margin)
                        const p = trayItem.mapToItem(null, 0, 0);
                        Ui.openTray(modelData, p.x + trayItem.width / 2, bar.screen.name);
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius
                        color: trayItem.containsMouse ? Theme.alt : "transparent"
                    }
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 18
                        source: Icons.tray(trayItem.modelData.icon)
                    }
                }
            }
        }

        // settings: click = the MARWATU settings window, right click = reload the config
        BarItem {
            Layout.row: 0; Layout.column: bar.column("settings", 1)
            id: settingsItem
            visible: Config.has("settings")
            icon: Theme.icSettings
            iconColor: Theme.accentLight
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Quickshell.reload(false);
                else SettingsApp.toggle();
            }
        }

        // quick settings (off until switched on): Wi-Fi, Bluetooth, do not disturb, night light, caffeine, volume, brightness, power profile
        BarItem {
            Layout.row: 0; Layout.column: bar.column("quick", 1)
            id: quickItem
            visible: Config.has("quick")
            icon: Theme.icQuick
            iconColor: Theme.accentLight
            onClicked: Ui.toggle("quick", bar.screen.name)
        }

        // QR code generator (off until switched on): click = popup (text or Wi-Fi), right click = the Wi-Fi network in use
        BarItem {
            Layout.row: 0; Layout.column: bar.column("qr", 1)
            id: qrItem
            visible: Config.has("qr")
            icon: Theme.icQr
            iconColor: Theme.accentLight
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Qr.openWifi("");
                else bar.openUnder("qr", qrItem);
            }
        }

        // lock the screen (off until switched on; the power menu has it too)
        BarItem {
            Layout.row: 0; Layout.column: bar.column("lock", 1)
            visible: Config.has("lock")
            icon: Theme.icLock
            iconColor: Theme.accentLight
            onClicked: Ui.lock()
        }

        // power menu (lock / log out / reboot / shut down)
        BarItem {
            Layout.row: 0; Layout.column: bar.column("power", 1)
            id: powerItem
            visible: Config.has("power")
            icon: Theme.icPower
            iconColor: Theme.accent
            onClicked: Ui.toggle("power", bar.screen.name)
        }
    }
}
