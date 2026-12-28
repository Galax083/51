#!/usr/bin/env python3
"""Enrich SIAG-3D-Asset-Forge studio fighter GLBs with facial morph targets and 2K emissive masks.

Adds the six core glTF 2.0 facial blend shapes (`blink`, `angry`, `pain`, `overdrive`, `victory`, `ko`)
and generates a localized 2048x2048 `<fighter_id>_emissive_mask.png` per fighter without breaking
single-mesh skinning, 1-skin constraints, sockets, triangle budgets, or 2K PBR rules.
"""

from __future__ import annotations

import argparse
import json
import math
import struct
import sys
import tempfile
import zipfile
from pathlib import Path
from typing import Any

from PIL import Image

CORE_MORPH_TARGETS = ("blink", "angry", "pain", "overdrive", "victory", "ko")
TEX_SIZE = 2048
GLB_MAGIC = b"glTF"
CHUNK_JSON = b"JSON"
CHUNK_BIN = b"BIN\x00"


def _read_accessor(gltf: dict[str, Any], bin_data: bytes, acc_idx: int) -> list[tuple[Any, ...]]:
    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    offset = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    count = acc["count"]
    fmt_map = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
    n_map = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
    fmt = "<" + fmt_map[acc["componentType"]] * n_map[acc["type"]]
    stride = bv.get("byteStride", struct.calcsize(fmt))
    return [struct.unpack_from(fmt, bin_data, offset + i * stride) for i in range(count)]


def _write_uv_accessor(gltf: dict[str, Any], bin_buf: bytearray, acc_idx: int, uvs: list[tuple[float, float]]) -> None:
    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    offset = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = bv.get("byteStride", 8)
    for i, (u, v) in enumerate(uvs):
        struct.pack_into("<ff", bin_buf, offset + i * stride, float(u), float(v))


def _pad4(data: bytes, pad_byte: bytes) -> bytes:
    rem = len(data) % 4
    return data if rem == 0 else data + pad_byte * (4 - rem)


def _find_emissive_and_eye_vertices(
    fid: str,
    pos: list[tuple[float, float, float]],
    uvs: list[tuple[float, float]],
    head_indices: set[int],
) -> tuple[set[int], set[int], tuple[float, float]]:
    """Return (eye_indices, emissive_indices, target_v_strip) for a studio fighter."""
    if fid == "dazz":
        eye_idx = {i for i in head_indices if 0.72 <= uvs[i][1] < 0.88}
        eye_y = sum(pos[i][1] for i in eye_idx) / max(1, len(eye_idx))
        # Include front lower face mouth/teeth vertices for DazZ neon red eyes + teeth
        mouth_idx = {
            i
            for i in head_indices
            if pos[i][2] < -0.135 and (eye_y - 0.115) <= pos[i][1] <= (eye_y - 0.040) and abs(pos[i][0]) <= 0.075
        }
        return eye_idx, (eye_idx | mouth_idx), (0.858, 0.874)

    if fid == "sansqlv_awakened":
        eye_idx = {i for i in head_indices if 0.28 <= uvs[i][1] < 0.72}
        # Glowing white skull pupil is on the skull half (+X side)
        skull_pupil_idx = {i for i in eye_idx if pos[i][0] >= 0.0}
        return eye_idx, skull_pupil_idx, (0.858, 0.874)

    if fid == "sonny_sawjer":
        eye_idx = {i for i in head_indices if 0.72 <= uvs[i][1] < 0.88 and pos[i][2] < -0.10}
        return eye_idx, eye_idx, (0.858, 0.874)

    if fid == "sansqlv":
        ys = [pos[i][1] for i in head_indices]
        min_y, max_y = min(ys), max(ys)
        est_eye_y = min_y + 0.56 * (max_y - min_y)
        eye_idx = {
            i
            for i in head_indices
            if 0.28 <= uvs[i][1] < 0.72
            and pos[i][2] < -0.155
            and abs(pos[i][0]) <= 0.095
            and abs(pos[i][1] - est_eye_y) <= 0.032
        }
        if not eye_idx:
            eye_idx = {
                i
                for i in head_indices
                if pos[i][2] < -0.14 and abs(pos[i][0]) <= 0.095 and abs(pos[i][1] - est_eye_y) <= 0.035
            }
        return eye_idx, eye_idx, (0.688, 0.708)

    # aledez, manuelito, nastysean: 242 eye vertices in V[0.28, 0.72)
    eye_idx = {i for i in head_indices if 0.28 <= uvs[i][1] < 0.72}
    return eye_idx, eye_idx, (0.688, 0.708)


def _build_morph_deltas(
    pos: list[tuple[float, float, float]],
    head_indices: set[int],
    eye_indices: set[int],
) -> dict[str, list[tuple[float, float, float]]]:
    n = len(pos)
    if eye_indices:
        eye_y = sum(pos[i][1] for i in eye_indices) / len(eye_indices)
        eye_z = sum(pos[i][2] for i in eye_indices) / len(eye_indices)
    else:
        ys = [pos[i][1] for i in head_indices]
        zs = [pos[i][2] for i in head_indices]
        eye_y = min(ys) + 0.56 * (max(ys) - min(ys))
        eye_z = min(zs) + 0.02

    front_z_cut = eye_z + 0.085
    deltas: dict[str, list[tuple[float, float, float]]] = {name: [(0.0, 0.0, 0.0)] * n for name in CORE_MORPH_TARGETS}

    for i in head_indices:
        x, y, z = pos[i]
        if z > front_z_cut:
            continue
        ax = abs(x)
        dy_eye = y - eye_y
        in_eye = (i in eye_indices) or (abs(dy_eye) <= 0.024 and ax <= 0.095 and z <= eye_z + 0.045)
        in_brow = (0.018 <= dy_eye <= 0.072) and ax <= 0.105 and z <= eye_z + 0.055
        in_mouth = (-0.115 <= dy_eye <= -0.032) and ax <= 0.088 and z <= eye_z + 0.055
        in_cheek = (-0.055 <= dy_eye <= -0.005) and (0.035 <= ax <= 0.115) and z <= eye_z + 0.06

        # 1. blink: vertical eyelid closure
        if in_eye:
            deltas["blink"][i] = (0.0, -dy_eye * 0.82, 0.0)

        # 2. angry: furrowed inner brow, narrowed upper eyes, tense mouth
        dx = dy = dz = 0.0
        if in_brow:
            inner_w = max(0.0, 1.0 - ax / 0.085)
            dy += -0.016 * inner_w + 0.006 * (1.0 - inner_w)
            dz += -0.007 * inner_w
        if in_eye and dy_eye > 0.0:
            dy += -0.006
        if in_mouth:
            corner_w = min(1.0, ax / 0.065)
            dy += -0.007 * corner_w
            dz += -0.004
        if dx or dy or dz:
            deltas["angry"][i] = (dx, dy, dz)

        # 3. pain: winced eyes, raised inner brows, grimacing open mouth
        dx = dy = dz = 0.0
        if in_eye:
            dy += -dy_eye * 0.62
        if in_brow:
            inner_w = max(0.0, 1.0 - ax / 0.085)
            dy += 0.012 * inner_w
        if in_mouth:
            lower_w = max(0.0, (-0.065 - dy_eye) / 0.05)
            dx += math.copysign(0.008 * min(1.0, ax / 0.06), x) if ax > 0.01 else 0.0
            dy += -0.015 * lower_w
            dz += -0.005 * lower_w
        if dx or dy or dz:
            deltas["pain"][i] = (dx, dy, dz)

        # 4. overdrive: wide eyes, flared brows, battle shout mouth
        dx = dy = dz = 0.0
        if in_eye:
            dy += math.copysign(0.006, dy_eye) if abs(dy_eye) > 0.002 else 0.0
            dz += -0.004
        if in_brow:
            dy += 0.014
            dz += -0.006
        if in_mouth:
            lower_w = max(0.0, (-0.055 - dy_eye) / 0.06)
            dy += -0.022 * lower_w
            dz += -0.010 * lower_w
        if dx or dy or dz:
            deltas["overdrive"][i] = (dx, dy, dz)

        # 5. victory: confident smile (raised mouth corners & cheeks, relaxed raised brow)
        dx = dy = dz = 0.0
        if in_mouth:
            corner_w = min(1.0, ax / 0.06)
            dx += math.copysign(0.009 * corner_w, x) if ax > 0.012 else 0.0
            dy += 0.014 * corner_w
            dz += -0.005 * corner_w
        if in_cheek:
            dy += 0.008
            dz += -0.004
        if in_brow:
            dy += 0.007
        if dx or dy or dz:
            deltas["victory"][i] = (dx, dy, dz)

        # 6. ko: fully closed eyes, drooped brows, slack jaw
        dx = dy = dz = 0.0
        if in_eye:
            dy += -dy_eye * 0.92
        if in_brow:
            dy += -0.010
        if in_mouth:
            lower_w = max(0.0, (-0.05 - dy_eye) / 0.065)
            dy += -0.014 * lower_w
        if dx or dy or dz:
            deltas["ko"][i] = (dx, dy, dz)

    return deltas


def _generate_emissive_mask_png(out_path: Path, v_strip: tuple[float, float]) -> None:
    v_lo, v_hi = v_strip
    # Slight 2px margin inside the strip for linear mipmap sampling without touching adjacent bands
    y0 = max(0, int(math.floor((v_lo - 0.001) * TEX_SIZE)))
    y1 = min(TEX_SIZE, int(math.ceil((v_hi + 0.001) * TEX_SIZE)))
    img = Image.new("RGB", (TEX_SIZE, TEX_SIZE), (0, 0, 0))
    white_band = Image.new("RGB", (TEX_SIZE, max(1, y1 - y0)), (255, 255, 255))
    img.paste(white_band, (0, y0))
    img.save(out_path, format="PNG", optimize=True)


def enrich_fighter(fighter_dir: Path) -> dict[str, Any]:
    fid = fighter_dir.name
    glb_path = fighter_dir / f"{fid}.glb"
    raw = glb_path.read_bytes()
    magic, version, _ = struct.unpack_from("<4sII", raw, 0)
    if magic != GLB_MAGIC or version != 2:
        raise ValueError(f"{glb_path}: not a valid glTF 2.0 GLB")

    c0_len, c0_type = struct.unpack_from("<I4s", raw, 12)
    if c0_type != CHUNK_JSON:
        raise ValueError(f"{glb_path}: missing JSON chunk")
    gltf = json.loads(raw[20 : 20 + c0_len].decode("utf-8"))
    c1_off = 20 + c0_len
    c1_len, c1_type = struct.unpack_from("<I4s", raw, c1_off)
    if c1_type != CHUNK_BIN:
        raise ValueError(f"{glb_path}: missing BIN chunk")
    bin_buf = bytearray(raw[c1_off + 8 : c1_off + 8 + c1_len])

    skin = gltf["skins"][0]
    joint_names = [gltf["nodes"][j]["name"] for j in skin["joints"]]
    head_ji = joint_names.index("Head")

    mesh = gltf["meshes"][0]
    prim = mesh["primitives"][0]
    pos = _read_accessor(gltf, bin_buf, prim["attributes"]["POSITION"])
    uv_acc_idx = prim["attributes"]["TEXCOORD_0"]
    uvs = list(_read_accessor(gltf, bin_buf, uv_acc_idx))
    jts = _read_accessor(gltf, bin_buf, prim["attributes"]["JOINTS_0"])
    wts = _read_accessor(gltf, bin_buf, prim["attributes"]["WEIGHTS_0"])

    head_indices = {
        i
        for i, (jt, wt) in enumerate(zip(jts, wts, strict=True))
        if sum(w for j, w in zip(jt, wt, strict=True) if j == head_ji) >= 0.5
    }

    eye_indices, emissive_indices, v_strip = _find_emissive_and_eye_vertices(fid, pos, uvs, head_indices)
    v_lo, v_hi = v_strip
    v_mid = 0.5 * (v_lo + v_hi)

    # Isolate emissive vertices into the dedicated non-overlapping V strip within their color band
    for i in emissive_indices:
        u_old, _ = uvs[i]
        u_new = min(0.95, max(0.05, float(u_old)))
        uvs[i] = (u_new, v_mid)
    _write_uv_accessor(gltf, bin_buf, uv_acc_idx, uvs)

    # Remove previously appended morph target bufferViews/accessors if re-running
    existing_targets = prim.get("targets", [])
    if existing_targets and len(existing_targets) == len(CORE_MORPH_TARGETS):
        # Already enriched: just rebuild emissive mask & metadata
        pass
    else:
        morph_deltas = _build_morph_deltas(pos, head_indices, eye_indices)
        targets: list[dict[str, int]] = []
        for tname in CORE_MORPH_TARGETS:
            vec_list = morph_deltas[tname]
            while len(bin_buf) % 4 != 0:
                bin_buf.append(0)
            byte_off = len(bin_buf)
            min_v = [float("inf"), float("inf"), float("inf")]
            max_v = [float("-inf"), float("-inf"), float("-inf")]
            for dx, dy, dz in vec_list:
                bin_buf.extend(struct.pack("<fff", dx, dy, dz))
                if dx < min_v[0]:
                    min_v[0] = dx
                if dy < min_v[1]:
                    min_v[1] = dy
                if dz < min_v[2]:
                    min_v[2] = dz
                if dx > max_v[0]:
                    max_v[0] = dx
                if dy > max_v[1]:
                    max_v[1] = dy
                if dz > max_v[2]:
                    max_v[2] = dz
            byte_len = len(bin_buf) - byte_off
            bv_idx = len(gltf["bufferViews"])
            gltf["bufferViews"].append(
                {
                    "buffer": 0,
                    "byteOffset": byte_off,
                    "byteLength": byte_len,
                    "target": 34962,
                }
            )
            acc_idx = len(gltf["accessors"])
            gltf["accessors"].append(
                {
                    "bufferView": bv_idx,
                    "componentType": 5126,
                    "count": len(vec_list),
                    "type": "VEC3",
                    "min": min_v,
                    "max": max_v,
                }
            )
            targets.append({"POSITION": acc_idx})

        prim["targets"] = targets
        mesh["weights"] = [0.0] * len(CORE_MORPH_TARGETS)
        extras = mesh.get("extras")
        if not isinstance(extras, dict):
            extras = {}
        extras["targetNames"] = list(CORE_MORPH_TARGETS)
        mesh["extras"] = extras

    # Re-pack GLB with updated buffer length
    padded_bin = _pad4(bytes(bin_buf), b"\x00")
    gltf["buffers"][0]["byteLength"] = len(padded_bin)
    json_bytes = _pad4(json.dumps(gltf, separators=(",", ":")).encode("utf-8"), b" ")
    total_len = 12 + 8 + len(json_bytes) + 8 + len(padded_bin)
    out_glb = (
        struct.pack("<4sII", GLB_MAGIC, 2, total_len)
        + struct.pack("<I4s", len(json_bytes), CHUNK_JSON)
        + json_bytes
        + struct.pack("<I4s", len(padded_bin), CHUNK_BIN)
        + padded_bin
    )
    glb_path.write_bytes(out_glb)

    # Generate 2048x2048 localized emissive mask PNG
    mask_name = f"{fid}_emissive_mask.png"
    mask_path = fighter_dir / mask_name
    _generate_emissive_mask_png(mask_path, v_strip)

    # Ensure Godot .import sidecar uses BC7 VRAM compression (Alpha 0.7 Step 7A.4)
    imp_path = fighter_dir / f"{mask_name}.import"
    if imp_path.is_file():
        imp_text = imp_path.read_text(encoding="utf-8")
        imp_text = imp_text.replace("compress/mode=0", "compress/mode=2")
        imp_text = imp_text.replace("mipmaps/generate=false", "mipmaps/generate=true")
        imp_text = imp_text.replace("detect_3d/compress_to=1", "detect_3d/compress_to=0")
        imp_path.write_text(imp_text, encoding="utf-8")

    # Update asset_meta.json
    meta_path = fighter_dir / "asset_meta.json"
    if meta_path.is_file():
        meta = json.loads(meta_path.read_text(encoding="utf-8-sig"))
        meta["morph_targets"] = list(CORE_MORPH_TARGETS)
        meta["has_emissive_mask"] = True
        meta["emissive_mask"] = mask_name
        meta_path.write_text(json.dumps(meta, indent=4) + "\n", encoding="utf-8")

    # Update sla_bundle_manifest.json
    manifest_path = fighter_dir / "sla_bundle_manifest.json"
    if manifest_path.is_file():
        manifest = json.loads(manifest_path.read_text(encoding="utf-8-sig"))
        files = manifest.get("files", [])
        if isinstance(files, list):
            tex_entry = (
                f"textures/{mask_name}"
                if any(isinstance(f, str) and f.startswith("textures/") for f in files)
                else mask_name
            )
            files = [f for f in files if f not in (mask_name, f"textures/{mask_name}")]
            files.append(tex_entry)
            manifest["files"] = files
            manifest_path.write_text(json.dumps(manifest, indent=4) + "\n", encoding="utf-8")

    return {
        "fighter_id": fid,
        "verts": len(pos),
        "head_verts": len(head_indices),
        "eye_verts": len(eye_indices),
        "emissive_verts": len(emissive_indices),
        "morph_targets": len(prim.get("targets", [])),
        "emissive_mask": mask_name,
    }


def validate_fighter_bundle(project_root: Path, fighter_dir: Path) -> None:
    sys.path.insert(0, str(project_root / "tools"))
    import import_studio_bundle as isb

    manifest_path = fighter_dir / "sla_bundle_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8-sig"))
    with tempfile.TemporaryDirectory() as tmp:
        zpath = Path(tmp) / f"{fighter_dir.name}.zip"
        with zipfile.ZipFile(zpath, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            zf.write(manifest_path, arcname="sla_bundle_manifest.json")
            for entry in manifest["files"]:
                rel = entry["path"] if isinstance(entry, dict) else str(entry)
                if rel == "sla_bundle_manifest.json":
                    continue
                fpath = fighter_dir / rel
                if not fpath.is_file():
                    fpath = fighter_dir / Path(rel).name
                if not fpath.is_file():
                    raise FileNotFoundError(f"Missing manifest file {rel} in {fighter_dir}")
                zf.write(fpath, arcname=rel)
        res = isb.validate_bundle(zpath, project_root)
        if not res.ok:
            raise RuntimeError(f"{fighter_dir.name} failed import_studio_bundle validation: {res.errors}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--project-root",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Path to Godot project root",
    )
    parser.add_argument(
        "--validate",
        action="store_true",
        help="Validate every enriched fighter bundle through tools/import_studio_bundle.py",
    )
    args = parser.parse_args()

    fighters_root = args.project_root / "assets" / "studio_3d" / "fighters"
    for fdir in sorted(fighters_root.iterdir()):
        if not fdir.is_dir():
            continue
        info = enrich_fighter(fdir)
        print(
            f"[OK] {info['fighter_id']}: verts={info['verts']} head={info['head_verts']} "
            f"eyes={info['eye_verts']} emissive={info['emissive_verts']} "
            f"targets={info['morph_targets']} mask={info['emissive_mask']}"
        )
        if args.validate:
            validate_fighter_bundle(args.project_root, fdir)
            print(f"  [PASS] import_studio_bundle.py validated {info['fighter_id']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
