# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** **`Alpha 0.3`** (`tag: alpha-0.3`, costruita sopra **`Alpha 0.2`** / **`Alpha 0.1`** / **`Beta 1.01`**).
- **Coda roadmap attiva:** Google Drive `Preview/` (`readonly`, solo doc `Bug e Miglioramenti Videogioco Alpha 0.*`; vietato scaricare `.zip` e ignorati `v1.1–v1.11` / `.smaltimento Ai`). GitHub (`Galax083/51`) è unica fonte di verità.
- **Automazione release:** `python3 tools/release_sync.py --version 0.X --tag alpha-0.X --title "Alpha 0.X" --all --export-win` + workflow CI `.github/workflows/release-windows.yml` esteso a `alpha-*`.

## Moduli Stabili da NON riscrivere (`Beta 1.01` + `Alpha 0.1` + `Alpha 0.2`)
- Combat core `1000 HP / SP (0-100) / JP (0-100)` (`FP` disabilitata), 7 fighter ufficiali × 15 mosse data-driven (`105`), 10 arene buildate, Torneo `4/8/12(bye)/16`, 2P locale, Armadio 21 accessori (`ON/OFF`), Utility AI 4 difficoltà (`FighterUtilityAI.gd`), `EventBus.gd`, `TimeScaleManager.gd`, `SETTINGS_VERSION = 3`, `PerfLogger.gd`, `DevOverlay.gd` (`F3`/`F9`), `SlugBunkerHub.tscn` + `HubPlayerController.gd`.

## Riepilogo `Alpha 0.3`
- **`project.godot` & Autoload:** `config/version="Alpha 0.3"`, nuovo Autoload [HubSceneRouter.gd](file:///C:/SLA/scripts/hub/HubSceneRouter.gd).
- **Router Asincrono & Spawn Varco:** [HubSceneRouter.gd](file:///C:/SLA/scripts/hub/HubSceneRouter.gd) centralizza le transizioni `Hub 3D ↔ Sotto-stanze ↔ Arena` con `ResourceLoader.load_threaded_request()`, dissolvenza Dark Glass + scanline (`0.35 s`), progress bar dedicata alle arene 3D e ripristino esatto della posizione su `last_hub_portal_id` al rientro da [TournamentMatch.gd](file:///C:/SLA/scripts/tournament/TournamentMatch.gd).
- **6 Varchi Attivi Bidirezionali:** [SlugBunkerHub.gd](file:///C:/SLA/scripts/hub/SlugBunkerHub.gd) e [TitleScreen.gd](file:///C:/SLA/scripts/title/TitleScreen.gd) (`set_overlay_mode(true)` + `overlay_closed`) collegano `Antico Torneo ShadowSlug`, `Top Secret Bunker File` (`open_bunker_files_overlay()`), `Id|me`, `Album, Trofei & Prove`, `Slaughterhouse Research Files` (`open_research_overlay()`) e `Impostazioni`.
- **5 Varchi Sigillati & Porta Uscita Diegetica:** [HubInteractable.gd](file:///C:/SLA/scripts/hub/HubInteractable.gd) aggiunge catene fisiche, nastro segnaletico, beacon rosso intermittente, neve statica CRT, micro-shake + SFX negato e popup Dark Glass non bloccante per `01 ~Nuovo Mondo~`, `02 Story Mode`, `Slug Bunker Protocol (Trama)`, `Minigame Offline` e `Minigame Online`, più la porta fisica `Disconnetti Terminale / Esci dal Gioco` e focus management `grab_focus()` Pad/PC.
- **QA:** [verify_project.gd](file:///C:/SLA/scripts/tools/verify_project.gd) esteso con i check `Alpha 0.3` (12 varchi, 6 attivi, 5 sigillati, uscita diegetica, `HubSceneRouter` + spawn restore): **`0 errori`**, **`OBJECT_ORPHAN_NODE_COUNT == 0`**.

## Pipeline 3D & Configurazione Agenti (Post `Alpha 0.3`)
- **`3DForge` integrato:** motore procedurale headless (`C:\3DForge`) come unica pipeline 3D autorizzata; rimosso il legacy `tools/build_characters_blender.py`; migrati i 3 prop pilota (`oil_barrel`, `wooden_crate`, `concrete_ruin` con sidecar `.blueprint.json`) e riallineati `prop_concrete_ruin.tscn` + `InteractivePhysicsProp.gd`.
- **Subagenti workspace:** [godot-coder.md](file:///C:/SLA/.agents/agents/godot-coder.md) (`flash`), [godot-fast.md](file:///C:/SLA/.agents/agents/godot-fast.md) (`flash_lite`) e regola di delega in [GEMINI.md](file:///C:/SLA/GEMINI.md).

## Prossimo Step
- **`Alpha 0.4 [NEON + SUBAGENTI]`** — apri una nuova chat pulita con Neon fisso (delega a `godot-coder`/`godot-fast`) per leggere SOLO `Bug e Miglioramenti Videogioco Alpha 0.4` da `Preview/`.
