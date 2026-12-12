# Backends translate settings.json into whatever the underlying system speaks.
# They own no state: they read SettingsStore and write generated files.
qt_add_library(quasar_backends STATIC
    HyprlandBackend.h HyprlandBackend.cpp
)

target_include_directories(quasar_backends
    PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})

target_link_libraries(quasar_backends
    PUBLIC Qt6::Core Qt6::Gui quasar_core)
