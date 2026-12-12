# Quasar Control Center — System Invariants

These properties **must never be violated** by any component of the system.
They are externally verifiable contracts, not implementation hints.

---

## I1 — User config is never overwritten

Quasar never overwrites, truncates, or silently modifies configuration files
owned by the user or other tools (Hyprland config, NetworkManager profiles,
ufw rules not managed by us, resolv.conf, etc.).

Write operations are always **append/merge** or require explicit user confirmation.
Unknown keys and comments are preserved byte-for-byte (I9 corollary).

---

## I2 — UI state reflects backend confirmation, not optimistic assumption

No property in any Domain Model transitions to an APPLIED/active state
before receiving a confirmed response from the backend (Hyprland IPC ACK,
D-Bus reply, nmcli exit 0, ufw exit 0, etc.).

Violation pattern: Setting m_enabled = true before the process finishes.

---

## I3 — Failed mutations restore last known-good state

If any backend mutation fails (non-zero exit, D-Bus error, timeout):
- The Domain Model reverts to the last confirmed state.
- The UI reflects the reverted state.
- The user sees an error message — not a silent failure.

---

## I4 — GUI crash cannot leave a dangerous transient firewall state

When a transactional firewall rule is applied, an external watchdog
(systemd transient timer, independent of the GUI process) is started.

If the GUI exits for any reason before the user confirms the transaction,
the watchdog fires and reverts the firewall to the last known-good state.

Enforcement: quasar-fw-watchdog.service (transient, --on-active=30).

---

## I5 — Kill-switch OFF/ON semantics are externally verifiable

VPN Kill Switch state is not a stored boolean.
It is the observed presence of DROP rules in the active nftables/iptables
ruleset that block non-VPN traffic.

Test:
  Kill switch ON:
    nft list ruleset | grep "oifname != <vpn_iface> drop"
    -> rule must be present

  Kill switch OFF:
    -> rule must be absent

The UI reports the kill switch state based on querying the ruleset, not
reading a config file.

---

## I6 — Backend failures never block the QML/UI thread

All backend operations (QProcess, D-Bus calls) are asynchronous.
No waitForFinished() call is made on the main/GUI thread with an unbounded
timeout. Timeouts must be bounded (<= 2s for synchronous fallback paths,
0 preferred).

---

## I7 — Every persistent mutation is atomic

Config file writes use write-to-temp + atomic rename (rename(2)).
There is no window where the config file is partially written.

For UFW/systemd operations that are inherently multi-step: changes are staged
and applied in a single operation, not incrementally.

---

## I8 — External system changes eventually converge into Domain Model state

Domain Models subscribe to change signals (D-Bus PropertiesChanged,
NetworkManager signals, inotify on relevant files) and refresh their state
when the underlying system changes outside the GUI.

Maximum convergence latency: <= 5 seconds for connectivity state;
<= 30 seconds for filesystem-based state.

---

## I9 — Unknown/user-owned configuration is preserved byte-for-byte

When reading and re-writing structured config files (e.g. Hyprland config,
ufw rules), sections and keys not recognized by Quasar are written back
verbatim, without reordering, reformatting, or stripping comments.

---

## I10 — Privileged operations require explicit authorization

No privileged operation (ufw, nftables, systemd unit management) is executed
without a Polkit authorization check immediately preceding it.

pkexec is not used as a blanket privilege escalation wrapper.
Each operation must correspond to a defined Polkit action
(org.quasar.firewall.*, org.quasar.network.*, etc.).

Authorization is per-operation, not per-session (no cached root token
stored in the GUI process).

---

## I11 — Quasar never mutates system-owned files when a user-level override exists

When disabling or overriding a system-wide configuration (such as `/etc/xdg/autostart/*.desktop`),
Quasar creates or modifies a user-level override (`~/.config/autostart/*.desktop` with `Hidden=true`)
and never touches or modifies the file under `/etc/`.

---

## I12 — UI never represents a capability as supported unless the backend reports it

No capability toggle, slider, or settings panel (e.g. tablet pressure curves, fingerprint enrollment,
stylus buttons, hardware-dependent portal options) is shown as active/supported unless the respective
backend confirms that hardware and driver support exists. Unavailable capabilities must render a distinct,
informative disabled or capability-driven empty state.

---

## I13 — Application, Package, and DesktopEntry are distinct domain entities

The system strictly differentiates between:
- **DesktopEntry:** An XDG `.desktop` file exposing a user-facing executable application with an icon, title, and categories.
- **Application:** A runnable user tool represented by a validated DesktopEntry.
- **Package:** An OS-level package (via Pacman, AUR, or Flatpak runtime) that may provide zero, one, or multiple applications or system libraries.
The UI never reports package counts as application counts.

---

## I14 — Portal interactions are not assumed to be persistent permissions unless explicitly guaranteed

XDG Desktop Portal requests (screen capture, camera, microphone) are treated as session-based or
transient unless the backend `PermissionStore` interface explicitly exposes persistent grant management.
No fake revocation toggles are presented for ephemeral portals.

---

## I15 — Every settings mutation declares its authoritative backend and persistence layer

Every setting clearly documents and enforces its single source of truth:
- Transient/runtime state (e.g., live Hyprland IPC `hyprctl keyword`),
- Quasar user settings (`~/.config/quasar/settings.json`),
- External user configs (`~/.config/autostart/`, `mimeapps.list`), or
- Privileged system daemons (SDDM, systemd-logind via Polkit).
Conflicting dual-write states are prohibited.

---

## I16 — Schema-valid configuration is not necessarily semantically valid; all mutations pass domain validation

A JSON payload conforming to structural syntax and types may still contain logically conflicting,
unsafe, or mutually exclusive state. No raw configuration patch is applied to runtime backends without
passing an explicit domain validation pass.

---

## I17 — Reset operations may mutate only explicitly owned state unless a dedicated external-system transaction is used

Generic "Reset" actions within Quasar affect solely artifacts listed in the Quasar ownership
manifest (`~/.config/quasar/`, Quasar-generated files). External system facilities (such as
NetworkManager connections, UFW rules, SDDM configs) require explicit, isolated, and safeguarded transactions
with clear privilege and risk warnings.

---

## I18 — Debug interfaces must never impersonate authoritative production state-change events

Testing, inspection, and developer facilities emit events strictly within a designated debug namespace
(`org.quasar.Debug1`) and must never broadcast fabricated events on authoritative production interfaces
(such as `org.quasar.Settings1`) to prevent external consumers from desynchronizing with real system state.
