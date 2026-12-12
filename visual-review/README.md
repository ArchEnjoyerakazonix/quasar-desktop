# Isolated visual review

The staged configuration was installed into a temporary home and run inside a nested Hyprland compositor in a Bubblewrap sandbox. The sandbox used a separate D-Bus session, an isolated runtime directory, a read-only host filesystem, a writable temporary home and no network. The host Wayland socket and GPU device were made available to display the nested compositor. No host configuration files or host desktop IPC were mounted writable.

- `ai-clean-start.png`: the AI panel opened via its public Quickshell IPC. The pet daemon was not running in this initial capture.
- `quick-settings.png`: the quick settings panel opened via its public IPC. System D-Bus, PipeWire, and the network were unavailable by design, so the device state is not representative of a real host.
- `card-customization.png`: a temporary test-only IPC handler was added in the sandbox copy of ChibiSettings to expand the settings and set height 180, purple, snow, and 110% portrait scale. The corresponding settings JSON was written. This is not a test of physical slider or button input. The companion overlay was started separately and can overlap the card; the extra character in this image is that overlay.

Observed: top-bar contents overlap in the narrow nested window; media service logs an activeNativePlayer binding loop; no default settings icon was found; and when google-genai is unavailable the pet voice process emits repeated import errors. Missing first-run state JSON files produced warnings. Inspect actual host D-Bus/audio/network behavior and real user input separately.

## Follow-up

`fixed-narrow-ai.png` shows the adjusted narrow layout. In a second isolated run the Spawn/Despawn state tracked whether the pet process was present; the voice process stopped after three failed imports rather than retrying indefinitely, and the earlier MPRIS binding-loop warning did not recur. These checks do not validate audio or voice-provider connectivity.

## Fresh-profile follow-up

In a new isolated home, neither panel nor pet logged missing optional-file warnings or voice import tracebacks. A directory substituted for `settings.json` produced the expected not-a-file warning. NetworkManager, Bluetooth and PipeWire warnings remain expected in this sandbox because system services were deliberately isolated.
