#!/usr/bin/env python3
"""Generate the shared humanoid combat animation pack GLB for The Slaughter~out!? (Godot 4.8).

Produces a valid glTF 2.0 binary (.glb) containing the canonical 16-joint SIAG-3D-Asset-Forge
humanoid skeleton and baked keyframe animations for all 8 CharacterRigProfile.STATE_NAMES
plus fighter signature moves and an upper-body additive hit-flinch clip.
"""

from __future__ import annotations

import argparse
import json
import math
import re
import shutil
import struct
import subprocess
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

REQUIRED_FIGHTERS: tuple[str, ...] = (
    "aledez",
    "dazz",
    "manuelito",
    "nastysean",
    "sansqlv",
    "sansqlv_awakened",
    "sonny_sawjer",
)

CORE_STATE_ALIASES: frozenset[str] = frozenset(
    {
        "idle",
        "victory",
        "run",
        "walk",
        "walk_back",
        "strafe_l",
        "strafe_r",
        "dash_step",
        "attack",
        "block",
        "guard",
        "hit",
        "stun",
        "guard_broken",
        "jump",
        "air",
        "launch",
        "overdrive",
        "overdrive_pose",
        "super_art",
        "jankie_link",
        "ko",
        "dead",
        "down",
    }
)

FIGHTER_PROFILES: dict[str, dict[str, Any]] = {
    "aledez": {
        "display_name": "Aledez",
        "archetype": "Zoner Acrobatico / Gun Kata",
        "idle_style": "gun_kata",
        "weapon_id": "plasma_pistol",
        "signature_clips": [
            "gun_shot",
            "gun_blast",
            "gun_rail_beam",
            "gun_spin",
            "spin_kick",
            "sweep_low",
            "dash_knee",
            "kick_high",
            "overhead_slam",
        ],
    },
    "dazz": {
        "display_name": "DazZ",
        "archetype": "Rushdown / Caotico Acrobatico",
        "idle_style": "boxer_chaotic",
        "weapon_id": "brass_knuckles",
        "signature_clips": [
            "jab_l",
            "spin_kick",
            "uppercut",
            "overhead_slam",
            "spin_slash",
            "sweep_low",
            "dash_knee",
            "kick_high",
        ],
    },
    "manuelito": {
        "display_name": "Manuelito El Cabron",
        "archetype": "Bruiser Occulto / Grappler d'Ombra",
        "idle_style": "occult",
        "weapon_id": "occult_grimoire",
        "signature_clips": [
            "occult_palm_slash",
            "occult_whip_arc",
            "cast_wave",
            "cast_rune",
            "tentacle_whip",
            "grab_throw",
            "sweep_low",
            "dash_knee",
            "kick_high",
            "overhead_slam",
        ],
    },
    "nastysean": {
        "display_name": "Nastysean",
        "archetype": "Hybrid Rushdown / Counter-Striker",
        "idle_style": "boxer",
        "weapon_id": "brass_knuckles",
        "signature_clips": [
            "jab_l",
            "hook_r",
            "uppercut",
            "dash_knee",
            "overhead_slam",
            "sweep_low",
            "kick_high",
            "grab_throw",
        ],
    },
    "sansqlv": {
        "display_name": "SansQlv",
        "archetype": "Street All-Rounder / Brawler Tecnico",
        "idle_style": "grappler",
        "weapon_id": "brass_knuckles",
        "signature_clips": [
            "hook_l",
            "sans_shoulder_ram",
            "sans_bone_upper",
            "sans_quake_slam",
            "sweep_low",
            "dash_knee",
            "kick_high",
            "overhead_slam",
            "grab_throw",
        ],
    },
    "sansqlv_awakened": {
        "display_name": "SansQlv (Risvegliato)",
        "archetype": "Hybrid Rushdown / Bone-Blade Bruiser",
        "idle_style": "samurai",
        "weapon_id": "bone_blade",
        "signature_clips": [
            "slash_h",
            "spin_slash",
            "dash_slash",
            "sans_bone_upper",
            "sans_quake_slam",
            "sweep_low",
            "dash_knee",
            "kick_high",
            "overhead_slam",
            "grab_throw",
        ],
    },
    "sonny_sawjer": {
        "display_name": "Sonny Sawjer",
        "archetype": "Rushdown Caotico / Brawler Tecnico",
        "idle_style": "chainsaw",
        "weapon_id": "chainsaw_sawjer",
        "signature_clips": [
            "slash_h",
            "chainsaw_rip",
            "uppercut",
            "overhead_slam",
            "sweep_low",
            "dash_knee",
            "kick_high",
            "spin_slash",
            "tentacle_whip",
            "grab_throw",
        ],
    },
}

SIGNATURE_CLIP_TIMING: dict[str, tuple[float, int]] = {
    "jab_l": (0.40, 9),
    "jab_r": (0.40, 9),
    "hook_l": (0.45, 9),
    "hook_r": (0.45, 9),
    "uppercut": (0.55, 11),
    "kick_high": (0.55, 11),
    "spin_kick": (0.55, 11),
    "sweep_low": (0.50, 11),
    "dash_knee": (0.50, 11),
    "overhead_slam": (0.65, 13),
    "grab_throw": (0.65, 13),
    "slash_h": (0.50, 11),
    "spin_slash": (0.60, 13),
    "dash_slash": (0.55, 11),
    "gun_shot": (0.45, 9),
    "gun_blast": (0.55, 11),
    "gun_rail_beam": (0.70, 13),
    "gun_spin": (0.55, 11),
    "occult_nova": (0.70, 13),
    "occult_palm_slash": (0.50, 11),
    "occult_whip_arc": (0.60, 13),
    "cast_wave": (0.60, 13),
    "cast_rune": (0.55, 11),
    "tentacle_whip": (0.60, 13),
    "sans_shoulder_ram": (0.55, 11),
    "sans_bone_upper": (0.60, 11),
    "sans_quake_slam": (0.70, 13),
    "chainsaw_rip": (0.60, 11),
}

# Canonical 16-joint hierarchy matching assets/studio_3d/fighters/*/*.glb
JOINTS: list[dict[str, Any]] = [
    {"name": "BodyPivot", "parent": -1, "t": [0.0, 0.0, 0.0]},
    {"name": "Pelvis", "parent": 0, "t": [0.0, 0.8455, 0.0]},
    {"name": "Torso", "parent": 1, "t": [0.0, 0.3282, 0.0]},
    {"name": "Head", "parent": 2, "t": [0.0, 0.3779, 0.0]},
    {"name": "UpperArm_L", "parent": 2, "t": [-0.2964, 0.0994, 0.0]},
    {"name": "Forearm_L", "parent": 4, "t": [-0.0312, -0.2387, -0.015]},
    {"name": "Hand_L", "parent": 5, "t": [-0.0208, -0.2287, -0.01]},
    {"name": "UpperArm_R", "parent": 2, "t": [0.2964, 0.0994, 0.0]},
    {"name": "Forearm_R", "parent": 7, "t": [0.0312, -0.2387, -0.015]},
    {"name": "Hand_R", "parent": 8, "t": [0.0208, -0.2287, -0.01]},
    {"name": "Thigh_L", "parent": 1, "t": [-0.115, -0.1293, 0.0]},
    {"name": "Shin_L", "parent": 10, "t": [0.0, -0.2983, 0.01]},
    {"name": "Foot_L", "parent": 11, "t": [0.0, -0.3457, -0.065]},
    {"name": "Thigh_R", "parent": 1, "t": [0.115, -0.1293, 0.0]},
    {"name": "Shin_R", "parent": 13, "t": [0.0, -0.2983, 0.01]},
    {"name": "Foot_R", "parent": 14, "t": [0.0, -0.3457, -0.065]},
]

JOINT_INDEX: dict[str, int] = {j["name"]: i for i, j in enumerate(JOINTS)}
STATE_NAMES: tuple[str, ...] = (
    "idle",
    "run",
    "attack",
    "block",
    "hit",
    "jump",
    "overdrive",
    "ko",
)


def euler_xyz_to_quat(rx: float, ry: float, rz: float) -> tuple[float, float, float, float]:
    """Convert Euler angles (radians, XYZ intrinsic / YXZ-like) to unit quaternion (x, y, z, w)."""
    cx, sx = math.cos(rx * 0.5), math.sin(rx * 0.5)
    cy, sy = math.cos(ry * 0.5), math.sin(ry * 0.5)
    cz, sz = math.cos(rz * 0.5), math.sin(rz * 0.5)
    # Y * X * Z order (matches Godot Basis.from_euler default EULER_ORDER_YXZ)
    w = cy * cx * cz + sy * sx * sz
    x = cy * sx * cz + sy * cx * sz
    y = sy * cx * cz - cy * sx * sz
    z = cy * cx * sz - sy * sx * cz
    n = math.sqrt(x * x + y * y + z * z + w * w)
    if n < 1e-8:
        return (0.0, 0.0, 0.0, 1.0)
    return (x / n, y / n, z / n, w / n)


def _compute_world_positions() -> list[tuple[float, float, float]]:
    world: list[tuple[float, float, float]] = [(0.0, 0.0, 0.0)] * len(JOINTS)
    for idx, j in enumerate(JOINTS):
        tx, ty, tz = j["t"]
        p = j["parent"]
        if p >= 0:
            px, py, pz = world[p]
            world[idx] = (px + tx, py + ty, pz + tz)
        else:
            world[idx] = (tx, ty, tz)
    return world


def _sample_pose(
    clip: str, p: float
) -> tuple[tuple[float, float, float] | None, dict[str, tuple[float, float, float]]]:
    """Return (pelvis_translation_offset_or_None, bone_name -> euler_rad) for normalized progress p in [0, 1]."""
    tau = math.tau
    pi = math.pi
    pelvis_y = JOINTS[JOINT_INDEX["Pelvis"]]["t"][1]
    pelvis_t: tuple[float, float, float] | None = None
    e: dict[str, tuple[float, float, float]] = {}

    if clip == "idle":
        b = math.sin(p * tau)
        sway = math.sin(p * tau) * 0.06
        pelvis_t = (0.0, pelvis_y + b * 0.025, 0.0)
        e = {
            "Pelvis": (-0.04, 0.14 + sway, 0.0),
            "Torso": (-0.05 + b * 0.03, 0.08 + sway * 0.5, 0.0),
            "Head": (-b * 0.04, -0.10 - sway * 0.5, 0.02 * b),
            "UpperArm_L": (0.72 + b * 0.06, -0.14, -0.18),
            "Forearm_L": (1.18 + b * 0.05, 0.0, 0.0),
            "Hand_L": (0.08, 0.0, -0.05),
            "UpperArm_R": (0.64 - b * 0.06, 0.14, 0.18),
            "Forearm_R": (1.12 - b * 0.05, 0.0, 0.0),
            "Hand_R": (0.08, 0.0, 0.05),
            "Thigh_L": (0.14, 0.0, -0.06),
            "Shin_L": (-0.18, 0.0, 0.0),
            "Foot_L": (0.04, 0.0, 0.0),
            "Thigh_R": (-0.12, 0.0, 0.06),
            "Shin_R": (-0.16, 0.0, 0.0),
            "Foot_R": (0.04, 0.0, 0.0),
        }
    elif clip == "run":
        ang = p * tau
        s = math.sin(ang)
        c = math.cos(ang)
        pelvis_t = (0.0, pelvis_y + abs(c) * 0.065 - 0.03, 0.0)
        e = {
            "Pelvis": (-0.12, -s * 0.16, s * 0.04),
            "Torso": (-0.14, s * 0.22, -s * 0.05),
            "Head": (0.16, -s * 0.08, 0.0),
            "UpperArm_L": (-s * 0.72, 0.0, -0.16),
            "Forearm_L": (0.65 + max(0.0, -s) * 0.48, 0.0, 0.0),
            "UpperArm_R": (s * 0.72, 0.0, 0.16),
            "Forearm_R": (0.65 + max(0.0, s) * 0.48, 0.0, 0.0),
            "Thigh_L": (s * 0.82, 0.0, 0.0),
            "Shin_L": (-max(0.08, math.sin(ang - 1.1) * 0.92 + 0.36), 0.0, 0.0),
            "Foot_L": (0.12 * s, 0.0, 0.0),
            "Thigh_R": (-s * 0.82, 0.0, 0.0),
            "Shin_R": (-max(0.08, math.sin(ang + pi - 1.1) * 0.92 + 0.36), 0.0, 0.0),
            "Foot_R": (-0.12 * s, 0.0, 0.0),
        }
    elif clip in ("attack", "jab_r"):
        wind = math.sin(min(p / 0.30, 1.0) * pi) if p < 0.30 else 0.0
        hit = math.sin(min(max((p - 0.22) / 0.42, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - hit * 0.05, 0.0)
        e = {
            "Pelvis": (-0.06, -wind * 0.22 + hit * 0.32, 0.0),
            "Torso": (-0.08 - hit * 0.12, -wind * 0.30 + hit * 0.48, 0.0),
            "Head": (0.08 * hit, -hit * 0.30, 0.0),
            "UpperArm_R": (0.48 - wind * 0.28 + hit * 1.24, 0.06 * hit, 0.12),
            "Forearm_R": (1.02 * (1.0 - hit) + 0.08 * hit, 0.0, 0.0),
            "Hand_R": (0.10 * hit, 0.0, 0.0),
            "UpperArm_L": (0.72, -0.16, -0.18),
            "Forearm_L": (1.22, 0.0, 0.0),
            "Thigh_L": (0.24 + hit * 0.12, 0.0, -0.06),
            "Shin_L": (-0.28 - hit * 0.10, 0.0, 0.0),
            "Thigh_R": (-0.24 - hit * 0.10, 0.0, 0.06),
            "Shin_R": (-0.22, 0.0, 0.0),
        }
    elif clip == "jab_l":
        wind = math.sin(min(p / 0.28, 1.0) * pi) if p < 0.28 else 0.0
        hit = math.sin(min(max((p - 0.20) / 0.40, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - hit * 0.04, 0.0)
        e = {
            "Pelvis": (-0.05, wind * 0.20 - hit * 0.28, 0.0),
            "Torso": (-0.08 - hit * 0.10, wind * 0.28 - hit * 0.44, 0.0),
            "Head": (0.06 * hit, hit * 0.26, 0.0),
            "UpperArm_L": (0.48 - wind * 0.24 + hit * 1.22, -0.06 * hit, -0.12),
            "Forearm_L": (1.00 * (1.0 - hit) + 0.08 * hit, 0.0, 0.0),
            "UpperArm_R": (0.72, 0.16, 0.18),
            "Forearm_R": (1.22, 0.0, 0.0),
            "Thigh_L": (0.22, 0.0, -0.06),
            "Shin_L": (-0.26, 0.0, 0.0),
            "Thigh_R": (-0.20, 0.0, 0.06),
            "Shin_R": (-0.22, 0.0, 0.0),
        }
    elif clip == "block":
        pulse = math.sin(p * tau) * 0.03
        pelvis_t = (0.0, pelvis_y - 0.08 + pulse * 0.2, 0.0)
        e = {
            "Pelvis": (-0.08, 0.06, 0.0),
            "Torso": (-0.12 + pulse, -0.06, 0.0),
            "Head": (0.14, 0.0, 0.0),
            "UpperArm_L": (1.26, -0.30, -0.18),
            "Forearm_L": (1.38, 0.0, 0.0),
            "UpperArm_R": (1.26, 0.30, 0.18),
            "Forearm_R": (1.38, 0.0, 0.0),
            "Thigh_L": (0.26, 0.0, -0.08),
            "Shin_L": (-0.40, 0.0, 0.0),
            "Thigh_R": (-0.20, 0.0, 0.08),
            "Shin_R": (-0.38, 0.0, 0.0),
        }
    elif clip == "hit":
        snap = math.sin(min(p / 0.65, 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.05 * snap, 0.06 * snap)
        e = {
            "Pelvis": (0.18 * snap, -0.12 * snap, 0.08 * snap),
            "Torso": (0.36 * snap, -0.22 * snap, 0.14 * snap),
            "Head": (0.34 * snap, 0.16 * snap, 0.12 * snap),
            "UpperArm_L": (0.32 + 0.28 * snap, 0.0, -0.42 * snap - 0.18),
            "Forearm_L": (0.68, 0.0, 0.0),
            "UpperArm_R": (0.36 + 0.32 * snap, 0.0, 0.42 * snap + 0.18),
            "Forearm_R": (0.68, 0.0, 0.0),
            "Thigh_L": (0.14 * snap, 0.0, -0.08),
            "Shin_L": (-0.28 * snap - 0.12, 0.0, 0.0),
            "Thigh_R": (-0.12 * snap, 0.0, 0.08),
            "Shin_R": (-0.28 * snap - 0.12, 0.0, 0.0),
        }
    elif clip == "hit_flinch_upper":
        # Upper-body additive layer for AnimationNodeAdd2
        snap = math.sin(p * pi)
        e = {
            "Torso": (0.28 * snap, -0.24 * snap, 0.12 * snap),
            "Head": (0.26 * snap, 0.18 * snap, 0.10 * snap),
            "UpperArm_L": (0.18 * snap, -0.10 * snap, -0.26 * snap),
            "Forearm_L": (0.15 * snap, 0.0, 0.0),
            "UpperArm_R": (0.18 * snap, 0.10 * snap, 0.26 * snap),
            "Forearm_R": (0.15 * snap, 0.0, 0.0),
        }
    elif clip == "jump":
        arc = math.sin(p * pi)
        pelvis_t = (0.0, pelvis_y + 0.16 * arc, 0.0)
        e = {
            "Pelvis": (-0.10 * arc, 0.0, 0.0),
            "Torso": (-0.14 * arc, 0.0, 0.0),
            "Head": (-0.10 * arc, 0.0, 0.0),
            "UpperArm_L": (0.82 * arc + 0.30, 0.0, -0.32),
            "Forearm_L": (0.78, 0.0, 0.0),
            "UpperArm_R": (0.82 * arc + 0.30, 0.0, 0.32),
            "Forearm_R": (0.78, 0.0, 0.0),
            "Thigh_L": (0.68 * arc + 0.14, 0.0, -0.06),
            "Shin_L": (-1.12 * arc - 0.18, 0.0, 0.0),
            "Thigh_R": (0.36 * arc + 0.10, 0.0, 0.06),
            "Shin_R": (-0.72 * arc - 0.16, 0.0, 0.0),
        }
    elif clip == "overdrive":
        surge = math.sin(p * pi)
        pelvis_t = (0.0, pelvis_y + 0.12 * surge, 0.0)
        e = {
            "Pelvis": (-0.08 + 0.12 * surge, math.sin(p * tau) * 0.16, 0.0),
            "Torso": (0.22 * surge - 0.10, -math.sin(p * tau) * 0.20, 0.0),
            "Head": (-0.22 * surge, 0.0, 0.0),
            "UpperArm_L": (1.65 + 0.42 * surge, -0.36, -0.58 * surge - 0.18),
            "Forearm_L": (0.55 - 0.35 * surge, 0.0, 0.0),
            "UpperArm_R": (1.65 + 0.42 * surge, 0.36, 0.58 * surge + 0.18),
            "Forearm_R": (0.55 - 0.35 * surge, 0.0, 0.0),
            "Thigh_L": (0.30, 0.0, -0.14),
            "Shin_L": (-0.46, 0.0, 0.0),
            "Thigh_R": (-0.22, 0.0, 0.14),
            "Shin_R": (-0.42, 0.0, 0.0),
        }
    elif clip == "ko":
        fall = p * p * (3.0 - 2.0 * p)
        pelvis_t = (0.0, pelvis_y * (1.0 - fall) + 0.22 * fall, 0.35 * fall)
        e = {
            "Pelvis": (1.48 * fall, 0.0, 0.12 * fall),
            "Torso": (0.16 * fall, 0.08 * fall, 0.06 * fall),
            "Head": (0.24 * fall, -0.15 * fall, 0.10 * fall),
            "UpperArm_L": (0.36 * fall, 0.0, -0.62 * fall - 0.14),
            "Forearm_L": (0.22, 0.0, 0.0),
            "UpperArm_R": (0.28 * fall, 0.0, 0.56 * fall + 0.14),
            "Forearm_R": (0.22, 0.0, 0.0),
            "Thigh_L": (0.14 * fall, 0.0, -0.18 * fall),
            "Shin_L": (-0.16, 0.0, 0.0),
            "Thigh_R": (0.10 * fall, 0.0, 0.20 * fall),
            "Shin_R": (-0.20, 0.0, 0.0),
        }
    elif clip == "uppercut":
        hit = math.sin(min(max((p - 0.18) / 0.48, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.12 * (1.0 - hit) + 0.22 * hit, 0.0)
        e = {
            "Pelvis": (-0.14 * hit, 0.42 * hit - 0.20, 0.0),
            "Torso": (-0.22 * hit, 0.48 * hit - 0.25, 0.0),
            "UpperArm_R": (0.25 + 2.05 * hit, 0.0, 0.18),
            "Forearm_R": (1.20 * (1.0 - hit) + 0.45 * hit, 0.0, 0.0),
            "UpperArm_L": (0.40 - 0.30 * hit, 0.0, -0.24),
            "Forearm_L": (0.95, 0.0, 0.0),
            "Thigh_R": (0.68 * hit, 0.0, 0.0),
            "Shin_R": (-0.35 - 0.65 * hit, 0.0, 0.0),
            "Thigh_L": (-0.22 * hit, 0.0, 0.0),
            "Shin_L": (-0.22, 0.0, 0.0),
        }
    elif clip == "kick_high":
        hit = math.sin(min(max((p - 0.18) / 0.46, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y + 0.08 * hit, 0.0)
        e = {
            "Pelvis": (0.26 * hit, 0.36 * hit, -0.18 * hit),
            "Torso": (0.22 * hit, 0.28 * hit, -0.14 * hit),
            "Head": (-0.12 * hit, -0.24 * hit, 0.10 * hit),
            "Thigh_R": (1.58 * hit - 0.20, 0.0, 0.0),
            "Shin_R": (-0.65 * (1.0 - hit) - 0.08, 0.0, 0.0),
            "Thigh_L": (-0.20 * hit, 0.0, 0.0),
            "Shin_L": (-0.18, 0.0, 0.0),
            "UpperArm_R": (-0.36 * hit + 0.30, 0.0, 0.28),
            "UpperArm_L": (0.64, 0.0, -0.22),
            "Forearm_L": (0.85, 0.0, 0.0),
            "Forearm_R": (0.82, 0.0, 0.0),
        }
    elif clip == "slash_h":
        sw = p * p * (3.0 - 2.0 * p)
        pelvis_t = (0.0, pelvis_y - 0.04, 0.0)
        e = {
            "Pelvis": (-0.10, -0.45 + 0.90 * sw, 0.0),
            "Torso": (-0.16, -0.58 + 1.18 * sw, 0.0),
            "UpperArm_R": (1.18 + 0.34 * math.sin(p * pi), 0.72 - 1.44 * sw, 0.34),
            "Forearm_R": (0.28 + 0.22 * (1.0 - sw), 0.0, 0.0),
            "UpperArm_L": (0.72, -0.34, -0.20),
            "Forearm_L": (0.62, 0.0, 0.0),
            "Thigh_L": (0.24, 0.0, -0.06),
            "Shin_L": (-0.30, 0.0, 0.0),
            "Thigh_R": (-0.20, 0.0, 0.06),
            "Shin_R": (-0.24, 0.0, 0.0),
        }
    elif clip == "gun_shot":
        recoil = math.sin(min(max((p - 0.20) / 0.42, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.03, 0.0)
        e = {
            "Pelvis": (0.0, 0.28, 0.0),
            "Torso": (0.05 * recoil, 0.34, 0.0),
            "Head": (-0.04 * recoil, -0.26, 0.0),
            "UpperArm_R": (1.54 + 0.18 * recoil, 0.04, 0.0),
            "Forearm_R": (0.06 + 0.12 * recoil, 0.0, 0.0),
            "UpperArm_L": (0.74, -0.26, -0.22),
            "Forearm_L": (0.98, 0.0, 0.0),
            "Thigh_L": (0.22, 0.0, -0.06),
            "Shin_L": (-0.24, 0.0, 0.0),
            "Thigh_R": (-0.24, 0.0, 0.06),
            "Shin_R": (-0.18, 0.0, 0.0),
        }
    elif clip == "occult_nova":
        seal = math.sin(min(max((p - 0.25) / 0.50, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y + 0.26 + 0.04 * math.sin(p * tau), 0.0)
        e = {
            "Pelvis": (-0.06, 0.0, 0.0),
            "Torso": (0.10 - 0.30 * seal, 0.0, 0.0),
            "Head": (-0.08 + 0.20 * seal, 0.0, 0.0),
            "UpperArm_L": (1.36 + 0.22 * seal, -0.22 + 0.54 * seal, -0.62 + 0.50 * seal),
            "Forearm_L": (0.30 + 0.36 * seal, 0.0, 0.0),
            "UpperArm_R": (1.36 + 0.22 * seal, 0.22 - 0.54 * seal, 0.62 - 0.50 * seal),
            "Forearm_R": (0.30 + 0.36 * seal, 0.0, 0.0),
            "Thigh_L": (-0.26, 0.0, -0.10),
            "Shin_L": (-0.56, 0.0, 0.0),
            "Thigh_R": (-0.26, 0.0, 0.10),
            "Shin_R": (-0.56, 0.0, 0.0),
        }
    elif clip == "sans_quake_slam":
        wind = min(p / 0.35, 1.0)
        slam = min(max((p - 0.34) / 0.24, 0.0), 1.0)
        down = slam * slam * (3.0 - 2.0 * slam) * (1.0 - min(max((p - 0.70) / 0.30, 0.0), 1.0))
        pelvis_t = (0.0, pelvis_y + 0.05 * wind * (1.0 - slam) - 0.16 * down, 0.0)
        e = {
            "Pelvis": (0.08 * wind - 0.22 * down, 0.0, 0.0),
            "Torso": (0.16 * wind - 0.36 * down, 0.0, 0.0),
            "Head": (-0.12 * wind + 0.24 * down, 0.0, 0.0),
            "UpperArm_R": (2.10 * wind * (1.0 - down) + 0.85 * down, 0.12, 0.34),
            "UpperArm_L": (2.10 * wind * (1.0 - down) + 0.85 * down, -0.12, -0.34),
            "Forearm_R": (0.58 * (1.0 - down) + 0.24 * down, 0.0, 0.0),
            "Forearm_L": (0.58 * (1.0 - down) + 0.24 * down, 0.0, 0.0),
            "Thigh_L": (0.24 + 0.20 * down, 0.0, -0.16),
            "Shin_L": (-0.22 - 0.36 * down, 0.0, 0.0),
            "Thigh_R": (-0.20 - 0.12 * down, 0.0, 0.16),
            "Shin_R": (-0.22 - 0.34 * down, 0.0, 0.0),
        }
    elif clip == "chainsaw_rip":
        arc = 2.15 * (1.0 - min(p * 1.45, 1.0)) + 0.72 * min(p * 1.45, 1.0)
        pelvis_t = (0.0, pelvis_y - 0.06 * math.sin(p * pi), 0.0)
        e = {
            "Pelvis": (0.10 - 0.36 * p, -0.18 + 0.44 * p, 0.0),
            "Torso": (0.14 - 0.46 * p, -0.22 + 0.52 * p, 0.0),
            "UpperArm_R": (arc, 0.10 - 0.24 * p, -0.06),
            "Forearm_R": (0.34, 0.0, 0.0),
            "UpperArm_L": (1.42 * (1.0 - min(p * 1.35, 1.0)) + 0.74 * min(p * 1.35, 1.0), -0.42, -0.12),
            "Forearm_L": (0.62, 0.0, 0.0),
            "Thigh_L": (0.24, 0.0, -0.08),
            "Shin_L": (-0.30, 0.0, 0.0),
            "Thigh_R": (-0.22, 0.0, 0.08),
            "Shin_R": (-0.26, 0.0, 0.0),
        }
    elif clip == "gun_blast":
        kick = math.sin(min(max((p - 0.18) / 0.44, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.05 - 0.03 * kick, 0.04 * kick)
        e = {
            "Pelvis": (0.06 * kick, 0.34, 0.0),
            "Torso": (0.14 * kick - 0.04, 0.42, -0.05 * kick),
            "Head": (-0.08 * kick, -0.32, 0.0),
            "UpperArm_R": (1.58 + 0.34 * kick, 0.08, 0.04),
            "Forearm_R": (0.10 + 0.28 * kick, 0.0, 0.0),
            "Hand_R": (0.14 * kick, 0.0, 0.0),
            "UpperArm_L": (1.32 + 0.20 * kick, -0.38, -0.10),
            "Forearm_L": (0.58 + 0.16 * kick, 0.0, 0.0),
            "Thigh_L": (0.28, 0.0, -0.08),
            "Shin_L": (-0.34, 0.0, 0.0),
            "Thigh_R": (-0.26, 0.0, 0.08),
            "Shin_R": (-0.24, 0.0, 0.0),
        }
    elif clip == "gun_rail_beam":
        charge = min(p / 0.35, 1.0)
        fire = math.sin(min(max((p - 0.30) / 0.50, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.09 - 0.04 * fire, 0.06 * fire)
        e = {
            "Pelvis": (-0.08 + 0.16 * fire, 0.46, 0.0),
            "Torso": (-0.10 + 0.24 * fire, 0.52, -0.08 * fire),
            "Head": (0.06 - 0.10 * fire, -0.44, 0.0),
            "UpperArm_R": (1.46 + 0.14 * charge + 0.26 * fire, 0.06, 0.02),
            "Forearm_R": (0.06 + 0.10 * fire, 0.0, 0.0),
            "UpperArm_L": (1.42 + 0.18 * fire, -0.46, -0.06),
            "Forearm_L": (0.48 + 0.12 * fire, 0.0, 0.0),
            "Thigh_L": (0.36, 0.0, -0.10),
            "Shin_L": (-0.48, 0.0, 0.0),
            "Thigh_R": (-0.32, 0.0, 0.10),
            "Shin_R": (-0.34, 0.0, 0.0),
        }
    elif clip == "gun_spin":
        spin = math.sin(p * tau)
        pelvis_t = (0.0, pelvis_y + 0.04 * math.sin(p * pi), 0.0)
        e = {
            "Pelvis": (-0.05, spin * 0.45, 0.06 * spin),
            "Torso": (-0.06, spin * 0.62, -0.06 * spin),
            "Head": (0.04, -spin * 0.35, 0.0),
            "UpperArm_R": (1.28 + 0.32 * math.cos(p * tau), 0.22 * spin, 0.26),
            "Forearm_R": (0.42 + 0.38 * abs(spin), 0.0, 0.0),
            "Hand_R": (0.35 * spin, 0.0, 0.25 * math.cos(p * tau)),
            "UpperArm_L": (0.86 - 0.24 * spin, -0.20, -0.28),
            "Forearm_L": (0.94, 0.0, 0.0),
            "Thigh_L": (0.20, 0.0, -0.08),
            "Shin_L": (-0.26, 0.0, 0.0),
            "Thigh_R": (-0.18, 0.0, 0.08),
            "Shin_R": (-0.22, 0.0, 0.0),
        }
    elif clip in ("hook_r", "hook_l"):
        sign = 1.0 if clip == "hook_r" else -1.0
        wind = math.sin(min(p / 0.30, 1.0) * pi) if p < 0.30 else 0.0
        hit = math.sin(min(max((p - 0.20) / 0.45, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.06 * hit, 0.0)
        e = {
            "Pelvis": (-0.08, sign * (-0.28 * wind + 0.48 * hit), 0.0),
            "Torso": (-0.10, sign * (-0.36 * wind + 0.68 * hit), -sign * 0.10 * hit),
            "Head": (0.06 * hit, -sign * 0.32 * hit, 0.0),
            "UpperArm_R": (
                (0.95 + 0.45 * hit) if sign > 0 else 0.78,
                (0.55 - 1.10 * hit) if sign > 0 else 0.18,
                0.38 if sign > 0 else 0.18,
            ),
            "Forearm_R": (1.18 if sign > 0 else 1.24, 0.0, 0.0),
            "UpperArm_L": (
                (0.95 + 0.45 * hit) if sign < 0 else 0.78,
                (-0.55 + 1.10 * hit) if sign < 0 else -0.18,
                -0.38 if sign < 0 else -0.18,
            ),
            "Forearm_L": (1.18 if sign < 0 else 1.24, 0.0, 0.0),
            "Thigh_L": (0.26, 0.0, -0.08),
            "Shin_L": (-0.32, 0.0, 0.0),
            "Thigh_R": (-0.22, 0.0, 0.08),
            "Shin_R": (-0.26, 0.0, 0.0),
        }
    elif clip == "spin_kick":
        hit = math.sin(min(max((p - 0.15) / 0.55, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y + 0.12 * hit, 0.0)
        e = {
            "Pelvis": (0.22 * hit, -0.45 + 1.20 * p, -0.24 * hit),
            "Torso": (0.18 * hit, -0.35 + 1.05 * p, -0.16 * hit),
            "Head": (-0.10 * hit, -0.25 * hit, 0.10 * hit),
            "Thigh_R": (1.42 * hit - 0.14, 0.24 * hit, 0.22 * hit),
            "Shin_R": (-0.42 * (1.0 - hit) - 0.08, 0.0, 0.0),
            "Thigh_L": (-0.16 * hit, 0.0, -0.06),
            "Shin_L": (-0.22, 0.0, 0.0),
            "UpperArm_L": (0.68, -0.28, -0.42 * hit - 0.18),
            "Forearm_L": (0.86, 0.0, 0.0),
            "UpperArm_R": (0.42, 0.28, 0.46 * hit + 0.18),
            "Forearm_R": (0.76, 0.0, 0.0),
        }
    elif clip == "sweep_low":
        hit = math.sin(min(max((p - 0.16) / 0.50, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.34 * hit, 0.0)
        e = {
            "Pelvis": (-0.22 * hit, -0.30 + 0.90 * hit, 0.16 * hit),
            "Torso": (-0.28 * hit, -0.20 + 0.65 * hit, 0.10 * hit),
            "Head": (0.20 * hit, -0.20 * hit, 0.0),
            "Thigh_R": (1.18 * hit, 0.32 * hit, 0.28 * hit),
            "Shin_R": (-0.12 - 0.20 * (1.0 - hit), 0.0, 0.0),
            "Thigh_L": (0.58 * hit, 0.0, -0.14),
            "Shin_L": (-1.38 * hit - 0.18, 0.0, 0.0),
            "UpperArm_L": (0.48, -0.20, -0.52 * hit - 0.14),
            "Forearm_L": (0.64, 0.0, 0.0),
            "UpperArm_R": (0.52, 0.20, 0.44 * hit + 0.14),
            "Forearm_R": (0.72, 0.0, 0.0),
        }
    elif clip == "dash_knee":
        surge = math.sin(min(max((p - 0.12) / 0.50, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y + 0.14 * surge, -0.14 * surge)
        e = {
            "Pelvis": (-0.24 * surge, -0.16 * surge, 0.0),
            "Torso": (-0.30 * surge, 0.18 * surge, 0.0),
            "Head": (0.22 * surge, 0.0, 0.0),
            "Thigh_R": (1.52 * surge, 0.0, 0.04),
            "Shin_R": (-1.56 * surge - 0.16, 0.0, 0.0),
            "Thigh_L": (-0.58 * surge, 0.0, -0.06),
            "Shin_L": (-0.42 * surge - 0.14, 0.0, 0.0),
            "UpperArm_L": (0.98 * surge + 0.32, -0.18, -0.20),
            "Forearm_L": (1.06, 0.0, 0.0),
            "UpperArm_R": (-0.34 * surge + 0.38, 0.16, 0.24),
            "Forearm_R": (0.92, 0.0, 0.0),
        }
    elif clip == "overhead_slam":
        wind = min(p / 0.36, 1.0)
        slam = min(max((p - 0.34) / 0.28, 0.0), 1.0)
        down = slam * slam * (3.0 - 2.0 * slam) * (1.0 - min(max((p - 0.72) / 0.28, 0.0), 1.0))
        pelvis_t = (0.0, pelvis_y + 0.10 * wind * (1.0 - slam) - 0.18 * down, -0.08 * down)
        e = {
            "Pelvis": (0.10 * wind - 0.26 * down, 0.0, 0.0),
            "Torso": (0.18 * wind - 0.42 * down, 0.0, 0.0),
            "Head": (-0.12 * wind + 0.26 * down, 0.0, 0.0),
            "UpperArm_R": (2.25 * wind * (1.0 - down) + 0.78 * down, 0.08, 0.22),
            "Forearm_R": (0.48 * (1.0 - down) + 0.20 * down, 0.0, 0.0),
            "UpperArm_L": (2.15 * wind * (1.0 - down) + 0.74 * down, -0.08, -0.22),
            "Forearm_L": (0.50 * (1.0 - down) + 0.22 * down, 0.0, 0.0),
            "Thigh_L": (0.28 + 0.22 * down, 0.0, -0.12),
            "Shin_L": (-0.24 - 0.42 * down, 0.0, 0.0),
            "Thigh_R": (-0.22 - 0.12 * down, 0.0, 0.12),
            "Shin_R": (-0.22 - 0.36 * down, 0.0, 0.0),
        }
    elif clip == "grab_throw":
        reach = math.sin(min(p / 0.40, 1.0) * pi)
        heave = min(max((p - 0.38) / 0.38, 0.0), 1.0)
        pelvis_t = (0.0, pelvis_y - 0.08 * reach + 0.04 * heave, 0.0)
        e = {
            "Pelvis": (-0.14 * reach, -0.30 * reach + 0.65 * heave, 0.0),
            "Torso": (-0.22 * reach + 0.10 * heave, -0.36 * reach + 0.85 * heave, 0.0),
            "Head": (0.12 * reach, -0.30 * heave, 0.0),
            "UpperArm_R": (1.42 * reach + 1.15 * heave, 0.28 - 0.56 * heave, 0.22),
            "Forearm_R": (0.72 * reach + 0.48 * heave, 0.0, 0.0),
            "UpperArm_L": (1.38 * reach + 1.10 * heave, -0.28 + 0.48 * heave, -0.22),
            "Forearm_L": (0.74 * reach + 0.52 * heave, 0.0, 0.0),
            "Thigh_L": (0.30, 0.0, -0.12),
            "Shin_L": (-0.42, 0.0, 0.0),
            "Thigh_R": (-0.24, 0.0, 0.12),
            "Shin_R": (-0.34, 0.0, 0.0),
        }
    elif clip == "spin_slash":
        sw = p * p * (3.0 - 2.0 * p)
        pelvis_t = (0.0, pelvis_y - 0.05 + 0.06 * math.sin(p * pi), 0.0)
        e = {
            "Pelvis": (-0.10, -0.75 + 1.60 * sw, 0.08 * math.sin(p * pi)),
            "Torso": (-0.16, -0.90 + 1.90 * sw, 0.10 * math.sin(p * pi)),
            "Head": (0.06, 0.30 - 0.60 * sw, 0.0),
            "UpperArm_R": (1.32, 0.86 - 1.72 * sw, 0.44),
            "Forearm_R": (0.24, 0.0, 0.0),
            "UpperArm_L": (0.92, -0.52 + 0.90 * sw, -0.36),
            "Forearm_L": (0.58, 0.0, 0.0),
            "Thigh_L": (0.28, 0.0, -0.10),
            "Shin_L": (-0.34, 0.0, 0.0),
            "Thigh_R": (-0.24, 0.0, 0.10),
            "Shin_R": (-0.28, 0.0, 0.0),
        }
    elif clip == "dash_slash":
        lunge = math.sin(min(max((p - 0.10) / 0.55, 0.0), 1.0) * pi)
        sw = p * p * (3.0 - 2.0 * p)
        pelvis_t = (0.0, pelvis_y - 0.12 * lunge, -0.16 * lunge)
        e = {
            "Pelvis": (-0.22 * lunge, -0.40 + 0.92 * sw, 0.0),
            "Torso": (-0.30 * lunge, -0.52 + 1.18 * sw, 0.0),
            "Head": (0.22 * lunge, -0.24 * sw, 0.0),
            "UpperArm_R": (1.24 + 0.32 * lunge, 0.68 - 1.48 * sw, 0.32),
            "Forearm_R": (0.18 + 0.24 * (1.0 - sw), 0.0, 0.0),
            "UpperArm_L": (0.54, -0.32, -0.34),
            "Forearm_L": (0.72, 0.0, 0.0),
            "Thigh_L": (0.48 * lunge + 0.16, 0.0, -0.08),
            "Shin_L": (-0.54 * lunge - 0.18, 0.0, 0.0),
            "Thigh_R": (-0.42 * lunge - 0.14, 0.0, 0.08),
            "Shin_R": (-0.32, 0.0, 0.0),
        }
    elif clip == "occult_palm_slash":
        sw = p * p * (3.0 - 2.0 * p)
        pelvis_t = (0.0, pelvis_y + 0.22 + 0.04 * math.sin(p * pi), 0.0)
        e = {
            "Pelvis": (-0.06, -0.34 + 0.72 * sw, 0.0),
            "Torso": (-0.10, -0.44 + 0.92 * sw, 0.0),
            "Head": (0.06, -0.20 * sw, 0.0),
            "UpperArm_L": (1.38, -0.68 + 1.32 * sw, -0.34),
            "Forearm_L": (0.28 + 0.20 * (1.0 - sw), 0.0, 0.0),
            "UpperArm_R": (1.10, 0.26, 0.22),
            "Forearm_R": (0.98, 0.0, 0.0),
            "Thigh_L": (-0.22, 0.0, -0.10),
            "Shin_L": (-0.54, 0.0, 0.0),
            "Thigh_R": (-0.22, 0.0, 0.10),
            "Shin_R": (-0.54, 0.0, 0.0),
        }
    elif clip in ("occult_whip_arc", "tentacle_whip"):
        arc = math.sin(min(max((p - 0.15) / 0.55, 0.0), 1.0) * pi)
        sw = p * p * (3.0 - 2.0 * p)
        pelvis_t = (0.0, pelvis_y + 0.14 * arc, 0.0)
        e = {
            "Pelvis": (0.08 - 0.24 * arc, -0.48 + 0.98 * sw, 0.08 * arc),
            "Torso": (0.14 - 0.34 * arc, -0.62 + 1.24 * sw, 0.12 * arc),
            "Head": (-0.10 + 0.18 * arc, -0.24 * sw, 0.0),
            "UpperArm_R": (1.46 + 0.36 * arc, 0.78 - 1.56 * sw, 0.44),
            "Forearm_R": (0.22 + 0.26 * (1.0 - arc), 0.0, 0.0),
            "UpperArm_L": (1.18 + 0.22 * arc, -0.42 + 0.56 * sw, -0.48),
            "Forearm_L": (0.48, 0.0, 0.0),
            "Thigh_L": (0.20, 0.0, -0.10),
            "Shin_L": (-0.36, 0.0, 0.0),
            "Thigh_R": (-0.18, 0.0, 0.10),
            "Shin_R": (-0.32, 0.0, 0.0),
        }
    elif clip in ("cast_wave", "cast_rune"):
        cast = math.sin(min(max((p - 0.20) / 0.50, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y + 0.24 + 0.06 * cast, 0.0)
        e = {
            "Pelvis": (-0.08 * cast, 0.12 if clip == "cast_rune" else 0.0, 0.0),
            "Torso": (0.12 - 0.26 * cast, 0.18 if clip == "cast_rune" else 0.0, 0.0),
            "Head": (-0.10 + 0.16 * cast, 0.0, 0.0),
            "UpperArm_L": (1.48 + 0.24 * cast, -0.34 + 0.52 * cast, -0.44 + 0.32 * cast),
            "Forearm_L": (0.42 - 0.22 * cast, 0.0, 0.0),
            "UpperArm_R": (1.36 + 0.30 * cast, 0.34 - 0.52 * cast, 0.44 - 0.32 * cast),
            "Forearm_R": (0.58 - 0.28 * cast, 0.0, 0.0),
            "Thigh_L": (-0.24, 0.0, -0.10),
            "Shin_L": (-0.52, 0.0, 0.0),
            "Thigh_R": (-0.24, 0.0, 0.10),
            "Shin_R": (-0.52, 0.0, 0.0),
        }
    elif clip == "sans_shoulder_ram":
        ram = math.sin(min(max((p - 0.14) / 0.52, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.10 * ram, -0.18 * ram)
        e = {
            "Pelvis": (-0.16 * ram, -0.48 * ram, 0.12 * ram),
            "Torso": (-0.24 * ram, -0.64 * ram, 0.18 * ram),
            "Head": (0.14 * ram, 0.44 * ram, -0.10 * ram),
            "UpperArm_R": (0.94, 0.42, 0.32),
            "Forearm_R": (1.36, 0.0, 0.0),
            "UpperArm_L": (0.52 - 0.24 * ram, -0.18, -0.30),
            "Forearm_L": (1.04, 0.0, 0.0),
            "Thigh_L": (0.44 * ram + 0.18, 0.0, -0.12),
            "Shin_L": (-0.52 * ram - 0.22, 0.0, 0.0),
            "Thigh_R": (-0.36 * ram - 0.16, 0.0, 0.12),
            "Shin_R": (-0.28, 0.0, 0.0),
        }
    elif clip == "sans_bone_upper":
        hit = math.sin(min(max((p - 0.18) / 0.48, 0.0), 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.14 * (1.0 - hit) + 0.18 * hit, 0.0)
        e = {
            "Pelvis": (-0.16 * hit, 0.48 * hit - 0.24, 0.0),
            "Torso": (-0.26 * hit, 0.56 * hit - 0.28, -0.10 * hit),
            "Head": (-0.14 * hit, -0.22 * hit, 0.0),
            "UpperArm_R": (0.28 + 2.18 * hit, 0.12 * hit, 0.22),
            "Forearm_R": (0.98 * (1.0 - hit) + 0.24 * hit, 0.0, 0.0),
            "UpperArm_L": (0.52 - 0.26 * hit, -0.18, -0.28),
            "Forearm_L": (0.98, 0.0, 0.0),
            "Thigh_R": (0.74 * hit, 0.0, 0.06),
            "Shin_R": (-0.36 - 0.68 * hit, 0.0, 0.0),
            "Thigh_L": (-0.24 * hit, 0.0, -0.06),
            "Shin_L": (-0.24, 0.0, 0.0),
        }
    return pelvis_t, e


def _sample_fighter_pose(
    fighter_id: str, clip: str, p: float
) -> tuple[tuple[float, float, float] | None, dict[str, tuple[float, float, float]]]:
    """Return weapon- and archetype-matched poses for each official fighter."""
    tau = math.tau
    pi = math.pi
    pelvis_y = JOINTS[JOINT_INDEX["Pelvis"]]["t"][1]
    b = math.sin(p * tau)

    # Fighter-specific core states so every roster fighter has unmistakable combat identity.
    if fighter_id == "aledez":
        # Gun Kata / Plasma Pistol: side-angled aiming stance, agile sprint, quick pistol shot
        if clip == "idle":
            return (0.0, pelvis_y - 0.02 + b * 0.02, 0.0), {
                "Pelvis": (-0.02, 0.34 + b * 0.04, 0.0),
                "Torso": (-0.03 + b * 0.02, 0.30 + b * 0.03, 0.0),
                "Head": (-b * 0.03, -0.46 - b * 0.03, 0.02),
                "UpperArm_R": (1.42 + b * 0.05, 0.06, 0.04),
                "Forearm_R": (0.18 + b * 0.03, 0.0, 0.0),
                "Hand_R": (0.06, 0.0, 0.0),
                "UpperArm_L": (0.96 - b * 0.04, -0.34, -0.18),
                "Forearm_L": (0.92 + b * 0.04, 0.0, 0.0),
                "Hand_L": (0.05, 0.0, -0.06),
                "Thigh_L": (0.24, 0.0, -0.08),
                "Shin_L": (-0.26, 0.0, 0.0),
                "Foot_L": (0.04, 0.0, 0.0),
                "Thigh_R": (-0.22, 0.0, 0.08),
                "Shin_R": (-0.20, 0.0, 0.0),
                "Foot_R": (0.04, 0.0, 0.0),
            }
        if clip == "attack":
            return _sample_pose("gun_shot", p)
        if clip == "block":
            return (0.0, pelvis_y - 0.06 + b * 0.01, 0.0), {
                "Pelvis": (-0.06, 0.24, 0.0),
                "Torso": (-0.10, 0.22, 0.0),
                "Head": (0.10, -0.24, 0.0),
                "UpperArm_L": (1.36, -0.42, -0.14),
                "Forearm_L": (1.42, 0.0, 0.0),
                "UpperArm_R": (1.12, 0.22, 0.16),
                "Forearm_R": (1.18, 0.0, 0.0),
                "Thigh_L": (0.28, 0.0, -0.08),
                "Shin_L": (-0.38, 0.0, 0.0),
                "Thigh_R": (-0.22, 0.0, 0.08),
                "Shin_R": (-0.32, 0.0, 0.0),
            }
        if clip == "run":
            ang = p * tau
            s = math.sin(ang)
            c = math.cos(ang)
            return (0.0, pelvis_y + abs(c) * 0.05 - 0.03, 0.0), {
                "Pelvis": (-0.16, -s * 0.12 + 0.14, s * 0.03),
                "Torso": (-0.18, s * 0.16 + 0.16, -s * 0.04),
                "Head": (0.20, -0.16, 0.0),
                "UpperArm_R": (1.18 + s * 0.22, 0.08, 0.10),
                "Forearm_R": (0.34, 0.0, 0.0),
                "UpperArm_L": (-s * 0.68, -0.08, -0.18),
                "Forearm_L": (0.78 + max(0.0, -s) * 0.38, 0.0, 0.0),
                "Thigh_L": (s * 0.86, 0.0, 0.0),
                "Shin_L": (-max(0.08, math.sin(ang - 1.1) * 0.96 + 0.36), 0.0, 0.0),
                "Foot_L": (0.12 * s, 0.0, 0.0),
                "Thigh_R": (-s * 0.86, 0.0, 0.0),
                "Shin_R": (-max(0.08, math.sin(ang + pi - 1.1) * 0.96 + 0.36), 0.0, 0.0),
                "Foot_R": (-0.12 * s, 0.0, 0.0),
            }

    elif fighter_id == "sonny_sawjer":
        # Chainsaw Rushdown: hunched two-handed chainsaw stance, aggressive saw charge, ripping attack
        if clip == "idle":
            rev = math.sin(p * tau * 2.0) * 0.03
            return (0.0, pelvis_y - 0.07 + b * 0.02, 0.0), {
                "Pelvis": (-0.12, -0.18 + b * 0.05, 0.0),
                "Torso": (-0.20 + rev, -0.14 + b * 0.04, 0.04),
                "Head": (0.18 - b * 0.03, 0.20, -0.04),
                "UpperArm_R": (0.52 + rev, 0.18, 0.24),
                "Forearm_R": (0.72 + rev, 0.0, 0.0),
                "Hand_R": (0.16, 0.0, 0.08),
                "UpperArm_L": (0.88 - rev, -0.52, -0.10),
                "Forearm_L": (0.94 + rev, 0.0, 0.0),
                "Hand_L": (0.12, 0.0, -0.08),
                "Thigh_L": (0.30, 0.0, -0.12),
                "Shin_L": (-0.42, 0.0, 0.0),
                "Foot_L": (0.06, 0.0, 0.0),
                "Thigh_R": (-0.24, 0.0, 0.12),
                "Shin_R": (-0.36, 0.0, 0.0),
                "Foot_R": (0.06, 0.0, 0.0),
            }
        if clip == "attack":
            return _sample_pose("chainsaw_rip", p)
        if clip == "block":
            return (0.0, pelvis_y - 0.11 + b * 0.015, 0.0), {
                "Pelvis": (-0.14, -0.12, 0.0),
                "Torso": (-0.22, -0.14, 0.04),
                "Head": (0.20, 0.12, 0.0),
                "UpperArm_R": (1.08, 0.34, 0.28),
                "Forearm_R": (1.10, 0.0, 0.0),
                "UpperArm_L": (1.24, -0.46, -0.16),
                "Forearm_L": (1.28, 0.0, 0.0),
                "Thigh_L": (0.34, 0.0, -0.14),
                "Shin_L": (-0.50, 0.0, 0.0),
                "Thigh_R": (-0.26, 0.0, 0.14),
                "Shin_R": (-0.44, 0.0, 0.0),
            }
        if clip == "run":
            ang = p * tau
            s = math.sin(ang)
            c = math.cos(ang)
            return (0.0, pelvis_y - 0.06 + abs(c) * 0.05, 0.0), {
                "Pelvis": (-0.22, -s * 0.14, s * 0.05),
                "Torso": (-0.28, s * 0.16 - 0.10, -s * 0.05),
                "Head": (0.28, 0.08, 0.0),
                "UpperArm_R": (0.64 + s * 0.18, 0.20, 0.26),
                "Forearm_R": (0.68, 0.0, 0.0),
                "UpperArm_L": (0.86 - s * 0.18, -0.44, -0.12),
                "Forearm_L": (0.88, 0.0, 0.0),
                "Thigh_L": (s * 0.78, 0.0, -0.06),
                "Shin_L": (-max(0.12, math.sin(ang - 1.1) * 0.88 + 0.38), 0.0, 0.0),
                "Foot_L": (0.10 * s, 0.0, 0.0),
                "Thigh_R": (-s * 0.78, 0.0, 0.06),
                "Shin_R": (-max(0.12, math.sin(ang + pi - 1.1) * 0.88 + 0.38), 0.0, 0.0),
                "Foot_R": (-0.10 * s, 0.0, 0.0),
            }

    elif fighter_id == "manuelito":
        # Occult Bruiser / Grimoire: levitating stance, hovering glide run, occult palm slash attack
        if clip == "idle":
            hover = math.sin(p * tau) * 0.05
            return (0.0, pelvis_y + 0.24 + hover, 0.0), {
                "Pelvis": (-0.06, 0.06 + b * 0.04, 0.02 * b),
                "Torso": (0.06 + b * 0.03, -0.08, -0.02 * b),
                "Head": (-0.06 - b * 0.03, 0.06, 0.0),
                "UpperArm_R": (1.06 + b * 0.05, 0.26, 0.28),
                "Forearm_R": (1.12 - b * 0.04, 0.0, 0.0),
                "Hand_R": (0.12, 0.0, 0.08),
                "UpperArm_L": (1.28 - b * 0.06, -0.30, -0.34),
                "Forearm_L": (0.48 + b * 0.06, 0.0, 0.0),
                "Hand_L": (0.16, 0.0, -0.10),
                "Thigh_L": (-0.24, 0.0, -0.10),
                "Shin_L": (-0.58, 0.0, 0.0),
                "Foot_L": (0.14, 0.0, 0.0),
                "Thigh_R": (-0.18, 0.0, 0.10),
                "Shin_R": (-0.48, 0.0, 0.0),
                "Foot_R": (0.14, 0.0, 0.0),
            }
        if clip == "attack":
            return _sample_pose("occult_palm_slash", p)
        if clip == "run":
            hover = math.sin(p * tau) * 0.04
            return (0.0, pelvis_y + 0.26 + hover, 0.0), {
                "Pelvis": (-0.22, 0.0, 0.0),
                "Torso": (-0.24, 0.0, 0.0),
                "Head": (0.24, 0.0, 0.0),
                "UpperArm_R": (0.96, 0.28, 0.34),
                "Forearm_R": (0.86, 0.0, 0.0),
                "UpperArm_L": (0.82, -0.32, -0.44),
                "Forearm_L": (0.44, 0.0, 0.0),
                "Thigh_L": (-0.34, 0.0, -0.08),
                "Shin_L": (-0.64, 0.0, 0.0),
                "Thigh_R": (-0.22, 0.0, 0.08),
                "Shin_R": (-0.50, 0.0, 0.0),
            }
        if clip == "block":
            return (0.0, pelvis_y + 0.20 + b * 0.02, 0.0), {
                "Pelvis": (-0.04, 0.0, 0.0),
                "Torso": (0.08, 0.0, 0.0),
                "Head": (-0.04, 0.0, 0.0),
                "UpperArm_L": (1.42, -0.46, -0.10),
                "Forearm_L": (1.16, 0.0, 0.0),
                "UpperArm_R": (1.42, 0.46, 0.10),
                "Forearm_R": (1.16, 0.0, 0.0),
                "Thigh_L": (-0.20, 0.0, -0.10),
                "Shin_L": (-0.52, 0.0, 0.0),
                "Thigh_R": (-0.20, 0.0, 0.10),
                "Shin_R": (-0.52, 0.0, 0.0),
            }

    elif fighter_id == "sansqlv_awakened":
        # Samurai Bone-Blade Bruiser: iaido diagonal blade stance, low predatory sprint, sweeping cleave
        if clip == "idle":
            return (0.0, pelvis_y - 0.05 + b * 0.02, 0.0), {
                "Pelvis": (-0.08, -0.28 + b * 0.04, 0.0),
                "Torso": (-0.10 + b * 0.02, -0.24 + b * 0.03, 0.0),
                "Head": (0.08 - b * 0.02, 0.36, 0.0),
                "UpperArm_R": (0.86 + b * 0.05, 0.42, 0.30),
                "Forearm_R": (0.48 + b * 0.04, 0.0, 0.0),
                "Hand_R": (0.14, 0.0, -0.06),
                "UpperArm_L": (0.92 - b * 0.04, -0.44, -0.20),
                "Forearm_L": (1.06, 0.0, 0.0),
                "Hand_L": (0.08, 0.0, 0.06),
                "Thigh_L": (0.28, 0.0, -0.10),
                "Shin_L": (-0.36, 0.0, 0.0),
                "Foot_L": (0.04, 0.0, 0.0),
                "Thigh_R": (-0.26, 0.0, 0.10),
                "Shin_R": (-0.30, 0.0, 0.0),
                "Foot_R": (0.04, 0.0, 0.0),
            }
        if clip == "attack":
            return _sample_pose("slash_h", p)
        if clip == "block":
            return (0.0, pelvis_y - 0.09 + b * 0.015, 0.0), {
                "Pelvis": (-0.10, -0.20, 0.0),
                "Torso": (-0.14, -0.22, 0.0),
                "Head": (0.12, 0.24, 0.0),
                "UpperArm_R": (1.46, 0.50, 0.16),
                "Forearm_R": (0.96, 0.0, 0.0),
                "UpperArm_L": (1.28, -0.36, -0.18),
                "Forearm_L": (1.32, 0.0, 0.0),
                "Thigh_L": (0.32, 0.0, -0.12),
                "Shin_L": (-0.46, 0.0, 0.0),
                "Thigh_R": (-0.26, 0.0, 0.12),
                "Shin_R": (-0.40, 0.0, 0.0),
            }

    elif fighter_id == "sansqlv":
        # Grounded Street Grappler: wide heavy stance, powerful hook attack, fortified wall guard
        if clip == "idle":
            return (0.0, pelvis_y - 0.09 + b * 0.022, 0.0), {
                "Pelvis": (-0.10, 0.08 + b * 0.04, 0.0),
                "Torso": (-0.16 + b * 0.03, 0.06, 0.0),
                "Head": (0.14 - b * 0.03, -0.08, 0.0),
                "UpperArm_L": (0.82 + b * 0.05, -0.24, -0.34),
                "Forearm_L": (0.96 + b * 0.04, 0.0, 0.0),
                "Hand_L": (0.10, 0.0, -0.08),
                "UpperArm_R": (0.76 - b * 0.05, 0.24, 0.34),
                "Forearm_R": (0.92 - b * 0.04, 0.0, 0.0),
                "Hand_R": (0.10, 0.0, 0.08),
                "Thigh_L": (0.28, 0.0, -0.16),
                "Shin_L": (-0.46, 0.0, 0.0),
                "Foot_L": (0.06, 0.0, 0.0),
                "Thigh_R": (-0.18, 0.0, 0.16),
                "Shin_R": (-0.42, 0.0, 0.0),
                "Foot_R": (0.06, 0.0, 0.0),
            }
        if clip == "attack":
            return _sample_pose("hook_l", p)

    elif fighter_id == "dazz":
        # Chaotic Acrobatic Rushdown: bouncy wide-bobbing low guard, spinning kick/lunge attack
        if clip == "idle":
            bob = math.sin(p * tau * 2.0) * 0.04
            return (0.0, pelvis_y - 0.05 + bob, 0.0), {
                "Pelvis": (-0.08, -0.22 + b * 0.10, 0.04 * b),
                "Torso": (-0.12 + b * 0.04, -0.18 + b * 0.08, -0.05 * b),
                "Head": (0.10 - b * 0.04, 0.26 - b * 0.06, 0.04 * b),
                "UpperArm_L": (0.58 + b * 0.12, -0.20, -0.38),
                "Forearm_L": (1.28 + b * 0.08, 0.0, 0.0),
                "Hand_L": (0.12, 0.0, -0.06),
                "UpperArm_R": (0.92 - b * 0.12, 0.24, 0.30),
                "Forearm_R": (1.36 - b * 0.08, 0.0, 0.0),
                "Hand_R": (0.12, 0.0, 0.06),
                "Thigh_L": (0.24, 0.0, -0.12),
                "Shin_L": (-0.34, 0.0, 0.0),
                "Foot_L": (0.06, 0.0, 0.0),
                "Thigh_R": (-0.22, 0.0, 0.12),
                "Shin_R": (-0.30, 0.0, 0.0),
                "Foot_R": (0.06, 0.0, 0.0),
            }
        if clip == "attack":
            return _sample_pose("spin_kick", p)

    elif fighter_id == "nastysean":
        # Counter-Striker Boxer: tight high-guard orthodox boxing stance, sharp counter-hook attack
        if clip == "idle":
            return (0.0, pelvis_y - 0.03 + b * 0.025, 0.0), {
                "Pelvis": (-0.06, 0.22 + b * 0.05, 0.0),
                "Torso": (-0.10 + b * 0.03, 0.18 + b * 0.04, 0.0),
                "Head": (0.10 - b * 0.03, -0.26 - b * 0.04, 0.02 * b),
                "UpperArm_L": (0.98 + b * 0.06, -0.24, -0.14),
                "Forearm_L": (1.46 + b * 0.05, 0.0, 0.0),
                "Hand_L": (0.08, 0.0, -0.04),
                "UpperArm_R": (0.88 - b * 0.06, 0.24, 0.14),
                "Forearm_R": (1.44 - b * 0.05, 0.0, 0.0),
                "Hand_R": (0.08, 0.0, 0.04),
                "Thigh_L": (0.22, 0.0, -0.07),
                "Shin_L": (-0.28, 0.0, 0.0),
                "Foot_L": (0.04, 0.0, 0.0),
                "Thigh_R": (-0.18, 0.0, 0.07),
                "Shin_R": (-0.24, 0.0, 0.0),
                "Foot_R": (0.04, 0.0, 0.0),
            }
        if clip == "attack":
            return _sample_pose("hook_r", p)

    return _sample_pose(clip, p)


def discover_fighter_signature_clips(fighter_id: str, project_root: Path | None = None) -> list[str]:
    """Return ordered list of non-core signature move clips from resources/fighters/<fighter_id>.tres + profile."""
    profile = FIGHTER_PROFILES.get(fighter_id, {})
    ordered: list[str] = []
    seen: set[str] = set()

    def _add(name: str) -> None:
        clean = name.strip().lower()
        if not clean or clean in CORE_STATE_ALIASES or clean == "hit_flinch_upper":
            return
        if clean not in seen:
            seen.add(clean)
            ordered.append(clean)

    for clip in profile.get("signature_clips", []):
        _add(str(clip))

    root = project_root if project_root is not None else Path(__file__).resolve().parent.parent
    tres_path = root / "resources" / "fighters" / f"{fighter_id}.tres"
    if tres_path.is_file():
        text = tres_path.read_text(encoding="utf-8")
        for match in re.finditer(r'^anim\s*=\s*"([^"]+)"', text, flags=re.MULTILINE):
            _add(match.group(1))

    return ordered


def get_fighter_clip_specs(fighter_id: str, project_root: Path | None = None) -> list[tuple[str, float, int]]:
    """Build complete list of (clip_name, duration, num_keys) for a fighter pack."""
    specs: list[tuple[str, float, int]] = [
        ("idle", 1.2, 13),
        ("run", 0.6, 13),
        ("attack", 0.5, 11),
        ("block", 0.6, 9),
        ("hit", 0.4, 9),
        ("jump", 0.6, 11),
        ("overdrive", 0.8, 13),
        ("ko", 0.8, 13),
        ("hit_flinch_upper", 0.35, 7),
    ]
    for sig_clip in discover_fighter_signature_clips(fighter_id, project_root):
        dur, keys = SIGNATURE_CLIP_TIMING.get(sig_clip, (0.55, 11))
        specs.append((sig_clip, dur, keys))
    return specs


CLIP_SPECS: list[tuple[str, float, int]] = [
    ("idle", 1.2, 13),
    ("run", 0.6, 13),
    ("attack", 0.5, 11),
    ("block", 0.6, 9),
    ("hit", 0.4, 9),
    ("jump", 0.6, 11),
    ("overdrive", 0.8, 13),
    ("ko", 0.8, 13),
    ("hit_flinch_upper", 0.35, 7),
    ("jab_l", 0.4, 9),
    ("jab_r", 0.4, 9),
    ("uppercut", 0.55, 11),
    ("kick_high", 0.55, 11),
    ("slash_h", 0.5, 11),
    ("gun_shot", 0.45, 9),
    ("occult_nova", 0.7, 13),
    ("sans_quake_slam", 0.7, 13),
    ("chainsaw_rip", 0.6, 11),
]


def _build_glb_for_clips(
    scene_name: str,
    clip_specs: list[tuple[str, float, int]],
    sample_fn: Any,
) -> bytes:
    """Build and return complete glTF 2.0 binary GLB bytes on the canonical 16-joint skeleton."""
    bin_buf = bytearray()
    buffer_views: list[dict[str, Any]] = []
    accessors: list[dict[str, Any]] = []

    def add_buffer_view(raw: bytes, target: int | None = None) -> int:
        while len(bin_buf) % 4 != 0:
            bin_buf.append(0)
        offset = len(bin_buf)
        bin_buf.extend(raw)
        bv: dict[str, Any] = {
            "buffer": 0,
            "byteOffset": offset,
            "byteLength": len(raw),
        }
        if target is not None:
            bv["target"] = target
        idx = len(buffer_views)
        buffer_views.append(bv)
        return idx

    def add_accessor(
        bv_idx: int,
        comp_type: int,
        count: int,
        acc_type: str,
        min_v: list[float] | None = None,
        max_v: list[float] | None = None,
    ) -> int:
        acc: dict[str, Any] = {
            "bufferView": bv_idx,
            "componentType": comp_type,
            "count": count,
            "type": acc_type,
        }
        if min_v is not None:
            acc["min"] = min_v
        if max_v is not None:
            acc["max"] = max_v
        idx = len(accessors)
        accessors.append(acc)
        return idx

    # Minimal 1-triangle skinned mesh so Godot glTF importer creates a real Skeleton3D for retargeting
    positions = struct.pack("<9f", 0.0, 0.0, 0.0, 0.001, 0.0, 0.0, 0.0, 0.001, 0.0)
    normals = struct.pack("<9f", 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0)
    joints_0 = struct.pack("<12H", 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0)
    weights_0 = struct.pack("<12f", 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0)
    indices = struct.pack("<3H", 0, 1, 2)

    pos_acc = add_accessor(add_buffer_view(positions, 34962), 5126, 3, "VEC3", [0.0, 0.0, 0.0], [0.001, 0.001, 0.0])
    nrm_acc = add_accessor(add_buffer_view(normals, 34962), 5126, 3, "VEC3")
    jnt_acc = add_accessor(add_buffer_view(joints_0, 34962), 5123, 3, "VEC4")
    wgt_acc = add_accessor(add_buffer_view(weights_0, 34962), 5126, 3, "VEC4")
    idx_acc = add_accessor(add_buffer_view(indices, 34963), 5123, 3, "SCALAR")

    # Inverse bind matrices for 16 joints (column-major 4x4)
    world_pos = _compute_world_positions()
    ibm_raw = bytearray()
    for wx, wy, wz in world_pos:
        ibm_raw.extend(
            struct.pack(
                "<16f",
                1.0,
                0.0,
                0.0,
                0.0,
                0.0,
                1.0,
                0.0,
                0.0,
                0.0,
                0.0,
                1.0,
                0.0,
                -wx,
                -wy,
                -wz,
                1.0,
            )
        )
    ibm_acc = add_accessor(add_buffer_view(bytes(ibm_raw)), 5126, len(JOINTS), "MAT4")

    # Nodes
    children_map: dict[int, list[int]] = {}
    for i, j in enumerate(JOINTS):
        p = j["parent"]
        if p >= 0:
            children_map.setdefault(p, []).append(i)

    nodes: list[dict[str, Any]] = []
    for i, j in enumerate(JOINTS):
        node: dict[str, Any] = {
            "name": j["name"],
            "translation": list(j["t"]),
            "rotation": [0.0, 0.0, 0.0, 1.0],
        }
        if i in children_map:
            node["children"] = children_map[i]
        nodes.append(node)

    mesh_node_idx = len(nodes)
    nodes.append(
        {
            "name": "HumanoidAnimRig_Mesh",
            "mesh": 0,
            "skin": 0,
        }
    )

    # Animations
    animations: list[dict[str, Any]] = []
    for clip_name, duration, num_keys in clip_specs:
        times = [duration * i / float(num_keys - 1) for i in range(num_keys)]
        time_raw = struct.pack(f"<{num_keys}f", *times)
        time_acc = add_accessor(
            add_buffer_view(time_raw),
            5126,
            num_keys,
            "SCALAR",
            [times[0]],
            [times[-1]],
        )

        # Sample all frames
        pelvis_translations: list[tuple[float, float, float]] = []
        bone_quats: dict[str, list[tuple[float, float, float, float]]] = {}
        for k in range(num_keys):
            p = k / float(num_keys - 1)
            pt, eulers = sample_fn(clip_name, p)
            if pt is not None:
                pelvis_translations.append(pt)
            for bname, (rx, ry, rz) in eulers.items():
                bone_quats.setdefault(bname, []).append(euler_xyz_to_quat(rx, ry, rz))

        samplers: list[dict[str, Any]] = []
        channels: list[dict[str, Any]] = []

        if len(pelvis_translations) == num_keys:
            flat_t = [c for v in pelvis_translations for c in v]
            t_raw = struct.pack(f"<{len(flat_t)}f", *flat_t)
            t_acc = add_accessor(add_buffer_view(t_raw), 5126, num_keys, "VEC3")
            s_idx = len(samplers)
            samplers.append({"input": time_acc, "interpolation": "LINEAR", "output": t_acc})
            channels.append(
                {
                    "sampler": s_idx,
                    "target": {"node": JOINT_INDEX["Pelvis"], "path": "translation"},
                }
            )

        for bname, qlist in bone_quats.items():
            if len(qlist) != num_keys:
                continue
            flat_q = [c for q in qlist for c in q]
            q_raw = struct.pack(f"<{len(flat_q)}f", *flat_q)
            q_acc = add_accessor(add_buffer_view(q_raw), 5126, num_keys, "VEC4")
            s_idx = len(samplers)
            samplers.append({"input": time_acc, "interpolation": "LINEAR", "output": q_acc})
            channels.append(
                {
                    "sampler": s_idx,
                    "target": {"node": JOINT_INDEX[bname], "path": "rotation"},
                }
            )

        animations.append(
            {
                "name": clip_name,
                "channels": channels,
                "samplers": samplers,
            }
        )

    while len(bin_buf) % 4 != 0:
        bin_buf.append(0)

    gltf: dict[str, Any] = {
        "asset": {
            "version": "2.0",
            "generator": "SIAG-3D-Asset-Forge Humanoid Animation Pack Builder",
        },
        "scene": 0,
        "scenes": [{"name": scene_name, "nodes": [0, mesh_node_idx]}],
        "nodes": nodes,
        "meshes": [
            {
                "name": "HumanoidAnimRig_Mesh",
                "primitives": [
                    {
                        "attributes": {
                            "POSITION": pos_acc,
                            "NORMAL": nrm_acc,
                            "JOINTS_0": jnt_acc,
                            "WEIGHTS_0": wgt_acc,
                        },
                        "indices": idx_acc,
                    }
                ],
            }
        ],
        "skins": [
            {
                "name": "HumanoidCombat_Skin",
                "inverseBindMatrices": ibm_acc,
                "skeleton": 0,
                "joints": list(range(len(JOINTS))),
            }
        ],
        "animations": animations,
        "buffers": [{"byteLength": len(bin_buf)}],
        "bufferViews": buffer_views,
        "accessors": accessors,
    }

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_buf)
    header = struct.pack("<4sII", b"glTF", 2, total_len)
    json_chunk = struct.pack("<I4s", len(json_bytes), b"JSON") + json_bytes
    bin_chunk = struct.pack("<I4s", len(bin_buf), b"BIN\x00") + bytes(bin_buf)
    return header + json_chunk + bin_chunk


def build_humanoid_animation_pack_glb() -> bytes:
    """Build and return the complete binary GLB bytes for the shared humanoid animation pack."""
    return _build_glb_for_clips("humanoid_combat_pack", CLIP_SPECS, _sample_pose)


def build_fighter_animation_pack_glb(fighter_id: str, project_root: Path | None = None) -> bytes:
    """Build and return binary GLB bytes for a specific fighter's weapon-matched animation pack."""
    clean_id = fighter_id.strip().lower()
    specs = get_fighter_clip_specs(clean_id, project_root)
    return _build_glb_for_clips(
        f"{clean_id}_anims",
        specs,
        lambda clip_name, p: _sample_fighter_pose(clean_id, clip_name, p),
    )


def _build_animation_library_import_text(dest_rel: str) -> str:
    """Build a Godot 4.8 animation_library .glb.import file matching import_studio_bundle.py."""
    retarget_node_block = (
        '"nodes": {\n'
        '"PATH:Skeleton3D": {\n'
        '"retarget/bone_map": Resource("res://resources/rigs/humanoid_bone_map.tres"),\n'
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
    return "\n".join(lines)


def export_via_blender_hook(
    fighter_id: str,
    glb_path: Path,
    blender_hook: Path,
    blender_bin: str = "blender",
) -> Path:
    """Invoke an optional headless Blender export script targeting the canonical 16-joint hierarchy."""
    exe = shutil.which(blender_bin)
    if exe is None:
        raise FileNotFoundError(f"Blender executable '{blender_bin}' not found in PATH")
    if not blender_hook.is_file():
        raise FileNotFoundError(f"Blender hook script not found: {blender_hook}")
    cmd = [
        exe,
        "--background",
        "--python-exit-code",
        "1",
        "--python",
        str(blender_hook),
        "--",
        "--fighter",
        fighter_id,
        "--out",
        str(glb_path),
        "--joints",
        ",".join(j["name"] for j in JOINTS),
    ]
    subprocess.run(cmd, check=True)
    if not glb_path.is_file() or glb_path.stat().st_size < 20:
        raise RuntimeError(f"Blender hook did not produce a valid GLB at {glb_path}")
    return glb_path


def write_pack(out_dir: Path) -> Path:
    out_dir.mkdir(parents=True, exist_ok=True)
    glb_path = out_dir / "humanoid_combat_pack.glb"
    glb_bytes = build_humanoid_animation_pack_glb()
    glb_path.write_bytes(glb_bytes)

    clip_names = [name for name, _, _ in CLIP_SPECS]
    now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    asset_meta = {
        "asset_id": "humanoid_combat_pack",
        "display_name": "Shared Humanoid Combat Animation Pack",
        "asset_type": "animation_pack",
        "coord_system": "Y-Up, -Z Forward",
        "unit_scale": "1 unit = 1 meter",
        "normal_format": "OpenGL +Y",
        "skeleton_profile": "SkeletonProfileHumanoid",
        "bone_map": "res://resources/rigs/humanoid_bone_map.tres",
        "joint_count": len(JOINTS),
        "joints": [j["name"] for j in JOINTS],
        "animation_count": len(clip_names),
        "animations": clip_names,
        "required_states": list(STATE_NAMES),
        "generated_at": now_iso,
    }
    (out_dir / "asset_meta.json").write_text(json.dumps(asset_meta, indent=2) + "\n", encoding="utf-8")

    manifest = {
        "schema_version": 1,
        "source_app": "SIAG-3D-Asset-Forge",
        "project": "The Slaughter~out!?",
        "target_engine": "Godot 4.8",
        "asset_id": "humanoid_combat_pack",
        "asset_type": "animation_pack",
        "coord_system": "Y-Up, -Z Forward",
        "normal_format": "OpenGL +Y",
        "files": [
            "humanoid_combat_pack.glb",
            "asset_meta.json",
        ],
    }
    (out_dir / "sla_bundle_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    return glb_path


def write_fighter_pack(
    fighter_id: str,
    out_dir: Path,
    project_root: Path | None = None,
    blender_hook: Path | None = None,
    blender_bin: str = "blender",
) -> Path:
    """Write <fighter_id>_anims.glb, asset_meta.json, sla_bundle_manifest.json, and .glb.import."""
    clean_id = fighter_id.strip().lower()
    out_dir.mkdir(parents=True, exist_ok=True)
    glb_name = f"{clean_id}_anims.glb"
    glb_path = out_dir / glb_name

    if blender_hook is not None:
        export_via_blender_hook(clean_id, glb_path, blender_hook, blender_bin=blender_bin)
    else:
        glb_bytes = build_fighter_animation_pack_glb(clean_id, project_root=project_root)
        glb_path.write_bytes(glb_bytes)

    specs = get_fighter_clip_specs(clean_id, project_root)
    clip_names = [name for name, _, _ in specs]
    sig_clips = discover_fighter_signature_clips(clean_id, project_root)
    profile = FIGHTER_PROFILES.get(clean_id, {})
    now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    asset_meta = {
        "asset_id": clean_id,
        "fighter_id": clean_id,
        "display_name": f"{profile.get('display_name', clean_id)} Combat Animation Pack",
        "archetype": profile.get("archetype", ""),
        "idle_style": profile.get("idle_style", "boxer"),
        "weapon_id": profile.get("weapon_id", ""),
        "asset_type": "animation_pack",
        "coord_system": "Y-Up, -Z Forward",
        "unit_scale": "1 unit = 1 meter",
        "normal_format": "OpenGL +Y",
        "skeleton_profile": "SkeletonProfileHumanoid",
        "bone_map": "res://resources/rigs/humanoid_bone_map.tres",
        "joint_count": len(JOINTS),
        "joints": [j["name"] for j in JOINTS],
        "animation_count": len(clip_names),
        "animations": clip_names,
        "required_states": list(STATE_NAMES),
        "signature_clips": sig_clips,
        "generated_at": now_iso,
    }
    (out_dir / "asset_meta.json").write_text(json.dumps(asset_meta, indent=2) + "\n", encoding="utf-8")

    manifest = {
        "schema_version": 1,
        "source_app": "SIAG-3D-Asset-Forge",
        "project": "The Slaughter~out!?",
        "target_engine": "Godot 4.8",
        "asset_id": clean_id,
        "asset_type": "animation_pack",
        "coord_system": "Y-Up, -Z Forward",
        "normal_format": "OpenGL +Y",
        "files": [
            glb_name,
            "asset_meta.json",
        ],
    }
    (out_dir / "sla_bundle_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    dest_rel = f"assets/studio_3d/animations/{clean_id}/{glb_name}"
    (out_dir / f"{glb_name}.import").write_text(
        _build_animation_library_import_text(dest_rel),
        encoding="utf-8",
    )

    return glb_path


def main() -> int:
    project_root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(description="Build shared or per-fighter humanoid combat animation pack GLB(s).")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=None,
        help="Output directory for shared pack (or single --fighter pack).",
    )
    parser.add_argument(
        "--fighter",
        type=str,
        default=None,
        help="Build animation pack for a single fighter ID (e.g. sonny_sawjer).",
    )
    parser.add_argument(
        "--all-fighters",
        action="store_true",
        help="Build dedicated animation packs for all 7 official fighters.",
    )
    parser.add_argument(
        "--blender-hook",
        type=Path,
        default=None,
        help="Optional Blender Python export script operating on the 16-joint canonical hierarchy.",
    )
    parser.add_argument(
        "--blender-bin",
        type=str,
        default="blender",
        help="Blender executable name or path (used only with --blender-hook).",
    )
    args = parser.parse_args()

    anims_root = project_root / "assets" / "studio_3d" / "animations"
    if args.all_fighters:
        for fid in REQUIRED_FIGHTERS:
            out_dir = anims_root / fid
            glb_path = write_fighter_pack(
                fid,
                out_dir,
                project_root=project_root,
                blender_hook=args.blender_hook,
                blender_bin=args.blender_bin,
            )
            specs = get_fighter_clip_specs(fid, project_root)
            print(f"Wrote {glb_path} ({glb_path.stat().st_size} bytes, {len(specs)} animations)")
        return 0

    if args.fighter:
        fid = args.fighter.strip().lower()
        out_dir = args.out_dir if args.out_dir is not None else (anims_root / fid)
        glb_path = write_fighter_pack(
            fid,
            out_dir,
            project_root=project_root,
            blender_hook=args.blender_hook,
            blender_bin=args.blender_bin,
        )
        specs = get_fighter_clip_specs(fid, project_root)
        print(f"Wrote {glb_path} ({glb_path.stat().st_size} bytes, {len(specs)} animations)")
        return 0

    out_dir = args.out_dir if args.out_dir is not None else (anims_root / "humanoid_combat_pack")
    glb_path = write_pack(out_dir)
    print(f"Wrote {glb_path} ({glb_path.stat().st_size} bytes, {len(CLIP_SPECS)} animations)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
