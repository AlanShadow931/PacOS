# SPDX-License-Identifier: GPL-3.0-or-later
kcmutils_add_qml_kcm(kcm_pacos_wallpaper SOURCES wallpaper.cpp)
target_link_libraries(kcm_pacos_wallpaper PRIVATE Qt6::DBus Qt6::Gui KF6::CoreAddons KF6::KCMUtilsQuick)
