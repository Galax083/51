import json
import struct
import sys
import tempfile
import unittest
import zipfile
import zlib
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "tools"))

import import_studio_bundle as isb  # noqa: E402


def _make_minimal_glb() -> bytes:
    json_chunk = b'{"asset":{"version":"2.0"}}'
    pad = (4 - (len(json_chunk) % 4)) % 4
    json_chunk += b" " * pad
    total_len = 12 + 8 + len(json_chunk)
    header = struct.pack("<4sII", b"glTF", 2, total_len)
    chunk_hdr = struct.pack("<I4s", len(json_chunk), b"JSON")
    return header + chunk_hdr + json_chunk


def _make_minimal_png(width: int = 2048, height: int = 2048) -> bytes:
    def _chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    # 1-byte compressed IDAT payload is enough for IHDR dimension & signature validation
    idat = zlib.compress(b"\x00")
    return b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", ihdr) + _chunk(b"IDAT", idat) + _chunk(b"IEND", b"")


def _fighter_meta(asset_id: str, visual_approved: bool = True, source_pipeline: str | None = "free_bridge") -> dict:
    meta = {
        "asset_id": asset_id,
        "display_name": asset_id.title(),
        "asset_type": "fighter",
        "coord_system": "Y-Up, -Z Forward",
        "normal_format": "OpenGL +Y",
        "triangle_count": 15000,
        "texture_resolution": 2048,
        "min_y": 0,
        "skin_count": 1,
        "single_skinned_mesh": True,
        "sockets": [{"name": s, "parent": "Root", "world_position": [0.0, 1.0, 0.0]} for s in isb.REQUIRED_3D_SOCKETS],
        "visual_approved": visual_approved,
    }
    if source_pipeline is not None:
        meta["source_pipeline"] = source_pipeline
    return meta


def _write_bundle(zip_path: Path, files: dict[str, bytes]) -> None:
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for name, content in files.items():
            zf.writestr(name, content)


class TestImportStudioBundleHardening(unittest.TestCase):
    def test_bom_prefixed_asset_meta_is_normalized_to_bom_free_utf8(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            project_root = tmp_path / "proj"
            project_root.mkdir()
            bundle_zip = tmp_path / "bom_fighter.zip"

            asset_id = "dazz"
            manifest = {
                "source_app": isb.ASSET_FORGE_APP,
                "project": isb.PROJECT_NAME,
                "target_engine": "Godot 4.8 Forward+ PBR",
                "engine_target": "Godot 4.8",
                "asset_id": asset_id,
                "asset_type": "fighter",
                "coord_system": "Y-Up, -Z Forward",
                "normal_format": "OpenGL +Y",
                "files": [
                    f"models/{asset_id}.glb",
                    f"textures/{asset_id}_albedo.png",
                    "asset_meta.json",
                ],
            }
            meta_with_bom = b"\xef\xbb\xbf" + json.dumps(_fighter_meta(asset_id), indent=2).encode("utf-8")
            _write_bundle(
                bundle_zip,
                {
                    isb.MANIFEST_FILENAME: json.dumps(manifest).encode("utf-8"),
                    f"models/{asset_id}.glb": _make_minimal_glb(),
                    f"textures/{asset_id}_albedo.png": _make_minimal_png(),
                    "asset_meta.json": meta_with_bom,
                },
            )

            rc = isb.main(
                [
                    "--bundle",
                    str(bundle_zip),
                    "--project-root",
                    str(project_root),
                    "--apply",
                ]
            )
            self.assertEqual(rc, 0, msg="Expected BOM-prefixed asset_meta.json bundle to import cleanly")

            written_meta = project_root / "assets" / "studio_3d" / "fighters" / asset_id / "asset_meta.json"
            self.assertTrue(written_meta.is_file())
            raw_bytes = written_meta.read_bytes()
            self.assertFalse(raw_bytes.startswith(b"\xef\xbb\xbf"), "Written asset_meta.json must be BOM-free UTF-8")
            parsed = json.loads(raw_bytes.decode("utf-8"))
            self.assertTrue(parsed["visual_approved"])
            self.assertEqual(parsed["source_pipeline"], "free_bridge")

    def test_duplicate_double_prefixed_png_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            project_root = tmp_path / "proj"
            project_root.mkdir()
            bundle_zip = tmp_path / "dup_png_fighter.zip"

            asset_id = "aledez"
            manifest = {
                "source_app": isb.ASSET_FORGE_APP,
                "project": isb.PROJECT_NAME,
                "target_engine": "Godot 4.8 Forward+ PBR",
                "engine_target": "Godot 4.8",
                "asset_id": asset_id,
                "asset_type": "fighter",
                "coord_system": "Y-Up, -Z Forward",
                "normal_format": "OpenGL +Y",
                "files": [
                    f"models/{asset_id}.glb",
                    f"textures/{asset_id}_albedo.png",
                    f"textures/{asset_id}_{asset_id}_albedo.png",
                    "asset_meta.json",
                ],
            }
            _write_bundle(
                bundle_zip,
                {
                    isb.MANIFEST_FILENAME: json.dumps(manifest).encode("utf-8"),
                    f"models/{asset_id}.glb": _make_minimal_glb(),
                    f"textures/{asset_id}_albedo.png": _make_minimal_png(),
                    f"textures/{asset_id}_{asset_id}_albedo.png": _make_minimal_png(),
                    "asset_meta.json": json.dumps(_fighter_meta(asset_id)).encode("utf-8"),
                },
            )

            result = isb.validate_bundle(bundle_zip, project_root)
            self.assertFalse(result.ok)
            self.assertTrue(
                any("duplicate double-prefixed texture" in err for err in result.errors),
                msg=f"Unexpected errors: {result.errors}",
            )

    def _make_audio_bundle(self, zip_path: Path, events: dict, extra_wavs: list[str] | None = None) -> None:
        wav_paths = ["sfx/click.wav"] + (extra_wavs or [])
        manifest = {
            "source_app": "SLIAG-Audio-Lab",
            "project": isb.PROJECT_NAME,
            "target_engine": "Godot 4.8",
            "files": wav_paths + ["audio_mapping.json"],
        }
        payload: dict[str, bytes] = {
            isb.MANIFEST_FILENAME: json.dumps(manifest).encode("utf-8"),
            "audio_mapping.json": json.dumps({"events": events}).encode("utf-8"),
        }
        wav_bytes = isb._make_pcm_wav(44100, 441)
        for wp in wav_paths:
            payload[wp] = wav_bytes
        _write_bundle(zip_path, payload)

    def test_audio_mapping_key_precedence_smuggling_is_rejected_without_writes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            project_root = tmp_path / "proj"
            project_root.mkdir()
            bundle_zip = tmp_path / "smuggle_audio.zip"
            self._make_audio_bundle(
                bundle_zip,
                {
                    "ui_confirm": {
                        "file": "sfx/click.wav",
                        "resource_path": "user://marker_outside_res.tres",
                        "bus": "UI",
                        "volume_db": -6.0,
                    }
                },
            )
            rc = isb.main(["--bundle", str(bundle_zip), "--apply", "--project-root", str(project_root)])
            self.assertNotEqual(rc, 0)
            self.assertFalse((project_root / "data" / "audio_mapping.json").exists())
            self.assertFalse((project_root / "assets" / "audio" / "sfx" / "click.wav").exists())

    def test_audio_mapping_rejects_traversal_schemes_extensions_and_conflicts(self) -> None:
        cases = [
            (
                "user_scheme",
                {"ui_confirm": {"resource_path": "user://click.wav", "bus": "UI", "volume_db": -6.0}},
                None,
            ),
            (
                "traversal",
                {
                    "ui_confirm": {
                        "resource_path": "res://assets/audio/../data/click.wav",
                        "bus": "UI",
                        "volume_db": -6.0,
                    }
                },
                None,
            ),
            (
                "tres_ext",
                {
                    "ui_confirm": {
                        "resource_path": "res://assets/audio/sfx/evil.tres",
                        "bus": "UI",
                        "volume_db": -6.0,
                    }
                },
                None,
            ),
            (
                "tscn_ext",
                {
                    "ui_confirm": {
                        "resource_path": "res://assets/audio/sfx/evil.tscn",
                        "bus": "UI",
                        "volume_db": -6.0,
                    }
                },
                None,
            ),
            (
                "conflicting_keys",
                {
                    "ui_confirm": {
                        "file": "sfx/click.wav",
                        "resource_path": "res://assets/audio/ui/other.wav",
                        "bus": "UI",
                        "volume_db": -6.0,
                    }
                },
                ["ui/other.wav"],
            ),
        ]
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            project_root = tmp_path / "proj"
            project_root.mkdir()
            for name, events, extra_wavs in cases:
                with self.subTest(case=name):
                    bundle_zip = tmp_path / f"{name}.zip"
                    self._make_audio_bundle(bundle_zip, events, extra_wavs)
                    res = isb.validate_bundle(bundle_zip, project_root)
                    self.assertFalse(res.ok, msg=f"Expected {name} to fail validation")
                    self.assertEqual(len(res.planned_writes), 0)

    def test_audio_mapping_consistent_dual_keys_succeeds(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            project_root = tmp_path / "proj"
            project_root.mkdir()
            bundle_zip = tmp_path / "consistent_audio.zip"
            self._make_audio_bundle(
                bundle_zip,
                {
                    "ui_confirm": {
                        "file": "sfx/click.wav",
                        "resource_path": "res://assets/audio/sfx/click.wav",
                        "bus": "UI",
                        "volume_db": -6.0,
                    }
                },
            )
            rc = isb.main(["--bundle", str(bundle_zip), "--apply", "--project-root", str(project_root)])
            self.assertEqual(rc, 0)
            self.assertTrue((project_root / "data" / "audio_mapping.json").is_file())


if __name__ == "__main__":
    unittest.main()
