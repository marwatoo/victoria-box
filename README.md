# Victoria-Box for Openbox

A [Quickshell](https://quickshell.org) desktop shell for **Openbox (X11)** with a Linux Mint style panel: Menu button, desktops, a window list, tray and
indicators, the clock at the far right. Popup cards (sound, Wi-Fi, Bluetooth, calendar, clipboard, emoji, launcher ...), notifications, OSD, a lock
screen and one big settings window. This is the Openbox edition of the dwm / MangoWC shell: the desktop styles (Default, Unity) and the
window-manager backends for dwm and MangoWC are gone, the Mint panel stays, and Openbox itself is configured from the settings window.

Copy this folder to `~/.config/quickshell/victoria-box` and start it with `qs -c victoria-box` (see `openbox/autostart`).

## What is in it

* **Popup cards**: launcher, audio, brightness, media, network, Bluetooth, battery and power, calendar, weather, notifications, clipboard, emoji, files,
  browsers, wallpaper, screenshots, night light, QR codes, keyboard layout, updates, system info, shortcut cheat sheet.
* **Extras**: KDE Connect, LocalSend, a YouTube picker and downloader / converter, and a browser remote control.
* **Panel** (Settings > Panel; it was "Top bar"): Menu button, the desktops, the window list (click = focus, click on the focused window = minimise,
  middle click = close), modules, tray, clock. Scroll over the desktops to change desktop. Modules, widths, weather, music bars ... as before.
* **Themes**: all colour themes of the shell (Vimix Dark, Mint-Y Dark, Ambiance ...). Picking one recolours the panel, the popups, the lock screen,
  the settings window, **Openbox itself**, and st / foot / micro (their theme writers are unchanged).
* **Openbox** (Settings > Openbox), everything is read from and written to your real files, comments and layout kept, a copy of the original is kept once as
  `<file>.marwatu-bak`, and Openbox reads the change at once (`openbox --reconfigure`):

| Page | File | What it does |
|---|---|---|
| **Desktops** | `rc.xml` `<desktops>` `<focus>` `<placement>` | number of desktops (live, no restart), their names, focus follows mouse, new window placement |
| **Shortcuts** | `rc.xml` `<keyboard>` | change a key (typed or captured) with a conflict check **before** anything is written, switch off / restore / remove, add a shortcut, "add the Victoria-Box shortcuts" (`openbox/shell-shortcuts.json`) |
| **Window rules** | `rc.xml` `<applications>` | desktop, decorations, maximised, layer, position, size, skip taskbar ... by class / name / role / title / type; "fill in from the focused window" |
| **Menu** | `menu.xml` | the right-click desktop menu: add programs, separators, submenus, move, change, remove |
| **Theme** | `rc.xml` `<theme>` + `~/.themes` | follow the shell theme, pick any installed Openbox theme (the list obconf shows), title bar buttons, fonts, open obconf |
| **Startup** | `~/.config/openbox/autostart` | list and switch lines; shows which programs the shell replaces (tint2, dunst, nm-applet ...) |

* **Compositor** pages (picom config, animations, window rules) are kept; picom is edited in place.
* The `dwm` / `mango` pages, the layout button of the bar (`[DW]`) and tiling layouts are removed: Openbox is a stacking window manager.

## Openbox follows the shell theme
`themes/OpenboxTheme.qml` + `scripts/marwatu-obtheme.py` make a real Openbox theme, `~/.themes/Victoria-Box/openbox-3/themerc`, from the colours of the selected
shell theme (window borders, active / inactive title bars, their buttons, menus, the Alt+Tab and desktop pop-ups), select it in `rc.xml`
(`<theme><name>Victoria-Box</name>`) and run `openbox --reconfigure`. It runs at start-up and whenever the theme changes (also the day / night schedule).
Because it is an ordinary theme, **obconf lists it** and you can pick another one there: switch **Follow the shell theme** off
(Settings > Appearance or Settings > Openbox > Theme) to keep it. Nothing is written when the theme is already right.

## How it talks to Openbox
Openbox has no IPC command. `scripts/marwatu-ob.py` (python3 + libX11 through ctypes, no `xdotool` / `wmctrl` / `xprop`) reads the EWMH properties
Openbox publishes (`_NET_CURRENT_DESKTOP`, `_NET_CLIENT_LIST`, `_NET_ACTIVE_WINDOW` ...) and prints one JSON line per change; the actions are the standard EWMH
client messages (switch desktop, send a window to a desktop, activate, minimise, close). `wm/Openbox.qml` runs it; `wm/Wm.qml` is the facade the bar uses.
`marwatu-obrc.py` / `marwatu-obmenu.py` edit `rc.xml` / `menu.xml` with the Python standard library; `marwatu-startup.py` edits the autostart script.

## Install
You need Openbox, Quickshell (with the Pipewire, UPower, Mpris, Bluetooth, SystemTray, Notifications and PAM modules), `python3` and a Nerd Font v3
(JetBrainsMono Nerd Font by default). Quickshell is not in Debian 13 stable: build it from source if your repos do not offer it.

### 1. Packages (Debian 13)
```bash
# required
sudo apt install openbox network-manager libnotify-bin python3
# optional, each enables one feature
sudo apt install picom flameshot nitrogen x11-xkb-utils x11-xserver-utils x11-utils redshift xclip xdotool playerctl obconf \
    brightnessctl power-profiles-daemon upower bluez wireplumber xdg-utils curl sqlite3 dbus-bin openssl ffmpeg yt-dlp celluloid i3lock
```
`i3lock` (or `slock` / `xfce4-screensaver`) is the fallback locker in case the shell dies while the screen is locked. `scrot` can replace `flameshot`,
`feh` can replace `nitrogen`, and `gammastep` can replace `redshift`. The shell reports what is missing at start-up and in Settings > System,
with install hints for apt, dnf or pacman.

### 2. Copy and start
Copy this folder to `~/.config/quickshell/victoria-box`, then try it from a terminal inside an Openbox session:
```bash
qs -c victoria-box
```
If that works, add `qs -c victoria-box &` to `~/.config/openbox/autostart`, or use Settings > Openbox > Startup.
Do not run another panel (tint2 ...) next to it. A running dunst, notify-osd or xfce4-notifyd is stopped when the shell starts.
The lock screen needs no PAM install: it uses `pam/marwatu` from this folder.

`openbox/autostart` and `openbox/menu.xml` are examples. Back up your own files before copying them. The example autostart also starts
`picom --config ~/.config/picom/picom.conf`: remove that line if you do not use picom.

### 3. Shortcuts
Open Settings > Openbox > Shortcuts > **Add them**, or copy what you want from `openbox/shell-shortcuts.json`. Super is the Windows key.

| Keys | Action |
|---|---|
| Super+Q | app launcher |
| Super+I | settings |
| Super+L | lock |
| Super+Shift+E | power menu |
| Super+V / Super+. / Super+N | clipboard / emoji / notifications |
| Super+F / Super+W | files / wallpaper |
| Super+K | shortcut cheat sheet |
| Print / Shift+Print | screenshot of a region / the screen |
| Super+Left / Super+Right | previous / next desktop |
| Super+1 to 9 (+Shift) | go to a desktop (send the window there) |

Volume, microphone, brightness and media keys are included too (media keys need `playerctl`).

### IPC
For your own bindings, use `qs -c victoria-box ipc call <target> <function>`:

| Target | Functions |
|---|---|
| `launcher`, `power` | `toggle`, `open`, `close` |
| `panel` | `toggle <name>`, `close` |
| `settings` | `toggle`, `open`, `close`, `page <name>` |
| `lock` | `lock`, `suspend` |
| `audio` | `up`, `down`, `mute`, `micmute`, `micup`, `micdown` |
| `brightness` | `up`, `down`, `set <percent>` |
| `screenshot` | `region`, `full`, `record` (start / stop) |
| `wallpaper` | `toggle`, `random`, `set <file>` |
| `nightlight` | `toggle`, `auto`, `on`, `off` |
| `notifs` | `dnd`, `mute <app>`, `unmute <app>`, `clear` |
| `openbox` | `reconfigure`, `restart`, `theme`, `desktop <n>`, `showdesktop` |
| `picom` | `reload`, `start`, `stop`, `restart` |
| `tag` | `next`, `prev` (change desktop) |
| `bar` | `toggle` (hide / show the panel) |

`shell.qml` has the rest (QR codes, LocalSend, YouTube, remote control and more).

## Notes
* **Defaults changed for Openbox:** terminal `st -e`, `qs -c victoria-box` as the shell name and
  `~/.local/state/victoria-box` as the state folder (an old settings file is read as before; `shellLayout` and the switcher options are ignored).
* **Screenshots:** flameshot (region editor) or scrot, saved in `~/Pictures/Screenshots`. **Recording:** ffmpeg x11grab of the whole screen, saved in `~/Videos/Recordings`
  (the size comes from `xdpyinfo`, otherwise 1920x1080 is assumed).
* **Wallpaper:** nitrogen or feh. **Clipboard:** xclip. **Lock:** the built-in client-side lock (`marwatu-xlock.py`).
* **Struts:** the panel reserves its space with `_NET_WM_STRUT_PARTIAL`, which Openbox honours.
* **Alt+Tab** is Openbox's own (`NextWindow`, in the default `rc.xml`); the old Wayland-only switcher overlay is gone.
* Kept on purpose so existing setups work: the `marwatu-*` helper scripts, `marwatu.conf`, the `marwatu` PAM service, the `# [MARWATU off]` markers, and the names
  `mango` (the micro colour scheme file) and `mango-theme` (the st patch), which are just names of those theme files.
* Tested here against a real Openbox 3.6.1 in Xvfb: the window / desktop helper, every `rc.xml` / `menu.xml` operation, the theme generator and the default shortcuts
  (a key press really switches desktop). The QML itself passes `qmllint` for syntax but could not be run without Quickshell: start `qs -c victoria-box` from a terminal once and read the messages.

## Remote control (browser as remote)
Settings > Connectivity > **Remote control** (or `qs -c victoria-box ipc call settings page remote`). Ported from swaytv. It is **off by default**; the switch there
starts `scripts/remote.py` (a small HTTP + WebSocket server, standard library only), and switching it off stops it again
(`qs -c victoria-box ipc call remote on | off | toggle`, `newpin`, `signout`). While it is off nothing is started and `remote/RemoteBridge.qml` is not even loaded.
`readonly property bool remoteAvailable: false` in `core/Config.qml` removes the feature completely (no settings page, no server).

The page shows an address such as `http://192.168.1.20:8765` and a 6-digit **PIN**. Open the address in any browser on the same network and enter the PIN once;
the browser is remembered. The browser page (`web/index.html`, one file, no dependencies) has these tabs:

| Tab | What it does |
|---|---|
| **Remote** | touchpad (one finger moves, tap = click, two-finger tap = right click, two fingers scroll, tap-and-drag drags), arrow keys, keyboard (typing, Ctrl / Alt / Shift / Super combinations, F-keys); back (Alt+Left), launcher, previous / play-pause / next (any MPRIS player), mute, volume and brightness sliders, now playing |
| **Apps** | running windows (tap = bring to front, x = close) and every installed app (tap = start), with search |
| **Controls** | mute sound / microphone, do not disturb, night light, keep awake, open the launcher, lock / suspend / log out / restart / shut down (with confirmation), pointer and scroll speed of that browser |

* **Touchpad and keyboard** use the input helper of `scripts/kdc.py` (the same one the phone uses): `xdotool`. Without it the other controls still work; the page says which helper is missing.
* **Locked screen.** While the lock screen is up, only sound, brightness and media commands are carried out and touchpad / keyboard events are dropped.
* **Security.** The PIN and the hashes of the logged-in browsers live in `~/.local/state/victoria-box/remote/remote.json` (mode 600); a browser that entered the PIN gets a random cookie.
  Wrong PINs are limited (5 per address, then a wait). By default the connection is plain HTTP, so the PIN and the keys you type travel unencrypted: fine on a home network.
  Turn on **Encrypt the connection (HTTPS)** on the settings page for a self-signed certificate (made once with `openssl`, kept in the `tls` folder next to `remote.json`; the browser warns once).
  **New PIN** / **Sign everyone out** lock everybody out at once. Do not forward the port to the internet.
* **Firewall.** The port (TCP, default 8765, changeable on the page) must be reachable from the phone, e.g. `sudo ufw allow from 192.168.1.0/24 to any port 8765 proto tcp`.
  `Config.remoteArgs: ["--host", "192.168.1.20"]` makes it listen on one address only.
* **Settings tab.** The fourth tab, **Settings**, has the settings pages of the computer (search included): switches, sliders, choices, text, colours and buttons, drawn from `web/settings.json`.
  That file is made from `settings/pages/*.qml` by `python3 scripts/gen_remote_settings.py` (add `--report` to see what was left out): run it again after a settings page changed.
  `remote.py` only lets a browser change what the file lists, and only to a value it allows; `RemoteBridge.qml` checks again. Not included on purpose: Remote control itself, About, and the list editors
  (Openbox shortcuts, window rules, menu, theme and startup programs, picom rules, muted apps), which stay in the settings window.
* **Without KDE Connect.** The remote does not need it; `kdcEnabled` can stay off. Keep `scripts/kdc.py` next to `remote.py`, because the input helper is shared.
* Not ported from swaytv: the mirror of the TV's Settings panes and the Home / app-switcher navigation (victoria-box has no TV UI to steer).
* Run `qs -c victoria-box` from a terminal once and look for errors mentioning `Remote`, `RemoteBridge` or `remote.py`.

## Known gaps
- Openbox has one set of desktops for all monitors, so every monitor's panel shows the same desktops.
- Window thumbnails and per-window previews are not available (Openbox does not hand them out).
- `./lint.sh` needs `qmllint` (Qt 6 declarative tools). Run it after editing.
