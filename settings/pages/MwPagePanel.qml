import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../bar"
import "../../core"
import "../../services"
import "../components"
import "../../wm"

MwPage {
    id: page

    readonly property var labels: ({
        privacy:    ["Privacy indicator",   "Shows while an app uses the microphone, a camera or a screen share"],
        updates:    ["Package updates",     "Appears while updates are waiting"],
        media:      ["Media player",        "Current track and controls"],
        caffeine:   ["Keep awake",          "Stops the screen from blanking"],
        shot:       ["Screenshot",          ""],
        clip:       ["Clipboard history",   ""],
        notifs:     ["Notifications",       "Bell with the unread count"],
        nightlight: ["Night light",         ""],
        kdc:        ["Phone",               "KDE Connect"],
        localsend:  ["LocalSend",           "Send and receive files and text with the LocalSend app. Also needs Settings > LocalSend > Enable"],
        brightness: ["Brightness",          "Only on screens with a backlight"],
        volume:     ["Volume",              ""],
        bluetooth:  ["Bluetooth",           ""],
        keyboard:   ["Keyboard layout",     "FR / MA ..."],
        clock:      ["Clock",               "Click for the calendar, right click to switch time and date"],
        battery:    ["Battery",             "Only on laptops"],
        network:    ["Network",             ""],
        tray:       ["System tray",         "Icons of running apps"],
        power:      ["Power menu",          "Lock, log out, reboot, shut down"],
        sysmon:     ["System monitor",      "CPU, memory and temperature. Click for graphs, disk and network"],
        netspeed:   ["Network speed",       "Download and upload speed"],
        vpn:        ["VPN indicator",       "Appears while a VPN, WireGuard or tailscale tunnel is up"],
        weather:    ["Weather",             "Temperature and condition (wttr.in), click for details"],
        lock:       ["Lock button",         "Locks the screen with one click"],
        quick:      ["Quick settings",      "One popup: Wi-Fi, Bluetooth, do not disturb, night light, caffeine, power profile, volume, brightness"],
        qr:         ["QR code",            "Make a QR code from text or to share a Wi-Fi network. Right click = the network in use"]
    })

    function toggleModule(name, on) {
        // the modules stay off until switched on (Settings.modulesOn); all the others are on unless switched off
        const optIn = Config.modulesOptIn.indexOf(name) >= 0;
        const key = optIn ? "modulesOn" : "modulesOff";
        const list = Settings[key].slice();
        const i = list.indexOf(name);
        const add = optIn ? on : !on;
        if (add && i < 0) list.push(name);
        else if (!add && i >= 0) list.splice(i, 1);
        Settings.set(key, list);
    }

    MwGroup {
        title: "Panel"
        MwSwitchRow {
            title: "Show the panel"
            subtitle: "Same as  qs ipc call bar toggle (hides or shows the panel)"
            checked: Wm.barVisible
            onToggled: v => Wm.barVisible = v
        }
        MwSwitchRow {
            title: "Group windows by application"
            subtitle: "One button per application with a number for its windows. Click it to choose a window; right click for minimize all / close all. Off: one button per window, right click = minimize, maximize, move to a desktop, close"
            checked: Settings.taskGroup
            onToggled: v => Settings.set("taskGroup", v)
        }
        MwSwitchRow {
            title: "Follow windows to their desktop"
            subtitle: "Clicking a window in the panel that is on another desktop switches to that desktop and focuses it"
            checked: Settings.taskFollow
            onToggled: v => Settings.set("taskFollow", v)
        }
        MwSwitchRow {
            title: "Translucent panel"
            subtitle: "See the wallpaper through the panel. Icons and text stay solid"
            checked: Settings.barTranslucent
            onToggled: v => Settings.set("barTranslucent", v)
        }
        MwSpinRow {
            visible: Settings.barTranslucent
            title: "Panel opacity"
            subtitle: "100 % = solid, lower = more see-through"
            from: 20; to: 100; step: 5; unit: " %"
            value: Settings.barOpacity
            onMoved: v => Settings.set("barOpacity", v)
        }
        MwSegRow {
            title: "Popup cards"
            subtitle: "Menus and cards that open above the panel (sound, calendar, launcher, quick settings...)"
            options: [{ v: "follow", label: "Follow the panel" }, { v: "solid", label: "Solid (100 %)" }, { v: "custom", label: "Custom" }]
            current: Settings.cardMode
            onPicked: v => Settings.set("cardMode", v)
        }
        MwSpinRow {
            visible: Settings.cardMode === "custom"
            title: "Card opacity"
            subtitle: "100 % = solid, lower = more see-through"
            from: 20; to: 100; step: 5; unit: " %"
            value: Settings.cardOpacity
            onMoved: v => Settings.set("cardOpacity", v)
        }
    }

    function setTag(key, i, v) {
        const a = (Settings[key] || []).slice();
        while (a.length < Config.tagCount) a.push("");
        a[i] = String(v).trim();
        Settings.set(key, a);
    }

    MwGroup {
        title: "Desktops"
        description: "Change the icon and the name of each of the " + Config.tagCount + " desktops (the number of desktops is set in Settings > Openbox > Desktops). For an icon, paste any glyph (a Nerd Font one, an emoji, a letter) or type its code point, for example  f0f94  or  U+F0F94. Empty = the default."

        MwSegRow {
            title: "Show"
            subtitle: "Auto: the icon on desktops that are in use, the number on empty ones"
            options: [{ v: "auto", label: "Auto" }, { v: "icon", label: "Icons" }, { v: "name", label: "Names" }, { v: "both", label: "Icon + name" }]
            current: Settings.tagDisplay
            onPicked: v => Settings.set("tagDisplay", v)
        }
        Repeater {
            model: Config.tagCount
            delegate: MwTagRow {
                required property int index
                tag: index
                iconText: (Settings.tagIcons && Settings.tagIcons[index]) || ""
                nameText: (Settings.tagNames && Settings.tagNames[index]) || ""
                onIconAccepted: v => page.setTag("tagIcons", index, v)
                onNameAccepted: v => page.setTag("tagNames", index, v)
            }
        }
    }

    // swaps a module with the nearest shown one before (-1) or after (+1) it
    readonly property var shownRight: Config.rightOrder.filter(m => Config.has(m))
    function moveModule(name, step) {
        const other = shownRight[shownRight.indexOf(name) + step];
        if (other === undefined) return;
        const list = Config.rightOrder.slice();
        const a = list.indexOf(name), b = list.indexOf(other);
        list[a] = other;
        list[b] = name;
        Settings.set("rightOrder", list);
    }

    MwGroup {
        title: "Right side order"
        description: "Top of this list = leftmost on the panel. Only modules that are switched on are listed."

        Repeater {
            model: page.shownRight
            delegate: MwRow {
                required property string modelData
                required property int index
                title: page.labels[modelData] ? page.labels[modelData][0] : (modelData === "settings" ? "Settings button" : modelData)
                MwButton { text: "↑"; enabled: index > 0; onClicked: page.moveModule(modelData, -1) }
                MwButton { text: "↓"; enabled: index < page.shownRight.length - 1; onClicked: page.moveModule(modelData, 1) }
            }
        }
        MwRow {
            title: "Default order"
            MwButton { text: "Reset"; onClicked: Settings.set("rightOrder", []) }
        }
    }

    MwGroup {
        title: "Modules"
        description: "Choose what appears in the panel. A few only show up when they have something to say (privacy, updates, VPN, recording)."

        Repeater {
            model: Config.modules.filter(m => m !== "settings")
            delegate: MwSwitchRow {
                required property string modelData
                title: page.labels[modelData] ? page.labels[modelData][0] : modelData
                subtitle: page.labels[modelData] ? page.labels[modelData][1] : ""
                checked: Config.has(modelData)
                onToggled: v => page.toggleModule(modelData, v)
            }
        }
    }

    MwGroup {
        title: "Weather"
        description: "Data from wttr.in through curl. Used by the Weather module above."

        MwEntryRow {
            title: "City"
            subtitle: "Empty = guessed from your IP address. Example: Marrakesh, or  Paris,France"
            text: Settings.weatherCity
            placeholder: "Marrakesh"
            onAccepted: v => Settings.set("weatherCity", v.trim())
        }
        MwSegRow {
            title: "Units"
            options: [{ v: "m", label: "Metric (°C, km/h)" }, { v: "u", label: "US (°F, mph)" }]
            current: Settings.weatherUnits
            onPicked: v => Settings.set("weatherUnits", v)
        }
        MwSegRow {
            title: "Refresh every"
            options: [{ v: 15, label: "15 min" }, { v: 30, label: "30 min" }, { v: 60, label: "1 h" }, { v: 180, label: "3 h" }]
            current: Settings.weatherMinutes
            onPicked: v => Settings.set("weatherMinutes", v)
        }
        MwInfoRow {
            title: "Now"
            value: Weather.ok ? Weather.place + ": " + Weather.temp + ", " + Weather.condition : (Weather.error !== "" ? Weather.error : "Not loaded yet (switch the module on)")
        }
    }

    MwGroup {
        title: "Network speed"
        MwSwitchRow {
            title: "Show bits per second"
            subtitle: "Mb/s instead of MB/s, for the panel module and the system popup"
            checked: Settings.netspeedBits
            onToggled: v => Settings.set("netspeedBits", v)
        }
    }

    MwGroup {
        title: "Music bars"
        description: "Small animated bars next to the media module while any player is playing. It is an animation, not a real spectrum."

        MwSwitchRow {
            title: "Animate while music or video plays"
            checked: Settings.musicBar
            onToggled: v => Settings.set("musicBar", v)
            Equalizer {
                Layout.preferredWidth: implicitWidth
                bars: Settings.musicBars
                speed: Settings.musicSpeed
                mode: Settings.musicColor
                running: Settings.musicBar
                opacity: Settings.musicBar ? 1 : 0.3
            }
        }
        MwSegRow {
            visible: Settings.musicBar
            title: "Bars"
            options: [{ v: 3, label: "3" }, { v: 4, label: "4" }, { v: 5, label: "5" }, { v: 6, label: "6" }, { v: 8, label: "8" }]
            current: Settings.musicBars
            onPicked: v => Settings.set("musicBars", v)
        }
        MwSliderRow {
            visible: Settings.musicBar
            title: "Speed"
            from: 0.5; to: 2; step: 0.1; decimals: 1; unit: "×"
            value: Settings.musicSpeed
            onMoved: v => Settings.set("musicSpeed", v)
        }
        MwSegRow {
            visible: Settings.musicBar
            title: "Colour"
            options: [{ v: "accent", label: "Blue" }, { v: "light", label: "Light" }, { v: "yellow", label: "Gold" }, { v: "rainbow", label: "Rainbow" }]
            current: Settings.musicColor
            onPicked: v => Settings.set("musicColor", v)
        }
    }

    MwGroup {
        title: "Shell"
        MwSwitchRow {
            title: "Notify after a config reload"
            subtitle: "The panel reloads by itself when one of its files changes"
            checked: Settings.reloadToast
            onToggled: v => Settings.set("reloadToast", v)
        }
        MwRow {
            title: "Reload the shell"
            subtitle: "Same as right click on the gear in the panel"
            MwButton { text: "Reload"; onClicked: Quickshell.reload(false) }
        }
    }
}
