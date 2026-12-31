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
REQUIRED_STATES = (
    "idle",
    "run",
    "attack",
    "block",
    "hit",
    "jump",
    "overdrive",
    "ko",
    "grounded",
    "wakeup",
    "grabbed",
    "charge_heavy",
    "walk_back",
    "strafe_l",
    "strafe_r",
    "hit_low",
    "hit_heavy",
    "hit_air",
    "victory",
    "intro",
    "taunt",
    "hover_idle",
    "hover_move",
)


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
    morph_targets = sum(len(prim.get("targets", [])) for mesh in meshes for prim in mesh.get("primitives", []))
    joint_count = len(skins[0].get("joints", [])) if skins else 0
    anim_names = [str(a.get("name", "")) for a in anims]
    total_channels = sum(len(a.get("channels", [])) for a in anims)
    return {
        "rel_path": glb_path.relative_to(project_root).as_posix(),
        "skins": len(skins),
        "joints": joint_count,
        "animations": len(anims),
        "animation_channels": total_channels,
        "animation_names": anim_names,
        "morph_targets": morph_targets,
    }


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
        min_anims = len(REQUIRED_STATES)
        if pack_row["animations"] < min_anims:
            errors.append(f"Shared animation pack has only {pack_row['animations']} animations (need >= {min_anims})")
        missing_states = [s for s in REQUIRED_STATES if s not in pack_row["animation_names"]]
        if missing_states:
            errors.append(f"Shared animation pack missing required states: {missing_states}")
        if pack_row["animation_channels"] <= 0:
            errors.append("Shared animation pack has zero animation channels")

    # Check all 7 studio_3d fighters
    for fid in REQUIRED_FIGHTERS:
        f_rel = f"assets/studio_3d/fighters/{fid}/{fid}.glb"
        f_row = by_path.get(f_rel)
        if f_row is None:
            errors.append(f"Missing studio_3d fighter GLB: {f_rel}")
            continue
        if f_row["skins"] != 1 or f_row["joints"] != 16:
            errors.append(
                f"Fighter {fid} invalid skin: skins={f_row['skins']} joints={f_row['joints']} (expected skins=1, joints=16)"
            )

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
