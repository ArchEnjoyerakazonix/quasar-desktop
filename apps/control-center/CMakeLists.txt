cmake_minimum_required(VERSION 3.24)

project(QuasarControlCenter
    VERSION 0.1.0
    DESCRIPTION "Quasar Control Center"
    LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
set(CMAKE_AUTOMOC ON)

include(GNUInstallDirs)

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Svg DBus Concurrent Network)

qt_standard_project_setup(REQUIRES 6.8)

# qmlls + qmllint quality of life
option(QT_QML_GENERATE_QMLLS_INI "Generate QML language server settings in source directories" OFF)

add_subdirectory(src/core)
add_subdirectory(src/switcher)
add_subdirectory(src/backends)
add_subdirectory(src/app)

enable_testing()
add_subdirectory(tests)

install(FILES packaging/org.quasar.Settings.desktop
        DESTINATION ${CMAKE_INSTALL_DATAROOTDIR}/applications)

# D-Bus activation: launching the service starts the control center.
install(FILES packaging/org.quasar.Settings.service
        DESTINATION ${CMAKE_INSTALL_DATAROOTDIR}/dbus-1/services)

# Machine-readable interface description for other clients.
install(FILES packaging/org.quasar.Settings1.xml
        DESTINATION ${CMAKE_INSTALL_DATAROOTDIR}/dbus-1/interfaces)

# Vendor defaults; /etc/quasar/settings.json may override them per machine.
install(FILES src/core/data/defaults.json
        DESTINATION ${CMAKE_INSTALL_DATAROOTDIR}/quasar)
