cmake_minimum_required(VERSION 3.20)

project(aevum_term_history LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE "Release" CACHE STRING "Choose Release or Debug" FORCE)
endif()

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Qml)
set(CMAKE_AUTOMOC ON)

# The qmltermwidget package's library, linked for the one function it lacks in QML.
set(termwidget /usr/lib/qt6/qml/QMLTermWidget/libqmltermwidget.so CACHE FILEPATH "libqmltermwidget.so")

add_library(aevumterm MODULE scrollback.cpp)
target_link_libraries(aevumterm PRIVATE Qt6::Core Qt6::Qml ${termwidget})
