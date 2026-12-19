# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.20)
project(pacos-dockinput LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Quick)
qt_standard_project_setup(REQUIRES 6.5)

# Plugin-only QML module: the whole module is the one shared object in
# qml/org/pacos/dock, next to its qmldir.
qt_add_qml_module(pacosdockinput
    URI org.pacos.dock
    VERSION 1.0
    PLUGIN_TARGET pacosdockinput
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/org/pacos/dock
    SOURCES src/windowinputregion.h src/windowinputregion.cpp
)
target_include_directories(pacosdockinput PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_link_libraries(pacosdockinput PRIVATE Qt6::Core Qt6::Gui Qt6::Quick)
