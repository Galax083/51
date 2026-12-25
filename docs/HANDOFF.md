# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** `v1.2` (Godot `4.8.stable` Forward+ PBR, export Windows `1.2.0.0`, commit base `919bb76` + sync doc/automazione).
- **Perimetro Beta attivo (`Note AI` prioritario):** solo **Antico Torneo ShadowSlug** e **Scontro Diretto 1v1**; esclusi `01 ~Nuovo Mondo`, `02 Story Mode`, `Minigame`, `Final Bar (FP)` e **`[Stanza Chiusa]` resta bloccata**.
- **Release & Drive (`Preview/` `1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB`):**
  - `TheSlaughterOut_Windows64_v1.2.zip` (`103.2 MB`, ID `1LDD8dZzcjlWEVtHXiS5jqoTY7o6RWTws`).
  - `TheSlaughterOut_src_v1.2.zip` caricato in `Preview/`; `HANDOFF.md` (`1qfkgFz7-StFbHCB7O69-0EGucBrRlNp_`) e `AGENT_RULES.md` (`1EYhdmgVnhBp0SOnmX4tWwjXw4oR9j3eN`) sincronizzati su Drive; [updates_discord.txt](file:///home/antigravity/Galax083/51/updates_discord.txt) aggiornato e inviato su Discord.
- **Automazione release:** [release_sync.py](file:///home/antigravity/Galax083/51/tools/release_sync.py) automatizza check Godot, export/zip Windows + sorgenti, upload/update Drive (`Preview/`, `HANDOFF.md`, `AGENT_RULES.md`), invio webhook Discord e `git push`.
- **Toolchain VM:** `~/tools/godot` non ancora installato su questa VM (installare Godot `4.8.stable` + template Windows prima dei check `v1.3`).

## Riepilogo `v1.2` — Fondamenta Motore 2026, Forward+ & Libreria PBR
- **`project.godot` & `export_presets.cfg`:** attivato renderer `forward_plus`, `msaa_3d=2`, `screen_space_aa=1`, `soft_shadow_filter_quality=3` (direzionali e posizionali) e versione export `1.2.0.0`.
- **Pipeline Rendering 2026:** [RenderPipeline2026.gd](file:///home/antigravity/Galax083/51/scripts/visual/RenderPipeline2026.gd) unifica `WorldEnvironment` (`AgX`/`ACES`, `SDFGI`/`LightmapGI` per arena, `SSAO`/`SSIL`, `VolumetricFog` leggera, `Glow HDR`) con tetto rigido a `2` luci con ombra attiva, `OccluderInstance3D` e `VisibilityRange`.
- **Libreria PBR & Prefab:** [MaterialLibrary.gd](file:///home/antigravity/Galax083/51/scripts/visual/MaterialLibrary.gd), [LibraryPrefab.gd](file:///home/antigravity/Galax083/51/scripts/visual/LibraryPrefab.gd), [generate_pbr_library.py](file:///home/antigravity/Galax083/51/tools/generate_pbr_library.py) e `assets/library/` introducono `11` `.tres` condivisi (texture 2K/1K con compressione VRAM BPTC + Mipmaps) e `10` prefab `prop_*.tscn` (Mesh + LOD + Collider 1:1 + Occluder), integrati in [ArenaBuilder.gd](file:///home/antigravity/Galax083/51/scripts/tournament/ArenaBuilder.gd) e [CharacterModelBuilder.gd](file:///home/antigravity/Galax083/51/scripts/visual/CharacterModelBuilder.gd).
- **Dev Overlay (`F3`):** [DevOverlay.gd](file:///home/antigravity/Galax083/51/scripts/ui/DevOverlay.gd) mostra FPS, frame time, draw calls, VRAM, luci ombra e scena attiva solo in build debug/dev (`0` overhead da chiuso).

## Prossimi step
- `[ORCHESTRATOR]` Installare Godot `4.8.stable` + template Windows in `~/tools/godot` ed eseguire `Bug e Miglioramenti Videogioco v1.3` (ID Drive `1C3n60od1BcyJ_TaAYLNq1tZm6Cp7lsBr7Ce-QDUn4G4`): 9 Collision Layer in `project.godot`, movimento/knockback solo `CharacterBody3D.move_and_slide()`, Auto-Cam 3D `SpringArm3D` + `Camera Cut`, Autoload `InputManager` Pad/PC.
- `[HYDROGEN]` A chiusura `v1.3`, eseguire `python3 tools/release_sync.py --version 1.3 --all` per chiudere GitHub, Drive e Discord senza disallineamenti.
