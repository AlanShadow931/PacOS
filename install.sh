#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$root/scripts/qdbus-compat.sh"
data=${XDG_DATA_HOME:-$HOME/.local/share}
config=${XDG_CONFIG_HOME:-$HOME/.config}
state=${XDG_STATE_HOME:-$HOME/.local/state}/pacos
apply=false
reset_layout=false
new_layout=false
native_decoration=false
want_native=true
want_corners=false
inner_corners=false
want_dock_input=false
want_standalone_dock=false
want_theme=
want_union=false
# true turns PacOS Alerts on, false off, empty leaves it as it is.
want_alerts=
standalone_dock=false
# The command that installs the build dependencies of skipped components,
# shown last so it is not lost in the output.
deps_hint=
# --system: PacOS's files are installed system-wide, by a package; only
# configure this account to use them (what pacos-setup runs).
system=false
usage() { echo 'Usage: install.sh [--install-only|--apply|--reset-layout] [--light|--dark] [--qml-decoration] [--inner-corners] [--dock-input] [--standalone-dock] [--union-style] [--alerts|--no-alerts] [--system]' >&2; exit 2; }
mode=--install-only
for arg in "$@"; do
    case $arg in
        --install-only|--apply|--reset-layout) mode=$arg ;;
        --native-decoration) want_native=true ;;
        --qml-decoration) want_native=false ;;
        --inner-corners) want_corners=true ;;
        --dock-input) want_dock_input=true ;;
        --standalone-dock) want_standalone_dock=true ;;
        --union-style) want_union=true ;;
        --alerts) want_alerts=true ;;
        --no-alerts) want_alerts=false ;;
        --light) want_theme=local.pacos.light.desktop ;;
        --dark) want_theme=local.pacos.desktop ;;
        --system) system=true ;;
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

# KWin scripts cannot translate: name PacOS Spaces desktops for the language
# Plasma uses.
language=$(kreadconfig6 --file plasma-localerc --group Translations --key LANGUAGE 2>/dev/null || true)
language=${language:-${LANGUAGE:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}}
case ${language%%:*} in
    zh_TW*|zh_HK*|zh_MO*) space_prefix='獨享 · ' ;;
    zh*) space_prefix='独享 · ' ;;
    *) space_prefix='Space · ' ;;
esac
kwriteconfig6 --file kwinrc --group Script-pacos-spaces --key SpacePrefix "$space_prefix"

if $system; then
    # Use the files the package installed. Copies left in the home folder by
    # an earlier install.sh run take precedence over them.
    sysdata=/usr/share
    stale=()
    for path in plasma/plasmoids/local.pacos.dock plasma/shells/local.pacos.shell \
        plasma/look-and-feel/local.pacos.desktop kwin/scripts/pacos-spaces kwin/effects/pacos-motion kwin/effects/pacos-genie \
        plasma/desktoptheme/pacos-glass \
        color-schemes/PacOSDark.colors color-schemes/PacOSLight.colors union/styles/pacos \
        icons/PacOS-Dark icons/PacOS-Light; do
        [[ -e "$data/$path" ]] && stale+=("$data/$path")
    done
    [[ -e "$HOME/.local/bin/pacos-dock" ]] && stale+=("$HOME/.local/bin/pacos-dock")
    if (( ${#stale[@]} )); then
        printf 'PacOS files from an earlier install.sh run override the package:\n' >&2
        printf '  %s\n' "${stale[@]}" >&2
        printf 'Remove them with uninstall.sh from that copy of PacOS, then run pacos-setup again.\n' >&2
    fi
    if $want_native && [[ -e /usr/lib/qt6/plugins/org.kde.kdecoration3/org.kde.pacos.so ]]; then
        native_decoration=true
    fi
    [[ -x /usr/bin/pacos-dock ]] && standalone_dock=true
else
    sysdata=$data
    # Interface translations, shared by the plasmoids, the standalone Dock and the
    # System Settings pages (domain "pacos"); English is built in.
    # msgfmt (gettext) when installed, otherwise the bundled Python compiler.
    for po in "$root"/po/*.po; do
        lang=$(basename "$po" .po)
        mkdir -p "$data/locale/$lang/LC_MESSAGES"
        if command -v msgfmt >/dev/null; then
            msgfmt -o "$data/locale/$lang/LC_MESSAGES/pacos.mo" "$po"
        else
            python3 "$root/scripts/compile-po.py" "$po" "$data/locale/$lang/LC_MESSAGES/pacos.mo"
        fi
    done

    install_package Plasma/Applet local.pacos.dock plasma/plasmoids "$root/components/local.pacos.dock"
    install_package Plasma/Applet local.pacos.systemmenu plasma/plasmoids "$root/components/local.pacos.systemmenu"
    install_package Plasma/Applet local.pacos.appname plasma/plasmoids "$root/components/local.pacos.appname"
    # The PacOS panel view is derived from Plasma 6.8's and uses API that Plasma
    # 6.3 lacks, so the panels fail to load there. Before Plasma 6.4 the shell
    # goes without it and falls back to Plasma's own panel view.
    plasma_version=$(plasmashell --version 2>/dev/null | awk '{print $2}')
    if [[ -n "$plasma_version" && $(printf '%s\n' "$plasma_version" 6.4 | sort -V | head -n 1) != 6.4 ]]; then
        shell_source=$(mktemp -d)
        cp -r "$root/components/local.pacos.shell/." "$shell_source/"
        rm -f "$shell_source/contents/views/Panel.qml"
        install_package Plasma/Shell local.pacos.shell plasma/shells "$shell_source"
        rm -rf "$shell_source"
    else
        install_package Plasma/Shell local.pacos.shell plasma/shells "$root/components/local.pacos.shell"
    fi
    install_package KWin/Script pacos-spaces kwin/scripts "$root/components/pacos-spaces"
    # The window animations, for System Settings › Animations. One that is in
    # use starts anew, so an upgrade counts at once.
    for effect in pacos-motion pacos-genie; do
        install_package KWin/Effect "$effect" kwin/effects "$root/components/$effect"
        if [[ $(qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectLoaded "$effect" 2>/dev/null) == true ]]; then
            qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect "$effect" >/dev/null
            qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect "$effect" >/dev/null
        fi
    done
    python3 "$root/components/pacos-glass/build.py" /usr/share/plasma/desktoptheme/default "$data/plasma/desktoptheme/pacos-glass"
    python3 "$root/components/pacos-colors/build.py" /usr/share/color-schemes "$data/color-schemes"
    # The PacOS icons, which the global themes use.
    python3 "$root/components/pacos-icons/build.py" /usr/share/icons "$data/icons"
    # The optional application style, for Union (Plasma 6.8 and later).
    mkdir -p "$data/union/styles"
    rm -rf "$data/union/styles/pacos"
    cp -a "$root/components/pacos-style" "$data/union/styles/pacos"
    # The PacOS wallpapers: plain wallpaper packages, each with a light image and
    # a dark one (images_dark) that Plasma picks by the colour scheme.
    mkdir -p "$data/wallpapers"
    for wallpaper in "$root"/components/wallpapers/PacOS-*; do
        rm -rf "$data/wallpapers/$(basename "$wallpaper")"
        cp -a "$wallpaper" "$data/wallpapers/"
    done
    # kpackagetool6 rejects QML window decorations, so copy the package into place.
    mkdir -p "$data/kwin/decorations"
    rm -rf "$data/kwin/decorations/kwin4_decoration_qml_pacos"
    cp -a "$root/components/kwin4_decoration_qml_pacos" "$data/kwin/decorations/"

    # Compiled parts; all but the decoration are opt-in:
    #   --qml-decoration     use the QML Aurorae decoration instead of the C++ one
    #   --inner-corners      KWin effect rounding the client corners of the QML decoration
    #   --standalone-dock    layer-shell Dock program replacing the Plasma Dock panel
    plugin_root="$HOME/.local/lib/qt6/plugins"
    # Configure and build a CMake project quietly. On failure the full output stays
    # in BUILD-DIR.log and its last lines are shown.
    cmake_warned=false
    # A C++ component was skipped: name its build dependencies at the end.
    skipped=false
    # Why a component was skipped; already said once when cmake is missing.
    not_built() { skipped=true; $cmake_warned || echo "$1" >&2; }
    cmake_build() { # source-dir build-dir
        if ! command -v cmake >/dev/null; then
            $cmake_warned || echo 'cmake not found: the C++ components are skipped, so PacOS uses the QML decoration and the Plasma Dock.' >&2
            cmake_warned=true
            return 1
        fi
        mkdir -p "$(dirname "$2")"
        if cmake -S "$1" -B "$2" -DCMAKE_BUILD_TYPE=Release >"$2.log" 2>&1 \
            && cmake --build "$2" >>"$2.log" 2>&1; then
            return 0
        fi
        echo "Building $(basename "$1") failed; from $2.log:" >&2
        # A CMake error names the missing package on the lines after its header;
        # a compiler error is one line.
        awk '/^CMake Error/ { n = 6 } n > 0 && NF { print "  " $0; n-- } / error: / { print "  " $0 }' "$2.log" \
            | grep -v '^  Call Stack' | head -20 >&2
        [[ ${PIPESTATUS[0]} == 0 ]] && grep -qE 'CMake Error| error: ' "$2.log" || tail -15 "$2.log" >&2
        return 1
    }
    build_plugin() { # source-dir built-file destination-subdir
        local build="$state/build/$(basename "$1")" dest="$plugin_root/$3"
        cmake_build "$1" "$build" || return 1
        mkdir -p "$dest"
        # Replace via rename: overwriting a plugin KWin has mapped can crash it.
        cp "$build/$2" "$dest/.$2.new"
        mv -f "$dest/.$2.new" "$dest/$2"
    }
    # KWin must see the user plugin path when it starts. A later drop-in replaces
    # an earlier QT_PLUGIN_PATH, so keep any path other drop-ins already add.
    ensure_plugin_path() {
        local dropins="$config/systemd/user/plasma-kwin_wayland.service.d" path="%h/.local/lib/qt6/plugins" other
        mkdir -p "$dropins" "$config/plasma-workspace/env"
        local f
        for f in "$dropins"/*.conf; do
            [[ -e $f && $(basename "$f") != zz-pacos.conf && $(basename "$f") != pacos.conf ]] || continue
            for other in $(sed -n 's/^Environment=QT_PLUGIN_PATH=//p' "$f"); do path="$path:$other"; done
        done
        printf '[Service]\nEnvironment=QT_PLUGIN_PATH=%s\n' "$path" > "$dropins/zz-pacos.conf"
        rm -f "$dropins/pacos.conf"
        printf '# PacOS: let KWin find user-installed plugins.\nexport QT_PLUGIN_PATH="$HOME/.local/lib/qt6/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"\n' > "$config/plasma-workspace/env/pacos.sh"
        systemctl --user daemon-reload
    }
    if $want_native; then
        if build_plugin "$root/components/pacos-decoration" org.kde.pacos.so org.kde.kdecoration3; then
            native_decoration=true
        else
            not_built 'Native PacOS decoration not built (needs cmake, a C++ compiler and KDecoration3 headers); using the QML decoration.'
        fi
    fi
    if $want_corners; then
        if build_plugin "$root/components/pacos-corners" pacosinner.so kwin/effects/plugins; then
            inner_corners=true
            # The decoration keeps a thin frame when the effect rounds the client.
            kwriteconfig6 --file auroraerc --group kwin4_decoration_qml_pacos --key innerCorners true
        else
            not_built 'PacOS Inner Corners not built (needs cmake, a C++ compiler and KWin/KDecoration3 headers).'
        fi
    fi
    if $native_decoration || $inner_corners; then ensure_plugin_path; fi

    # Optional: the question windows of Qt apps, and the password window of the
    # system, like the alerts of macOS.
    if [[ $want_alerts == true ]]; then
        if build_plugin "$root/components/pacos-alerts" pacosalerts_widgets.so pacos \
            && build_plugin "$root/components/pacos-alerts" pacosalerts_auth.so pacos \
            && build_plugin "$root/components/pacos-alerts" pacosalerts.so generic; then
            ensure_plugin_path
        else
            want_alerts=
            not_built 'PacOS Alerts not built (needs cmake, a C++ compiler, and the Qt 6, Qt 6 Qml and KF6 WindowSystem headers).'
        fi
    fi

    # Optional QML module that limits the Dock panel's pointer input to its plate,
    # so the autohiding Dock hides when the pointer rests beside it.
    if $want_dock_input; then
        dock_build="$state/build/pacos-dockinput" dock_dest="$HOME/.local/lib/qt6/qml/org/pacos/dock"
        if cmake_build "$root/components/pacos-dockinput" "$dock_build"; then
            mkdir -p "$dock_dest"
            for f in qmldir pacosdockinput.qmltypes; do cp "$dock_build/qml/org/pacos/dock/$f" "$dock_dest/"; done
            # Replace via rename: plasmashell may have the old library mapped.
            cp "$dock_build/qml/org/pacos/dock/libpacosdockinput.so" "$dock_dest/.libpacosdockinput.so.new"
            mv -f "$dock_dest/.libpacosdockinput.so.new" "$dock_dest/libpacosdockinput.so"
            dropins="$config/systemd/user/plasma-plasmashell.service.d"
            mkdir -p "$dropins"
            printf '[Service]\nEnvironment=QML_IMPORT_PATH=%%h/.local/lib/qt6/qml\n' > "$dropins/zz-pacos.conf"
            systemctl --user daemon-reload
        else
            not_built 'PacOS Dock input helper not built (needs cmake, a C++ compiler and Qt 6 Quick headers); the Dock still works.'
        fi
    fi

    # Optional standalone Dock: a layer-shell program replacing the Plasma Dock
    # panel. KWin grants it window management only through a desktop file whose
    # Exec names its absolute path.
    if $want_standalone_dock; then
        dock_build="$state/build/pacos-dock" dock_bin="$HOME/.local/bin/pacos-dock"
        if cmake_build "$root/components/pacos-dock" "$dock_build"; then
            mkdir -p "$(dirname "$dock_bin")" "$data/applications" "$config/systemd/user"
            # Replace via rename: the running Dock has the old binary mapped.
            cp "$dock_build/pacos-dock" "$dock_bin.new"
            chmod 755 "$dock_bin.new"
            mv -f "$dock_bin.new" "$dock_bin"
            printf '%s\n' '[Desktop Entry]' 'Type=Application' 'Name=PacOS Dock' "Exec=$dock_bin" \
                'Icon=view-app-grid-symbolic' 'NoDisplay=true' \
                'X-KDE-Wayland-Interfaces=org_kde_plasma_window_management,org_kde_plasma_activation_feedback' \
                > "$data/applications/local.pacos.dock.desktop"
            cp "$root/components/pacos-dock/pacos-dock.service" "$config/systemd/user/pacos-dock.service"
            systemctl --user daemon-reload
            standalone_dock=true
            # Its pages in System Settings: Dock (size, magnification), and Frosted Glass.
            kcm_build="$state/build/pacos-kcm" kcm_dest="$plugin_root/plasma/kcms/systemsettings"
            if cmake_build "$root/components/pacos-kcm" "$kcm_build"; then
                mkdir -p "$kcm_dest"
                # The Wallpaper page of earlier versions gave way to Plasma's own.
                rm -f "$kcm_dest/kcm_pacos_wallpaper.so" "$data/applications/kcm_pacos_wallpaper.desktop"
                for page in dock glass; do
                    cp "$kcm_build/bin/plasma/kcms/systemsettings/kcm_pacos_$page.so" "$kcm_dest/.kcm_pacos_$page.so.new"
                    mv -f "$kcm_dest/.kcm_pacos_$page.so.new" "$kcm_dest/kcm_pacos_$page.so"
                    cp "$kcm_build/$page/kcm_pacos_$page.desktop" "$data/applications/"
                done
                # A PacOS category of its own in System Settings.
                mkdir -p "$data/systemsettings/categories"
                cp "$root/components/pacos-kcm/settings-pacos.desktop" "$data/systemsettings/categories/"
                ensure_plugin_path
            else
                not_built 'PacOS settings pages not built (needs the KF6 KCMUtils headers); the Dock still works.'
            fi
        else
            not_built 'PacOS standalone Dock not built (needs cmake, a C++ compiler, Qt 6 Quick, KF6 WindowSystem, Plasma and LayerShellQt headers); keeping the Plasma Dock.'
        fi
    fi
    if $skipped; then
        corners_flag=
        $want_corners && corners_flag=--inner-corners
        if deps=$("$root/scripts/build-deps.sh" $corners_flag); then
            deps_hint=$(printf 'The skipped components need these packages; install any that are missing, then run install.sh again:\n  %s' "$deps")
        else
            deps_hint='The skipped components need the packages under "Build dependencies" in README.md; install them, then run install.sh again.'
        fi
    fi

    install_package Plasma/LookAndFeel local.pacos.desktop plasma/look-and-feel "$root/local.pacos.desktop"
    # PacOS Light differs from PacOS Dark only in its defaults, names and
    # previews; it shares the layouts.
    light_source=$(mktemp -d)
    cp -r "$root/local.pacos.desktop/." "$light_source/"
    cp -r "$root/local.pacos.light.desktop/." "$light_source/"
    install_package Plasma/LookAndFeel local.pacos.light.desktop plasma/look-and-feel "$light_source"
    rm -rf "$light_source"
fi

# --light or --dark picks the global theme; otherwise keep the PacOS one in
# use, or PacOS Dark.
theme=$want_theme
if [[ -z "$theme" ]]; then
    theme=$(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage)
    [[ "$theme" == local.pacos.light.desktop ]] || theme=local.pacos.desktop
fi

disable_legacy_script() {
    # Disable and unload the old script before enabling its replacement.
    kwriteconfig6 --file kwinrc --group Plugins --key asomya-spacesEnabled false
    if [[ $(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded asomya-spaces) == true ]]; then
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript asomya-spaces >/dev/null
    fi
}

if $apply; then
    # plasmashell reports its shell over D-Bus only since Plasma 6.4; before
    # that, read the configured one (empty means Plasma's default).
    active_shell=$(qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.shell 2>/dev/null) \
        || active_shell=$(kreadconfig6 --file plasmashellrc --group Shell --key ShellPackage)
    active_shell=${active_shell:-org.kde.plasma.desktop}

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
        # A shell without a layout of its own yet builds its first panels from
        # the current look-and-feel. Select PacOS's before Plasma restarts, or
        # it gets Plasma's single default panel instead of the top bar and Dock.
        if [[ ! -s "$config/plasma-local.pacos.shell-appletsrc" ]]; then
            kwriteconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage "$theme"
            new_layout=true
        elif ! $reset_layout && ! grep -q '^plugin=org.kde.panel$' "$config/plasma-local.pacos.shell-appletsrc"; then
            # A layout left without any panel never gets its top bar back by
            # itself, so rebuild it as --reset-layout would.
            echo 'PacOS layout has no panels; recreating the top bar and Dock.' >&2
            reset_layout=true
        fi
        if [[ "$active_shell" != local.pacos.shell ]]; then
            systemctl --user restart plasma-plasmashell.service
        fi
    fi

    # Plasma's Wallpaper page in System Settings reads the desktops only from
    # the default Plasma desktop's layout. On an account that never ran that
    # desktop, the file has none and the page stays empty, so point it at the
    # PacOS layout; uninstall.sh puts the original back.
    default_layout=$config/plasma-org.kde.plasma.desktop-appletsrc
    if [[ ! -L "$default_layout" ]] && ! grep -qs '^\[Containments\]' "$default_layout"; then
        [[ -e "$default_layout" ]] && mv "$default_layout" "$default_layout.pacos-saved"
        ln -s plasma-local.pacos.shell-appletsrc "$default_layout"
    fi

    # Only an explicit layout reset recreates the panels. Run from / because
    # plasma-apply-lookandfeel treats a name that is also a folder in the
    # current directory (this repository has one) as a path, and fails.
    if $reset_layout; then
        (cd / && plasma-apply-lookandfeel --apply "$theme" --resetLayout)
    else
        (cd / && plasma-apply-lookandfeel --apply "$theme")
    fi
    # The PacOS themes name no application style, so this choice survives
    # switching between them.
    if $want_union; then
        if [[ -e /usr/share/kstyle/themes/union.themerc && -e /usr/share/union/styles/breeze/contents/css/style.css ]]; then
            kwriteconfig6 --file kdeglobals --group KDE --key widgetStyle Union
            kwriteconfig6 --file kdeglobals --group KDE --key unionStyle pacos
        else
            echo 'The PacOS application style needs Union for Qt Widgets (Plasma 6.8 and later); keeping the current style.' >&2
        fi
    fi
    # Plasma's automatic light and dark switching (6.5 and later) switches
    # between the two PacOS themes.
    kwriteconfig6 --file kdeglobals --group KDE --key DefaultLightLookAndFeel local.pacos.light.desktop
    kwriteconfig6 --file kdeglobals --group KDE --key DefaultDarkLookAndFeel local.pacos.desktop
    kwriteconfig6 --file plasmarc --group Theme --key name pacos-glass
    kwriteconfig6 --file kdeglobals --group Sounds --key Theme ocean
    kwriteconfig6 --file kdeglobals --group Sounds --key Enable true
    if $native_decoration; then
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.pacos
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme PacOS
        # KWin rounds the client itself for this decoration.
        kwriteconfig6 --file kwinrc --group Plugins --key pacosinnerEnabled false
    else
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae
        kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme kwin4_decoration_qml_pacos
    fi
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft XIA
    kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight ''
    if $inner_corners && ! $native_decoration; then
        kwriteconfig6 --file kwinrc --group Plugins --key pacosinnerEnabled true
    fi
    kwriteconfig6 --file kwinrc --group Plugins --key pacos-spacesEnabled true
    kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true
    # PacOS Motion opens and closes windows and PacOS Genie minimizes them, in
    # place of the effects of KWin: only one of each kind may.
    for effect in scale fade glide squash magiclamp; do
        kwriteconfig6 --file kwinrc --group Plugins --key "${effect}Enabled" false
    done
    for effect in pacos-motion pacos-genie; do
        kwriteconfig6 --file kwinrc --group Plugins --key "${effect}Enabled" true
    done
    systemctl --user restart plasma-plasmashell.service
    # A new or reset layout gets the PacOS wallpaper; otherwise the user's
    # own stays. Plasma needs a moment after the restart to take it.
    if $new_layout || $reset_layout; then
        for _ in $(seq 20); do
            plasma-apply-wallpaperimage "$sysdata/wallpapers/PacOS-Dunes" >/dev/null 2>&1 && break
            sleep 1
        done
    fi
    qdbus6 org.kde.KWin /KWin org.kde.KWin.reconfigure >/dev/null
    # Reconfiguring neither starts nor stops effects of this kind.
    for effect in scale fade glide squash magiclamp; do
        qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.unloadEffect "$effect" >/dev/null
    done
    for effect in pacos-motion pacos-genie; do
        qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect "$effect" >/dev/null
    done
    if [[ $(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded pacos-spaces) == true ]]; then
        qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript pacos-spaces >/dev/null
    fi
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$sysdata/kwin/scripts/pacos-spaces/contents/code/main.js" pacos-spaces >/dev/null
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null

    if $standalone_dock; then
        # Start the Dock first: on its first run it copies the Plasma Dock's
        # launchers and settings, which go with the panel.
        systemctl --user enable pacos-dock.service
        systemctl --user restart pacos-dock.service
        sleep 3
        # Still running and never restarted: it loaded. Otherwise keep the
        # Plasma Dock rather than leave the desktop without one.
        if ! systemctl --user is-active --quiet pacos-dock.service \
            || [[ $(systemctl --user show -p NRestarts --value pacos-dock.service) != 0 ]]; then
            systemctl --user disable --now pacos-dock.service 2>/dev/null
            standalone_dock=false
            echo 'PacOS standalone Dock did not start; keeping the Plasma Dock. Its last messages:' >&2
            journalctl --user -u pacos-dock.service -b -n 200 --no-pager -o cat 2>/dev/null \
                | grep -iE 'error|not installed|cannot|failed' | grep -v '^pacos-dock.service' | sort -u | tail -n 3 >&2
        fi
    fi
    if $standalone_dock; then
        for _ in $(seq 20); do
            qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
                'panels().forEach(function(p) { if (p.widgets("local.pacos.dock").length) p.remove(); })' \
                >/dev/null 2>&1 && break
            sleep 1
        done
    fi
fi
# PacOS Alerts is a plugin every Qt app of the session starts with, so it is
# named in the environment Plasma gives them at login.
alerts_env=$config/plasma-workspace/env/pacos-alerts.sh
if [[ $want_alerts == true ]] && $system && [[ ! -e /usr/lib/qt6/plugins/generic/pacosalerts.so ]]; then
    echo 'PacOS Alerts is not part of this package.' >&2
elif [[ $want_alerts == true ]]; then
    mkdir -p "$(dirname "$alerts_env")"
    printf '# PacOS Alerts: remove this file, or run install.sh --no-alerts, to turn it off.\nexport QT_QPA_GENERIC_PLUGINS="pacosalerts${QT_QPA_GENERIC_PLUGINS:+,$QT_QPA_GENERIC_PLUGINS}"\n' > "$alerts_env"
    echo 'PacOS Alerts is on for apps started after you log out and back in.'
elif [[ $want_alerts == false ]]; then
    rm -f "$alerts_env" "$HOME/.local/lib/qt6/plugins/generic/pacosalerts.so" "$HOME/.local/lib/qt6/plugins/pacos"/pacosalerts_{widgets,auth}.so
    echo 'PacOS Alerts is off for apps started from now on.'
fi
if [[ -n $want_alerts ]]; then
    # The agent that asks for passwords runs all the time.
    systemctl --user try-restart plasma-polkit-agent.service || true
fi
if ! $apply && $standalone_dock; then
    # A running Dock keeps the old program until it starts again.
    systemctl --user try-restart pacos-dock.service || true
fi
printf 'PacOS installed. Previous configuration backup: %s\n' "$backup"
[[ -z $deps_hint ]] || printf '%s\n' "$deps_hint" >&2
