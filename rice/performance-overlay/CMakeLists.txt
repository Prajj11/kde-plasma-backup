cmake_minimum_required(VERSION 3.25)
project(RiceFrames LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core DBus)
find_package(KF6CoreAddons REQUIRED)
find_package(KWin REQUIRED)

kcoreaddons_add_plugin(rice-performance SOURCES frames.cpp INSTALL_NAMESPACE "kwin/effects/plugins")
target_link_libraries(rice-performance PRIVATE KWin::kwin Qt6::Core Qt6::DBus)
