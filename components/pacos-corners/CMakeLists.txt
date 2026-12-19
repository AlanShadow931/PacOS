# SPDX-License-Identifier: GPL-2.0-or-later
cmake_minimum_required(VERSION 3.20)
project(pacos-corners LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Quick OpenGL Widgets DBus)
find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
find_package(KF6Config REQUIRED)
find_package(KF6CoreAddons REQUIRED)
find_package(KDecoration3 REQUIRED)
find_package(KWin REQUIRED)

add_library(pacosinner MODULE src/main.cpp)
target_include_directories(pacosinner PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_link_libraries(pacosinner PRIVATE Qt6::Core Qt6::Gui Qt6::Quick Qt6::OpenGL Qt6::Widgets Qt6::DBus
    KF6::ConfigCore KF6::CoreAddons KDecoration3::KDecoration KWin::kwin)
set_target_properties(pacosinner PROPERTIES PREFIX "" CXX_VISIBILITY_PRESET hidden)
