# Project: Quasar Control Center — Personalization Engine

## Architecture
- **Language & Framework**: C++20 / Qt 6.11.2 (Core, Gui, Qml, Quick, QuickControls2, Svg, DBus, Concurrent), Ninja, CMake.
- **Core Library (`quasar_core`)**:
  - Exposes C++ singletons and instantiable models registered with `QML_ELEMENT` / `QML_SINGLETON` in module `Quasar.Core`.
  - Backed by persistent JSON settings engine (`SettingsStore`, `SettingsController`, `SettingsValue`, `SettingsSchema`, `defaults.json`, `schema.json`).
  - Asynchronous / non-blocking system backends (`HyprlandBackend`, `matugen`, `swww`, `fontconfig`, XDG icon/cursor parsers, `hyprlock`/`hypridle` generators).
- **Application (`quasar-control-center`)**:
  - QML UI loaded via `QmlEngine` and `PageScaffold`.
  - 8 Personalization Pages under `src/app/qml/pages/`:
    1. `ThemesPage.qml` -> `ThemeManager` (`Themes` singleton)
    2. `WallpaperPage.qml` -> `WallpaperModel`
    3. `ColorsPage.qml` -> `ColorPaletteModel` (`ColorPalette` singleton/model)
    4. `FontsPage.qml` -> `FontConfigModel` (`FontConfig` singleton/model)
    5. `CursorsPage.qml` -> `IconThemeModel` (`IconThemes` singleton/model)
    6. `ShellSurfacesPage.qml` -> `ShellConfigModel` (`ShellConfig` singleton/model)
    7. `EffectsPage.qml` -> `HyprlandEffectsModel` (`HyprlandEffects` singleton/model)
    8. `LockScreenPage.qml` -> `HyprlockConfigModel` (`HyprlockConfig` singleton/model)

## Feature Inventory
| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| 1 | Theme Preset Gallery | GridView browsing built-in and user themes with live preview cards | M1 | survey |
| 2 | Theme Apply Transaction | Atomic application of all 21 owned theme settings in a single transaction | M1 | survey |
| 3 | Save Current as Theme | Snapshot appearance settings into `~/.config/quasar/themes/<id>.json` | M1 | survey |
| 4 | Import / Export Theme | Import external `.json` theme bundle or export existing theme to target file path | M1 | survey |
| 5 | Delete User Theme | Remove custom user `.json` theme from disk | M1 | survey |
| 6 | Live Wallpaper Gallery | GridView displaying wallpapers from user-configured folders with thumbnail cache | M2 | survey |
| 7 | Multi-Monitor Wallpaper | Assign individual wallpapers per output screen or global wallpaper across all monitors | M2 | survey |
| 8 | Live Daemon Transition | Immediate live wallpaper update via `swww` with configurable transition effects | M2 | survey |
| 9 | Wallpaper Slideshow | Automatic rotation of wallpapers from configured folder on interval timer with shuffle | M2 | survey |
| 10 | Material You Dynamic Colors | Extract color palette from active wallpaper using `matugen` CLI tool | M3 | survey |
| 11 | Curated Accent Palette | Curated preset color swatches (Emerald, Sapphire, Violet, Rose, Amber, Sunset, Crimson, Cyan) | M3 | survey |
| 12 | Custom HEX Accent | Arbitrary 24-bit/32-bit HEX color selection via ColorDialog | M3 | survey |
| 13 | Color Application Scopes | Toggles to colorize Hyprland active window borders and Quickshell docks/surfaces | M3 | survey |
| 14 | System Font Scanning | Discovers installed interface and monospace fonts via `QFontDatabase` and `fontconfig` | M4 | survey |
| 15 | Typography Live Preview | Interactive sample card rendering headline, body text, and monospace code in real time | M4 | survey |
| 16 | Font Rendering & Hinting | Configure base font size (9-15pt), subpixel antialiasing, and hinting quality | M4 | survey |
| 17 | Icon Theme Selection | Select system-wide icon theme with visual preview strip | M5 | survey |
| 18 | Cursor Theme & Live Scale | Select cursor theme and pixel scale (16-48px) with live compositor update (`hyprctl setcursor`) | M5 | survey |
| 19 | Pointer Hover Test Target | Interactive surface verifying pointer appearance and shape | M5 | survey |
| 20 | Top Bar Edge & Style | Configure bar position (top/bottom), style (floating island / docked), height (32-52px) | M6 | survey |
| 21 | Modular Bar Components | Toggle individual bar modules: Workspaces, Window Title, Media Controller, Clock, Tray | M6 | survey |
| 22 | OSD & Notification Anchors | Configure toast popup screen corner (topRight, topLeft, etc.) and volume OSD style | M6 | survey |
| 23 | Window Geometry & Gaps | Slider controls for window corner rounding (0-24px), inner gaps (0-20px), outer gaps (0-32px) | M7 | survey |
| 24 | GPU Kawase Blur & Opacity | Hardware dual-filtering blur toggle, pass count (1-5), active & inactive window opacity | M7 | survey |
| 25 | Window Animation Physics | Configure motion easing Bezier curves (Fluent, iOS, Gaming, Spring) and speed multiplier | M7 | survey |
| 26 | Live Animation Easing Test | Trigger interactive test box bounce displaying real-time physics curve | M7 | survey |
| 27 | Lock Engine Selection | Choose between native `hyprlock` compositor locker or Quickshell QML locker | M8 | survey |
| 28 | Lock Background & Blur | Background backdrop mode (Current Wallpaper, Custom Image, Solid) and privacy blur | M8 | survey |
| 29 | Lock Widgets & Badges | Toggle big clock & date, media player widget, and Caps Lock warning indicator | M8 | survey |
| 30 | Idle Lock Timers | Inactivity timeout configuration (5, 10, 15, 30 min, Never) driving `hypridle` | M8 | survey |

## Milestones
| # | Name | Scope | Dependencies | Status |
|---|------|-------|-------------|--------|
| E2E | E2E Testing Track | Test harness, CTest integration, Tiers 1-4 opaque-box tests -> TEST_READY.md | none | IN_PROGRESS |
| M1 | Themes & Bundles Engine | ThemesPage.qml + ThemeManager live dispatch & verification | none | IN_PROGRESS |
| M2 | Wallpaper Management | WallpaperPage.qml + WallpaperModel + swww integration & slideshow | none | IN_PROGRESS |
| M3 | Dynamic Colors Engine | ColorsPage.qml + ColorPaletteModel + matugen Material You integration | none | IN_PROGRESS |
| M4 | Fonts & Typography | FontsPage.qml + FontConfigModel + fontconfig/QFontDatabase | none | IN_PROGRESS |
| M5 | Icons & Cursors Engine | CursorsPage.qml + IconThemeModel + XDG index.theme + hyprctl setcursor | none | IN_PROGRESS |
| M6 | Shell Surfaces Engine | ShellSurfacesPage.qml + ShellConfigModel + Quickshell LayerShell config | none | IN_PROGRESS |
| M7 | Effects & Animations | EffectsPage.qml + HyprlandEffectsModel + Hyprland IPC socket / quasar.conf | none | IN_PROGRESS |
| M8 | Lock Screen Engine | LockScreenPage.qml + HyprlockConfigModel + hyprlock.conf / hypridle.conf | none | IN_PROGRESS |
| M9 | Final Milestone | Pass 100% E2E test suite + Adversarial Coverage Hardening | M1-M8, E2E | PLANNED |

## Interface Contracts

### C++ QML Registrations (in `Quasar.Core`)
```cpp
// 1. ThemeManager (Singleton: Themes)
// 2. WallpaperModel (Instantiable / Singleton)
// 3. ColorPaletteModel (Singleton: ColorPalette / QML_ELEMENT)
// 4. FontConfigModel (Singleton: FontConfig / QML_ELEMENT)
// 5. IconThemeModel (Singleton: IconThemes / QML_ELEMENT)
// 6. ShellConfigModel (Singleton: ShellConfig / QML_ELEMENT)
// 7. HyprlandEffectsModel (Singleton: HyprlandEffects / QML_ELEMENT)
// 8. HyprlockConfigModel (Singleton: HyprlockConfig / QML_ELEMENT)
```

### JSON Settings Keys & Defaults
- `appearance.theme`: "carbon"
- `appearance.colorScheme`: "dark"
- `appearance.accentColor`: "#7CD9A2"
- `appearance.accentSource`: "wallpaper"
- `appearance.cornerRadius`: 12
- `appearance.fontFamily`: "Inter"
- `appearance.monospaceFont`: "JetBrainsMono Nerd Font"
- `appearance.fontSize`: 10
- `appearance.iconTheme`: "Papirus-Dark"
- `appearance.cursorTheme`: "Bibata-Modern-Classic"
- `appearance.cursorSize`: 24
- `desktop.wallpaper.path`: ""
- `desktop.wallpaper.transition`: "fade"
- `desktop.wallpaper.transitionDuration`: 800
- `desktop.panel.position`: "top"
- `desktop.panel.style`: "floating"
- `desktop.panel.height`: 42
- `desktop.panel.autohide`: false
- `desktop.panel.modules`: ["workspaces", "windowTitle", "media", "clock", "tray"]
- `desktop.osd.anchor`: "topRight"
- `desktop.osd.style`: "compact"
- `compositor.gaps.inner`: 6
- `compositor.gaps.outer`: 12
- `compositor.blur.enabled`: true
- `compositor.blur.passes`: 3
- `compositor.opacity.active`: 100
- `compositor.opacity.inactive`: 94
- `compositor.animations.curve`: "fluent"
- `compositor.animations.speed`: 1.0
- `desktop.lockScreen.engine`: "hyprlock"
- `desktop.lockScreen.backgroundMode`: "wallpaper"
- `desktop.lockScreen.blur`: 20
- `desktop.lockScreen.showClock`: true
- `desktop.lockScreen.showMedia`: true
- `desktop.lockScreen.showCapsLock`: true
- `desktop.lockScreen.idleTimeout`: 10

## Code Layout
- `src/core/`:
  - `ThemeManager.h`, `ThemeManager.cpp`
  - `WallpaperModel.h`, `WallpaperModel.cpp`
  - `ThumbnailCache.h`, `ThumbnailCache.cpp`
  - `ColorPaletteModel.h`, `ColorPaletteModel.cpp`
  - `FontConfigModel.h`, `FontConfigModel.cpp`
  - `IconThemeModel.h`, `IconThemeModel.cpp`
  - `ShellConfigModel.h`, `ShellConfigModel.cpp`
  - `HyprlandEffectsModel.h`, `HyprlandEffectsModel.cpp`
  - `HyprlockConfigModel.h`, `HyprlockConfigModel.cpp`
  - `data/defaults.json`, `data/schema.json`
- `src/backends/`:
  - `HyprlandBackend.h`, `HyprlandBackend.cpp`
- `src/app/qml/pages/`:
  - `ThemesPage.qml`
  - `WallpaperPage.qml`
  - `ColorsPage.qml`
  - `FontsPage.qml`
  - `CursorsPage.qml`
  - `ShellSurfacesPage.qml`
  - `EffectsPage.qml`
  - `LockScreenPage.qml`
- `tests/`:
  - `CMakeLists.txt`
  - `test_personalization_models.cpp` (QtTest suite)
