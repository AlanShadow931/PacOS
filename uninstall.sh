#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Removes what install.sh put in the user's home and switches Plasma back to
# Breeze. Only exact PacOS paths are deleted. The configuration it changes is
# backed up first, and install.sh's backups are kept.
set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/scripts/qdbus-compat.sh"
data=${XDG_DATA_HOME:-$HOME/.local/share}
config=${XDG_CONFIG_HOME:-$HOME/.config}
state=${XDG_STATE_HOME:-$HOME/.local/state}/pacos
plugins="$HOME/.local/lib/qt6/plugins"
dry_run=false
purge=false
restore=
usage() {
    cat >&2 <<'EOF'
Usage: uninstall.sh [--dry-run] [--purge] [--restore BACKUP_DIR]
  --dry-run           print what would be done, change nothing
  --purge             also delete PacOS settings (pacos-dockrc, pacosdecorationrc,
                      pacosalertsrc)
  --restore DIR       afterwards, copy back the configuration saved in DIR,
                      one of the backups install.sh made under
                      ~/.local/state/pacos/backups/
EOF
    exit 2
}
while (($#)); do
    case $1 in
        --dry-run) dry_run=true ;;
        --purge) purge=true ;;
        --restore) shift; (($#)) || usage; restore=$1 ;;
        *) usage ;;
    esac
    shift
done
if [[ -n $restore && ! -d $restore ]]; then
    echo "No such backup: $restore" >&2
    exit 1
fi

run() {
    if $dry_run; then
        printf '  would run: %s\n' "$*"
    else
        "$@"
    fi
}
remove() { # paths; only existing ones are reported
    local path
    for path in "$@"; do
        [[ -e $path || -L $path ]] || continue
        if $dry_run; then printf '  would remove: %s\n' "$path"; else rm -rf -- "$path"; echo "  removed: $path"; fi
    done
}
read_key() { kreadconfig6 --file "$1" --group "$2" --key "$3" 2>/dev/null || true; }
# Deletes a key only if it still holds the value PacOS set.
reset_if() { # file group key pacos-value
    if [[ $(read_key "$1" "$2" "$3") == "$4" ]]; then
        run kwriteconfig6 --file "$1" --group "$2" --key "$3" --delete
    fi
}

backup="$state/backups/$(date +%Y%m%d-%H%M%S)-uninstall-$$"
echo "Saving the current configuration to $backup"
if ! $dry_run; then
    mkdir -p "$backup"
    chmod 700 "$backup"
    for name in kdeglobals plasmarc plasmashellrc kwinrc auroraerc pacos-dockrc pacosdecorationrc \
        plasma-local.pacos.shell-appletsrc plasma-org.kde.plasma.desktop-appletsrc; do
        if [[ -f "$config/$name" ]]; then cp -a "$config/$name" "$backup/"; fi
    done
fi

echo 'Stopping the standalone Dock'
if systemctl --user cat pacos-dock.service >/dev/null 2>&1; then
    run systemctl --user disable --now pacos-dock.service
fi

echo 'Switching Plasma away from PacOS'
if [[ $(read_key plasmashellrc Shell ShellPackage) == local.pacos.shell ]]; then
    run kwriteconfig6 --file plasmashellrc --group Shell --key ShellPackage org.kde.plasma.desktop
fi
# install.sh points the default desktop's layout at the PacOS one for Plasma's
# Wallpaper page when it had no desktops; put the original back.
default_layout=$config/plasma-org.kde.plasma.desktop-appletsrc
if [[ -L $default_layout && $(readlink "$default_layout") == plasma-local.pacos.shell-appletsrc ]]; then
    remove "$default_layout"
    if [[ -e $default_layout.pacos-saved ]]; then run mv "$default_layout.pacos-saved" "$default_layout"; fi
fi
case $(read_key kdeglobals KDE LookAndFeelPackage) in
    local.pacos.desktop) run plasma-apply-lookandfeel --apply org.kde.breezedark.desktop ;;
    local.pacos.light.desktop) run plasma-apply-lookandfeel --apply org.kde.breeze.desktop ;;
esac
# Also when a PacOS colour scheme was picked by itself, under another theme.
case $(read_key kdeglobals General ColorScheme) in
    PacOSDark) run plasma-apply-colorscheme BreezeDark ;;
    PacOSLight) run plasma-apply-colorscheme BreezeLight ;;
esac
# The icon theme: plasma-changeicons also tells running apps, but is in a
# folder of its own on each distribution.
change_icons() {
    local tool
    for tool in /usr/lib/plasma-changeicons /usr/libexec/plasma-changeicons /usr/lib/*/libexec/plasma-changeicons; do
        if [[ -x $tool ]]; then run "$tool" "$1"; return; fi
    done
    run kwriteconfig6 --file kdeglobals --group Icons --key Theme "$1"
}
case $(read_key kdeglobals Icons Theme) in
    PacOS-Dark) change_icons breeze-dark ;;
    PacOS-Light) change_icons breeze ;;
esac
if [[ $(read_key kdeglobals KDE unionStyle) == pacos ]]; then
    run kwriteconfig6 --file kdeglobals --group KDE --key unionStyle --delete
    reset_if kdeglobals KDE widgetStyle Union
fi
reset_if kdeglobals KDE DefaultLightLookAndFeel local.pacos.light.desktop
reset_if kdeglobals KDE DefaultDarkLookAndFeel local.pacos.desktop
reset_if plasmarc Theme name pacos-glass
library=$(read_key kwinrc org.kde.kdecoration2 library)
theme=$(read_key kwinrc org.kde.kdecoration2 theme)
if [[ $library == org.kde.pacos || $theme == kwin4_decoration_qml_pacos ]]; then
    run kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.breeze
    run kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme Breeze
    reset_if kwinrc org.kde.kdecoration2 ButtonsOnLeft XIA
    reset_if kwinrc org.kde.kdecoration2 ButtonsOnRight ''
fi
motion=$(read_key kwinrc Plugins pacos-motionEnabled)
genie=$(read_key kwinrc Plugins pacos-genieEnabled)
for plugin in pacos-spaces pacos-motion pacos-genie pacosinner; do
    if [[ -n $(read_key kwinrc Plugins "${plugin}Enabled") ]]; then
        run kwriteconfig6 --file kwinrc --group Plugins --key "${plugin}Enabled" --delete
    fi
done
if [[ $(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded pacos-spaces 2>/dev/null) == true ]]; then
    run qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript pacos-spaces
fi
for effect in pacos-motion pacos-genie pacosinner; do
    if [[ $(qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectLoaded "$effect" 2>/dev/null) == true ]]; then
        run qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect "$effect"
    fi
done
# Plasma's own window animations come back: Scale and Squash are its defaults.
if [[ $motion == true ]]; then
    for effect in scale fade glide; do reset_if kwinrc Plugins "${effect}Enabled" false; done
    run qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect scale
fi
if [[ $genie == true ]]; then
    for effect in squash magiclamp; do reset_if kwinrc Plugins "${effect}Enabled" false; done
    run qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect squash
fi
run kwriteconfig6 --file auroraerc --group kwin4_decoration_qml_pacos --key innerCorners --delete
run kwriteconfig6 --file kwinrc --group Script-pacos-spaces --key SpacePrefix --delete
run kwriteconfig6 --file kwinrc --group Script-pacos-spaces --key ExcludedClasses --delete

echo 'Removing PacOS packages'
remove_package() { # type id directory
    [[ -d "$data/$3/$2" ]] || return 0
    run kpackagetool6 --type "$1" --remove "$2"
}
remove_package Plasma/LookAndFeel local.pacos.desktop plasma/look-and-feel
remove_package Plasma/LookAndFeel local.pacos.light.desktop plasma/look-and-feel
remove_package Plasma/Shell local.pacos.shell plasma/shells
remove_package Plasma/Applet local.pacos.dock plasma/plasmoids
remove_package Plasma/Applet local.pacos.systemmenu plasma/plasmoids
remove_package Plasma/Applet local.pacos.appname plasma/plasmoids
remove_package KWin/Script pacos-spaces kwin/scripts
remove_package KWin/Effect pacos-motion kwin/effects
remove_package KWin/Effect pacos-genie kwin/effects

echo 'Removing PacOS files'
remove \
    "$data/plasma/desktoptheme/pacos-glass" \
    "$data/union/styles/pacos" \
    "$data/color-schemes/PacOSDark.colors" \
    "$data/color-schemes/PacOSLight.colors" \
    "$data/icons/PacOS-Dark" \
    "$data/icons/PacOS-Light" \
    "$data/kwin/decorations/kwin4_decoration_qml_pacos" \
    "$plugins/org.kde.kdecoration3/org.kde.pacos.so" \
    "$plugins/kwin/effects/plugins/pacosinner.so" \
    "$plugins/generic/pacosalerts.so" \
    "$plugins/pacos/pacosalerts_widgets.so" \
    "$plugins/pacos/pacosalerts_auth.so" \
    "$plugins/plasma/kcms/systemsettings/kcm_pacos_dock.so" \
    "$plugins/plasma/kcms/systemsettings/kcm_pacos_glass.so" \
    "$plugins/plasma/kcms/systemsettings/kcm_pacos_wallpaper.so" \
    "$HOME/.local/lib/qt6/qml/org/pacos/dock" \
    "$HOME/.local/bin/pacos-dock" \
    "$data/applications/local.pacos.dock.desktop" \
    "$data/applications/kcm_pacos_dock.desktop" \
    "$data/applications/kcm_pacos_glass.desktop" \
    "$data/applications/kcm_pacos_wallpaper.desktop" \
    "$data/systemsettings/categories/settings-pacos.desktop" \
    "$config/systemd/user/pacos-dock.service" \
    "$config/systemd/user/plasma-kwin_wayland.service.d/zz-pacos.conf" \
    "$config/systemd/user/plasma-plasmashell.service.d/zz-pacos.conf" \
    "$config/plasma-workspace/env/pacos.sh" \
    "$config/plasma-workspace/env/pacos-alerts.sh" \
    "$state/build" \
    "$data"/wallpapers/PacOS-*
for mo in "$data"/locale/*/LC_MESSAGES/pacos.mo; do remove "$mo"; done
if $purge; then
    remove "$config/pacos-dockrc" "$config/pacosdecorationrc" "$config/pacosalertsrc" "$state/dockrc"
fi

if [[ -n $restore ]]; then
    echo "Restoring the configuration saved in $restore"
    for file in "$restore"/*; do
        [[ -f $file ]] || continue
        run cp -a "$file" "$config/"
    done
fi

echo 'Reloading Plasma and KWin'
run systemctl --user daemon-reload
run systemctl --user restart plasma-plasmashell.service
run qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure

if $dry_run; then
    echo 'Dry run: nothing was changed.'
else
    echo "PacOS removed. Configuration before removal: $backup"
    echo 'Log out and back in so KWin unloads the PacOS plugins.'
fi
