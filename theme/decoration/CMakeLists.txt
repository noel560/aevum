# Az Aevum ablakkeret (KDecoration3). Fordítás és telepítés: session/install-decoration.sh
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

# A fájlnév a plugin azonosítója: ez áll a session/decoration/kwinrc "library" kulcsában.
add_library(org.aevum.decoration MODULE decoration.cpp)
set_target_properties(org.aevum.decoration PROPERTIES PREFIX "")
target_link_libraries(org.aevum.decoration PRIVATE Qt6::Gui KF6::CoreAddons KDecoration3::KDecoration)
