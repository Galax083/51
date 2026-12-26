# HANDOFF — The Slaughter~out!? (`Galax083/51`)

## Versione Chiusa
- **Milestone:** `Alpha 0.5.1` (`tag: alpha-0.5.1`)
- **Focus:** Patch di hardening QA (`--suite gameplay`, 3 bug reali risolti in Bugfix Loop) e consolidamento documentazione tecnica post-`Alpha 0.5`.

## Riepilogo Alpha 0.5.1
- **Nuova Suite Live QA `--suite gameplay`:** 5 test E2E Vulkan Forward+ (`gameplay_arena01_bounds_bounce`, `gameplay_ai_vs_props`, `gameplay_alpha05_data_merge`, `gameplay_tournament_4slot_multimatch`, `gameplay_training04_mokujin_reset`).
- **Bugfix Loop (3 bug reali risolti):**
  1. `mokujin_stage2.glb` (`3DForge`) senza `BodyPivot` → fallback + pulizia `owner` in `CharacterModelBuilder.gd` e asserzione permanente in `verify_project.gd`.
  2. Drift Mokujin (`0.38m`) dopo reset training → `_clear_training_spawn_zone()` + spawn `y=0.02` in `TournamentMatch.gd` e asserzione `drift < 0.15m` in `LiveQaRunner.gd`.
  3. `ERROR: Lambda capture at index 0 was freed` al cambio scena dopo VFX detriti → sostituiti `SceneTreeTimer`/lambda con `Tween` legati ai nodi in `VfxFactory.gd`, `InteractivePhysicsProp.gd`, `VfxPool.gd`.
- **QA:** 100% verde su headless (`--check-only --quit`, `--quit`, `verify_project.tscn` 0 errori / 0 orfani) e Live QA Vulkan Forward+.

## Documentazione Tecnica
- [ARCHITECTURE.md](ARCHITECTURE.md)
- [ASSET_CATALOG.md](ASSET_CATALOG.md)
- [QA_MATRIX.md](QA_MATRIX.md)
- [AGENT_RULES.md](AGENT_RULES.md)
- [GDD.md](GDD.md)
- [DRIVE_INDEX.md](DRIVE_INDEX.md)

## Roadmap Ufficiale (`Alpha 0.6`–`Alpha 0.11`)
- **`Alpha 0.6` (Prossimo step, doc Drive ID `1uo8es8HcRrUUiTplnvB6kZSNQRcvnni64Ul6QZ-DqUE`):** Stanza Top Secret Bunker File + Prova Rapida Combo + Input History Tape / Frame Data Bar.
- **`Alpha 0.7`–`Alpha 0.11`:** milestone successive già scalate in modo definitivo (nota: i titoli dei vecchi doc Drive non vengono rinominati).
