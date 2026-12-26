# Component licenses and attribution

- PacOS Dock, PacOS System Menu and the Look-and-Feel package: GPL-3.0-or-later, as declared in their package metadata.
- PacOS Desktop `Panel.qml`: GPL-2.0-or-later. The KDE upstream source retains the SPDX copyright notice for Marco Martin (2012). Upstream project: https://invent.kde.org/plasma/plasma-workspace
- PacOS Spaces: MIT, as declared in its package metadata; authored for PacOS.
- PacOS Motion (`components/pacos-motion`): GPL-2.0-or-later. The choice of the windows it animates follows KWin's Scale effect (© 2018, 2021 Vlad Zahorodnii); the motion is PacOS's own. Upstream: https://invent.kde.org/plasma/kwin
- PacOS Genie (`components/pacos-genie`): GPL-2.0-or-later, authored for PacOS. It is a script and a shader for KWin, which supplies the colour functions the shader includes.
- The password window of PacOS Alerts (`components/pacos-alerts/qml/QuickAuthDialog.qml`) takes its interface and behaviour from `QuickAuthDialog.qml` of KDE's polkit-kde-agent-1 (© 2021 Aleix Pol Gonzalez, © 2023 Devin Lin, GPL-2.0-or-later).
- PacOS Frosted Glass (`pacos-glass`) uses the installed Breeze Plasma style and adjusts the opacity of four SVG backgrounds; its list highlight (`widgets/viewitem.svgz`) is drawn by PacOS. Breeze artwork is maintained by the KDE Visual Design Group; the original files are provided by the local KDE installation. The build copies upstream files and retains attribution in metadata, and the original artwork retains its upstream LGPL license. Upstream: https://invent.kde.org/plasma/libplasma
- PacOS colour schemes (`components/pacos-colors`): the build script is GPL-3.0-or-later. It makes PacOS Dark and PacOS Light from the installed Breeze colour schemes, whose copyright notices and LGPL-2.0-or-later license stay in the generated files. Upstream: https://invent.kde.org/plasma/breeze
- PacOS application style (`components/pacos-style`): GPL-3.0-or-later, authored for PacOS. It imports the Breeze style and its images from the local installation of Union (BSD-2-Clause), which are not copied here. Upstream: https://invent.kde.org/plasma/union
- PacOS native window decoration (`components/pacos-decoration`): LGPL-2.1-or-later, authored for PacOS against the KDecoration3 API.
- PacOS QML window decoration (`kwin4_decoration_qml_pacos`): GPL-2.0-or-later. Derived from the KDE Plastik QML decoration (Copyright 2012 Martin Gräßlin); `PlastikButton.qml` is unmodified upstream. Upstream: https://invent.kde.org/plasma/kwin
- PacOS Inner Corners (`components/pacos-corners`): GPL-2.0-or-later, built against KWin and KDecoration3 headers.
- PacOS Dock input helper (`components/pacos-dockinput`): GPL-3.0-or-later, built against Qt 6 Quick.
- PacOS standalone Dock (`components/pacos-dock`): GPL-3.0-or-later, authored for PacOS. It is a Qt Quick program built against LayerShellQt, KF6 WindowSystem and libplasma, and uses Plasma's task manager (`org.kde.taskmanager`) and Kicker (`org.kde.plasma.private.kicker`) QML models from the local KDE installation. It reuses the PacOS Dock launcher icon and the PacOS Dock input helper's `WindowInputRegion`.
- PacOS System Settings pages (`components/pacos-kcm`): GPL-3.0-or-later, authored for PacOS against KF6 KCMUtils.
- PacOS icons (`components/pacos-icons`): GPL-3.0-or-later, original images drawn for PacOS by `scripts/draw-icons.py`, which uses no outside artwork. The icon themes that `build.py` makes of them inherit from the installed Breeze icons (LGPL-3.0-or-later) and link to some of them; none are copied here. Upstream: https://invent.kde.org/frameworks/breeze-icons
- PacOS Wallpapers (`components/wallpapers`): GPL-3.0-or-later, original images drawn for PacOS by `scripts/draw-wallpapers.py`, which uses no outside artwork.
- Ocean is the existing KDE sound theme, used as a system dependency.

This repository contains the portable PacOS components and screenshots of PacOS Dark and PacOS Light; the app, folder and Trash icons in them are PacOS's own, and the symbols in the top bar are from the Breeze icon theme. User-specific typography, audio, cursor files and configuration backups are excluded.

`Panel.qml` is a modified version of Plasma Desktop's `views/Panel.qml` (plasma-workspace) and is marked as modified in its header. PacOS is an independent project, inspired by macOS-style interactions; it is not affiliated with or endorsed by Apple Inc. or KDE e.V. macOS is a trademark of Apple Inc.

The repository root `LICENSE` is GPL-3.0-or-later, which covers PacOS code unless a file or package states otherwise: Spaces is MIT; the PacOS Desktop shell package (`Panel.qml`), the QML window decoration and Inner Corners are GPL-2.0-or-later; Frosted Glass and the native window decoration are LGPL-2.1-or-later.
