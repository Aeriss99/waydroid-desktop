cmake_minimum_required(VERSION 3.16)
project(waydroid-desktop VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml Quick WaylandCompositor)

qt_add_executable(waydroid-desktop
    src/main.cpp
    src/waydroidcontrol.cpp
    src/waydroidcontrol.h
)

qt_add_resources(waydroid-desktop "qml"
    PREFIX "/"
    FILES qml/Main.qml
)

target_link_libraries(waydroid-desktop PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::WaylandCompositor
)

install(TARGETS waydroid-desktop RUNTIME DESTINATION bin)
