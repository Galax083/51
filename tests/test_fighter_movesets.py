"""Unit tests for per-fighter movesets, signature uniqueness, and form override resources."""

from __future__ import annotations

import itertools
import re
import unittest
from pathlib import Path
from typing import Any

PROJECT_ROOT = Path(__file__).resolve().parent.parent
FIGHTERS_DIR = PROJECT_ROOT / "resources" / "fighters"
FORMS_DIR = FIGHTERS_DIR / "forms"
MODEL_BUILDER_PATH = PROJECT_ROOT / "scripts" / "visual" / "CharacterModelBuilder.gd"
RIG_PROFILE_PATH = PROJECT_ROOT / "scripts" / "visual" / "CharacterRigProfile.gd"
COMBAT_DB_PATH = PROJECT_ROOT / "scripts" / "tournament" / "CombatDatabase.gd"
FIGHTER_ACTOR_PATH = PROJECT_ROOT / "scripts" / "tournament" / "FighterActor.gd"

REQUIRED_FIGHTERS = [
    "aledez",
    "dazz",
    "manuelito",
    "nastysean",
    "sansqlv",
    "sansqlv_awakened",
    "sonny_sawjer",
]

REQUIRED_FORMS: dict[str, str] = {
    "nasty_katana_grip": "nastysean",
    "sansqlv_shadow_grip": "sansqlv",
    "sansqlv_katana_grip": "sansqlv",
    "aledez_shadow_grip": "aledez",
    "aledez_katana_grip": "aledez",
    "aledez_demon": "aledez",
    "manuelito_demon": "manuelito",
    "sonny_risveglio": "sonny_sawjer",
    "sonny_final": "sonny_sawjer",
}

SIGNATURE_SLOTS = [
    "m11_special_neutral",
    "m12_special_offensive",
    "m13_special_tactical",
    "m14_jankie_link",
]

PLACEHOLDER_NAMES = {
    "",
    "mossa firma",
    "placeholder",
    "todo",
    "tbd",
    "move",
    "unnamed",
}

MOVE_DEFAULTS: dict[str, Any] = {
    "move_id": "",
    "slot_index": 1,
    "move_name": "",
    "category": "base",
    "startup_frames": 8,
    "active_frames": 6,
    "recovery_frames": 14,
    "hit_stun_frames": 18,
    "block_stun_frames": 10,
    "damage": 100.0,
    "multi_hit": 1,
    "reach": 2.8,
    "dash_speed": 6.0,
    "knockback": 6.0,
    "launch_velocity": 0.0,
    "hard_knockdown": False,
    "sp_cost": 0.0,
    "jp_cost": 0.0,
    "sp_gain": 8.0,
    "jp_gain": 8.0,
    "cooldown": 0.0,
    "kind": "melee",
    "anim": "jab_r",
    "proj_speed": 22.0,
    "burst_count": 1,
    "trap_radius": 2.9,
    "breaks_guard": False,
    "hits_low": False,
    "super_armor": False,
    "pull_victim": False,
    "heal_self": 0.0,
    "is_jankie_link": False,
    "effect": "",
    "effect_chance": 0.0,
}

FIGHTER_DEFAULTS: dict[str, Any] = {
    "max_hp": 1000.0,
    "max_sp": 100.0,
    "max_jp": 100.0,
    "max_fp": 100.0,
    "final_bar_enabled": False,
}


def _parse_scalar(raw: str) -> Any:
    raw = raw.strip()
    if raw == "true":
        return True
    if raw == "false":
        return False
    if raw.startswith('"') and raw.endswith('"'):
        return raw[1:-1].replace('\\"', '"').replace("\\\\", "\\")
    if re.fullmatch(r"-?\d+", raw):
        return int(raw)
    if re.fullmatch(r"-?\d+\.\d+", raw):
        return float(raw)
    return raw


def _parse_tres(path: Path) -> tuple[dict[str, Any], list[dict[str, Any]], dict[str, str]]:
    """Parse a Godot .tres resource file into (resource_fields, move_subresources, ext_resources)."""
    text = path.read_text(encoding="utf-8")
    ext_resources: dict[str, str] = {}
    moves: list[dict[str, Any]] = []
    resource_fields: dict[str, Any] = {}

    cur_section = ""
    cur_fields: dict[str, Any] = {}

    def flush() -> None:
        nonlocal cur_section, cur_fields
        if cur_section == "sub_resource" and "move_id" in cur_fields:
            mv = dict(MOVE_DEFAULTS)
            mv.update(cur_fields)
            moves.append(mv)
        elif cur_section == "resource":
            resource_fields.update(cur_fields)
        cur_fields = {}

    for line in text.splitlines():
        s = line.strip()
        if not s:
            continue
        if s.startswith("[ext_resource "):
            m_path = re.search(r'path="([^"]+)"', s)
            m_id = re.search(r'id="([^"]+)"', s)
            if m_path and m_id:
                ext_resources[m_id.group(1)] = m_path.group(1)
            continue
        if s.startswith("[sub_resource "):
            flush()
            cur_section = "sub_resource"
            continue
        if s == "[resource]":
            flush()
            cur_section = "resource"
            continue
        if s.startswith("["):
            flush()
            cur_section = ""
            continue
        if "=" in s and cur_section in ("sub_resource", "resource"):
            k, v = s.split("=", 1)
            cur_fields[k.strip()] = _parse_scalar(v)

    flush()
    return resource_fields, moves, ext_resources


def _extract_gd_dict_keys(path: Path, const_name: str) -> set[str]:
    text = path.read_text(encoding="utf-8")
    m = re.search(rf"const\s+{re.escape(const_name)}\s*:\s*Dictionary\s*=\s*\{{([^}}]*)\}}", text, re.DOTALL)
    if not m:
        return set()
    return set(re.findall(r'"([^"]+)"\s*:\s*true', m.group(1)))


class TestFighterMovesets(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.attack_brow_states = _extract_gd_dict_keys(MODEL_BUILDER_PATH, "ATTACK_BROW_STATES")
        cls.overdrive_rig_states = _extract_gd_dict_keys(RIG_PROFILE_PATH, "OVERDRIVE_ANIM_STATES")
        cls.fighters: dict[str, tuple[dict[str, Any], list[dict[str, Any]], dict[str, str]]] = {}
        for fid in REQUIRED_FIGHTERS:
            cls.fighters[fid] = _parse_tres(FIGHTERS_DIR / f"{fid}.tres")
        cls.forms: dict[str, tuple[dict[str, Any], list[dict[str, Any]], dict[str, str]]] = {}
        for form_id in REQUIRED_FORMS:
            cls.forms[form_id] = _parse_tres(FORMS_DIR / f"{form_id}.tres")

    def test_all_seven_fighters_preserve_15_slots_and_beta_limits(self) -> None:
        for fid in REQUIRED_FIGHTERS:
            res, moves, _ = self.fighters[fid]
            merged_res = dict(FIGHTER_DEFAULTS)
            merged_res.update(res)
            self.assertEqual(len(moves), 15, f"{fid} must have 15 move slots")
            self.assertEqual(merged_res["max_hp"], 1000.0, f"{fid} max_hp must remain 1000.0")
            self.assertEqual(merged_res["max_sp"], 100.0, f"{fid} max_sp must remain 100.0")
            self.assertEqual(merged_res["max_jp"], 100.0, f"{fid} max_jp must remain 100.0")
            self.assertIs(merged_res["final_bar_enabled"], False, f"{fid} final_bar_enabled must remain false")
            slots = [int(mv["slot_index"]) for mv in moves]
            self.assertEqual(slots, list(range(1, 16)), f"{fid} slot indices must be 1..15")

    def test_all_28_signature_slots_are_unique_and_non_placeholder(self) -> None:
        seen_names: dict[str, str] = {}
        seen_anims: dict[str, str] = {}
        seen_profiles: dict[tuple[Any, ...], str] = {}
        sig_count = 0

        for fid in REQUIRED_FIGHTERS:
            _, moves, _ = self.fighters[fid]
            by_id = {mv["move_id"]: mv for mv in moves}
            for slot in SIGNATURE_SLOTS:
                self.assertIn(slot, by_id, f"{fid} missing signature slot {slot}")
                mv = by_id[slot]
                sig_count += 1
                label = f"{fid}.{slot}"
                name = str(mv["move_name"]).strip()
                self.assertNotIn(name.lower(), PLACEHOLDER_NAMES, f"{label} has placeholder move_name={name!r}")
                self.assertNotIn(
                    name.lower(),
                    seen_names,
                    f"Duplicate signature move_name {name!r} on {label} and {seen_names.get(name.lower())}",
                )
                seen_names[name.lower()] = label

                anim = str(mv["anim"])
                self.assertNotIn(
                    anim, seen_anims, f"Duplicate signature anim {anim!r} on {label} and {seen_anims.get(anim)}"
                )
                seen_anims[anim] = label

                profile = (
                    int(mv["startup_frames"]),
                    int(mv["active_frames"]),
                    int(mv["recovery_frames"]),
                    float(mv["damage"]),
                    float(mv["reach"]),
                )
                self.assertNotIn(
                    profile,
                    seen_profiles,
                    f"Duplicate signature frame/damage/reach profile {profile} on {label} and {seen_profiles.get(profile)}",
                )
                seen_profiles[profile] = label

        self.assertEqual(sig_count, 28)

    def test_no_two_fighters_share_identical_frame_data_and_damage_curves(self) -> None:
        curves: dict[str, list[tuple[int, int, int, float, float]]] = {}
        for fid in REQUIRED_FIGHTERS:
            _, moves, _ = self.fighters[fid]
            curves[fid] = [
                (
                    int(mv["startup_frames"]),
                    int(mv["active_frames"]),
                    int(mv["recovery_frames"]),
                    float(mv["damage"]),
                    float(mv["reach"]),
                )
                for mv in moves
            ]
        for a, b in itertools.combinations(REQUIRED_FIGHTERS, 2):
            self.assertNotEqual(curves[a], curves[b], f"Fighters {a} and {b} share identical moveset curves")
            # Ensure they differ across normal slots m01..m10 too
            self.assertNotEqual(curves[a][:10], curves[b][:10], f"Fighters {a} and {b} share identical normal curves")

    def test_all_seven_jankie_link_ultimates_have_distinct_overdrive_anims_and_flags(self) -> None:
        ultimate_anims: set[str] = set()
        ultimate_kinds: set[str] = set()
        for fid in REQUIRED_FIGHTERS:
            _, moves, _ = self.fighters[fid]
            jl = next(mv for mv in moves if mv["move_id"] == "m14_jankie_link")
            self.assertIs(jl["is_jankie_link"], True, f"{fid} m14_jankie_link must set is_jankie_link=true")
            self.assertEqual(float(jl["jp_cost"]), 100.0, f"{fid} m14_jankie_link must cost 100 JP")
            anim = str(jl["anim"])
            self.assertNotEqual(anim, "overdrive_pose", f"{fid} ultimate must not reuse shared overdrive_pose")
            self.assertIn(
                anim, self.attack_brow_states, f"{fid} ultimate anim {anim!r} missing from ATTACK_BROW_STATES"
            )
            self.assertIn(
                anim,
                self.overdrive_rig_states,
                f"{fid} ultimate anim {anim!r} missing from CharacterRigProfile OVERDRIVE_ANIM_STATES",
            )
            ultimate_anims.add(anim)
            ultimate_kinds.add(str(jl["kind"]))
        self.assertEqual(len(ultimate_anims), 7)
        self.assertGreaterEqual(len(ultimate_kinds), 4, "Ultimates should span multiple combat mechanics")

    def test_all_attack_animations_exist_in_attack_brow_states(self) -> None:
        self.assertGreater(len(self.attack_brow_states), 35)
        for fid in REQUIRED_FIGHTERS:
            _, moves, _ = self.fighters[fid]
            for mv in moves:
                if mv["move_id"] == "m15_substitution":
                    self.assertEqual(mv["anim"], "dash_step")
                    continue
                self.assertIn(
                    mv["anim"],
                    self.attack_brow_states,
                    f"{fid}.{mv['move_id']} anim {mv['anim']!r} not in ATTACK_BROW_STATES",
                )
        for form_id in REQUIRED_FORMS:
            _, moves, _ = self.forms[form_id]
            for mv in moves:
                if mv["move_id"] == "m15_substitution":
                    continue
                self.assertIn(
                    mv["anim"],
                    self.attack_brow_states,
                    f"form {form_id}.{mv['move_id']} anim {mv['anim']!r} not in ATTACK_BROW_STATES",
                )

    def test_frame_data_bounds_are_safe_across_all_fighters_and_forms(self) -> None:
        all_move_sets: list[tuple[str, list[dict[str, Any]]]] = [
            (fid, self.fighters[fid][1]) for fid in REQUIRED_FIGHTERS
        ] + [(f"form:{form_id}", self.forms[form_id][1]) for form_id in REQUIRED_FORMS]

        for owner, moves in all_move_sets:
            for mv in moves:
                mid = mv["move_id"]
                startup = int(mv["startup_frames"])
                active = int(mv["active_frames"])
                recovery = int(mv["recovery_frames"])
                hit_stun = int(mv["hit_stun_frames"])
                block_stun = int(mv["block_stun_frames"])
                if mid == "m15_substitution":
                    self.assertGreaterEqual(startup, 2, f"{owner}.{mid} startup too low")
                    self.assertGreaterEqual(recovery, 6, f"{owner}.{mid} recovery too low")
                    continue
                self.assertGreaterEqual(startup, 4, f"{owner}.{mid} has unreactable startup ({startup}f)")
                self.assertGreaterEqual(active, 3, f"{owner}.{mid} active frames too low ({active}f)")
                self.assertGreaterEqual(recovery, 8, f"{owner}.{mid} recovery frames too low ({recovery}f)")
                block_adv = block_stun - recovery
                self.assertLessEqual(
                    block_adv,
                    2,
                    f"{owner}.{mid} has unsafe block advantage (+{block_adv}) risking true-blockstring loops",
                )
                hit_adv = hit_stun - recovery
                self.assertLessEqual(hit_adv, 22, f"{owner}.{mid} hit advantage too high (+{hit_adv})")

    def test_all_nine_alternate_forms_override_at_least_three_moves_distinctly(self) -> None:
        for form_id, fighter_id in REQUIRED_FORMS.items():
            form_path = FORMS_DIR / f"{form_id}.tres"
            self.assertTrue(form_path.is_file(), f"Missing form resource {form_path}")
            fres, form_moves, _ = self.forms[form_id]
            self.assertEqual(fres.get("form_id"), form_id)
            self.assertEqual(fres.get("fighter_id"), fighter_id)
            self.assertTrue(str(fres.get("archetype", "")).strip(), f"{form_id} missing archetype")
            self.assertTrue(str(fres.get("idle_style", "")).strip(), f"{form_id} missing idle_style")
            self.assertTrue(str(fres.get("passive_label", "")).strip(), f"{form_id} missing passive_label")
            self.assertGreaterEqual(len(form_moves), 3, f"{form_id} must override at least 3 moves")

            # Verify parent fighter links this form in form_overrides
            parent_res, parent_moves, parent_exts = self.fighters[fighter_id]
            self.assertIn(
                f"res://resources/fighters/forms/{form_id}.tres",
                parent_exts.values(),
                f"{fighter_id}.tres must reference {form_id}.tres in ext_resources",
            )
            self.assertIn(form_id, str(parent_res.get("form_overrides", "")))

            # Verify every overridden move actually differs from base
            base_by_id = {mv["move_id"]: mv for mv in parent_moves}
            for omv in form_moves:
                mid = omv["move_id"]
                self.assertIn(mid, base_by_id, f"{form_id} overrides unknown move_id {mid}")
                bmv = base_by_id[mid]
                diff_fields = [
                    k
                    for k in (
                        "startup_frames",
                        "active_frames",
                        "recovery_frames",
                        "damage",
                        "reach",
                        "kind",
                        "anim",
                        "effect",
                    )
                    if omv[k] != bmv[k]
                ]
                self.assertTrue(
                    diff_fields,
                    f"{form_id}.{mid} override is identical to base {fighter_id}.{mid}",
                )
                if mid == "m14_jankie_link":
                    self.assertIs(omv["is_jankie_link"], True)
                    self.assertEqual(float(omv["jp_cost"]), 100.0)

    def test_dead_legacy_movesets_and_flat_form_multiplier_removed(self) -> None:
        combat_db_text = COMBAT_DB_PATH.read_text(encoding="utf-8")
        # Legacy hardcoded fighter match blocks for playable Beta fighters must be gone
        for legacy_marker in (
            'if form_id == "nasty_katana_grip":',
            'if form_id == "sansqlv_katana_grip":',
            'if form_id == "aledez_katana_grip":',
            'if form_id == "manuelito_demon":',
            'if form_id == "sonny_risveglio":',
        ):
            self.assertNotIn(legacy_marker, combat_db_text, f"Legacy form branch still present: {legacy_marker}")
        self.assertIn("get_form_moveset", combat_db_text)

        actor_text = FIGHTER_ACTOR_PATH.read_text(encoding="utf-8")
        self.assertNotIn("else 1.15", actor_text, "Flat 1.15 form _damage_mult should be removed from FighterActor.gd")


if __name__ == "__main__":
    unittest.main()
