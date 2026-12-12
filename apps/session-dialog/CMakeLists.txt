cmake_minimum_required(VERSION 3.20)
project(quasar-session-dialog LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 REQUIRED COMPONENTS Quick Core Gui Widgets DBus QuickControls2)

add_executable(quasar-session-dialog
    main.cpp
    SessionController.h
    SessionController.cpp
    qml.qrc
)

target_link_libraries(quasar-session-dialog
    PRIVATE
    Qt6::Quick
    Qt6::Core
    Qt6::Gui
    Qt6::Widgets
    Qt6::DBus
    Qt6::QuickControls2
)
