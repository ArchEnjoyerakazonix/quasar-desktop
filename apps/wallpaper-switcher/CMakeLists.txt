cmake_minimum_required(VERSION 3.16)
project(QuickSwitcherQt LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Quick Qml)

set(SOURCES
    main.cpp
)

qt_add_executable(quickswitcher-qt
    ${SOURCES}
)

target_link_libraries(quickswitcher-qt PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Quick
    Qt6::Qml
)
