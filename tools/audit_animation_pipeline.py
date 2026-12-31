#!/usr/bin/env python3
"""Static glTF/GLB animation & skinning audit for The Slaughter~out!?."""

from __future__ import annotations

import argparse
import csv
import json
import struct
import sys
from pathlib import Path
from typing import Any

REQUIRED_FIGHTERS = (
    "aledez",
    "dazz",
    "manuelito",
    "nastysean",
    "sansqlv",
    "sansqlv_awakened",
    "sonny_sawjer",
)
REQUIRED_STATES = ("idle", "run", "attack", "block", "hit", "jump", "overdrive", "ko")
CANONICAL_JOINTS = (
    "BodyPivot",
    "Pelvis",
    "Torso",
    "Head",
    "UpperArm_L",
    "Forearm_L",
    "Hand_L",
    "UpperArm_R",
    "Forearm_R",
    "Hand_R",
    "Thigh_L",
    "Shin_L",
    "Foot_L",
    "Thigh_R",
    "Shin_R",
    "Foot_R",
)
SHARED_BONE_MAP_RES = "res://resources/rigs/humanoid_bone_map.tres"


def parse_glb_json(glb_path: Path) -> dict[str, Any]:
    data = glb_path.read_bytes()
    if len(data) < 20 or data[:4] != b"glTF":
        raise ValueError(f"Invalid GLB header: {glb_path}")
    chunk_len, chunk_type = struct.unpack_from("<I4s", data, 12)
    if chunk_type != b"JSON":
        raise ValueError(f"First GLB chunk is not JSON: {glb_path}")
    return json.loads(data[20 : 20 + chunk_len].decode("utf-8"))


def audit_glb(glb_path: Path, project_root: Path) -> dict[str, Any]:
    gltf = parse_glb_json(glb_path)
    skins = gltf.get("skins", [])
    anims = gltf.get("animations", [])
    meshes = gltf.get("meshes", [])
    nodes = gltf.get("nodes", [])
    morph_targets = sum(len(prim.get("targets", [])) for mesh in meshes for prim in mesh.get("primitives", []))
    joint_indices = skins[0].get("joints", []) if skins else []
    joint_count = len(joint_indices)
    joint_names = [
        str(nodes[idx].get("name", "")) for idx in joint_indices if isinstance(idx, int) and 0 <= idx < len(nodes)
    ]
    anim_names = [str(a.get("name", "")) for a in anims]
    anim_channels_by_name = {str(a.get("name", "")): len(a.get("channels", [])) for a in anims}
    total_channels = sum(anim_channels_by_name.values())
    return {
        "rel_path": glb_path.relative_to(project_root).as_posix(),
        "skins": len(skins),
        "joints": joint_count,
        "joint_names": joint_names,
        "animations": len(anims),
        "animation_channels": total_channels,
        "animation_names": anim_names,
        "anim_channels_by_name": anim_channels_by_name,
        "morph_targets": morph_targets,
    }


def _validate_animation_pack_row(pack_row: dict[str, Any], label: str, errors: list[str]) -> None:
    if pack_row["skins"] != 1 or pack_row["joints"] != len(CANONICAL_JOINTS):
        errors.append(
            f"{label} invalid skeleton: skins={pack_row['skins']} joints={pack_row['joints']} "
            f"(expected skins=1, joints={len(CANONICAL_JOINTS)})"
        )
    missing_joints = [j for j in CANONICAL_JOINTS if j not in pack_row.get("joint_names", [])]
    if missing_joints:
        errors.append(f"{label} missing canonical joints: {missing_joints}")
    if pack_row["animations"] < len(REQUIRED_STATES):
        errors.append(f"{label} has only {pack_row['animations']} animations (need >= {len(REQUIRED_STATES)})")
    missing_states = [s for s in REQUIRED_STATES if s not in pack_row["animation_names"]]
    if missing_states:
        errors.append(f"{label} missing required states: {missing_states}")
    if pack_row["animation_channels"] <= 0:
        errors.append(f"{label} has zero animation channels")
    channels_by_name = pack_row.get("anim_channels_by_name", {})
    for st in REQUIRED_STATES:
        if st in channels_by_name and channels_by_name[st] <= 0:
            errors.append(f"{label} state '{st}' has zero animation channels")


def run_audit(project_root: Path, csv_out: Path | None = None) -> tuple[bool, list[dict[str, Any]], list[str]]:
    glbs = sorted(project_root.glob("assets/**/*.glb"))
    rows: list[dict[str, Any]] = []
    errors: list[str] = []

    for glb in glbs:
        rows.append(audit_glb(glb, project_root))

    by_path = {r["rel_path"]: r for r in rows}

    # Check shared animation pack
    pack_rel = "assets/studio_3d/animations/humanoid_combat_pack/humanoid_combat_pack.glb"
    pack_row = by_path.get(pack_rel)
    if pack_row is None:
        errors.append(f"Missing shared animation pack GLB: {pack_rel}")
    else:
        _validate_animation_pack_row(pack_row, "Shared animation pack", errors)

    # Check all 7 studio_3d fighters and their dedicated animation packs
    for fid in REQUIRED_FIGHTERS:
        f_rel = f"assets/studio_3d/fighters/{fid}/{fid}.glb"
        f_row = by_path.get(f_rel)
        if f_row is None:
            errors.append(f"Missing studio_3d fighter GLB: {f_rel}")
        elif f_row["skins"] != 1 or f_row["joints"] != 16:
            errors.append(
                f"Fighter {fid} invalid skin: skins={f_row['skins']} joints={f_row['joints']} "
                "(expected skins=1, joints=16)"
            )

        anim_dir = project_root / "assets" / "studio_3d" / "animations" / fid
        anim_rel = f"assets/studio_3d/animations/{fid}/{fid}_anims.glb"
        anim_row = by_path.get(anim_rel)
        if anim_row is None:
            errors.append(f"Missing fighter animation pack GLB: {anim_rel}")
        else:
            _validate_animation_pack_row(anim_row, f"Fighter animation pack '{fid}'", errors)
            if "hit_flinch_upper" not in anim_row["animation_names"]:
                errors.append(f"Fighter animation pack '{fid}' missing 'hit_flinch_upper' clip")

        for sidecar in ("asset_meta.json", "sla_bundle_manifest.json", f"{fid}_anims.glb.import"):
            sidecar_path = anim_dir / sidecar
            if not sidecar_path.is_file():
                errors.append(f"Missing fighter animation pack file: assets/studio_3d/animations/{fid}/{sidecar}")

        imp_path = anim_dir / f"{fid}_anims.glb.import"
        if imp_path.is_file():
            imp_text = imp_path.read_text(encoding="utf-8")
            if 'importer="animation_library"' not in imp_text:
                errors.append(f"Fighter animation pack '{fid}' .glb.import must use importer=\"animation_library\"")
            if SHARED_BONE_MAP_RES not in imp_text:
                errors.append(f"Fighter animation pack '{fid}' .glb.import missing bone_map '{SHARED_BONE_MAP_RES}'")

    if csv_out is not None:
        csv_out.parent.mkdir(parents=True, exist_ok=True)
        with csv_out.open("w", newline="", encoding="utf-8") as fh:
            writer = csv.DictWriter(
                fh,
                fieldnames=[
                    "rel_path",
                    "skins",
                    "joints",
                    "animations",
                    "animation_channels",
                    "morph_targets",
                ],
            )
            writer.writeheader()
            for r in rows:
                writer.writerow({k: r[k] for k in writer.fieldnames})

    return (len(errors) == 0), rows, errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Audit GLB animations and skins across the project.")
    parser.add_argument(
        "--project-root",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Path to Godot project root.",
    )
    parser.add_argument(
        "--csv",
        type=Path,
        default=None,
        help="Optional CSV output path.",
    )
    args = parser.parse_args()
    ok, rows, errors = run_audit(args.project_root, args.csv)
    for r in rows:
        if r["animations"] > 0 or r["skins"] > 0:
            print(
                f"{r['rel_path']}: skins={r['skins']} joints={r['joints']} "
                f"animations={r['animations']} channels={r['animation_channels']} "
                f"morphs={r['morph_targets']}"
            )
    if errors:
        for err in errors:
            print(f"[ERROR] {err}", file=sys.stderr)
        return 1
    print(f"[OK] Audited {len(rows)} GLB files: shared animation pack and all 7 studio_3d fighters valid.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
