# Project: Quickshell Quasar Desktop Environment (Phases 2, 3, 4 & E2E Testing)

## Architecture
A modern, robust desktop shell built with Quickshell on Hyprland, adhering strictly to:
- **3-Tier Decoupled Architecture**:
  - `services/`: Reactive Singletons encapsulating system state, DBus servers/clients, and hardware operations.
  - `services/osd/`, `services/notifications/`, `bar/`, `quicksettings/`: Dedicated LayerShell UI scopes with zero internal business logic or process management.
  - `ShellRoot.qml`: Central orchestration singleton managing eager startup ordering, inter-module signal dispatch, and IPC endpoints.
- **Zero-Orphan Process Guarantee**: All background commands invoke `ProcessHelper.WRAPPER_PATH` (`pdeathsig_wrapper`) setting `PR_SET_PDEATHSIG` with single-flight state guards.
- **Input Masking & Transparent Click-Through**: All overlay surfaces (`Osd.qml`, `Notifications.qml`) utilize `mask: Region { item: ... }` so mouse clicks pass through to underlying applications. Hover detection for notifications is placed directly on individual toast cards.
- **FOUC Prevention & Dynamic Theming**: `AppearanceService.qml` provides Material Design 3 tokens generated via `matugen` CLI with a built-in dark fallback. UI views gate visibility on `AppearanceService.ready`.
- **Decoupled Control Center Activation**: Status Bar emits `quickPanelToggleRequested()` on `ShellRoot.qml`, which `QuickPanel.qml` independently observes.
- **Aurora Glass Design Language (v2)**: One shared visual recipe for the bar AND all popups/surfaces — vertical gradient glass fill, 1px top specular highlight, hairline `colOutlineVariant` outline, blurred `StyledShadow` (windows inflated by shadow margins + `mask: Region`), full-radius hover capsules, Material Symbols Rounded iconography, JetBrains Mono for numerals/keycaps. Shared carriers: `bar/BarIsland.qml`, `widgets/PopupCard.qml`, `CCTheme.qml` material tokens. Dead popup code (`BindsPopup`, `InfoPopup`, `WorkspacePreviewPopup`, `bar.backup/`, `bar.prev_iter/`) removed; `MediaCard` (MPRIS now-playing) mounted into `QuickPanel`.

## Code Layout
```
~/.config/quickshell/quasar/
├── shell.qml
├── services/
│   ├── qmldir
│   ├── ShellRoot.qml
│   ├── ProcessHelper.js
│   ├── pdeathsig_wrapper.c
│   ├── pdeathsig_wrapper
│   ├── AudioService.qml          (Phase 0, extended in Phase 4)
│   ├── BrightnessService.qml     (Phase 0)
│   ├── ScreencopyService.qml     (Phase 0)
│   ├── ClipboardService.qml      (Phase 0)
│   ├── NotificationService.qml   (Phase 2)
│   ├── AppearanceService.qml     (Phase 3)
│   ├── NetworkService.qml        (Phase 4)
│   ├── BluetoothService.qml      (Phase 4)
│   ├── MprisService.qml          (Phase 4)
│   └── osd/
│       ├── qmldir
│       ├── OsdManager.qml
│       ├── OsdView.qml
│       └── Osd.qml
├── notifications/
│   ├── qmldir
│   ├── NotificationView.qml      (Phase 2 visual toast)
│   └── Notifications.qml         (Phase 2 LayerShell scope)
├── bar/
│   ├── qmldir
│   ├── StatusBar.qml             (Aurora Glass bar: transparent surface + floating BarIslands)
│   ├── BarIsland.qml             (shared glass island container: gradient, highlight, hairline)
│   ├── MediaPill.qml             (centered MPRIS media capsule, hidden when idle)
│   ├── WorkspacesWidget.qml      (Hyprland workspaces, morphing active pill)
│   ├── ClockWidget.qml           (Time/Date, mono digits, notification dot)
│   ├── SystemTrayWidget.qml      (StatusNotifierItem tray)
│   └── QuickSettingsToggle.qml   (Bar Toggle button)
├── quicksettings/
│   ├── qmldir
│   ├── QuickPanel.qml            (Phase 4 Popup Window)
│   ├── QuickToggle.qml           (Phase 4 Grid Toggle button)
│   ├── SliderControl.qml         (Phase 4 Volume/Brightness slider)
│   ├── MediaCard.qml             (Phase 4 MPRIS player widget)
│   ├── NetworkSubpage.qml        (Phase 4 Wi-Fi selector)
│   └── BluetoothSubpage.qml      (Phase 4 BT device selector)
└── tests/
    ├── run_all_tests.sh
    ├── test_harness.py
    ├── tier1_feature/
    ├── tier2_boundary/
    ├── tier3_pairwise/
    ├── tier4_workload/
    └── tier5_adversarial/
```

## Feature Inventory
| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| 1 | `NotificationService.qml` | DBus `org.freedesktop.Notifications` server daemon, history/popup state, pause/resume mechanics | M1 (Phase 2) | Survey / R1 |
| 2 | `NotificationView.qml` | Toast visual component with M3 colors, actions, dismiss, and per-card hover detection | M1 (Phase 2) | Survey / R1 |
| 3 | `Notifications.qml` | LayerShell overlay positioning toasts with strict `Region` input mask | M1 (Phase 2) | Survey / R1 |
| 4 | `AppearanceService.qml` | M3 color palette singleton via `matugen` CLI, default dark fallback, eager init, ready gate | M2 (Phase 3) | Survey / R2 |
| 5 | `StatusBar.qml` | Top bar LayerShell surface with `visible: AppearanceService.ready` FOUC gate | M2 (Phase 3) | Survey / R2 |
| 6 | `WorkspacesWidget.qml` | Hyprland workspace switcher with active/urgent indicators and scroll navigation | M2 (Phase 3) | Survey / R2 |
| 7 | `ClockWidget.qml` | Status bar clock with date/time formatting and M3 typography | M2 (Phase 3) | Survey / R2 |
| 8 | `SystemTrayWidget.qml` | StatusNotifierItem tray supporting icons, left-click activate, and DBus menus | M2 (Phase 3) | Survey / R2 |
| 9 | `QuickSettingsToggle.qml` | Top bar button emitting `quickPanelToggleRequested()` on click | M2 (Phase 3) | Survey / R2 |
| 10 | Decoupled Toggle Signal | `signal quickPanelToggleRequested()` on `ShellRoot.qml` bridging bar and control center | M2 (Phase 3) | Survey / R2 |
| 11 | `NetworkService.qml` | Wi-Fi and Ethernet state management, scanning, connection toggles via dual engine | M3 (Phase 4) | Survey / R3 |
| 12 | `BluetoothService.qml` | Bluetooth adapter state, device pairing/connecting, power toggles via dual engine | M3 (Phase 4) | Survey / R3 |
| 13 | `MprisService.qml` | Media player tracking, metadata extraction, playback and track controls via dual engine | M3 (Phase 4) | Survey / R3 |
| 14 | `AudioService.qml` Extension | Sink/source device management, preserving Phase 1 `audioChanged` / `micChanged` signals | M3 (Phase 4) | Survey / R3 |
| 15 | `QuickPanel.qml` UI | 3-second rapid interaction popup with `HyprlandFocusGrab` auto-dismiss, sliders, media, toggles | M3 (Phase 4) | Survey / R3 |
| 16 | E2E Test Suite (Tiers 1-4) | Comprehensive opaque-box test harness validating all requirements | M-Test (Dual Track) | Survey / R4 |
| 17 | Adversarial Hardening (Tier 5) | White-box edge-case and stress test generation | M-Final (Phase 2 Final) | Survey / R4 |

## Milestones
| # | Name | Scope | Dependencies | Status |
|---|------|-------|-------------|--------|
| M-Test | E2E Testing Track | Comprehensive test harness & test cases (Tiers 1-4) -> `TEST_READY.md` | Survey | DONE |
| M1 | Phase 2 Notifications | `NotificationService.qml`, `NotificationView.qml`, `Notifications.qml`, ShellRoot integration | Survey | DONE |
| M2 | Phase 3 Status Bar & Appearance | `AppearanceService.qml`, `StatusBar.qml`, bar widgets, `quickPanelToggleRequested` signal | M1 | DONE |
| M3 | Phase 4 Quick Control Center | `NetworkService.qml`, `BluetoothService.qml`, `MprisService.qml`, `AudioService.qml` extension, `QuickPanel.qml` | M2 | DONE |
| M-Final | Final Milestone & Hardening | Pass 100% E2E tests (Tiers 1-4), then Tier 5 Adversarial Coverage Hardening | M3, M-Test | DONE |

## Interface Contracts
### Status Bar ↔ Quick Control Center
- Signal defined on `ShellRoot.qml`: `signal quickPanelToggleRequested()`
- Status bar button invokes: `ShellRoot.quickPanelToggleRequested()`
- `QuickPanel.qml` connects via:
  ```qml
  Connections {
      target: ShellRoot
      function onQuickPanelToggleRequested() {
          root.toggle();
      }
  }
  ```

### OsdManager ↔ AudioService (Phase 1 Invariant)
- `AudioService` signals: `signal audioChanged(real volume, bool muted)`, `signal micChanged(real micVolume, bool micMuted)`
- `AudioService` properties: `volume` (0.0 - 1.5), `muted` (bool), `micVolume` (0.0 - 1.5), `micMuted` (bool), `ready` (bool)
- `OsdManager.qml` connections MUST NOT be modified:
  ```qml
  Connections {
      target: AudioService
      function onAudioChanged(volume, muted) {
          if (!AudioService.ready) return;
          root.show("volume", volume, muted);
      }
      function onMicChanged(micVolume, micMuted) {
          if (!AudioService.ready) return;
          root.show("mic", micVolume, micMuted);
      }
  }
  ```

### NotificationView ↔ NotificationService (Hover Invariant)
- Toast Card MouseArea in `NotificationView.qml`:
  ```qml
  MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      onEntered: NotificationService.pauseTimeout(modelData.id)
      onExited: NotificationService.resumeTimeout(modelData.id)
  }
  ```
- LayerShell Surface in `Notifications.qml`:
  ```qml
  PanelWindow {
      WlrLayershell.layer: WlrLayer.Overlay
      exclusionMode: ExclusionMode.Ignore
      mask: Region { item: toastContainer }
  }
  ```
