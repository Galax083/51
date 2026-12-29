"""Unit tests for the baked glTF animation pack, audit script, and studio bundle importer."""

from __future__ import annotations

import json
import re
import shutil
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

    def test_all_seven_fighters_have_dedicated_animation_packs_and_signatures(self) -> None:
        for fid in audit_animation_pipeline.REQUIRED_FIGHTERS:
            anim_dir = PROJECT_ROOT / "assets" / "studio_3d" / "animations" / fid
            glb_path = anim_dir / f"{fid}_anims.glb"
            self.assertTrue(glb_path.is_file(), f"Missing {glb_path}")
            self.assertTrue((anim_dir / "asset_meta.json").is_file(), f"Missing asset_meta.json for {fid}")
            self.assertTrue(
                (anim_dir / "sla_bundle_manifest.json").is_file(), f"Missing sla_bundle_manifest.json for {fid}"
            )
            imp_path = anim_dir / f"{fid}_anims.glb.import"
            self.assertTrue(imp_path.is_file(), f"Missing {imp_path}")
            imp_text = imp_path.read_text(encoding="utf-8")
            self.assertIn('importer="animation_library"', imp_text)
            self.assertIn("res://resources/rigs/humanoid_bone_map.tres", imp_text)

            row = audit_animation_pipeline.audit_glb(glb_path, PROJECT_ROOT)
            self.assertEqual(row["skins"], 1, f"{fid} anim pack must have 1 skin")
            self.assertEqual(row["joints"], 16, f"{fid} anim pack must have 16 joints")
            for state in audit_animation_pipeline.REQUIRED_STATES:
                self.assertIn(state, row["animation_names"], f"{fid} anim pack missing state {state}")
                self.assertGreater(row["anim_channels_by_name"].get(state, 0), 0, f"{fid} state {state} has 0 channels")
            self.assertIn("hit_flinch_upper", row["animation_names"])

            expected_sigs = build_humanoid_animation_pack.discover_fighter_signature_clips(fid, PROJECT_ROOT)
            for sig in expected_sigs:
                self.assertIn(sig, row["animation_names"], f"{fid} anim pack missing signature clip {sig}")

    def test_fighters_have_distinct_weapon_matched_poses(self) -> None:
        sonny_idle = build_humanoid_animation_pack._sample_fighter_pose("sonny_sawjer", "idle", 0.25)
        aledez_idle = build_humanoid_animation_pack._sample_fighter_pose("aledez", "idle", 0.25)
        manuelito_idle = build_humanoid_animation_pack._sample_fighter_pose("manuelito", "idle", 0.25)
        nasty_idle = build_humanoid_animation_pack._sample_fighter_pose("nastysean", "idle", 0.25)
        self.assertNotEqual(sonny_idle, aledez_idle)
        self.assertNotEqual(manuelito_idle, nasty_idle)
        self.assertNotEqual(sonny_idle, manuelito_idle)

        sonny_atk = build_humanoid_animation_pack._sample_fighter_pose("sonny_sawjer", "attack", 0.5)
        aledez_atk = build_humanoid_animation_pack._sample_fighter_pose("aledez", "attack", 0.5)
        self.assertNotEqual(sonny_atk, aledez_atk)

    def test_audit_fails_when_fighter_pack_missing_or_incomplete(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_root = Path(tmp)
            # Copy only the minimal assets tree needed for run_audit
            shutil.copytree(
                PROJECT_ROOT / "assets" / "studio_3d" / "fighters", tmp_root / "assets" / "studio_3d" / "fighters"
            )
            shutil.copytree(
                PROJECT_ROOT / "assets" / "studio_3d" / "animations", tmp_root / "assets" / "studio_3d" / "animations"
            )
            ok, _, errors = audit_animation_pipeline.run_audit(tmp_root)
            self.assertTrue(ok, f"Baseline temp audit failed: {errors}")

            # 1) Remove sonny_sawjer's animation pack -> audit must fail
            sonny_glb = tmp_root / "assets" / "studio_3d" / "animations" / "sonny_sawjer" / "sonny_sawjer_anims.glb"
            sonny_backup = sonny_glb.read_bytes()
            sonny_glb.unlink()
            ok_missing, _, errs_missing = audit_animation_pipeline.run_audit(tmp_root)
            self.assertFalse(ok_missing)
            self.assertTrue(any("sonny_sawjer" in e for e in errs_missing), f"Unexpected errors: {errs_missing}")

            # 2) Write a pack omitting 'ko' -> audit must fail
            incomplete_specs = [
                s
                for s in build_humanoid_animation_pack.get_fighter_clip_specs("sonny_sawjer", PROJECT_ROOT)
                if s[0] != "ko"
            ]
            incomplete_glb = build_humanoid_animation_pack._build_glb_for_clips(
                "sonny_sawjer_anims",
                incomplete_specs,
                lambda c, p: build_humanoid_animation_pack._sample_fighter_pose("sonny_sawjer", c, p),
            )
            sonny_glb.write_bytes(incomplete_glb)
            ok_incomp, _, errs_incomp = audit_animation_pipeline.run_audit(tmp_root)
            self.assertFalse(ok_incomp)
            self.assertTrue(
                any("missing required states" in e and "ko" in e for e in errs_incomp),
                f"Unexpected errors: {errs_incomp}",
            )

            # Restore and confirm pass
            sonny_glb.write_bytes(sonny_backup)
            ok_restored, _, errs_restored = audit_animation_pipeline.run_audit(tmp_root)
            self.assertTrue(ok_restored, f"Restored audit failed: {errs_restored}")

    def test_upper_body_filter_tracks_match_mapped_bones_in_bone_map(self) -> None:
        bm_text = (PROJECT_ROOT / "resources" / "rigs" / "humanoid_bone_map.tres").read_text(encoding="utf-8")
        mapped_bones: set[str] = set()
        for match in re.finditer(r'^bone_map/([A-Za-z0-9_]+)\s*=\s*&"([^"]*)"', bm_text, flags=re.MULTILINE):
            if match.group(2):
                mapped_bones.add(match.group(1))

        rig_profile_text = (PROJECT_ROOT / "scripts" / "visual" / "CharacterRigProfile.gd").read_text(encoding="utf-8")
        block_match = re.search(
            r"const UPPER_BODY_FILTER_TRACKS:\s*Array\[String\]\s*=\s*\[(.*?)\]",
            rig_profile_text,
            flags=re.DOTALL,
        )
        self.assertIsNotNone(block_match, "Could not locate UPPER_BODY_FILTER_TRACKS in CharacterRigProfile.gd")
        assert block_match is not None
        tracks = re.findall(r'"%GeneralSkeleton:([A-Za-z0-9_]+)"', block_match.group(1))
        self.assertGreater(len(tracks), 0)
        unmapped = [b for b in tracks if b not in mapped_bones]
        self.assertEqual(
            unmapped,
            [],
            f"UPPER_BODY_FILTER_TRACKS references bones unmapped in humanoid_bone_map.tres: {unmapped}",
        )

    def test_import_studio_bundle_accepts_per_fighter_animation_pack(self) -> None:
        glb_bytes = build_humanoid_animation_pack.build_fighter_animation_pack_glb("sonny_sawjer", PROJECT_ROOT)
        manifest = {
            "schema_version": 1,
            "source_app": "SIAG-3D-Asset-Forge",
            "project": "The Slaughter~out!?",
            "target_engine": "Godot 4.8",
            "asset_id": "sonny_sawjer",
            "asset_type": "animation_pack",
            "coord_system": "Y-Up, -Z Forward",
            "normal_format": "OpenGL +Y",
            "files": ["sonny_sawjer_anims.glb", "asset_meta.json"],
        }
        meta = {
            "asset_id": "sonny_sawjer",
            "asset_type": "animation_pack",
            "coord_system": "Y-Up, -Z Forward",
            "normal_format": "OpenGL +Y",
        }
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            bundle = _make_zip(
                tmp_path / "sonny_pack.zip",
                {
                    "sla_bundle_manifest.json": json.dumps(manifest).encode("utf-8"),
                    "sonny_sawjer_anims.glb": glb_bytes,
                    "asset_meta.json": json.dumps(meta).encode("utf-8"),
                },
            )
            res = import_studio_bundle.validate_bundle(bundle, tmp_path)
            self.assertTrue(res.ok, f"Expected valid fighter animation_pack, got errors: {res.errors}")
            dests = {pw.dest_rel for pw in res.planned_writes}
            self.assertIn("assets/studio_3d/animations/sonny_sawjer/sonny_sawjer_anims.glb", dests)
            self.assertIn("assets/studio_3d/animations/sonny_sawjer/sonny_sawjer_anims.glb.import", dests)


if __name__ == "__main__":
    unittest.main()
