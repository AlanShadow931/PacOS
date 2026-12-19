# SPDX-License-Identifier: GPL-3.0-or-later
kcmutils_add_qml_kcm(kcm_pacos_dock SOURCES dock.cpp)
target_link_libraries(kcm_pacos_dock PRIVATE pacoskcm)
