find_package(Qt6 REQUIRED COMPONENTS Core Gui Test Qml DBus Concurrent)

add_executable(test_personalization_models
    test_personalization_models.cpp
)

target_include_directories(test_personalization_models PRIVATE
    ${CMAKE_SOURCE_DIR}/src/core
    ${CMAKE_SOURCE_DIR}/src/backends
)

target_link_libraries(test_personalization_models PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Test
    Qt6::Qml
    Qt6::DBus
    Qt6::Concurrent
    quasar_core
    quasar_backends
)

add_test(NAME test_personalization_models COMMAND test_personalization_models)

add_executable(test_settings_pipeline
    test_settings_pipeline.cpp
)

target_include_directories(test_settings_pipeline PRIVATE
    ${CMAKE_SOURCE_DIR}/src/core
)

target_link_libraries(test_settings_pipeline PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Test
    Qt6::Qml
    Qt6::DBus
    Qt6::Concurrent
    quasar_core
    quasar_backends
)

add_test(NAME test_settings_pipeline COMMAND test_settings_pipeline)

add_executable(test_window_switcher_model
    test_window_switcher_model.cpp
)

target_include_directories(test_window_switcher_model PRIVATE
    ${CMAKE_SOURCE_DIR}/src/core
)

target_link_libraries(test_window_switcher_model PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Test
    Qt6::Qml
    Qt6::DBus
    Qt6::Concurrent
    quasar_core
    quasar_backends
)

add_test(NAME test_window_switcher_model COMMAND test_window_switcher_model)

add_executable(test_games_model
    test_games_model.cpp
)

target_include_directories(test_games_model PRIVATE
    ${CMAKE_SOURCE_DIR}/src/core
)

target_link_libraries(test_games_model PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Test
    Qt6::Qml
    Qt6::DBus
    Qt6::Concurrent
    quasar_core
    quasar_backends
)

add_test(NAME test_games_model COMMAND test_games_model)

# Настройка, которую никто не читает, — обещание, которое приложение не держит.
# Так уже случилось с barStyle, со всей страницей эффектов и с обеими на
# странице OSD: переключатель есть, действия нет, и узнаётся это случайно.
# Пусть узнаётся здесь.
find_package(Python3 COMPONENTS Interpreter)
if(Python3_Interpreter_FOUND)
    add_test(NAME audit_settings
             COMMAND ${Python3_EXECUTABLE}
                     ${CMAKE_CURRENT_SOURCE_DIR}/../tools/audit-settings.py)
endif()
