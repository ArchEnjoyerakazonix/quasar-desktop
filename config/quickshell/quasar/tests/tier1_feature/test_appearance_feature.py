"""
Tier 1 Feature Tests: Appearance & Matugen Theming (Phase 3 / R2)
==================================================================

Validates:
- Matugen M3 color palette generation from JSON/wallpapers
- Built-in Dark Mode fallback palette
- Singleton eager initialization and 'ready' gate
- Material Design 3 token consistency and contrast thresholds
- QML static contract validation for AppearanceService.qml
"""

import json
from pathlib import Path
import pytest

from tests.test_harness import (
    M3ColorPalette,
    MockAppearanceService,
    QmlContractAnalyzer,
    calculate_contrast_ratio,
    get_project_root,
    verify_qmldir_entry,
)


class TestAppearanceFeature:
    """Validates Matugen palette parsing, fallbacks, and token semantics."""

    def test_matugen_valid_palette_generation(self, mock_appearance: MockAppearanceService, fixtures_dir: Path):
        """Feature 2.1: Verify parsing standard Matugen M3 output JSON."""
        json_path = fixtures_dir / "matugen_valid.json"
        raw_json = json_path.read_text(encoding="utf-8")

        success = mock_appearance.load_palette_from_json(raw_json, mode="dark")
        assert success is True
        assert mock_appearance.ready is True
        assert mock_appearance.colors.primary == "#d0bcff"
        assert mock_appearance.colors.surface == "#141218"
        assert mock_appearance.colors.on_surface == "#e6e0e9"

    def test_appearance_dark_fallback_on_empty_or_failure(self, mock_appearance: MockAppearanceService):
        """Feature 2.2: Verify default dark fallback palette when Matugen is absent."""
        mock_appearance.trigger_fallback()
        assert mock_appearance.ready is True
        assert mock_appearance.colors.primary == "#d0bcff"
        assert mock_appearance.colors.on_primary == "#381e72"
        assert mock_appearance.colors.background == "#141218"

    def test_appearance_ready_gate_transition(self, mock_appearance: MockAppearanceService, fixtures_dir: Path):
        """Feature 2.3: Verify ready gate flag transitions from False to True upon init."""
        assert mock_appearance.ready is False

        raw_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")
        mock_appearance.load_palette_from_json(raw_json)
        assert mock_appearance.ready is True

    def test_m3_token_consistency_and_contrast_ratios(self, mock_appearance: MockAppearanceService, fixtures_dir: Path):
        """Feature 2.4: Verify all standard M3 tokens exist and satisfy WCAG 2.1 contrast."""
        raw_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")
        mock_appearance.load_palette_from_json(raw_json)

        tokens = mock_appearance.colors.to_dict()
        required_keys = [
            "primary", "on_primary", "primary_container", "on_primary_container",
            "secondary", "on_secondary", "secondary_container", "on_secondary_container",
            "tertiary", "on_tertiary", "tertiary_container", "on_tertiary_container",
            "error", "on_error", "surface", "on_surface", "outline"
        ]
        for key in required_keys:
            assert key in tokens, f"Missing standard M3 token: {key}"
            assert tokens[key].startswith("#"), f"Token {key} must be a valid hex color string"

        # Check surface vs on_surface contrast
        surface_contrast = calculate_contrast_ratio(tokens["surface"], tokens["on_surface"])
        assert surface_contrast >= 4.5, f"WCAG AA contrast failure: surface vs on_surface is {surface_contrast:.2f}"

        # Check primary vs on_primary contrast
        primary_contrast = calculate_contrast_ratio(tokens["primary"], tokens["on_primary"])
        assert primary_contrast >= 3.0, f"Contrast failure: primary vs on_primary is {primary_contrast:.2f}"

    def test_light_palette_generation(self, mock_appearance: MockAppearanceService, fixtures_dir: Path):
        """Feature 2.5: Verify light mode palette extraction."""
        raw_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")
        mock_appearance.load_palette_from_json(raw_json, mode="light")
        assert mock_appearance.ready is True
        assert mock_appearance.colors.primary == "#6750a4"
        assert mock_appearance.colors.surface == "#fef7ff"


class TestAppearanceStaticContracts:
    """Validates QML static contracts for AppearanceService."""

    def test_appearance_service_qml_contract(self, project_root: Path):
        """Feature 2.6: Verify AppearanceService singleton declaration and ready property."""
        service_path = project_root / "services" / "AppearanceService.qml"
        if service_path.exists():
            analyzer = QmlContractAnalyzer(service_path)
            assert analyzer.is_singleton(), "AppearanceService.qml must declare pragma Singleton"
            assert analyzer.has_property("ready", "bool"), "AppearanceService must expose property bool ready"
            assert analyzer.has_property("colors") or analyzer.has_property("primary") or analyzer.has_property("surface")
            assert verify_qmldir_entry(project_root / "services" / "qmldir", "AppearanceService", "AppearanceService.qml", is_singleton=True)
