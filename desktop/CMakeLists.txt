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
    src/shortcuts.cpp
    src/shortcuts.h
)

qt_add_resources(waydroid-desktop "qml"
    PREFIX "/"
    FILES qml/Main.qml
)

target_link_libraries(waydroid-desktop PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::WaylandCompositor
)

include(GNUInstallDirs)

install(TARGETS waydroid-desktop RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})

# Shortcut di "Show Apps" Ubuntu. Exec memakai path lengkap, supaya tetap jalan
# walaupun ~/.local/bin belum ada di PATH.
set(WAYDROID_DESKTOP_EXEC "${CMAKE_INSTALL_FULL_BINDIR}/waydroid-desktop")
target_compile_definitions(waydroid-desktop PRIVATE WAYDROID_DESKTOP_EXEC="${WAYDROID_DESKTOP_EXEC}")
# Ikon memakai path lengkap juga: folder icons/hicolor milik pengguna kadang
# dimiliki root (bekas perintah sudo), jadi tidak bisa ditulisi.
set(WAYDROID_DESKTOP_ICON "${CMAKE_INSTALL_FULL_DATADIR}/waydroid-desktop/waydroid-desktop.svg")
configure_file(data/waydroid-desktop.desktop.in
               ${CMAKE_CURRENT_BINARY_DIR}/waydroid-desktop.desktop @ONLY)
install(FILES ${CMAKE_CURRENT_BINARY_DIR}/waydroid-desktop.desktop
        DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES data/waydroid-desktop.svg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/waydroid-desktop)
