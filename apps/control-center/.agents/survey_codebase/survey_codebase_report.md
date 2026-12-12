# Quasar Control Center: Codebase Architecture & Personalization Audit Report

**Date**: 2026-09-02  
**Target Category**: Personalization (8 Modules)  
**Workspace**: `/home/example/quasar-control-center`  
**Tooling / Stack**: C++20, Qt 6.11.2 (Core, Gui, Qml, Quick, QuickControls2, Svg, DBus, Concurrent, Test), CMake 4.4.2, Ninja, GCC 16.2.1

---

## 1. Executive Summary

Quasar Control Center is a modern Wayland/Hyprland control center desktop application written in C++20 and Qt6/QML. Its architecture centers around a declarative `SettingsStore` (persisted to `~/.config/quasar/settings.json`), a D-Bus change broadcaster (`DBusNotifier`), and system-specific backends (`HyprlandBackend`).

The Personalization category comprises 8 core modules:
1. **Themes & Bundles** (`ThemesPage.qml` + `ThemeManager`)
2. **Wallpaper Management & Live Gallery** (`WallpaperPage.qml` + `WallpaperModel`)
3. **Dynamic Colors & Accent Engine** (`ColorsPage.qml`)
4. **Fonts & Typography Management** (`FontsPage.qml`)
5. **Icons & Cursors Engine** (`CursorsPage.qml`)
6. **Shell Surfaces & Layout Controls** (`ShellSurfacesPage.qml`)
7. **Effects, Blur & Window Animations** (`EffectsPage.qml`)
8. **Lock Screen Configuration** (`LockScreenPage.qml`)

### Current State Matrix
| Module | QML Page | Backend C++ Model / Service | Status | Missing / Mock Components |
|---|---|---|---|---|
| **R1. Themes** | `ThemesPage.qml` | `ThemeManager` (`Themes`) | **Functional** | Live wallpaper switch in theme application needs verification with swww. |
| **R2. Wallpaper** | `WallpaperPage.qml` | `WallpaperModel`, `ThumbnailCache` (`Thumbs`), `HyprlandBackend` | **Functional** | Automatic live daemon invocation (`swww img`) upon setting change. |
| **R3. Colors & Accent** | `ColorsPage.qml` | *None* (only basic `SystemInfo.setMatugenAccent`) | **Stub / Mock** | Missing `ColorPaletteModel`. Hardcoded mode arrays, contrast levels, curated swatches JS array, unlinked toggle switches. |
| **R4. Fonts** | `FontsPage.qml` | *None* | **Stub / Mock** | Missing `FontConfigModel`. Hardcoded interface font list, monospace font list, static size/hinting, static preview. |
| **R5. Icons & Cursors** | `CursorsPage.qml` | *Partial* (`SystemInfo.setCursor`) | **Stub / Mock** | Missing `IconThemeModel`. Hardcoded icon theme list, hardcoded cursor theme list, unpersisted slider/combobox. |
| **R6. Shell Surfaces** | `ShellSurfacesPage.qml` | *None* | **Stub / Mock** | Missing `ShellConfigModel`. All 8 controls (position, style, height, autohide, 5 module switches, OSD anchor/style) are hardcoded stubs. |
| **R7. Effects & Animations** | `EffectsPage.qml` | *None* (Backend has conf generator) | **Stub / Mock** | Missing `HyprlandEffectsModel`. Hardcoded sliders for rounding, inner/outer gaps, blur, active/inactive opacity, speed, and bezier curves. |
| **R8. Lock Screen** | `LockScreenPage.qml` | *None* | **Stub / Mock** | Missing `HyprlockConfigModel`. Mock preview, engine selection buttons unlinked, background mode/blur/clock/media/caps lock/idle timers hardcoded. |

---

## 2. Directory Layout & Build System Analysis

### 2.1 Workspace Directory Structure
```
quasar-control-center/
├── CMakeLists.txt              # Root build configuration
├── packaging/                  # D-Bus service, desktop file, XML interface
├── src/
│   ├── app/                    # Main executable & QML application
│   │   ├── CMakeLists.txt      # quasar-control-center target, QML module Quasar.App
│   │   ├── main.cpp            # Entry point, font registration, single-instance D-Bus
│   │   ├── icons.qrc / icons/  # Lucide SVG icons
│   │   ├── assets/fonts/       # Bundled TTF fonts (Outfit, PlusJakartaSans, Syne, Unbounded)
│   │   └── qml/
│   │       ├── Main.qml
│   │       ├── style/Theme.qml # QML Singleton for design tokens & colors
│   │       ├── layout/         # AdaptiveLayout, ContentArea
│   │       ├── nav/            # NavPane, NavItem, SearchField
│   │       ├── controls/       # GfIcon, GfSwitch, IconButton
│   │       ├── components/     # SettingRow, SliderRow, ComboBoxRow, SwitchRow, DesktopPreviewCard, etc.
│   │       └── pages/          # All 25+ settings pages (including the 8 personalization pages)
│   ├── backends/               # System translators
│   │   ├── CMakeLists.txt      # quasar_backends library
│   │   ├── HyprlandBackend.h
│   │   └── HyprlandBackend.cpp # quasar-generated.conf generator & hyprctl runner
│   ├── core/                   # Quasar.Core QML module & C++ models
│   │   ├── CMakeLists.txt      # quasar_core library & QML module
│   │   ├── data/               # schema.json, defaults.json, pages.json
│   │   ├── SettingsStore.h/.cpp
│   │   ├── SettingsController.h/.cpp
│   │   ├── SettingsValue.h/.cpp
│   │   ├── SettingsSchema.h/.cpp
│   │   ├── DBusNotifier.h/.cpp
│   │   ├── NavigationController.h/.cpp
│   │   ├── ThemeManager.h/.cpp
│   │   ├── WallpaperModel.h/.cpp
│   │   ├── ThumbnailCache.h/.cpp
│   │   ├── MonitorModel.h/.cpp
│   │   ├── AudioModel.h/.cpp
│   │   ├── PowerModel.h/.cpp
│   │   ├── StorageModel.h/.cpp
│   │   ├── NetworkModel.h/.cpp
│   │   ├── NotificationModel.h/.cpp
│   │   ├── UserModel.h/.cpp
│   │   ├── DateTimeModel.h/.cpp
│   │   ├── AppModel.h/.cpp
│   │   ├── AutostartModel.h/.cpp
│   │   ├── SystemInfo.h/.cpp
│   │   ├── Paths.h/.cpp
│   │   └── JsonUtils.h/.cpp
│   └── switcher/               # Window switcher preview & standalone library
│       ├── CMakeLists.txt      # quasar_switcher library & Quasar.Switcher QML module
│       └── qml/                # IsometricSwitcher, GridSwitcher, RibbonSwitcher, etc.
```

### 2.2 CMake Targets & Build Setup
- **Root `CMakeLists.txt`**:
  - Requires C++20 (`set(CMAKE_CXX_STANDARD 20)`), `AUTOMOC ON`.
  - Finds `Qt6` with components: `Core Gui Qml Quick QuickControls2 Svg DBus Concurrent`.
  - Subdirectories: `src/core`, `src/switcher`, `src/backends`, `src/app`.
- **Target `quasar_core` (`src/core`)**:
  - Static library with `qt_add_qml_module(quasar_core URI Quasar.Core VERSION 1.0)`.
  - Links: `Qt6::Core Qt6::Gui Qt6::Qml Qt6::DBus Qt6::Concurrent`.
- **Target `quasar_backends` (`src/backends`)**:
  - Static library linking `Qt6::Core Qt6::Gui quasar_core`.
- **Target `quasar_switcher` (`src/switcher`)**:
  - Static library with `qt_add_qml_module(quasar_switcher URI Quasar.Switcher VERSION 1.0)`.
- **Target `quasar-control-center` (`src/app`)**:
  - Executable with `qt_add_qml_module(quasar-control-center URI Quasar.App VERSION 1.0)`.
  - Links: `Qt6::Quick Qt6::QuickControls2 Qt6::Svg Qt6::DBus quasar_coreplugin quasar_core quasar_backends quasar_switcherplugin quasar_switcher`.
  - Post-build step copies the binary to `~/.local/bin/quasar-control-center`.

### 2.3 Compiler & Build Status
- **Current Compiler**: GCC 16.2.1
- **Current Qt**: Qt 6.11.2
- **Build Status**: Compiles cleanly with zero errors/warnings.
- **Automated Tests**: Currently `ctest` reports `No tests were found!!!`. An automated QtTest test suite needs to be added under `tests/` and hooked into CMake.

---

## 3. Quasar Core & Backends Architecture

### 3.1 Settings Lifecycle
1. **Three-Layer Store (`SettingsStore`)**:
   - Vendor Defaults: `:/qt/qml/Quasar/Core/data/defaults.json` or `/usr/share/quasar/defaults.json`
   - System Overrides: `/etc/quasar/settings.json` (read-only)
   - User Configuration: `~/.config/quasar/settings.json` (the only file written)
2. **Persistence & Debouncing**:
   - `SettingsStore::setValue` and `setMany` update in-memory state synchronously and emit `changed()`.
   - On-disk writes are debounced by 400ms using `QTimer m_flushTimer`.
   - Atomic writes via `QSaveFile`.
   - On successful write, emits `persisted(section, patch, revision, origin)`.
3. **D-Bus Synchronization (`DBusNotifier`)**:
   - Service: `org.quasar.Settings`, Path: `/org/quasar/Settings`, Interface: `org.quasar.Settings1`.
   - Emits D-Bus signal `SettingsChanged` with JSON payload on persisted writes.
   - Enforces single-instance application lifecycle; subsequent invocations trigger `Activate(deepLink)`.
4. **QML Bindings (`SettingsValue`)**:
   - QML element `SettingsValue { path: "appearance.accentColor" }` provides two-way property binding: `value` property updates on store change and writes to store on assignment.

---

## 4. Deep Inspection of the 8 Personalization Pages

### 4.1 R1: Themes & Bundles (`ThemesPage.qml` + `ThemeManager`)
- **File**: `src/app/qml/pages/ThemesPage.qml` (255 lines)
- **C++ Backend**: `gf::ThemeManager` (`src/core/ThemeManager.h/cpp`), registered as `Themes` singleton in `Quasar.Core`.
- **Existing Elements**:
  - Binds to `Themes` model for the themes GridView.
  - Fine tuning section connects `appearance.colorScheme`, `appearance.accentColor`, and `appearance.cornerRadius` via `SettingsValue`.
  - Modal dialogs for Import, Export, Save Current Theme, and Delete Theme.
  - D-Bus notification `notifyThemeApplied(themeId)` signals Quickshell.
- **Gaps / Action Items**:
  - Ensure theme application (`Themes.apply(themeId)`) with an embedded `wallpaper` key directly applies the wallpaper via `swww` or `HyprlandBackend`.
  - Add QtTest verification for theme serialization, importing, exporting, and atomic settings rollback on undo.

---

### 4.2 R2: Wallpaper Management & Live Gallery (`WallpaperPage.qml` + `WallpaperModel`)
- **File**: `src/app/qml/pages/WallpaperPage.qml` (417 lines)
- **C++ Backend**: `gf::WallpaperModel` (`src/core/WallpaperModel.h/cpp`), `gf::ThumbnailCache` (`src/core/ThumbnailCache.h/cpp`), `gf::HyprlandBackend` (`src/backends/HyprlandBackend.h/cpp`).
- **Existing Elements**:
  - `WallpaperModel` scans folders asynchronously, extracts metadata and watches filesystem with `QFileSystemWatcher`.
  - `ThumbnailCache` (`Thumbs` singleton) renders thumbnails off the main thread with `QThreadPool` and caches in `~/.cache/quasar/thumbs`.
  - Fit options (`cover`, `contain`, `stretch`, `tile`, `center`) and transitions (`none`, `fade`, `wipe`, `grow`, `transitionMs`).
  - Multi-monitor selector with per-monitor wallpaper mappings.
  - Slideshow timer controls (`enabled`, `folder`, `intervalMinutes`, `shuffle`).
- **Gaps / Action Items**:
  - Connect `applyWallpaper` directly to live `swww` execution via `HyprlandBackend::applyWallpaper(path, output)` so wallpaper changes take effect immediately on desktop without requiring manual daemon reload.
  - Provide standard default directories for `desktop.wallpaper.folders` (e.g. `~/Pictures/Wallpapers`, `/usr/share/backgrounds`).

---

### 4.3 R3: Dynamic Colors & Accent Engine (`ColorsPage.qml` + `ColorPaletteModel`)
- **File**: `src/app/qml/pages/ColorsPage.qml` (115 lines)
- **Current State & Mock Stubs**:
  - `DesktopPreviewCard` bound only to static `Theme.primary`.
  - Line 23: ComboBoxRow "Color generation mode" with inline mock array `["Dynamic (Material You from Wallpaper)", "Curated Accent Palette", "Custom HEX Color"]`, `currentIndex: 0`. Not bound to `appearance.accentSource`.
  - Line 31: ComboBoxRow "Contrast level" with inline mock array `["Standard Contrast", "Medium Contrast", "High Contrast"]`, `currentIndex: 0`. Not bound to any setting.
  - Lines 51-60: Curated swatches hardcoded JS array:
    ```js
    [
        { name: "Emerald", color: "#7CD9A2" },
        { name: "Sapphire", color: "#38BDF8" },
        { name: "Violet", color: "#A855F7" },
        { name: "Rose", color: "#FB7185" },
        { name: "Amber", color: "#FBBF24" },
        { name: "Sunset", color: "#FB923C" },
        { name: "Crimson", color: "#F43F5E" },
        { name: "Cyan", color: "#2DD4BF" }
    ]
    ```
  - Line 88: Calls `SystemInfo.setMatugenAccent(modelData.color)` which directly calls `QProcess::execute("matugen", ...)` synchronously.
  - Lines 104, 111: SwitchRows "Colorize window borders" and "Colorize shell panels and dock" have hardcoded `checked: true`, completely unbound.
- **Required C++ Architecture**:
  - Create `ColorPaletteModel` (`src/core/ColorPaletteModel.h/cpp`), registered as `QML_ELEMENT` / `QML_SINGLETON` in `Quasar.Core`.
  - Expose properties: `accentSource` ("wallpaper", "curated", "custom"), `accentColor`, `contrastLevel`, `isDynamic`, `palette` (Material You tonal roles: primary, secondary, surface, container, outline, onPrimary), `curatedAccents` (list model), `colorizeBorders`, `colorizePanels`.
  - Asynchronous `matugen` invocation (`matugen image <path> --json hex` or `matugen color hex <hexColor>`) with graceful fallback if `matugen` is missing.
  - Sanitize all color strings (strict `#RRGGBB` regex) to ensure zero command injection risk.

---

### 4.4 R4: Fonts & Typography Management (`FontsPage.qml` + `FontConfigModel`)
- **File**: `src/app/qml/pages/FontsPage.qml` (103 lines)
- **Current State & Mock Stubs**:
  - Preview box shows static text with hardcoded font families.
  - Line 66: Interface font ComboBoxRow with hardcoded array:
    `["Inter", "SF Pro Display", "Roboto", "Ubuntu", "Cantarell", "Liberation Sans"]`.
  - Line 74: Monospace font ComboBoxRow with hardcoded array:
    `["JetBrainsMono Nerd Font", "FiraCode Nerd Font", "Hack", "Cascadia Code", "Source Code Pro"]`.
  - Line 90: Base font size SliderRow with hardcoded `value: 10`, not bound to `appearance.font.sizePt`.
  - Line 98: Font hinting ComboBoxRow with hardcoded array:
    `["Subpixel RGB (Slight hinting - Recommended)", "Grayscale (Medium hinting)", "Full hinting", "None"]`.
- **Required C++ Architecture**:
  - Create `FontConfigModel` (`src/core/FontConfigModel.h/cpp`), registered as `QML_ELEMENT` / `QML_SINGLETON` in `Quasar.Core`.
  - Enumerate real system fonts via `QFontDatabase` and Fontconfig APIs (`FcFontList` / `fc-list`).
  - Categorize into `interfaceFonts` (sans-serif / proportional) and `monospaceFonts` (fixed pitch).
  - Expose properties: `interfaceFont` (`appearance.font.interface`), `monospaceFont` (`appearance.font.monospace`), `fontSizePt` (`appearance.font.sizePt`), `hinting` (`appearance.font.hinting`), `antialiasing`.
  - Update Fontconfig / GSettings / Hyprland / Quickshell font configs on change.
  - Bind live preview in `FontsPage.qml` to `interfaceFont`, `monospaceFont`, and `fontSizePt`.

---

### 4.5 R5: Icons & Cursors Engine (`CursorsPage.qml` + `IconThemeModel`)
- **File**: `src/app/qml/pages/CursorsPage.qml` (127 lines)
- **Current State & Mock Stubs**:
  - Line 19: System icon pack ComboBoxRow with hardcoded array:
    `["Papirus-Dark (Default)", "Papirus", "Tela-circle-dark", "Breeze-Dark", "Adwaita"]`.
  - Line 67: Cursor theme ComboBoxRow with hardcoded array:
    `["Bibata-Modern-Classic", "Bibata-Modern-Ice", "Capitaine Cursors", "Breeze", "Adwaita"]`.
  - Line 83: Cursor size SliderRow with hardcoded `value: 24`.
  - Lines 70-72, 86-88: Uses `SystemInfo.setCursor(...)` without persisting to `SettingsStore` or updating GSettings/XDG.
- **Required C++ Architecture**:
  - Create `IconThemeModel` (`src/core/IconThemeModel.h/cpp`), registered in `Quasar.Core`.
  - Discover installed themes by scanning `/usr/share/icons`, `~/.local/share/icons`, `~/.icons` and parsing `index.theme`.
  - Differentiate icon themes from cursor themes (presence of `cursors/` directory).
  - Expose properties: `iconThemes`, `cursorThemes`, `currentIconTheme` (`appearance.iconTheme`), `currentCursorTheme` (`appearance.cursorTheme`), `currentCursorSize` (`accessibility.cursorSize`), `availableCursorSizes` (`[16, 20, 24, 28, 32, 36, 40, 48]`).
  - Methods: `setIconTheme(name)`, `setCursorTheme(name, size)`, `setCursorSize(size)`.
  - Applies cursor live via `hyprctl setcursor <theme> <size>` AND updates `gsettings set org.gnome.desktop.interface cursor-theme` / `cursor-size`, XCURSOR_THEME, XCURSOR_SIZE.

---

### 4.6 R6: Shell Surfaces & Layout Controls (`ShellSurfacesPage.qml` + `ShellConfigModel`)
- **File**: `src/app/qml/pages/ShellSurfacesPage.qml` (116 lines)
- **Current State & Mock Stubs**:
  - Line 12: `DesktopPreviewCard { panelPosition: "top" }` static.
  - Line 23: Bar position ComboBoxRow `["Top edge (Recommended)", "Bottom edge"]` (unbound).
  - Line 31: Bar style ComboBoxRow `["Floating Island with rounded corners", "Full width docked edge"]` (unbound).
  - Line 42: Bar height SliderRow `value: 36` (unbound).
  - Line 50: Autohide ComboBoxRow `["Always visible", "Smart Dodge (Hide on window overlap)", "Always autohide"]` (unbound).
  - Lines 63, 70, 77, 84, 91: 5 module SwitchRows with hardcoded `checked: true`.
  - Line 103: Notification banner anchor ComboBoxRow `["Top Right (Default)", "Top Left", "Bottom Right", "Bottom Left"]` (unbound).
  - Line 111: Volume / Brightness OSD style ComboBoxRow `["Compact pill near bar", "Large centered overlay card"]` (unbound).
- **Required C++ Architecture**:
  - Create `ShellConfigModel` (`src/core/ShellConfigModel.h/cpp`), registered in `Quasar.Core`.
  - Expose and bind:
    - `panelPosition` (`desktop.panel.position`: "top" | "bottom")
    - `panelFloating` (`desktop.panel.floating`: bool)
    - `panelHeight` (`desktop.panel.height`: int 28..64)
    - `panelAutoHide` (`desktop.panel.autoHide`: bool / enum)
    - `activeModules` (`desktop.panel.modules`: list of strings)
    - Module toggles: `showWorkspaces`, `showWindowTitle`, `showMediaPlayer`, `showClock`, `showTray`
    - `notificationPosition` (`desktop.notifications.position`: "topRight" | "topLeft" | "bottomRight" | "bottomLeft")
    - `osdStyle` (`desktop.osd.style`: "compact" | "large")
  - Broadcasts changes over D-Bus (`DBusNotifier`) so Quickshell updates instantly without restart.
  - Bind `DesktopPreviewCard` and all controls in `ShellSurfacesPage.qml`.

---

### 4.7 R7: Effects, Blur & Window Animations (`EffectsPage.qml` + `HyprlandEffectsModel`)
- **File**: `src/app/qml/pages/EffectsPage.qml` (172 lines)
- **Current State & Mock Stubs**:
  - Line 12: `DesktopPreviewCard { cornerRadius: cornerRadiusSlider.value }` (local state only).
  - Line 27: Corner rounding radius SliderRow `value: 12` (unbound).
  - Line 38: Window gaps (Inner) SliderRow `value: 6` (unbound).
  - Line 49: Screen gaps (Outer) SliderRow `value: 12` (unbound).
  - Line 62: Hardware Kawase blur SwitchRow `checked: true` (unbound).
  - Line 72: Blur intensity (Passes) SliderRow `value: 3` (unbound).
  - Line 83: Active window opacity SliderRow `value: 100` (unbound).
  - Line 94: Inactive window opacity SliderRow `value: 94` (unbound).
  - Line 107: Motion curve preset ComboBoxRow with hardcoded array:
    `["Emphasized Fluent (0.05, 0.9, 0.1, 1.05)", "Smooth Apple iOS (0.25, 1.0, 0.5, 1.0)", "Snappy Gaming (0.1, 0.9, 0.2, 1.0)", "Bouncy Spring (0.34, 1.56, 0.64, 1.0)"]` (unbound).
  - Line 118: Animation speed multiplier SliderRow `value: 1.0` (unbound).
- **Required C++ Architecture**:
  - Create `HyprlandEffectsModel` (`src/core/HyprlandEffectsModel.h/cpp`), registered in `Quasar.Core`.
  - Expose and bind:
    - `cornerRadius` (`appearance.cornerRadius`: 0..32)
    - `gapsIn` (`windowManager.gapsIn`: 0..32)
    - `gapsOut` (`windowManager.gapsOut`: 0..48)
    - `blurEnabled` (`appearance.effects.blurEnabled`: bool)
    - `blurPasses` (`appearance.effects.blurPasses`: 1..6)
    - `blurSize` (`appearance.effects.blurSize`: 1..24)
    - `shadowsEnabled` (`appearance.effects.shadows`: bool)
    - `shadowRange` (`appearance.effects.shadowRange`: 0..60)
    - `opacityActive` (`appearance.effects.opacityActive`: 0.5..1.0)
    - `opacityInactive` (`appearance.effects.opacityInactive`: 0.5..1.0)
    - `animationsEnabled` (`windowManager.animations.enabled`: bool)
    - `animationSpeedMultiplier` (`windowManager.animations.speedMultiplier`: 0.1..3.0)
    - `animationCurve` (`windowManager.animations.curve`: "emphasized" | "smooth" | "snappy" | "bouncy")
  - Real-time IPC dispatch: writes to `SettingsStore` AND sends direct `hyprctl keyword decoration:...` commands for zero-latency live visual feedback.

---

### 4.8 R8: Lock Screen Configuration (`LockScreenPage.qml` + `HyprlockConfigModel`)
- **File**: `src/app/qml/pages/LockScreenPage.qml` (236 lines)
- **Current State & Mock Stubs**:
  - Static simulated lock screen preview.
  - Lines 115-174: Engine selection buttons (`btnHyprlock` vs `btnQuickshell`) only toggle local QML booleans.
  - Line 186: Background ComboBoxRow `["Current Wallpaper with Blur (Recommended)", "Custom Lock Wallpaper Image", "Solid Dimmed Surface"]` (unbound).
  - Line 197: Wallpaper blur amount SliderRow `value: 8` (unbound).
  - Lines 205, 212, 219: Clock, Media player, and Caps Lock switches hardcoded `checked: true`.
  - Line 231: Security timers ComboBoxRow `["5 minutes", "10 minutes (Default)", "15 minutes", "30 minutes", "Never"]` (unbound).
- **Required C++ Architecture**:
  - Create `HyprlockConfigModel` (`src/core/HyprlockConfigModel.h/cpp`), registered in `Quasar.Core`.
  - Expose and bind:
    - `engine` (`desktop.lockScreen.engine`: "hyprlock" | "quickshell")
    - `backgroundMode` (`desktop.lockScreen.backgroundMode`: "wallpaperBlur" | "customImage" | "solidColor")
    - `customImagePath` (`desktop.lockScreen.customImagePath`)
    - `blurAmount` (`desktop.lockScreen.blurAmount`: 0..20)
    - `showClock` (`desktop.lockScreen.showClock`: bool)
    - `showDate` (`desktop.lockScreen.showDate`: bool)
    - `showMedia` (`desktop.lockScreen.showMedia`: bool)
    - `showCapsLock` (`desktop.lockScreen.showCapsLock`: bool)
    - `idleLockMinutes` (`desktop.lockScreen.idleLockMinutes`: int, 0=Never)
  - Config generation:
    - Writes `~/.config/hypr/hyprlock.conf` (or `quasar-hyprlock.conf` sourced by hyprlock).
    - Updates `~/.config/hypr/hypridle.conf` for inactivity timeouts.
  - Action `testLock()`: safely invokes `hyprlock` or `loginctl lock-session`.

---

## 5. Security & Input Sanitization Requirements

All external tool invocations (`QProcess`) must adhere to strict security invariants:
1. **No Raw Shell Interpolation**:
   - Never use `sh -c "command " + arg` or `bash -c`.
   - Always use argument lists: `QProcess::start("program", QStringList{arg1, arg2})` or `QProcess::startDetached`.
2. **Argument Validation**:
   - Colors: regex validate `^#[0-9A-Fa-f]{6}$` before passing to `matugen` or Hyprland.
   - File Paths: validate existence, resolve absolute path, ensure within allowed directories.
   - Numbers: bound within strict minimum/maximum ranges with `qBound()`.
   - Strings (font names, theme names): validate character sets (alphanumeric, spaces, dashes, dots, underscores).
3. **Graceful Degradation**:
   - If `matugen`, `swww`, `hyprlock`, or `hypridle` are not installed, models must not crash or hang. They must check tool availability (`QStandardPaths::findExecutable`), log warnings, and fall back cleanly.

---

## 6. Schema & Defaults Extension Plan

The following keys need to be added to `src/core/data/schema.json` and `src/core/data/defaults.json`:

```json
{
  "appearance.iconTheme": "Papirus-Dark",
  "appearance.cursorTheme": "Bibata-Modern-Classic",
  "appearance.contrastLevel": "standard",
  "appearance.colorizeBorders": true,
  "appearance.colorizePanels": true,
  "desktop.panel.floating": true,
  "desktop.panel.autoHide": "none",
  "desktop.osd.style": "compact",
  "desktop.lockScreen.engine": "hyprlock",
  "desktop.lockScreen.backgroundMode": "wallpaperBlur",
  "desktop.lockScreen.customImagePath": "",
  "desktop.lockScreen.blurAmount": 8,
  "desktop.lockScreen.showDate": true,
  "desktop.lockScreen.showMedia": true,
  "desktop.lockScreen.showCapsLock": true
}
```

---

## 7. Automated Testing Architecture (`tests/`)

Create a dedicated `tests/` directory with `CTest` integration in CMake:
- `tests/CMakeLists.txt`:
  - `find_package(Qt6 REQUIRED COMPONENTS Test)`
  - Executables:
    1. `test_settings_store`: Verify loading, layering, debounce, atomic persistence, undo/redo.
    2. `test_theme_manager`: Verify builtin loading, custom theme creation, import/export, atomic application.
    3. `test_wallpaper_model`: Verify folder scanning, image metadata extraction, thumbnail cache integration.
    4. `test_color_palette_model`: Verify color parsing, contrast calculations, matugen execution safety.
    5. `test_font_config_model`: Verify font family discovery, categorization (sans vs monospace), hinting/size updates.
    6. `test_icon_theme_model`: Verify XDG icon/cursor theme parsing, size validation.
    7. `test_shell_config_model`: Verify module list mutations, panel property bindings, D-Bus broadcast triggers.
    8. `test_hyprland_effects_model`: Verify Hyprland config snippet rendering, bounds checking, bezier parsing.
    9. `test_hyprlock_config_model`: Verify hyprlock.conf and hypridle.conf generation and parser safety.

---

## 8. Summary of Specialist Deliverables & Recommended Next Steps

1. **Schema & Defaults Update**:
   - Update `src/core/data/defaults.json` and `schema.json` with all required personalization keys.
2. **C++ Models Implementation**:
   - Implement `ColorPaletteModel`, `FontConfigModel`, `IconThemeModel`, `ShellConfigModel`, `HyprlandEffectsModel`, and `HyprlockConfigModel` in `src/core/`.
   - Update `src/core/CMakeLists.txt` to include new sources and register them in `Quasar.Core`.
3. **QML Refactoring**:
   - Update `ColorsPage.qml`, `FontsPage.qml`, `CursorsPage.qml`, `ShellSurfacesPage.qml`, `EffectsPage.qml`, and `LockScreenPage.qml` to bind directly to the new C++ models, eliminating all hardcoded mock arrays and unbound controls.
   - Refine `ThemesPage.qml` and `WallpaperPage.qml` for live daemon triggers.
4. **Automated Test Suite**:
   - Add `tests/` directory with QtTest unit tests for every model and backend translator.
5. **Adversarial Verification & End-to-End Testing**:
   - Run compilation checks (`cmake --build build -j$(nproc)`).
   - Run unit test suite (`ctest --test-dir build --output-on-failure`).
   - Run deep-link page sweep and runtime QML error checks.

