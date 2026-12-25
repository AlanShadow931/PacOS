# SPDX-License-Identifier: GPL-3.0-or-later
# PacOS Dock as its own program: a wlr-layer-shell surface that owns its size,
# input region and autohide, instead of a plasmoid inside a Plasma panel.
cmake_minimum_required(VERSION 3.20)
project(pacos-dock LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core DBus Gui Widgets Qml Quick)
find_package(KF6Config REQUIRED)
find_package(KF6CoreAddons REQUIRED)
find_package(KF6I18n REQUIRED)
find_package(KF6IconThemes REQUIRED)
find_package(KF6WindowSystem REQUIRED)
find_package(Plasma REQUIRED)
qt_standard_project_setup(REQUIRES 6.5)
if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(pacos-dock src/main.cpp)

set(PACOS_DOCK_INPUT ${CMAKE_CURRENT_SOURCE_DIR}/../pacos-dockinput/src)
# The shadow of the question before emptying the Trash.
set(PACOS_ALERTS ${CMAKE_CURRENT_SOURCE_DIR}/../pacos-alerts/src)
set_source_files_properties(
    ${CMAKE_CURRENT_SOURCE_DIR}/../local.pacos.dock/contents/images/launchpad.svg
    PROPERTIES QT_RESOURCE_ALIAS qml/launchpad.svg)

qt_add_qml_module(pacos-dock
    URI org.pacos.dockapp
    VERSION 1.0
    # Qt is shared here: the imports are found at run time, not linked in.
    NO_IMPORT_SCAN
    QML_FILES qml/Main.qml qml/Launchpad.qml qml/FrostedSheen.qml qml/magnify.mjs
        qml/Downloads.qml qml/DownloadIcon.qml qml/EmptyTrash.qml qml/AlertButton.qml
    RESOURCES ${CMAKE_CURRENT_SOURCE_DIR}/../local.pacos.dock/contents/images/launchpad.svg
    SOURCES
        src/dockconfig.h src/dockconfig.cpp
        src/downloadsmodel.h src/downloadsmodel.cpp
        src/iconplates.h src/iconplates.cpp
        src/launcherbadges.h src/launcherbadges.cpp
        src/pixelratio.h
        src/themeicon.h src/themeicon.cpp
        src/trash.h src/trash.cpp
        src/windowblur.h src/windowblur.cpp
        ${PACOS_ALERTS}/glass.h ${PACOS_ALERTS}/glass.cpp
        ${PACOS_DOCK_INPUT}/windowinputregion.h ${PACOS_DOCK_INPUT}/windowinputregion.cpp
)
target_include_directories(pacos-dock PRIVATE src ${PACOS_DOCK_INPUT} ${PACOS_ALERTS})
target_link_libraries(pacos-dock PRIVATE
    Qt6::Core Qt6::DBus Qt6::Gui Qt6::Widgets Qt6::Qml Qt6::Quick
    KF6::ConfigCore KF6::CoreAddons KF6::I18n KF6::I18nQml KF6::IconThemes KF6::WindowSystem Plasma::Plasma)

install(TARGETS pacos-dock RUNTIME DESTINATION bin)
