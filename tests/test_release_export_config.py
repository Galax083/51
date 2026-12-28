import configparser
import pathlib
import re
import unittest

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent


def _parse_godot_ini(path: pathlib.Path) -> configparser.ConfigParser:
    parser = configparser.ConfigParser(interpolation=None)
    parser.optionxform = str
    # project.godot has leading comments with ';' and multi-line values;
    # for targeted section inspection we parse cleanly.
    parser.read(path, encoding="utf-8")
    return parser


def _parse_autoloads(project_godot: pathlib.Path) -> dict[str, str]:
    autoloads: dict[str, str] = {}
    in_section = False
    for raw_line in project_godot.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            in_section = line == "[autoload]"
            continue
        if in_section and "=" in line:
            key, val = line.split("=", 1)
            autoloads[key.strip()] = val.strip().strip('"')
    return autoloads


class TestReleaseExportConfig(unittest.TestCase):
    def test_windows_release_preset_excludes_debug_and_qa_scripts(self) -> None:
        cfg = _parse_godot_ini(REPO_ROOT / "export_presets.cfg")
        self.assertEqual(cfg["preset.0"]["name"].strip('"'), "Windows Desktop")
        exclude_raw = cfg["preset.0"]["exclude_filter"].strip('"')
        exclude_items = {item.strip() for item in exclude_raw.split(",") if item.strip()}
        for required in (
            "docs/*",
            "scripts/debug/*",
            "scripts/tools/*",
            "scripts/ui/DevOverlay.gd",
        ):
            self.assertIn(
                required,
                exclude_items,
                f"Windows Desktop release preset must exclude {required}",
            )
        self.assertEqual(
            cfg["preset.0.options"]["debug/export_console_wrapper"].strip(),
            "0",
        )

    def test_alpha_qa_preset_retains_debug_scripts_with_alpha_debug_feature(self) -> None:
        cfg = _parse_godot_ini(REPO_ROOT / "export_presets.cfg")
        self.assertEqual(
            cfg["preset.1"]["name"].strip('"'),
            "Windows Desktop (Alpha QA)",
        )
        features_raw = cfg["preset.1"]["custom_features"].strip('"')
        features = {f.strip() for f in features_raw.split(",") if f.strip()}
        self.assertIn("alpha_debug", features)
        exclude_raw = cfg["preset.1"]["exclude_filter"].strip('"')
        exclude_items = {item.strip() for item in exclude_raw.split(",") if item.strip()}
        for kept in ("scripts/debug/*", "scripts/tools/*", "scripts/ui/DevOverlay.gd"):
            self.assertNotIn(
                kept,
                exclude_items,
                f"Alpha QA preset should retain {kept}",
            )

    def test_project_autoloads_use_dynamic_bootstrapper(self) -> None:
        autoloads = _parse_autoloads(REPO_ROOT / "project.godot")
        self.assertNotIn("LiveQaRunner", autoloads)
        self.assertNotIn("DebugSuite", autoloads)
        self.assertEqual(
            autoloads.get("DevToolsBootstrapper"),
            "*res://scripts/autoload/DevToolsBootstrapper.gd",
        )
        self.assertTrue(
            (REPO_ROOT / "scripts" / "autoload" / "DevToolsBootstrapper.gd").is_file()
        )

    def test_production_scripts_have_no_static_debug_class_references(self) -> None:
        excluded_prefixes = (
            "scripts/debug/",
            "scripts/tools/",
            "scripts/ui/DevOverlay.gd",
        )
        forbidden_types = (
            "DevOverlay",
            "DebugSuite",
            "LiveQaRunner",
            "ReproSnapshotExporter",
            "DebugGizmos3D",
            "RuntimeWatchdog",
        )
        # Match static type annotations (: Type), constructor calls (Type.new),
        # `is Type` / `as Type` checks, or bare autoload member access (Type.method).
        type_pattern = re.compile(
            r"(?::\s*|\bis\s+|\bas\s+|\b)(?:"
            + "|".join(forbidden_types)
            + r")(?:\s*\.|\b)"
        )

        offenders: list[str] = []
        for gd_file in sorted((REPO_ROOT / "scripts").rglob("*.gd")):
            rel = gd_file.relative_to(REPO_ROOT).as_posix()
            if rel.startswith(excluded_prefixes):
                continue
            for lineno, raw_line in enumerate(
                gd_file.read_text(encoding="utf-8").splitlines(), start=1
            ):
                # Strip comments and string literals before checking identifiers.
                code = re.sub(r'"(?:\\.|[^"\\])*"', '""', raw_line)
                code = code.split("#", 1)[0]
                if type_pattern.search(code):
                    offenders.append(f"{rel}:{lineno}: {raw_line.strip()}")

        self.assertEqual(
            offenders,
            [],
            "Production scripts must not statically reference excluded debug/QA classes:\n"
            + "\n".join(offenders),
        )

    def test_qa_scripts_do_not_rely_on_removed_global_autoload_identifiers(self) -> None:
        bare_autoload_pattern = re.compile(r"\b(?:DebugSuite|LiveQaRunner)\s*\.")
        offenders: list[str] = []
        for rel in ("scripts/tools/LiveQaRunner.gd", "scripts/tools/verify_project.gd"):
            gd_file = REPO_ROOT / rel
            for lineno, raw_line in enumerate(
                gd_file.read_text(encoding="utf-8").splitlines(), start=1
            ):
                code = re.sub(r'"(?:\\.|[^"\\])*"', '""', raw_line)
                code = code.split("#", 1)[0]
                if bare_autoload_pattern.search(code):
                    offenders.append(f"{rel}:{lineno}: {raw_line.strip()}")

        self.assertEqual(
            offenders,
            [],
            "QA scripts must not call removed global autoload identifiers directly:\n"
            + "\n".join(offenders),
        )


if __name__ == "__main__":
    unittest.main()
