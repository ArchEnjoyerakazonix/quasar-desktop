# Quasar.Switcher -- the window switcher, as a QML module.
#
# This library is imported by BOTH the Control Center (for live previews) and
# Quickshell (for the real thing). That is the whole point: a preview that
# renders through a different code path is a lie waiting to happen.
#
# It links only Qt6::Quick. No settings store, no D-Bus, no compositor calls --
# the host injects a SwitcherConfig and a model, and gets signals back.
qt_add_library(quasar_switcher STATIC)

qt_add_qml_module(quasar_switcher
    URI Quasar.Switcher
    VERSION 1.0
    QML_FILES
        qml/SwitcherConfig.qml
        qml/SwitcherView.qml
        qml/WindowCard.qml
        qml/IsometricSwitcher.qml
        qml/WindowsSwitcher.qml
        qml/GnomeSwitcher.qml
        qml/DummyWindowModel.qml
)

target_link_libraries(quasar_switcher PUBLIC Qt6::Quick)

# Installed so Quickshell can `import Quasar.Switcher` from its own engine.
install(DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}/qml/Quasar/Switcher
    DESTINATION ${CMAKE_INSTALL_LIBDIR}/qt6/qml/Quasar OPTIONAL)
