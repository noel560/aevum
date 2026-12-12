# The Aevum window frame (KDecoration3). Build and install: session/install-decoration.sh
cmake_minimum_required(VERSION 3.22)
project(aevum-decoration CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(ECM REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
find_package(Qt6 REQUIRED COMPONENTS Gui)
find_package(KF6 REQUIRED COMPONENTS CoreAddons)
find_package(KDecoration3 REQUIRED)

set(CMAKE_AUTOMOC ON)

# The file name is the plugin id: it is what the "library" key in session/decoration/kwinrc holds.
add_library(org.aevum.decoration MODULE decoration.cpp)
set_target_properties(org.aevum.decoration PROPERTIES PREFIX "")
target_link_libraries(org.aevum.decoration PRIVATE Qt6::Gui KF6::CoreAddons KDecoration3::KDecoration)
