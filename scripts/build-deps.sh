#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Print the command that installs PacOS's build dependencies on this
# distribution: the lists under "Build dependencies" in README.md, which
# tests/test_build_deps.py keeps in step with this file.
# Usage: build-deps.sh [--inner-corners]
# Exits 1, printing nothing, on a distribution it does not know.
# PACOS_OS_RELEASE names another os-release file (for the tests).
set -euo pipefail

corners=false
[[ ${1-} == --inner-corners ]] && corners=true
os_release=${PACOS_OS_RELEASE:-/etc/os-release}
[[ -r $os_release ]] || exit 1
# ID first, then the distributions it derives from (ID_LIKE).
ids=$(sed -n 's/^ID=//p; s/^ID_LIKE=//p' "$os_release" | tr -d "\"'")

for id in $ids; do
    case $id in
        arch)
            echo 'sudo pacman -S --needed base-devel cmake extra-cmake-modules'
            exit 0 ;;
        debian|ubuntu)
            command='sudo apt install build-essential cmake extra-cmake-modules gettext qt6-base-dev qt6-declarative-dev qt6-wayland-dev libkdecorations3-dev libplasma-dev liblayershellqtinterface-dev libkf6config-dev libkf6coreaddons-dev libkf6i18n-dev libkf6iconthemes-dev libkf6windowsystem-dev libkf6kcmutils-dev'
            kwin=kwin-dev ;;
        fedora)
            command='sudo dnf install gcc-c++ cmake extra-cmake-modules qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtwayland-devel kdecoration-devel libplasma-devel layer-shell-qt-devel kf6-kconfig-devel kf6-kcoreaddons-devel kf6-ki18n-devel kf6-kiconthemes-devel kf6-kwindowsystem-devel kf6-kcmutils-devel'
            kwin=kwin-devel ;;
        opensuse*|suse)
            command='sudo zypper install gcc-c++ cmake kf6-extra-cmake-modules qt6-base-devel qt6-declarative-devel qt6-wayland-devel kdecoration6-devel libplasma6-devel layer-shell-qt6-devel layer-shell-qt6-imports kf6-kconfig-devel kf6-kcoreaddons-devel kf6-ki18n-devel kf6-kiconthemes-devel kf6-kwindowsystem-devel kf6-kcmutils-devel'
            kwin=kwin6-devel ;;
        *) continue ;;
    esac
    $corners && command+=" $kwin"
    echo "$command"
    exit 0
done
exit 1
