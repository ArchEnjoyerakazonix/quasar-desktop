qt_add_library(quasar_core STATIC)

qt_add_qml_module(quasar_core
    URI Quasar.Core
    VERSION 1.0
    SOURCES
        # --- Phase 2: navigation ---------------------------------------
        PageEntry.h
        PageModel.h            PageModel.cpp
        PageFilterModel.h      PageFilterModel.cpp
        PageRegistry.h         PageRegistry.cpp
        SettingsSearchModel.h  SettingsSearchModel.cpp
        NavigationController.h NavigationController.cpp
        SystemInfo.h           SystemInfo.cpp
        # --- Phase 3: settings backend ---------------------------------
        Paths.h                Paths.cpp
        JsonUtils.h            JsonUtils.cpp
        SettingsSchema.h       SettingsSchema.cpp
        Migrator.h             Migrator.cpp
        SettingsStore.h        SettingsStore.cpp
        SettingsController.h   SettingsController.cpp
        SettingsValue.h        SettingsValue.cpp
        SettingsAdaptor.h      SettingsAdaptor.cpp
        DBusNotifier.h         DBusNotifier.cpp
        # --- Phase 4: thumbnails, wallpapers, themes ------------------
        ThumbnailCache.h       ThumbnailCache.cpp
        WallpaperModel.h       WallpaperModel.cpp
        ThemeManager.h         ThemeManager.cpp
        ColorPaletteModel.h    ColorPaletteModel.cpp
        FontConfigModel.h      FontConfigModel.cpp
        IconThemeModel.h       IconThemeModel.cpp
        ShellConfigModel.h     ShellConfigModel.cpp
        HyprlandEffectsModel.h HyprlandEffectsModel.cpp
        HyprlandDesktopModel.h HyprlandDesktopModel.cpp
        WindowSwitcherModel.h  WindowSwitcherModel.cpp
        HyprlockConfigModel.h  HyprlockConfigModel.cpp
        BluetoothModel.h       BluetoothModel.cpp
        InputDeviceModel.h     InputDeviceModel.cpp
        PrintersModel.h        PrintersModel.cpp
        RemovableMediaModel.h  RemovableMediaModel.cpp
        ProxyDnsModel.h        ProxyDnsModel.cpp
        FirewallModel.h        FirewallModel.cpp
        MonitorModel.h         MonitorModel.cpp
        HyprlandRuntime.h      HyprlandRuntime.cpp
        NetworkModel.h         NetworkModel.cpp
        AudioModel.h         AudioModel.cpp
        NotificationModel.h  NotificationModel.cpp
        PowerModel.h         PowerModel.cpp
        StorageModel.h       StorageModel.cpp
        GamesModel.h         GamesModel.cpp
        UserModel.h          UserModel.cpp
        DateTimeModel.h      DateTimeModel.cpp
        AppModel.h           AppModel.cpp
        AutostartModel.h     AutostartModel.cpp
        KeyboardModel.h      KeyboardModel.cpp
        ShortcutsModel.h     ShortcutsModel.cpp
        ImeModel.h           ImeModel.cpp
        TabletModel.h        TabletModel.cpp
        DefaultAppsModel.h   DefaultAppsModel.cpp
        InstalledAppsModel.h InstalledAppsModel.cpp
        PortalModel.h        PortalModel.cpp
        ProfileModel.h       ProfileModel.cpp
        SessionModel.h       SessionModel.cpp
        AccessibilityModel.h AccessibilityModel.cpp
        RawConfigModel.h     RawConfigModel.cpp
        ProfilesModel.h      ProfilesModel.cpp
        FeatureFlagsModel.h  FeatureFlagsModel.cpp
        DbusDebugModel.h     DbusDebugModel.cpp
        ResetCoordinator.h   ResetCoordinator.cpp
    RESOURCES
        data/pages.json
        data/defaults.json
        data/schema.json
)

target_compile_definitions(quasar_core
    PUBLIC QUASAR_VERSION="${PROJECT_VERSION}")

target_include_directories(quasar_core
    PUBLIC ${CMAKE_CURRENT_SOURCE_DIR} ${CMAKE_SOURCE_DIR}/src/backends)

target_link_libraries(quasar_core
    PUBLIC Qt6::Core Qt6::Gui Qt6::Qml Qt6::DBus Qt6::Concurrent Qt6::Network)

# The cursor packaging script is data, not code: install it next to the app data
# and tell a source-tree build where the uninstalled copy lives.
target_compile_definitions(quasar_core
    PRIVATE GF_SOURCE_SCRIPTS_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../scripts")

install(FILES ${CMAKE_CURRENT_SOURCE_DIR}/../scripts/generate_cursor_theme.py
        DESTINATION ${CMAKE_INSTALL_DATAROOTDIR}/quasar/scripts)
