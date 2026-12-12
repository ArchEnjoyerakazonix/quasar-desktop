# Quasar Control Center

Standalone Qt 6 / QML control center for the Quasar desktop (Hyprland + Quickshell).
It replaces the settings widgets that used to live inside the shell, so configuration
stays reachable even when the shell is restarting or wedged.

Status: **Phase 3** -- Windows 11-style navigation shell (Phase 2) plus the real
settings backend (store, schema, atomic writes, D-Bus, undo).

---

## Build

Requirements: Qt **6.8** or newer (Core, Gui, Qml, Quick, QuickControls2, Svg, **DBus**),
CMake >= 3.24, a C++20 compiler, Ninja.

```bash
# Arch / CachyOS
sudo pacman -S --needed qt6-base qt6-declarative qt6-svg cmake ninja

cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build build
./build/quasar-control-center
```

Open a specific page directly:

```bash
./build/quasar-control-center "quasar-settings://desktop/switcher?highlight=style"
```

A second launch does not open a second window: it hands the deep link to the
running instance over D-Bus and exits.

Install (optional):

```bash
sudo cmake --install build --prefix /usr
```

That installs the binary, the `.desktop` entry, the D-Bus activation file, the
interface XML and the vendor defaults (`/usr/share/quasar/defaults.json`).

---

## Layout

```
CMakeLists.txt                 top level: Qt, install rules
src/core/                      C++ library, QML module Quasar.Core
  PageRegistry / PageModel     the pages.json manifest -> sidebar + search
  NavigationController (Nav)   routing, history, deep links
  Paths / JsonUtils            config locations, deep merge, atomic writes
  SettingsSchema               types, ranges, enums, backend hints
  Migrator                     versioned settings.json upgrades + backups
  SettingsStore                layered state, 400 ms debounce, file watch
  SettingsController (Settings) QML facade + QUndoStack + snackbar state
  SettingsValue                one key <-> one control, two-way binding
  SettingsAdaptor/DBusNotifier org.quasar.Settings1 + single instance
  data/pages.json              navigation manifest
  data/defaults.json           vendor defaults = the schema's shape
  data/schema.json             constraints and search metadata
src/app/                       executable, QML module Quasar.App
  qml/layout, qml/nav          AdaptiveLayout, NavPane, ContentArea
  qml/components               row kit (SettingRow, SwitchRow, SliderRow, ...)
  qml/pages                    Home, category landings, Window Switcher
packaging/                     .desktop, D-Bus service + interface XML
```

---

## Configuration

Effective settings are the deep merge of three layers, lowest first:

1. `/usr/share/quasar/defaults.json` (vendor; the built-in copy is used as a fallback)
2. `/etc/quasar/settings.json` (machine-wide, optional)
3. `~/.config/quasar/settings.json` (**the only file this app writes**)

Writes are atomic (`QSaveFile` + `fsync` on the file and its directory), so a
crash or power loss can never leave a truncated config. Hand edits are picked up
by a file watcher and broadcast like any other change. Your `hyprland.conf` is
never touched: the Hyprland backend emits `~/.config/hypr/quasar-generated.conf`
for you to `source`.

---

## IPC

Interface `org.quasar.Settings1` on `/org/quasar/Settings`.

```bash
# what is running?
busctl --user call org.quasar.Settings /org/quasar/Settings \
  org.quasar.Settings1 Ping

# read / write a key
busctl --user call org.quasar.Settings /org/quasar/Settings \
  org.quasar.Settings1 Get s "windowManager.switcher.style"

busctl --user call org.quasar.Settings /org/quasar/Settings \
  org.quasar.Settings1 Set sv "windowManager.switcher.style" s "windows"

# watch what the shell should react to
dbus-monitor --session "interface='org.quasar.Settings1'"
```

Quickshell listens for `SettingsChanged(section, patch, revision, origin)` and
hot-reloads only the affected section.

---

## Notes

- Root-only settings (power profiles, system services) are deliberately out of
  scope for v1; the polkit helper lands in v1.1.
- Density is fixed at the 48 px comfortable row height.
- `Ctrl+Z` / `Ctrl+Shift+Z` undo and redo any change; the snackbar offers Undo
  for six seconds after each one.
