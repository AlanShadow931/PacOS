# PacOS

PacOS is a modular Plasma 6 desktop theme inspired by macOS-style interactions, with a centered Dock, application launcher, system menu, translucent panels and dedicated workspaces.

> **Version 0.2.0.** PacOS is tested on Arch Linux (Plasma 6.8), Fedora KDE, openSUSE Tumbleweed, KDE neon and Debian 13 (Plasma 6.3), on Wayland. [CHANGELOG.md](CHANGELOG.md) lists what is new. The installer changes your Plasma shell, theme, window decoration and panel layout; it saves a backup first, and `./uninstall.sh` switches Plasma back (see [Uninstallation](#uninstallation)). Reports from other distributions are welcome in the issue tracker.

![PacOS Dark and PacOS Light](docs/preview.png)

## Components

| Component | Purpose |
| --- | --- |
| PacOS Dock | Searchable launcher, pinned and recent apps, magnification, animated reordering |
| PacOS System Menu | The macOS Apple menu: About This Computer, settings, recent items, Force Quit, sleep, restart, shut down, lock and log out; built on the cascading menus of Plasma's Application Menu (Kicker) |
| PacOS App Name | The bold name of the active app beside the system menu, as in the macOS menu bar, with an app menu to hide it, hide the others, show all and quit; on the desktop it reads "File Manager", like Finder. It keeps the last app while a top-bar popup or the launchpad is open |
| PacOS Desktop | Panel geometry, aligned reveal edge, native KWin blur |
| PacOS Spaces | Dedicated desktops for maximized windows, window routing |
| PacOS Motion | Windows open and close as on macOS: they grow into place and are solid early, and fade away quickly; question windows pop up. `--apply` turns it on in place of KDE's Scale; change it in System Settings › Animations. It follows the animation speed set in System Settings |
| PacOS Genie | Minimized windows bend into a funnel and pour into their Dock icon, as on macOS, and come out of it the same way, at every edge of the screen; clicked again on the way, they turn round. `--apply` turns it on in place of KDE's Squash or Magic Lamp; change it in System Settings › Animations |
| PacOS Window Decoration | Native C++ (KDecoration3) decoration with concentric corners: the title bar is twice the corner radius tall, so the first red/yellow/green light sits at the centre of the corner arc, and a 1 px frame keeps the client corners concentric. The QML Aurorae decoration derived from KDE Plastik remains as a fallback |
| PacOS Inner Corners | Optional KWin effect that rounds the client-side corners of the QML decoration; shares its `cornerRadius` setting (`--inner-corners`) |
| PacOS Dock input helper | Optional QML module that limits the Dock panel's pointer input to the plate, so the autohiding Dock hides when the pointer rests beside it (`--dock-input`) |
| PacOS standalone Dock | Optional Qt/QML program on wlr-layer-shell that replaces the Plasma Dock panel: drag apps onto it to pin them, icons shrink to fit the screen, apps bounce while they open and when they need attention, and the strip it stands on is reserved. It sits at the bottom, left or right edge, hides only on a Spaces desktop, always shows or hides itself, and as on macOS puts open apps that are not pinned after the divider with up to three recent apps, each keeping its place. Files dropped on the Trash go into it, and its menu empties it after asking. An open app's menu lists its windows and can show them all side by side, and its icon shows the count of unread items or the progress an app reports; which apps may show a count is set in System Settings › Notifications. Beside the Trash, the newest downloads open as a grid or, on a bottom Dock, as a fan. The launchpad is a centred glass panel. In both, app icons of other shapes go on a plate of the PacOS icons' shape, so all look alike; this can be turned off. These options, its size and magnification, and the glass transparency are set in the PacOS category of System Settings (`--standalone-dock`) |
| PacOS Wallpapers | Six original 4K wallpapers, Dunes, Aurora and Ribbons in a neon (violet and amber) and an ocean colourway, each with a light and a dark image that Plasma picks by the colour scheme. They are installed to `~/.local/share/wallpapers`; a new or reset layout gets PacOS Dunes, and `--apply` on an existing layout keeps your wallpaper. `scripts/draw-wallpapers.py` (needs numpy and Pillow) draws them again |
| PacOS icons | Flat icons in solid colours for the apps of KDE, the folders and the Trash, with Breeze for all others: the icon themes PacOS Dark and PacOS Light, which the global themes use. Another one can be chosen in System Settings › Icons. `scripts/draw-icons.py` draws them again |
| PacOS Frosted Glass | Translucent Breeze-derived panel and dialog backgrounds generated from the installed Plasma style, with a soft highlight without an outline for the lists and menus of widgets |
| PacOS Dark and PacOS Light colours | The installed Breeze Dark and Breeze Light colour schemes with the selection and accent blues of macOS, for apps, menus and Plasma. An accent colour set in System Settings › Colors still takes precedence |
| PacOS application style | Optional style for apps (`--union-style`): solid menu selection, filled check boxes and radio buttons, white slider and switch knobs, and plain scroll bars. It is a small set of CSS rules over the installed Breeze for Union, KDE's new style engine, which Plasma 6.8 still marks as in development; it covers Qt Widgets and Qt Quick apps |
| PacOS Alerts | Optional plugin (`--alerts`) that draws the question windows of Qt and KDE apps, such as the ones before deleting a file or closing an unsaved document, like the alerts of macOS: a glass panel without a title bar, the icon above centred text, and wide buttons with the default one in blue. The password window of the system (KDE's polkit agent) gets the same look; the agent itself goes on handling the password. It covers plain questions; windows with a list, details or other controls stay as they are, and so do those of GTK, Electron and Firefox |
| Ocean | Built-in KDE sound theme |

The published package leaves system fonts and the cursor theme to the user's existing KDE configuration. There are two PacOS global themes, PacOS Dark and PacOS Light, like the Dark and Light appearances of macOS. Each sets the PacOS colours and icons of its kind, the PacOS Frosted Glass Plasma style, the PacOS window decoration with the window buttons on the left (close, minimize, maximize; with the desktop layout) and PacOS Dunes as the default wallpaper of a desktop that has none of its own; the glass, the Dock, the launchpad, the window decoration and the wallpapers follow the colours. `--apply` selects PacOS Dark, or keeps PacOS Light if it is in use; add `--light` or `--dark` to choose. `--install-only` only registers them. `--apply` also makes them the pair for Plasma's automatic light and dark switching (Plasma 6.5 and later), the counterpart of the Auto appearance of macOS: turn it on in System Settings › Global Theme. To change the wallpaper, use System Settings › Wallpaper, or right-click the desktop and choose Configure Desktop and Wallpaper…. Plasma's Wallpaper page reads the desktops from the default Plasma desktop's layout (`plasma-org.kde.plasma.desktop-appletsrc`), so the wallpaper it marks may be the one from before PacOS; choosing one still changes the PacOS desktop. On an account that never ran the default Plasma desktop that file has no desktops and the page would stay empty, so `--apply` points it at the PacOS layout instead (`uninstall.sh` puts the original back). It contains no Apple audio, font binaries or cursor files. The Ocean sound theme is provided by KDE.

## Installation

### Arch Linux (AUR)

The `pacos` package (tested on EndeavourOS) installs PacOS system-wide, with the native window decoration, the standalone Dock and the PacOS settings pages. Each user then turns it on:

```bash
pacos-setup            # switch this account to PacOS (--light or --dark picks the theme)
pacos-setup --undo     # switch back; run it before removing the package
pacos-setup --alerts   # also turn on PacOS Alerts, described below
```

`pacos-setup` does what `./install.sh --apply --standalone-dock` does below, but with the files from the package; Inner Corners and the Dock input helper are not in the package. If PacOS was installed from this repository before, run its `./uninstall.sh` first: copies in your home folder take precedence over the package. `packaging/aur/` holds the PKGBUILD, and `scripts/install-system.sh` builds and installs the files for other packages.

### From the repository

Requires KDE Plasma 6, KWin, `kpackagetool6`, `plasma-apply-lookandfeel`, Python 3, and the Breeze Plasma style installed. The window decoration is a native C++ plugin built by the installer; it needs `cmake`, a C++20 compiler, `extra-cmake-modules` and the KDecoration3 headers (`kdecoration` on Arch), falls back to the QML Aurorae decoration if they are missing (or with `--qml-decoration`), and requires a logout/login so KWin loads the new plugin. Its corner radius defaults to 22 px; set `CornerRadius=<14–40>` in the `[General]` group of `~/.config/pacosdecorationrc` and run `qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure`.

The optional `--inner-corners` flag builds the PacOS Inner Corners KWin effect (same build requirements, plus the KWin headers) and enables it with `--apply`. It is only for the QML decoration, rounding its inside corners so the frame looks concentric; the native decoration does not need it. The corner radius defaults to half the title bar height; to change it for both the decoration and the effect, set `cornerRadius=<px>` in the `[kwin4_decoration_qml_pacos]` group of `~/.config/auroraerc` and reselect the decoration. Tested on Arch Plasma 6.8.4; fresh installations on other systems still need validation.

The optional `--dock-input` flag builds a small QML module (needs cmake, a C++ compiler and the Qt 6 Quick headers), installs it to `~/.local/lib/qt6/qml/org/pacos/dock`, and adds a `plasma-plasmashell` systemd drop-in that puts that folder on `QML_IMPORT_PATH`. Restart plasmashell afterwards. The Dock works without it.

The optional `--union-style` flag, with `--apply`, switches apps to the PacOS application style. It needs Union with Qt Widgets support (Plasma 6.8 and later); without it, as on Debian 13 with its Plasma 6.3, the installer says so and keeps the current style. Everything else in PacOS works without Union. Restart open apps to see it. The choice stays when you switch between PacOS Dark and PacOS Light; to go back, choose Breeze in System Settings › Application Style.

The optional `--alerts` flag builds PacOS Alerts (needs cmake, a C++ compiler, and the Qt 6, Qt 6 Qml and KF6 WindowSystem headers) and turns it on for the apps you start after logging out and back in; `--no-alerts` removes it again. Every Qt app loads this plugin, so it leaves out KWin, Plasma, the lock screen and apps that bring their own Qt. To see it in one app first, start that app with `QT_QPA_GENERIC_PLUGINS=pacosalerts` set. For the password window it only adds a layout, and only if that fits the installed agent; otherwise the agent's own window appears. If the question windows of an app look wrong, list its program name in `~/.config/pacosalertsrc`, separated by commas: `ExcludedApps=kate,vlc`.

The optional `--standalone-dock` flag builds the standalone Dock (needs cmake, a C++ compiler, Qt 6 Quick, KF6 WindowSystem, Plasma and LayerShellQt headers), installs it to `~/.local/bin/pacos-dock` with a desktop file that lets KWin give it window management, and adds the `pacos-dock` systemd user service. It also builds a PacOS category for System Settings (needs the KF6 KCMUtils headers) with two pages: Dock (size, magnification, screen edge, visibility, open-app dots, the plates of the app icons, recent apps, the downloads and their grid or fan, and the launchpad's categories; also from the launchpad icon, right-click › Dock Settings…) and Frosted Glass (transparency, and the sheen and light rim of the Dock and launchpad glass), which apply to the running Dock on Apply. With `--install-only` it restarts a Dock that is already running, and starts none otherwise. With `--apply` it enables the service and removes the Plasma Dock panel; on its first run the Dock copies that panel's launchers and settings to `~/.config/pacos-dockrc`. Its recent apps are kept in `~/.local/state/pacos/dockrc`. To go back to the Plasma Dock alone, run `systemctl --user disable --now pacos-dock` and restore the layout from the installer's backup.

```bash
./install.sh --install-only
```

This registers the packages at user level. To apply PacOS and its custom desktop shell:

```bash
./install.sh --apply
```

For a new desktop where you explicitly want the PacOS two-panel layout:

```bash
./install.sh --reset-layout
```

The last option uses KDE's layout reset and replaces the existing panel and widget arrangement. Configuration backups are stored under `$XDG_STATE_HOME/pacos/backups` (or `~/.local/state/pacos/backups`). Existing PacOS pinned apps remain intact when using `--apply`. Upgrading a running legacy Asomya/PacOS shell migrates its existing panel layout to the renamed PacOS shell, preserves applet IDs and configuration, and disables the legacy KWin Spaces script before enabling the replacement. The legacy configuration and any previously created destination layout are backed up.

## Build dependencies

The native decoration, the standalone Dock and its System Settings pages, and the optional Inner Corners effect are compiled from source. Without these packages the installer skips them and falls back to the QML decoration and the Plasma Dock. It then prints the command below that installs them on your distribution (identified from `/etc/os-release`), or points here on one it does not know.

KDE neon and Debian 13 (package names checked against both archives):

```bash
sudo apt install build-essential cmake extra-cmake-modules gettext qt6-base-dev qt6-declarative-dev qt6-wayland-dev libkdecorations3-dev libplasma-dev liblayershellqtinterface-dev libkf6config-dev libkf6coreaddons-dev libkf6i18n-dev libkf6iconthemes-dev libkf6windowsystem-dev libkf6kcmutils-dev
```

Add `kwin-dev` for `--inner-corners`.

On Plasma before 6.5 (Debian 13 has 6.3) the native decoration builds, but KWin cannot round the window contents for it, so the lower corners stay square.

Fedora KDE (package names checked for Fedora 44 and 45):

```bash
sudo dnf install gcc-c++ cmake extra-cmake-modules qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtwayland-devel kdecoration-devel libplasma-devel layer-shell-qt-devel kf6-kconfig-devel kf6-kcoreaddons-devel kf6-ki18n-devel kf6-kiconthemes-devel kf6-kwindowsystem-devel kf6-kcmutils-devel
```

Add `kwin-devel` for `--inner-corners`.

openSUSE Tumbleweed (package names checked against the Tumbleweed repository and tested in a fresh installation):

```bash
sudo zypper install gcc-c++ cmake kf6-extra-cmake-modules qt6-base-devel qt6-declarative-devel qt6-wayland-devel kdecoration6-devel libplasma6-devel layer-shell-qt6-devel layer-shell-qt6-imports kf6-kconfig-devel kf6-kcoreaddons-devel kf6-ki18n-devel kf6-kiconthemes-devel kf6-kwindowsystem-devel kf6-kcmutils-devel
```

Add `kwin6-devel` for `--inner-corners`.

Arch Linux (KDE packages ship their headers):

```bash
sudo pacman -S --needed base-devel cmake extra-cmake-modules
```

`gettext` is optional on every distribution: without `msgfmt` the installer compiles the translations itself.

## Apps left out of Spaces

Some apps should not get a Space of their own when maximized. List their window classes (case-insensitive, partial match, comma-separated) in `ExcludedClasses`; such windows stay on the current desktop and are not moved above the Dock. The default is `virtualbox`: VirtualBox measures the screen with a hidden maximized window whenever the work area changes, and that helper crashes VirtualBox when a Space opens or closes.

When an excluded app goes full screen it gets a desktop of its own, named `⛶ <app> · N`, so your desktop stays one switch away; it is removed when the app leaves full screen. Unlike a Space, it keeps the Dock's reserved strip and the panels, so the work area does not change. A VM in full screen takes the keyboard: press its host key (VirtualBox: Right Ctrl) first, then switch desktops with Ctrl+Meta+Left/Right.

```bash
kwriteconfig6 --file kwinrc --group Script-pacos-spaces --key ExcludedClasses 'virtualbox,steam'
qdbus6 org.kde.KWin /KWin reconfigure
```

## Languages

The interface is in English, Traditional Chinese and Simplified Chinese, following the language set in System Settings. The translations are in `po/` and are compiled by the installer into `~/.local/share/locale`, with `msgfmt` (gettext) when it is installed and otherwise with `scripts/compile-po.py`. KWin scripts cannot translate, so the installer names PacOS Spaces desktops for the current language (`Space · `, `獨享 · ` or `独享 · `); run it again after changing the language.

## Uninstallation

For the AUR package, run `pacos-setup --undo` as each user, then remove the package. For a copy from this repository:

```bash
./uninstall.sh --dry-run   # list what would be removed
./uninstall.sh             # remove PacOS and switch Plasma back to Breeze
```

`uninstall.sh` saves the configuration it changes to a new backup first, then switches the shell, global theme, Plasma style and window decoration back to Plasma's defaults (only where PacOS settings are still in use), removes the PacOS packages, plugins, standalone Dock, wallpapers, translations and systemd drop-ins from your home, and restarts Plasma. Log out and back in afterwards so KWin unloads the PacOS plugins. `--purge` also deletes the PacOS settings files, and `--restore ~/.local/state/pacos/backups/<backup>` copies back the configuration saved by an earlier `install.sh` run, such as the one from before PacOS was first installed.

## Source and licensing

See [LICENSES](LICENSES/) and [NOTICE](NOTICE.md) for individual component licenses and upstream attribution. PacOS Frosted Glass builds from the user's installed Breeze files, so upstream artwork is not duplicated here.
