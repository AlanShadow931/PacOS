# SPDX-License-Identifier: LGPL-2.1-or-later
cmake_minimum_required(VERSION 3.20)
project(pacos-decoration LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui)
find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs6)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

find_package(KF6CoreAddons REQUIRED)
find_package(KF6Config REQUIRED)
find_package(KDecoration3 REQUIRED)
# Plasma 6.5 lets the decoration have KWin round the window contents.
if(KDecoration3_VERSION VERSION_GREATER_EQUAL 6.5)
    add_compile_definitions(PACOS_HAVE_BORDER_RADIUS)
endif()

add_library(org.kde.pacos MODULE src/pacosdecoration.cpp src/pacosbutton.cpp)
target_link_libraries(org.kde.pacos PRIVATE Qt6::Core Qt6::Gui KF6::CoreAddons KF6::ConfigCore KDecoration3::KDecoration)
install(TARGETS org.kde.pacos DESTINATION ${KDE_INSTALL_PLUGINDIR}/org.kde.kdecoration3)
