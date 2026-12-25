# HANDOFF — The Slaughter~out!?

- **Versione:** `v1.1.1` + modifiche locali non committate (audio ambientale & 2 indizi Strager House); build Drive ferma a `v1.1` (Godot `4.8.stable` Forward+ PBR, export Windows `1.1.0.0`).
- **Stato verifica:** `--quit` `CLEAN`, `verify_project.tscn` PASS (`0` errori, `0` `ERROR:`, `0` ObjectDB leak), `check_strager_audio.gd` PASS (`0` errori, sintesi loop `243 ms`).
- **Release & Drive:** `TheSlaughterOut_Windows64_v1.1.zip` (`47.5 MB`) caricato in `Preview/` (`1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB`), ID: `1grkc2FSBxsCYZiUiYYeeiU3GKqDEm3OL`; changelog pronto in [updates_discord.txt](file:///home/antigravity/the-slaughter-out/updates_discord.txt).
- **Toolchain VM:** `~/tools/godot/godot` (`4.8.stable`), template Windows in `~/.local/share/godot/export_templates/4.8.stable/`.
- **Vincolo attivo:** **`[Stanza Chiusa]` resta bloccata** fino a diversa indicazione.

## Riepilogo `v1.1` / `v1.1.1` / WIP
- **Regole & Drive:** auto-esecuzione di futuri `Bug e Miglioramenti Videogioco v*` in [AGENT_RULES.md](file:///home/antigravity/the-slaughter-out/docs/AGENT_RULES.md); indice aggiornato in [DRIVE_INDEX.md](file:///home/antigravity/the-slaughter-out/docs/DRIVE_INDEX.md).
- **Overworld & Performance:** ripulito [NuovoMondoHub.gd](file:///home/antigravity/the-slaughter-out/scripts/open_world/NuovoMondoHub.gd) (4 lampioni/bracieri/pilastri, 28 pini, 14 rocce, 16 prop, neve 280), `distance_fade` + ombre off su luci/VFX ([VfxFactory.gd](file:///home/antigravity/the-slaughter-out/scripts/visual/VfxFactory.gd)).
- **Combattimento, Armi & Forme:** armi dinamiche per-frame, gear Samurai/Shadow, tentacoli/`ChestMaw` Sonny e denti motosega (`10+10+5`), RMB Sans `quake_slam`, RMB AleDez `gun_rail_beam`, levitazione Manuelito ([CharacterModelBuilder.gd](file:///home/antigravity/the-slaughter-out/scripts/visual/CharacterModelBuilder.gd)); moveset distinti + 6 combo/4 tier per PG e fix ciclo LMB ([CombatDatabase.gd](file:///home/antigravity/the-slaughter-out/scripts/tournament/CombatDatabase.gd), [PlayerController.gd](file:///home/antigravity/the-slaughter-out/scripts/player/PlayerController.gd), [TournamentMatch.gd](file:///home/antigravity/the-slaughter-out/scripts/tournament/TournamentMatch.gd)).
- **HUD iOS Liquid Glass:** card satinate, barre a capsula, `DynamicIslandToast`, dock pillola e badge Tier ([UiThemeFactory.gd](file:///home/antigravity/the-slaughter-out/scripts/ui/UiThemeFactory.gd), [GameHud.gd](file:///home/antigravity/the-slaughter-out/scripts/ui/GameHud.gd), [TitleScreen.gd](file:///home/antigravity/the-slaughter-out/scripts/title/TitleScreen.gd)).
- **Story Mode — Strager House:** Settore 4 in [BunkerPrologue.gd](file:///home/antigravity/the-slaughter-out/scripts/world/BunkerPrologue.gd) (`MoonLight`, sala 18×18×6.5m, Archivio, Nastro Inverso, Jukebox, Altare del Gufo, Monolite, 8 eventi, 12 prop, neve 220 per `z < -25`).
- **WIP (non committato):** mixer ambientale 3-layer (`strager_wind`, `strager_tape`, `strager_shrine`), ducking musica, 3 SFX (`tape_reverse`, `shrine_chime`, `radio_static`) in [AudioManager.gd](file:///home/antigravity/the-slaughter-out/scripts/autoload/AudioManager.gd); LED nastro, luce/rune Altare, override jukebox, `_exit_tree()` e 2 indizi (`strager_gate_owl`, `strager_specimen`) in [BunkerPrologue.gd](file:///home/antigravity/the-slaughter-out/scripts/world/BunkerPrologue.gd).

## Mini-audit / Note aperte
- **Chiuse in `v1.1.1`:** cache `StyleBoxFlat` in `SegmentedBar`; cache lista `physics_props` (refresh 0,35s) in `BunkerPrologue.gd`; ombre off sulle `OmniLight3D` fiamma di `owl_cave_arena`. Nessuna voce aperta.
- `[Stanza Chiusa]` resta bloccata; `Minigame online` in roadmap.

## Prossimi step
- `[HYDROGEN]` Commit `v1.1.2` (o tuning volumi/raggi audio Strager House e micro-ritocchi HUD/VFX).
- `[ORCHESTRATOR]` Scansione `Crazy/` e nuovi `Bug e Miglioramenti Videogioco v*` su Drive.
- `[ORCHESTRATOR]` Nuove arene Torneo 1v1 o rilascio pipeline Windows `v1.2`.
