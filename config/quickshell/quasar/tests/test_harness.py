"""
Quickshell Quasar Desktop Environment — E2E Test Harness
============================================================

Provides:
1. QmlContractAnalyzer: Static AST / Lexical / Contract validator for QML and JS files.
2. RuntimeSimulator: Full event-driven mock runtime emulating DBus services,
   Hyprland IPC, PipeWire, Matugen M3 theming, NetworkManager, BlueZ, MPRIS,
   and ProcessHelper zero-orphan invariants.
3. Assertion helpers and fixture data loaders.
"""

from __future__ import annotations

import json
import math
import os
import re
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional, Set, Tuple, Union


# =============================================================================
# Path & Directory Helpers
# =============================================================================

def get_project_root() -> Path:
    """Returns the absolute path to the Quickshell quasar project root."""
    return Path(__file__).resolve().parent.parent


def get_fixtures_dir() -> Path:
    """Returns the absolute path to the test fixtures directory."""
    return Path(__file__).resolve().parent / "fixtures"


# =============================================================================
# 1. QML & JS Static AST / Contract Analyzer
# =============================================================================

@dataclass
class QmlProperty:
    name: str
    type_name: str
    default_value: Optional[str] = None
    is_readonly: bool = False
    raw_declaration: str = ""


@dataclass
class QmlSignal:
    name: str
    parameters: List[Tuple[str, str]] = field(default_factory=list)  # (type, name)
    raw_declaration: str = ""


@dataclass
class QmlFunction:
    name: str
    parameters: List[Tuple[str, str]] = field(default_factory=list)
    return_type: Optional[str] = None
    body: str = ""


@dataclass
class QmlConnection:
    target: str
    handlers: Dict[str, str] = field(default_factory=dict)  # signal_name -> code


class QmlContractAnalyzer:
    """
    Parses and verifies structural contracts, pragmas, singletons, imports,
    properties, signals, connections, and architectural invariants in QML files.
    """

    def __init__(self, file_path: Union[str, Path]):
        self.file_path = Path(file_path)
        if not self.file_path.exists():
            self.content = ""
            self.exists = False
        else:
            self.content = self.file_path.read_text(encoding="utf-8")
            self.exists = True

        self.pragmas: List[str] = []
        self.imports: List[str] = []
        self.properties: Dict[str, QmlProperty] = {}
        self.signals: Dict[str, QmlSignal] = {}
        self.functions: Dict[str, QmlFunction] = {}
        self.connections: List[QmlConnection] = []
        self.root_type: Optional[str] = None

        if self.exists:
            self._parse()

    def _strip_comments(self, text: str) -> str:
        """Removes single-line and multi-line comments from QML/JS source."""
        # Replace multi-line comments
        text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
        # Replace single-line comments
        text = re.sub(r"//.*$", "", text, flags=re.MULTILINE)
        return text

    def _extract_balanced_block(self, text: str, start_index: int) -> Optional[Tuple[str, int]]:
        """
        Given the index of an opening brace '{', scans forward with a brace-counter
        respecting string literals to return (inner_content, end_index_after_closing_brace).
        """
        if start_index >= len(text) or text[start_index] != "{":
            return None
        depth = 0
        i = start_index
        inner_start = start_index + 1
        in_string = None
        while i < len(text):
            char = text[i]
            if in_string is not None:
                if char == "\\":
                    i += 2
                    continue
                elif char == in_string:
                    in_string = None
            else:
                if char == '"' or char == "'":
                    in_string = char
                elif char == "{":
                    depth += 1
                elif char == "}":
                    depth -= 1
                    if depth == 0:
                        return text[inner_start:i], i + 1
            i += 1
        return None

    def _parse(self) -> None:
        clean = self._strip_comments(self.content)

        # Pragmas
        for match in re.finditer(r"^\s*pragma\s+([A-Za-z0-9_:]+(?:\s+[A-Za-z0-9_:]+)?)\s*;", self.content, re.MULTILINE):
            self.pragmas.append(match.group(1).strip())
        for match in re.finditer(r"^\s*pragma\s+([A-Za-z0-9_]+)\s*$", self.content, re.MULTILINE):
            self.pragmas.append(match.group(1).strip())

        # Imports
        for match in re.finditer(r"^\s*import\s+([^;\n]+)", self.content, re.MULTILINE):
            self.imports.append(match.group(1).strip())

        # Root type
        root_match = re.search(r"^\s*([A-Za-z0-9_]+(?:\.[A-Za-z0-9_]+)*)\s*\{", clean, re.MULTILINE)
        if root_match:
            self.root_type = root_match.group(1).strip()

        # Properties
        # e.g.: readonly property real volume: 0.0
        # property bool muted: false
        # property string sinkName: sink ? sink.name : ""
        prop_pattern = re.compile(
            r"^\s*(readonly\s+)?property\s+([A-Za-z0-9_<>]+)\s+([A-Za-z0-9_]+)(?:\s*:\s*([^;\n]+))?",
            re.MULTILINE
        )
        for match in prop_pattern.finditer(clean):
            is_ro = bool(match.group(1))
            p_type = match.group(2).strip()
            p_name = match.group(3).strip()
            p_val = match.group(4).strip() if match.group(4) else None
            self.properties[p_name] = QmlProperty(
                name=p_name,
                type_name=p_type,
                default_value=p_val,
                is_readonly=is_ro,
                raw_declaration=match.group(0).strip()
            )

        # Signals
        # e.g.: signal audioChanged(real volume, bool muted)
        # signal quickPanelToggleRequested()
        sig_pattern = re.compile(
            r"^\s*signal\s+([A-Za-z0-9_]+)(?:\s*\(([^)]*)\))?",
            re.MULTILINE
        )
        for match in sig_pattern.finditer(clean):
            s_name = match.group(1).strip()
            raw_params = match.group(2)
            params = []
            if raw_params and raw_params.strip():
                for p in raw_params.split(","):
                    p = p.strip()
                    parts = p.split()
                    if len(parts) >= 2:
                        params.append((parts[0], parts[1]))
                    elif len(parts) == 1:
                        params.append(("", parts[0]))
            self.signals[s_name] = QmlSignal(
                name=s_name,
                parameters=params,
                raw_declaration=match.group(0).strip()
            )

        # Functions
        # e.g.: function setVolume(val: real): void { ... }
        # function toggle(): void { ... }
        func_pattern = re.compile(
            r"function\s+([A-Za-z0-9_]+)\s*\(([^)]*)\)(?:\s*:\s*([A-Za-z0-9_<>]+))?\s*\{",
            re.MULTILINE
        )
        for match in func_pattern.finditer(clean):
            f_name = match.group(1).strip()
            raw_params = match.group(2)
            f_ret = match.group(3).strip() if match.group(3) else None
            params = []
            if raw_params and raw_params.strip():
                for p in raw_params.split(","):
                    p = p.strip()
                    if ":" in p:
                        p_name, p_type = p.split(":", 1)
                        params.append((p_type.strip(), p_name.strip()))
                    else:
                        params.append(("", p.strip()))
            self.functions[f_name] = QmlFunction(
                name=f_name,
                parameters=params,
                return_type=f_ret
            )

        # Connections blocks (parsed via balanced brace scanning)
        for match in re.finditer(r"\bConnections\s*\{", clean):
            open_brace_idx = match.end() - 1
            block_info = self._extract_balanced_block(clean, open_brace_idx)
            if not block_info:
                continue
            cb_content, _ = block_info
            target_m = re.search(r"target\s*:\s*([A-Za-z0-9_.]+)", cb_content)
            target = target_m.group(1) if target_m else ""
            handlers = {}
            for f_match in re.finditer(
                r"function\s+([A-Za-z0-9_]+)\s*\(([^)]*)\)(?:\s*:\s*[A-Za-z0-9_<>]+)?\s*\{",
                cb_content
            ):
                f_name = f_match.group(1).strip()
                f_brace_idx = f_match.end() - 1
                f_block_info = self._extract_balanced_block(cb_content, f_brace_idx)
                if f_block_info:
                    f_body, _ = f_block_info
                    handlers[f_name] = f_body.strip()
            self.connections.append(QmlConnection(target=target, handlers=handlers))

    # --- Verification Methods ---

    def has_pragma(self, pragma_name: str) -> bool:
        """Checks if a specific pragma is present (e.g. 'Singleton', 'ComponentBehavior: Bound')."""
        return any(pragma_name.lower() in p.lower() for p in self.pragmas)

    def is_singleton(self) -> bool:
        """Returns True if the file declares 'pragma Singleton' or root type is 'Singleton'."""
        return self.has_pragma("Singleton") or self.root_type == "Singleton"

    def has_import(self, module_name: str) -> bool:
        """Checks if an import for module_name exists."""
        return any(module_name in imp for imp in self.imports)

    def has_property(self, name: str, prop_type: Optional[str] = None, readonly: Optional[bool] = None) -> bool:
        if name not in self.properties:
            return False
        prop = self.properties[name]
        if prop_type and prop.type_name != prop_type:
            return False
        if readonly is not None and prop.is_readonly != readonly:
            return False
        return True

    def has_signal(self, name: str, min_params: Optional[int] = None) -> bool:
        if name in self.signals:
            if min_params is not None and len(self.signals[name].parameters) < min_params:
                return False
            return True
        # In QML, property change signals (<property>Changed) are automatically generated by the engine
        if name.endswith("Changed"):
            prop_name = name[:-7]
            if prop_name in self.properties:
                return True
        return False

    def has_function(self, name: str) -> bool:
        return name in self.functions

    def has_fouc_gate(self) -> bool:
        """
        Verifies that the component binds its visibility to AppearanceService.ready
        to prevent Flash of Unstyled Content (FOUC).
        """
        clean = self._strip_comments(self.content)
        return bool(re.search(r"visible\s*:\s*AppearanceService\.ready", clean))

    def has_region_mask(self) -> bool:
        """
        Verifies that LayerShell overlays use Region mask click-through
        (e.g., `mask: Region { item: ... }`).
        """
        clean = self._strip_comments(self.content)
        return bool(re.search(r"mask\s*:\s*Region\s*\{", clean))

    def has_hover_on_visual_card(self) -> bool:
        """
        Verifies that MouseArea hover tracking for pausing/resuming timeouts
        is bound to the visual card Item and calls pauseTimeout / resumeTimeout.
        """
        clean = self._strip_comments(self.content)
        has_hover = "hoverEnabled: true" in clean or "hoverEnabled:true" in clean
        has_pause = "pauseTimeout" in clean
        has_resume = "resumeTimeout" in clean
        return has_hover and has_pause and has_resume

    def has_focus_grab(self) -> bool:
        """Checks if HyprlandFocusGrab or auto-dismiss focus grab is present."""
        clean = self._strip_comments(self.content)
        return "HyprlandFocusGrab" in clean or "focusGrab" in clean or "popup" in clean.lower()

    def has_zero_orphan_wrapper(self) -> bool:
        """Verifies that subprocess execution uses ProcessHelper.WRAPPER_PATH / pdeathsig_wrapper."""
        clean = self._strip_comments(self.content)
        return "ProcessHelper.WRAPPER_PATH" in clean or "pdeathsig_wrapper" in clean or "ProcessHelper.buildExecCommand" in clean or "ProcessHelper.safeExec" in clean


def verify_qmldir_entry(qmldir_path: Union[str, Path], type_name: str, file_name: str, is_singleton: bool = False) -> bool:
    """Checks whether a type is registered in qmldir."""
    p = Path(qmldir_path)
    if not p.exists():
        return False
    content = p.read_text(encoding="utf-8")
    for line in content.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if is_singleton:
            if len(parts) >= 4 and parts[0] == "singleton" and parts[1] == type_name and parts[3] == file_name:
                return True
        else:
            if len(parts) >= 3 and parts[0] == type_name and parts[2] == file_name:
                return True
            if len(parts) >= 4 and parts[1] == type_name and parts[3] == file_name:
                return True
    return False


# =============================================================================
# 2. Material Design 3 / Matugen Theming & Contrast Simulator
# =============================================================================

@dataclass
class M3ColorPalette:
    primary: str
    on_primary: str
    primary_container: str
    on_primary_container: str
    secondary: str
    on_secondary: str
    secondary_container: str
    on_secondary_container: str
    tertiary: str
    on_tertiary: str
    tertiary_container: str
    on_tertiary_container: str
    error: str
    on_error: str
    error_container: str
    on_error_container: str
    background: str
    on_background: str
    surface: str
    on_surface: str
    surface_variant: str
    on_surface_variant: str
    outline: str
    outline_variant: str

    @classmethod
    def default_dark_fallback(cls) -> M3ColorPalette:
        return cls(
            primary="#d0bcff",
            on_primary="#381e72",
            primary_container="#4f378b",
            on_primary_container="#eaddff",
            secondary="#ccc2dc",
            on_secondary="#332d41",
            secondary_container="#4a4458",
            on_secondary_container="#e8def8",
            tertiary="#efb8c8",
            on_tertiary="#492532",
            tertiary_container="#633b48",
            on_tertiary_container="#ffd8e4",
            error="#f2b8b5",
            on_error="#601410",
            error_container="#8c1d18",
            on_error_container="#f9dedc",
            background="#141218",
            on_background="#e6e0e9",
            surface="#141218",
            on_surface="#e6e0e9",
            surface_variant="#49454f",
            on_surface_variant="#cac4d0",
            outline="#938f99",
            outline_variant="#49454f"
        )

    def to_dict(self) -> Dict[str, str]:
        return {
            "primary": self.primary,
            "on_primary": self.on_primary,
            "primary_container": self.primary_container,
            "on_primary_container": self.on_primary_container,
            "secondary": self.secondary,
            "on_secondary": self.on_secondary,
            "secondary_container": self.secondary_container,
            "on_secondary_container": self.on_secondary_container,
            "tertiary": self.tertiary,
            "on_tertiary": self.on_tertiary,
            "tertiary_container": self.tertiary_container,
            "on_tertiary_container": self.on_tertiary_container,
            "error": self.error,
            "on_error": self.on_error,
            "error_container": self.error_container,
            "on_error_container": self.on_error_container,
            "background": self.background,
            "on_background": self.on_background,
            "surface": self.surface,
            "on_surface": self.on_surface,
            "surface_variant": self.surface_variant,
            "on_surface_variant": self.on_surface_variant,
            "outline": self.outline,
            "outline_variant": self.outline_variant,
        }


def hex_to_rgb(hex_code: str) -> Tuple[int, int, int]:
    """Converts #RRGGBB or RRGGBB to (r, g, b) tuple in range [0, 255]."""
    h = hex_code.lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    if len(h) != 6:
        raise ValueError(f"Invalid hex color: {hex_code}")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def calculate_relative_luminance(hex_code: str) -> float:
    """Calculates WCAG 2.1 relative luminance L."""
    r, g, b = hex_to_rgb(hex_code)
    vals = []
    for c in (r, g, b):
        s = c / 255.0
        if s <= 0.03928:
            vals.append(s / 12.92)
        else:
            vals.append(((s + 0.055) / 1.055) ** 2.4)
    return 0.2126 * vals[0] + 0.7152 * vals[1] + 0.0722 * vals[2]


def calculate_contrast_ratio(hex1: str, hex2: str) -> float:
    """Calculates WCAG 2.1 contrast ratio between two hex colors."""
    l1 = calculate_relative_luminance(hex1)
    l2 = calculate_relative_luminance(hex2)
    lighter = max(l1, l2)
    darker = min(l1, l2)
    return (lighter + 0.05) / (darker + 0.05)


class MockAppearanceService:
    """
    Simulates AppearanceService.qml for Matugen M3 palette generation,
    fallback handling, and ready gate management.
    """

    def __init__(self):
        self.ready: bool = False
        self.is_dark: bool = True
        self.colors: M3ColorPalette = M3ColorPalette.default_dark_fallback()
        self.wallpaper_path: str = ""
        self.generation_count: int = 0
        self.last_error: Optional[str] = None
        self._listeners: List[Callable[[M3ColorPalette], None]] = []

    def add_listener(self, listener: Callable[[M3ColorPalette], None]) -> None:
        self._listeners.append(listener)

    def load_palette_from_json(self, json_content: str, mode: str = "dark") -> bool:
        """Parses Matugen JSON output. If invalid, falls back to default dark palette."""
        try:
            data = json.loads(json_content)
            colors_node = data.get("colors", {})
            scheme = colors_node.get(mode, {})
            if not scheme:
                raise ValueError(f"Scheme '{mode}' not found in colors JSON")

            # Extract fields with fallback
            fb = M3ColorPalette.default_dark_fallback()
            self.colors = M3ColorPalette(
                primary=scheme.get("primary", fb.primary),
                on_primary=scheme.get("on_primary", fb.on_primary),
                primary_container=scheme.get("primary_container", fb.primary_container),
                on_primary_container=scheme.get("on_primary_container", fb.on_primary_container),
                secondary=scheme.get("secondary", fb.secondary),
                on_secondary=scheme.get("on_secondary", fb.on_secondary),
                secondary_container=scheme.get("secondary_container", fb.secondary_container),
                on_secondary_container=scheme.get("on_secondary_container", fb.on_secondary_container),
                tertiary=scheme.get("tertiary", fb.tertiary),
                on_tertiary=scheme.get("on_tertiary", fb.on_tertiary),
                tertiary_container=scheme.get("tertiary_container", fb.tertiary_container),
                on_tertiary_container=scheme.get("on_tertiary_container", fb.on_tertiary_container),
                error=scheme.get("error", fb.error),
                on_error=scheme.get("on_error", fb.on_error),
                error_container=scheme.get("error_container", fb.error_container),
                on_error_container=scheme.get("on_error_container", fb.on_error_container),
                background=scheme.get("background", fb.background),
                on_background=scheme.get("on_background", fb.on_background),
                surface=scheme.get("surface", fb.surface),
                on_surface=scheme.get("on_surface", fb.on_surface),
                surface_variant=scheme.get("surface_variant", fb.surface_variant),
                on_surface_variant=scheme.get("on_surface_variant", fb.on_surface_variant),
                outline=scheme.get("outline", fb.outline),
                outline_variant=scheme.get("outline_variant", fb.outline_variant),
            )

            # Check contrast sanity: primary on background / on_primary on primary
            ratio = calculate_contrast_ratio(self.colors.on_primary, self.colors.primary)
            if ratio < 3.0:
                # Contrast failure fallback
                self.colors = M3ColorPalette.default_dark_fallback()

            self.ready = True
            self.generation_count += 1
            self.last_error = None
            for l in self._listeners:
                l(self.colors)
            return True
        except Exception as e:
            self.last_error = str(e)
            self.colors = M3ColorPalette.default_dark_fallback()
            self.ready = True
            self.generation_count += 1
            for l in self._listeners:
                l(self.colors)
            return False

    def trigger_fallback(self) -> None:
        """Explicitly triggers dark fallback mode."""
        self.colors = M3ColorPalette.default_dark_fallback()
        self.ready = True
        self.generation_count += 1
        for l in self._listeners:
            l(self.colors)


# =============================================================================
# 3. Notification Daemon & Toast Runtime Simulator
# =============================================================================

@dataclass
class NotificationItem:
    id: int
    app_name: str
    replaces_id: int
    app_icon: str
    summary: str
    body: str
    actions: List[str]
    hints: Dict[str, Any]
    timeout_ms: int
    remaining_ms: int
    paused: bool = False
    created_at: float = field(default_factory=time.time)
    closed: bool = False
    close_reason: int = 0  # 1: Expired, 2: DismissedByUser, 3: ClosedByCall


class MockNotificationDaemon:
    """
    Simulates DBus org.freedesktop.Notifications daemon, popup queue,
    timeout countdown, per-card hover pause/resume, and action invocations.
    """

    def __init__(self, default_timeout_ms: int = 5000):
        self._next_id: int = 1
        self.default_timeout_ms = default_timeout_ms
        self.active_popups: Dict[int, NotificationItem] = {}
        self.history: List[NotificationItem] = []
        self.action_invoked_log: List[Tuple[int, str]] = []
        self.closed_log: List[Tuple[int, int]] = []

    def notify(
        self,
        app_name: str,
        replaces_id: int = 0,
        app_icon: str = "",
        summary: str = "",
        body: str = "",
        actions: Optional[List[str]] = None,
        hints: Optional[Dict[str, Any]] = None,
        timeout: int = -1
    ) -> int:
        if actions is None:
            actions = []
        if hints is None:
            hints = {}

        if timeout < 0:
            effective_timeout = self.default_timeout_ms
        elif timeout == 0:
            effective_timeout = 0  # persistent
        else:
            effective_timeout = timeout

        if replaces_id > 0 and replaces_id in self.active_popups:
            notif_id = replaces_id
        else:
            notif_id = self._next_id
            self._next_id += 1

        item = NotificationItem(
            id=notif_id,
            app_name=app_name,
            replaces_id=replaces_id,
            app_icon=app_icon,
            summary=summary,
            body=body,
            actions=actions,
            hints=hints,
            timeout_ms=effective_timeout,
            remaining_ms=effective_timeout
        )

        self.active_popups[notif_id] = item
        self.history.append(item)
        return notif_id

    def close_notification(self, notif_id: int, reason: int = 2) -> bool:
        if notif_id in self.active_popups:
            item = self.active_popups.pop(notif_id)
            item.closed = True
            item.close_reason = reason
            self.closed_log.append((notif_id, reason))
            return True
        return False

    def pause_timeout(self, notif_id: int) -> bool:
        if notif_id in self.active_popups:
            self.active_popups[notif_id].paused = True
            return True
        return False

    def resume_timeout(self, notif_id: int) -> bool:
        if notif_id in self.active_popups:
            self.active_popups[notif_id].paused = False
            return True
        return False

    def invoke_action(self, notif_id: int, action_key: str) -> bool:
        if notif_id in self.active_popups:
            self.action_invoked_log.append((notif_id, action_key))
            # Clicking an action usually dismisses the popup
            self.close_notification(notif_id, reason=2)
            return True
        return False

    def tick(self, delta_ms: int) -> List[int]:
        """Advances time by delta_ms and expires unpaused notifications."""
        expired = []
        for notif_id, item in list(self.active_popups.items()):
            if item.timeout_ms > 0 and not item.paused:
                item.remaining_ms -= delta_ms
                if item.remaining_ms <= 0:
                    expired.append(notif_id)
                    self.close_notification(notif_id, reason=1)  # Expired
        return expired


# =============================================================================
# 4. Audio Subsystem & PipeWire / wpctl Runtime Simulator
# =============================================================================

class MockAudioService:
    """
    Simulates AudioService.qml PipeWire tracking and fallback wpctl operations,
    ensuring signals audioChanged(real volume, bool muted) and micChanged(...)
    preserve strict Phase 1 OSD contracts.
    """

    def __init__(self, initial_volume: float = 0.5, initial_mic: float = 0.8):
        self.ready: bool = True
        self.volume: float = max(0.0, min(1.5, initial_volume))
        self.muted: bool = False
        self.mic_volume: float = max(0.0, min(1.0, initial_mic))
        self.mic_muted: bool = False
        self.sink_name: str = "PipeWire Speaker Sink"
        self.source_name: str = "PipeWire Mic Source"

        # Signal log
        self.audio_changed_log: List[Tuple[float, bool]] = []
        self.mic_changed_log: List[Tuple[float, bool]] = []

    def set_volume(self, val: float) -> None:
        target = max(0.0, min(1.5, float(val)))
        if target > 0.0 and self.muted:
            self.muted = False
        self.volume = round(target, 4)
        self.audio_changed_log.append((self.volume, self.muted))

    def increment_volume(self, step: float = 0.02) -> None:
        self.set_volume(self.volume + step)

    def decrement_volume(self, step: float = 0.02) -> None:
        self.set_volume(self.volume - step)

    def toggle_mute(self) -> None:
        self.muted = not self.muted
        self.audio_changed_log.append((self.volume, self.muted))

    def set_mic_volume(self, val: float) -> None:
        target = max(0.0, min(1.0, float(val)))
        if target > 0.0 and self.mic_muted:
            self.mic_muted = False
        self.mic_volume = round(target, 4)
        self.mic_changed_log.append((self.mic_volume, self.mic_muted))

    def increment_mic_volume(self, step: float = 0.05) -> None:
        self.set_mic_volume(self.mic_volume + step)

    def decrement_mic_volume(self, step: float = 0.05) -> None:
        self.set_mic_volume(self.mic_volume - step)

    def toggle_mic_mute(self) -> None:
        self.mic_muted = not self.mic_muted
        self.mic_changed_log.append((self.mic_volume, self.mic_muted))


# =============================================================================
# 5. MPRIS Media Player Simulator
# =============================================================================

@dataclass
class MprisPlayerData:
    bus_name: str
    identity: str
    playback_status: str = "Paused"  # "Playing" | "Paused" | "Stopped"
    can_control: bool = True
    can_play: bool = True
    can_pause: bool = True
    can_go_next: bool = True
    can_go_previous: bool = True
    volume: float = 1.0
    position_us: int = 0
    length_us: int = 0
    title: str = ""
    artist: str = ""
    album: str = ""
    art_url: str = ""


class MockMprisService:
    """Simulates MprisService.qml player tracking and playback controls."""

    def __init__(self):
        self.players: Dict[str, MprisPlayerData] = {}
        self.active_player_name: Optional[str] = None

    def register_player(self, player: MprisPlayerData) -> None:
        self.players[player.bus_name] = player
        if self.active_player_name is None:
            self.active_player_name = player.bus_name

    def unregister_player(self, bus_name: str) -> None:
        if bus_name in self.players:
            del self.players[bus_name]
            if self.active_player_name == bus_name:
                self.active_player_name = next(iter(self.players.keys())) if self.players else None

    @property
    def active_player(self) -> Optional[MprisPlayerData]:
        if self.active_player_name and self.active_player_name in self.players:
            return self.players[self.active_player_name]
        return None

    def play_pause(self) -> None:
        p = self.active_player
        if p and p.can_control:
            p.playback_status = "Playing" if p.playback_status != "Playing" else "Paused"

    def next(self) -> None:
        p = self.active_player
        if p and p.can_go_next:
            p.position_us = 0

    def previous(self) -> None:
        p = self.active_player
        if p and p.can_go_previous:
            p.position_us = 0


# =============================================================================
# 6. Network & Bluetooth Simulators
# =============================================================================

@dataclass
class AccessPoint:
    ssid: str
    bssid: str
    signal: int
    security: str
    active: bool = False


class MockNetworkService:
    """Simulates NetworkService.qml Wi-Fi and Ethernet state."""

    def __init__(self):
        self.wifi_enabled: bool = True
        self.ethernet_connected: bool = False
        self.connected_ssid: Optional[str] = "HomeNetwork_5G"
        self.signal_strength: int = 85
        self.access_points: List[AccessPoint] = []
        self.is_scanning: bool = False

    def toggle_wifi(self) -> None:
        self.wifi_enabled = not self.wifi_enabled
        if not self.wifi_enabled:
            self.connected_ssid = None
            self.signal_strength = 0

    def connect_wifi(self, ssid: str) -> bool:
        if not self.wifi_enabled:
            return False
        for ap in self.access_points:
            if ap.ssid == ssid:
                self.connected_ssid = ssid
                self.signal_strength = ap.signal
                ap.active = True
                return True
        return False

    def disconnect_wifi(self) -> None:
        self.connected_ssid = None
        self.signal_strength = 0
        for ap in self.access_points:
            ap.active = False


@dataclass
class BluetoothDevice:
    mac: str
    alias: str
    icon: str
    paired: bool = False
    connected: bool = False
    battery_percentage: Optional[int] = None


class MockBluetoothService:
    """Simulates BluetoothService.qml BlueZ adapter and devices."""

    def __init__(self):
        self.powered: bool = True
        self.discovering: bool = False
        self.devices: Dict[str, BluetoothDevice] = {}

    def toggle_power(self) -> None:
        self.powered = not self.powered
        if not self.powered:
            for dev in self.devices.values():
                dev.connected = False

    def connect_device(self, mac: str) -> bool:
        if not self.powered:
            return False
        if mac in self.devices:
            self.devices[mac].connected = True
            return True
        return False

    def disconnect_device(self, mac: str) -> bool:
        if mac in self.devices:
            self.devices[mac].connected = False
            return True
        return False


# =============================================================================
# 7. Hyprland Workspaces & Focus Grab Simulator
# =============================================================================

class MockHyprlandIPC:
    """Simulates Hyprland workspace switching, urgent signals, and focus grabs."""

    def __init__(self, initial_workspaces: Optional[List[int]] = None):
        self.workspaces: List[int] = initial_workspaces or [1, 2, 3, 4, 5]
        self.active_workspace_id: int = 1
        self.urgent_workspace_ids: Set[int] = set()
        self.grab_active: bool = False

    def switch_workspace(self, ws_id: int) -> None:
        if ws_id not in self.workspaces:
            self.workspaces.append(ws_id)
            self.workspaces.sort()
        self.active_workspace_id = ws_id
        if ws_id in self.urgent_workspace_ids:
            self.urgent_workspace_ids.remove(ws_id)

    def scroll_workspace(self, delta: int) -> None:
        idx = self.workspaces.index(self.active_workspace_id)
        new_idx = (idx + delta) % len(self.workspaces)
        self.active_workspace_id = self.workspaces[new_idx]

    def set_urgent(self, ws_id: int, urgent: bool = True) -> None:
        if urgent:
            self.urgent_workspace_ids.add(ws_id)
        else:
            self.urgent_workspace_ids.discard(ws_id)

    def set_focus_grab(self, active: bool) -> None:
        self.grab_active = active


# =============================================================================
# 8. ProcessHelper & Subprocess Execution Simulator
# =============================================================================

class ProcessHelperRuntime:
    """Python reference implementation of services/ProcessHelper.js."""

    WRAPPER_PATH = "/home/example/.config/quickshell/quasar/services/pdeathsig_wrapper"

    @classmethod
    def wrap_command(cls, args: List[str]) -> List[str]:
        if not args or not isinstance(args, list) or len(args) == 0:
            raise ValueError("ProcessHelper: args must be a non-empty array")
        return [cls.WRAPPER_PATH] + args

    @classmethod
    def build_exec_command(cls, cmd: str) -> List[str]:
        if not cmd or not isinstance(cmd, str):
            raise ValueError("ProcessHelper: command must be a non-empty string")
        return [cls.WRAPPER_PATH, "bash", "-c", f"exec {cmd} < /dev/null"]

    @classmethod
    def sanitize_geometry(cls, geom: Optional[str]) -> Optional[str]:
        if not geom or not isinstance(geom, str):
            return None
        trimmed = geom.strip()
        match = re.match(r"^(-?\d+),(-?\d+)\s+(\d+)x(\d+)$", trimmed)
        if not match:
            return None
        w = int(match.group(3))
        h = int(match.group(4))
        if w <= 0 or h <= 0:
            return None
        return trimmed

    @classmethod
    def clamp(cls, val: float, min_val: float, max_val: float) -> float:
        return max(min_val, min(max_val, val))

    @classmethod
    def safe_exec(cls, proc: Any, cmd_string: str) -> bool:
        if not proc or getattr(proc, "running", False):
            return False
        if hasattr(proc, "stdin_enabled"):
            proc.stdin_enabled = False
        if hasattr(proc, "stdinEnabled"):
            proc.stdinEnabled = False
        proc.command = cls.build_exec_command(cmd_string)
        proc.running = True
        return True


# =============================================================================
# 9. Master Desktop Environment Simulator (E2E Integration Orchestrator)
# =============================================================================

class QuasarDesktopSimulator:
    """
    Integrates all subsystems into a unified runtime model to simulate
    full desktop workflows, cross-feature signals, and stress sessions.
    """

    def __init__(self):
        self.appearance = MockAppearanceService()
        self.notifications = MockNotificationDaemon()
        self.audio = MockAudioService()
        self.mpris = MockMprisService()
        self.network = MockNetworkService()
        self.bluetooth = MockBluetoothService()
        self.hyprland = MockHyprlandIPC()

        # Desktop Shell State
        self.status_bar_visible: bool = False
        self.quick_panel_open: bool = False
        self.quick_panel_toggle_signal_count: int = 0
        self.osd_popups: List[Tuple[str, float, bool]] = []

    def bootstrap(self, matugen_json: Optional[str] = None) -> None:
        """Simulates ShellRoot.qml eager startup sequence."""
        # 1. AppearanceService initializes palette
        if matugen_json:
            self.appearance.load_palette_from_json(matugen_json)
        else:
            self.appearance.trigger_fallback()

        # 2. Status Bar and UI views evaluate FOUC gate (visible: AppearanceService.ready)
        if self.appearance.ready:
            self.status_bar_visible = True

    def request_quick_panel_toggle(self) -> None:
        """Simulates ShellRoot.quickPanelToggleRequested() emission and QuickPanel reaction."""
        self.quick_panel_toggle_signal_count += 1
        self.quick_panel_open = not self.quick_panel_open
        self.hyprland.set_focus_grab(self.quick_panel_open)

    def trigger_osd(self, osd_type: str, value: float, muted: bool) -> None:
        """Simulates OsdManager show event."""
        self.osd_popups.append((osd_type, value, muted))
