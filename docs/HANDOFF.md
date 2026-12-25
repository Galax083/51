# HANDOFF — The Slaughter~out!?

- **Versione:** `v1.1` rilasciata & committata su Git (Godot `4.8.stable` Forward+ PBR, export Windows `1.1.0.0`).
- **Stato verifica:** `--quit` `CLEAN`, `verify_project.tscn` PASS (`0` errori, `0` `ERROR:`, `0` ObjectDB leak), `check_v11.gd` PASS (`0` errori).
- **Release & Drive:** `TheSlaughterOut_Windows64_v1.1.zip` (`47.5 MB`) caricato in `Preview/` (`1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB`), ID: `1grkc2FSBxsCYZiUiYYeeiU3GKqDEm3OL`; changelog pronto in [updates_discord.txt](file:///home/antigravity/the-slaughter-out/updates_discord.txt).
- **Toolchain VM:** `~/tools/godot/godot` (`4.8.stable`), template Windows in `~/.local/share/godot/export_templates/4.8.stable/`.
- **Vincolo attivo:** **`[Stanza Chiusa]` resta bloccata** fino a diversa indicazione.

## Riepilogo `v1.1`
- **Regole & Drive:** auto-esecuzione di futuri `Bug e Miglioramenti Videogioco v*` in [AGENT_RULES.md](file:///home/antigravity/the-slaughter-out/docs/AGENT_RULES.md); indice aggiornato in [DRIVE_INDEX.md](file:///home/antigravity/the-slaughter-out/docs/DRIVE_INDEX.md).
- **Overworld & Performance:** ripulito [NuovoMondoHub.gd](file:///home/antigravity/the-slaughter-out/scripts/open_world/NuovoMondoHub.gd) (4 lampioni/bracieri/pilastri, 28 pini, 14 rocce, 16 prop, neve 280), `distance_fade` + ombre off su luci/VFX ([VfxFactory.gd](file:///home/antigravity/the-slaughter-out/scripts/visual/VfxFactory.gd)).
- **Combattimento, Armi & Forme:** armi dinamiche per-frame, gear Samurai/Shadow, tentacoli/`ChestMaw` Sonny e denti motosega (`10+10+5`), RMB Sans `quake_slam`, RMB AleDez `gun_rail_beam`, levitazione Manuelito ([CharacterModelBuilder.gd](file:///home/antigravity/the-slaughter-out/scripts/visual/CharacterModelBuilder.gd)); moveset distinti + 6 combo/4 tier per PG e fix ciclo LMB ([CombatDatabase.gd](file:///home/antigravity/the-slaughter-out/scripts/tournament/CombatDatabase.gd), [PlayerController.gd](file:///home/antigravity/the-slaughter-out/scripts/player/PlayerController.gd), [TournamentMatch.gd](file:///home/antigravity/the-slaughter-out/scripts/tournament/TournamentMatch.gd)).
- **HUD iOS Liquid Glass:** card satinate, barre a capsula, `DynamicIslandToast`, dock pillola e badge Tier ([UiThemeFactory.gd](file:///home/antigravity/the-slaughter-out/scripts/ui/UiThemeFactory.gd), [GameHud.gd](file:///home/antigravity/the-slaughter-out/scripts/ui/GameHud.gd), [TitleScreen.gd](file:///home/antigravity/the-slaughter-out/scripts/title/TitleScreen.gd)).
- **Story Mode — Strager House:** Settore 4 ricostruito in [BunkerPrologue.gd](file:///home/antigravity/the-slaughter-out/scripts/world/BunkerPrologue.gd) (`MoonLight`, sala 18×18×6.5m, Archivio, Nastro Inverso, Jukebox, Altare del Gufo, Monolite, 6 eventi, 12 prop, neve 220 per `z < -25`).

## Mini-audit / Note aperte
- **Alta:** nessuna. **Media:** `SegmentedBar._draw()` alloca `StyleBoxFlat` al cambio ratio; `get_nodes_in_group` con proiettili attivi in `BunkerPrologue.gd`. **Bassa:** 2 `OmniLight3D` con ombre in `owl_cave_arena`.
- `[Stanza Chiusa]` resta bloccata; `Minigame online` in roadmap.

## Prossimi step
- `[HYDROGEN]` Cache `StyleBoxFlat` in `SegmentedBar` (`UiThemeFactory.gd`) o micro-tuning HUD/VFX/motosega.
- `[ORCHESTRATOR]` Audio ambientale dedicato (vento, nastro, risonanza altare) e nuovi indizi in Strager House.
- `[ORCHESTRATOR]` Nuove arene Torneo 1v1 o modalità successive (o scansione `Crazy/` / nuovi `Bug e Miglioramenti Videogioco v*`).
