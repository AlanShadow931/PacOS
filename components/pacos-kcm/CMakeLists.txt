# SPDX-License-Identifier: GPL-3.0-or-later
# The PacOS pages of System Settings: Dock, Glass and Wallpaper.
cmake_minimum_required(VERSION 3.20)
project(pacos-kcm LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Core DBus Gui Qml Quick)
find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs6)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(KF6 REQUIRED COMPONENTS CoreAddons Config KCMUtils)

set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
add_library(pacoskcm STATIC common/pacoskcm.cpp common/pacoskcm.h)
set_target_properties(pacoskcm PROPERTIES POSITION_INDEPENDENT_CODE ON)
target_include_directories(pacoskcm PUBLIC common)
target_link_libraries(pacoskcm PUBLIC Qt6::Core Qt6::Qml KF6::CoreAddons KF6::ConfigCore KF6::KCMUtilsQuick)

add_subdirectory(dock)
add_subdirectory(glass)
add_subdirectory(wallpaper)
