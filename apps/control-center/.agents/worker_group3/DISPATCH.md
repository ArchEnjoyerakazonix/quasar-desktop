## 2026-09-02T15:42:00Z

<USER_REQUEST>
You are Worker 3 (Shell, Effects & Lock Screen Specialist) for Quasar Control Center.
Your working directory is: /home/example/quasar-control-center/.agents/worker_group3
The project workspace is: /home/example/quasar-control-center
You MUST read /home/example/quasar-control-center/ORIGINAL_REQUEST.md and /home/example/quasar-control-center/PROJECT.md before starting work.
Also inspect /home/example/quasar-control-center/.agents/survey_spec_miner/survey_spec_report.md and /home/example/quasar-control-center/.agents/survey_backends/survey_backends_report.md.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

Scope & File Ownership:
- `src/core/ShellConfigModel.h` and `src/core/ShellConfigModel.cpp` (NEW)
- `src/core/HyprlandEffectsModel.h` and `src/core/HyprlandEffectsModel.cpp` (NEW)
- `src/core/HyprlockConfigModel.h` and `src/core/HyprlockConfigModel.cpp` (NEW)
- `src/core/SystemInfo.cpp` (Fix raw shell invocation on line 399)
- `src/backends/HyprlandBackend.h` and `src/backends/HyprlandBackend.cpp` (Enhance socket IPC)
- `src/app/qml/pages/ShellSurfacesPage.qml` (Refactor: live ShellConfigModel bindings)
- `src/app/qml/pages/EffectsPage.qml` (Refactor: live HyprlandEffectsModel bindings)
- `src/app/qml/pages/LockScreenPage.qml` (Refactor: live HyprlockConfigModel bindings)
- Register models in `src/core/CMakeLists.txt`

Implementation Details:
1. `ShellConfigModel`:
   - Properties: `panelPosition` ("top"/"bottom"), `panelStyle` ("floating"/"docked"), `panelHeight` (32-52), `panelAutohide` (bool), `modules` (`QStringList`), `moduleWorkspaces` (bool), `moduleWindowTitle` (bool), `moduleMedia` (bool), `moduleClock` (bool), `moduleTray` (bool), `osdAnchor` ("topRight", "topLeft", "bottomRight", "bottomLeft", "center"), `osdStyle` ("compact", "pill", "banner").
   - Slots: `setPanelPosition(QString)`, `setPanelStyle(QString)`, `setPanelHeight(int)`, `setPanelAutohide(bool)`, `setModuleEnabled(QString, bool)`, `setOsdAnchor(QString)`, `setOsdStyle(QString)`.
   - Persist to `desktop.panel.*` and `desktop.osd.*` in `SettingsStore`.
2. `HyprlandEffectsModel`:
   - Properties: `cornerRadius` (0-24), `gapsInner` (0-20), `gapsOuter` (0-32), `blurEnabled` (bool), `blurPasses` (1-5), `activeOpacity` (0-100), `inactiveOpacity` (0-100), `animationCurve` ("fluent", "ios", "gaming", "spring"), `animationSpeed` (0.1 - 3.0), `curves` (`QStringList`).
   - Live IPC: Send `keyword decoration:rounding <val>`, `keyword general:gaps_in <val>`, `keyword general:gaps_out <val>`, `keyword decoration:blur:enabled <val>`, `keyword decoration:blur:passes <val>`, `keyword decoration:active_opacity <val>`, `keyword decoration:inactive_opacity <val>` via Hyprland socket / `HyprlandBackend`. Debounce & update `~/.config/hypr/quasar-generated.conf`.
3. `HyprlockConfigModel`:
   - Properties: `engine` ("hyprlock"/"quickshell"), `backgroundMode` ("wallpaper"/"custom"/"solid"), `customImagePath` (QString), `blurRadius` (0-50), `showClock` (bool), `showMedia` (bool), `showCapsLock` (bool), `idleTimeout` (int: 0, 5, 10, 15, 30 min).
   - Generates `~/.config/hypr/hyprlock.conf` and `~/.config/hypr/hypridle.conf` safely.
4. Fix `src/core/SystemInfo.cpp:399`: sanitize QProcess arguments (no `/bin/sh -c` string interpolation).
5. In QML pages (`ShellSurfacesPage.qml`, `EffectsPage.qml`, `LockScreenPage.qml`):
   - Replace all hardcoded values with live C++ model and `SettingsValue` bindings.
6. Verify compilation with `cmake --build /home/example/quasar-control-center/build -j$(nproc)`.

Output:
Write `changes.md` and `handoff.md` in your working directory.
Use send_message to notify parent when done.
</USER_REQUEST>

## 2026-09-02T15:53:37Z

**Context**: System server restart recovery
**Content**: The system server restarted. Please resume your implementation work immediately according to your DISPATCH.md and assigned scope (Shell, Effects & Lock Screen engine: ShellConfigModel, HyprlandEffectsModel, HyprlockConfigModel, Hyprland socket IPC, SystemInfo.cpp security fix, ShellSurfacesPage.qml, EffectsPage.qml, LockScreenPage.qml refactoring).
**Action**: Continue implementation, build verification, and deliver changes.md and handoff.md when complete.
