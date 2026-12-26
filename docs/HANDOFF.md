# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** **`Alpha 0.4.1`** (`tag: alpha-0.4.1`, patch di stabilizzazione live, UI/Theme e terreno su `Alpha 0.4` / `Alpha 0.3` / `Alpha 0.2` / `Alpha 0.1` / `Beta 1.01`).
- **Coda roadmap attiva:** Google Drive `Preview/` (`readonly`, solo doc `Bug e Miglioramenti Videogioco Alpha 0.*`; vietato scaricare `.zip` e ignorati `v1.1–v1.11` / `.smaltimento Ai`). GitHub (`Galax083/51`) è unica fonte di verità.
- **Automazione release:** `python3 tools/release_sync.py --version 0.X --tag alpha-0.X --title "Alpha 0.X" --all --export-win` + workflow CI `.github/workflows/release-windows.yml` esteso a `alpha-*`.

## Moduli Stabili da NON riscrivere (`Beta 1.01` + `Alpha 0.1` + `Alpha 0.2` + `Alpha 0.3`)
- Combat core `1000 HP / SP (0-100) / JP (0-100)`, 7 fighter × 15 mosse data-driven (`105`), 10 arene buildate, Torneo `4/8/12/16`, 2P locale, Armadio 21 accessori, Utility AI, `EventBus.gd`, `TimeScaleManager.gd`, `PerfLogger.gd`, `DevOverlay.gd`, `HubSceneRouter.gd` e i 12 varchi `Alpha 0.3`.

## Riepilogo Alpha 0.4.1
- **Stabilizzazione live, UI/Theme & Terreno:** regola permanente `.agents/rules/live-qa-loop.md` (Live-First QA & Autonomous Bugfix Loop + versionamento fix `Alpha X.Y.Z`); Live Playtest Runner (`tools/run_live_qa.py` + `LiveQaRunner.gd`) con sandbox salvataggi; Theme condiviso `resources/ui/slaughter_theme.tres`; fix errore Vulkan `SubViewport` e box 3D nero in `TitleScreen.gd`; fix overflow HUD/token grezzi in `TournamentMatch.gd`; fix `cull_mode` e texture PBR marmo/tessuto sul pavimento Hub e materiali/shader terreno arene; QA verde su `1280x720`, `1920x1080`, `1920x1200` + `verify_project.tscn` a **`0 errori` / `0 orfani`**.

## Riepilogo Alpha 0.4
- **`project.godot` & Salvataggi Atomici v3:** `config/version="Alpha 0.4"`, [GameState.gd](file:///C:/SLA/scripts/autoload/GameState.gd) esteso a `SAVE_VERSION = 3` in `user://profiles/<slug_uid>/save_data.json` + `user://active_profile.cfg`, scrittura atomica `.tmp` + `flush()` + backup `.bak` garantito, auto-recovery trasparente da corruzione, migrazione non distruttiva da `Beta 1.01` e `cloud_sync_meta` (SHA-256, `cloud_provider = "local_only"`).
- **Onboarding & Terminale `ID Me`:** nuovo [IdMeTerminalOverlay.gd](file:///C:/SLA/scripts/ui/IdMeTerminalOverlay.gd) (registrazione Account Slug `< 20s` con Tag validato, 6 Avatar, 7 Fighter Hub e UID `SLG-XXXX-XXXX`, più Dossier Dark Glass a 4 tab: Identità, Telemetria, Archivio, Gestione Account multi-profilo/backup).
- **Integrazione Hub & Telemetria:** [SlugBunkerHub.gd](file:///C:/SLA/scripts/hub/SlugBunkerHub.gd) (onboarding primo avvio, banner `"BENTORNATO AGENTE [TAG] // ID CONNESSO"`, cambio fighter Hub live), [HubPlayerController.gd](file:///C:/SLA/scripts/hub/HubPlayerController.gd), [TitleScreen.gd](file:///C:/SLA/scripts/title/TitleScreen.gd) (Bunker File `X/7`), [TournamentMatch.gd](file:///C:/SLA/scripts/tournament/TournamentMatch.gd) (bracket `4/8/12/16`) e [FighterActor.gd](file:///C:/SLA/scripts/tournament/FighterActor.gd) (picco danno combo).
- **QA:** [verify_project.gd](file:///C:/SLA/scripts/tools/verify_project.gd) esteso con suite `Alpha 0.4` (salvataggio v3, recovery `.bak`, EventBus/rank, multi-profilo/backup, UI `IdMeTerminalOverlay`): **`0 errori`**, **`OBJECT_ORPHAN_NODE_COUNT == 0`**.

## Pipeline 3D & Configurazione Agenti
- **`3DForge` integrato:** motore procedurale headless (`C:\3DForge`) come unica pipeline 3D autorizzata; rimosso il legacy `tools/build_characters_blender.py`; migrati i prop pilota e riallineati gli asset.
- **Subagenti workspace:** [godot-coder.md](file:///C:/SLA/.agents/agents/godot-coder.md) (`flash`), [godot-fast.md](file:///C:/SLA/.agents/agents/godot-fast.md) (`flash_lite`) e regola di delega in [GEMINI.md](file:///C:/SLA/GEMINI.md).

## Prossimo Step
- **Prossimo step in coda: `Alpha 0.5 [NEON + SUBAGENTI]`** — doc `Bug e Miglioramenti Videogioco Alpha 0.5`, ID `1uo8es8HcRrUUiTplnvB6kZSNQRcvnni64Ul6QZ-DqUE`.
