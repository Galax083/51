# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** `v1.2` (Godot `4.8.stable` Forward+ PBR, export Windows `1.2.0.0`, commit `49ccddb` + workflow `v1.2` solo GitHub).
- **Perimetro Beta attivo (`Note AI` prioritario):** solo **Antico Torneo ShadowSlug** e **Scontro Diretto 1v1**; esclusi `01 ~Nuovo Mondo`, `02 Story Mode`, `Minigame`, `Final Bar (FP)` e **`[Stanza Chiusa]` resta bloccata**.
- **Flusso Repository & Drive:**
  - **GitHub (`Galax083/51`):** unica fonte di verità per codice, `docs/HANDOFF.md`, `docs/AGENT_RULES.md` e **GitHub Releases** (`.zip` Windows 64-bit dalla `v1.3`).
  - **Google Drive:** usato **solo in lettura (`readonly`)** per pescare `Note AI`, doc `v1.3`–`v1.11`, schede fighter, arene (`~ location/`) e `UrlDiscordUpdate.txt` per Discord.
- **Automazione release:** [release_sync.py](file:///home/antigravity/Galax083/51/tools/release_sync.py) gestisce check Godot, export Windows `.zip`, `git push`, **GitHub Release** (`gh`) e notifica **Discord** (`updates_discord.txt`).
- **Toolchain VM:** `~/tools/godot` non ancora installato su questa VM (installare Godot `4.8.stable` + template Windows prima dei check `v1.3`).

## Riepilogo `v1.2` — Fondamenta Motore 2026, Forward+ & Libreria PBR
- **`project.godot` & `export_presets.cfg`:** attivato renderer `forward_plus`, `msaa_3d=2`, `screen_space_aa=1`, `soft_shadow_filter_quality=3` e versione export `1.2.0.0`.
- **Pipeline Rendering 2026:** [RenderPipeline2026.gd](file:///home/antigravity/Galax083/51/scripts/visual/RenderPipeline2026.gd) unifica `WorldEnvironment` (`AgX`/`ACES`, `SDFGI`/`LightmapGI`, `SSAO`/`SSIL`, `VolumetricFog`, `Glow HDR`, tetto `2` luci con ombra), `OccluderInstance3D` e `VisibilityRange`.
- **Libreria PBR & Prefab:** [MaterialLibrary.gd](file:///home/antigravity/Galax083/51/scripts/visual/MaterialLibrary.gd), [LibraryPrefab.gd](file:///home/antigravity/Galax083/51/scripts/visual/LibraryPrefab.gd), [generate_pbr_library.py](file:///home/antigravity/Galax083/51/tools/generate_pbr_library.py) e `assets/library/` (`11` `.tres` 2K/1K BPTC+Mipmaps + `10` prefab `prop_*.tscn` con LOD e collider 1:1), integrati in [ArenaBuilder.gd](file:///home/antigravity/Galax083/51/scripts/tournament/ArenaBuilder.gd) e [CharacterModelBuilder.gd](file:///home/antigravity/Galax083/51/scripts/visual/CharacterModelBuilder.gd).
- **Dev Overlay (`F3`):** [DevOverlay.gd](file:///home/antigravity/Galax083/51/scripts/ui/DevOverlay.gd) (FPS, frame time, draw calls, VRAM, luci ombra; solo dev build, `0` overhead da chiuso).

## Prossimi step
- `[ORCHESTRATOR]` Installare Godot `4.8.stable` + template Windows in `~/tools/godot` ed eseguire `Bug e Miglioramenti Videogioco v1.3` (ID Drive `1C3n60od1BcyJ_TaAYLNq1tZm6Cp7lsBr7Ce-QDUn4G4`): 9 Collision Layer in `project.godot`, movimento/knockback solo `CharacterBody3D.move_and_slide()`, Auto-Cam 3D `SpringArm3D` + `Camera Cut`, Autoload `InputManager` Pad/PC.
- `[HYDROGEN]` A chiusura `v1.3`, eseguire `python3 tools/release_sync.py --version 1.3 --all --export-win` (push GitHub + GitHub Release Windows + notifica Discord).
