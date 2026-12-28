#!/usr/bin/env python3
"""Unit tests for tools/lint_ui_theme_overrides.py."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
if str(ROOT / "tools") not in sys.path:
    sys.path.insert(0, str(ROOT / "tools"))

import lint_ui_theme_overrides  # noqa: E402


class TestLintUiThemeOverrides(unittest.TestCase):
    def test_repository_scripts_pass(self) -> None:
        violations = lint_ui_theme_overrides.scan_scripts(ROOT)
        self.assertEqual(violations, [], f"Expected 0 violations, found: {violations}")
        self.assertEqual(lint_ui_theme_overrides.main(["--root", str(ROOT)]), 0)

    def test_fails_on_raw_font_size_override_outside_factory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_root = Path(tmp)
            bad_file = tmp_root / "scripts" / "ui" / "SyntheticBadOverlay.gd"
            bad_file.parent.mkdir(parents=True, exist_ok=True)
            bad_file.write_text(
                'extends Control\nfunc _ready() -> void:\n\tadd_theme_font_size_override("font_size", 11)\n',
                encoding="utf-8",
            )
            violations = lint_ui_theme_overrides.scan_scripts(tmp_root)
            self.assertEqual(len(violations), 1)
            self.assertEqual(violations[0][0], "scripts/ui/SyntheticBadOverlay.gd")
            self.assertEqual(violations[0][1], 3)
            self.assertEqual(lint_ui_theme_overrides.main(["--root", str(tmp_root)]), 1)

    def test_fails_on_raw_stylebox_flat_new_outside_factory(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_root = Path(tmp)
            bad_file = tmp_root / "scripts" / "ui" / "SyntheticStyleBox.gd"
            bad_file.parent.mkdir(parents=True, exist_ok=True)
            bad_file.write_text(
                "extends Control\nfunc _make() -> StyleBoxFlat:\n\treturn StyleBoxFlat.new()\n",
                encoding="utf-8",
            )
            violations = lint_ui_theme_overrides.scan_scripts(tmp_root)
            self.assertEqual(len(violations), 1)
            self.assertEqual(lint_ui_theme_overrides.main(["--root", str(tmp_root)]), 1)

    def test_allows_factory_and_comments(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_root = Path(tmp)
            factory = tmp_root / "scripts" / "ui" / "UiThemeFactory.gd"
            factory.parent.mkdir(parents=True, exist_ok=True)
            factory.write_text(
                'extends RefCounted\nstatic func f(c: Control) -> void:\n\tc.add_theme_font_size_override("font_size", 14)\n\tvar _sb := StyleBoxFlat.new()\n',
                encoding="utf-8",
            )
            comment_only = tmp_root / "scripts" / "ui" / "CleanScript.gd"
            comment_only.write_text(
                'extends Control\n# Never call add_theme_font_size_override("font_size", 11) or StyleBoxFlat.new()\n',
                encoding="utf-8",
            )
            violations = lint_ui_theme_overrides.scan_scripts(tmp_root)
            self.assertEqual(violations, [])
            self.assertEqual(lint_ui_theme_overrides.main(["--root", str(tmp_root)]), 0)


if __name__ == "__main__":
    unittest.main()
