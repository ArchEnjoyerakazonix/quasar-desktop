"""
Tier 2 Boundary Tests: Appearance & Theming Edge Cases
======================================================

Validates:
- Corrupted and malformed Matugen JSON files
- Missing/invalid wallpaper image paths
- Process crash / failure fallback to standard dark theme
- Low-contrast / inverted color palette sanitization
- Rapid theme toggling stress
"""

from pathlib import Path
import pytest

from tests.test_harness import (
    M3ColorPalette,
    MockAppearanceService,
    calculate_contrast_ratio,
    hex_to_rgb,
)


class TestAppearanceBoundary:
    """Validates resilience of AppearanceService against corrupt inputs and extreme cases."""

    def test_corrupt_matugen_json_fallback(self, mock_appearance: MockAppearanceService, fixtures_dir: Path):
        """Boundary 2.1: Ingest corrupt JSON and ensure automatic dark fallback is applied."""
        corrupt_path = fixtures_dir / "matugen_corrupt.json"
        raw_json = corrupt_path.read_text(encoding="utf-8")

        success = mock_appearance.load_palette_from_json(raw_json)
        assert success is False
        assert mock_appearance.ready is True
        assert mock_appearance.colors.primary == "#d0bcff"
        assert mock_appearance.colors.surface == "#141218"

    def test_missing_wallpaper_path_recovery(self, mock_appearance: MockAppearanceService):
        """Boundary 2.2: Missing wallpaper or non-existent file triggers safe fallback."""
        mock_appearance.wallpaper_path = "/non/existent/wallpaper/image.png"
        mock_appearance.trigger_fallback()
        assert mock_appearance.ready is True
        assert mock_appearance.colors.primary == "#d0bcff"

    def test_low_contrast_palette_sanitization(self, mock_appearance: MockAppearanceService, fixtures_dir: Path):
        """Boundary 2.3: Reject zero/low-contrast palette and enforce accessible fallback."""
        low_contrast_path = fixtures_dir / "matugen_low_contrast.json"
        raw_json = low_contrast_path.read_text(encoding="utf-8")

        mock_appearance.load_palette_from_json(raw_json)
        # Should detect contrast ratio < 3.0 on primary vs on_primary and apply fallback
        ratio = calculate_contrast_ratio(mock_appearance.colors.on_primary, mock_appearance.colors.primary)
        assert ratio >= 3.0
        assert mock_appearance.colors.primary == "#d0bcff"

    def test_rapid_successive_theme_switching(self, mock_appearance: MockAppearanceService, fixtures_dir: Path):
        """Boundary 2.4: Rapidly toggle theme 50 times between dark, light, and fallback."""
        valid_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")

        for i in range(50):
            if i % 3 == 0:
                mock_appearance.load_palette_from_json(valid_json, mode="dark")
                assert mock_appearance.colors.primary == "#d0bcff"
            elif i % 3 == 1:
                mock_appearance.load_palette_from_json(valid_json, mode="light")
                assert mock_appearance.colors.primary == "#6750a4"
            else:
                mock_appearance.trigger_fallback()
                assert mock_appearance.colors.primary == "#d0bcff"

        assert mock_appearance.generation_count == 50
        assert mock_appearance.ready is True

    def test_hex_conversion_boundary_checks(self):
        """Boundary 2.5: Verify hex color parsing with invalid syntax, short hex, and uppercase."""
        assert hex_to_rgb("#FFFFFF") == (255, 255, 255)
        assert hex_to_rgb("#000") == (0, 0, 0)
        assert hex_to_rgb("123456") == (0x12, 0x34, 0x56)

        with pytest.raises(ValueError):
            hex_to_rgb("#12")
        with pytest.raises(ValueError):
            hex_to_rgb("invalid_hex")
