#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
data=${XDG_DATA_HOME:-$HOME/.local/share}
config=${XDG_CONFIG_HOME:-$HOME/.config}
state=${XDG_STATE_HOME:-$HOME/.local/state}/pacos
apply=false
reset_layout=false
if [[ $# -gt 1 ]]; then echo 'Usage: install.sh [--install-only|--apply|--reset-layout]' >&2; exit 2; fi
case ${1:---install-only} in
    --install-only) ;;
    --apply) apply=true ;;
    --reset-layout) apply=true; reset_layout=true ;;
    *) echo 'Usage: install.sh [--install-only|--apply|--reset-layout]' >&2; exit 2 ;;
esac

backup="$state/backups/$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$backup"
chmod 700 "$backup"
for name in kdeglobals plasmarc plasmashellrc kwinrc kcminputrc plasma-local.pacos.shell-appletsrc plasma-org.kde.plasma.desktop-appletsrc; do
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
install_package Plasma/LookAndFeel local.pacos.desktop plasma/look-and-feel "$root/local.pacos.desktop"

if $apply; then
    kwriteconfig6 --file plasmashellrc --group Shell --key ShellPackage local.pacos.shell
    # Global Theme is registered before changing the live appearance.
    # Desktop layout reset is a separate, explicit operation.
    if $reset_layout; then
        systemctl --user restart plasma-plasmashell.service
        plasma-apply-lookandfeel --apply local.pacos.desktop --resetLayout
    else
        plasma-apply-lookandfeel --apply local.pacos.desktop
    fi
    kwriteconfig6 --file kdeglobals --group Sounds --key Theme ocean
    kwriteconfig6 --file kdeglobals --group Sounds --key Enable true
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
