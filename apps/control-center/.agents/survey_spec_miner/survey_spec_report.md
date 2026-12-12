# Personalization Specification Mining Report
**Quasar Control Center — Personalization Module (8 Pages & Backend Contracts)**
**Author**: Personalization Specification Miner
**Date**: 2026-09-02
**Target Workspace**: `/home/example/quasar-control-center`

---

## Executive Summary

This specification report delivers an exhaustive audit and contract definition for all **8 Personalization pages** in the Quasar Control Center:
1. **ThemesPage.qml** (`ThemeManager` / `Themes` singleton)
2. **WallpaperPage.qml** (`WallpaperModel` + `ThumbnailCache`)
3. **ColorsPage.qml** (`ColorPaletteModel` + `matugen` / Dynamic Material You)
4. **FontsPage.qml** (`FontConfigModel` + `fontconfig` / `gsettings` / XSettings)
5. **CursorsPage.qml** (`IconThemeModel` + XDG Cursor/Icon themes / `hyprctl setcursor`)
6. **ShellSurfacesPage.qml** (`ShellConfigModel` + Quickshell LayerShell IPC)
7. **EffectsPage.qml** (`HyprlandEffectsModel` + `HyprlandBackend` decorations/animations)
8. **LockScreenPage.qml** (`HyprlockConfigModel` + `hyprlock` / `hypridle` generators)

The report establishes exact UI control hierarchies, C++ model APIs (roles, properties, signals, slots, invokable methods), persistent JSON schema keys & default values, live desktop integration mechanics, and failure modes / negative test scenarios.

---

## Features Discovered

| # | Category | Feature | Description | Inputs | Outputs | Error Behavior | Discovered Via |
|---|----------|---------|-------------|--------|---------|----------------|----------------|
| 1 | Themes | Theme Preset Gallery | GridView browsing built-in and user themes with live preview cards | User selection, folder scan | Model list with accent, surface, isDark, isBuiltin roles | Invalid JSON themes skipped with warning | `ThemesPage.qml`, `ThemeManager.cpp` |
| 2 | Themes | Theme Apply Transaction | Atomic application of all 21 owned theme settings in a single undoable transaction | `themeId` string | `SettingsStore::setMany`, `DBusNotifier::notifyThemeApplied` | Missing theme emits `error` signal | `ThemeManager.cpp:261` |
| 3 | Themes | Save Current as Theme | Snapshot all 21 owned appearance settings into `~/.config/quasar/themes/<id>.json` | `name`, `author` | Generated JSON file, refreshed model, updated `appearance.theme` | Empty name emits `error` signal | `ThemeManager.cpp:312` |
| 4 | Themes | Import / Export Theme | Import external `.json` theme bundle or export existing theme to target file path | File URL string | Saved/imported theme JSON file | Corrupted JSON emits `error` with parse reason | `ThemeManager.cpp:358, 393` |
| 5 | Themes | Delete User Theme | Remove custom user `.json` theme from disk | `themeId` string | File deleted, model updated, `appearance.theme` reset if active | Attempt to delete built-in emits error | `ThemeManager.cpp:421` |
| 6 | Wallpaper | Live Wallpaper Gallery | GridView displaying wallpapers from user-configured folders with lazy thumbnailing | Folder paths, image files | Model list with thumbUrl, resolution, size, modified | Missing folders skipped silently | `WallpaperPage.qml`, `WallpaperModel.cpp` |
| 7 | Wallpaper | Multi-Monitor Wallpaper | Assign individual wallpapers per output screen or global wallpaper across all monitors | Monitor name, file path | `desktop.wallpaper.path` or `desktop.wallpaper.perMonitor[monitor]` | Off-session falls back to default monitor | `WallpaperPage.qml:49`, `HyprlandBackend.cpp:378` |
| 8 | Wallpaper | Live Daemon Transition | Immediate live wallpaper update via `swww` with configurable transition effects | Path, transition type, duration (ms) | Spawned `swww img` process | Missing `swww` logged; setting persisted | `HyprlandBackend.cpp:378` |
| 9 | Wallpaper | Wallpaper Slideshow | Automatic rotation of wallpapers from configured folder on interval timer with shuffle | Folder path, interval minutes, shuffle toggle | Background timer triggers `applyWallpaper` | Empty folder disables slideshow | `WallpaperPage.qml:310`, `defaults.json:94` |
| 10 | Colors | Material You Dynamic Colors | Extract color palette from active wallpaper using `matugen` CLI tool | Wallpaper image path, contrast level | Harmonized JSON color palette & tokens | Missing `matugen` falls back to Qt tinting | `ColorsPage.qml:23`, `SystemInfo.cpp:465` |
| 11 | Colors | Curated Accent Palette | Curated preset color swatches (Emerald, Sapphire, Violet, Rose, Amber, Sunset, Crimson, Cyan) | User swatch tap | Sets `appearance.accentColor`, runs `matugen color hex` | Invalid hex rejected by validator | `ColorsPage.qml:51` |
| 12 | Colors | Custom HEX Accent | Arbitrary 24-bit/32-bit HEX color selection via ColorDialog | Hex color string | `appearance.accentColor`, `appearance.accentSource: "custom"` | Malformed string clamped or rejected | `ColorsPage.qml:86`, `ThemesPage.qml:167` |
| 13 | Colors | Color Application Scopes | Toggles to colorize Hyprland active window borders and Quickshell docks/surfaces | Booleans: `colorizeBorders`, `colorizeShell` | Updates border colors and shell surface CSS wash | Defaults to active state | `ColorsPage.qml:97` |
| 14 | Fonts | System Font Scanning | Discovers installed interface and monospace fonts via `QFontDatabase` and `fontconfig` | System font directories | Populated ComboBox lists for UI and Monospace fonts | Unreadable fonts ignored | `FontsPage.qml:62`, `main.cpp:30` |
| 15 | Fonts | Typography Live Preview | Interactive sample card rendering headline, body text, and monospace code in real time | Font family, size, hinting | Rendered QML text elements | Fallback font used if family missing | `FontsPage.qml:10` |
| 16 | Fonts | Font Rendering & Hinting | Configure base font size (9-15pt), subpixel antialiasing, and hinting quality | Point size integer, hinting mode enum | Updates `fonts.conf`, `gsettings`, XSettings | Extreme values clamped to safe bounds | `FontsPage.qml:80`, `defaults.json:15` |
| 17 | Cursors | Icon Theme Selection | Select system-wide icon theme with visual preview strip | Icon theme name string | `appearance.iconTheme`, GTK/XSettings sync | Missing theme falls back to `hicolor` | `CursorsPage.qml:12` |
| 18 | Cursors | Cursor Theme & Live Scale | Select cursor theme and pixel scale (16-48px) with live compositor update | Theme name, size (px) | `hyprctl setcursor <theme> <size>`, `~/.icons/default` | Off-session writes config only | `CursorsPage.qml:59`, `SystemInfo.cpp:460` |
| 19 | Cursors | Pointer Hover Test Target | Interactive interactive surface verifying pointer appearance and shape | Mouse hover event | Dynamic hand/pointer cursor shape | No error condition | `CursorsPage.qml:91` |
| 20 | Shell | Top Bar Edge & Style | Configure bar position (top/bottom), style (floating island / docked), height (32-52px) | Enums: position, style, height | LayerShell edge anchor & exclusive margins | Invalid heights clamped | `ShellSurfacesPage.qml:16` |
| 21 | Shell | Modular Bar Components | Toggle individual bar modules: Workspaces, Window Title, Media Controller, Clock, Tray | Module boolean toggles | `desktop.panel.modules` array updated | Empty array renders minimal spacer | `ShellSurfacesPage.qml:56` |
| 22 | Shell | OSD & Notification Anchors| Configure toast popup screen corner (topRight, topLeft, etc.) and volume OSD style | Anchor enum, style enum | Quickshell popup placement coordinates | Unknown corner falls back to topRight | `ShellSurfacesPage.qml:96` |
| 23 | Effects | Window Geometry & Gaps | Slider controls for window corner rounding (0-24px), inner gaps (0-20px), outer gaps (0-32px)| Integer pixels | `~/.config/hypr/quasar-generated.conf` | Rapid drag coalesced (150ms) | `EffectsPage.qml:16`, `HyprlandBackend.cpp:169` |
| 24 | Effects | GPU Kawase Blur & Opacity | Hardware dual-filtering blur toggle, pass count (1-5), active & inactive window opacity | Booleans, integers, opacity % | Hyprland decoration blur/opacity block | Pass count clamped to avoid GPU OOM | `EffectsPage.qml:55`, `HyprlandBackend.cpp:212` |
| 25 | Effects | Window Animation Physics | Configure motion easing Bezier curves (Fluent, iOS, Gaming, Spring) and speed multiplier | Curve preset enum, multiplier float | Hyprland `bezier` & `animation` definitions | Multiplier clamped >= 0.1 | `EffectsPage.qml:100`, `HyprlandBackend.cpp:231` |
| 26 | Effects | Live Animation Easing Test | Trigger interactive test box bounce displaying real-time physics curve | Click event | QML `NumberAnimation` bounce execution | No error condition | `EffectsPage.qml:122` |
| 27 | Lock Screen | Lock Engine Selection | Choose between native `hyprlock` compositor locker or Quickshell QML locker | Engine enum ("hyprlock" / "quickshell") | `desktop.lockScreen.engine` setting | Uninstalled engine flagged in UI | `LockScreenPage.qml:106` |
| 28 | Lock Screen | Lock Background & Blur | Background backdrop mode (Current Wallpaper, Custom Image, Solid) and privacy blur | Mode enum, blur radius (px), image path | Generated `hyprlock.conf` background block | Missing image falls back to dark solid | `LockScreenPage.qml:178` |
| 29 | Lock Screen | Lock Widgets & Badges | Toggle big clock & date, media player widget, and Caps Lock warning indicator | Booleans: `showClock`, `showMedia`, `showCapsLock`| Generated `hyprlock.conf` widget sections | Defaults to enabled | `LockScreenPage.qml:201` |
| 30 | Lock Screen | Idle Lock Timers | Inactivity timeout configuration (5, 10, 15, 30 min, Never) driving `hypridle` | Duration minutes integer | Generated `hypridle.conf` timeout listeners | "Never" removes idle lock rule | `LockScreenPage.qml:224` |

---

## Detailed Page-by-Page Specifications

### Page 1: ThemesPage.qml (`ThemeManager`)

#### UI Control Hierarchy
```
PageScaffold (id: page)
├── RowLayout (Header)
│   ├── Text (count summary label: "%1 themes available")
│   ├── Button ("Import…", triggers importDialog.open())
│   └── Button ("Save current…", triggers saveDialog.open())
├── SettingsGroup ("Themes")
│   └── GridView (id: grid, model: Themes)
│       └── Delegate: ThemeCard
│           ├── Roles: themeId, name, author, accent, surface, isDark, isBuiltin, isCurrent
│           ├── onClicked -> Themes.apply(themeId)
│           ├── onExportRequested -> exportDialog.open()
│           └── onDeleteRequested -> deleteDialog.open()
├── SettingsGroup ("Fine tuning")
│   ├── SettingRow ("Colour scheme", ComboBox: ["dark", "light", "auto"])
│   ├── SettingRow ("Accent colour", Swatch Rectangle + TapHandler -> colorDialog.open())
│   └── SliderRow ("Corner radius", range: 0-20 px, stepSize: 1)
├── ColorDialog (id: colorDialog, onAccepted: updates accentColor & sets accentSource="custom")
├── FileDialog (id: importDialog, title: "Import a theme", nameFilters: ["*.json"])
├── FileDialog (id: exportDialog, title: "Export theme", fileMode: SaveFile, nameFilters: ["*.json"])
├── Dialog (id: saveDialog, modal, title: "Save current appearance as a theme", TextField: nameField)
└── Dialog (id: deleteDialog, modal, title: "Delete theme", standardButtons: Yes | Cancel)
```

#### C++ Model Contract (`ThemeManager` Singleton / QML `Themes`)
- **QML URI**: `Quasar.Core`, Name: `Themes` (Singleton `ThemeManager::global()`)
- **Properties**:
  - `int count` (READ rowCount NOTIFY countChanged)
  - `QString currentThemeId` (READ currentThemeId NOTIFY currentThemeChanged)
- **Model Roles**:
  - `ThemeIdRole` (`themeId`, `QString`): Unique slug ID (e.g. `"carbon"`)
  - `NameRole` (`name`, `QString`): Human-readable title (e.g. `"Carbon"`)
  - `AuthorRole` (`author`, `QString`): Creator string
  - `DescriptionRole` (`description`, `QString`): Summary text
  - `AccentRole` (`accent`, `QColor`/`QString`): Hex accent code (e.g. `"#8AB4F8"`)
  - `SurfaceRole` (`surface`, `QString`): Background surface preview color
  - `IsDarkRole` (`isDark`, `bool`): True if dark scheme
  - `IsBuiltinRole` (`isBuiltin`, `bool`): True if hardcoded built-in (cannot delete)
  - `IsCurrentRole` (`isCurrent`, `bool`): True if active in `appearance.theme`
  - `FilePathRole` (`filePath`, `QString`): Path to JSON file on disk
  - `WallpaperRole` (`wallpaper`, `QString`): Optional bundled wallpaper path
  - `KeyCountRole` (`keyCount`, `int`): Count of overridden keys in bundle
- **Signals**:
  - `countChanged()`
  - `currentThemeChanged()`
  - `themeApplied(const QString &themeId)`
  - `error(const QString &message)`
- **Methods (Q_INVOKABLE)**:
  - `bool apply(const QString &themeId)`
  - `QString saveCurrentAs(const QString &name, const QString &author = {})`
  - `QString importTheme(const QString &fileUrl)`
  - `bool exportTheme(const QString &themeId, const QString &fileUrl)`
  - `bool removeTheme(const QString &themeId)`
  - `void reload()`

#### Persistent JSON Keys & Defaults
| Key Path | Type | Default Value | Description |
|----------|------|---------------|-------------|
| `appearance.theme` | string | `"quasar"` | Active theme identifier |
| `appearance.colorScheme` | string | `"dark"` | Color scheme mode (`"dark"`, `"light"`, `"auto"`) |
| `appearance.accentSource` | string | `"wallpaper"` | Origin of accent (`"wallpaper"`, `"custom"`) |
| `appearance.accentColor` | string | `"#7CD9A2"` | Active accent HEX color |
| `appearance.cornerRadius` | integer | `12` | Window & surface corner rounding radius (px) |

#### Live Desktop Actions
1. `Themes.apply(themeId)` constructs an atomic transaction containing all 21 owned appearance/windowManager keys.
2. `SettingsController::commitTransaction()` applies values to `SettingsStore` in-memory state and schedules a 400ms debounced atomic disk write.
3. `DBusNotifier` emits `org.quasar.Settings1.ThemeApplied(themeId)` on D-Bus.
4. Quickshell catches signal and restyles all shell surfaces without desktop restart.
5. `HyprlandBackend` writes `~/.config/hypr/quasar-generated.conf` and runs `hyprctl reload`.

---

### Page 2: WallpaperPage.qml (`WallpaperModel`)

#### UI Control Hierarchy
```
PageScaffold (id: page)
├── PreviewSurface (aspect: 21/9, wallpaper: effectivePath, caption: path or "No wallpaper set")
├── RowLayout (Monitor Selector, visible if screens.length > 1)
│   ├── Repeater (model: screens -> checkable Button for each monitor)
│   └── Text ("Per-monitor wallpapers" / "One wallpaper on all monitors")
├── SettingsGroup ("Display")
│   ├── SettingRow ("Fit", ComboBox: ["cover", "contain", "stretch", "tile", "center"])
│   ├── SettingRow ("Transition", ComboBox: ["none", "fade", "wipe", "grow"])
│   └── SliderRow ("Transition length", range: 0-2000 ms, stepSize: 50, suffix: " ms")
├── SettingsGroup ("Gallery")
│   ├── Empty State Rectangle (visible when count == 0, button "Add folder…")
│   ├── GridView (id: grid, model: WallpaperModel)
│   │   └── Delegate: WallpaperTile
│   │       ├── Roles: path, thumbUrl, displayName, resolution, isCurrent
│   │       ├── onClicked -> page.applyWallpaper(path)
│   │       └── onPreviewRequested -> previewDialog.open()
│   ├── Flow (Folder chips with "✕" delete TapHandler)
│   └── RowLayout
│       ├── Button ("Add folder…", opens addFolderDialog)
│       ├── Button ("Choose image…", opens pickImageDialog)
│       └── Text (Thumbnail progress: "Preparing N thumbnail(s)…")
├── SettingsGroup ("Slideshow")
│   ├── SwitchRow ("Rotate wallpapers", checked: slideshowOn)
│   ├── SettingRow ("Slideshow folder", Button: "Choose…", opens slideshowFolderDialog)
│   ├── SliderRow ("Change every", range: 1-480 min, stepSize: 1, suffix: " min")
│   └── SwitchRow ("Shuffle", checked: slideshowRnd)
├── FolderDialog (addFolderDialog)
├── FolderDialog (slideshowFolderDialog)
├── FileDialog (pickImageDialog, nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp *.avif *.jxl)"])
└── Dialog (previewDialog, full-screen Image + "Set as wallpaper" button)
```

#### C++ Model Contract (`WallpaperModel`)
- **QML URI**: `Quasar.Core`, Name: `WallpaperModel` (Instantiable QML element)
- **Properties**:
  - `QStringList folders` (READ/WRITE NOTIFY foldersChanged)
  - `QString currentPath` (READ/WRITE NOTIFY currentPathChanged)
  - `int count` (READ rowCount NOTIFY countChanged)
  - `bool scanning` (READ scanning NOTIFY scanningChanged)
- **Model Roles**:
  - `PathRole` (`path`, `QString`): Absolute local file path
  - `FileUrlRole` (`fileUrl`, `QString`): `file://` URL string
  - `ThumbUrlRole` (`thumbUrl`, `QString`): Local thumbnail image path from `ThumbnailCache`
  - `DisplayNameRole` (`displayName`, `QString`): File base name without extension
  - `FolderRole` (`folder`, `QString`): Parent directory path
  - `ResolutionRole` (`resolution`, `QString`): Header-read dimensions (e.g. `"3840 × 2160"`)
  - `FileSizeRole` (`fileSize`, `qint64`): File size in bytes
  - `ModifiedRole` (`modified`, `QDateTime`): Last modified timestamp
  - `IsCurrentRole` (`isCurrent`, `bool`): True if currently active wallpaper
  - `ExtensionRole` (`extension`, `QString`): Lowercase file extension (e.g. `"png"`)
- **Signals**:
  - `foldersChanged()`
  - `currentPathChanged()`
  - `countChanged()`
  - `scanningChanged()`
- **Methods (Q_INVOKABLE)**:
  - `void refresh()`
  - `int indexOf(const QString &path) const`
  - `static QString toLocalPath(const QString &url)`
  - `static QStringList nameFilters()`

#### Persistent JSON Keys & Defaults
| Key Path | Type | Default Value | Description |
|----------|------|---------------|-------------|
| `desktop.wallpaper.mode` | string | `"single"` | Mode: `"single"` or `"perMonitor"` |
| `desktop.wallpaper.path` | string | `""` | Active wallpaper image path |
| `desktop.wallpaper.fillMode` | string | `"cover"` | Scaling mode: `"cover"`, `"contain"`, `"stretch"`, `"tile"`, `"center"` |
| `desktop.wallpaper.transition` | string | `"fade"` | Transition effect: `"none"`, `"fade"`, `"wipe"`, `"grow"` |
| `desktop.wallpaper.transitionMs` | integer | `450` | Transition duration in milliseconds (0-2000) |
| `desktop.wallpaper.folders` | array[string] | `[]` | List of scanned wallpaper folders |
| `desktop.wallpaper.perMonitor` | object | `{}` | Map of monitor output name -> wallpaper path |
| `desktop.wallpaper.slideshow.enabled` | boolean | `false` | Enable automatic slideshow rotation |
| `desktop.wallpaper.slideshow.folder` | string | `""` | Folder path containing slideshow images |
| `desktop.wallpaper.slideshow.intervalMinutes` | integer | `30` | Minutes between automatic wallpaper changes |
| `desktop.wallpaper.slideshow.shuffle` | boolean | `true` | Randomize order vs alphabetical |

#### Live Desktop Actions
1. `applyWallpaper(path)` sets `desktop.wallpaper.path` (or `desktop.wallpaper.perMonitor`).
2. Calls `HyprlandBackend::applyWallpaper(path, output)`.
3. Spawns `swww img --transition-type <type> --transition-duration <sec> <path>` (targeting specific monitor output if in perMonitor mode).
4. If `appearance.accentSource` is `"wallpaper"`, triggers matugen extraction in background.

---

### Page 3: ColorsPage.qml (`ColorPaletteModel`)

#### UI Control Hierarchy
```
PageScaffold (id: page)
├── DesktopPreviewCard (accentColor: Theme.primary)
├── SettingsGroup ("Accent color source")
│   ├── ComboBoxRow ("Color generation mode", model: ["Dynamic (Material You from Wallpaper)", "Curated Accent Palette", "Custom HEX Color"])
│   └── ComboBoxRow ("Contrast level", model: ["Standard Contrast", "Medium Contrast", "High Contrast"])
├── SettingsGroup ("Curated accents")
│   └── Rectangle (height: 90)
│       └── RowLayout + Repeater (model: 8 Curated Swatches)
│           └── Delegate: AbstractButton (40x40 circle, sparkle icon when selected, onClicked -> sets accent & calls matugen)
└── SettingsGroup ("Color application")
    ├── SwitchRow ("Colorize window borders", checked: colorizeBorders)
    └── SwitchRow ("Colorize shell panels and dock", checked: colorizeShell)
```

#### C++ Model Contract (`ColorPaletteModel`)
- **QML URI**: `Quasar.Core`, Name: `ColorPaletteModel` (Singleton or Instantiable)
- **Properties**:
  - `QString accentColor` (READ/WRITE NOTIFY accentColorChanged)
  - `QString accentSource` (READ/WRITE NOTIFY accentSourceChanged: `"wallpaper"`, `"curated"`, `"custom"`)
  - `QString contrastLevel` (READ/WRITE NOTIFY contrastLevelChanged: `"standard"`, `"medium"`, `"high"`)
  - `bool colorizeBorders` (READ/WRITE NOTIFY colorizeBordersChanged)
  - `bool colorizeShell` (READ/WRITE NOTIFY colorizeShellChanged)
  - `QVariantList curatedSwatches` (READ CONSTANT)
  - `QVariantMap generatedPalette` (READ NOTIFY paletteGenerated)
  - `bool isGenerating` (READ NOTIFY isGeneratingChanged)
- **Signals**:
  - `accentColorChanged()`
  - `accentSourceChanged()`
  - `contrastLevelChanged()`
  - `colorizeBordersChanged()`
  - `colorizeShellChanged()`
  - `paletteGenerated()`
  - `isGeneratingChanged()`
  - `error(const QString &message)`
- **Methods (Q_INVOKABLE)**:
  - `void applyAccent(const QString &hexColor)`
  - `void generateFromWallpaper(const QString &wallpaperPath, const QString &contrast = "standard")`
  - `void setContrast(const QString &contrast)`
  - `void applyCustomHex(const QString &hexColor)`

#### Persistent JSON Keys & Defaults
| Key Path | Type | Default Value | Description |
|----------|------|---------------|-------------|
| `appearance.accentSource` | string | `"wallpaper"` | Source: `"wallpaper"`, `"curated"`, `"custom"` |
| `appearance.accentColor` | string | `"#7CD9A2"` | Hex accent color string |
| `appearance.contrast` | string | `"standard"` | Contrast mode: `"standard"`, `"medium"`, `"high"` |
| `windowManager.borderColorActive` | string | `"#7CD9A2"` | Hyprland active border color |
| `windowManager.borderColorInactive` | string | `"#39423D"` | Hyprland inactive border color |
| `appearance.colorizeBorders` | boolean | `true` | Apply accent to focused window borders |
| `appearance.colorizeShell` | boolean | `true` | Apply subtle accent tint to shell surfaces |

#### Live Desktop Actions
1. Selecting swatch or generating dynamic color executes `matugen color hex <hex>` or `matugen image <wallpaperPath> -c <contrast>`.
2. Updates `appearance.accentColor` and `windowManager.borderColorActive` in `SettingsStore`.
3. `HyprlandBackend` updates border colors and runs `hyprctl reload`.
4. `DBusNotifier` emits `org.quasar.Settings1.ColorsChanged` to update Quickshell color variables live.

---

### Page 4: FontsPage.qml (`FontConfigModel`)

#### UI Control Hierarchy
```
PageScaffold (id: page)
├── SettingsGroup ("Typography preview")
│   └── Rectangle (height: 130)
│       ├── Headline sample ("The quick brown fox jumps over the lazy dog", 18px DemiBold)
│       ├── Body sample ("Grumpy wizards make toxic brew... 1234567890 · $ € £ ¥")
│       └── Monospace code pill ("const render = (tree) => Hyprland.dispatch('exec', tree);")
├── SettingsGroup ("Font families")
│   ├── ComboBoxRow (id: uiFontCombo, "Interface font", model: installedUiFonts)
│   └── ComboBoxRow (id: monoFontCombo, "Monospace font", model: installedMonoFonts)
└── SettingsGroup ("Size & rendering")
    ├── SliderRow ("Base font size", range: 9-15 pt, stepSize: 1, suffix: " pt")
    └── ComboBoxRow ("Font hinting & antialiasing", model: ["Subpixel RGB (Slight hinting - Recommended)", "Grayscale (Medium hinting)", "Full hinting", "None"])
```

#### C++ Model Contract (`FontConfigModel`)
- **QML URI**: `Quasar.Core`, Name: `FontConfigModel` (Singleton or Instantiable)
- **Properties**:
  - `QString interfaceFont` (READ/WRITE NOTIFY interfaceFontChanged)
  - `QString monospaceFont` (READ/WRITE NOTIFY monospaceFontChanged)
  - `int fontSize` (READ/WRITE NOTIFY fontSizeChanged)
  - `QString hinting` (READ/WRITE NOTIFY hintingChanged: `"none"`, `"slight"`, `"medium"`, `"full"`)
  - `QString antialiasing` (READ/WRITE NOTIFY antialiasingChanged: `"rgba"`, `"grayscale"`, `"none"`)
  - `QStringList installedUiFonts` (READ NOTIFY fontsScanned)
  - `QStringList installedMonoFonts` (READ NOTIFY fontsScanned)
  - `QStringList allFonts` (READ NOTIFY fontsScanned)
  - `bool isScanning` (READ NOTIFY scanningChanged)
- **Signals**:
  - `interfaceFontChanged()`
  - `monospaceFontChanged()`
  - `fontSizeChanged()`
  - `hintingChanged()`
  - `antialiasingChanged()`
  - `fontsScanned()`
  - `scanningChanged()`
  - `error(const QString &message)`
- **Methods (Q_INVOKABLE)**:
  - `void scanFonts()`
  - `void applyFontSettings()`
  - `static QString fontSampleText(const QString &family)`

#### Persistent JSON Keys & Defaults
| Key Path | Type | Default Value | Description |
|----------|------|---------------|-------------|
| `appearance.font.interface` | string | `"Inter"` | Primary UI font family |
| `appearance.font.monospace` | string | `"JetBrainsMono Nerd Font"` | Fixed-width monospace font family |
| `appearance.font.sizePt` | integer | `10` | Base typography point size (7-18 pt) |
| `appearance.font.hinting` | string | `"slight"` | Hinting mode (`"none"`, `"slight"`, `"medium"`, `"full"`) |
| `appearance.font.antialiasing` | string | `"rgba"` | Subpixel rendering mode (`"rgba"`, `"grayscale"`, `"none"`) |

#### Live Desktop Actions
1. Writes font configuration to `~/.config/fontconfig/conf.d/99-quasar.conf`.
2. Sets GTK/GNOME settings via `gsettings set org.gnome.desktop.interface font-name '<font> <size>'` and `monospace-font-name '<mono> <size>'`.
3. Emits `org.quasar.Settings1.FontChanged` over D-Bus for Quickshell instant font family/size update.

---

### Page 5: CursorsPage.qml (`IconThemeModel`)

#### UI Control Hierarchy
```
PageScaffold (id: page)
├── SettingsGroup ("Icon theme")
│   ├── ComboBoxRow (id: iconCombo, "System icon pack", model: installedIconThemes)
│   └── Visual Preview Strip (RowLayout with Folders, Apps, System, Media icon badges)
└── SettingsGroup ("Cursor theme & size")
    ├── ComboBoxRow (id: cursorCombo, "Cursor theme", model: installedCursorThemes, onActivated -> setCursor)
    ├── SliderRow (id: cursorSizeSlider, "Cursor size", range: 16-48 px, stepSize: 8, suffix: " px", onMoved -> setCursor)
    └── Pointer Hover Test Area (Rectangle with MouseArea cursorShape: PointingHandCursor)
```

#### C++ Model Contract (`IconThemeModel`)
- **QML URI**: `Quasar.Core`, Name: `IconThemeModel` (Singleton or Instantiable)
- **Properties**:
  - `QString iconTheme` (READ/WRITE NOTIFY iconThemeChanged)
  - `QString cursorTheme` (READ/WRITE NOTIFY cursorThemeChanged)
  - `int cursorSize` (READ/WRITE NOTIFY cursorSizeChanged)
  - `QStringList installedIconThemes` (READ NOTIFY themesScanned)
  - `QStringList installedCursorThemes` (READ NOTIFY themesScanned)
  - `bool isScanning` (READ NOTIFY scanningChanged)
- **Signals**:
  - `iconThemeChanged()`
  - `cursorThemeChanged()`
  - `cursorSizeChanged()`
  - `themesScanned()`
  - `scanningChanged()`
  - `error(const QString &message)`
- **Methods (Q_INVOKABLE)**:
  - `void scanThemes()`
  - `void setCursor(const QString &theme, int size)`
  - `void setIconTheme(const QString &theme)`
  - `static QString themeIconPath(const QString &themeName, const QString &iconName)`

#### Persistent JSON Keys & Defaults
| Key Path | Type | Default Value | Description |
|----------|------|---------------|-------------|
| `appearance.iconTheme` | string | `"Papirus-Dark"` | Active system icon theme name |
| `appearance.cursorTheme` | string | `"Bibata-Modern-Classic"` | Active Wayland/X11 cursor theme name |
| `appearance.cursorSize` | integer | `24` | Cursor scale in pixels (16, 24, 32, 48) |
| `accessibility.cursorSize` | integer | `24` | Synced accessibility cursor size |

#### Live Desktop Actions
1. Executes `hyprctl setcursor <theme> <size>` for instant live cursor update under Hyprland.
2. Writes `~/.icons/default/index.theme` and `~/.config/gtk-3.0/settings.ini` (`gtk-cursor-theme-name`, `gtk-cursor-theme-size`, `gtk-icon-theme-name`).
3. Executes `gsettings set org.gnome.desktop.interface cursor-theme '<theme>'` and `icon-theme '<theme>'`.
4. Emits `org.quasar.Settings1.IconsChanged` across D-Bus.

---

### Page 6: ShellSurfacesPage.qml (`ShellConfigModel`)

#### UI Control Hierarchy
```
PageScaffold (id: page)
├── DesktopPreviewCard (panelPosition: bound to bar position)
├── SettingsGroup ("Top bar configuration")
│   ├── ComboBoxRow ("Bar position", model: ["Top edge (Recommended)", "Bottom edge"])
│   ├── ComboBoxRow ("Bar style", model: ["Floating Island with rounded corners", "Full width docked edge"])
│   ├── SliderRow ("Bar height", range: 32-52 px, stepSize: 2, suffix: " px")
│   └── ComboBoxRow ("Autohide behavior", model: ["Always visible", "Smart Dodge", "Always autohide"])
├── SettingsGroup ("Bar modules")
│   ├── SwitchRow ("Workspaces pager", checked: moduleWorkspaces)
│   ├── SwitchRow ("Active window title", checked: moduleWindowTitle)
│   ├── SwitchRow ("Media player mini controller", checked: moduleMedia)
│   ├── SwitchRow ("Clock & calendar", checked: moduleClock)
│   └── SwitchRow ("System status & tray", checked: moduleStatusTray)
└── SettingsGroup ("Overlay popups & OSD")
    ├── ComboBoxRow ("Notification banner anchor", model: ["Top Right (Default)", "Top Left", "Bottom Right", "Bottom Left"])
    └── ComboBoxRow ("Volume / Brightness OSD style", model: ["Compact pill near bar", "Large centered overlay card"])
```

#### C++ Model Contract (`ShellConfigModel`)
- **QML URI**: `Quasar.Core`, Name: `ShellConfigModel` (Singleton or Instantiable)
- **Properties**:
  - `QString barPosition` (READ/WRITE NOTIFY barPositionChanged: `"top"`, `"bottom"`)
  - `QString barStyle` (READ/WRITE NOTIFY barStyleChanged: `"floating"`, `"docked"`)
  - `int barHeight` (READ/WRITE NOTIFY barHeightChanged: 32-52)
  - `QString autohideMode` (READ/WRITE NOTIFY autohideModeChanged: `"never"`, `"dodge"`, `"always"`)
  - `bool moduleWorkspaces` (READ/WRITE NOTIFY moduleWorkspacesChanged)
  - `bool moduleWindowTitle` (READ/WRITE NOTIFY moduleWindowTitleChanged)
  - `bool moduleMedia` (READ/WRITE NOTIFY moduleMediaChanged)
  - `bool moduleClock` (READ/WRITE NOTIFY moduleClockChanged)
  - `bool moduleStatusTray` (READ/WRITE NOTIFY moduleStatusTrayChanged)
  - `QString notificationAnchor` (READ/WRITE NOTIFY notificationAnchorChanged: `"topRight"`, `"topLeft"`, `"bottomRight"`, `"bottomLeft"`)
  - `QString osdStyle` (READ/WRITE NOTIFY osdStyleChanged: `"compact"`, `"centered"`)
- **Signals**:
  - `barPositionChanged()`, `barStyleChanged()`, `barHeightChanged()`, `autohideModeChanged()`
  - `moduleWorkspacesChanged()`, `moduleWindowTitleChanged()`, `moduleMediaChanged()`, `moduleClockChanged()`, `moduleStatusTrayChanged()`
  - `notificationAnchorChanged()`, `osdStyleChanged()`
- **Methods (Q_INVOKABLE)**:
  - `void setModuleEnabled(const QString &moduleId, bool enabled)`
  - `void resetToDefaults()`

#### Persistent JSON Keys & Defaults
| Key Path | Type | Default Value | Description |
|----------|------|---------------|-------------|
| `desktop.panel.position` | string | `"top"` | Screen edge anchor (`"top"`, `"bottom"`) |
| `desktop.panel.style` | string | `"floating"` | Visual shape (`"floating"`, `"docked"`) |
| `desktop.panel.height` | integer | `36` | Bar thickness in pixels (32-52 px) |
| `desktop.panel.autoHide` | boolean | `false` | Autohide behavior toggle / mode |
| `desktop.panel.floating` | boolean | `true` | True if floating island styling |
| `desktop.panel.modules` | array[string] | `["workspaces", "window-title", "clock", "tray", "status"]` | Active module identifier list |
| `desktop.notifications.position` | string | `"topRight"` | Toast notification anchor corner |
| `desktop.osd.style` | string | `"compact"` | OSD style (`"compact"`, `"centered"`) |

#### Live Desktop Actions
1. Persists setting keys into `~/.config/quasar/settings.json`.
2. Emits `org.quasar.Settings1.SettingChanged` to running Quickshell process.
3. Quickshell dynamically updates LayerShell anchors and exclusive margins on Hyprland outputs without restart.

---

### Page 7: EffectsPage.qml (`HyprlandEffectsModel`)

#### UI Control Hierarchy
```
PageScaffold (id: page)
├── DesktopPreviewCard (cornerRadius: cornerRadiusSlider.value)
├── SettingsGroup ("Window geometry")
│   ├── SliderRow (id: cornerRadiusSlider, "Corner rounding radius", range: 0-24 px, stepSize: 2)
│   ├── SliderRow ("Window gaps (Inner)", range: 0-20 px, stepSize: 1)
│   └── SliderRow ("Screen gaps (Outer)", range: 0-32 px, stepSize: 2)
├── SettingsGroup ("Glassmorphism & blur")
│   ├── SwitchRow ("Hardware Kawase blur", checked: blurEnabled)
│   ├── SliderRow ("Blur intensity (Passes)", range: 1-5 passes, stepSize: 1)
│   ├── SliderRow ("Active window opacity", range: 70-100%, stepSize: 2)
│   └── SliderRow ("Inactive window opacity", range: 60-100%, stepSize: 2)
└── SettingsGroup ("Animation & motion physics")
    ├── ComboBoxRow ("Motion curve preset", model: ["Emphasized Fluent", "Smooth Apple iOS", "Snappy Gaming", "Bouncy Spring"])
    ├── SliderRow ("Animation speed multiplier", range: 0.5-2.0x, stepSize: 0.1)
    ├── SettingRow ("Test animation transition", Button: "Trigger test bounce")
    └── Animation Preview Box (Rectangle with NumberAnimation test bounce)
```

#### C++ Model Contract (`HyprlandEffectsModel`)
- **QML URI**: `Quasar.Core`, Name: `HyprlandEffectsModel` (Singleton or Instantiable)
- **Properties**:
  - `int cornerRadius` (READ/WRITE NOTIFY cornerRadiusChanged: 0-32)
  - `int gapsIn` (READ/WRITE NOTIFY gapsInChanged: 0-40)
  - `int gapsOut` (READ/WRITE NOTIFY gapsOutChanged: 0-60)
  - `bool blurEnabled` (READ/WRITE NOTIFY blurEnabledChanged)
  - `int blurPasses` (READ/WRITE NOTIFY blurPassesChanged: 1-6)
  - `int blurSize` (READ/WRITE NOTIFY blurSizeChanged: 1-24)
  - `double opacityActive` (READ/WRITE NOTIFY opacityActiveChanged: 0.5-1.0)
  - `double opacityInactive` (READ/WRITE NOTIFY opacityInactiveChanged: 0.5-1.0)
  - `bool animationsEnabled` (READ/WRITE NOTIFY animationsEnabledChanged)
  - `QString animationCurve` (READ/WRITE NOTIFY animationCurveChanged: `"emphasized"`, `"smooth"`, `"snappy"`, `"bouncy"`)
  - `double animationSpeed` (READ/WRITE NOTIFY animationSpeedChanged: 0.1-3.0)
  - `bool shadowsEnabled` (READ/WRITE NOTIFY shadowsEnabledChanged)
  - `int shadowRange` (READ/WRITE NOTIFY shadowRangeChanged: 0-60)
- **Signals**:
  - `cornerRadiusChanged()`, `gapsInChanged()`, `gapsOutChanged()`, `blurEnabledChanged()`, `blurPassesChanged()`, `blurSizeChanged()`
  - `opacityActiveChanged()`, `opacityInactiveChanged()`, `animationsEnabledChanged()`, `animationCurveChanged()`, `animationSpeedChanged()`
  - `shadowsEnabledChanged()`, `shadowRangeChanged()`
- **Methods (Q_INVOKABLE)**:
  - `void testAnimation()`
  - `void resetToDefaults()`

#### Persistent JSON Keys & Defaults
| Key Path | Type | Default Value | Description |
|----------|------|---------------|-------------|
| `appearance.cornerRadius` | integer | `12` | Window corner radius in pixels (0-32) |
| `windowManager.gapsIn` | integer | `6` | Inner window gaps in pixels (0-40) |
| `windowManager.gapsOut` | integer | `12` | Outer screen margins in pixels (0-60) |
| `appearance.effects.blurEnabled` | boolean | `true` | Enable GPU dual-filtering Kawase blur |
| `appearance.effects.blurPasses` | integer | `3` | Blur iteration passes (1-6) |
| `appearance.effects.blurSize` | integer | `8` | Blur sampling radius (1-24) |
| `appearance.effects.opacityActive` | double | `1.0` | Focused window opacity (0.50-1.0) |
| `appearance.effects.opacityInactive` | double | `0.94` | Unfocused window opacity (0.50-1.0) |
| `appearance.effects.shadows` | boolean | `true` | Window drop shadows |
| `appearance.effects.shadowRange` | integer | `20` | Shadow radius (0-60) |
| `windowManager.animations.enabled` | boolean | `true` | Window & workspace animations |
| `windowManager.animations.speedMultiplier` | double | `1.0` | Global animation speed scaling (0.1-3.0) |
| `windowManager.animations.curve` | string | `"emphasized"` | Easing curve profile identifier |

#### Live Desktop Actions
1. Setting changes update `SettingsStore`.
2. `HyprlandBackend` renders `decoration`, `animations`, and `general` blocks in `~/.config/hypr/quasar-generated.conf`.
3. Coalesced timer (150ms) triggers `hyprctl reload` asynchronously.

---

### Page 8: LockScreenPage.qml (`HyprlockConfigModel`)

#### UI Control Hierarchy
```
PageScaffold (id: page)
├── SettingsGroup ("Lock screen preview")
│   └── Rectangle (height: 210, mini lock screen mockup)
│       ├── Background gradient & blur simulation
│       ├── Big Clock ("hh:mm") & Date ("dddd, MMMM d")
│       ├── User Avatar circle & username text
│       └── Password input simulator pill ("••••••••")
├── SettingsGroup ("Lock screen engine")
│   └── RowLayout (Engine Cards)
│       ├── AbstractButton (btnHyprlock: "Hyprlock (Native)")
│       └── AbstractButton (btnQuickshell: "Quickshell Lock (N4 Style)")
├── SettingsGroup ("Appearance & widgets")
│   ├── ComboBoxRow ("Lock screen background", model: ["Current Wallpaper with Blur (Recommended)", "Custom Lock Wallpaper Image", "Solid Dimmed Surface"])
│   ├── SliderRow ("Wallpaper blur amount", range: 0-20 px, stepSize: 1, suffix: " px")
│   ├── SwitchRow ("Show clock & date", checked: showClock)
│   ├── SwitchRow ("Media player widget", checked: showMedia)
│   └── SwitchRow ("Caps Lock indicator", checked: showCapsLock)
└── SettingsGroup ("Security timers")
    └── ComboBoxRow ("Lock system on idle", model: ["5 minutes", "10 minutes (Default)", "15 minutes", "30 minutes", "Never"])
```

#### C++ Model Contract (`HyprlockConfigModel`)
- **QML URI**: `Quasar.Core`, Name: `HyprlockConfigModel` (Singleton or Instantiable)
- **Properties**:
  - `QString engine` (READ/WRITE NOTIFY engineChanged: `"hyprlock"`, `"quickshell"`)
  - `QString backgroundMode` (READ/WRITE NOTIFY backgroundModeChanged: `"wallpaper"`, `"custom"`, `"solid"`)
  - `QString customWallpaperPath` (READ/WRITE NOTIFY customWallpaperPathChanged)
  - `int blurAmount` (READ/WRITE NOTIFY blurAmountChanged: 0-20)
  - `bool showClock` (READ/WRITE NOTIFY showClockChanged)
  - `bool showMedia` (READ/WRITE NOTIFY showMediaChanged)
  - `bool showCapsLock` (READ/WRITE NOTIFY showCapsLockChanged)
  - `int idleLockMinutes` (READ/WRITE NOTIFY idleLockMinutesChanged: 0, 5, 10, 15, 30)
  - `bool isHyprlockInstalled` (READ CONSTANT)
  - `bool isHypridleInstalled` (READ CONSTANT)
- **Signals**:
  - `engineChanged()`, `backgroundModeChanged()`, `customWallpaperPathChanged()`, `blurAmountChanged()`
  - `showClockChanged()`, `showMediaChanged()`, `showCapsLockChanged()`, `idleLockMinutesChanged()`
  - `error(const QString &message)`
- **Methods (Q_INVOKABLE)**:
  - `void testLock()`
  - `void renderHyprlockConfig()`
  - `void applyIdleConfig()`

#### Persistent JSON Keys & Defaults
| Key Path | Type | Default Value | Description |
|----------|------|---------------|-------------|
| `desktop.lockScreen.engine` | string | `"hyprlock"` | Lock screen engine (`"hyprlock"`, `"quickshell"`) |
| `desktop.lockScreen.backgroundMode` | string | `"wallpaper"` | Background mode (`"wallpaper"`, `"custom"`, `"solid"`) |
| `desktop.lockScreen.customWallpaperPath` | string | `""` | Path to custom image if mode is `"custom"` |
| `desktop.lockScreen.blurAmount` | integer | `8` | Background blur radius in pixels (0-20) |
| `desktop.lockScreen.blurWallpaper` | boolean | `true` | True if background should be blurred |
| `desktop.lockScreen.showClock` | boolean | `true` | Display large clock and date on lock screen |
| `desktop.lockScreen.showMedia` | boolean | `true` | Display MPRIS media widget on lock screen |
| `desktop.lockScreen.showCapsLock` | boolean | `true` | Display active Caps Lock warning badge |
| `desktop.lockScreen.idleLockMinutes` | integer | `10` | Automatic idle timeout before locking (0=Never, 5, 10, 15, 30) |

#### Live Desktop Actions
1. Generates `~/.config/hypr/hyprlock.conf` containing background, input-field, and label directives.
2. Generates `~/.config/hypr/hypridle.conf` with configured timeout listeners.
3. Reloads `hypridle` daemon via `pkill -SIGUSR2 hypridle` or `systemctl --user restart hypridle`.
4. `testLock()` triggers `loginctl lock-session` or detached `hyprlock` execution.

---

## Edge Cases, Boundary Conditions & Negative Test Scenarios

| # | Feature / Page | Input / Scenario | Observed / Expected Behavior |
|---|----------------|------------------|------------------------------|
| 1 | Themes | Corrupted JSON theme file in `~/.config/quasar/themes/` | `json::readFile` fails; ThemeManager logs warning and skips file without crashing or failing model reset. |
| 2 | Themes | Delete active/applied theme | Setting `appearance.theme` reset to empty string; all 21 desktop values remain intact without visual jump. |
| 3 | Themes | User imports theme with ID matching built-in theme (e.g. `"quasar"`) | ThemeManager auto-renames user theme ID to `"quasar-user"` to protect built-in theme. |
| 4 | Themes | Theme contains keys outside `ownedKeys()` (e.g. `"system.power.profile"`) | ThemeManager filters out unowned keys; only schema-valid appearance keys are applied. |
| 5 | Wallpaper | User configures non-existent directory in `folders` | WallpaperModel logs debug message, skips missing directory, and successfully scans remaining valid folders. |
| 6 | Wallpaper | Folder contains non-image files or 0-byte corrupt image | `QImageReader::size()` returns invalid; file omitted from model or thumbnailed gracefully with fallback icon. |
| 7 | Wallpaper | `swww` wallpaper daemon binary not running or not installed | `HyprlandBackend::applyWallpaper` logs warning, persists path to settings.json, does not throw or crash. |
| 8 | Wallpaper | Rapid clicking on wallpaper tiles in gallery | `SettingsStore` debounces disk write (400ms); swww transition processes are cleanly managed. |
| 9 | Colors | `matugen` CLI tool is not installed in `$PATH` | `QProcess` failure caught cleanly; control center displays warning snackbar and falls back to Qt-tinted styling. |
| 10 | Colors | Invalid HEX color string (e.g. `"#GGGGGG"`, `""`, `"123"`) | Input rejected by regex validator before setting value; existing accent preserved. |
| 11 | Colors | Material You extraction on corrupt/deleted wallpaper file | System checks file existence before executing matugen; skips extraction if file is unreadable. |
| 12 | Fonts | Configured font uninstalled from system by package manager | `QFontDatabase` falls back to system generic sans-serif/monospace without rendering blank text. |
| 13 | Fonts | Font family name containing special characters / XML entities | XML characters escaped before writing `fonts.conf` to prevent fontconfig XML parse failure. |
| 14 | Cursors | Scanning `/usr/share/icons` folders without `index.theme` or `cursors/` | `IconThemeModel` verifies directory structure and `index.theme` before adding to theme list. |
| 15 | Cursors | Off-session execution (running outside Hyprland compositor) | `SystemInfo::setCursor` / `IconThemeModel` persists cursor settings to GTK/XSettings; skips `hyprctl`. |
| 16 | Shell | All bar modules toggled OFF (`modules: []`) | Quickshell bar collapses to minimal spacer without QML null pointer or layout division-by-zero errors. |
| 17 | Shell | Rapid slider dragging on bar height or corner radius | Store debounces (400ms) and `HyprlandBackend` coalesces (150ms), preventing compositor reload spam. |
| 18 | Effects | Extreme slider values (opacity 0%, 0px gaps) | Opacity clamped to minimum 0.50 (50%) to prevent invisible windows; gaps clamped to non-negative integers. |
| 19 | Lock Screen | `hyprlock` / `hypridle` not installed | UI displays clear installation prompt (`"Install hyprlock to enable native compositor lock"`); test button disabled. |
| 20 | Lock Screen | Idle lock timer set to "Never" (0 minutes) | `hypridle.conf` generator omits lock timeout listener while keeping screen off and suspend timers active. |

---

## Architectural Implementation Guidelines for Quasar Core

1. **Model Registration**:
   Register `ThemeManager` (`Themes`), `WallpaperModel`, `ColorPaletteModel`, `FontConfigModel`, `IconThemeModel`, `ShellConfigModel`, `HyprlandEffectsModel`, and `HyprlockConfigModel` in `src/core/CMakeLists.txt` under `qt_add_qml_module(quasar_core URI Quasar.Core)`.

2. **QML Property Bindings**:
   Replace mock arrays and static numbers in QML pages with direct two-way bindings to `SettingsValue` and registered C++ backend models.

3. **External Process Sanitization**:
   All external CLI tools (`hyprctl`, `matugen`, `swww`, `gsettings`, `fc-cache`) must be invoked using `QProcess` with discrete argument lists (`QStringList`), never raw shell concatenation (`sh -c ...`), eliminating shell injection vulnerabilities.

4. **Thread Safety & Responsiveness**:
   Long-running operations (filesystem scans, font queries, wallpaper thumbnailing, matugen palette generation) must execute asynchronously via `QtConcurrent::run` or background worker threads, emitting signals back to the main GUI thread.
