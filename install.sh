#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
data=${XDG_DATA_HOME:-$HOME/.local/share}
config=${XDG_CONFIG_HOME:-$HOME/.config}
state=${XDG_STATE_HOME:-$HOME/.local/state}/pacos
apply=false
reset_layout=false
native_decoration=false
want_native=false
usage() { echo 'Usage: install.sh [--install-only|--apply|--reset-layout] [--native-decoration]' >&2; exit 2; }
mode=--install-only
for arg in "$@"; do
    case $arg in
        --install-only|--apply|--reset-layout) mode=$arg ;;
        --native-decoration) want_native=true ;;
        *) usage ;;
    esac
done
case $mode in
    --install-only) ;;
    --apply) apply=true ;;
    --reset-layout) apply=true; reset_layout=true ;;
esac

backup="$state/backups/$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$backup"
chmod 700 "$backup"
for name in kdeglobals plasmarc plasmashellrc kwinrc kcminputrc plasma-local.asomya.desktop-appletsrc plasma-local.pacos.shell-appletsrc plasma-org.kde.plasma.desktop-appletsrc; do
    if [[ -f "$config/$name" ]]; then cp -a "$config/$name" "$backup/"; fi
done

install_package() {
    local type=$1 id=$2 destination=$3 source=$4
    if [[ -d "$data/$destination/$id" ]]; then
        kpackagetool6 --type "$type" --upgrade "$source"
    else
        kpackagetool6 --type "$type" --install "$source"
    fi
}

install_package Plasma/Applet local.pacos.dock plasma/plasmoids "$root/components/local.pacos.dock"
install_package Plasma/Applet local.pacos.systemmenu plasma/plasmoids "$root/components/local.pacos.systemmenu"
install_package Plasma/Shell local.pacos.shell plasma/shells "$root/components/local.pacos.shell"
install_package KWin/Script pacos-spaces kwin/scripts "$root/components/pacos-spaces"
python3 "$root/components/pacos-glass/build.py" /usr/share/plasma/desktoptheme/default "$data/plasma/desktoptheme/pacos-glass"
# kpackagetool6 rejects QML window decorations, so copy the package into place.
mkdir -p "$data/kwin/decorations"
rm -rf "$data/kwin/decorations/kwin4_decoration_qml_pacos"
cp -a "$root/components/kwin4_decoration_qml_pacos" "$data/kwin/decorations/"

# Optional native decoration plugin (--native-decoration): real rounded client
# corners need C++, but it must be compiled. The QML decoration is the default.
build_decoration() {
    command -v cmake >/dev/null || return 1
    local build="$state/build/pacos-decoration" plugins="$HOME/.local/lib/qt6/plugins/org.kde.kdecoration3"
    cmake -S "$root/components/pacos-decoration" -B "$build" -DCMAKE_BUILD_TYPE=Release >/dev/null || return 1
    cmake --build "$build" >/dev/null || return 1
    mkdir -p "$plugins"
    # Replace via rename: overwriting a plugin KWin has mapped can crash it.
    cp "$build/org.kde.pacos.so" "$plugins/.org.kde.pacos.so.new"
    mv -f "$plugins/.org.kde.pacos.so.new" "$plugins/org.kde.pacos.so"
    # KWin must see the user plugin path when it starts.
    mkdir -p "$config/systemd/user/plasma-kwin_wayland.service.d" "$config/plasma-workspace/env"
    printf '[Service]\nEnvironment=QT_PLUGIN_PATH=%%h/.local/lib/qt6/plugins\n' > "$config/systemd/user/plasma-kwin_wayland.service.d/pacos.conf"
    printf '# PacOS: let KWin find the user-installed window decoration plugin.\nexport QT_PLUGIN_PATH="$HOME/.local/lib/qt6/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"\n' > "$config/plasma-workspace/env/pacos.sh"
    systemctl --user daemon-reload
}
if ! $want_native; then
    native_decoration=false
elif build_decoration; then
    native_decoration=true
else
    native_decoration=false
    echo 'Native PacOS decoration not built (needs cmake, a C++ compiler and KDecoration3 headers); using the QML decoration.' >&2
fi

install_package Plasma/LookAndFeel local.pacos.desktop plasma/look-and-feel "$root/local.pacos.desktop"

disable_legacy_script() {
    # Disable and unload the old script before enabling its replacement.
    kwriteconfig6 --file kwinrc --group Plugins --key asomya-spacesEnabled false
    if [[ $(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded asomya-spaces) == true ]]; then
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript asomya-spaces
    fi
}

if $apply; then
    active_shell=$(qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.shell)

    if [[ "$active_shell" == local.asomya.desktop ]] && ! $reset_layout; then
        # Stop the old shell so it flushes its latest layout before copying it.
        # Resume Plasma even if migration fails.
        systemctl --user stop plasma-plasmashell.service
        trap 'systemctl --user start plasma-plasmashell.service' EXIT
        python3 "$root/scripts/migrate-layout.py" "$config" "$backup"
        disable_legacy_script
        kwriteconfig6 --file plasmashellrc --group Shell --key ShellPackage local.pacos.shell
        systemctl --user start plasma-plasmashell.service
        trap - EXIT
    else
        disable_legacy_script
        kwriteconfig6 --file plasmashellrc --group Shell --key ShellPackage local.pacos.shell
        if [[ "$active_shell" != local.pacos.shell ]]; then
            systemctl --user restart plasma-plasmashell.service
        fi
    fi

    # Only an explicit layout reset recreates the panels.
    if $reset_layout; then
        plasma-apply-lookandfeel --apply local.pacos.desktop --resetLayout
    else
        plasma-apply-lookandfeel --apply local.pacos.desktop
    fi
    kwriteconfig6 --file plasmarc --group Theme --key name pacos-glass
    kwriteconfig6 --file kdeglobals --group Sounds --key Theme ocean
    kwriteconfig6 --file kdeglobals --group Sounds --key Enable true
    if $native_decoration; then
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.pacos
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme PacOS
    else
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme kwin4_decoration_qml_pacos
    fi
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft XIA
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ''
    kwriteconfig6 --file kwinrc --group Plugins --key pacos-spacesEnabled true
    kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
    kwriteconfig6 --file kwinrc --group Plugins --key magiclampEnabled true
    kwriteconfig6 --file kwinrc --group Plugins --key squashEnabled false
    systemctl --user restart plasma-plasmashell.service
    qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure
    if [[ $(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded pacos-spaces) == true ]]; then
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript pacos-spaces
    fi
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$data/kwin/scripts/pacos-spaces/contents/code/main.js" pacos-spaces
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start
fi
printf 'PacOS installed. Previous configuration backup: %s\n' "$backup"
