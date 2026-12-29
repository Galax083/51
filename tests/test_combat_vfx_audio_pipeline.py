import glob
import json
import re
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent


def _extract_gd_dict_keys(gd_text: str, const_name: str) -> set[str]:
    m = re.search(rf"const\s+{re.escape(const_name)}\s*:\s*Dictionary\s*=\s*\{{(.*?)\}}", gd_text, re.S)
    if not m:
        return set()
    return set(re.findall(r'"([^"]+)"\s*:', m.group(1)))


class TestCombatVfxAudioPipeline(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.audio_gd = (REPO_ROOT / "scripts/autoload/AudioManager.gd").read_text(encoding="utf-8")
        cls.vfx_factory_gd = (REPO_ROOT / "scripts/visual/VfxFactory.gd").read_text(encoding="utf-8")
        cls.vfx_pool_gd = (REPO_ROOT / "scripts/visual/VfxPool.gd").read_text(encoding="utf-8")
        cls.weapon_gd = (REPO_ROOT / "scripts/weapons/WeaponActor.gd").read_text(encoding="utf-8")
        cls.fighter_gd = (REPO_ROOT / "scripts/tournament/FighterActor.gd").read_text(encoding="utf-8")
        cls.match_gd = (REPO_ROOT / "scripts/tournament/TournamentMatch.gd").read_text(encoding="utf-8")
        cls.move_data_gd = (REPO_ROOT / "scripts/data/MoveData.gd").read_text(encoding="utf-8")
        cls.fighter_data_gd = (REPO_ROOT / "scripts/data/FighterData.gd").read_text(encoding="utf-8")
        cls.valid_sfx_ids = _extract_gd_dict_keys(cls.audio_gd, "VALID_SFX_IDS")
        cls.sfx_captions = _extract_gd_dict_keys(cls.audio_gd, "SFX_CAPTIONS")
        cls.voice_sfx_ids = _extract_gd_dict_keys(cls.audio_gd, "VOICE_SFX_IDS")

    def test_move_data_and_fighter_data_exports_and_serialization(self) -> None:
        for field in ("vfx_style", "swing_sfx", "hit_sfx", "voice_cue"):
            self.assertRegex(self.move_data_gd, rf"@export\s+var\s+{field}\s*:")
            self.assertIn(f'"{field}": {field}', self.move_data_gd)
            self.assertIn(f'mv.{field} = str(d.get("{field}"', self.move_data_gd)
        for field in ("voice_profile", "hit_vfx_style", "sub_color"):
            self.assertRegex(self.fighter_data_gd, rf"@export\s+var\s+{field}\s*:")

    def test_all_7_fighters_and_105_moves_have_valid_vfx_and_audio(self) -> None:
        tres_files = sorted(glob.glob(str(REPO_ROOT / "resources/fighters/*.tres")))
        self.assertEqual(len(tres_files), 7)

        sub_colors: dict[str, str] = {}
        total_moves = 0
        manuelito_occult_seals = 0
        awakened_bone_pillars = 0

        for path in tres_files:
            text = Path(path).read_text(encoding="utf-8")
            fid = re.search(r'fighter_id\s*=\s*"([^"]+)"', text).group(1)
            res_block = text.split("[resource]")[1]

            vp = re.search(r'voice_profile\s*=\s*"([^"]+)"', res_block)
            hv = re.search(r'hit_vfx_style\s*=\s*"([^"]+)"', res_block)
            sc = re.search(r"sub_color\s*=\s*(Color\([^\)]+\))", res_block)
            self.assertIsNotNone(vp, f"{fid} missing voice_profile")
            self.assertIsNotNone(hv, f"{fid} missing hit_vfx_style")
            self.assertIsNotNone(sc, f"{fid} missing sub_color")
            sub_colors[fid] = sc.group(1)

            for sec in re.split(r"(?=\[sub_resource\b)", text)[1:]:
                if "move_id =" not in sec:
                    continue
                total_moves += 1
                mid = re.search(r'move_id\s*=\s*"([^"]+)"', sec).group(1)
                anim_m = re.search(r'^anim\s*=\s*"([^"]+)"', sec, re.M)
                anim = anim_m.group(1) if anim_m else "jab_r"
                vs = re.search(r'^vfx_style\s*=\s*"([^"]+)"', sec, re.M)
                sw = re.search(r'^swing_sfx\s*=\s*"([^"]+)"', sec, re.M)
                hs = re.search(r'^hit_sfx\s*=\s*"([^"]+)"', sec, re.M)
                vc = re.search(r'^voice_cue\s*=\s*"([^"]*)"', sec, re.M)

                self.assertIsNotNone(vs, f"{fid}.{mid} missing vfx_style")
                self.assertIsNotNone(sw, f"{fid}.{mid} missing swing_sfx")
                self.assertIsNotNone(hs, f"{fid}.{mid} missing hit_sfx")
                self.assertIsNotNone(vc, f"{fid}.{mid} missing voice_cue")

                self.assertIn(sw.group(1), self.valid_sfx_ids, f"{fid}.{mid} invalid swing_sfx {sw.group(1)}")
                self.assertIn(hs.group(1), self.valid_sfx_ids, f"{fid}.{mid} invalid hit_sfx {hs.group(1)}")
                if vc.group(1):
                    self.assertIn(vc.group(1), self.voice_sfx_ids, f"{fid}.{mid} invalid voice_cue {vc.group(1)}")
                    self.assertIn(vc.group(1), self.valid_sfx_ids)

                if fid == "manuelito" and vs.group(1) == "occult_seal":
                    manuelito_occult_seals += 1
                if fid == "sansqlv_awakened" and anim == "sans_quake_slam":
                    self.assertEqual(vs.group(1), "bone_pillars")
                    awakened_bone_pillars += 1

        self.assertEqual(total_moves, 105)
        self.assertGreater(manuelito_occult_seals, 0, "Manuelito must have active occult_seal moves")
        self.assertGreaterEqual(
            awakened_bone_pillars, 2, "sansqlv_awakened sans_quake_slam moves must use bone_pillars"
        )
        self.assertIn("nastysean", sub_colors)
        self.assertIn("sansqlv", sub_colors)
        self.assertNotEqual(sub_colors["nastysean"], sub_colors["sansqlv"])
        self.assertEqual(len(set(sub_colors.values())), 7, "All 7 fighters should have distinct sub_color values")

    def test_all_four_combat_shaders_bound_and_progress_animated(self) -> None:
        for shader_file in (
            "vfx_slash_arc.gdshader",
            "vfx_energy_beam.gdshader",
            "vfx_shockwave_ring.gdshader",
            "vfx_fresnel_aura.gdshader",
        ):
            self.assertIn(shader_file, self.vfx_factory_gd)
            self.assertTrue((REPO_ROOT / "assets/library/vfx" / shader_file).is_file())
        for key in ("slash_arc", "energy_beam", "shockwave_ring", "fresnel_aura"):
            self.assertIn(f'"{key}"', self.vfx_pool_gd)
        self.assertIn('smat.set_shader_parameter("progress", prog)', self.vfx_factory_gd)
        self.assertIn("GameState.reduce_flash_enabled", self.vfx_factory_gd)
        self.assertIn("GameState.reduce_flash_enabled", self.vfx_pool_gd)

    def test_weapon_actor_dynamic_ribbon_and_catalog_impact_sfx(self) -> None:
        self.assertIn("ImmediateMesh.new()", self.weapon_gd)
        self.assertIn("PRIMITIVE_TRIANGLE_STRIP", self.weapon_gd)
        trail_fn = re.search(r"func _ensure_vfx_markers_and_trail\(.*?\n(?=func |\Z)", self.weapon_gd, re.S)
        self.assertIsNotNone(trail_fn)
        self.assertNotIn("BoxMesh.new()", trail_fn.group(0))
        self.assertNotIn('"heavy_hit"', self.weapon_gd)

        catalog = json.loads((REPO_ROOT / "data/studio_overrides/weapons_catalog.json").read_text(encoding="utf-8"))
        weapons = catalog.get("weapons", {})
        self.assertGreater(len(weapons), 0)
        for wid, spec in weapons.items():
            impact_class = spec.get("impact_class", "")
            self.assertIn(f'"{impact_class}":', self.weapon_gd, f"{wid} impact_class '{impact_class}' unhandled")

        # Verify every SFX ID returned by resolve_impact_sfx_id exists in AudioManager.VALID_SFX_IDS
        m = re.search(r"static func resolve_impact_sfx_id\(.*?\n(?=func |\Z)", self.weapon_gd, re.S)
        self.assertIsNotNone(m)
        returned_ids = set(re.findall(r'return\s+"([^"]+)"', m.group(0)))
        self.assertGreater(len(returned_ids), 0)
        for sfx_id in returned_ids:
            self.assertIn(sfx_id, self.valid_sfx_ids, f"WeaponActor returns invalid SFX ID: {sfx_id}")

    def test_audio_manager_pitch_jitter_voice_bus_and_captions(self) -> None:
        self.assertNotIn("p.pitch_scale = 1.0", self.audio_gd)
        self.assertIn("func play_voice_cue(", self.audio_gd)
        self.assertIn('vp.bus = "Voice"', self.audio_gd)
        for required_sfx in (
            "hit_blade",
            "hit_chainsaw",
            "hit_heavy",
            "hit_blunt",
            "hit_plasma",
            "hit_occult",
            "hit_bone",
            "whoosh_light",
            "whoosh_heavy",
            "whoosh_blade",
            "whoosh_chainsaw",
            "whoosh_occult",
            "whoosh_plasma",
            "block_hit",
            "super_armor",
            "guard_break",
            "footstep_light",
            "footstep_heavy",
            "effort_light",
            "effort_heavy",
            "effort_kiai",
            "effort_hurt",
            "effort_ko",
        ):
            self.assertIn(required_sfx, self.valid_sfx_ids)
            self.assertIn(required_sfx, self.sfx_captions)
            self.assertIn(f'"{required_sfx}":', self.audio_gd)

    def test_no_ui_beep_in_combat_and_single_audio_owners(self) -> None:
        self.assertNotIn("ui_beep", self.fighter_gd)
        self.assertIn('AudioManager.play_sfx("block_hit")', self.fighter_gd)
        self.assertIn('AudioManager.play_sfx("super_armor")', self.fighter_gd)
        self.assertNotIn('"occult_nova"', self.match_gd)

        # Guard break: FighterActor owns guard_break, TournamentMatch._on_guard_broken has no play_sfx
        gb_match = re.search(r"func _on_guard_broken\(.*?\n(?=func |\Z)", self.match_gd, re.S)
        self.assertIsNotNone(gb_match)
        self.assertNotIn("AudioManager.play_sfx", gb_match.group(0))

        # KO: TournamentMatch owns fatality via play_announcer("ko"); FighterActor._trigger_ko does not play fatality
        ko_fighter = re.search(r"func _trigger_ko\(.*?\n(?=func |\Z)", self.fighter_gd, re.S)
        self.assertIsNotNone(ko_fighter)
        self.assertNotIn('play_sfx("fatality")', ko_fighter.group(0))

        # Attack landed: TournamentMatch._on_attack_landed does not duplicate play_sfx_3d("hit")
        landed_match = re.search(r"func _on_attack_landed\(.*?\n(?=func |\Z)", self.match_gd, re.S)
        self.assertIsNotNone(landed_match)
        self.assertNotIn('play_sfx_3d(self, "hit"', landed_match.group(0))


if __name__ == "__main__":
    unittest.main()
