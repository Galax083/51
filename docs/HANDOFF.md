# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** **`Alpha 0.1`** (`tag: alpha-0.1`, costruita sopra **`Beta 1.01`** / `beta-1.01`).
- **Coda roadmap attiva:** Google Drive `Preview/` (`readonly`, solo doc `Bug e Miglioramenti Videogioco Alpha 0.*`; vietato scaricare `.zip` e ignorati `v1.1–v1.11` / `.smaltimento Ai`). GitHub (`Galax083/51`) è unica fonte di verità.
- **Automazione release:** `python3 tools/release_sync.py --version 0.X --tag alpha-0.X --title "Alpha 0.X" --all --export-win` + workflow CI `.github/workflows/release-windows.yml` esteso a `alpha-*`.

## Moduli Stabili da NON riscrivere (`Beta 1.01`)
- Combat core `1000 HP / SP (0-100) / JP (0-100)` (`FP` disabilitata), 7 fighter ufficiali × 15 mosse data-driven (`105`), 10 arene buildate, Torneo `4/8/12(bye)/16`, 2P locale, Armadio 21 accessori (`ON/OFF`), Utility AI 4 difficoltà, `PerfLogger.gd` e `DevOverlay.gd` (`F3`/`F9`).

## Riepilogo `Alpha 0.1`
- **Docs & Regole:** `docs/DRIVE_INDEX.md` compattato in 2 tabelle; `docs/AGENT_RULES.md` e `.agents/rules/godot-48.md` allineati a `Preview/`, tipizzazione statica, zero alloc in loop critici, fisica `velocity` + `move_and_slide()` e doppia verifica headless; `docs/GDD.md` riscritto (via residui `v0.6`, aggiunta sezione `Alpha 0.2 → Alpha 0.10`).
- **Infrastruttura & CI:** `project.godot` `config/version="Alpha 0.1"`, `export_presets.cfg` `0.1.0.0`, CI `.github/workflows/release-windows.yml` con trigger `alpha-*`.
- **Nuovi Autoload Core:** [EventBus.gd](file:///home/antigravity/Galax083/51/scripts/core/EventBus.gd) (segnali tipizzati cablati su combat, trofei e fine match) e [TimeScaleManager.gd](file:///home/antigravity/Galax083/51/scripts/core/TimeScaleManager.gd) (coda a priorità + reset `1.0` su cambio scena in [TournamentMatch.gd](file:///home/antigravity/Galax083/51/scripts/tournament/TournamentMatch.gd)).
- **De-monolitizzazione & AI:** estratto [FighterUtilityAI.gd](file:///home/antigravity/Galax083/51/scripts/tournament/FighterUtilityAI.gd) (tick accumulatore `0.075 s`, ~13.3 Hz) da `FighterActor.gd`; esposti entry-point overlay modulari in [TitleScreen.gd](file:///home/antigravity/Galax083/51/scripts/title/TitleScreen.gd) per riuso futuro in `SlugBunkerHub.tscn`.
- **Grafica 2026:** `SETTINGS_VERSION = 3` in [GameState.gd](file:///home/antigravity/Galax083/51/scripts/autoload/GameState.gd) con migrazione da `v2` e 4 preset (`Low` 0.75 FSR2 / `Medium` 1.0 default 60 FPS / `High` SSAO+Fog+2 luci+MSAA4× / `Ultra` SSAO+SSIL+SDFGI+Fog+3 luci) in [RenderPipeline2026.gd](file:///home/antigravity/Galax083/51/scripts/visual/RenderPipeline2026.gd).
- **QA:** [verify_project.gd](file:///home/antigravity/Galax083/51/scripts/tools/verify_project.gd) rimosso check rigido `0 Node3D`, aggiunti check orfani (`OBJECT_ORPHAN_NODE_COUNT == 0`), audit 7×15 mosse, materiali inline arene e hook `SlugBunkerHub.tscn`.

## Prossimo Step
- **`Alpha 0.2 [ORCHESTRATOR]`** — apri una nuova chat pulita per leggere SOLO `Bug e Miglioramenti Videogioco Alpha 0.2` da `Preview/`.
