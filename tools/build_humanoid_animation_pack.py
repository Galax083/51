#!/usr/bin/env python3
"""Generate the shared humanoid combat animation pack GLB for The Slaughter~out!? (Godot 4.8).

Produces a valid glTF 2.0 binary (.glb) containing the canonical 16-joint SIAG-3D-Asset-Forge
humanoid skeleton and baked keyframe animations for all 23 CharacterRigProfile.STATE_NAMES
plus fighter signature moves and an upper-body additive hit-flinch clip.
"""

from __future__ import annotations

import argparse
import json
import math
import struct
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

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
    elif clip == "grounded":
        breath = math.sin(p * tau) * 0.03
        pelvis_t = (0.0, 0.22 + breath * 0.15, 0.32)
        e = {
            "Pelvis": (1.46, 0.0, 0.06),
            "Torso": (0.14 + breath, 0.04, 0.04),
            "Head": (0.22 + breath * 0.5, -0.10, 0.08),
            "UpperArm_L": (0.30, 0.0, -0.68),
            "Forearm_L": (0.26, 0.0, 0.0),
            "UpperArm_R": (0.24, 0.0, 0.64),
            "Forearm_R": (0.28, 0.0, 0.0),
            "Thigh_L": (0.12, 0.0, -0.16),
            "Shin_L": (-0.18, 0.0, 0.0),
            "Foot_L": (0.08, 0.0, 0.0),
            "Thigh_R": (0.08, 0.0, 0.18),
            "Shin_R": (-0.22, 0.0, 0.0),
            "Foot_R": (0.08, 0.0, 0.0),
        }
    elif clip == "wakeup":
        rise = p * p * (3.0 - 2.0 * p)
        crouch = math.sin(p * pi)
        pelvis_t = (0.0, 0.22 * (1.0 - rise) + pelvis_y * rise - 0.14 * crouch, 0.30 * (1.0 - rise))
        e = {
            "Pelvis": (1.42 * (1.0 - rise) - 0.10 * crouch, 0.10 * rise, 0.0),
            "Torso": (0.16 * (1.0 - rise) - 0.24 * crouch, 0.08 * rise, 0.0),
            "Head": (0.20 * (1.0 - rise) + 0.12 * crouch, -0.06 * rise, 0.0),
            "UpperArm_L": (0.35 + 0.55 * crouch + 0.36 * rise, -0.14 * rise, -0.52 * (1.0 - rise) - 0.18),
            "Forearm_L": (0.30 + 0.85 * rise, 0.0, 0.0),
            "UpperArm_R": (0.35 + 0.45 * crouch + 0.30 * rise, 0.14 * rise, 0.52 * (1.0 - rise) + 0.18),
            "Forearm_R": (0.30 + 0.82 * rise, 0.0, 0.0),
            "Thigh_L": (0.14 + 0.65 * crouch, 0.0, -0.10),
            "Shin_L": (-0.20 - 0.95 * crouch, 0.0, 0.0),
            "Foot_L": (0.06, 0.0, 0.0),
            "Thigh_R": (0.08 + 0.45 * crouch, 0.0, 0.10),
            "Shin_R": (-0.20 - 0.72 * crouch, 0.0, 0.0),
            "Foot_R": (0.06, 0.0, 0.0),
        }
    elif clip == "grabbed":
        struggle = math.sin(p * tau * 2.0)
        pelvis_t = (0.0, pelvis_y + 0.14 + struggle * 0.02, 0.06)
        e = {
            "Pelvis": (0.18, struggle * 0.12, struggle * 0.08),
            "Torso": (0.24, -struggle * 0.18, struggle * 0.10),
            "Head": (0.28, struggle * 0.20, -struggle * 0.08),
            "UpperArm_L": (0.62 + struggle * 0.18, -0.18, -0.44),
            "Forearm_L": (0.95 + struggle * 0.15, 0.0, 0.0),
            "UpperArm_R": (0.62 - struggle * 0.18, 0.18, 0.44),
            "Forearm_R": (0.95 - struggle * 0.15, 0.0, 0.0),
            "Thigh_L": (0.34 + struggle * 0.16, 0.0, -0.08),
            "Shin_L": (-0.64 - struggle * 0.14, 0.0, 0.0),
            "Thigh_R": (0.26 - struggle * 0.16, 0.0, 0.08),
            "Shin_R": (-0.58 + struggle * 0.14, 0.0, 0.0),
        }
    elif clip == "charge_heavy":
        tremor = math.sin(p * tau * 3.0) * 0.04
        coil = 0.85 + 0.15 * math.sin(p * tau)
        pelvis_t = (0.0, pelvis_y - 0.12 * coil, 0.04)
        e = {
            "Pelvis": (-0.12, -0.36 * coil, tremor),
            "Torso": (-0.18, -0.52 * coil + tremor, -tremor),
            "Head": (0.14, 0.42 * coil, 0.0),
            "UpperArm_R": (0.18 - 0.34 * coil + tremor, 0.30, 0.32),
            "Forearm_R": (1.28 + tremor, 0.0, 0.0),
            "Hand_R": (0.12, 0.0, 0.0),
            "UpperArm_L": (0.98, -0.24, -0.22),
            "Forearm_L": (0.88, 0.0, 0.0),
            "Thigh_L": (0.38, 0.0, -0.12),
            "Shin_L": (-0.54, 0.0, 0.0),
            "Thigh_R": (-0.32, 0.0, 0.12),
            "Shin_R": (-0.48, 0.0, 0.0),
        }
    elif clip == "walk_back":
        ang = p * tau
        s = math.sin(ang)
        c = math.cos(ang)
        pelvis_t = (0.0, pelvis_y - 0.04 + abs(c) * 0.035, 0.0)
        e = {
            "Pelvis": (-0.04, 0.12 + s * 0.10, -s * 0.03),
            "Torso": (-0.06, -s * 0.12, s * 0.03),
            "Head": (0.06, -0.06, 0.0),
            "UpperArm_L": (0.86 + s * 0.14, -0.18, -0.18),
            "Forearm_L": (1.22, 0.0, 0.0),
            "UpperArm_R": (0.78 - s * 0.14, 0.18, 0.18),
            "Forearm_R": (1.16, 0.0, 0.0),
            "Thigh_L": (-s * 0.48 - 0.06, 0.0, -0.06),
            "Shin_L": (-max(0.10, math.sin(ang + 1.0) * 0.54 + 0.24), 0.0, 0.0),
            "Foot_L": (-0.08 * s, 0.0, 0.0),
            "Thigh_R": (s * 0.48 - 0.06, 0.0, 0.06),
            "Shin_R": (-max(0.10, math.sin(ang + pi + 1.0) * 0.54 + 0.24), 0.0, 0.0),
            "Foot_R": (0.08 * s, 0.0, 0.0),
        }
    elif clip == "strafe_l":
        ang = p * tau
        s = math.sin(ang)
        c = math.cos(ang)
        pelvis_t = (0.0, pelvis_y - 0.05 + abs(c) * 0.03, 0.0)
        e = {
            "Pelvis": (-0.06, 0.16, 0.08 + s * 0.05),
            "Torso": (-0.08, -0.10, -0.10 - s * 0.04),
            "Head": (0.06, -0.06, 0.06),
            "UpperArm_L": (0.84, -0.16, -0.22 - max(0.0, s) * 0.12),
            "Forearm_L": (1.20, 0.0, 0.0),
            "UpperArm_R": (0.80, 0.16, 0.20),
            "Forearm_R": (1.16, 0.0, 0.0),
            "Thigh_L": (0.14 + s * 0.18, 0.0, -0.22 - max(0.0, s) * 0.26),
            "Shin_L": (-0.24 - max(0.0, -s) * 0.28, 0.0, 0.0),
            "Thigh_R": (0.10 - s * 0.18, 0.0, 0.14 + max(0.0, -s) * 0.22),
            "Shin_R": (-0.24 - max(0.0, s) * 0.28, 0.0, 0.0),
        }
    elif clip == "strafe_r":
        ang = p * tau
        s = math.sin(ang)
        c = math.cos(ang)
        pelvis_t = (0.0, pelvis_y - 0.05 + abs(c) * 0.03, 0.0)
        e = {
            "Pelvis": (-0.06, -0.16, -0.08 - s * 0.05),
            "Torso": (-0.08, 0.10, 0.10 + s * 0.04),
            "Head": (0.06, 0.06, -0.06),
            "UpperArm_L": (0.80, -0.16, -0.20),
            "Forearm_L": (1.16, 0.0, 0.0),
            "UpperArm_R": (0.84, 0.16, 0.22 + max(0.0, s) * 0.12),
            "Forearm_R": (1.20, 0.0, 0.0),
            "Thigh_L": (0.10 - s * 0.18, 0.0, -0.14 - max(0.0, -s) * 0.22),
            "Shin_L": (-0.24 - max(0.0, s) * 0.28, 0.0, 0.0),
            "Thigh_R": (0.14 + s * 0.18, 0.0, 0.22 + max(0.0, s) * 0.26),
            "Shin_R": (-0.24 - max(0.0, -s) * 0.28, 0.0, 0.0),
        }
    elif clip == "hit_low":
        snap = math.sin(min(p / 0.70, 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.16 * snap, 0.05 * snap)
        e = {
            "Pelvis": (-0.22 * snap, 0.10 * snap, 0.06 * snap),
            "Torso": (-0.42 * snap, -0.14 * snap, 0.08 * snap),
            "Head": (0.28 * snap, 0.08 * snap, 0.06 * snap),
            "UpperArm_L": (0.58 + 0.24 * snap, -0.12, -0.26 * snap - 0.18),
            "Forearm_L": (0.90, 0.0, 0.0),
            "UpperArm_R": (0.54 + 0.24 * snap, 0.12, 0.26 * snap + 0.18),
            "Forearm_R": (0.90, 0.0, 0.0),
            "Thigh_L": (0.48 * snap + 0.10, 0.0, -0.08),
            "Shin_L": (-0.78 * snap - 0.16, 0.0, 0.0),
            "Thigh_R": (0.32 * snap - 0.08, 0.0, 0.08),
            "Shin_R": (-0.62 * snap - 0.16, 0.0, 0.0),
        }
    elif clip == "hit_heavy":
        snap = math.sin(min(p / 0.72, 1.0) * pi)
        pelvis_t = (0.0, pelvis_y - 0.10 * snap, 0.14 * snap)
        e = {
            "Pelvis": (0.34 * snap, -0.22 * snap, 0.14 * snap),
            "Torso": (0.56 * snap, -0.34 * snap, 0.18 * snap),
            "Head": (0.48 * snap, 0.24 * snap, 0.16 * snap),
            "UpperArm_L": (0.24 + 0.42 * snap, 0.0, -0.68 * snap - 0.18),
            "Forearm_L": (0.45, 0.0, 0.0),
            "UpperArm_R": (0.28 + 0.46 * snap, 0.0, 0.68 * snap + 0.18),
            "Forearm_R": (0.45, 0.0, 0.0),
            "Thigh_L": (0.26 * snap + 0.12, 0.0, -0.10),
            "Shin_L": (-0.42 * snap - 0.14, 0.0, 0.0),
            "Thigh_R": (-0.24 * snap - 0.08, 0.0, 0.10),
            "Shin_R": (-0.36 * snap - 0.14, 0.0, 0.0),
        }
    elif clip == "hit_air":
        spin = math.sin(p * pi)
        pelvis_t = (0.0, pelvis_y + 0.18 * spin, 0.12 * spin)
        e = {
            "Pelvis": (0.72 * spin + 0.22, 0.18 * spin, 0.22 * spin),
            "Torso": (0.38 * spin, -0.16 * spin, 0.14 * spin),
            "Head": (0.34 * spin, 0.18 * spin, 0.12 * spin),
            "UpperArm_L": (0.95 * spin + 0.30, 0.0, -0.78 * spin - 0.24),
            "Forearm_L": (0.35, 0.0, 0.0),
            "UpperArm_R": (0.90 * spin + 0.30, 0.0, 0.78 * spin + 0.24),
            "Forearm_R": (0.35, 0.0, 0.0),
            "Thigh_L": (0.54 * spin + 0.18, 0.0, -0.18),
            "Shin_L": (-0.84 * spin - 0.22, 0.0, 0.0),
            "Thigh_R": (0.28 * spin - 0.10, 0.0, 0.18),
            "Shin_R": (-0.58 * spin - 0.18, 0.0, 0.0),
        }
    elif clip == "victory":
        lift = p * p * (3.0 - 2.0 * p)
        pulse = math.sin(p * tau) * 0.04
        pelvis_t = (0.0, pelvis_y + 0.04 * lift + pulse * 0.2, 0.0)
        e = {
            "Pelvis": (0.06 * lift, -0.14 * lift, 0.0),
            "Torso": (0.14 * lift + pulse, -0.16 * lift, -0.05 * lift),
            "Head": (-0.14 * lift, 0.12 * lift, 0.04 * lift),
            "UpperArm_R": (0.64 + 1.88 * lift, 0.18 * lift, 0.32 * lift + 0.18),
            "Forearm_R": (1.10 * (1.0 - lift) + 0.32 * lift, 0.0, 0.0),
            "Hand_R": (0.12 * lift, 0.0, 0.0),
            "UpperArm_L": (0.58 - 0.18 * lift, -0.18, -0.34 * lift - 0.18),
            "Forearm_L": (1.05 - 0.30 * lift, 0.0, 0.0),
            "Thigh_L": (0.16, 0.0, -0.10),
            "Shin_L": (-0.18, 0.0, 0.0),
            "Thigh_R": (-0.14, 0.0, 0.10),
            "Shin_R": (-0.16, 0.0, 0.0),
        }
    elif clip == "intro":
        flourish = math.sin(p * pi)
        settle = p * p * (3.0 - 2.0 * p)
        pelvis_t = (0.0, pelvis_y - 0.04 * flourish, 0.0)
        e = {
            "Pelvis": (-0.05 * settle, -0.24 * (1.0 - settle) + 0.14 * settle, 0.0),
            "Torso": (0.08 * (1.0 - settle) - 0.06 * settle, -0.28 * (1.0 - settle) + 0.08 * settle, 0.0),
            "Head": (-0.08 * flourish, 0.18 * (1.0 - settle) - 0.08 * settle, 0.0),
            "UpperArm_L": (0.26 + 0.85 * flourish + 0.46 * settle, -0.20, -0.42 * flourish - 0.18),
            "Forearm_L": (0.40 + 0.78 * settle, 0.0, 0.0),
            "UpperArm_R": (0.26 + 0.95 * flourish + 0.38 * settle, 0.22, 0.44 * flourish + 0.18),
            "Forearm_R": (0.40 + 0.72 * settle, 0.0, 0.0),
            "Thigh_L": (0.18 * settle, 0.0, -0.08),
            "Shin_L": (-0.22 * settle - 0.06, 0.0, 0.0),
            "Thigh_R": (-0.14 * settle, 0.0, 0.08),
            "Shin_R": (-0.18 * settle - 0.06, 0.0, 0.0),
        }
    elif clip == "taunt":
        beckon = math.sin(p * tau * 2.0)
        swagger = math.sin(p * pi)
        pelvis_t = (0.0, pelvis_y + 0.02 * swagger, 0.0)
        e = {
            "Pelvis": (0.08 * swagger, 0.22 * swagger, -0.06 * swagger),
            "Torso": (0.12 * swagger, 0.20 * swagger, 0.06 * swagger),
            "Head": (-0.08 * swagger, -0.22 * swagger, 0.08 * beckon),
            "UpperArm_R": (1.28 + 0.18 * swagger, 0.16, 0.24),
            "Forearm_R": (0.68 + 0.48 * (0.5 + 0.5 * beckon), 0.0, 0.0),
            "Hand_R": (0.18 * beckon, 0.0, 0.0),
            "UpperArm_L": (0.34, -0.18, -0.34),
            "Forearm_L": (0.92, 0.0, 0.0),
            "Thigh_L": (0.16, 0.0, -0.10),
            "Shin_L": (-0.20, 0.0, 0.0),
            "Thigh_R": (-0.12, 0.0, 0.10),
            "Shin_R": (-0.16, 0.0, 0.0),
        }
    elif clip == "hover_idle":
        bob = math.sin(p * tau)
        drift = math.cos(p * tau)
        pelvis_t = (0.0, pelvis_y + 0.12 + bob * 0.045, 0.0)
        e = {
            "Pelvis": (0.06 + bob * 0.03, drift * 0.06, drift * 0.03),
            "Torso": (0.04 - bob * 0.03, -drift * 0.05, -drift * 0.02),
            "Head": (-0.06 + bob * 0.03, 0.0, drift * 0.03),
            "UpperArm_L": (0.54 + bob * 0.08, -0.22, -0.36 - bob * 0.04),
            "Forearm_L": (0.72 + bob * 0.05, 0.0, 0.0),
            "Hand_L": (0.14, 0.0, -0.10),
            "UpperArm_R": (0.54 - bob * 0.08, 0.22, 0.36 + bob * 0.04),
            "Forearm_R": (0.72 - bob * 0.05, 0.0, 0.0),
            "Hand_R": (0.14, 0.0, 0.10),
            "Thigh_L": (-0.18 + bob * 0.03, 0.0, -0.08),
            "Shin_L": (-0.34 - bob * 0.03, 0.0, 0.0),
            "Foot_L": (0.18, 0.0, 0.0),
            "Thigh_R": (-0.24 - bob * 0.03, 0.0, 0.08),
            "Shin_R": (-0.42 + bob * 0.03, 0.0, 0.0),
            "Foot_R": (0.20, 0.0, 0.0),
        }
    elif clip == "hover_move":
        bob = math.sin(p * tau)
        pelvis_t = (0.0, pelvis_y + 0.16 + bob * 0.04, 0.0)
        e = {
            "Pelvis": (-0.24 + bob * 0.03, 0.0, bob * 0.04),
            "Torso": (-0.20 - bob * 0.03, 0.0, -bob * 0.03),
            "Head": (0.28, 0.0, 0.0),
            "UpperArm_L": (0.26 + bob * 0.06, -0.28, -0.48),
            "Forearm_L": (0.52, 0.0, 0.0),
            "Hand_L": (0.16, 0.0, -0.12),
            "UpperArm_R": (0.26 - bob * 0.06, 0.28, 0.48),
            "Forearm_R": (0.52, 0.0, 0.0),
            "Hand_R": (0.16, 0.0, 0.12),
            "Thigh_L": (-0.34 + bob * 0.04, 0.0, -0.08),
            "Shin_L": (-0.48, 0.0, 0.0),
            "Foot_L": (0.24, 0.0, 0.0),
            "Thigh_R": (-0.42 - bob * 0.04, 0.0, 0.08),
            "Shin_R": (-0.56, 0.0, 0.0),
            "Foot_R": (0.26, 0.0, 0.0),
        }
    return pelvis_t, e


CLIP_SPECS: list[tuple[str, float, int]] = [
    ("idle", 1.2, 13),
    ("run", 0.6, 13),
    ("attack", 0.5, 11),
    ("block", 0.6, 9),
    ("hit", 0.4, 9),
    ("jump", 0.6, 11),
    ("overdrive", 0.8, 13),
    ("ko", 0.8, 13),
    ("grounded", 0.8, 9),
    ("wakeup", 0.65, 11),
    ("grabbed", 0.6, 11),
    ("charge_heavy", 0.7, 11),
    ("walk_back", 0.7, 13),
    ("strafe_l", 0.65, 13),
    ("strafe_r", 0.65, 13),
    ("hit_low", 0.42, 9),
    ("hit_heavy", 0.52, 11),
    ("hit_air", 0.55, 11),
    ("victory", 1.1, 13),
    ("intro", 1.0, 13),
    ("taunt", 1.0, 13),
    ("hover_idle", 1.2, 13),
    ("hover_move", 0.75, 13),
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


def build_humanoid_animation_pack_glb() -> bytes:
    """Build and return the complete binary GLB bytes for the shared humanoid animation pack."""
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
    for clip_name, duration, num_keys in CLIP_SPECS:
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
            pt, eulers = _sample_pose(clip_name, p)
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
        "scenes": [{"name": "humanoid_combat_pack", "nodes": [0, mesh_node_idx]}],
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


def main() -> int:
    parser = argparse.ArgumentParser(description="Build shared humanoid combat animation pack GLB.")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "assets" / "studio_3d" / "animations" / "humanoid_combat_pack",
        help="Output directory for humanoid_combat_pack.glb and sidecar JSONs.",
    )
    args = parser.parse_args()
    glb_path = write_pack(args.out_dir)
    print(f"Wrote {glb_path} ({glb_path.stat().st_size} bytes, {len(CLIP_SPECS)} animations)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
