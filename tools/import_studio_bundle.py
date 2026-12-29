#!/usr/bin/env python3
"""Safe validator and atomic importer for studio .zip bundles in The Slaughter~out!?."""

from __future__ import annotations

import argparse
import io
import json
import math
import os
import posixpath
import random
import re
import shutil
import stat
import struct
import sys
import tempfile
import wave
import zipfile
import zlib
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

PROJECT_NAME = "The Slaughter~out!?"
REQUIRED_ENGINE_SUBSTR = "Godot 4.8"
MANIFEST_FILENAME = "sla_bundle_manifest.json"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"

# Archive resource limits to prevent zip bombs / unbounded memory allocation (CWE-409).
MAX_BUNDLE_ENTRIES = 256
MAX_BUNDLE_ENTRY_BYTES = 32 * 1024 * 1024  # 32 MiB per entry
MAX_BUNDLE_TOTAL_BYTES = 128 * 1024 * 1024  # 128 MiB cumulative uncompressed per bundle
MAX_BUNDLE_COMPRESSION_RATIO = 100
MIN_COMPRESSION_RATIO_CHECK_BYTES = 1024 * 1024  # 1 MiB threshold for ratio enforcement
ZIP_READ_CHUNK_BYTES = 64 * 1024  # 64 KiB streaming read chunk size

ALLOWED_SOURCE_APPS = {
    "SIAG-Visual-Physics-Studio",
    "SIAG-Core-World-Architect",
    "SLIAG-Audio-Lab",
    "SIAG-Scene-Analyzer",
    "SIAG-3D-Asset-Forge",
}

ASSET_FORGE_APP = "SIAG-3D-Asset-Forge"
ASSET_ID_RE = re.compile(r"^[a-z0-9][a-z0-9_-]*$")
ALLOWED_3D_ASSET_TYPES = {
    "fighter",
    "weapon",
    "arena_prop",
    "arena_shell",
    "arena_material_kit",
    "animation_pack",
}
ALLOWED_3D_ASSET_CATEGORIES = {
    "fighter",
    "weapon",
    "prop",
    "arena_material_kit",
    "animation_pack",
}
ASSET_CATEGORY_TO_TYPE = {
    "fighter": "fighter",
    "weapon": "weapon",
    "prop": "arena_prop",
    "arena_material_kit": "arena_material_kit",
    "animation_pack": "animation_pack",
}
REQUIRED_ANIMATION_PACK_STATES = (
    "idle",
    "run",
    "attack",
    "block",
    "hit",
    "jump",
    "overdrive",
    "ko",
)
SHARED_HUMANOID_BONE_MAP_RES = "res://resources/rigs/humanoid_bone_map.tres"
ALLOWED_APPROVED_FIGHTER_PIPELINES = {"cloud_api", "free_bridge"}
REQUIRED_3D_SOCKETS = (
    "Socket_Hand_R",
    "Socket_Hand_L",
    "Socket_Back",
    "Socket_Hip_R",
    "Socket_Hip_L",
)
REQUIRED_3D_SOCKETS_SET = set(REQUIRED_3D_SOCKETS)
REQUIRED_WEAPON_MARKERS = ("VFX_Base", "VFX_Tip")
ALLOWED_WEAPON_DRAW_MODES = {"always_held", "draw_on_attack"}
ALLOWED_WEAPON_IMPACT_CLASSES = {"blade", "blunt", "heavy", "improvised"}
ALLOWED_3D_PBR_PNG_RE = re.compile(r"^(?:[A-Za-z0-9_-]+_)?(?:albedo|normal_gl|orm|emissive_mask)\.png$", re.IGNORECASE)
TEXTURE_3D_IMPORT_EXTS = {".png", ".jpg", ".jpeg"}
PBR_STANDARD_2026_2K = "2026_stylized_pbr_2k"
ALLOWED_2026_PBR_RESOLUTIONS = {1024, 2048, 4096}
FIGHTER_TRIS_RANGE_2026 = (8000, 25000)
WEAPON_TRIS_RANGE_2026 = (2000, 8000)
WEAPONS_CATALOG_REL = "data/studio_overrides/weapons_catalog.json"
GLB_MAGIC = b"glTF"
GLB_MIN_BYTES = 12
MIN_Y_TOLERANCE = 0.01
GRIP_ORIGIN_TOLERANCE = 0.001
MIN_SPAWN_CLEAR_RADIUS_M = 2.4

READ_ONLY_AUDIT_SCOPE = "read-only-visual-audit"
SCENE_ANALYZER_REQUIRED_FILES = {
    "scene_audit_report.json",
    "SCENE_FIX_BACKLOG.md",
}
SCENE_ANALYZER_OPTIONAL_FILES = {
    "SCENE_AUDIT_LOG.md",
}
SCENE_ANALYZER_ALLOWED_FILES = SCENE_ANALYZER_REQUIRED_FILES | SCENE_ANALYZER_OPTIONAL_FILES
ALLOWED_FINDING_CATEGORIES = {
    "BUG_VISIVO",
    "INCOERENZA_STILE",
    "INCERTEZZA_DESIGN",
}
AUDIT_OUTPUT_ROOT_REL = "tmp/studio_audits"
AUDIT_PROTECTED_PREFIXES = ("assets/", "scenes/", "scripts/", "data/")
SAFE_STEM_RE = re.compile(r"[^A-Za-z0-9._-]+")

FORBIDDEN_MESH_EXTENSIONS = {".glb", ".gltf", ".obj", ".fbx", ".blend"}
FORBIDDEN_CODE_EXTENSIONS = {".gd", ".tscn", ".js", ".cs", ".exe", ".bat", ".ps1"}
FORBIDDEN_EXTENSIONS = FORBIDDEN_MESH_EXTENSIONS | FORBIDDEN_CODE_EXTENSIONS

VISUAL_JSON_FILES = {
    "combat_timings.json",
    "vfx_presets.json",
    "hitfeel_physics.json",
    "pbr_material.json",
    "fighter_physics.json",
}
CORE_EXACT_FILES = {
    "moveset_balance.json",
    "accessories_balance.json",
    "utility_ai_profiles.json",
    "BALANCE_DELTA.md",
}
ALLOWED_DRILL_TAGS = {
    "base",
    "guard_break",
    "special_sp",
    "jankie_link",
    "substitution_l1",
    "grab",
}
ALLOWED_AUDIO_SUBFOLDERS = {"sfx", "ui", "bgm"}
AUDIO_PATH_KEYS = ("file", "path", "resource_path")
ALLOWED_AUDIO_BUSES = {"Master", "SFX", "BGM", "UI", "Ambient"}
ALLOWED_WAV_SAMPLE_RATES = {44100, 48000}

DRIVE_LETTER_RE = re.compile(r"^[A-Za-z]:")
SHADER_TYPE_RE = re.compile(r"\bshader_type\s+(?:spatial|canvas_item)\s*;")
BLOCK_COMMENT_RE = re.compile(r"/\*.*?\*/", re.DOTALL)
LINE_COMMENT_RE = re.compile(r"//[^\n]*")
ARENA_LAYOUT_RE = re.compile(r"^arena_layout_.*\.json$")


class BundleValidationError(ValueError):
    """Raised when a bundle fails any structural or domain validation rule."""


@dataclass
class PlannedWrite:
    source_bundle: Path
    zip_path: str
    dest_rel: str
    dest_abs: Path
    data: bytes


@dataclass
class ValidationResult:
    bundle_path: Path
    source_app: str | None = None
    planned_writes: list[PlannedWrite] = field(default_factory=list)
    catalog_updates: dict[str, dict[str, Any]] = field(default_factory=dict)
    fighter_visual_approved: dict[str, bool] = field(default_factory=dict)
    errors: list[str] = field(default_factory=list)

    @property
    def ok(self) -> bool:
        return not self.errors


def _reject_nan_inf(constant: str) -> Any:
    raise ValueError(f"Non-finite JSON constant not allowed: {constant}")


def _parse_json_strict(raw: bytes, label: str) -> Any:
    try:
        text = raw.decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        raise BundleValidationError(f"{label}: invalid UTF-8 ({exc})") from exc
    try:
        return json.loads(text, parse_constant=_reject_nan_inf)
    except (ValueError, json.JSONDecodeError) as exc:
        raise BundleValidationError(f"{label}: invalid JSON ({exc})") from exc


def _is_real_number(value: Any) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value)


def _validate_safe_rel_path(raw_path: str, label: str) -> str:
    if not isinstance(raw_path, str) or not raw_path:
        raise BundleValidationError(f"{label}: empty or non-string path")
    if "\x00" in raw_path:
        raise BundleValidationError(f"{label}: null byte in path {raw_path!r}")
    if "\\" in raw_path:
        raise BundleValidationError(f"{label}: backslash separator forbidden in {raw_path!r}")
    if raw_path.startswith("/"):
        raise BundleValidationError(f"{label}: absolute path forbidden ({raw_path!r})")
    if DRIVE_LETTER_RE.match(raw_path):
        raise BundleValidationError(f"{label}: drive letter path forbidden ({raw_path!r})")

    # Reject any explicit '..' or empty interior segments before normalizing.
    stripped = raw_path[:-1] if raw_path.endswith("/") else raw_path
    parts = stripped.split("/")
    for part in parts:
        if part == "..":
            raise BundleValidationError(f"{label}: path traversal '..' forbidden ({raw_path!r})")
        if part == "" or part == ".":
            raise BundleValidationError(f"{label}: non-canonical segment in path ({raw_path!r})")

    norm = posixpath.normpath(stripped)
    if norm in ("", ".", "..") or norm.startswith("/") or norm.startswith("../"):
        raise BundleValidationError(f"{label}: normalized path escapes root ({raw_path!r} -> {norm!r})")
    if DRIVE_LETTER_RE.match(norm):
        raise BundleValidationError(f"{label}: drive letter path forbidden ({raw_path!r})")
    return norm


def _check_forbidden_extension(rel_path: str, label: str, allow_glb: bool = False) -> None:
    ext = Path(rel_path).suffix.lower()
    if ext in FORBIDDEN_MESH_EXTENSIONS:
        if allow_glb and ext == ".glb":
            return
        raise BundleValidationError(
            f"{label}: forbidden 3D mesh extension '{ext}' in '{rel_path}' "
            "(3D assets are exclusive to SIAG-3D-Asset-Forge)"
        )
    if ext in FORBIDDEN_CODE_EXTENSIONS:
        raise BundleValidationError(f"{label}: forbidden script/scene/executable extension '{ext}' in '{rel_path}'")


def _ensure_within_root(project_root: Path, candidate: Path, label: str) -> Path:
    root_resolved = project_root.resolve()
    cand_resolved = candidate.resolve()
    try:
        cand_resolved.relative_to(root_resolved)
    except ValueError as exc:
        raise BundleValidationError(
            f"{label}: destination '{candidate}' escapes project root '{project_root}'"
        ) from exc
    return cand_resolved


def _parse_manifest_files(
    manifest: dict[str, Any], allow_glb: bool = False
) -> tuple[list[str], dict[str, dict[str, Any]]]:
    raw_files = manifest.get("files")
    if not isinstance(raw_files, list) or not raw_files:
        raise BundleValidationError("manifest: 'files' must be a non-empty list")

    paths: list[str] = []
    meta_by_path: dict[str, dict[str, Any]] = {}
    seen: set[str] = set()

    for idx, entry in enumerate(raw_files):
        if isinstance(entry, str):
            raw_path = entry
            meta: dict[str, Any] = {}
        elif isinstance(entry, dict) and isinstance(entry.get("path"), str):
            raw_path = entry["path"]
            meta = entry
        elif isinstance(entry, dict) and isinstance(entry.get("zip_path"), str):
            raw_path = entry["zip_path"]
            meta = entry
        else:
            raise BundleValidationError(
                f"manifest: 'files[{idx}]' must be a string path or object with string 'path' or 'zip_path'"
            )

        norm_path = _validate_safe_rel_path(raw_path, f"manifest.files[{idx}]")
        _check_forbidden_extension(norm_path, f"manifest.files[{idx}]", allow_glb=allow_glb)
        if norm_path == MANIFEST_FILENAME:
            continue
        if norm_path in seen:
            raise BundleValidationError(f"manifest: duplicate path '{norm_path}' in 'files'")
        seen.add(norm_path)
        paths.append(norm_path)
        meta_by_path[norm_path] = meta

    return paths, meta_by_path


def _validate_png_bytes(data: bytes, label: str) -> tuple[int, int]:
    if len(data) < 24 or not data.startswith(PNG_SIGNATURE):
        raise BundleValidationError(f"{label}: invalid PNG signature or truncated header")
    ihdr_len = struct.unpack(">I", data[8:12])[0]
    ihdr_type = data[12:16]
    if ihdr_type != b"IHDR" or ihdr_len != 13:
        raise BundleValidationError(f"{label}: missing or malformed PNG IHDR chunk")
    width, height = struct.unpack(">II", data[16:24])
    if width <= 0 or height <= 0:
        raise BundleValidationError(f"{label}: invalid PNG dimensions {width}x{height}")
    return width, height


def _is_power_of_two(value: int) -> bool:
    return value > 0 and (value & (value - 1)) == 0


def _requires_2026_pbr_2k(manifest: dict[str, Any], meta_data: dict[str, Any]) -> bool:
    for src in (manifest, meta_data):
        if src.get("pbr_standard") == PBR_STANDARD_2026_2K:
            return True
        raw_res = src.get("texture_resolution")
        if _is_real_number(raw_res) and float(raw_res) >= 1024.0:
            return True
    return False


def _validate_pbr_resolution_2026(dims_by_path: dict[str, tuple[int, int]]) -> None:
    for rel_path, (width, height) in sorted(dims_by_path.items()):
        if width < 1024 or height < 1024:
            raise BundleValidationError(
                f"{rel_path}: 2026 PBR texture resolution {width}x{height} is below minimum 1024x1024"
            )
        if width != height:
            raise BundleValidationError(f"{rel_path}: 2026 PBR texture must be square (got {width}x{height})")
        if not _is_power_of_two(width) or width not in ALLOWED_2026_PBR_RESOLUTIONS:
            raise BundleValidationError(
                f"{rel_path}: 2026 PBR texture resolution {width}x{height} must be one of "
                f"{sorted(ALLOWED_2026_PBR_RESOLUTIONS)} (power of two)"
            )


def _validate_triangle_budget(meta_data: dict[str, Any], asset_type: str, label: str) -> None:
    if "triangle_count" in meta_data and meta_data["triangle_count"] is not None:
        tris_key = "triangle_count"
        tris_val = meta_data["triangle_count"]
    elif "tris" in meta_data and meta_data["tris"] is not None:
        tris_key = "tris"
        tris_val = meta_data["tris"]
    else:
        return

    if not _is_real_number(tris_val) or int(tris_val) != float(tris_val):
        raise BundleValidationError(f"{label}: '{tris_key}' must be a finite integer (got {tris_val!r})")
    tris = int(tris_val)
    if asset_type == "fighter":
        lo, hi = FIGHTER_TRIS_RANGE_2026
    elif asset_type == "weapon":
        lo, hi = WEAPON_TRIS_RANGE_2026
    else:
        return
    if not (lo <= tris <= hi):
        raise BundleValidationError(f"{label}: {asset_type} '{tris_key}'={tris} out of 2026 budget range [{lo}, {hi}]")


def _validate_gdshader_bytes(data: bytes, label: str) -> None:
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise BundleValidationError(f"{label}: invalid UTF-8 in .gdshader ({exc})") from exc
    cleaned = BLOCK_COMMENT_RE.sub("", text)
    cleaned = LINE_COMMENT_RE.sub("", cleaned)
    if not SHADER_TYPE_RE.search(cleaned):
        raise BundleValidationError(
            f"{label}: .gdshader must declare 'shader_type spatial;' or 'shader_type canvas_item;'"
        )


def _validate_visual_bundle(
    bundle_path: Path,
    project_root: Path,
    manifest: dict[str, Any],
    entries: dict[str, bytes],
) -> list[PlannedWrite]:
    planned: list[PlannedWrite] = []
    seen_dests: dict[str, str] = {}

    has_png = any(Path(p).suffix.lower() == ".png" for p in entries)
    if has_png and manifest.get("normal_format") != "OpenGL +Y":
        raise BundleValidationError("manifest: 'normal_format' must be 'OpenGL +Y' when PNG files are included")

    for rel_path, data in sorted(entries.items()):
        basename = posixpath.basename(rel_path)
        ext = Path(basename).suffix.lower()

        if ext == ".png":
            _validate_png_bytes(data, rel_path)
            dest_rel = f"assets/vfx/studio/{basename}"
        elif ext == ".gdshader":
            _validate_gdshader_bytes(data, rel_path)
            dest_rel = f"assets/vfx/studio/{basename}"
        elif ext == ".json" and basename in VISUAL_JSON_FILES:
            parsed = _parse_json_strict(data, rel_path)
            if basename == "hitfeel_physics.json":
                if not isinstance(parsed, dict):
                    raise BundleValidationError(f"{rel_path}: expected JSON object")
                radius = parsed.get("spawn_clear_radius")
                if not _is_real_number(radius) or float(radius) < 2.4:
                    raise BundleValidationError(
                        f"{rel_path}: 'spawn_clear_radius' must be a number >= 2.4 (got {radius!r})"
                    )
                if parsed.get("reset_sleeping") is not True:
                    raise BundleValidationError(
                        f"{rel_path}: 'reset_sleeping' must be strictly true (got {parsed.get('reset_sleeping')!r})"
                    )
            dest_rel = f"data/studio_overrides/visual/{basename}"
        else:
            raise BundleValidationError(f"{rel_path}: unsupported file for SIAG-Visual-Physics-Studio")

        if dest_rel in seen_dests:
            raise BundleValidationError(
                f"{rel_path}: destination collision on '{dest_rel}' with '{seen_dests[dest_rel]}'"
            )
        seen_dests[dest_rel] = rel_path
        dest_abs = _ensure_within_root(project_root, project_root / dest_rel, rel_path)
        planned.append(PlannedWrite(bundle_path, rel_path, dest_rel, dest_abs, data))

    return planned


def _validate_fighter_object(fighter: dict[str, Any], label: str) -> None:
    for hp_key in ("base_hp", "hp"):
        if hp_key in fighter and fighter[hp_key] is not None:
            hp_val = fighter[hp_key]
            if not _is_real_number(hp_val) or hp_val != 1000:
                raise BundleValidationError(f"{label}: '{hp_key}' must be 1000 (got {hp_val!r})")

    moves = fighter.get("moves")
    if moves is None:
        return
    if isinstance(moves, list):
        move_items = [(f"{label}.moves[{i}]", m) for i, m in enumerate(moves)]
    elif isinstance(moves, dict):
        move_items = [(f"{label}.moves.{k}", m) for k, m in moves.items()]
    else:
        raise BundleValidationError(f"{label}.moves: must be a list or object")

    if len(move_items) > 15:
        raise BundleValidationError(f"{label}: fighter has {len(move_items)} moves (maximum allowed is 15)")

    for move_label, move in move_items:
        if not isinstance(move, dict):
            continue
        for tag_key in ("drill_type", "drill_tag", "training_combo_drill_tag"):
            if tag_key in move and move[tag_key] is not None:
                tag = move[tag_key]
                if not isinstance(tag, str) or tag not in ALLOWED_DRILL_TAGS:
                    raise BundleValidationError(
                        f"{move_label}: invalid '{tag_key}' value {tag!r} (allowed: {sorted(ALLOWED_DRILL_TAGS)})"
                    )


def _validate_moveset_balance(parsed: Any, label: str) -> None:
    if isinstance(parsed, list):
        for i, item in enumerate(parsed):
            if not isinstance(item, dict):
                raise BundleValidationError(f"{label}[{i}]: expected fighter object")
            _validate_fighter_object(item, f"{label}[{i}]")
        return

    if not isinstance(parsed, dict):
        raise BundleValidationError(f"{label}: expected JSON object or array")

    # Validate invariants.base_hp if present.
    invariants = parsed.get("invariants")
    if isinstance(invariants, dict) and "base_hp" in invariants and invariants["base_hp"] is not None:
        inv_hp = invariants["base_hp"]
        if not _is_real_number(inv_hp) or inv_hp != 1000:
            raise BundleValidationError(f"{label}.invariants: 'base_hp' must be 1000 (got {inv_hp!r})")

    # Validate top-level base_hp/hp/moves if present.
    _validate_fighter_object(parsed, label)

    fighters = parsed.get("fighters")
    if fighters is not None:
        if isinstance(fighters, list):
            for i, fighter in enumerate(fighters):
                if not isinstance(fighter, dict):
                    raise BundleValidationError(f"{label}.fighters[{i}]: expected object")
                _validate_fighter_object(fighter, f"{label}.fighters[{i}]")
        elif isinstance(fighters, dict):
            for name, fighter in fighters.items():
                if not isinstance(fighter, dict):
                    raise BundleValidationError(f"{label}.fighters.{name}: expected object")
                _validate_fighter_object(fighter, f"{label}.fighters.{name}")
        else:
            raise BundleValidationError(f"{label}.fighters: must be a list or object")
    else:
        # Also support flat mapping {fighter_id: {base_hp, moves, ...}}.
        for key, value in parsed.items():
            if key in ("base_hp", "hp", "moves", "version", "meta", "metadata"):
                continue
            if isinstance(value, dict) and ("moves" in value or "base_hp" in value or "hp" in value):
                _validate_fighter_object(value, f"{label}.{key}")


def _extract_coords(obj: Any, label: str) -> tuple[float, float, float] | tuple[float, float] | None:
    if obj is None:
        return None
    if isinstance(obj, (list, tuple)):
        if len(obj) == 2 and all(_is_real_number(v) for v in obj):
            return (float(obj[0]), float(obj[1]))
        if len(obj) == 3 and all(_is_real_number(v) for v in obj):
            return (float(obj[0]), float(obj[1]), float(obj[2]))
        raise BundleValidationError(f"{label}: coordinate list must have 2 or 3 finite numbers")
    if isinstance(obj, dict):
        for nested_key in ("position", "pos", "origin"):
            if nested_key in obj:
                return _extract_coords(obj[nested_key], f"{label}.{nested_key}")
        has_x = "x" in obj
        has_y = "y" in obj
        has_z = "z" in obj
        if has_x and has_y and has_z:
            if not all(_is_real_number(obj[k]) for k in ("x", "y", "z")):
                raise BundleValidationError(f"{label}: x/y/z coordinates must be finite numbers")
            return (float(obj["x"]), float(obj["y"]), float(obj["z"]))
        if has_x and has_z:
            if not all(_is_real_number(obj[k]) for k in ("x", "z")):
                raise BundleValidationError(f"{label}: x/z coordinates must be finite numbers")
            return (float(obj["x"]), float(obj["z"]))
        if has_x and has_y:
            if not all(_is_real_number(obj[k]) for k in ("x", "y")):
                raise BundleValidationError(f"{label}: x/y coordinates must be finite numbers")
            return (float(obj["x"]), float(obj["y"]))
    raise BundleValidationError(f"{label}: unable to parse spatial coordinates")


def _euclidean_distance(
    a: tuple[float, float, float] | tuple[float, float],
    b: tuple[float, float, float] | tuple[float, float],
) -> float:
    if len(a) == 3 and len(b) == 3:
        return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)
    a2 = (a[0], a[2]) if len(a) == 3 else (a[0], a[1])
    b2 = (b[0], b[2]) if len(b) == 3 else (b[0], b[1])
    return math.hypot(a2[0] - b2[0], a2[1] - b2[1])


def _is_rigid_prop(prop: dict[str, Any]) -> bool:
    return prop.get("body_type") == "RigidBody3D" or prop.get("rigid") is True or prop.get("physics") == "rigid"


def _validate_arena_layout(parsed: Any, label: str) -> None:
    if not isinstance(parsed, dict):
        raise BundleValidationError(f"{label}: expected JSON object")

    if "kill_plane_y" in parsed and parsed["kill_plane_y"] is not None:
        kpy = parsed["kill_plane_y"]
        if not _is_real_number(kpy) or float(kpy) > -2.0:
            raise BundleValidationError(f"{label}: 'kill_plane_y' must be a number <= -2.0 (got {kpy!r})")

    bounds = parsed.get("bounds")
    if isinstance(bounds, dict) and "kill_plane_y" in bounds and bounds["kill_plane_y"] is not None:
        bkpy = bounds["kill_plane_y"]
        if not _is_real_number(bkpy) or float(bkpy) > -2.0:
            raise BundleValidationError(f"{label}.bounds: 'kill_plane_y' must be a number <= -2.0 (got {bkpy!r})")

    raw_spawns = parsed.get("spawns")
    spawn_points: list[tuple[float, float, float] | tuple[float, float]] = []
    if raw_spawns is not None:
        if not isinstance(raw_spawns, list):
            raise BundleValidationError(f"{label}: 'spawns' must be a list")
        for i, sp in enumerate(raw_spawns):
            coords = _extract_coords(sp, f"{label}.spawns[{i}]")
            if coords is not None:
                spawn_points.append(coords)

    raw_props = parsed.get("props")
    if raw_props is not None:
        if not isinstance(raw_props, list):
            raise BundleValidationError(f"{label}: 'props' must be a list")
        for i, prop in enumerate(raw_props):
            if not isinstance(prop, dict):
                raise BundleValidationError(f"{label}.props[{i}]: expected object")
            if not _is_rigid_prop(prop):
                continue
            prop_coords = _extract_coords(prop, f"{label}.props[{i}]")
            if prop_coords is None:
                continue
            prop_name = prop.get("name", prop.get("id", f"props[{i}]"))
            for j, sp_coords in enumerate(spawn_points):
                dist = _euclidean_distance(prop_coords, sp_coords)
                if dist < 2.4:
                    raise BundleValidationError(
                        f"{label}: rigid prop '{prop_name}' is {dist:.3f}m from spawns[{j}] "
                        "(minimum required distance is 2.4m)"
                    )


def _validate_core_bundle(
    bundle_path: Path,
    project_root: Path,
    entries: dict[str, bytes],
) -> list[PlannedWrite]:
    planned: list[PlannedWrite] = []
    seen_dests: dict[str, str] = {}

    for rel_path, data in sorted(entries.items()):
        basename = posixpath.basename(rel_path)
        is_allowed = basename in CORE_EXACT_FILES or bool(ARENA_LAYOUT_RE.match(basename))
        if not is_allowed:
            raise BundleValidationError(f"{rel_path}: unsupported file for SIAG-Core-World-Architect")

        if basename.endswith(".json"):
            parsed = _parse_json_strict(data, rel_path)
            if basename == "moveset_balance.json":
                _validate_moveset_balance(parsed, rel_path)
            elif ARENA_LAYOUT_RE.match(basename):
                _validate_arena_layout(parsed, rel_path)
        elif basename == "BALANCE_DELTA.md":
            try:
                data.decode("utf-8")
            except UnicodeDecodeError as exc:
                raise BundleValidationError(f"{rel_path}: invalid UTF-8 ({exc})") from exc

        dest_rel = f"data/studio_overrides/core/{basename}"
        if dest_rel in seen_dests:
            raise BundleValidationError(
                f"{rel_path}: destination collision on '{dest_rel}' with '{seen_dests[dest_rel]}'"
            )
        seen_dests[dest_rel] = rel_path
        dest_abs = _ensure_within_root(project_root, project_root / dest_rel, rel_path)
        planned.append(PlannedWrite(bundle_path, rel_path, dest_rel, dest_abs, data))

    return planned


def _validate_wav_bytes(data: bytes, label: str) -> None:
    if len(data) < 44 or data[0:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise BundleValidationError(f"{label}: invalid RIFF/WAVE header")

    # Scan RIFF chunks to confirm PCM format tag == 1 in 'fmt ' chunk.
    offset = 12
    fmt_found = False
    audio_format: int | None = None
    data_size = len(data)
    while offset + 8 <= data_size:
        chunk_id = data[offset : offset + 4]
        chunk_size = struct.unpack_from("<I", data, offset + 4)[0]
        payload_start = offset + 8
        payload_end = payload_start + chunk_size
        if payload_end > data_size:
            raise BundleValidationError(f"{label}: truncated RIFF chunk {chunk_id!r}")
        if chunk_id == b"fmt ":
            if chunk_size < 16:
                raise BundleValidationError(f"{label}: malformed 'fmt ' chunk (size={chunk_size})")
            audio_format = struct.unpack_from("<H", data, payload_start)[0]
            fmt_found = True
            break
        offset = payload_end + (chunk_size & 1)

    if not fmt_found or audio_format != 1:
        raise BundleValidationError(f"{label}: WAV must use PCM audio_format == 1 (got {audio_format!r})")

    try:
        with wave.open(io.BytesIO(data), "rb") as wf:
            if wf.getcomptype() != "NONE":
                raise BundleValidationError(f"{label}: unsupported WAV compression '{wf.getcomptype()}'")
            if wf.getsampwidth() != 2:
                raise BundleValidationError(f"{label}: WAV must be 16-bit (sampwidth=2, got {wf.getsampwidth()})")
            if wf.getframerate() not in ALLOWED_WAV_SAMPLE_RATES:
                raise BundleValidationError(
                    f"{label}: WAV sample rate must be 44100 or 48000 Hz (got {wf.getframerate()})"
                )
            if wf.getnframes() <= 0:
                raise BundleValidationError(f"{label}: WAV duration must be > 0 frames")
            if wf.getnchannels() < 1:
                raise BundleValidationError(f"{label}: WAV must have at least 1 channel")
    except wave.Error as exc:
        raise BundleValidationError(f"{label}: unreadable WAV stream ({exc})") from exc


def _extract_subfolder_from_path(rel_path: str) -> str | None:
    parts = rel_path.split("/")
    for part in parts[:-1]:
        low = part.lower()
        if low in ALLOWED_AUDIO_SUBFOLDERS:
            return low
    return None


def _extract_mapping_events(mapping: Any, label: str) -> dict[str, Any]:
    if not isinstance(mapping, dict):
        raise BundleValidationError(f"{label}: expected JSON object")
    if "events" in mapping and isinstance(mapping["events"], dict):
        return mapping["events"]
    return mapping


def _extract_audio_file_ref(entry: dict[str, Any]) -> str | None:
    for key in AUDIO_PATH_KEYS:
        val = entry.get(key)
        if isinstance(val, str) and val:
            return val
    return None


def _strip_res_prefix(raw_ref: str) -> str:
    if raw_ref.startswith("res://"):
        return raw_ref[6:]
    return raw_ref


def _validate_audio_mapping_ref(
    raw_ref: Any,
    label: str,
    bundle_wav_refs: set[str],
    bundle_wav_by_basename: dict[str, str],
    project_root: Path,
) -> str:
    if not isinstance(raw_ref, str) or not raw_ref:
        raise BundleValidationError(f"{label}: audio path must be a non-empty string")
    if raw_ref != raw_ref.strip() or any(ord(ch) < 32 or ord(ch) == 127 for ch in raw_ref):
        raise BundleValidationError(f"{label}: control characters or surrounding whitespace forbidden ({raw_ref!r})")
    if "://" in raw_ref:
        if not raw_ref.startswith("res://"):
            raise BundleValidationError(f"{label}: unsupported URI scheme in audio path ({raw_ref!r}); use res://")
        rel = _validate_safe_rel_path(raw_ref[6:], label)
        if not rel.startswith("assets/audio/"):
            raise BundleValidationError(f"{label}: res:// audio path must stay under 'assets/audio/' ({raw_ref!r})")
        canonical = rel
    else:
        rel = _validate_safe_rel_path(raw_ref, label)
        if rel.startswith("assets/audio/"):
            canonical = rel
        elif "/" in rel:
            first_seg = rel.split("/", 1)[0]
            if first_seg not in ALLOWED_AUDIO_SUBFOLDERS:
                raise BundleValidationError(
                    f"{label}: audio path must stay under 'assets/audio/' or {sorted(ALLOWED_AUDIO_SUBFOLDERS)} "
                    f"({raw_ref!r})"
                )
            canonical = f"assets/audio/{rel}"
        else:
            if rel in bundle_wav_by_basename:
                canonical = bundle_wav_by_basename[rel]
            else:
                matched_disk: str | None = None
                for sub in sorted(ALLOWED_AUDIO_SUBFOLDERS):
                    cand_rel = f"assets/audio/{sub}/{rel}"
                    cand_abs = _ensure_within_root(project_root / "assets" / "audio", project_root / cand_rel, label)
                    if cand_abs.is_file():
                        matched_disk = cand_rel
                        break
                if matched_disk is None:
                    canonical = f"assets/audio/sfx/{rel}"
                else:
                    canonical = matched_disk

    _check_forbidden_extension(canonical, label)
    if Path(canonical).suffix.lower() != ".wav":
        raise BundleValidationError(f"{label}: audio path must reference a .wav file ({raw_ref!r})")
    if not canonical.startswith("assets/audio/") or len(canonical) <= len("assets/audio/"):
        raise BundleValidationError(f"{label}: audio path must stay under 'assets/audio/' ({raw_ref!r})")

    audio_root = project_root / "assets" / "audio"
    resolved = _ensure_within_root(audio_root, project_root / canonical, label)
    if canonical not in bundle_wav_refs and not resolved.is_file():
        raise BundleValidationError(f"{label}: referenced WAV '{canonical}' not found in bundle or under assets/audio/")
    return canonical


def _infer_audio_subfolders_from_mapping(mapping: dict[str, Any] | None) -> dict[str, str]:
    inferred: dict[str, str] = {}
    if not mapping:
        return inferred
    events = mapping["events"] if "events" in mapping and isinstance(mapping["events"], dict) else mapping
    for entry in events.values():
        if not isinstance(entry, dict):
            continue
        raw_ref = _extract_audio_file_ref(entry)
        if raw_ref is None:
            continue
        file_ref = _strip_res_prefix(raw_ref)
        if "\\" in file_ref or file_ref.startswith("/"):
            continue
        sub = _extract_subfolder_from_path(file_ref)
        if sub is not None:
            inferred[posixpath.basename(file_ref)] = sub
    return inferred


def _validate_audio_bundle(
    bundle_path: Path,
    project_root: Path,
    entries: dict[str, bytes],
    manifest_meta: dict[str, dict[str, Any]],
) -> list[PlannedWrite]:
    planned: list[PlannedWrite] = []
    seen_dests: dict[str, str] = {}

    mapping_data: dict[str, Any] | None = None
    mapping_zip_path: str | None = None

    for rel_path, data in sorted(entries.items()):
        basename = posixpath.basename(rel_path)
        ext = Path(basename).suffix.lower()
        if basename == "audio_mapping.json":
            if mapping_zip_path is not None:
                raise BundleValidationError(
                    f"{rel_path}: duplicate audio_mapping.json (already saw '{mapping_zip_path}')"
                )
            parsed = _parse_json_strict(data, rel_path)
            if not isinstance(parsed, dict):
                raise BundleValidationError(f"{rel_path}: expected JSON object")
            mapping_data = parsed
            mapping_zip_path = rel_path
        elif ext == ".wav":
            _validate_wav_bytes(data, rel_path)
        else:
            raise BundleValidationError(f"{rel_path}: unsupported file for SLIAG-Audio-Lab")

    inferred_subfolders = _infer_audio_subfolders_from_mapping(mapping_data)
    bundle_wav_refs: set[str] = set()
    bundle_wav_by_basename: dict[str, str] = {}

    for rel_path, data in sorted(entries.items()):
        basename = posixpath.basename(rel_path)
        if basename == "audio_mapping.json":
            dest_rel = "data/audio_mapping.json"
        else:
            sub = _extract_subfolder_from_path(rel_path)
            if sub is None:
                meta_sub = manifest_meta.get(rel_path, {}).get("subfolder")
                if isinstance(meta_sub, str) and meta_sub.lower() in ALLOWED_AUDIO_SUBFOLDERS:
                    sub = meta_sub.lower()
            if sub is None:
                sub = inferred_subfolders.get(basename, "sfx")
            dest_rel = f"assets/audio/{sub}/{basename}"
            bundle_wav_refs.add(dest_rel)
            bundle_wav_by_basename[basename] = dest_rel

        if dest_rel in seen_dests:
            raise BundleValidationError(
                f"{rel_path}: destination collision on '{dest_rel}' with '{seen_dests[dest_rel]}'"
            )
        seen_dests[dest_rel] = rel_path
        dest_abs = _ensure_within_root(project_root, project_root / dest_rel, rel_path)
        planned.append(PlannedWrite(bundle_path, rel_path, dest_rel, dest_abs, data))

    if mapping_data is not None and mapping_zip_path is not None:
        events = _extract_mapping_events(mapping_data, mapping_zip_path)
        for event_id, entry in events.items():
            ev_label = f"{mapping_zip_path}[{event_id}]"
            if not isinstance(entry, dict):
                raise BundleValidationError(f"{ev_label}: event entry must be an object")
            bus = entry.get("bus")
            if not isinstance(bus, str) or bus not in ALLOWED_AUDIO_BUSES:
                raise BundleValidationError(f"{ev_label}: invalid bus {bus!r} (allowed: {sorted(ALLOWED_AUDIO_BUSES)})")
            vol = entry.get("volume_db")
            if not _is_real_number(vol) or not (-60.0 <= float(vol) <= 0.0):
                raise BundleValidationError(f"{ev_label}: 'volume_db' must be in [-60.0, 0.0] (got {vol!r})")
            present_keys = [k for k in AUDIO_PATH_KEYS if k in entry]
            if not present_keys:
                raise BundleValidationError(
                    f"{ev_label}: event must define non-empty string 'file', 'path', or 'resource_path'"
                )
            canonical_by_key: dict[str, str] = {}
            for key in present_keys:
                canonical_by_key[key] = _validate_audio_mapping_ref(
                    entry[key],
                    f"{ev_label}.{key}",
                    bundle_wav_refs,
                    bundle_wav_by_basename,
                    project_root,
                )
            unique_canonicals = set(canonical_by_key.values())
            if len(unique_canonicals) > 1:
                raise BundleValidationError(f"{ev_label}: conflicting audio path keys {canonical_by_key!r}")

    return planned


def _assert_audit_write_isolated(dest_rel: str, label: str) -> None:
    if any(dest_rel.startswith(prefix) for prefix in AUDIT_PROTECTED_PREFIXES):
        raise BundleValidationError(
            f"{label}: read-only audit destination '{dest_rel}' must not touch protected project dirs "
            f"({', '.join(AUDIT_PROTECTED_PREFIXES)})"
        )
    if not dest_rel.startswith(f"{AUDIT_OUTPUT_ROOT_REL}/"):
        raise BundleValidationError(
            f"{label}: read-only audit destination '{dest_rel}' must stay inside '{AUDIT_OUTPUT_ROOT_REL}/'"
        )


def _validate_scene_audit_bundle(
    bundle_path: Path,
    project_root: Path,
    manifest: dict[str, Any],
    manifest_raw: bytes,
    entries: dict[str, bytes],
) -> list[PlannedWrite]:
    if manifest.get("scope") != READ_ONLY_AUDIT_SCOPE:
        raise BundleValidationError(
            f"{MANIFEST_FILENAME}: 'scope' must be {READ_ONLY_AUDIT_SCOPE!r} for SIAG-Scene-Analyzer "
            f"(got {manifest.get('scope')!r})"
        )

    entry_keys = set(entries.keys())
    extra = sorted(entry_keys - SCENE_ANALYZER_ALLOWED_FILES)
    missing = sorted(SCENE_ANALYZER_REQUIRED_FILES - entry_keys)
    if extra or missing:
        parts: list[str] = []
        if extra:
            parts.append(f"unexpected files {extra}")
        if missing:
            parts.append(f"missing required files {missing}")
        raise BundleValidationError(
            f"SIAG-Scene-Analyzer: payload must contain "
            f"{sorted(SCENE_ANALYZER_REQUIRED_FILES)} (optional: {sorted(SCENE_ANALYZER_OPTIONAL_FILES)}) "
            f"({'; '.join(parts)})"
        )

    # Validate scene_audit_report.json strictly
    report_bytes = entries["scene_audit_report.json"]
    report = _parse_json_strict(report_bytes, "scene_audit_report.json")
    if not isinstance(report, dict):
        raise BundleValidationError("scene_audit_report.json: expected JSON object")
    if report.get("source_app") != "SIAG-Scene-Analyzer":
        raise BundleValidationError(
            f"scene_audit_report.json: 'source_app' must be 'SIAG-Scene-Analyzer' (got {report.get('source_app')!r})"
        )
    if report.get("scope") != READ_ONLY_AUDIT_SCOPE:
        raise BundleValidationError(
            f"scene_audit_report.json: 'scope' must be {READ_ONLY_AUDIT_SCOPE!r} (got {report.get('scope')!r})"
        )

    findings = report.get("findings")
    if not isinstance(findings, list):
        raise BundleValidationError("scene_audit_report.json: 'findings' must be a list")
    for idx, item in enumerate(findings):
        f_label = f"scene_audit_report.json.findings[{idx}]"
        if not isinstance(item, dict):
            raise BundleValidationError(f"{f_label}: expected JSON object")
        category = item.get("category")
        if not isinstance(category, str) or category not in ALLOWED_FINDING_CATEGORIES:
            raise BundleValidationError(
                f"{f_label}: invalid 'category' {category!r} (allowed: {sorted(ALLOWED_FINDING_CATEGORIES)})"
            )
        if "confidence" in item:
            conf = item["confidence"]
            if not _is_real_number(conf) or not (0.0 <= float(conf) <= 100.0):
                raise BundleValidationError(
                    f"{f_label}: 'confidence' must be a finite number in [0, 100] (got {conf!r})"
                )

    # Validate SCENE_FIX_BACKLOG.md
    backlog_bytes = entries["SCENE_FIX_BACKLOG.md"]
    try:
        backlog_text = backlog_bytes.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise BundleValidationError(f"SCENE_FIX_BACKLOG.md: invalid UTF-8 ({exc})") from exc
    if not backlog_text.strip():
        raise BundleValidationError("SCENE_FIX_BACKLOG.md: content must not be empty")

    # Validate optional SCENE_AUDIT_LOG.md
    audit_log_bytes = entries.get("SCENE_AUDIT_LOG.md")
    if audit_log_bytes is not None:
        try:
            audit_log_text = audit_log_bytes.decode("utf-8")
        except UnicodeDecodeError as exc:
            raise BundleValidationError(f"SCENE_AUDIT_LOG.md: invalid UTF-8 ({exc})") from exc
        if not audit_log_text.strip():
            raise BundleValidationError("SCENE_AUDIT_LOG.md: content must not be empty")

    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    safe_stem = SAFE_STEM_RE.sub("_", bundle_path.stem).strip("._") or "audit"
    target_dir_rel = f"{AUDIT_OUTPUT_ROOT_REL}/{timestamp}_{safe_stem}"

    planned: list[PlannedWrite] = []
    out_items: list[tuple[str, bytes]] = [
        ("scene_audit_report.json", report_bytes),
        ("SCENE_FIX_BACKLOG.md", backlog_bytes),
        (MANIFEST_FILENAME, manifest_raw),
    ]
    if audit_log_bytes is not None:
        out_items.append(("SCENE_AUDIT_LOG.md", audit_log_bytes))
    for zip_name, data in out_items:
        dest_rel = f"{target_dir_rel}/{zip_name}"
        _assert_audit_write_isolated(dest_rel, zip_name)
        dest_abs = _ensure_within_root(project_root, project_root / dest_rel, zip_name)
        planned.append(PlannedWrite(bundle_path, zip_name, dest_rel, dest_abs, data))

    return planned


def _is_valid_coord_system(value: Any) -> bool:
    return isinstance(value, str) and ("Y-Up" in value) and ("-Z" in value)


def _extract_min_y(meta: dict[str, Any], label: str) -> float:
    if "min_y" in meta and meta["min_y"] is not None:
        val = meta["min_y"]
        if not _is_real_number(val):
            raise BundleValidationError(f"{label}: 'min_y' must be a finite number (got {val!r})")
        return float(val)
    bounds = meta.get("bounds_meters")
    if isinstance(bounds, dict):
        min_vec = bounds.get("min")
        if isinstance(min_vec, list) and len(min_vec) >= 2 and _is_real_number(min_vec[1]):
            return float(min_vec[1])
    raise BundleValidationError(f"{label}: missing finite numeric 'min_y' or 'bounds_meters.min[1]'")


def _extract_named_items(raw: Any, label: str) -> set[str]:
    if not isinstance(raw, list):
        raise BundleValidationError(f"{label}: must be a list of strings or objects with 'name'")
    names: set[str] = set()
    for idx, item in enumerate(raw):
        if isinstance(item, str) and item.strip():
            names.add(item.strip())
        elif isinstance(item, dict) and isinstance(item.get("name"), str) and item["name"].strip():
            names.add(item["name"].strip())
        else:
            raise BundleValidationError(f"{label}[{idx}]: expected non-empty string or object with non-empty 'name'")
    return names


def _validate_glb_bytes(data: bytes, label: str) -> None:
    if len(data) < GLB_MIN_BYTES or data[:4] != GLB_MAGIC:
        raise BundleValidationError(
            f"{label}: invalid GLB binary (must be >= {GLB_MIN_BYTES} bytes with 'glTF' magic header)"
        )


def _validate_weapon_spec(spec: Any, label: str) -> tuple[str, dict[str, Any]]:
    if not isinstance(spec, dict):
        raise BundleValidationError(f"{label}: expected JSON object")

    weapon_id = spec.get("weapon_id")
    if not isinstance(weapon_id, str) or not ASSET_ID_RE.fullmatch(weapon_id):
        raise BundleValidationError(f"{label}: 'weapon_id' must match {ASSET_ID_RE.pattern!r} (got {weapon_id!r})")

    for text_key in ("display_name", "owner_fighter_id"):
        val = spec.get(text_key)
        if not isinstance(val, str) or not val.strip():
            raise BundleValidationError(f"{label}: '{text_key}' must be a non-empty string (got {val!r})")

    for sock_key in ("grip_socket", "holster_socket"):
        sock = spec.get(sock_key)
        if not isinstance(sock, str) or sock not in REQUIRED_3D_SOCKETS_SET:
            raise BundleValidationError(
                f"{label}: invalid '{sock_key}' {sock!r} (allowed: {list(REQUIRED_3D_SOCKETS)})"
            )

    draw_mode = spec.get("draw_mode")
    if not isinstance(draw_mode, str) or draw_mode not in ALLOWED_WEAPON_DRAW_MODES:
        raise BundleValidationError(
            f"{label}: invalid 'draw_mode' {draw_mode!r} (allowed: {sorted(ALLOWED_WEAPON_DRAW_MODES)})"
        )

    impact_class = spec.get("impact_class")
    if not isinstance(impact_class, str) or impact_class not in ALLOWED_WEAPON_IMPACT_CLASSES:
        raise BundleValidationError(
            f"{label}: invalid 'impact_class' {impact_class!r} (allowed: {sorted(ALLOWED_WEAPON_IMPACT_CLASSES)})"
        )

    extents = spec.get("hitbox_extents")
    if (
        not isinstance(extents, list)
        or len(extents) != 3
        or not all(_is_real_number(v) and float(v) > 0.0 for v in extents)
    ):
        raise BundleValidationError(
            f"{label}: 'hitbox_extents' must be a list of 3 finite numbers > 0 (got {extents!r})"
        )

    raw_physics = spec.get("physics")
    if raw_physics is not None and not isinstance(raw_physics, dict):
        raise BundleValidationError(f"{label}: 'physics' must be a JSON object")
    phys_src = raw_physics if isinstance(raw_physics, dict) else spec
    phys_label = f"{label}.physics" if isinstance(raw_physics, dict) else label

    mass_kg = phys_src.get("mass_kg")
    if not _is_real_number(mass_kg) or float(mass_kg) <= 0.0:
        raise BundleValidationError(f"{phys_label}: 'mass_kg' must be a finite number > 0 (got {mass_kg!r})")

    for param in ("friction", "bounce", "linear_damp", "angular_damp", "disarm_impulse"):
        pval = phys_src.get(param)
        if not _is_real_number(pval) or float(pval) < 0.0:
            raise BundleValidationError(f"{phys_label}: '{param}' must be a finite number >= 0 (got {pval!r})")

    return weapon_id, spec


def _validate_fighter_visual_approved(meta_data: dict[str, Any], label: str) -> bool:
    if "visual_approved" not in meta_data:
        return False
    raw_approved = meta_data["visual_approved"]
    if not isinstance(raw_approved, bool):
        raise BundleValidationError(
            f"{label}: fighter 'visual_approved' must be a boolean "
            f"(got {type(raw_approved).__name__}: {raw_approved!r})"
        )
    if raw_approved:
        raw_pipeline = meta_data.get("source_pipeline")
        if not isinstance(raw_pipeline, str) or not raw_pipeline.strip():
            raise BundleValidationError(
                f"{label}: fighter with 'visual_approved': true must declare non-empty "
                f"'source_pipeline' in {sorted(ALLOWED_APPROVED_FIGHTER_PIPELINES)}"
            )
        pipeline = raw_pipeline.strip()
        if pipeline == "offline_synthesizer":
            raise BundleValidationError(
                f"{label}: fighter with 'visual_approved': true cannot use "
                f"'source_pipeline': 'offline_synthesizer' "
                f"(allowed: {sorted(ALLOWED_APPROVED_FIGHTER_PIPELINES)})"
            )
        if pipeline not in ALLOWED_APPROVED_FIGHTER_PIPELINES:
            raise BundleValidationError(
                f"{label}: fighter with 'visual_approved': true has unsupported "
                f"'source_pipeline' {pipeline!r} "
                f"(allowed: {sorted(ALLOWED_APPROVED_FIGHTER_PIPELINES)})"
            )
    return raw_approved


def _resolve_3d_asset_type(obj: dict[str, Any], label: str) -> str:
    raw_cat = obj.get("asset_category")
    raw_type = obj.get("asset_type")
    resolved_from_cat: str | None = None
    resolved_from_type: str | None = None

    if raw_cat is not None:
        if not isinstance(raw_cat, str) or raw_cat not in ALLOWED_3D_ASSET_CATEGORIES:
            raise BundleValidationError(
                f"{label}: invalid 'asset_category' {raw_cat!r} (allowed: {sorted(ALLOWED_3D_ASSET_CATEGORIES)})"
            )
        resolved_from_cat = ASSET_CATEGORY_TO_TYPE[raw_cat]

    if raw_type is not None:
        if not isinstance(raw_type, str) or raw_type not in ALLOWED_3D_ASSET_TYPES:
            raise BundleValidationError(
                f"{label}: invalid 'asset_type' {raw_type!r} (allowed: {sorted(ALLOWED_3D_ASSET_TYPES)})"
            )
        resolved_from_type = raw_type

    if resolved_from_cat is not None and resolved_from_type is not None:
        if resolved_from_cat != resolved_from_type:
            raise BundleValidationError(
                f"{label}: 'asset_category' {raw_cat!r} conflicts with 'asset_type' {raw_type!r}"
            )
        return resolved_from_type
    if resolved_from_type is not None:
        return resolved_from_type
    if resolved_from_cat is not None:
        return resolved_from_cat

    raise BundleValidationError(
        f"{label}: missing 'asset_type' or 'asset_category' (allowed categories: {sorted(ALLOWED_3D_ASSET_CATEGORIES)})"
    )


def _is_normal_map_texture_name(filename: str) -> bool:
    stem = posixpath.splitext(posixpath.basename(filename))[0].lower()
    return stem == "normal" or stem.startswith("normal_") or "_normal" in stem


def _set_import_param(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf"^{re.escape(key)}=.*$", re.MULTILINE)
    if pattern.search(text):
        return pattern.sub(f"{key}={value}", text, count=1)
    if "[params]" in text:
        return text.rstrip("\n") + f"\n{key}={value}\n"
    return text.rstrip("\n") + f"\n\n[params]\n\n{key}={value}\n"


def _validate_animation_pack_glb(data: bytes, label: str) -> list[str]:
    if len(data) < 20 or data[:4] != GLB_MAGIC:
        raise BundleValidationError(f"{label}: invalid GLB header for animation_pack")
    chunk_len, chunk_type = struct.unpack_from("<I4s", data, 12)
    if chunk_type != b"JSON" or 20 + chunk_len > len(data):
        raise BundleValidationError(f"{label}: missing or truncated glTF JSON chunk")
    gltf = _parse_json_strict(data[20 : 20 + chunk_len], f"{label}.gltf")
    if not isinstance(gltf, dict):
        raise BundleValidationError(f"{label}: glTF root must be a JSON object")
    anims = gltf.get("animations")
    if not isinstance(anims, list) or len(anims) < len(REQUIRED_ANIMATION_PACK_STATES):
        raise BundleValidationError(
            f"{label}: animation_pack must contain at least {len(REQUIRED_ANIMATION_PACK_STATES)} "
            f"baked glTF animations (got {len(anims) if isinstance(anims, list) else 0})"
        )
    by_name: dict[str, dict[str, Any]] = {}
    for idx, anim in enumerate(anims):
        if not isinstance(anim, dict):
            raise BundleValidationError(f"{label}: animations[{idx}] must be an object")
        name = anim.get("name")
        if isinstance(name, str) and name:
            by_name[name] = anim
    missing = [s for s in REQUIRED_ANIMATION_PACK_STATES if s not in by_name]
    if missing:
        raise BundleValidationError(f"{label}: animation_pack missing required state clips: {missing}")
    for state in REQUIRED_ANIMATION_PACK_STATES:
        anim = by_name[state]
        channels = anim.get("channels")
        samplers = anim.get("samplers")
        if not isinstance(channels, list) or not channels or not isinstance(samplers, list) or not samplers:
            raise BundleValidationError(f"{label}: animation '{state}' must have non-empty channels and samplers")
    return sorted(by_name.keys())


def _build_3d_glb_import_bytes(dest_rel: str, asset_type: str, existing_import_path: Path | None = None) -> bytes:
    retarget_node_block = (
        '"nodes": {\n'
        '"PATH:Skeleton3D": {\n'
        f'"retarget/bone_map": Resource("{SHARED_HUMANOID_BONE_MAP_RES}"),\n'
        '"retarget/bone_renamer/rename_bones": true,\n'
        '"retarget/bone_renamer/unique_node/make_unique": true,\n'
        '"retarget/bone_renamer/unique_node/skeleton_name": "GeneralSkeleton",\n'
        '"retarget/rest_fixer/apply_node_transforms": true,\n'
        '"retarget/rest_fixer/normalize_position_tracks": true,\n'
        '"retarget/rest_fixer/overwrite_axis/fix_silhouette/enable": false,\n'
        '"retarget/rest_fixer/retarget_method": 1\n'
        "}\n"
        "}"
    )
    if asset_type == "animation_pack":
        subres = (
            "_subresources={\n"
            '"animations": {\n'
            '"block": {\n"settings/loop_mode": 1\n},\n'
            '"idle": {\n"settings/loop_mode": 1\n},\n'
            '"run": {\n"settings/loop_mode": 1\n}\n'
            "},\n" + retarget_node_block + "\n}"
        )
        lines = [
            "[remap]",
            "",
            'importer="animation_library"',
            "importer_version=1",
            'type="AnimationLibrary"',
            "",
            "[deps]",
            "",
            f'source_file="res://{dest_rel}"',
            "",
            "[params]",
            "",
            'nodes/root_type=""',
            'nodes/root_name=""',
            "nodes/root_script=null",
            "nodes/apply_root_scale=true",
            "nodes/root_scale=1.0",
            "nodes/import_as_skeleton_bones=false",
            "nodes/use_name_suffixes=true",
            "nodes/use_node_type_suffixes=true",
            "skins/use_named_skins=true",
            "animation/import=true",
            "animation/fps=30",
            "animation/trimming=false",
            "animation/remove_immutable_tracks=true",
            "animation/import_rest_as_RESET=false",
            'import_script/path=""',
            subres,
            "gltf/naming_version=2",
            "gltf/embedded_image_handling=1",
            "gltf/texture_map_mode=1",
            "",
        ]
        return "\n".join(lines).encode("utf-8")

    subres_fighter = "_subresources={\n" + retarget_node_block + "\n}"
    if existing_import_path is not None and existing_import_path.is_file():
        content = existing_import_path.read_text(encoding="utf-8")
        if re.search(r"^_subresources=\{.*?\}", content, flags=re.MULTILINE | re.DOTALL):
            content = re.sub(
                r"^_subresources=\{.*?\n?\}",
                subres_fighter,
                content,
                count=1,
                flags=re.MULTILINE | re.DOTALL,
            )
        else:
            content = _set_import_param(content, "_subresources", subres_fighter.split("=", 1)[1])
        if not content.endswith("\n"):
            content += "\n"
        return content.encode("utf-8")

    lines = [
        "[remap]",
        "",
        'importer="scene"',
        "importer_version=1",
        'type="PackedScene"',
        "",
        "[deps]",
        "",
        f'source_file="res://{dest_rel}"',
        "",
        "[params]",
        "",
        'nodes/root_type=""',
        'nodes/root_name=""',
        "nodes/root_script=null",
        "nodes/apply_root_scale=true",
        "nodes/root_scale=1.0",
        "nodes/import_as_skeleton_bones=false",
        "nodes/use_name_suffixes=true",
        "nodes/use_node_type_suffixes=true",
        "meshes/ensure_tangents=true",
        "meshes/generate_lods=true",
        "meshes/create_shadow_meshes=true",
        "skins/use_named_skins=true",
        "animation/import=true",
        "animation/fps=30",
        "animation/trimming=false",
        "animation/remove_immutable_tracks=true",
        "animation/import_rest_as_RESET=false",
        'import_script/path=""',
        subres_fighter,
        "gltf/naming_version=2",
        "gltf/embedded_image_handling=1",
        "gltf/texture_map_mode=1",
        "",
    ]
    return "\n".join(lines).encode("utf-8")


def _build_3d_texture_import_bytes(dest_rel: str, existing_import_path: Path | None = None) -> bytes:
    is_normal = _is_normal_map_texture_name(dest_rel)
    normal_val = "1" if is_normal else "0"
    if existing_import_path is not None and existing_import_path.is_file():
        content = existing_import_path.read_text(encoding="utf-8")
        content = _set_import_param(content, "compress/mode", "2")
        content = _set_import_param(content, "compress/normal_map", normal_val)
        content = _set_import_param(content, "mipmaps/generate", "true")
        content = _set_import_param(content, "detect_3d/compress_to", "0")
        if not content.endswith("\n"):
            content += "\n"
        return content.encode("utf-8")

    lines = [
        "[remap]",
        "",
        'importer="texture"',
        'type="CompressedTexture2D"',
        "",
        "[deps]",
        "",
        f'source_file="res://{dest_rel}"',
        "",
        "[params]",
        "",
        "compress/mode=2",
        "compress/high_quality=false",
        "compress/high_quality_mode=0",
        "compress/lossy_quality=0.7",
        "compress/uastc_level=0",
        "compress/rdo_quality_loss=0.0",
        "compress/hdr_compression=1",
        f"compress/normal_map={normal_val}",
        "compress/channel_pack=0",
        "mipmaps/generate=true",
        "mipmaps/limit=-1",
        "mipmaps/preserve_alpha_test_coverage=false",
        "mipmaps/alpha_test_threshold=0.5",
        "roughness/mode=0",
        'roughness/src_normal=""',
        "process/channel_remap/red=0",
        "process/channel_remap/green=1",
        "process/channel_remap/blue=2",
        "process/channel_remap/alpha=3",
        "process/fix_alpha_border=true",
        "process/premult_alpha=false",
        "process/normal_map_invert_y=false",
        "process/hdr_as_srgb=false",
        "process/hdr_clamp_exposure=false",
        "process/size_limit=0",
        "detect_3d/compress_to=0",
        "",
    ]
    return "\n".join(lines).encode("utf-8")


def _validate_3d_asset_bundle(
    bundle_path: Path,
    project_root: Path,
    manifest: dict[str, Any],
    manifest_raw: bytes,
    entries: dict[str, bytes],
) -> tuple[list[PlannedWrite], dict[str, dict[str, Any]], dict[str, bool]]:
    asset_id = manifest.get("asset_id")
    if not isinstance(asset_id, str) or not ASSET_ID_RE.fullmatch(asset_id):
        raise BundleValidationError(
            f"{MANIFEST_FILENAME}: 'asset_id' must match {ASSET_ID_RE.pattern!r} (got {asset_id!r})"
        )

    asset_type = _resolve_3d_asset_type(manifest, MANIFEST_FILENAME)

    coord_system = manifest.get("coord_system")
    if asset_type == "arena_material_kit":
        if coord_system is not None and not _is_valid_coord_system(coord_system):
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: 'coord_system' must contain 'Y-Up' and '-Z' (got {coord_system!r})"
            )
    elif not _is_valid_coord_system(coord_system):
        raise BundleValidationError(
            f"{MANIFEST_FILENAME}: 'coord_system' must contain 'Y-Up' and '-Z' (got {coord_system!r})"
        )

    normal_format = manifest.get("normal_format")
    if normal_format != "OpenGL +Y":
        raise BundleValidationError(f"{MANIFEST_FILENAME}: 'normal_format' must be 'OpenGL +Y' (got {normal_format!r})")

    glb_paths: list[str] = []
    png_dims: dict[str, tuple[int, int]] = {}
    meta_zip_path: str | None = None
    meta_data: dict[str, Any] | None = None
    weapon_spec_zip_path: str | None = None
    weapon_spec_raw: dict[str, Any] | None = None

    for rel_path, data in sorted(entries.items()):
        basename = posixpath.basename(rel_path)
        ext = Path(basename).suffix.lower()

        if ext == ".glb":
            if asset_type == "arena_material_kit":
                raise BundleValidationError(f"{rel_path}: .glb files are not allowed in 'arena_material_kit' bundles")
            _validate_glb_bytes(data, rel_path)
            glb_paths.append(rel_path)
        elif ext == ".png":
            if not ALLOWED_3D_PBR_PNG_RE.fullmatch(basename):
                raise BundleValidationError(
                    f"{rel_path}: PNG texture must be PBR role 'albedo', 'normal_gl', 'orm', or 'emissive_mask'"
                )
            dup_prefix = f"{asset_id}_{asset_id}_".lower()
            if basename.lower().startswith(dup_prefix):
                raise BundleValidationError(
                    f"{rel_path}: duplicate double-prefixed texture '{basename}' is forbidden "
                    f"(expected '{asset_id}_<role>.png')"
                )
            png_dims[rel_path] = _validate_png_bytes(data, rel_path)
        elif basename == "asset_meta.json":
            if meta_zip_path is not None:
                raise BundleValidationError(f"{rel_path}: duplicate asset_meta.json (already saw '{meta_zip_path}')")
            parsed = _parse_json_strict(data, rel_path)
            if not isinstance(parsed, dict):
                raise BundleValidationError(f"{rel_path}: expected JSON object")
            meta_zip_path = rel_path
            meta_data = parsed
        elif basename == "weapon_spec.json":
            if asset_type != "weapon":
                raise BundleValidationError(
                    f"{rel_path}: 'weapon_spec.json' is only allowed for asset_type 'weapon' (got {asset_type!r})"
                )
            if weapon_spec_zip_path is not None:
                raise BundleValidationError(
                    f"{rel_path}: duplicate weapon_spec.json (already saw '{weapon_spec_zip_path}')"
                )
            parsed = _parse_json_strict(data, rel_path)
            if not isinstance(parsed, dict):
                raise BundleValidationError(f"{rel_path}: expected JSON object")
            weapon_spec_zip_path = rel_path
            weapon_spec_raw = parsed
        else:
            raise BundleValidationError(f"{rel_path}: unsupported file for {ASSET_FORGE_APP}")

    if asset_type == "arena_material_kit":
        if not png_dims:
            raise BundleValidationError(
                f"{ASSET_FORGE_APP}: 'arena_material_kit' must contain at least one PBR texture PNG "
                "(albedo, normal_gl, or orm)"
            )
    elif not glb_paths:
        raise BundleValidationError(f"{ASSET_FORGE_APP}: bundle must contain at least one .glb file")
    if meta_zip_path is None or meta_data is None:
        raise BundleValidationError(f"{ASSET_FORGE_APP}: missing required 'asset_meta.json'")

    if meta_data.get("asset_id") != asset_id:
        raise BundleValidationError(
            f"{meta_zip_path}: 'asset_id' {meta_data.get('asset_id')!r} does not match manifest {asset_id!r}"
        )
    meta_asset_type = _resolve_3d_asset_type(meta_data, meta_zip_path)
    if meta_asset_type != asset_type:
        raise BundleValidationError(
            f"{meta_zip_path}: resolved asset type {meta_asset_type!r} does not match manifest {asset_type!r}"
        )

    if png_dims and _requires_2026_pbr_2k(manifest, meta_data):
        _validate_pbr_resolution_2026(png_dims)

    _validate_triangle_budget(meta_data, asset_type, meta_zip_path)

    catalog_updates: dict[str, dict[str, Any]] = {}
    fighter_visual_approved: dict[str, bool] = {}

    if asset_type == "fighter":
        meta_coord = meta_data.get("coord_system")
        if not _is_valid_coord_system(meta_coord):
            raise BundleValidationError(
                f"{meta_zip_path}: fighter 'coord_system' must contain 'Y-Up' and '-Z' (got {meta_coord!r})"
            )
        min_y = _extract_min_y(meta_data, meta_zip_path)
        if abs(min_y) > MIN_Y_TOLERANCE:
            raise BundleValidationError(
                f"{meta_zip_path}: fighter min_y must satisfy abs(min_y) <= {MIN_Y_TOLERANCE} (got {min_y!r})"
            )
        sockets = _extract_named_items(meta_data.get("sockets"), f"{meta_zip_path}.sockets")
        missing_sockets = [s for s in REQUIRED_3D_SOCKETS if s not in sockets]
        if missing_sockets:
            raise BundleValidationError(f"{meta_zip_path}: fighter missing required sockets: {missing_sockets}")
        if meta_data.get("has_fused_weapon") is True or meta_data.get("fused_weapon") is True:
            raise BundleValidationError(
                f"{meta_zip_path}: fighter must not contain a fused weapon "
                "(has_fused_weapon / fused_weapon must be false)"
            )
        for count_key in ("skin_count", "skinned_mesh_count"):
            if count_key in meta_data and meta_data[count_key] is not None:
                cval = meta_data[count_key]
                if not _is_real_number(cval) or int(cval) != 1 or float(cval) != 1.0:
                    raise BundleValidationError(f"{meta_zip_path}: fighter '{count_key}' must be == 1 (got {cval!r})")
        fighter_visual_approved[asset_id] = _validate_fighter_visual_approved(meta_data, meta_zip_path)
        dest_dir_rel = f"assets/studio_3d/fighters/{asset_id}"
    elif asset_type == "weapon":
        grip_origin = meta_data.get("grip_origin")
        if (
            not isinstance(grip_origin, list)
            or len(grip_origin) != 3
            or not all(_is_real_number(v) and abs(float(v)) <= GRIP_ORIGIN_TOLERANCE for v in grip_origin)
        ):
            raise BundleValidationError(
                f"{meta_zip_path}: weapon 'grip_origin' must be [0, 0, 0] within "
                f"{GRIP_ORIGIN_TOLERANCE} tolerance (got {grip_origin!r})"
            )
        markers = _extract_named_items(meta_data.get("markers"), f"{meta_zip_path}.markers")
        missing_markers = [m for m in REQUIRED_WEAPON_MARKERS if m not in markers]
        if missing_markers:
            raise BundleValidationError(f"{meta_zip_path}: weapon missing required markers: {missing_markers}")
        if weapon_spec_zip_path is None or weapon_spec_raw is None:
            raise BundleValidationError(f"{ASSET_FORGE_APP}: weapon bundle missing required 'weapon_spec.json'")
        weapon_id, validated_spec = _validate_weapon_spec(weapon_spec_raw, weapon_spec_zip_path)
        dest_dir_rel = f"assets/studio_3d/weapons/{weapon_id}"
        primary_glb_name = posixpath.basename(glb_paths[0])
        catalog_entry = dict(validated_spec)
        if "reach_meters" in catalog_entry and _is_real_number(catalog_entry["reach_meters"]):
            catalog_entry["reach_m"] = float(catalog_entry["reach_meters"])
        elif "reach_m" in catalog_entry and _is_real_number(catalog_entry["reach_m"]):
            catalog_entry["reach_meters"] = float(catalog_entry["reach_m"])
        phys_entry = catalog_entry.get("physics")
        if isinstance(phys_entry, dict):
            phys_copy = dict(phys_entry)
        else:
            phys_copy = {}
        if "mass_kg" in phys_copy and _is_real_number(phys_copy["mass_kg"]):
            phys_copy["mass"] = float(phys_copy["mass_kg"])
        elif "mass_kg" in catalog_entry and _is_real_number(catalog_entry["mass_kg"]):
            phys_copy["mass_kg"] = float(catalog_entry["mass_kg"])
            phys_copy["mass"] = float(catalog_entry["mass_kg"])
        if "hitbox_extents" in catalog_entry and isinstance(catalog_entry["hitbox_extents"], list):
            phys_copy["collider_size"] = list(catalog_entry["hitbox_extents"])
        if phys_copy:
            catalog_entry["physics"] = phys_copy
        catalog_entry["asset_id"] = asset_id
        catalog_entry["asset_dir"] = dest_dir_rel
        catalog_entry["glb_path"] = f"res://{dest_dir_rel}/{primary_glb_name}"
        catalog_entry["weapon_spec_path"] = f"res://{dest_dir_rel}/weapon_spec.json"
        catalog_entry["meta_path"] = f"res://{dest_dir_rel}/asset_meta.json"
        catalog_entry["spec_path"] = f"res://{dest_dir_rel}/weapon_spec.json"
        catalog_updates[weapon_id] = catalog_entry
    elif asset_type == "arena_prop":
        min_y = _extract_min_y(meta_data, meta_zip_path)
        if abs(min_y) > MIN_Y_TOLERANCE:
            raise BundleValidationError(
                f"{meta_zip_path}: arena_prop min_y must satisfy abs(min_y) <= {MIN_Y_TOLERANCE} (got {min_y!r})"
            )
        spawn_radius = meta_data.get("spawn_clear_radius_m")
        if spawn_radius is None:
            spawn_radius = meta_data.get("spawn_clear_radius")
        if not _is_real_number(spawn_radius) or float(spawn_radius) < MIN_SPAWN_CLEAR_RADIUS_M:
            raise BundleValidationError(
                f"{meta_zip_path}: arena_prop 'spawn_clear_radius_m' must be a finite number >= "
                f"{MIN_SPAWN_CLEAR_RADIUS_M} (got {spawn_radius!r})"
            )
        dest_dir_rel = f"assets/studio_3d/props/{asset_id}"
    elif asset_type == "arena_material_kit":
        manifest_arena_id = manifest.get("arena_id")
        meta_arena_id = meta_data.get("arena_id")
        if manifest_arena_id is not None and meta_arena_id is not None and manifest_arena_id != meta_arena_id:
            raise BundleValidationError(
                f"{meta_zip_path}: 'arena_id' {meta_arena_id!r} does not match manifest {manifest_arena_id!r}"
            )
        arena_id_raw = (
            manifest_arena_id
            if manifest_arena_id is not None
            else (meta_arena_id if meta_arena_id is not None else asset_id)
        )
        if not isinstance(arena_id_raw, str) or not ASSET_ID_RE.fullmatch(arena_id_raw):
            raise BundleValidationError(
                f"{meta_zip_path}: 'arena_id' must match {ASSET_ID_RE.pattern!r} (got {arena_id_raw!r})"
            )
        dest_dir_rel = f"assets/studio_3d/arenas/{arena_id_raw}/materials"
    elif asset_type == "animation_pack":
        for glb_rel in glb_paths:
            _validate_animation_pack_glb(entries[glb_rel], glb_rel)
        dest_dir_rel = f"assets/studio_3d/animations/{asset_id}"
    else:  # arena_shell
        min_y = _extract_min_y(meta_data, meta_zip_path)
        if abs(min_y) > MIN_Y_TOLERANCE:
            raise BundleValidationError(
                f"{meta_zip_path}: arena_shell min_y must satisfy abs(min_y) <= {MIN_Y_TOLERANCE} (got {min_y!r})"
            )
        dest_dir_rel = f"assets/studio_3d/arenas/{asset_id}"

    planned: list[PlannedWrite] = []
    seen_dests: dict[str, str] = {}

    for rel_path, data in sorted(entries.items()):
        basename = posixpath.basename(rel_path)
        dest_rel = f"{dest_dir_rel}/{basename}"
        if dest_rel in seen_dests:
            raise BundleValidationError(
                f"{rel_path}: destination collision on '{dest_rel}' with '{seen_dests[dest_rel]}'"
            )
        seen_dests[dest_rel] = rel_path
        dest_abs = _ensure_within_root(project_root, project_root / dest_rel, rel_path)
        write_bytes = data
        if basename == "asset_meta.json":
            write_bytes = (json.dumps(meta_data, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
        planned.append(PlannedWrite(bundle_path, rel_path, dest_rel, dest_abs, write_bytes))

        ext_lower = posixpath.splitext(basename)[1].lower()
        if ext_lower in TEXTURE_3D_IMPORT_EXTS:
            import_dest_rel = f"{dest_rel}.import"
            if import_dest_rel in seen_dests:
                raise BundleValidationError(
                    f"{rel_path}: destination collision on '{import_dest_rel}' with '{seen_dests[import_dest_rel]}'"
                )
            seen_dests[import_dest_rel] = f"{rel_path}.import"
            import_dest_abs = _ensure_within_root(project_root, project_root / import_dest_rel, f"{rel_path}.import")
            import_bytes = _build_3d_texture_import_bytes(dest_rel, import_dest_abs)
            planned.append(
                PlannedWrite(
                    bundle_path,
                    f"{rel_path}.import",
                    import_dest_rel,
                    import_dest_abs,
                    import_bytes,
                )
            )
        elif ext_lower == ".glb" and asset_type in ("fighter", "animation_pack"):
            import_dest_rel = f"{dest_rel}.import"
            if import_dest_rel in seen_dests:
                raise BundleValidationError(
                    f"{rel_path}: destination collision on '{import_dest_rel}' with '{seen_dests[import_dest_rel]}'"
                )
            seen_dests[import_dest_rel] = f"{rel_path}.import"
            import_dest_abs = _ensure_within_root(project_root, project_root / import_dest_rel, f"{rel_path}.import")
            import_bytes = _build_3d_glb_import_bytes(dest_rel, asset_type, import_dest_abs)
            planned.append(
                PlannedWrite(
                    bundle_path,
                    f"{rel_path}.import",
                    import_dest_rel,
                    import_dest_abs,
                    import_bytes,
                )
            )

    manifest_dest_rel = f"{dest_dir_rel}/{MANIFEST_FILENAME}"
    if manifest_dest_rel in seen_dests:
        raise BundleValidationError(f"{MANIFEST_FILENAME}: destination collision on '{manifest_dest_rel}'")
    manifest_dest_abs = _ensure_within_root(project_root, project_root / manifest_dest_rel, MANIFEST_FILENAME)
    planned.append(
        PlannedWrite(
            bundle_path,
            MANIFEST_FILENAME,
            manifest_dest_rel,
            manifest_dest_abs,
            manifest_raw,
        )
    )

    return planned, catalog_updates, fighter_visual_approved


def _load_and_merge_weapons_catalog(project_root: Path, updates: dict[str, dict[str, Any]]) -> tuple[Path, bytes]:
    catalog_abs = _ensure_within_root(project_root, project_root / WEAPONS_CATALOG_REL, WEAPONS_CATALOG_REL)
    if catalog_abs.is_file():
        existing_raw = catalog_abs.read_bytes()
        catalog_obj = _parse_json_strict(existing_raw, WEAPONS_CATALOG_REL)
        if not isinstance(catalog_obj, dict):
            raise BundleValidationError(f"{WEAPONS_CATALOG_REL}: expected JSON object")
    else:
        catalog_obj = {"version": 1, "weapons": {}}

    weapons_map = catalog_obj.get("weapons")
    if weapons_map is None:
        weapons_map = {}
        catalog_obj["weapons"] = weapons_map
    elif not isinstance(weapons_map, dict):
        raise BundleValidationError(f"{WEAPONS_CATALOG_REL}: 'weapons' must be a JSON object")

    for weapon_id in sorted(updates):
        existing_entry = weapons_map.get(weapon_id)
        incoming = updates[weapon_id]
        if isinstance(existing_entry, dict):
            merged = dict(existing_entry)
            merged_phys = dict(existing_entry["physics"]) if isinstance(existing_entry.get("physics"), dict) else {}
            for k, v in incoming.items():
                if k == "physics" and isinstance(v, dict):
                    merged_phys.update(v)
                else:
                    merged[k] = v
            if merged_phys:
                merged["physics"] = merged_phys
            weapons_map[weapon_id] = merged
        else:
            weapons_map[weapon_id] = incoming

    serialized = (json.dumps(catalog_obj, indent=2) + "\n").encode("utf-8")
    return catalog_abs, serialized


def _check_zip_compression_ratio(label: str, uncompressed_bytes: int, compressed_bytes: int) -> None:
    if uncompressed_bytes < MIN_COMPRESSION_RATIO_CHECK_BYTES:
        return
    if compressed_bytes <= 0:
        raise BundleValidationError(
            f"{label}: suspicious compression ratio "
            f"({uncompressed_bytes} uncompressed bytes with {compressed_bytes} compressed bytes)"
        )
    ratio = uncompressed_bytes / compressed_bytes
    if ratio > MAX_BUNDLE_COMPRESSION_RATIO:
        raise BundleValidationError(
            f"{label}: compression ratio {ratio:.1f}x exceeds maximum {MAX_BUNDLE_COMPRESSION_RATIO}x"
        )


def _read_zip_entry_bounded(
    zf: zipfile.ZipFile,
    info: zipfile.ZipInfo,
    max_entry_bytes: int,
    remaining_total_bytes: int,
) -> bytes:
    label = f"zip:{info.filename}"
    if info.file_size > max_entry_bytes:
        raise BundleValidationError(
            f"{label}: uncompressed size {info.file_size} bytes exceeds per-entry limit of {max_entry_bytes} bytes"
        )
    if info.file_size > remaining_total_bytes:
        raise BundleValidationError(
            f"{label}: uncompressed size {info.file_size} bytes exceeds "
            f"remaining bundle size limit ({remaining_total_bytes} bytes remaining of "
            f"{MAX_BUNDLE_TOTAL_BYTES} bytes)"
        )
    _check_zip_compression_ratio(label, info.file_size, info.compress_size)

    buf = bytearray()
    bytes_read = 0
    with zf.open(info, "r") as stream:
        while True:
            chunk = stream.read(ZIP_READ_CHUNK_BYTES)
            if not chunk:
                break
            bytes_read += len(chunk)
            if bytes_read > max_entry_bytes:
                raise BundleValidationError(
                    f"{label}: decompressed stream exceeds per-entry limit of {max_entry_bytes} bytes"
                )
            if bytes_read > remaining_total_bytes:
                raise BundleValidationError(
                    f"{label}: decompressed stream exceeds cumulative bundle size limit of "
                    f"{MAX_BUNDLE_TOTAL_BYTES} bytes"
                )
            _check_zip_compression_ratio(label, bytes_read, info.compress_size)
            buf.extend(chunk)
    return bytes(buf)


def validate_bundle(bundle_path: Path, project_root: Path) -> ValidationResult:
    result = ValidationResult(bundle_path=bundle_path)

    if not bundle_path.is_file():
        result.errors.append(f"Bundle file not found: {bundle_path}")
        return result

    try:
        with zipfile.ZipFile(bundle_path, "r") as zf:
            infos = zf.infolist()
            if len(infos) > MAX_BUNDLE_ENTRIES:
                raise BundleValidationError(
                    f"zip archive exceeds maximum entry count ({len(infos)} > {MAX_BUNDLE_ENTRIES})"
                )

            file_entries: list[tuple[str, zipfile.ZipInfo]] = []
            seen_names: set[str] = set()
            declared_total_bytes = 0
            for info in infos:
                norm_name = _validate_safe_rel_path(info.filename, f"zip:{info.filename}")

                # Reject symlinks stored inside zip archives.
                file_mode = (info.external_attr >> 16) & 0o170000
                if file_mode == stat.S_IFLNK:
                    raise BundleValidationError(f"zip:{info.filename}: symlinks are forbidden")

                if info.is_dir() or info.filename.endswith("/"):
                    continue

                _check_forbidden_extension(norm_name, f"zip:{norm_name}", allow_glb=True)
                if norm_name in seen_names:
                    raise BundleValidationError(f"zip:{norm_name}: duplicate archive entry")

                if info.file_size > MAX_BUNDLE_ENTRY_BYTES:
                    raise BundleValidationError(
                        f"zip:{norm_name}: uncompressed size {info.file_size} bytes exceeds "
                        f"per-entry limit of {MAX_BUNDLE_ENTRY_BYTES} bytes"
                    )
                declared_total_bytes += info.file_size
                if declared_total_bytes > MAX_BUNDLE_TOTAL_BYTES:
                    raise BundleValidationError(
                        f"zip:{norm_name}: cumulative uncompressed size {declared_total_bytes} bytes "
                        f"exceeds bundle limit of {MAX_BUNDLE_TOTAL_BYTES} bytes"
                    )
                _check_zip_compression_ratio(f"zip:{norm_name}", info.file_size, info.compress_size)

                seen_names.add(norm_name)
                file_entries.append((norm_name, info))

            if MANIFEST_FILENAME not in seen_names:
                raise BundleValidationError(f"Missing required manifest '{MANIFEST_FILENAME}' at zip root")

            raw_entries: dict[str, bytes] = {}
            total_bytes_read = 0
            for norm_name, info in file_entries:
                remaining = MAX_BUNDLE_TOTAL_BYTES - total_bytes_read
                data = _read_zip_entry_bounded(
                    zf,
                    info,
                    max_entry_bytes=MAX_BUNDLE_ENTRY_BYTES,
                    remaining_total_bytes=remaining,
                )
                total_bytes_read += len(data)
                raw_entries[norm_name] = data
    except zipfile.BadZipFile as exc:
        result.errors.append(f"Invalid zip archive ({exc})")
        return result
    except BundleValidationError as exc:
        result.errors.append(str(exc))
        return result

    try:
        if MANIFEST_FILENAME not in raw_entries:
            raise BundleValidationError(f"Missing required manifest '{MANIFEST_FILENAME}' at zip root")

        manifest = _parse_json_strict(raw_entries[MANIFEST_FILENAME], MANIFEST_FILENAME)
        if not isinstance(manifest, dict):
            raise BundleValidationError(f"{MANIFEST_FILENAME}: expected JSON object")

        source_app = manifest.get("source_app")
        if source_app not in ALLOWED_SOURCE_APPS:
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: invalid 'source_app' {source_app!r} (allowed: {sorted(ALLOWED_SOURCE_APPS)})"
            )
        result.source_app = source_app

        if manifest.get("project") != PROJECT_NAME:
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: 'project' must be {PROJECT_NAME!r} (got {manifest.get('project')!r})"
            )

        target_engine = manifest.get("target_engine")
        if not isinstance(target_engine, str) or REQUIRED_ENGINE_SUBSTR not in target_engine:
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: 'target_engine' must contain {REQUIRED_ENGINE_SUBSTR!r} (got {target_engine!r})"
            )

        allow_glb = source_app == ASSET_FORGE_APP
        if not allow_glb:
            for entry_name in sorted(raw_entries):
                _check_forbidden_extension(entry_name, f"zip:{entry_name}", allow_glb=False)

        manifest_files, manifest_meta = _parse_manifest_files(manifest, allow_glb=allow_glb)
        payload_entries = {k: v for k, v in raw_entries.items() if k != MANIFEST_FILENAME}

        manifest_set = set(manifest_files)
        payload_set = set(payload_entries.keys())
        unlisted = sorted(payload_set - manifest_set)
        missing = sorted(manifest_set - payload_set)
        if unlisted:
            raise BundleValidationError(f"{MANIFEST_FILENAME}: archive files missing from manifest 'files': {unlisted}")
        if missing:
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: manifest 'files' entries missing from archive: {missing}"
            )

        if source_app == "SIAG-Visual-Physics-Studio":
            result.planned_writes = _validate_visual_bundle(bundle_path, project_root, manifest, payload_entries)
        elif source_app == "SIAG-Core-World-Architect":
            result.planned_writes = _validate_core_bundle(bundle_path, project_root, payload_entries)
        elif source_app == "SLIAG-Audio-Lab":
            result.planned_writes = _validate_audio_bundle(bundle_path, project_root, payload_entries, manifest_meta)
        elif source_app == "SIAG-Scene-Analyzer":
            result.planned_writes = _validate_scene_audit_bundle(
                bundle_path,
                project_root,
                manifest,
                raw_entries[MANIFEST_FILENAME],
                payload_entries,
            )
        elif source_app == ASSET_FORGE_APP:
            (
                result.planned_writes,
                result.catalog_updates,
                result.fighter_visual_approved,
            ) = _validate_3d_asset_bundle(
                bundle_path,
                project_root,
                manifest,
                raw_entries[MANIFEST_FILENAME],
                payload_entries,
            )
    except BundleValidationError as exc:
        result.errors.append(str(exc))

    return result


def _atomic_write_bytes(dest_path: Path, data: bytes) -> None:
    dest_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="wb",
            dir=dest_path.parent,
            prefix=".tmp_sla_import_",
            delete=False,
        ) as tmp_file:
            tmp_path = Path(tmp_file.name)
            tmp_file.write(data)
            tmp_file.flush()
            os.fsync(tmp_file.fileno())
        os.replace(tmp_path, dest_path)
    except Exception:
        if tmp_path is not None and tmp_path.exists():
            try:
                tmp_path.unlink()
            except OSError:
                pass
        raise


def _check_batch_collisions(results: list[ValidationResult]) -> list[str]:
    collisions: list[str] = []
    seen: dict[str, Path] = {}
    seen_weapons: dict[str, Path] = {}
    for res in results:
        for pw in res.planned_writes:
            if pw.dest_rel in seen:
                collisions.append(
                    f"Destination collision on '{pw.dest_rel}' between "
                    f"'{seen[pw.dest_rel].name}' and '{pw.source_bundle.name}'"
                )
            else:
                seen[pw.dest_rel] = pw.source_bundle
        for weapon_id in res.catalog_updates:
            if weapon_id in seen_weapons:
                collisions.append(
                    f"Weapon catalog collision on weapon_id '{weapon_id}' between "
                    f"'{seen_weapons[weapon_id].name}' and '{res.bundle_path.name}'"
                )
            else:
                seen_weapons[weapon_id] = res.bundle_path
    return collisions


def _make_synthetic_glb(payload: bytes = b"\x00\x00\x00\x00") -> bytes:
    total_len = 12 + len(payload)
    return struct.pack("<4sII", GLB_MAGIC, 2, total_len) + payload


def _make_1x1_png() -> bytes:
    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0)
    raw_scanline = b"\x00\x80\x80\xff\xff"
    idat = zlib.compress(raw_scanline)
    return PNG_SIGNATURE + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def _make_pbr_png(width: int, height: int) -> bytes:
    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    # Grayscale 8-bit solid PNG compressed incrementally for fast in-memory 2K/4K self-tests.
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0)
    scanline = b"\x00" + (b"\x80" * width)
    compressor = zlib.compressobj(level=1)
    idat_parts = [compressor.compress(scanline) for _ in range(height)]
    idat_parts.append(compressor.flush())
    idat = b"".join(idat_parts)
    return PNG_SIGNATURE + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def _make_pcm_wav(sample_rate: int = 44100, num_frames: int = 441) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(b"\x00\x00" * num_frames)
    return buf.getvalue()


def _write_zip(path: Path, entries: dict[str, bytes]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for name, data in entries.items():
            zf.writestr(name, data)


def _json_bytes(obj: Any) -> bytes:
    return json.dumps(obj, indent=2).encode("utf-8")


def run_self_test(project_root: Path) -> int:
    qa_parent = project_root / "tmp" / "studio_qa"
    test_dir = qa_parent / "self_test"
    all_ok = True
    checks: list[tuple[str, bool, str]] = []

    try:
        if test_dir.exists():
            shutil.rmtree(test_dir)
        test_dir.mkdir(parents=True, exist_ok=True)

        # --- 3 Valid Synthetic Bundles ---
        visual_zip = test_dir / "valid_visual.zip"
        _write_zip(
            visual_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Visual-Physics-Studio",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "normal_format": "OpenGL +Y",
                        "files": [
                            "spark_normal.png",
                            "spark_glow.gdshader",
                            "hitfeel_physics.json",
                        ],
                    }
                ),
                "spark_normal.png": _make_1x1_png(),
                "spark_glow.gdshader": b"shader_type spatial;\nvoid fragment() { ALBEDO = vec3(1.0); }\n",
                "hitfeel_physics.json": _json_bytes({"spawn_clear_radius": 2.5, "reset_sleeping": True}),
            },
        )

        core_zip = test_dir / "valid_core.zip"
        _write_zip(
            core_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Core-World-Architect",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "files": [
                            "moveset_balance.json",
                            "arena_layout_01.json",
                            "BALANCE_DELTA.md",
                        ],
                    }
                ),
                "moveset_balance.json": _json_bytes(
                    {
                        "fighters": [
                            {
                                "id": "kaelen",
                                "base_hp": 1000,
                                "moves": [
                                    {"id": "jab", "drill_type": "base"},
                                    {"id": "crush", "drill_tag": "guard_break"},
                                ],
                            }
                        ]
                    }
                ),
                "arena_layout_01.json": _json_bytes(
                    {
                        "kill_plane_y": -5.0,
                        "spawns": [{"x": 0.0, "y": 0.0, "z": 0.0}],
                        "props": [
                            {
                                "name": "barrel_01",
                                "body_type": "RigidBody3D",
                                "position": [3.0, 0.0, 0.0],
                            }
                        ],
                    }
                ),
                "BALANCE_DELTA.md": b"# Balance Delta\n- Self-test entry.\n",
            },
        )

        audio_zip = test_dir / "valid_audio.zip"
        _write_zip(
            audio_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SLIAG-Audio-Lab",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "files": [
                            "sfx/hit_heavy.wav",
                            "audio_mapping.json",
                        ],
                    }
                ),
                "sfx/hit_heavy.wav": _make_pcm_wav(44100, 441),
                "audio_mapping.json": _json_bytes(
                    {
                        "events": {
                            "hit_heavy": {
                                "file": "sfx/hit_heavy.wav",
                                "bus": "SFX",
                                "volume_db": -6.0,
                            }
                        }
                    }
                ),
            },
        )

        scene_audit_zip = test_dir / "valid_scene_audit.zip"
        _write_zip(
            scene_audit_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "generated_at": "2026-12-26T22:00:00.000Z",
                        "files": [
                            {
                                "path": "scene_audit_report.json",
                                "role": "machine-readable-audit",
                                "media_type": "application/json",
                            },
                            {
                                "path": "SCENE_FIX_BACKLOG.md",
                                "role": "human-and-prompt-architect-backlog",
                                "media_type": "text/markdown",
                            },
                            {
                                "path": MANIFEST_FILENAME,
                                "role": "bundle-manifest",
                                "media_type": "application/json",
                            },
                        ],
                    }
                ),
                "scene_audit_report.json": _json_bytes(
                    {
                        "schema_version": "1.0.0",
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "generated_at": "2026-12-26T22:00:00.000Z",
                        "summary": {
                            "total_captures_inspected": 1,
                            "total_actionable_findings": 1,
                            "confirmed_count": 1,
                            "uncertainty_count": 0,
                            "by_priority": {"Critico": 1, "Medio": 0, "Polish": 0},
                            "by_destination": {
                                "C:\\SLA_UI": 0,
                                "C:\\SLA_Arena_Lighting": 0,
                                "SIAG-3D-Asset-Forge": 1,
                            },
                            "by_category": {
                                "BUG_VISIVO": 1,
                                "INCOERENZA_STILE": 0,
                                "INCERTEZZA_DESIGN": 0,
                            },
                        },
                        "findings": [
                            {
                                "id": "f-001",
                                "triage_status": "confirmed",
                                "category": "BUG_VISIVO",
                                "priority": "Critico",
                                "confidence": 92,
                                "target_destination": "SIAG-3D-Asset-Forge",
                                "scene_path": "res://scenes/arenas/foundry_pit.tscn",
                                "affected_file": "res://assets/fighters/kairo.glb",
                                "build_version": "Alpha 0.7",
                                "resolution": "1920x1080",
                                "capture_category": "Arena",
                                "capture_filename": "foundry_pit_1080p.png",
                                "title": "Piedi leggermente affondati nel pavimento",
                                "description": "Offset verticale rilevato sul fighter P1.",
                                "visual_suggestion": "Verificare minY = 0 in SIAG-3D-Asset-Forge.",
                                "human_notes": "Confermato in self-test.",
                                "region_percent": {"x": 20, "y": 60, "width": 18, "height": 22},
                            }
                        ],
                    }
                ),
                "SCENE_FIX_BACKLOG.md": (
                    "# SCENE FIX BACKLOG — The Slaughter~out!?\n\n"
                    "- **[BUG_VISIVO] Piedi leggermente affondati** (CONFERMATO · Confidenza 92%)\n"
                ).encode(),
            },
        )

        scene_audit_log_zip = test_dir / "valid_scene_audit_with_log.zip"
        _write_zip(
            scene_audit_log_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "generated_at": "2026-12-27T15:00:00.000Z",
                        "files": [
                            {"path": "scene_audit_report.json", "media_type": "application/json"},
                            {"path": "SCENE_FIX_BACKLOG.md", "media_type": "text/markdown"},
                            {"path": "SCENE_AUDIT_LOG.md", "media_type": "text/markdown"},
                            {"path": MANIFEST_FILENAME, "media_type": "application/json"},
                        ],
                    }
                ),
                "scene_audit_report.json": _json_bytes(
                    {
                        "schema_version": "1.0.0",
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "findings": [
                            {
                                "id": "f-002",
                                "category": "INCOERENZA_STILE",
                                "priority": "Medio",
                                "confidence": 85,
                                "title": "HEX monitor leggermente spento",
                            }
                        ],
                    }
                ),
                "SCENE_FIX_BACKLOG.md": (
                    "# SCENE FIX BACKLOG\n\n"
                    "| Priorità | Scena | Problema | Target Modulo SIAG / C:\\SLA |\n"
                    "| --- | --- | --- | --- |\n"
                    "| P1 | `scene_hub_3d` | HEX monitor spento | `SIAG-Visual-Physics-Studio` |\n"
                ).encode(),
                "SCENE_AUDIT_LOG.md": (
                    "# SCENE AUDIT LOG — The Slaughter~out!?\n\n"
                    "## scene_hub_3d\n- Descrizione oggettiva: Hub bunker 3D.\n"
                ).encode(),
            },
        )

        # --- 3 Valid SIAG-3D-Asset-Forge Bundles (Alpha 0.6.3) ---
        forge_fighter_zip = test_dir / "valid_3d_fighter.zip"
        _write_zip(
            forge_fighter_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "kairo_v2",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": [
                            "kairo_v2.glb",
                            "kairo_albedo.png",
                            "kairo_normal_gl.png",
                            "kairo_orm.png",
                            "kairo_emissive_mask.png",
                            "asset_meta.json",
                        ],
                    }
                ),
                "kairo_v2.glb": _make_synthetic_glb(),
                "kairo_albedo.png": _make_1x1_png(),
                "kairo_normal_gl.png": _make_1x1_png(),
                "kairo_orm.png": _make_1x1_png(),
                "kairo_emissive_mask.png": _make_1x1_png(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "kairo_v2",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "sockets": [{"name": s} for s in REQUIRED_3D_SOCKETS],
                    }
                ),
            },
        )

        forge_weapon_zip = test_dir / "valid_3d_weapon.zip"
        _write_zip(
            forge_weapon_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "iron_katana",
                        "asset_type": "weapon",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": [
                            "iron_katana.glb",
                            "albedo.png",
                            "normal_gl.png",
                            "orm.png",
                            "asset_meta.json",
                            "weapon_spec.json",
                        ],
                    }
                ),
                "iron_katana.glb": _make_synthetic_glb(),
                "albedo.png": _make_1x1_png(),
                "normal_gl.png": _make_1x1_png(),
                "orm.png": _make_1x1_png(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "iron_katana",
                        "asset_type": "weapon",
                        "grip_origin": [0.0, 0.0, 0.0],
                        "markers": ["VFX_Base", {"name": "VFX_Tip"}],
                    }
                ),
                "weapon_spec.json": _json_bytes(
                    {
                        "weapon_id": "iron_katana",
                        "display_name": "Iron Katana",
                        "owner_fighter_id": "kairo_v2",
                        "grip_socket": "Socket_Hand_R",
                        "holster_socket": "Socket_Back",
                        "draw_mode": "draw_on_attack",
                        "impact_class": "blade",
                        "hitbox_extents": [0.06, 0.08, 1.05],
                        "physics": {
                            "mass_kg": 1.4,
                            "friction": 0.6,
                            "bounce": 0.15,
                            "linear_damp": 0.2,
                            "angular_damp": 0.3,
                            "disarm_impulse": 6.5,
                        },
                    }
                ),
            },
        )

        forge_prop_zip = test_dir / "valid_3d_arena_prop.zip"
        _write_zip(
            forge_prop_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "oil_barrel_01",
                        "asset_type": "arena_prop",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": [
                            "oil_barrel_01.glb",
                            "oil_barrel_albedo.png",
                            "asset_meta.json",
                        ],
                    }
                ),
                "oil_barrel_01.glb": _make_synthetic_glb(),
                "oil_barrel_albedo.png": _make_1x1_png(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "oil_barrel_01",
                        "asset_type": "arena_prop",
                        "bounds_meters": {"min": [-0.3, 0.0, -0.3], "max": [0.3, 1.0, 0.3]},
                        "spawn_clear_radius_m": 2.6,
                    }
                ),
            },
        )

        png_2048 = _make_pbr_png(2048, 2048)
        png_4096 = _make_pbr_png(4096, 4096)
        png_512 = _make_pbr_png(512, 512)
        png_2048x1024 = _make_pbr_png(2048, 1024)

        forge_fighter_2026_zip = test_dir / "valid_3d_fighter_2026_2k.zip"
        _write_zip(
            forge_fighter_2026_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "nastysean_2k",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "pbr_standard": PBR_STANDARD_2026_2K,
                        "texture_resolution": 2048,
                        "files": [
                            "nastysean_2k.glb",
                            "nastysean_2k_albedo.png",
                            "nastysean_2k_normal_gl.png",
                            "nastysean_2k_orm.png",
                            "asset_meta.json",
                        ],
                    }
                ),
                "nastysean_2k.glb": _make_synthetic_glb(),
                "nastysean_2k_albedo.png": png_2048,
                "nastysean_2k_normal_gl.png": png_2048,
                "nastysean_2k_orm.png": png_2048,
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "nastysean_2k",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "pbr_standard": PBR_STANDARD_2026_2K,
                        "texture_resolution": 2048,
                        "triangle_count": 15000,
                        "skin_count": 1,
                        "skinned_mesh_count": 1,
                        "sockets": [{"name": s} for s in REQUIRED_3D_SOCKETS],
                    }
                ),
            },
        )

        forge_weapon_2026_zip = test_dir / "valid_3d_weapon_2026_4k.zip"
        _write_zip(
            forge_weapon_2026_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "chainsaw_2k",
                        "asset_type": "weapon",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "pbr_standard": PBR_STANDARD_2026_2K,
                        "texture_resolution": 4096,
                        "files": [
                            "chainsaw_2k.glb",
                            "chainsaw_2k_albedo.png",
                            "chainsaw_2k_normal_gl.png",
                            "chainsaw_2k_orm.png",
                            "asset_meta.json",
                            "weapon_spec.json",
                        ],
                    }
                ),
                "chainsaw_2k.glb": _make_synthetic_glb(),
                "chainsaw_2k_albedo.png": png_4096,
                "chainsaw_2k_normal_gl.png": png_4096,
                "chainsaw_2k_orm.png": png_4096,
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "chainsaw_2k",
                        "asset_type": "weapon",
                        "grip_origin": [0.0, 0.0, 0.0],
                        "pbr_standard": PBR_STANDARD_2026_2K,
                        "texture_resolution": 4096,
                        "triangle_count": 4000,
                        "markers": ["VFX_Base", "VFX_Tip"],
                    }
                ),
                "weapon_spec.json": _json_bytes(
                    {
                        "weapon_id": "chainsaw_2k",
                        "display_name": "Chainsaw 2K",
                        "owner_fighter_id": "sonny_sawjer",
                        "grip_socket": "Socket_Hand_R",
                        "holster_socket": "Socket_Back",
                        "draw_mode": "always_held",
                        "impact_class": "heavy",
                        "reach_meters": 1.12,
                        "hitbox_extents": [0.22, 0.24, 1.15],
                        "physics": {
                            "mass_kg": 4.2,
                            "friction": 0.65,
                            "bounce": 0.18,
                            "linear_damp": 0.2,
                            "angular_damp": 0.3,
                            "disarm_impulse": 6.0,
                        },
                    }
                ),
            },
        )

        forge_fighter_approved_false_zip = test_dir / "valid_3d_fighter_visual_approved_false.zip"
        _write_zip(
            forge_fighter_approved_false_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "kairo_unapproved",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["kairo_unapproved.glb", "asset_meta.json"],
                    }
                ),
                "kairo_unapproved.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "kairo_unapproved",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "visual_approved": False,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        forge_material_kit_zip = test_dir / "valid_3d_arena_material_kit.zip"
        _write_zip(
            forge_material_kit_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "parcheggio_slug_concrete",
                        "asset_category": "arena_material_kit",
                        "arena_id": "parcheggio_slug",
                        "normal_format": "OpenGL +Y",
                        "files": [
                            "concrete_albedo.png",
                            "concrete_normal_gl.png",
                            "concrete_orm.png",
                            "asset_meta.json",
                        ],
                    }
                ),
                "concrete_albedo.png": _make_1x1_png(),
                "concrete_normal_gl.png": _make_1x1_png(),
                "concrete_orm.png": _make_1x1_png(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "parcheggio_slug_concrete",
                        "asset_category": "arena_material_kit",
                        "arena_id": "parcheggio_slug",
                        "normal_format": "OpenGL +Y",
                    }
                ),
            },
        )

        forge_fighter_free_bridge_zip = test_dir / "valid_3d_fighter_approved_free_bridge.zip"
        _write_zip(
            forge_fighter_free_bridge_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "kairo_free_bridge",
                        "asset_category": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["kairo_free_bridge.glb", "asset_meta.json"],
                    }
                ),
                "kairo_free_bridge.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "kairo_free_bridge",
                        "asset_category": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "visual_approved": True,
                        "source_pipeline": "free_bridge",
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        forge_fighter_cloud_api_zip = test_dir / "valid_3d_fighter_approved_cloud_api.zip"
        _write_zip(
            forge_fighter_cloud_api_zip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "kairo_cloud_api",
                        "asset_category": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["kairo_cloud_api.glb", "asset_meta.json"],
                    }
                ),
                "kairo_cloud_api.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "kairo_cloud_api",
                        "asset_category": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "visual_approved": True,
                        "source_pipeline": "cloud_api",
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        valid_cases = [
            ("valid_visual", visual_zip),
            ("valid_core", core_zip),
            ("valid_audio", audio_zip),
            ("valid_scene_audit", scene_audit_zip),
            ("valid_scene_audit_with_log", scene_audit_log_zip),
            ("valid_3d_fighter", forge_fighter_zip),
            ("valid_3d_fighter_visual_approved_false", forge_fighter_approved_false_zip),
            ("valid_3d_fighter_approved_free_bridge", forge_fighter_free_bridge_zip),
            ("valid_3d_fighter_approved_cloud_api", forge_fighter_cloud_api_zip),
            ("valid_3d_weapon", forge_weapon_zip),
            ("valid_3d_arena_prop", forge_prop_zip),
            ("valid_3d_arena_material_kit", forge_material_kit_zip),
            ("valid_3d_fighter_2026_2k", forge_fighter_2026_zip),
            ("valid_3d_weapon_2026_4k", forge_weapon_2026_zip),
        ]
        for label, zpath in valid_cases:
            res = validate_bundle(zpath, project_root)
            passed = res.ok and len(res.planned_writes) > 0
            if passed and label in ("valid_scene_audit", "valid_scene_audit_with_log"):
                audit_dests = [pw.dest_rel for pw in res.planned_writes]
                expected_names = {
                    "scene_audit_report.json",
                    "SCENE_FIX_BACKLOG.md",
                    MANIFEST_FILENAME,
                }
                if label == "valid_scene_audit_with_log":
                    expected_names.add("SCENE_AUDIT_LOG.md")
                isolated = (
                    len(res.planned_writes) == len(expected_names)
                    and {posixpath.basename(d) for d in audit_dests} == expected_names
                    and all(d.startswith(f"{AUDIT_OUTPUT_ROOT_REL}/") for d in audit_dests)
                    and not any(d.startswith(p) for d in audit_dests for p in AUDIT_PROTECTED_PREFIXES)
                )
                if not isolated:
                    passed = False
                    detail = f"ISOLATION VIOLATION: {audit_dests}"
                else:
                    # Verifica anche --apply su root isolata sotto tmp/studio_qa
                    mock_root = test_dir / f"mock_{label}_project"
                    mock_root.mkdir(parents=True, exist_ok=True)
                    rc = main(
                        [
                            "--bundle",
                            str(zpath),
                            "--apply",
                            "--project-root",
                            str(mock_root),
                        ]
                    )
                    written = sorted(
                        str(p.relative_to(mock_root)).replace("\\", "/") for p in mock_root.rglob("*") if p.is_file()
                    )
                    touched_protected = any((mock_root / p.rstrip("/")).exists() for p in AUDIT_PROTECTED_PREFIXES)
                    apply_ok = (
                        rc == 0
                        and len(written) == len(expected_names)
                        and all(w.startswith(f"{AUDIT_OUTPUT_ROOT_REL}/") for w in written)
                        and not touched_protected
                    )
                    passed = apply_ok
                    detail = (
                        f"apply OK ({len(written)} files isolated under {AUDIT_OUTPUT_ROOT_REL}/)"
                        if apply_ok
                        else f"APPLY CHECK FAILED (rc={rc}, written={written}, protected={touched_protected})"
                    )
            elif passed and label == "valid_3d_fighter":
                mock_root = test_dir / "mock_3d_fighter_project"
                mock_root.mkdir(parents=True, exist_ok=True)
                expected_dir = "assets/studio_3d/fighters/kairo_v2"
                # Pre-seed an uncompressed .import file to verify update-in-place preserves uid and switches to BC7
                pre_import = mock_root / f"{expected_dir}/kairo_albedo.png.import"
                pre_import.parent.mkdir(parents=True, exist_ok=True)
                pre_import.write_text(
                    '[remap]\n\nimporter="texture"\nuid="uid://test_keep_uid"\n\n[params]\n\ncompress/mode=0\ncompress/normal_map=0\nmipmaps/generate=false\ndetect_3d/compress_to=1\n',
                    encoding="utf-8",
                )
                rc = main(
                    [
                        "--bundle",
                        str(forge_fighter_zip),
                        "--apply",
                        "--project-root",
                        str(mock_root),
                    ]
                )
                written = sorted(
                    str(p.relative_to(mock_root)).replace("\\", "/") for p in mock_root.rglob("*") if p.is_file()
                )
                expected_files = sorted(
                    [
                        f"{expected_dir}/asset_meta.json",
                        f"{expected_dir}/kairo_albedo.png",
                        f"{expected_dir}/kairo_albedo.png.import",
                        f"{expected_dir}/kairo_emissive_mask.png",
                        f"{expected_dir}/kairo_emissive_mask.png.import",
                        f"{expected_dir}/kairo_normal_gl.png",
                        f"{expected_dir}/kairo_normal_gl.png.import",
                        f"{expected_dir}/kairo_orm.png",
                        f"{expected_dir}/kairo_orm.png.import",
                        f"{expected_dir}/kairo_v2.glb",
                        f"{expected_dir}/kairo_v2.glb.import",
                        f"{expected_dir}/{MANIFEST_FILENAME}",
                    ]
                )
                albedo_imp = (mock_root / f"{expected_dir}/kairo_albedo.png.import").read_text(encoding="utf-8")
                normal_imp = (mock_root / f"{expected_dir}/kairo_normal_gl.png.import").read_text(encoding="utf-8")
                orm_imp = (mock_root / f"{expected_dir}/kairo_orm.png.import").read_text(encoding="utf-8")
                emissive_imp = (mock_root / f"{expected_dir}/kairo_emissive_mask.png.import").read_text(
                    encoding="utf-8"
                )
                glb_imp = (mock_root / f"{expected_dir}/kairo_v2.glb.import").read_text(encoding="utf-8")
                imports_ok = (
                    'uid="uid://test_keep_uid"' in albedo_imp
                    and "compress/mode=2" in albedo_imp
                    and "compress/normal_map=0" in albedo_imp
                    and "mipmaps/generate=true" in albedo_imp
                    and "detect_3d/compress_to=0" in albedo_imp
                    and "compress/mode=2" in normal_imp
                    and "compress/normal_map=1" in normal_imp
                    and "mipmaps/generate=true" in normal_imp
                    and "detect_3d/compress_to=0" in normal_imp
                    and "compress/mode=2" in orm_imp
                    and "compress/normal_map=0" in orm_imp
                    and "mipmaps/generate=true" in orm_imp
                    and "compress/mode=2" in emissive_imp
                    and "compress/normal_map=0" in emissive_imp
                    and "mipmaps/generate=true" in emissive_imp
                    and "retarget/bone_map" in glb_imp
                    and SHARED_HUMANOID_BONE_MAP_RES in glb_imp
                )
                apply_ok = (
                    rc == 0
                    and written == expected_files
                    and imports_ok
                    and res.fighter_visual_approved.get("kairo_v2") is False
                )
                passed = apply_ok
                detail = (
                    f"apply OK ({len(written)} files -> {expected_dir}/, BC7 .import defaults verified, visual_approved default=False)"
                    if apply_ok
                    else f"APPLY CHECK FAILED (rc={rc}, written={written}, imports_ok={imports_ok}, approved={res.fighter_visual_approved})"
                )
            elif passed and label == "valid_3d_fighter_visual_approved_false":
                passed = res.fighter_visual_approved.get("kairo_unapproved") is False
                detail = (
                    "dry-run OK (visual_approved=False accepted)"
                    if passed
                    else f"EXPECTED visual_approved=False, got {res.fighter_visual_approved}"
                )
            elif passed and label in (
                "valid_3d_fighter_approved_free_bridge",
                "valid_3d_fighter_approved_cloud_api",
            ):
                fid = "kairo_free_bridge" if label == "valid_3d_fighter_approved_free_bridge" else "kairo_cloud_api"
                pipe = "free_bridge" if fid == "kairo_free_bridge" else "cloud_api"
                passed = res.fighter_visual_approved.get(fid) is True
                detail = (
                    f"dry-run OK (visual_approved=True, source_pipeline={pipe})"
                    if passed
                    else f"EXPECTED visual_approved=True, got {res.fighter_visual_approved}"
                )
            elif passed and label == "valid_3d_arena_material_kit":
                mock_root = test_dir / "mock_3d_material_kit_project"
                mock_root.mkdir(parents=True, exist_ok=True)
                rc = main(
                    [
                        "--bundle",
                        str(forge_material_kit_zip),
                        "--apply",
                        "--project-root",
                        str(mock_root),
                    ]
                )
                expected_dir = "assets/studio_3d/arenas/parcheggio_slug/materials"
                written = sorted(
                    str(p.relative_to(mock_root)).replace("\\", "/") for p in mock_root.rglob("*") if p.is_file()
                )
                expected_files = sorted(
                    [
                        f"{expected_dir}/asset_meta.json",
                        f"{expected_dir}/concrete_albedo.png",
                        f"{expected_dir}/concrete_albedo.png.import",
                        f"{expected_dir}/concrete_normal_gl.png",
                        f"{expected_dir}/concrete_normal_gl.png.import",
                        f"{expected_dir}/concrete_orm.png",
                        f"{expected_dir}/concrete_orm.png.import",
                        f"{expected_dir}/{MANIFEST_FILENAME}",
                    ]
                )
                mk_norm_imp = (mock_root / f"{expected_dir}/concrete_normal_gl.png.import").read_text(encoding="utf-8")
                apply_ok = (
                    rc == 0
                    and written == expected_files
                    and "compress/mode=2" in mk_norm_imp
                    and "compress/normal_map=1" in mk_norm_imp
                    and "mipmaps/generate=true" in mk_norm_imp
                )
                passed = apply_ok
                detail = (
                    f"apply OK ({len(written)} files -> {expected_dir}/)"
                    if apply_ok
                    else f"APPLY CHECK FAILED (rc={rc}, written={written})"
                )
            elif passed and label == "valid_3d_weapon":
                mock_root = test_dir / "mock_3d_weapon_project"
                mock_root.mkdir(parents=True, exist_ok=True)
                rc = main(
                    [
                        "--bundle",
                        str(forge_weapon_zip),
                        "--apply",
                        "--project-root",
                        str(mock_root),
                    ]
                )
                expected_dir = "assets/studio_3d/weapons/iron_katana"
                catalog_file = mock_root / WEAPONS_CATALOG_REL
                catalog_ok = False
                if catalog_file.is_file():
                    cat = json.loads(catalog_file.read_text(encoding="utf-8"))
                    w_entry = cat.get("weapons", {}).get("iron_katana")
                    catalog_ok = (
                        isinstance(w_entry, dict)
                        and w_entry.get("weapon_id") == "iron_katana"
                        and w_entry.get("owner_fighter_id") == "kairo_v2"
                        and w_entry.get("glb_path") == f"res://{expected_dir}/iron_katana.glb"
                    )
                written = sorted(
                    str(p.relative_to(mock_root)).replace("\\", "/") for p in mock_root.rglob("*") if p.is_file()
                )
                expected_files = sorted(
                    [
                        f"{expected_dir}/albedo.png",
                        f"{expected_dir}/albedo.png.import",
                        f"{expected_dir}/asset_meta.json",
                        f"{expected_dir}/iron_katana.glb",
                        f"{expected_dir}/normal_gl.png",
                        f"{expected_dir}/normal_gl.png.import",
                        f"{expected_dir}/orm.png",
                        f"{expected_dir}/orm.png.import",
                        f"{expected_dir}/{MANIFEST_FILENAME}",
                        f"{expected_dir}/weapon_spec.json",
                        WEAPONS_CATALOG_REL,
                    ]
                )
                w_norm_imp = (mock_root / f"{expected_dir}/normal_gl.png.import").read_text(encoding="utf-8")
                apply_ok = (
                    rc == 0
                    and catalog_ok
                    and written == expected_files
                    and "compress/mode=2" in w_norm_imp
                    and "compress/normal_map=1" in w_norm_imp
                    and "mipmaps/generate=true" in w_norm_imp
                )
                passed = apply_ok
                detail = (
                    f"apply OK ({len(written) - 1} files -> {expected_dir}/ + {WEAPONS_CATALOG_REL})"
                    if apply_ok
                    else f"APPLY CHECK FAILED (rc={rc}, catalog_ok={catalog_ok}, written={written})"
                )
            elif passed and label == "valid_3d_arena_prop":
                mock_root = test_dir / "mock_3d_prop_project"
                mock_root.mkdir(parents=True, exist_ok=True)
                rc = main(
                    [
                        "--bundle",
                        str(forge_prop_zip),
                        "--apply",
                        "--project-root",
                        str(mock_root),
                    ]
                )
                expected_dir = "assets/studio_3d/props/oil_barrel_01"
                written = sorted(
                    str(p.relative_to(mock_root)).replace("\\", "/") for p in mock_root.rglob("*") if p.is_file()
                )
                expected_files = sorted(
                    [
                        f"{expected_dir}/asset_meta.json",
                        f"{expected_dir}/oil_barrel_01.glb",
                        f"{expected_dir}/oil_barrel_albedo.png",
                        f"{expected_dir}/oil_barrel_albedo.png.import",
                        f"{expected_dir}/{MANIFEST_FILENAME}",
                    ]
                )
                prop_imp = (mock_root / f"{expected_dir}/oil_barrel_albedo.png.import").read_text(encoding="utf-8")
                apply_ok = (
                    rc == 0
                    and written == expected_files
                    and "compress/mode=2" in prop_imp
                    and "compress/normal_map=0" in prop_imp
                    and "mipmaps/generate=true" in prop_imp
                )
                passed = apply_ok
                detail = (
                    f"apply OK ({len(written)} files -> {expected_dir}/)"
                    if apply_ok
                    else f"APPLY CHECK FAILED (rc={rc}, written={written})"
                )
            elif passed and label == "valid_3d_weapon_2026_4k":
                mock_root = test_dir / "mock_3d_weapon_2026_project"
                mock_root.mkdir(parents=True, exist_ok=True)
                rc = main(
                    [
                        "--bundle",
                        str(forge_weapon_2026_zip),
                        "--apply",
                        "--project-root",
                        str(mock_root),
                    ]
                )
                expected_dir = "assets/studio_3d/weapons/chainsaw_2k"
                catalog_file = mock_root / WEAPONS_CATALOG_REL
                catalog_ok = False
                if catalog_file.is_file():
                    cat = json.loads(catalog_file.read_text(encoding="utf-8"))
                    w_entry = cat.get("weapons", {}).get("chainsaw_2k")
                    phys = w_entry.get("physics", {}) if isinstance(w_entry, dict) else {}
                    catalog_ok = (
                        isinstance(w_entry, dict)
                        and w_entry.get("reach_m") == 1.12
                        and phys.get("mass") == 4.2
                        and phys.get("collider_size") == [0.22, 0.24, 1.15]
                        and w_entry.get("glb_path") == f"res://{expected_dir}/chainsaw_2k.glb"
                        and w_entry.get("weapon_spec_path") == f"res://{expected_dir}/weapon_spec.json"
                        and w_entry.get("meta_path") == f"res://{expected_dir}/asset_meta.json"
                        and w_entry.get("spec_path") == f"res://{expected_dir}/weapon_spec.json"
                    )
                passed = rc == 0 and catalog_ok
                detail = (
                    f"apply OK (4096x4096 PBR, 4000 tris, catalog synced -> {WEAPONS_CATALOG_REL})"
                    if passed
                    else f"APPLY CHECK FAILED (rc={rc}, catalog_ok={catalog_ok})"
                )
            else:
                detail = f"dry-run OK ({len(res.planned_writes)} files)" if passed else "; ".join(res.errors)
            checks.append((label, passed, detail))
            if not passed:
                all_ok = False

        # --- 6 Hostile Bundles ---
        hostile_glb = test_dir / "hostile_glb.zip"
        _write_zip(
            hostile_glb,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Visual-Physics-Studio",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["illegal.glb"],
                    }
                ),
                "illegal.glb": b"glTF",
            },
        )

        hostile_nan = test_dir / "hostile_nan.zip"
        _write_zip(
            hostile_nan,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Visual-Physics-Studio",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["hitfeel_physics.json"],
                    }
                ),
                "hitfeel_physics.json": b'{"spawn_clear_radius": NaN, "reset_sleeping": true}',
            },
        )

        hostile_spawn_dist = test_dir / "hostile_spawn_dist.zip"
        _write_zip(
            hostile_spawn_dist,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Core-World-Architect",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["arena_layout_01.json"],
                    }
                ),
                "arena_layout_01.json": _json_bytes(
                    {
                        "kill_plane_y": -4.0,
                        "spawns": [[0.0, 0.0, 0.0]],
                        "props": [
                            {
                                "name": "crate_too_close",
                                "body_type": "RigidBody3D",
                                "x": 1.0,
                                "y": 0.0,
                                "z": 1.0,
                            }
                        ],
                    }
                ),
            },
        )

        hostile_zipslip = test_dir / "hostile_zipslip.zip"
        _write_zip(
            hostile_zipslip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Core-World-Architect",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["../escape.json"],
                    }
                ),
                "../escape.json": b"{}",
            },
        )

        hostile_shader = test_dir / "hostile_shader.zip"
        _write_zip(
            hostile_shader,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Visual-Physics-Studio",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["broken.gdshader"],
                    }
                ),
                "broken.gdshader": b"void fragment() { ALBEDO = vec3(1.0); }\n",
            },
        )

        hostile_bus = test_dir / "hostile_bus.zip"
        _write_zip(
            hostile_bus,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SLIAG-Audio-Lab",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["sfx/click.wav", "audio_mapping.json"],
                    }
                ),
                "sfx/click.wav": _make_pcm_wav(44100, 441),
                "audio_mapping.json": _json_bytes(
                    {
                        "events": {
                            "click": {
                                "file": "sfx/click.wav",
                                "bus": "InvalidBus",
                                "volume_db": -3.0,
                            }
                        }
                    }
                ),
            },
        )

        hostile_audio_smuggle = test_dir / "hostile_audio_smuggle.zip"
        _write_zip(
            hostile_audio_smuggle,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SLIAG-Audio-Lab",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["sfx/click.wav", "audio_mapping.json"],
                    }
                ),
                "sfx/click.wav": _make_pcm_wav(44100, 441),
                "audio_mapping.json": _json_bytes(
                    {
                        "events": {
                            "ui_confirm": {
                                "file": "sfx/click.wav",
                                "resource_path": "user://marker_outside_res.tres",
                                "bus": "UI",
                                "volume_db": -6.0,
                            }
                        }
                    }
                ),
            },
        )

        hostile_audio_conflict = test_dir / "hostile_audio_conflict.zip"
        _write_zip(
            hostile_audio_conflict,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SLIAG-Audio-Lab",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["sfx/click.wav", "ui/other.wav", "audio_mapping.json"],
                    }
                ),
                "sfx/click.wav": _make_pcm_wav(44100, 441),
                "ui/other.wav": _make_pcm_wav(44100, 441),
                "audio_mapping.json": _json_bytes(
                    {
                        "events": {
                            "ui_confirm": {
                                "file": "sfx/click.wav",
                                "resource_path": "res://assets/audio/ui/other.wav",
                                "bus": "UI",
                                "volume_db": -6.0,
                            }
                        }
                    }
                ),
            },
        )

        hostile_audio_traversal = test_dir / "hostile_audio_traversal.zip"
        _write_zip(
            hostile_audio_traversal,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SLIAG-Audio-Lab",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["sfx/click.wav", "audio_mapping.json"],
                    }
                ),
                "sfx/click.wav": _make_pcm_wav(44100, 441),
                "audio_mapping.json": _json_bytes(
                    {
                        "events": {
                            "ui_confirm": {
                                "resource_path": "res://assets/audio/../data/click.wav",
                                "bus": "UI",
                                "volume_db": -6.0,
                            }
                        }
                    }
                ),
            },
        )

        hostile_audio_tres = test_dir / "hostile_audio_tres.zip"
        _write_zip(
            hostile_audio_tres,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SLIAG-Audio-Lab",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["sfx/click.wav", "audio_mapping.json"],
                    }
                ),
                "sfx/click.wav": _make_pcm_wav(44100, 441),
                "audio_mapping.json": _json_bytes(
                    {
                        "events": {
                            "ui_confirm": {
                                "resource_path": "res://assets/audio/sfx/evil.tres",
                                "bus": "UI",
                                "volume_db": -6.0,
                            }
                        }
                    }
                ),
            },
        )

        hostile_audio_tscn = test_dir / "hostile_audio_tscn.zip"
        _write_zip(
            hostile_audio_tscn,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SLIAG-Audio-Lab",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "files": ["sfx/click.wav", "audio_mapping.json"],
                    }
                ),
                "sfx/click.wav": _make_pcm_wav(44100, 441),
                "audio_mapping.json": _json_bytes(
                    {
                        "events": {
                            "ui_confirm": {
                                "resource_path": "res://assets/audio/sfx/evil.tscn",
                                "bus": "UI",
                                "volume_db": -6.0,
                            }
                        }
                    }
                ),
            },
        )

        hostile_scene_gd = test_dir / "hostile_scene_gd.zip"
        _write_zip(
            hostile_scene_gd,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "files": [
                            "scene_audit_report.json",
                            "SCENE_FIX_BACKLOG.md",
                            "inject.gd",
                        ],
                    }
                ),
                "scene_audit_report.json": _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "findings": [],
                    }
                ),
                "SCENE_FIX_BACKLOG.md": b"# Backlog\n- ok\n",
                "inject.gd": b"extends Node\n",
            },
        )

        hostile_scene_glb = test_dir / "hostile_scene_glb.zip"
        _write_zip(
            hostile_scene_glb,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "files": [
                            "scene_audit_report.json",
                            "SCENE_FIX_BACKLOG.md",
                            "smuggled.glb",
                        ],
                    }
                ),
                "scene_audit_report.json": _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "findings": [],
                    }
                ),
                "SCENE_FIX_BACKLOG.md": b"# Backlog\n- ok\n",
                "smuggled.glb": b"glTF",
            },
        )

        hostile_scene_nan = test_dir / "hostile_scene_nan.zip"
        _write_zip(
            hostile_scene_nan,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "files": [
                            "scene_audit_report.json",
                            "SCENE_FIX_BACKLOG.md",
                        ],
                    }
                ),
                "scene_audit_report.json": (
                    b'{"source_app":"SIAG-Scene-Analyzer",'
                    b'"scope":"read-only-visual-audit",'
                    b'"findings":[{"category":"BUG_VISIVO","confidence":NaN}]}'
                ),
                "SCENE_FIX_BACKLOG.md": b"# Backlog\n- nan test\n",
            },
        )

        hostile_scene_category = test_dir / "hostile_scene_category.zip"
        _write_zip(
            hostile_scene_category,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "files": [
                            "scene_audit_report.json",
                            "SCENE_FIX_BACKLOG.md",
                        ],
                    }
                ),
                "scene_audit_report.json": _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "findings": [{"category": "NON_AMMESSA", "confidence": 50}],
                    }
                ),
                "SCENE_FIX_BACKLOG.md": b"# Backlog\n- category test\n",
            },
        )

        hostile_scene_empty_audit_log = test_dir / "hostile_scene_empty_audit_log.zip"
        _write_zip(
            hostile_scene_empty_audit_log,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "files": [
                            "scene_audit_report.json",
                            "SCENE_FIX_BACKLOG.md",
                            "SCENE_AUDIT_LOG.md",
                        ],
                    }
                ),
                "scene_audit_report.json": _json_bytes(
                    {
                        "source_app": "SIAG-Scene-Analyzer",
                        "scope": READ_ONLY_AUDIT_SCOPE,
                        "findings": [],
                    }
                ),
                "SCENE_FIX_BACKLOG.md": b"# Backlog\n- ok\n",
                "SCENE_AUDIT_LOG.md": b"   \n",
            },
        )

        hostile_3d_missing_socket = test_dir / "hostile_3d_fighter_missing_socket.zip"
        _write_zip(
            hostile_3d_missing_socket,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "kairo_bad",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["kairo_bad.glb", "asset_meta.json"],
                    }
                ),
                "kairo_bad.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "kairo_bad",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "sockets": [s for s in REQUIRED_3D_SOCKETS if s != "Socket_Hip_L"],
                    }
                ),
            },
        )

        hostile_3d_missing_vfx_tip = test_dir / "hostile_3d_weapon_missing_vfx_tip.zip"
        _write_zip(
            hostile_3d_missing_vfx_tip,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "bad_blade",
                        "asset_type": "weapon",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["bad_blade.glb", "asset_meta.json", "weapon_spec.json"],
                    }
                ),
                "bad_blade.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "bad_blade",
                        "asset_type": "weapon",
                        "grip_origin": [0, 0, 0],
                        "markers": ["VFX_Base"],
                    }
                ),
                "weapon_spec.json": _json_bytes(
                    {
                        "weapon_id": "bad_blade",
                        "display_name": "Bad Blade",
                        "owner_fighter_id": "kairo_v2",
                        "grip_socket": "Socket_Hand_R",
                        "holster_socket": "Socket_Hip_R",
                        "draw_mode": "always_held",
                        "impact_class": "blade",
                        "hitbox_extents": [0.05, 0.05, 0.9],
                        "mass_kg": 1.0,
                        "friction": 0.5,
                        "bounce": 0.1,
                        "linear_damp": 0.1,
                        "angular_damp": 0.1,
                        "disarm_impulse": 5.0,
                    }
                ),
            },
        )

        hostile_3d_weapon_nan = test_dir / "hostile_3d_weapon_spec_nan.zip"
        _write_zip(
            hostile_3d_weapon_nan,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "nan_blade",
                        "asset_type": "weapon",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["nan_blade.glb", "asset_meta.json", "weapon_spec.json"],
                    }
                ),
                "nan_blade.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "nan_blade",
                        "asset_type": "weapon",
                        "grip_origin": [0, 0, 0],
                        "markers": ["VFX_Base", "VFX_Tip"],
                    }
                ),
                "weapon_spec.json": (
                    b'{"weapon_id":"nan_blade","display_name":"NaN Blade","owner_fighter_id":"kairo_v2",'
                    b'"grip_socket":"Socket_Hand_R","holster_socket":"Socket_Back",'
                    b'"draw_mode":"draw_on_attack","impact_class":"blade",'
                    b'"hitbox_extents":[0.05,0.05,1.0],"mass_kg":NaN,'
                    b'"friction":0.5,"bounce":0.1,"linear_damp":0.1,"angular_damp":0.1,"disarm_impulse":4.0}'
                ),
            },
        )

        hostile_3d_prop_radius = test_dir / "hostile_3d_arena_prop_spawn_radius.zip"
        _write_zip(
            hostile_3d_prop_radius,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "crate_close",
                        "asset_type": "arena_prop",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["crate_close.glb", "asset_meta.json"],
                    }
                ),
                "crate_close.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "crate_close",
                        "asset_type": "arena_prop",
                        "min_y": 0.0,
                        "spawn_clear_radius_m": 1.8,
                    }
                ),
            },
        )

        hostile_3d_fused_weapon = test_dir / "hostile_3d_fighter_fused_weapon.zip"
        _write_zip(
            hostile_3d_fused_weapon,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "kairo_fused",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["kairo_fused.glb", "asset_meta.json"],
                    }
                ),
                "kairo_fused.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "kairo_fused",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": True,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_gd = test_dir / "hostile_3d_gd_inject.zip"
        _write_zip(
            hostile_3d_gd,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "bad_gd",
                        "asset_type": "arena_prop",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["bad_gd.glb", "asset_meta.json", "hack.gd"],
                    }
                ),
                "bad_gd.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "bad_gd",
                        "asset_type": "arena_prop",
                        "min_y": 0.0,
                        "spawn_clear_radius_m": 2.5,
                    }
                ),
                "hack.gd": b"extends Node\n",
            },
        )

        hostile_3d_fighter_tris_low = test_dir / "hostile_3d_fighter_tris_low.zip"
        _write_zip(
            hostile_3d_fighter_tris_low,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "low_tris",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["low_tris.glb", "asset_meta.json"],
                    }
                ),
                "low_tris.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "low_tris",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "triangle_count": 500,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_fighter_tris_high = test_dir / "hostile_3d_fighter_tris_high.zip"
        _write_zip(
            hostile_3d_fighter_tris_high,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "high_tris",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["high_tris.glb", "asset_meta.json"],
                    }
                ),
                "high_tris.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "high_tris",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "tris": 50000,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_weapon_tris_high = test_dir / "hostile_3d_weapon_tris_high.zip"
        _write_zip(
            hostile_3d_weapon_tris_high,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "heavy_tris_wep",
                        "asset_type": "weapon",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["heavy_tris_wep.glb", "asset_meta.json", "weapon_spec.json"],
                    }
                ),
                "heavy_tris_wep.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "heavy_tris_wep",
                        "asset_type": "weapon",
                        "grip_origin": [0.0, 0.0, 0.0],
                        "triangle_count": 12000,
                        "markers": ["VFX_Base", "VFX_Tip"],
                    }
                ),
                "weapon_spec.json": _json_bytes(
                    {
                        "weapon_id": "heavy_tris_wep",
                        "display_name": "Heavy Tris Weapon",
                        "owner_fighter_id": "sonny_sawjer",
                        "grip_socket": "Socket_Hand_R",
                        "holster_socket": "Socket_Back",
                        "draw_mode": "always_held",
                        "impact_class": "heavy",
                        "hitbox_extents": [0.2, 0.2, 1.0],
                        "mass_kg": 3.0,
                        "friction": 0.5,
                        "bounce": 0.1,
                        "linear_damp": 0.1,
                        "angular_damp": 0.1,
                        "disarm_impulse": 5.0,
                    }
                ),
            },
        )

        hostile_3d_retro_tex_2026 = test_dir / "hostile_3d_retro_tex_2026.zip"
        _write_zip(
            hostile_3d_retro_tex_2026,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "retro_2026",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "pbr_standard": PBR_STANDARD_2026_2K,
                        "files": ["retro_2026.glb", "retro_2026_albedo.png", "asset_meta.json"],
                    }
                ),
                "retro_2026.glb": _make_synthetic_glb(),
                "retro_2026_albedo.png": png_512,
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "retro_2026",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "pbr_standard": PBR_STANDARD_2026_2K,
                        "triangle_count": 15000,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_non_square_tex_2026 = test_dir / "hostile_3d_non_square_tex_2026.zip"
        _write_zip(
            hostile_3d_non_square_tex_2026,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "nonsq_2026",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "texture_resolution": 2048,
                        "files": ["nonsq_2026.glb", "nonsq_2026_albedo.png", "asset_meta.json"],
                    }
                ),
                "nonsq_2026.glb": _make_synthetic_glb(),
                "nonsq_2026_albedo.png": png_2048x1024,
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "nonsq_2026",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "triangle_count": 15000,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_multi_skin = test_dir / "hostile_3d_multi_skin.zip"
        _write_zip(
            hostile_3d_multi_skin,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "multi_skin",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["multi_skin.glb", "asset_meta.json"],
                    }
                ),
                "multi_skin.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "multi_skin",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "skin_count": 2,
                        "triangle_count": 15000,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_visual_approved_str = test_dir / "hostile_3d_fighter_visual_approved_str.zip"
        _write_zip(
            hostile_3d_visual_approved_str,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "bad_approved_str",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["bad_approved_str.glb", "asset_meta.json"],
                    }
                ),
                "bad_approved_str.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "bad_approved_str",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "visual_approved": "yes",
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_visual_approved_int = test_dir / "hostile_3d_fighter_visual_approved_int.zip"
        _write_zip(
            hostile_3d_visual_approved_int,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "bad_approved_int",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["bad_approved_int.glb", "asset_meta.json"],
                    }
                ),
                "bad_approved_int.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "bad_approved_int",
                        "asset_type": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "visual_approved": 1,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_approved_offline = test_dir / "hostile_3d_fighter_approved_offline_synth.zip"
        _write_zip(
            hostile_3d_approved_offline,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "bad_offline_synth",
                        "asset_category": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["bad_offline_synth.glb", "asset_meta.json"],
                    }
                ),
                "bad_offline_synth.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "bad_offline_synth",
                        "asset_category": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "visual_approved": True,
                        "source_pipeline": "offline_synthesizer",
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_3d_approved_missing_pipeline = test_dir / "hostile_3d_fighter_approved_missing_pipeline.zip"
        _write_zip(
            hostile_3d_approved_missing_pipeline,
            {
                MANIFEST_FILENAME: _json_bytes(
                    {
                        "source_app": ASSET_FORGE_APP,
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "asset_id": "bad_missing_pipe",
                        "asset_category": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "normal_format": "OpenGL +Y",
                        "files": ["bad_missing_pipe.glb", "asset_meta.json"],
                    }
                ),
                "bad_missing_pipe.glb": _make_synthetic_glb(),
                "asset_meta.json": _json_bytes(
                    {
                        "asset_id": "bad_missing_pipe",
                        "asset_category": "fighter",
                        "coord_system": "Y-Up, -Z Forward",
                        "min_y": 0.0,
                        "has_fused_weapon": False,
                        "visual_approved": True,
                        "sockets": list(REQUIRED_3D_SOCKETS),
                    }
                ),
            },
        )

        hostile_oversized_entry = test_dir / "hostile_oversized_entry.zip"
        with zipfile.ZipFile(hostile_oversized_entry, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
            zf.writestr("notes.md", b"A" * (64 * 1024 * 1024))

        hostile_cumulative_size = test_dir / "hostile_cumulative_size.zip"
        # 5 entries of 28 MiB each (= 140 MiB > 128 MiB) with ~53x compression ratio (< 100x)
        incompressible_prefix = random.Random(42).randbytes(512 * 1024)
        chunk_28m = incompressible_prefix + (b"B" * (28 * 1024 * 1024 - len(incompressible_prefix)))
        with zipfile.ZipFile(hostile_cumulative_size, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=1) as zf:
            zf.writestr(
                MANIFEST_FILENAME,
                _json_bytes(
                    {
                        "source_app": "SIAG-Core-World-Architect",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "files": [f"part_{i}.txt" for i in range(5)],
                    }
                ),
            )
            for i in range(5):
                zf.writestr(f"part_{i}.txt", chunk_28m)

        hostile_excessive_entries = test_dir / "hostile_excessive_entries.zip"
        with zipfile.ZipFile(hostile_excessive_entries, "w", compression=zipfile.ZIP_DEFLATED) as zf:
            zf.writestr(
                MANIFEST_FILENAME,
                _json_bytes(
                    {
                        "source_app": "SIAG-Core-World-Architect",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "files": [f"f_{i}.txt" for i in range(MAX_BUNDLE_ENTRIES)],
                    }
                ),
            )
            for i in range(MAX_BUNDLE_ENTRIES):
                zf.writestr(f"f_{i}.txt", b"x")

        hostile_compression_ratio = test_dir / "hostile_compression_ratio.zip"
        with zipfile.ZipFile(hostile_compression_ratio, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
            zf.writestr(
                MANIFEST_FILENAME,
                _json_bytes(
                    {
                        "source_app": "SIAG-Core-World-Architect",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "files": ["bomb.txt"],
                    }
                ),
            )
            zf.writestr("bomb.txt", b"\x00" * (2 * 1024 * 1024))

        hostile_spoofed_file_size = test_dir / "hostile_spoofed_file_size.zip"
        spoof_payload = incompressible_prefix + (
            b"C" * (MAX_BUNDLE_ENTRY_BYTES + 128 * 1024 - len(incompressible_prefix))
        )
        with zipfile.ZipFile(hostile_spoofed_file_size, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=1) as zf:
            zf.writestr(
                MANIFEST_FILENAME,
                _json_bytes(
                    {
                        "source_app": "SIAG-Core-World-Architect",
                        "project": PROJECT_NAME,
                        "target_engine": "Godot 4.8 Forward+",
                        "files": ["spoofed.txt"],
                    }
                ),
            )
            zf.writestr("spoofed.txt", spoof_payload)
        # Spoof uncompressed size to 0 in both local file header and central directory header.
        spoof_bytes = bytearray(hostile_spoofed_file_size.read_bytes())
        actual_len_le = struct.pack("<I", len(spoof_payload))
        zero_le = struct.pack("<I", 0)
        lfh_pos = spoof_bytes.find(b"spoofed.txt")
        if lfh_pos != -1 and spoof_bytes[lfh_pos - 8 : lfh_pos - 4] == actual_len_le:
            spoof_bytes[lfh_pos - 8 : lfh_pos - 4] = zero_le
        cdh_pos = spoof_bytes.rfind(b"spoofed.txt")
        if cdh_pos != -1 and spoof_bytes[cdh_pos - 22 : cdh_pos - 18] == actual_len_le:
            spoof_bytes[cdh_pos - 22 : cdh_pos - 18] = zero_le
        hostile_spoofed_file_size.write_bytes(bytes(spoof_bytes))

        hostile_cases = [
            ("hostile_glb", hostile_glb, "SIAG-3D-Asset-Forge"),
            ("hostile_nan", hostile_nan, "NaN"),
            ("hostile_spawn_dist", hostile_spawn_dist, "2.4"),
            ("hostile_zipslip", hostile_zipslip, "traversal"),
            ("hostile_shader", hostile_shader, "shader_type"),
            ("hostile_bus", hostile_bus, "InvalidBus"),
            ("hostile_audio_smuggle", hostile_audio_smuggle, "scheme"),
            ("hostile_audio_conflict", hostile_audio_conflict, "conflicting"),
            ("hostile_audio_traversal", hostile_audio_traversal, "traversal"),
            ("hostile_audio_tres", hostile_audio_tres, ".wav"),
            ("hostile_audio_tscn", hostile_audio_tscn, ".tscn"),
            ("hostile_scene_gd", hostile_scene_gd, ".gd"),
            ("hostile_scene_glb", hostile_scene_glb, "SIAG-3D-Asset-Forge"),
            ("hostile_scene_nan", hostile_scene_nan, "NaN"),
            ("hostile_scene_category", hostile_scene_category, "category"),
            ("hostile_scene_empty_audit_log", hostile_scene_empty_audit_log, "SCENE_AUDIT_LOG.md"),
            ("hostile_3d_fighter_missing_socket", hostile_3d_missing_socket, "Socket_Hip_L"),
            ("hostile_3d_weapon_missing_vfx_tip", hostile_3d_missing_vfx_tip, "VFX_Tip"),
            ("hostile_3d_weapon_spec_nan", hostile_3d_weapon_nan, "NaN"),
            ("hostile_3d_arena_prop_spawn_radius", hostile_3d_prop_radius, "2.4"),
            ("hostile_3d_fighter_fused_weapon", hostile_3d_fused_weapon, "fused weapon"),
            ("hostile_3d_gd_inject", hostile_3d_gd, ".gd"),
            ("hostile_3d_fighter_tris_low", hostile_3d_fighter_tris_low, "[8000, 25000]"),
            ("hostile_3d_fighter_tris_high", hostile_3d_fighter_tris_high, "[8000, 25000]"),
            ("hostile_3d_weapon_tris_high", hostile_3d_weapon_tris_high, "[2000, 8000]"),
            ("hostile_3d_retro_tex_2026", hostile_3d_retro_tex_2026, "1024x1024"),
            ("hostile_3d_non_square_tex_2026", hostile_3d_non_square_tex_2026, "square"),
            ("hostile_3d_multi_skin", hostile_3d_multi_skin, "skin_count"),
            ("hostile_3d_fighter_visual_approved_str", hostile_3d_visual_approved_str, "boolean"),
            ("hostile_3d_fighter_visual_approved_int", hostile_3d_visual_approved_int, "boolean"),
            ("hostile_3d_fighter_approved_offline_synth", hostile_3d_approved_offline, "offline_synthesizer"),
            ("hostile_3d_fighter_approved_missing_pipeline", hostile_3d_approved_missing_pipeline, "source_pipeline"),
            ("hostile_oversized_entry", hostile_oversized_entry, "per-entry limit"),
            ("hostile_cumulative_size", hostile_cumulative_size, "cumulative uncompressed size"),
            ("hostile_excessive_entries", hostile_excessive_entries, "maximum entry count"),
            ("hostile_compression_ratio", hostile_compression_ratio, "compression ratio"),
            ("hostile_spoofed_file_size", hostile_spoofed_file_size, "spoofed.txt"),
        ]
        for label, zpath, expected_hint in hostile_cases:
            res = validate_bundle(zpath, project_root)
            err_text = "; ".join(res.errors)
            passed = (not res.ok) and (len(res.planned_writes) == 0) and (expected_hint.lower() in err_text.lower())
            detail = (
                f"REJECTED ({err_text})" if passed else ("UNEXPECTED PASS" if res.ok else f"WRONG ERROR ({err_text})")
            )
            checks.append((label, passed, detail))
            if not passed:
                all_ok = False

        # Direct unit check: _read_zip_entry_bounded must reject a stream that yields
        # more bytes than max_entry_bytes even when info.file_size is spoofed to 0.
        class _SpoofedZipStream:
            def __init__(self, chunk_size: int, total_chunks: int) -> None:
                self._chunk = b"X" * chunk_size
                self._remaining = total_chunks
                self.reads = 0

            def __enter__(self) -> _SpoofedZipStream:
                return self

            def __exit__(self, *args: Any) -> None:
                return None

            def read(self, size: int = -1) -> bytes:
                if self._remaining <= 0:
                    return b""
                self._remaining -= 1
                self.reads += 1
                return self._chunk[:size] if size > 0 else self._chunk

        class _SpoofedZipFile:
            def __init__(self, stream: _SpoofedZipStream) -> None:
                self._stream = stream

            def open(self, info: zipfile.ZipInfo, mode: str = "r") -> _SpoofedZipStream:
                return self._stream

        spoof_info = zipfile.ZipInfo("spoofed_stream.bin")
        spoof_info.file_size = 0
        spoof_info.compress_size = 1024 * 1024
        spoof_stream = _SpoofedZipStream(ZIP_READ_CHUNK_BYTES, 100)
        try:
            _read_zip_entry_bounded(
                _SpoofedZipFile(spoof_stream),  # type: ignore[arg-type]
                spoof_info,
                max_entry_bytes=256 * 1024,
                remaining_total_bytes=1024 * 1024,
            )
            checks.append(("hostile_spoofed_stream_bounded", False, "UNEXPECTED PASS"))
            all_ok = False
        except BundleValidationError as exc:
            err_msg = str(exc)
            passed = (
                "decompressed stream exceeds per-entry limit" in err_msg.lower()
                and spoof_stream.reads == 5  # 4 x 64 KiB = 256 KiB; 5th chunk triggers abort
            )
            checks.append(
                (
                    "hostile_spoofed_stream_bounded",
                    passed,
                    f"REJECTED ({err_msg}; reads={spoof_stream.reads})",
                )
            )
            if not passed:
                all_ok = False
    finally:
        if qa_parent.exists():
            shutil.rmtree(qa_parent, ignore_errors=False)

    print("=== import_studio_bundle.py --self-test ===")
    for label, passed, detail in checks:
        status = "PASS" if passed else "FAIL"
        print(f"[{status}] {label}: {detail}")
    passed_count = sum(1 for _, ok, _ in checks if ok)
    print(f"Summary: {passed_count}/{len(checks)} checks passed")
    return 0 if all_ok else 1


def build_arg_parser() -> argparse.ArgumentParser:
    default_root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(
        description="Validate and atomically import SLA Studio .zip bundles into Godot project."
    )
    parser.add_argument(
        "--inbox",
        type=Path,
        default=None,
        help="Inbox directory containing .zip bundles (default: <project-root>/tmp/studio_inbox).",
    )
    parser.add_argument(
        "--bundle",
        type=Path,
        default=None,
        help="Single .zip bundle file to validate/import.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate only without writing files (default if neither --apply nor --self-test).",
    )
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Validate all bundles in memory first, then atomically write destinations.",
    )
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Run synthetic self-test suite (14 valid + 33 hostile checks) and clean up.",
    )
    parser.add_argument(
        "--project-root",
        type=Path,
        default=default_root,
        help="Target Godot project root (default: parent directory of tools/).",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_arg_parser()
    args = parser.parse_args(argv)
    project_root = args.project_root.resolve()

    if args.self_test:
        return run_self_test(project_root)

    if args.dry_run and args.apply:
        print("ERROR: --dry-run and --apply are mutually exclusive.", file=sys.stderr)
        return 2

    if args.bundle is not None and args.inbox is not None:
        print("ERROR: --bundle and --inbox are mutually exclusive.", file=sys.stderr)
        return 2

    apply_mode = bool(args.apply)

    if args.bundle is not None:
        bundles = [args.bundle.resolve()]
    else:
        inbox = args.inbox.resolve() if args.inbox is not None else (project_root / "tmp" / "studio_inbox")
        if not inbox.is_dir():
            print(f"ERROR: inbox directory not found: {inbox}", file=sys.stderr)
            return 1
        bundles = sorted(p for p in inbox.iterdir() if p.is_file() and p.suffix.lower() == ".zip")
        if not bundles:
            print(f"ERROR: no .zip bundles found in inbox: {inbox}", file=sys.stderr)
            return 1

    results = [validate_bundle(bundle_path, project_root) for bundle_path in bundles]
    collisions = _check_batch_collisions(results)

    merged_catalog_updates: dict[str, dict[str, Any]] = {}
    for res in results:
        merged_catalog_updates.update(res.catalog_updates)

    has_errors = any(not res.ok for res in results) or bool(collisions)

    catalog_write: tuple[Path, bytes] | None = None
    if not has_errors and merged_catalog_updates:
        try:
            catalog_write = _load_and_merge_weapons_catalog(project_root, merged_catalog_updates)
        except BundleValidationError as exc:
            print(f"[FAIL] {exc}", file=sys.stderr)
            has_errors = True

    for res in results:
        if res.ok:
            print(f"[PASS] {res.bundle_path.name} ({res.source_app}) -> {len(res.planned_writes)} file(s)")
            for pw in res.planned_writes:
                print(f"  - {pw.zip_path} => {pw.dest_rel}")
            for wid in sorted(res.catalog_updates):
                print(f"  - [catalog] {wid} => {WEAPONS_CATALOG_REL}")
        else:
            print(f"[FAIL] {res.bundle_path.name}", file=sys.stderr)
            for err in res.errors:
                print(f"  - {err}", file=sys.stderr)

    for col in collisions:
        print(f"[FAIL] {col}", file=sys.stderr)

    if has_errors:
        print("ABORTED: validation failed; zero files written to disk.", file=sys.stderr)
        return 1

    if not apply_mode:
        print("DRY-RUN complete: all bundles valid; zero files written to disk.")
        return 0

    all_writes = [pw for res in results for pw in res.planned_writes]
    for pw in all_writes:
        safe_dest = _ensure_within_root(project_root, pw.dest_abs, pw.zip_path)
        _atomic_write_bytes(safe_dest, pw.data)
    written_count = len(all_writes)
    if catalog_write is not None:
        cat_abs, cat_bytes = catalog_write
        safe_cat = _ensure_within_root(project_root, cat_abs, WEAPONS_CATALOG_REL)
        _atomic_write_bytes(safe_cat, cat_bytes)
        written_count += 1
    print(f"APPLY complete: atomically wrote {written_count} file(s) into {project_root}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
