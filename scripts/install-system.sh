#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds PacOS and installs its files system-wide, for a distribution package:
#   scripts/install-system.sh build BUILD-DIR
#   scripts/install-system.sh install BUILD-DIR DESTDIR [PREFIX]
# Each account then turns PacOS on with pacos-setup. The opt-in Inner Corners
# effect and Dock input helper are left out; install.sh still offers them.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
components=(pacos-decoration pacos-dock pacos-kcm pacos-alerts)

case ${1:-} in
build)
    build=$2
    for component in "${components[@]}"; do
        cmake -S "$root/components/$component" -B "$build/$component" \
            -DCMAKE_BUILD_TYPE=None -DCMAKE_INSTALL_PREFIX=/usr -Wno-dev
        cmake --build "$build/$component"
    done
    ;;
install)
    build=$2 dest=$3 prefix=${4:-/usr}
    share=$dest$prefix/share lib=$dest$prefix/lib
    install -d "$share/plasma/plasmoids" "$share/plasma/shells" "$share/plasma/look-and-feel" \
        "$share/kwin/scripts" "$share/kwin/effects" "$share/kwin/decorations" "$share/wallpapers"

    for id in local.pacos.dock local.pacos.systemmenu local.pacos.appname; do
        cp -r "$root/components/$id" "$share/plasma/plasmoids/"
    done
    cp -r "$root/components/local.pacos.shell" "$share/plasma/shells/"
    cp -r "$root/components/pacos-spaces" "$share/kwin/scripts/"
    cp -r "$root/components/pacos-motion" "$root/components/pacos-genie" "$share/kwin/effects/"
    cp -r "$root/components/kwin4_decoration_qml_pacos" "$share/kwin/decorations/"
    cp -r "$root"/components/wallpapers/PacOS-* "$share/wallpapers/"
    cp -r "$root/local.pacos.desktop" "$share/plasma/look-and-feel/"
    # PacOS Light is PacOS Dark with its own defaults, names and previews.
    cp -r "$root/local.pacos.desktop" "$share/plasma/look-and-feel/local.pacos.light.desktop"
    cp -r "$root/local.pacos.light.desktop/." "$share/plasma/look-and-feel/local.pacos.light.desktop/"
    python3 "$root/components/pacos-glass/build.py" /usr/share/plasma/desktoptheme/default \
        "$share/plasma/desktoptheme/pacos-glass"
    python3 "$root/components/pacos-colors/build.py" /usr/share/color-schemes "$share/color-schemes"
    python3 "$root/components/pacos-icons/build.py" /usr/share/icons "$share/icons"
    install -d "$share/union/styles"
    cp -r "$root/components/pacos-style" "$share/union/styles/pacos"

    for po in "$root"/po/*.po; do
        lang=$(basename "$po" .po)
        install -d "$share/locale/$lang/LC_MESSAGES"
        msgfmt -o "$share/locale/$lang/LC_MESSAGES/pacos.mo" "$po"
    done

    install -Dm755 "$build/pacos-decoration/org.kde.pacos.so" "$lib/qt6/plugins/org.kde.kdecoration3/org.kde.pacos.so"

    # Does nothing until an account turns it on with pacos-setup --alerts.
    install -Dm755 "$build/pacos-alerts/pacosalerts.so" "$lib/qt6/plugins/generic/pacosalerts.so"
    install -Dm755 "$build/pacos-alerts/pacosalerts_widgets.so" "$lib/qt6/plugins/pacos/pacosalerts_widgets.so"
    install -Dm755 "$build/pacos-alerts/pacosalerts_auth.so" "$lib/qt6/plugins/pacos/pacosalerts_auth.so"

    install -Dm755 "$build/pacos-dock/pacos-dock" "$dest$prefix/bin/pacos-dock"
    # KWin grants the Dock window management only through a desktop file
    # whose Exec names its absolute path.
    install -d "$share/applications"
    printf '%s\n' '[Desktop Entry]' 'Type=Application' 'Name=PacOS Dock' "Exec=$prefix/bin/pacos-dock" \
        'Icon=view-app-grid-symbolic' 'NoDisplay=true' \
        'X-KDE-Wayland-Interfaces=org_kde_plasma_window_management,org_kde_plasma_activation_feedback' \
        > "$share/applications/local.pacos.dock.desktop"
    install -d "$lib/systemd/user"
    sed "s|^ExecStart=.*|ExecStart=$prefix/bin/pacos-dock|" "$root/components/pacos-dock/pacos-dock.service" \
        > "$lib/systemd/user/pacos-dock.service"

    for page in dock glass; do
        install -Dm755 "$build/pacos-kcm/bin/plasma/kcms/systemsettings/kcm_pacos_$page.so" \
            "$lib/qt6/plugins/plasma/kcms/systemsettings/kcm_pacos_$page.so"
        install -m644 "$build/pacos-kcm/$page/kcm_pacos_$page.desktop" "$share/applications/"
    done
    install -Dm644 "$root/components/pacos-kcm/settings-pacos.desktop" "$share/systemsettings/categories/settings-pacos.desktop"

    # pacos-setup: the account-side half of install.sh and uninstall.sh.
    install -d "$share/pacos/scripts"
    install -m755 "$root/install.sh" "$root/uninstall.sh" "$share/pacos/"
    install -m644 "$root/scripts/qdbus-compat.sh" "$root/scripts/migrate-layout.py" "$share/pacos/scripts/"
    install -Dm755 "$root/scripts/pacos-setup" "$dest$prefix/bin/pacos-setup"
    find "$share/plasma" "$share/kwin" "$share/wallpapers" "$share/color-schemes" "$share/union" "$share/icons" -type f -exec chmod 644 {} +
    ;;
*)
    echo 'Usage: install-system.sh build BUILD-DIR | install BUILD-DIR DESTDIR [PREFIX]' >&2
    exit 2
    ;;
esac
