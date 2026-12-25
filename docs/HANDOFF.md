# HANDOFF — The Slaughter~out!?

- **Versione chiusa:** **`Alpha 0.2`** (`tag: alpha-0.2`, costruita sopra **`Alpha 0.1`** / **`Beta 1.01`**).
- **Coda roadmap attiva:** Google Drive `Preview/` (`readonly`, solo doc `Bug e Miglioramenti Videogioco Alpha 0.*`; vietato scaricare `.zip` e ignorati `v1.1–v1.11` / `.smaltimento Ai`). GitHub (`Galax083/51`) è unica fonte di verità.
- **Automazione release:** `python3 tools/release_sync.py --version 0.X --tag alpha-0.X --title "Alpha 0.X" --all --export-win` + workflow CI `.github/workflows/release-windows.yml` esteso a `alpha-*`.

## Moduli Stabili da NON riscrivere (`Beta 1.01` + `Alpha 0.1`)
- Combat core `1000 HP / SP (0-100) / JP (0-100)` (`FP` disabilitata), 7 fighter ufficiali × 15 mosse data-driven (`105`), 10 arene buildate, Torneo `4/8/12(bye)/16`, 2P locale, Armadio 21 accessori (`ON/OFF`), Utility AI 4 difficoltà (`FighterUtilityAI.gd`), `EventBus.gd`, `TimeScaleManager.gd`, `SETTINGS_VERSION = 3`, `PerfLogger.gd` e `DevOverlay.gd` (`F3`/`F9`).

## Riepilogo `Alpha 0.2`
- **`project.godot`:** `config/version="Alpha 0.2"`, `run/main_scene="res://scenes/hub/SlugBunkerHub.tscn"`, nuove azioni `InputMap`: `hub_interact` (`E` / `×` PS / `A` Xbox) e `hub_quick_menu` (`Tab` / `M` / `View` / `Touchpad`).
- **Hub 3D Esplorabile:** [SlugBunkerHub.tscn](file:///C:/SLA/scenes/hub/SlugBunkerHub.tscn) e [SlugBunkerHub.gd](file:///C:/SLA/scripts/hub/SlugBunkerHub.gd) — piattaforma circolare sospesa nel vuoto (raggio `21 m`), pavimento geometrico Twin Peaks / Red Room + materiali condivisi `res://assets/library/`, tendaggi cremisi, 24 barriere perimetrali continue senza fessure, sagoma esterna della **Slaughter House**, terreno neve/roccia con `terrain_snow_rock.gdshader` e neve post-nucleare `GPUParticles3D` scalabile (`Low` off, `Medium` 240, `High` 520, `Ultra` 880).
- **10 Varchi / Terminali:** Centro (`Antico Torneo ShadowSlug`), Ala Sinistra (`Top Secret Bunker File`, `Id|me`, `Album, Trofei & Prove`), Ala Destra (`Slaughterhouse Research Files`, `Impostazioni`) e Ala Classificata sigillata (`01 ~Nuovo Mondo~`, `02 Story Mode`, `Slug Bunker Protocol (Trama)`, `Minigame Offline / Online`).
- **Controller 3a Persona:** [HubPlayerController.gd](file:///C:/SLA/scripts/hub/HubPlayerController.gd) isolato da `FighterActor.gd`, locomozione camera-relative esclusiva via `velocity` + `move_and_slide()`, camminata/scatto, mesh del combattente attivo (fallback `Nastysean`), stati `idle`/`walk`/`run`, `SpringArm3D` con `CAMERA_MASK`, panning 2 assi (mouse/stick dx) e zoom automatico vicino ai varchi.
- **Interazione Contestuale & Quick Menu:** [HubInteractable.gd](file:///C:/SLA/scripts/hub/HubInteractable.gd) (`Area3D` radiale con rim light volumetrica e marker olografico), banner HUD Dark Glass Industrial con glifi reattivi da `InputPromptManager`, overlay riutilizzabile `TitleScreen.gd` e Quick Menu di teletrasporto istantaneo (`Tab` / `M` / `Esc`).
- **QA:** [verify_project.gd](file:///C:/SLA/scripts/tools/verify_project.gd) esteso con 9 check `Alpha 0.2` (tutti **`PASS`**, `HUB_ORPHANS_BEFORE=0 AFTER=0 DELTA=0`) e corretti 3 errori di parse pre-esistenti (`reset_ok`, `sh_ok`, `hub_ps`) + eccezione danno `0.0` per `m15_substitution`. Nota residua pre-esistente da `Alpha 0.1`: `OBJECT_ORPHAN_NODE_COUNT == 789` nei test precedenti eseguiti senza `await process_frame`.

## Prossimo Step
- **`Alpha 0.3 [ORCHESTRATOR]`** — apri una nuova chat pulita per leggere SOLO `Bug e Miglioramenti Videogioco Alpha 0.3` da `Preview/`.
