# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** `v1.10` (Libreria VFX a pool, shader pre-warming, Camera Cuts Jankie Link, Audio 5 bus con ducking, export `1.10.0.0`, verifica headless `0 errori`).
- **Perimetro Beta attivo (`Note AI` prioritario):** solo **Antico Torneo ShadowSlug** (`7 slot`, `10 arene`), **Stanza dell'Allenamento (`04`)**, **Impostazioni**, **Album/Jukebox** e **`Id|me`**; bloccati in UI `01 ~Nuovo Mondo~`, `02 Story Mode`, `Minigame online` e **`[Stanza Chiusa]`**.
- **Flusso Repository & Drive:** GitHub (`Galax083/51`) è unica fonte di verità per codice, `docs/` e **GitHub Releases**; Google Drive è **solo in lettura (`readonly`)**.
- **Automazione release:** [release_sync.py](file:///home/antigravity/Galax083/51/tools/release_sync.py) gestisce check Godot, export Windows `.zip`, `git push`, **GitHub Release** (`gh`) con fallback automatico CI ([release-windows.yml](file:///home/antigravity/Galax083/51/.github/workflows/release-windows.yml)) e notifica **Discord** (`updates_discord.txt`).

## Riepilogo `v1.10` — Libreria VFX 2026, Shader Warmup, Camera Cuts & Audio
- **Audio Bus Layout (autorizzato in `project.godot`):** [default_bus_layout.tres](file:///home/antigravity/Galax083/51/default_bus_layout.tres) con `Master`/`BGM`/`SFX`/`UI`/`Voice`; [AudioManager.gd](file:///home/antigravity/Galax083/51/scripts/autoload/AudioManager.gd) mantiene anche i bus legacy `Music`/`Ambience`, e aggiunge `duck_bgm_temporarily`, `play_announcer`, `play_arena_music` (10 arene + menu, nuovi loop `monastery_pulse`/`cemetery_drone`/`ny_night_beat`) e `play_sfx_3d`.
- **VFX:** 5 shader parametrici in `assets/library/vfx/` (slash arc, energy beam, shockwave ring, Fresnel aura, filtro B/N+rosso "Patto col diavolo") e [VfxPool.gd](file:///home/antigravity/Galax083/51/scripts/visual/VfxPool.gd) con pool `GPUParticles3D` (sparks/smoke/blood_dust) + 4 `Decal` in ring buffer e `prewarm_shaders()` al caricamento match.
- **Camera Cuts (`TournamentMatch.gd`):** profili `JANKIE_CUT_PROFILES` per i 7 fighter, cut rapido per sostituzione, ducking BGM su Jankie Link/K.O., filtro Patto per `manuelito`, ritorno morbido all'auto-cam.
- **Feel:** hit-stop 30–50 ms (pesante 40, guard break 48, finisher/super 50), SFX 3D su impatti pesanti, particelle/decal da pool.
- **Verifica:** `verify_project.gd` esteso con check `v1.10`: `0 errori`; zero materiali inline nei `.tscn`.
- **Audit residuo:** shader compilati realmente solo a runtime con GPU (headless verifica solo il load); loop musicali procedurali riusano base lofi/drone.

## Prossimi step
- `[ORCHESTRATOR]` Avviare `Bug e Miglioramenti Videogioco v1.11` (ID Drive `1xeVY4Ub5CEEJBC6Gk_nNjtyKBjt-209XJpyQ93bAJ1o`).
