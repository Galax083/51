"""Unit tests for the baked glTF animation pack, audit script, and studio bundle importer."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
TOOLS_DIR = PROJECT_ROOT / "tools"
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

import audit_animation_pipeline  # noqa: E402
import build_humanoid_animation_pack  # noqa: E402
import import_studio_bundle  # noqa: E402


def _make_zip(dest: Path, files: dict[str, bytes]) -> Path:
    with zipfile.ZipFile(dest, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for name, data in files.items():
            zf.writestr(name, data)
    return dest


class TestAnimationPipeline(unittest.TestCase):
    def test_repo_animation_pipeline_audit_passes(self) -> None:
        ok, rows, errors = audit_animation_pipeline.run_audit(PROJECT_ROOT)
        self.assertTrue(ok, f"Audit failed: {errors}")
        self.assertGreater(len(rows), 7)

    def test_expanded_animation_pack_contains_all_required_states_with_channels(self) -> None:
        self.assertEqual(
            set(audit_animation_pipeline.REQUIRED_STATES),
            set(build_humanoid_animation_pack.STATE_NAMES),
        )
        pack_path = (
            PROJECT_ROOT / "assets" / "studio_3d" / "animations" / "humanoid_combat_pack" / "humanoid_combat_pack.glb"
        )
        gltf = audit_animation_pipeline.parse_glb_json(pack_path)
        anims_by_name = {str(a.get("name", "")): a for a in gltf.get("animations", [])}
        for state in audit_animation_pipeline.REQUIRED_STATES:
            self.assertIn(state, anims_by_name, f"Missing clip '{state}' in humanoid_combat_pack.glb")
            self.assertGreater(
                len(anims_by_name[state].get("channels", [])),
                0,
                f"Clip '{state}' must have at least one keyframed channel",
            )

    def test_all_seven_fighters_approved_and_retargeted(self) -> None:
        for fid in audit_animation_pipeline.REQUIRED_FIGHTERS:
            fdir = PROJECT_ROOT / "assets" / "studio_3d" / "fighters" / fid
            meta = json.loads((fdir / "asset_meta.json").read_text(encoding="utf-8-sig"))
            self.assertIs(meta.get("visual_approved"), True, f"{fid} visual_approved must be true")
            imp = (fdir / f"{fid}.glb.import").read_text(encoding="utf-8")
            self.assertIn("res://resources/rigs/humanoid_bone_map.tres", imp)
            self.assertIn("retarget/bone_map", imp)

    def test_import_studio_bundle_accepts_valid_animation_pack(self) -> None:
        glb_bytes = build_humanoid_animation_pack.build_humanoid_animation_pack_glb()
        manifest = {
            "schema_version": 1,
            "source_app": "SIAG-3D-Asset-Forge",
            "project": "The Slaughter~out!?",
            "target_engine": "Godot 4.8",
            "asset_id": "test_combat_pack",
            "asset_type": "animation_pack",
            "coord_system": "Y-Up, -Z Forward",
            "normal_format": "OpenGL +Y",
            "files": ["test_combat_pack.glb", "asset_meta.json"],
        }
        meta = {
            "asset_id": "test_combat_pack",
            "asset_type": "animation_pack",
            "coord_system": "Y-Up, -Z Forward",
            "normal_format": "OpenGL +Y",
        }
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            bundle = _make_zip(
                tmp_path / "pack.zip",
                {
                    "sla_bundle_manifest.json": json.dumps(manifest).encode("utf-8"),
                    "test_combat_pack.glb": glb_bytes,
                    "asset_meta.json": json.dumps(meta).encode("utf-8"),
                },
            )
            res = import_studio_bundle.validate_bundle(bundle, tmp_path)
            self.assertTrue(res.ok, f"Expected valid animation_pack, got errors: {res.errors}")
            dests = {pw.dest_rel: pw.data for pw in res.planned_writes}
            self.assertIn(
                "assets/studio_3d/animations/test_combat_pack/test_combat_pack.glb",
                dests,
            )
            imp_key = "assets/studio_3d/animations/test_combat_pack/test_combat_pack.glb.import"
            self.assertIn(imp_key, dests)
            imp_text = dests[imp_key].decode("utf-8")
            self.assertIn('importer="animation_library"', imp_text)
            self.assertIn("res://resources/rigs/humanoid_bone_map.tres", imp_text)

    def test_import_studio_bundle_rejects_empty_animation_pack(self) -> None:
        # Take a fighter GLB (which has 0 animations) and try to import as animation_pack
        fighter_glb = (PROJECT_ROOT / "assets" / "studio_3d" / "fighters" / "aledez" / "aledez.glb").read_bytes()
        manifest = {
            "schema_version": 1,
            "source_app": "SIAG-3D-Asset-Forge",
            "project": "The Slaughter~out!?",
            "target_engine": "Godot 4.8",
            "asset_id": "empty_pack",
            "asset_type": "animation_pack",
            "coord_system": "Y-Up, -Z Forward",
            "normal_format": "OpenGL +Y",
            "files": ["empty_pack.glb", "asset_meta.json"],
        }
        meta = {
            "asset_id": "empty_pack",
            "asset_type": "animation_pack",
            "coord_system": "Y-Up, -Z Forward",
            "normal_format": "OpenGL +Y",
        }
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            bundle = _make_zip(
                tmp_path / "empty_pack.zip",
                {
                    "sla_bundle_manifest.json": json.dumps(manifest).encode("utf-8"),
                    "empty_pack.glb": fighter_glb,
                    "asset_meta.json": json.dumps(meta).encode("utf-8"),
                },
            )
            res = import_studio_bundle.validate_bundle(bundle, tmp_path)
            self.assertFalse(res.ok)
            self.assertTrue(
                any("baked glTF animations" in e for e in res.errors),
                f"Expected animation error, got: {res.errors}",
            )


if __name__ == "__main__":
    unittest.main()
