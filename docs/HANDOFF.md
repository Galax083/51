# HANDOFF — The Slaughter~out!? (`Galax083/51`)

## Versione Chiusa
- **Milestone:** `Alpha 0.6` (`tag: alpha-0.6`)
- **Focus:** Stanza **Top Secret Bunker File** + Protocollo **TrainingComboDrill** + **Input History Tape & Frame Data Bar**.

## Riepilogo Alpha 0.6
- **Stanza Top Secret Bunker File:** nuova scena `res://scenes/dossier/TopSecretBunkerFile.tscn` + `scripts/dossier/TopSecretBunkerFile.gd` collegata al varco `bunker_files` dell'Hub 3D (griglia 16 slot: 7 fighter attivi con UID ufficiali + 9 `CLASSIFIED`, viewport 3D interattivo yaw 360°/zoom `[2.1, 4.6]`, 3 tab con normalizzazione ortografica `Agile`/`Bushido`, Lista 15 mosse con prompt dinamici `InputPromptManager` e pulsante `"Prova questa Combo in Allenamento"`).
- **Protocollo TrainingComboDrill:** nuovo `scripts/tournament/TrainingComboDrill.gd` integrato in `TournamentMatch.gd` con 5 tipologie drill (`base`, `guard_break`, `special_sp`, `jankie_link`, `substitution_l1` + prossimità prese), setup automatico dummy/SP/JP, HUD drill compatto con **Input History Tape** (buffer 10/8 slot) e **Frame Data Bar** (`Startup / Active / Recovery`), SFX + salvataggio atomico `combo_trials_completed` su `GameState` / `IdMeTerminalOverlay` e ritorno diretto `"Torna al Fascicolo"` senza ricaricare l'Hub.
- **QA:** Headless (`verify_project.tscn` 0 errori / 0 orfani) + Live QA Vulkan Forward+ (`--suite full` su `1280x720` + `--suite ui` su `1920x1080,1920x1200`) **PASS** con ispezione visiva superata e fix `_clear_training_spawn_zone()` (`RigidBody3D` freeze al reset training).

## Documentazione Tecnica
- [ARCHITECTURE.md](ARCHITECTURE.md)
- [ASSET_CATALOG.md](ASSET_CATALOG.md)
- [QA_MATRIX.md](QA_MATRIX.md)
- [AGENT_RULES.md](AGENT_RULES.md)
- [GDD.md](GDD.md)
- [DRIVE_INDEX.md](DRIVE_INDEX.md)

## Roadmap Ufficiale (`Alpha 0.7`–`Alpha 0.11`)
- **`Alpha 0.7` (Prossimo step):** milestone successiva in coda della roadmap `Alpha 0.7`–`Alpha 0.11`.
