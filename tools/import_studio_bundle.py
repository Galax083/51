#!/usr/bin/env python3
"""Safe validator and atomic importer for studio .zip bundles in The Slaughter~out!?."""

from __future__ import annotations

import argparse
import io
import json
import math
import os
import posixpath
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
from pathlib import Path
from typing import Any

PROJECT_NAME = "The Slaughter~out!?"
REQUIRED_ENGINE_SUBSTR = "Godot 4.8"
MANIFEST_FILENAME = "sla_bundle_manifest.json"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"

ALLOWED_SOURCE_APPS = {
    "SIAG-Visual-Physics-Studio",
    "SIAG-Core-World-Architect",
    "SLIAG-Audio-Lab",
}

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
    errors: list[str] = field(default_factory=list)

    @property
    def ok(self) -> bool:
        return not self.errors


def _reject_nan_inf(constant: str) -> Any:
    raise ValueError(f"Non-finite JSON constant not allowed: {constant}")


def _parse_json_strict(raw: bytes, label: str) -> Any:
    try:
        text = raw.decode("utf-8")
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


def _check_forbidden_extension(rel_path: str, label: str) -> None:
    ext = Path(rel_path).suffix.lower()
    if ext in FORBIDDEN_MESH_EXTENSIONS:
        raise BundleValidationError(
            f"{label}: forbidden 3D mesh extension '{ext}' in '{rel_path}' "
            "(3D assets are exclusive to 3DForge)"
        )
    if ext in FORBIDDEN_CODE_EXTENSIONS:
        raise BundleValidationError(
            f"{label}: forbidden script/scene/executable extension '{ext}' in '{rel_path}'"
        )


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


def _parse_manifest_files(manifest: dict[str, Any]) -> tuple[list[str], dict[str, dict[str, Any]]]:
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
        _check_forbidden_extension(norm_path, f"manifest.files[{idx}]")
        if norm_path == MANIFEST_FILENAME:
            continue
        if norm_path in seen:
            raise BundleValidationError(f"manifest: duplicate path '{norm_path}' in 'files'")
        seen.add(norm_path)
        paths.append(norm_path)
        meta_by_path[norm_path] = meta

    return paths, meta_by_path


def _validate_png_bytes(data: bytes, label: str) -> None:
    if len(data) < 24 or not data.startswith(PNG_SIGNATURE):
        raise BundleValidationError(f"{label}: invalid PNG signature or truncated header")
    ihdr_len = struct.unpack(">I", data[8:12])[0]
    ihdr_type = data[12:16]
    if ihdr_type != b"IHDR" or ihdr_len != 13:
        raise BundleValidationError(f"{label}: missing or malformed PNG IHDR chunk")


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
        raise BundleValidationError(
            "manifest: 'normal_format' must be 'OpenGL +Y' when PNG files are included"
        )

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
            raise BundleValidationError(
                f"{rel_path}: unsupported file for SIAG-Visual-Physics-Studio"
            )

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
        raise BundleValidationError(
            f"{label}: fighter has {len(move_items)} moves (maximum allowed is 15)"
        )

    for move_label, move in move_items:
        if not isinstance(move, dict):
            continue
        for tag_key in ("drill_type", "drill_tag", "training_combo_drill_tag"):
            if tag_key in move and move[tag_key] is not None:
                tag = move[tag_key]
                if not isinstance(tag, str) or tag not in ALLOWED_DRILL_TAGS:
                    raise BundleValidationError(
                        f"{move_label}: invalid '{tag_key}' value {tag!r} "
                        f"(allowed: {sorted(ALLOWED_DRILL_TAGS)})"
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
            raise BundleValidationError(
                f"{label}.invariants: 'base_hp' must be 1000 (got {inv_hp!r})"
            )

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
            if isinstance(value, dict) and (
                "moves" in value or "base_hp" in value or "hp" in value
            ):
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
    return (
        prop.get("body_type") == "RigidBody3D"
        or prop.get("rigid") is True
        or prop.get("physics") == "rigid"
    )


def _validate_arena_layout(parsed: Any, label: str) -> None:
    if not isinstance(parsed, dict):
        raise BundleValidationError(f"{label}: expected JSON object")

    if "kill_plane_y" in parsed and parsed["kill_plane_y"] is not None:
        kpy = parsed["kill_plane_y"]
        if not _is_real_number(kpy) or float(kpy) > -2.0:
            raise BundleValidationError(
                f"{label}: 'kill_plane_y' must be a number <= -2.0 (got {kpy!r})"
            )

    bounds = parsed.get("bounds")
    if isinstance(bounds, dict) and "kill_plane_y" in bounds and bounds["kill_plane_y"] is not None:
        bkpy = bounds["kill_plane_y"]
        if not _is_real_number(bkpy) or float(bkpy) > -2.0:
            raise BundleValidationError(
                f"{label}.bounds: 'kill_plane_y' must be a number <= -2.0 (got {bkpy!r})"
            )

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
            raise BundleValidationError(
                f"{rel_path}: unsupported file for SIAG-Core-World-Architect"
            )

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
        raise BundleValidationError(
            f"{label}: WAV must use PCM audio_format == 1 (got {audio_format!r})"
        )

    try:
        with wave.open(io.BytesIO(data), "rb") as wf:
            if wf.getcomptype() != "NONE":
                raise BundleValidationError(
                    f"{label}: unsupported WAV compression '{wf.getcomptype()}'"
                )
            if wf.getsampwidth() != 2:
                raise BundleValidationError(
                    f"{label}: WAV must be 16-bit (sampwidth=2, got {wf.getsampwidth()})"
                )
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
    for key in ("file", "path", "resource_path"):
        val = entry.get(key)
        if isinstance(val, str) and val:
            return val
    return None


def _strip_res_prefix(raw_ref: str) -> str:
    if raw_ref.startswith("res://"):
        return raw_ref[6:]
    return raw_ref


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
            raise BundleValidationError(
                f"{rel_path}: unsupported file for SLIAG-Audio-Lab"
            )

    inferred_subfolders = _infer_audio_subfolders_from_mapping(mapping_data)
    bundle_wav_refs: set[str] = set()
    bundle_wav_basenames: set[str] = set()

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
            bundle_wav_refs.add(rel_path)
            bundle_wav_refs.add(dest_rel)
            bundle_wav_refs.add(f"{sub}/{basename}")
            bundle_wav_basenames.add(basename)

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
                raise BundleValidationError(
                    f"{ev_label}: invalid bus {bus!r} (allowed: {sorted(ALLOWED_AUDIO_BUSES)})"
                )
            vol = entry.get("volume_db")
            if not _is_real_number(vol) or not (-60.0 <= float(vol) <= 0.0):
                raise BundleValidationError(
                    f"{ev_label}: 'volume_db' must be in [-60.0, 0.0] (got {vol!r})"
                )
            file_ref = _extract_audio_file_ref(entry)
            if file_ref is None:
                raise BundleValidationError(
                    f"{ev_label}: event must define non-empty string 'file', 'path', or 'resource_path'"
                )
            norm_ref = _validate_safe_rel_path(_strip_res_prefix(file_ref), f"{ev_label}.file")
            _check_forbidden_extension(norm_ref, f"{ev_label}.file")
            if Path(norm_ref).suffix.lower() != ".wav":
                raise BundleValidationError(f"{ev_label}: 'file' must reference a .wav ({norm_ref!r})")

            in_bundle = (
                norm_ref in bundle_wav_refs
                or posixpath.basename(norm_ref) in bundle_wav_basenames
            )
            if not in_bundle:
                candidates = [
                    project_root / norm_ref,
                    project_root / "assets" / "audio" / norm_ref,
                ]
                if "/" not in norm_ref:
                    candidates.extend(
                        project_root / "assets" / "audio" / sub / norm_ref
                        for sub in ALLOWED_AUDIO_SUBFOLDERS
                    )
                exists_on_disk = False
                for cand in candidates:
                    resolved = _ensure_within_root(project_root, cand, f"{ev_label}.file")
                    if resolved.is_file():
                        exists_on_disk = True
                        break
                if not exists_on_disk:
                    raise BundleValidationError(
                        f"{ev_label}: referenced WAV '{norm_ref}' not found in bundle or under project root"
                    )

    return planned


def validate_bundle(bundle_path: Path, project_root: Path) -> ValidationResult:
    result = ValidationResult(bundle_path=bundle_path)

    if not bundle_path.is_file():
        result.errors.append(f"Bundle file not found: {bundle_path}")
        return result

    try:
        with zipfile.ZipFile(bundle_path, "r") as zf:
            raw_entries: dict[str, bytes] = {}
            for info in zf.infolist():
                norm_name = _validate_safe_rel_path(info.filename, f"zip:{info.filename}")

                # Reject symlinks stored inside zip archives.
                file_mode = (info.external_attr >> 16) & 0o170000
                if file_mode == stat.S_IFLNK:
                    raise BundleValidationError(f"zip:{info.filename}: symlinks are forbidden")

                if info.is_dir() or info.filename.endswith("/"):
                    continue

                _check_forbidden_extension(norm_name, f"zip:{norm_name}")
                if norm_name in raw_entries:
                    raise BundleValidationError(f"zip:{norm_name}: duplicate archive entry")
                raw_entries[norm_name] = zf.read(info)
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
                f"{MANIFEST_FILENAME}: invalid 'source_app' {source_app!r} "
                f"(allowed: {sorted(ALLOWED_SOURCE_APPS)})"
            )
        result.source_app = source_app

        if manifest.get("project") != PROJECT_NAME:
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: 'project' must be {PROJECT_NAME!r} "
                f"(got {manifest.get('project')!r})"
            )

        target_engine = manifest.get("target_engine")
        if not isinstance(target_engine, str) or REQUIRED_ENGINE_SUBSTR not in target_engine:
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: 'target_engine' must contain {REQUIRED_ENGINE_SUBSTR!r} "
                f"(got {target_engine!r})"
            )

        manifest_files, manifest_meta = _parse_manifest_files(manifest)
        payload_entries = {k: v for k, v in raw_entries.items() if k != MANIFEST_FILENAME}

        manifest_set = set(manifest_files)
        payload_set = set(payload_entries.keys())
        unlisted = sorted(payload_set - manifest_set)
        missing = sorted(manifest_set - payload_set)
        if unlisted:
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: archive files missing from manifest 'files': {unlisted}"
            )
        if missing:
            raise BundleValidationError(
                f"{MANIFEST_FILENAME}: manifest 'files' entries missing from archive: {missing}"
            )

        if source_app == "SIAG-Visual-Physics-Studio":
            result.planned_writes = _validate_visual_bundle(
                bundle_path, project_root, manifest, payload_entries
            )
        elif source_app == "SIAG-Core-World-Architect":
            result.planned_writes = _validate_core_bundle(
                bundle_path, project_root, payload_entries
            )
        elif source_app == "SLIAG-Audio-Lab":
            result.planned_writes = _validate_audio_bundle(
                bundle_path, project_root, payload_entries, manifest_meta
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
    for res in results:
        for pw in res.planned_writes:
            if pw.dest_rel in seen:
                collisions.append(
                    f"Destination collision on '{pw.dest_rel}' between "
                    f"'{seen[pw.dest_rel].name}' and '{pw.source_bundle.name}'"
                )
            else:
                seen[pw.dest_rel] = pw.source_bundle
    return collisions


def _make_1x1_png() -> bytes:
    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0)
    raw_scanline = b"\x00\x80\x80\xff\xff"
    idat = zlib.compress(raw_scanline)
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
    qa_parent_existed = qa_parent.exists()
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
                "hitfeel_physics.json": _json_bytes(
                    {"spawn_clear_radius": 2.5, "reset_sleeping": True}
                ),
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

        valid_cases = [
            ("valid_visual", visual_zip),
            ("valid_core", core_zip),
            ("valid_audio", audio_zip),
        ]
        for label, zpath in valid_cases:
            res = validate_bundle(zpath, project_root)
            passed = res.ok and len(res.planned_writes) > 0
            detail = (
                f"dry-run OK ({len(res.planned_writes)} files)"
                if passed
                else "; ".join(res.errors)
            )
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

        hostile_cases = [
            ("hostile_glb", hostile_glb, "3DForge"),
            ("hostile_nan", hostile_nan, "NaN"),
            ("hostile_spawn_dist", hostile_spawn_dist, "2.4"),
            ("hostile_zipslip", hostile_zipslip, "traversal"),
            ("hostile_shader", hostile_shader, "shader_type"),
            ("hostile_bus", hostile_bus, "InvalidBus"),
        ]
        for label, zpath, expected_hint in hostile_cases:
            res = validate_bundle(zpath, project_root)
            err_text = "; ".join(res.errors)
            passed = (not res.ok) and (expected_hint.lower() in err_text.lower())
            detail = f"REJECTED ({err_text})" if passed else (
                "UNEXPECTED PASS" if res.ok else f"WRONG ERROR ({err_text})"
            )
            checks.append((label, passed, detail))
            if not passed:
                all_ok = False
    finally:
        if test_dir.exists():
            shutil.rmtree(test_dir, ignore_errors=False)
        if not qa_parent_existed and qa_parent.exists():
            try:
                if not any(qa_parent.iterdir()):
                    qa_parent.rmdir()
            except OSError:
                pass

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
        help="Run synthetic self-test suite (3 valid + 6 hostile bundles) and clean up.",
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

    has_errors = any(not res.ok for res in results) or bool(collisions)

    for res in results:
        if res.ok:
            print(
                f"[PASS] {res.bundle_path.name} ({res.source_app}) -> "
                f"{len(res.planned_writes)} file(s)"
            )
            for pw in res.planned_writes:
                print(f"  - {pw.zip_path} => {pw.dest_rel}")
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
    print(f"APPLY complete: atomically wrote {len(all_writes)} file(s) into {project_root}.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
