#!/usr/bin/env python3
"""CI lint guardrail forbidding inline UI theme overrides outside UiThemeFactory.gd.

Scans `scripts/**/*.gd` (excluding `scripts/ui/UiThemeFactory.gd`) and fails with a
non-zero exit code if any script invokes `add_theme_*_override(...)` or
`StyleBoxFlat.new(...)`.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ALLOWED_RELATIVE_PATHS = frozenset({"scripts/ui/UiThemeFactory.gd"})
FORBIDDEN_PATTERN = re.compile(r"\b(?:add_theme_\w+_override|StyleBoxFlat\.new)\s*\(")


def _strip_gdscript_comment(line: str) -> str:
    """Remove trailing `# ...` comments outside string literals."""
    in_single = False
    in_double = False
    escaped = False
    for idx, ch in enumerate(line):
        if escaped:
            escaped = False
            continue
        if ch == "\\":
            escaped = True
            continue
        if ch == "'" and not in_double:
            in_single = not in_single
        elif ch == '"' and not in_single:
            in_double = not in_double
        elif ch == "#" and not in_single and not in_double:
            return line[:idx]
    return line


def scan_scripts(repo_root: Path) -> list[tuple[str, int, str]]:
    """Return a list of (relative_path, line_number, line_text) violations."""
    scripts_dir = repo_root / "scripts"
    if not scripts_dir.is_dir():
        return []

    violations: list[tuple[str, int, str]] = []
    for gd_file in sorted(scripts_dir.rglob("*.gd")):
        rel_path = gd_file.relative_to(repo_root).as_posix()
        if rel_path in ALLOWED_RELATIVE_PATHS:
            continue
        text = gd_file.read_text(encoding="utf-8")
        for lineno, raw_line in enumerate(text.splitlines(), 1):
            code_part = _strip_gdscript_comment(raw_line)
            if FORBIDDEN_PATTERN.search(code_part):
                violations.append((rel_path, lineno, raw_line.strip()))
    return violations


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Fail if GDScript files outside scripts/ui/UiThemeFactory.gd use inline theme overrides."
    )
    parser.add_argument(
        "--root",
        type=Path,
        default=ROOT,
        help="Repository root directory containing scripts/ (defaults to repo root).",
    )
    args = parser.parse_args(argv)

    violations = scan_scripts(args.root.resolve())
    if violations:
        for rel_path, lineno, line_text in violations:
            print(
                f"::error file={rel_path},line={lineno}::Forbidden inline theme override outside "
                f"scripts/ui/UiThemeFactory.gd: {line_text}",
                file=sys.stderr,
            )
        print(
            f"UI theme lint failed: {len(violations)} forbidden inline theme override(s) found.",
            file=sys.stderr,
        )
        return 1

    print("UI theme lint passed: 0 inline theme overrides outside scripts/ui/UiThemeFactory.gd.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
