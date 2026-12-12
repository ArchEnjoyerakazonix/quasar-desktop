qt_add_executable(quasar-control-center
    main.cpp
)

file(GLOB ICON_FILES RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" "icons/*.svg")
qt_add_resources(quasar-control-center "gcc_icons"
    PREFIX "/qt/qml/Quasar/App"
    BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}"
    FILES ${ICON_FILES}
)

# Theme must be a singleton -- set BEFORE qt_add_qml_module
set_source_files_properties(qml/style/Theme.qml
    PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt_add_qml_module(quasar-control-center
    URI Quasar.App
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/style/Theme.qml
        qml/layout/AdaptiveLayout.qml
        qml/layout/ContentArea.qml
        qml/nav/NavPane.qml
        qml/nav/NavItem.qml
        qml/nav/SearchField.qml
        qml/controls/IconButton.qml
        qml/controls/GfSwitch.qml
        qml/controls/GfIcon.qml
        qml/controls/GfButton.qml
        qml/controls/GfTextField.qml
        qml/controls/GfComboBox.qml
        qml/components/PageScaffold.qml
        qml/components/SettingsGroup.qml
        qml/components/StatusPill.qml
        qml/components/EmptyState.qml
        qml/components/ExpanderRow.qml
        qml/components/EngineCard.qml
        qml/components/SettingRow.qml
        qml/components/SwitchRow.qml
        qml/components/NavRow.qml
        qml/components/SliderRow.qml
        qml/components/ComboBoxRow.qml
        qml/components/ValueRow.qml
        qml/components/StyleTile.qml
        qml/components/Snackbar.qml
        qml/components/PreviewSurface.qml
        qml/components/DesktopPreviewCard.qml
        qml/components/WallpaperTile.qml
        qml/components/ThemeCard.qml
        qml/pages/HomePage.qml
        qml/pages/CategoryLandingPage.qml
        qml/pages/DisplaysPage.qml
        qml/pages/SoundPage.qml
        qml/pages/NotificationsPage.qml
        qml/pages/PowerPage.qml
        qml/pages/BatteryHealthPage.qml
        qml/pages/BatteryRecommendationsPage.qml
        qml/pages/StoragePage.qml
        qml/pages/StorageAppsPage.qml
        qml/pages/StorageTempPage.qml
        qml/pages/StorageCleanupPage.qml
        qml/pages/StorageDisksPage.qml
        qml/pages/StorageSensePage.qml
        qml/pages/DateTimePage.qml
        qml/pages/AboutPage.qml
        qml/pages/ColorsPage.qml
        qml/pages/FontsPage.qml
        qml/pages/CursorsPage.qml
        qml/pages/WallpaperHubPage.qml
        qml/pages/AiPage.qml
        qml/pages/GamesPage.qml
        qml/pages/OsdPage.qml
        qml/pages/TaskbarPageBase.qml
        qml/pages/TaskbarPage.qml
        qml/pages/TaskbarLayoutPage.qml
        qml/pages/TaskbarAppearancePage.qml
        qml/pages/TaskbarWidgetsPage.qml
        qml/pages/TaskbarDockPage.qml
        qml/pages/EffectsPage.qml
        qml/pages/LockScreenPage.qml
        qml/pages/UsersPage.qml
        qml/pages/WindowSwitcherPage.qml
        qml/pages/WorkspacesPage.qml
        qml/pages/TilingPage.qml
        qml/pages/WindowRulesPage.qml
        qml/pages/GesturesPage.qml
        qml/pages/BluetoothPage.qml
        qml/pages/MousePage.qml
        qml/pages/TouchpadPage.qml
        qml/pages/PrintersPage.qml
        qml/pages/RemovableMediaPage.qml
        qml/pages/WifiPage.qml
        qml/pages/WiredPage.qml
        qml/pages/VpnPage.qml
        qml/pages/ProxyDnsPage.qml
        qml/pages/FirewallPage.qml
        qml/pages/WallpaperPage.qml
        qml/pages/ThemesPage.qml
        qml/pages/PlaceholderPage.qml
        qml/pages/LayoutsPage.qml
        qml/pages/ShortcutsPage.qml
        qml/pages/ImePage.qml
        qml/pages/TabletPage.qml
        qml/pages/DefaultAppsPage.qml
        qml/pages/InstalledAppsPage.qml
        qml/pages/StartupAppsPage.qml
        qml/pages/PortalPermissionsPage.qml
        qml/pages/ProfilePage.qml
        qml/pages/SessionAutostartPage.qml
        qml/pages/AccessibilityPage.qml
        qml/pages/RawJsonEditorPage.qml
        qml/pages/ProfilesPage.qml
        qml/pages/FeatureFlagsPage.qml
        qml/pages/ResetPage.qml
        qml/pages/DbusMonitorPage.qml
    RESOURCES
        icons/about.svg
        icons/accessibility.svg
        icons/accounts.svg
        icons/advanced.svg
        icons/apps.svg
        icons/chevron-left.svg
        icons/chevron-right.svg
        icons/code.svg
        icons/colors.svg
        icons/cpu.svg
        icons/desktop.svg
        icons/device-desktop.svg
        icons/device-gamepad.svg
        icons/devices.svg
        icons/display.svg
        icons/folder.svg
        icons/home.svg
        icons/input.svg
        icons/keyboard.svg
        icons/lock.svg
        icons/menu.svg
        icons/moon.svg
        icons/motion.svg
        icons/mouse.svg
        icons/network.svg
        icons/notifications.svg
        icons/personalization.svg
        icons/power.svg
        icons/search.svg
        icons/shortcuts.svg
        icons/sliders.svg
        icons/sound.svg
        icons/sparkles.svg
        icons/storage.svg
        icons/sun.svg
        icons/switcher.svg
        icons/system.svg
        icons/wallpaper.svg
        icons/wifi.svg
        icons/window-maximize.svg
)

target_link_libraries(quasar-control-center
    PRIVATE Qt6::Quick Qt6::QuickControls2 Qt6::Svg Qt6::DBus
            quasar_coreplugin quasar_core
            quasar_backends quasar_switcherplugin quasar_switcher)

install(TARGETS quasar-control-center
        RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})

# Convenience for running straight from a build tree: drop the binary and a
# .desktop entry into the developer's own XDG directories. No hardcoded home,
# no sudo, and nothing outside the user's account.
option(GF_DEV_INSTALL "Copy the built binary and desktop entry into ~/.local" OFF)

if(GF_DEV_INSTALL AND DEFINED ENV{HOME})
    set(GF_LOCAL_BIN "$ENV{HOME}/.local/bin")
    set(GF_LOCAL_APPS "$ENV{HOME}/.local/share/applications")

    add_custom_command(TARGET quasar-control-center POST_BUILD
        COMMAND ${CMAKE_COMMAND} -E make_directory "${GF_LOCAL_BIN}"
        COMMAND ${CMAKE_COMMAND} -E copy
                $<TARGET_FILE:quasar-control-center> "${GF_LOCAL_BIN}/quasar-control-center"
        COMMAND ${CMAKE_COMMAND} -E make_directory "${GF_LOCAL_APPS}"
        COMMAND ${CMAKE_COMMAND} -E copy
                "${CMAKE_SOURCE_DIR}/packaging/org.quasar.Settings.desktop" "${GF_LOCAL_APPS}/"
        COMMENT "Installing quasar-control-center into ~/.local"
        VERBATIM
    )
endif()
