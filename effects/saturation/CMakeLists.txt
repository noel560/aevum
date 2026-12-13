cmake_minimum_required(VERSION 3.20)

project(aevum_saturation LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE "Release" CACHE STRING "Choose Release or Debug" FORCE)
endif()

find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH} ${ECM_MODULE_PATH})

include(KDEInstallDirs)
include(KDECMakeSettings)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core DBus Widgets)
find_package(KF6 6.0 REQUIRED COMPONENTS Config CoreAddons)
find_package(KWin REQUIRED)
find_package(epoxy REQUIRED)

# The shader is compiled into the plugin (saturation.qrc), so the .so is the whole effect.
set(CMAKE_AUTORCC ON)

kcoreaddons_add_plugin(aevumsaturation INSTALL_NAMESPACE "kwin/effects/plugins")
target_sources(aevumsaturation PRIVATE
    src/SaturationEffect.cpp
    src/plugin.cpp
    src/saturation.qrc
)
target_link_libraries(aevumsaturation PRIVATE
    Qt6::Core
    Qt6::DBus
    KF6::ConfigCore
    KWin::kwin
)
