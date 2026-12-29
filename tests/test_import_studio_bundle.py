import contextlib
import io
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

import build_humanoid_animation_pack  # noqa: E402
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

    def test_fighter_malicious_glb_filename_is_rejected_and_writes_zero_files(self) -> None:
        malicious_names = [
            'hero"\n[params]\n_subresources={"marker": "INJECTED_MARKER"}\n;pad.glb',
            "hero\r[params]\r_subresources={}.glb",
            'hero"quote.glb',
            "hero[params].glb",
        ]
        for idx, malicious_glb in enumerate(malicious_names):
            with self.subTest(malicious_glb=malicious_glb), tempfile.TemporaryDirectory() as tmp:
                tmp_path = Path(tmp)
                project_root = tmp_path / "proj"
                project_root.mkdir()
                bundle_zip = tmp_path / f"malicious_fighter_{idx}.zip"

                asset_id = "hero"
                manifest = {
                    "source_app": isb.ASSET_FORGE_APP,
                    "project": isb.PROJECT_NAME,
                    "target_engine": "Godot 4.8 Forward+ PBR",
                    "asset_id": asset_id,
                    "asset_type": "fighter",
                    "coord_system": "Y-Up, -Z Forward",
                    "normal_format": "OpenGL +Y",
                    "files": [
                        malicious_glb,
                        "asset_meta.json",
                    ],
                }
                _write_bundle(
                    bundle_zip,
                    {
                        isb.MANIFEST_FILENAME: json.dumps(manifest).encode("utf-8"),
                        malicious_glb: _make_minimal_glb(),
                        "asset_meta.json": json.dumps(_fighter_meta(asset_id)).encode("utf-8"),
                    },
                )

                result = isb.validate_bundle(bundle_zip, project_root)
                self.assertFalse(result.ok)
                self.assertEqual(result.planned_writes, [])

                buf_out = io.StringIO()
                buf_err = io.StringIO()
                with contextlib.redirect_stdout(buf_out), contextlib.redirect_stderr(buf_err):
                    rc = isb.main(
                        [
                            "--bundle",
                            str(bundle_zip),
                            "--project-root",
                            str(project_root),
                            "--apply",
                        ]
                    )
                combined_output = buf_out.getvalue() + buf_err.getvalue()
                self.assertNotEqual(rc, 0)
                self.assertIn("ABORTED: validation failed", combined_output)
                self.assertEqual(list(project_root.rglob("*")), [])

    def test_animation_pack_malicious_glb_filename_is_rejected_and_writes_zero_files(self) -> None:
        glb_bytes = build_humanoid_animation_pack.build_humanoid_animation_pack_glb()
        malicious_names = [
            'pack"\n[params]\n_subresources={"marker": "INJECTED_MARKER"}\n;pad.glb',
            "pack[params].glb",
            "pack'single.glb",
        ]
        for idx, malicious_glb in enumerate(malicious_names):
            with self.subTest(malicious_glb=malicious_glb), tempfile.TemporaryDirectory() as tmp:
                tmp_path = Path(tmp)
                project_root = tmp_path / "proj"
                project_root.mkdir()
                bundle_zip = tmp_path / f"malicious_anim_{idx}.zip"

                asset_id = "combat_pack"
                manifest = {
                    "source_app": isb.ASSET_FORGE_APP,
                    "project": isb.PROJECT_NAME,
                    "target_engine": "Godot 4.8",
                    "asset_id": asset_id,
                    "asset_type": "animation_pack",
                    "coord_system": "Y-Up, -Z Forward",
                    "normal_format": "OpenGL +Y",
                    "files": [
                        malicious_glb,
                        "asset_meta.json",
                    ],
                }
                meta = {
                    "asset_id": asset_id,
                    "asset_type": "animation_pack",
                    "coord_system": "Y-Up, -Z Forward",
                    "normal_format": "OpenGL +Y",
                }
                _write_bundle(
                    bundle_zip,
                    {
                        isb.MANIFEST_FILENAME: json.dumps(manifest).encode("utf-8"),
                        malicious_glb: glb_bytes,
                        "asset_meta.json": json.dumps(meta).encode("utf-8"),
                    },
                )

                result = isb.validate_bundle(bundle_zip, project_root)
                self.assertFalse(result.ok)
                self.assertEqual(result.planned_writes, [])

                buf_out = io.StringIO()
                buf_err = io.StringIO()
                with contextlib.redirect_stdout(buf_out), contextlib.redirect_stderr(buf_err):
                    rc = isb.main(
                        [
                            "--bundle",
                            str(bundle_zip),
                            "--project-root",
                            str(project_root),
                            "--apply",
                        ]
                    )
                combined_output = buf_out.getvalue() + buf_err.getvalue()
                self.assertNotEqual(rc, 0)
                self.assertIn("ABORTED: validation failed", combined_output)
                self.assertEqual(list(project_root.rglob("*")), [])

    def test_validate_safe_rel_path_rejects_control_unicode_line_sep_and_ini_chars(self) -> None:
        unsafe_paths = [
            "models/hero\n.glb",
            "models/hero\r.glb",
            "models/hero\x01.glb",
            "models/hero\x1f.glb",
            "models/hero\x7f.glb",
            "models/hero\x85.glb",
            "models/hero\u2028.glb",
            "models/hero\u2029.glb",
            'models/hero".glb',
            "models/hero'.glb",
            "models/hero[params].glb",
            "models/hero;comment.glb",
            "models/hero=val.glb",
            'dir"bad/hero.glb',
            "dir[sec]/hero.glb",
        ]
        for raw_path in unsafe_paths:
            with self.subTest(raw_path=raw_path):
                with self.assertRaises(isb.BundleValidationError):
                    isb._validate_safe_rel_path(raw_path, "test")

    def test_3d_glb_basename_allowlist_rejects_leading_dot_and_unsafe_names(self) -> None:
        invalid_glbs = [
            "models/.hidden.glb",
            "models/-leading_hyphen.glb",
            "models/hero name.glb",
            "models/hero$1.glb",
        ]
        for bad_glb in invalid_glbs:
            with self.subTest(bad_glb=bad_glb), tempfile.TemporaryDirectory() as tmp:
                tmp_path = Path(tmp)
                project_root = tmp_path / "proj"
                project_root.mkdir()
                bundle_zip = tmp_path / "bad_glb.zip"

                asset_id = "dazz"
                manifest = {
                    "source_app": isb.ASSET_FORGE_APP,
                    "project": isb.PROJECT_NAME,
                    "target_engine": "Godot 4.8 Forward+ PBR",
                    "asset_id": asset_id,
                    "asset_type": "fighter",
                    "coord_system": "Y-Up, -Z Forward",
                    "normal_format": "OpenGL +Y",
                    "files": [bad_glb, "asset_meta.json"],
                }
                _write_bundle(
                    bundle_zip,
                    {
                        isb.MANIFEST_FILENAME: json.dumps(manifest).encode("utf-8"),
                        bad_glb: _make_minimal_glb(),
                        "asset_meta.json": json.dumps(_fighter_meta(asset_id)).encode("utf-8"),
                    },
                )
                result = isb.validate_bundle(bundle_zip, project_root)
                self.assertFalse(result.ok)
                self.assertTrue(
                    any(".glb filename" in err for err in result.errors),
                    msg=f"Expected .glb filename error for {bad_glb!r}, got: {result.errors}",
                )

    def test_import_builders_reject_unsafe_dest_rel_directly(self) -> None:
        unsafe_dests = [
            'assets/studio_3d/fighters/hero/hero"\n[params]\n.glb',
            "assets/studio_3d/fighters/hero/hero\r.glb",
            "assets/studio_3d/fighters/hero/hero\u2028.glb",
            "assets/studio_3d/fighters/hero/hero[params].glb",
            "assets/studio_3d/fighters/hero/hero;x=1.png",
        ]
        for dest_rel in unsafe_dests:
            with self.subTest(dest_rel=dest_rel):
                with self.assertRaises(isb.BundleValidationError):
                    isb._build_3d_glb_import_bytes(dest_rel, "fighter")
                with self.assertRaises(isb.BundleValidationError):
                    isb._build_3d_glb_import_bytes(dest_rel, "animation_pack")
                with self.assertRaises(isb.BundleValidationError):
                    isb._build_3d_texture_import_bytes(dest_rel)


if __name__ == "__main__":
    unittest.main()
