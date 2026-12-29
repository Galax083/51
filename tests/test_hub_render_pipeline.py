import pathlib
import re
import unittest

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent


def _extract_gd_function(source: str, func_name: str) -> str:
    match = re.search(
        rf"^func\s+{re.escape(func_name)}\s*\([^\n]*\n(.*?)(?=^func\s+|\Z)",
        source,
        flags=re.MULTILINE | re.DOTALL,
    )
    return match.group(1) if match else ""


class TestHubRenderPipeline(unittest.TestCase):
    def test_nuovo_mondo_hub_wires_render_pipeline_and_disables_snow_shadows(self) -> None:
        src = (REPO_ROOT / "scripts/open_world/NuovoMondoHub.gd").read_text(encoding="utf-8")
        ready_body = _extract_gd_function(src, "_ready")
        settings_body = _extract_gd_function(src, "_on_settings_changed")
        helper_body = _extract_gd_function(src, "_apply_render_pipeline_settings")

        self.assertIn("_apply_render_pipeline_settings()", ready_body)
        self.assertIn("_apply_render_pipeline_settings()", settings_body)
        self.assertIn("RenderPipeline2026.configure_viewport(get_viewport())", helper_body)
        self.assertIn("RenderPipeline2026.get_preset_max_shadow_lights(GameState.graphics_preset)", helper_body)
        self.assertIn("RenderPipeline2026.enforce_shadow_light_budget(self, max_sh)", helper_body)
        self.assertIn("CharacterModelBuilder.apply_environment_settings(_env)", settings_body)
        self.assertIn("snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF", src)

    def test_bunker_prologue_wires_render_pipeline_occluders_moon_toggle_and_snow_shadows(self) -> None:
        src = (REPO_ROOT / "scripts/world/BunkerPrologue.gd").read_text(encoding="utf-8")
        ready_body = _extract_gd_function(src, "_ready")
        settings_body = _extract_gd_function(src, "_on_settings_changed")
        helper_body = _extract_gd_function(src, "_apply_render_pipeline_settings")
        process_body = _extract_gd_function(src, "_process")
        sec4_body = _extract_gd_function(src, "_build_sector_4_exterior")

        self.assertIn("_apply_render_pipeline_settings()", ready_body)
        self.assertIn("_apply_render_pipeline_settings()", settings_body)
        self.assertIn("RenderPipeline2026.configure_viewport(get_viewport())", helper_body)
        self.assertIn("RenderPipeline2026.get_preset_max_shadow_lights(GameState.graphics_preset)", helper_body)
        self.assertIn("RenderPipeline2026.enforce_shadow_light_budget(self, max_sh)", helper_body)
        self.assertIn("CharacterModelBuilder.apply_environment_settings(_env)", settings_body)

        self.assertNotIn("SHADOW_PARALLEL_2_SPLITS", sec4_body)
        self.assertNotIn("directional_shadow_max_distance = 75.0", sec4_body)
        self.assertIn("snow_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF", sec4_body)

        self.assertIn("_moon_light.shadow_enabled", process_body)
        self.assertIn("RenderPipeline2026.enforce_shadow_light_budget", process_body)
        self.assertGreaterEqual(src.count("RenderPipeline2026.add_box_occluder("), 6)

    def test_slug_bunker_hub_disables_snow_and_terrain_shadow_casting(self) -> None:
        src = (REPO_ROOT / "scripts/hub/SlugBunkerHub.gd").read_text(encoding="utf-8")
        ext_body = _extract_gd_function(src, "_build_exterior_world")
        snow_body = _extract_gd_function(src, "_build_snow_particles")

        self.assertIn("terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF", ext_body)
        self.assertIn("_snow_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF", snow_body)


if __name__ == "__main__":
    unittest.main()
