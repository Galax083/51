# QA_MATRIX — The Slaughter~out!? (`Galax083/51`)

Matrice di verifica automatizzata e regressioni per **Alpha 0.6.7** (`Godot 4.8`, renderer `Forward+`).

---

## 1. Suite Headless (`Godot 4.8`)

| Verifica | Comando / Scena | Copertura |
| :--- | :--- | :--- |
| **Sintassi / Parse GDScript** | `godot --headless --check-only --quit` | Validazione sintassi e tipizzazione di tutti gli script GDScript. |
| **Boot Pulito** | `godot --headless --quit` | Inizializzazione autoload, risorse globali e chiusura senza errori. |
| **Verify Project** | `res://scenes/tools/verify_project.tscn` | Renderer `forward_plus`; **8 autoload** (zero `Node3D`); **7 shader**; **25 prop GLB**; **8 armi GLB**; **9 rig personaggi GLB**; audit biomeccanico **12 animazioni**; **7 fighter × 15 mosse = 105 mosse**; **10 arene** Batch A+B; Hub 3D `SlugBunkerHub` (**12 varchi**); `IdMeTerminalOverlay` v3 atomico + crash recovery `.bak`; `OBJECT_ORPHAN_NODE_COUNT == 0`. |

---

## 2. Suite Live QA Vulkan Forward+

Runner: `tools/run_live_qa.py` + `scripts/tools/LiveQaRunner.gd`.

- **Sandbox isolata:** `user://live_qa_sandbox`
- **Watchdog:** `STEP_TIMEOUT_SEC = 20.0`
- **Sanity 3D:** rilevamento valori `NaN` e cadute fuori mappa (`y < -2.0`).
- **Sanity UI:** rilevamento anomalie tramite marker `[LIVE_QA_UI_ISSUE]`.

| Suite | Scopo | Risoluzioni Testate |
| :--- | :--- | :--- |
| `hub` | Navigazione Hub 3D `SlugBunkerHub`, varchi e interazioni principali | `1280x720` |
| `ui` | Integrità layout, leggibilità, focus e overlay UI | `1280x720`, `1920x1080`, `1920x1200` |
| `versus` | Flusso scontro 1v1 rapido, HUD e fine match | `1280x720` |
| `tournament` | Progressione torneo e transizioni tra round/match | `1280x720` |
| `training` | Stanza Allenamento `04`, dummy Mokujin e reset stato | `1280x720` |
| `arenas` | Caricamento e sanity visiva delle 10 arene canoniche | `1280x720` |
| `gameplay` | Asserzioni E2E meccaniche `Alpha 0.5.1` (vedi Sezione 3) | `1280x720` |
| `full` | Esecuzione completa di tutte le suite Live QA | `1280x720` (full) + `1920x1080`, `1920x1200` (UI) |

---

## 3. Nuova Suite `--suite gameplay` (`Alpha 0.5.1`)

| Test Case | Arena / Contesto | Asserzioni Principali |
| :--- | :--- | :--- |
| `gameplay_arena01_bounds_bounce` | `parcheggio_slug` (`15m × 10m`) | *Wall bounce* ai confini, *ceiling bounce* sotto `canopy_ceiling_zone`, attraversamento fluido di `GroundPotholeDecal` (solo visivo). |
| `gameplay_ai_vs_props` | `parcheggio_slug`, `sala_attesa`, `owl_cave_arena`, `ny_piazza_centrale`, `ny_madonnina` (+ check rapido `silence_forest`, `ny_cimitero`) | Simulazione CPU vs CPU accelerata `2.5x`; controllo assenza stallo prolungato e validità inquadratura `MatchCamera`. |
| `gameplay_alpha05_data_merge` | Database & loadout fighter | DazZ mossa 11 `"Mossa firma"`; `Jeff` `-15%` `transform_drain_mult` su `SansQlv (Risvegliato)` (`1.00 -> 0.85`); caricamento ed equipaggiamento pulito di `trilly`, `goccia_di_mare`, `orologio_fermo`, `jeff`. |
| `gameplay_tournament_4slot_multimatch` | Torneo 4-slot | Esecuzione semifinale + finale; reset completo `HP=1000 / SP=0 / JP=0 / timer`; persistenza modificatori; `orphans 0->0`. |
| `gameplay_training04_mokujin_reset` | Stanza Allenamento `04` | 2 cicli di raffica colpi + `reset_training_state()`; `drift < 0.15m`, `HP=1000`, stato finale `IDLE_MOVE`. |

---

## 4. Asserzioni di Regressione & Bugfix Loop (`Alpha 0.5.1`)

| # | Bug Rilevato | Fix Applicato | Asserzione Permanente |
| :--- | :--- | :--- | :--- |
| **1** | `mokujin_stage2.glb` (`3DForge`) privo di nodo `BodyPivot` | Fallback automatico `BodyPivot` + pulizia `owner` in `scripts/visuals/CharacterModelBuilder.gd` | Check dedicato in `verify_project.gd`. |
| **2** | Drift del dummy Mokujin (`0.38m`) dopo reset training | `_clear_training_spawn_zone()` + spawn `y=0.02` in `TournamentMatch.gd` | `drift < 0.15m` in `LiveQaRunner.gd` (`gameplay_training04_mokujin_reset`). |
| **3** | `ERROR: Lambda capture at index 0 was freed` al cambio scena dopo VFX detriti | Sostituiti `SceneTreeTimer` / lambda con `Tween` legati ai nodi in `VfxFactory.gd`, `InteractivePhysicsProp.gd`, `VfxPool.gd` | Verifica log puliti al cambio scena in Live QA (`0` errori lambda). |

---

## 5. Copertura `Alpha 0.6`

- **`verify_project.gd`:** 5 check su `TopSecretBunkerFile` + persistenza `combo_trials_completed`.
- **`LiveQaRunner.gd`:** `ui_bunker_file` su 3 risoluzioni (`1280x720`, `1920x1080`, `1920x1200`) + `_gameplay_alpha06_dossier_and_drills` su 5 tipologie drill (`base`, `guard_break`, `special_sp`, `jankie_link`, `substitution_l1`), ritorno diretto al Fascicolo e persistenza su `ID | ME`.

---

## 6. Copertura `Alpha 0.6.1`

- **`tools/studio_sync.py --sync --check-contracts`:** verifica presenza, stato Git e conformità contratti dei 3 repo in `C:\SLA_Studio\`.
- **`tools/import_studio_bundle.py --self-test`:** `9/9` (3 bundle validi sintetici Visual/Core/Audio `PASS` + 6 bundle ostili `.glb`, `NaN`, prop `< 2.4m`, zip-slip, shader invalido, bus invalido `REJECT`, zero residui su disco).
- **`verify_project.tscn` blocco `Alpha 0.6.1`:** 5 bus audio (`Master`/`SFX`/`BGM`/`UI`/`Ambient`), fallback trasparente `StudioOverridesLoader`, validazione difensiva `validate_audio_mapping_dict`, `AudioManager.get_studio_audio_override_count() >= 0`.

---

## 7. Copertura `Alpha 0.6.2`

- **`tools/studio_sync.py --sync --check-contracts`:** `4/4 [OK]`, inclusa `SIAG-Scene-Analyzer` (`read-only-visual-audit`).
- **`tools/import_studio_bundle.py --self-test`:** `14/14 PASS` (inclusi 1 valido e 4 ostili per `SIAG-Scene-Analyzer` con blocco `.gd`/`.glb`/`NaN`/categoria invalida).
- **`tools/run_live_qa.py --suite scene-capture`:** 21 scatti Vulkan Forward+ su `1280x720`, `1920x1080`, `1920x1200` impacchettati in `tmp/scene_captures/sla_scene_capture.zip`.
- **`verify_project.gd`:** 4 check dedicati `Alpha 0.6.2`.

---

## 8. Copertura `Alpha 0.6.3`

- **`tools/studio_sync.py --sync --check-contracts`:** `5/5 [OK]`, inclusa `SIAG-3D-Asset-Forge` (`scope: "3d-asset-forge"`).
- **`tools/import_studio_bundle.py --self-test`:** `23/23 PASS`.
- **`tools/inspect_video_loop.py --self-test`:** **PASS**.
- **`verify_project.gd`:** **6 nuovi check `Alpha 0.6.3`** (inclusi controlli `DiegeticVideoMonitor` viewport/fallback/scanline bounds anti-regressione da Bugfix Loop iter 1).
- **Live QA Vulkan Forward+:** `--suite full` + `--suite ui` (`1920x1080`, `1920x1200`) + `--suite scene-capture` (`21` PNG) **PASS**.

---

## 9. Copertura `Alpha 0.6.4`

- **`tools/studio_sync.py --sync --check-contracts`:** `5/5 [OK]`, `5/5 CLEAN` (`SIAG-Visual-Physics-Studio` migrato su `Galax083`).
- **`tools/import_studio_bundle.py --self-test`:** `23/23 PASS`.
- **`tools/drive_sync_analyzer.py --self-test`:** `43/43 PASS`.
- **`tools/drive_sync_analyzer.py --full-sync`:** `173` voci, `0` errori, `0` file `BLOCKED` scaricati.
- **`tools/drive_sync_analyzer.py --check`:** `EXIT 0` (`0` delta).
- **`tools/build_master_bible.py --check`:** `279` righe, `5/5` sezioni, `5/5` repo SIAG.
- **Godot 4.8 Headless:** `--check-only`, `--quit`, `verify_project.tscn` (`0` errori / `0` orfani).
- **Live QA Vulkan Forward+:** `--suite full` `1280x720` **PASS**.

---

## 10. Copertura `Alpha 0.6.5`

- **`verify_project.gd`:**
  - Catalogo 3 armi canoniche (`chainsaw_sawjer`, `bone_claws_awakened`, `goat_skull_totem`) e 5 socket standard.
  - Transizione `EQUIPPED -> force_guard_break() -> DROPPED` (`RigidBody3D` `DESTRUCTIBLES`/`DEBRIS_MASK`), clamp anti-OOB (`y >= -2.0`) e raccolta (`<= 1.4m`).
  - Supporto `manuelito` (`draw_on_attack`) e `sansqlv_awakened`.
  - `DebugSuite` default OFF al boot, `DebugOverlay.tscn`, `TimeScaleManager` slow-mo/pause/frame-step, `EventBus` ring-buffer `100`, `RuntimeWatchdog` (`0E/0W`), `ReproSnapshotExporter` JSON.
  - `OBJECT_ORPHAN_NODE_COUNT == 0` e `0` righe `ERROR:`/`WARNING:`.
- **`tools/run_live_qa.py` + `LiveQaRunner.gd`:**
  - Nuovi flag `--debug-hud` e `--debug-gizmos`.
  - Fase `weapon_and_debug_suite` in `--suite gameplay` e `--suite full`.
  - Auto-snapshot Repro su FAIL e blocco `[SLA_DEBUG_ERR]`.

---

## 11. Copertura `Alpha 0.6.7`

- **`SIAG-3D-Asset-Forge` (`e5d703b`):** `tsc`, `vite build`, `self-test` **`4/4 PASS`**, `validation.test.ts` **`6/6 PASS`**.
- **`tools/import_studio_bundle.py --self-test`:** **`31/31 PASS`**.
- **`verify_project.gd` (check `Alpha 0.6.7`):** `0` errori / `0` orfani / `0` ObjectDB leaked.
- **Live QA Vulkan Forward+:** `--suite full`, `--suite full --debug-hud --debug-gizmos` e `--suite scene-capture` (`21` PNG) **PASS**.
- **Bugfix Loop Iter 1:** sync proxy `Skeleton3D` verificato in runtime senza regressioni.

---

## 11. Copertura `Alpha 0.6.6`

- **`tools/drive_sync_analyzer.py --self-test`:** include verifica dedicata di classificazione `BLOCKED` su `TelegramUpdateConfig.txt` (mai scaricato/mirrorato).
- **`tools/build_master_bible.py --check --sync-drive`:** compilazione pulita della `SLA_MASTER_BIBLE` con prossima milestone dinamica verso `Alpha 0.7`, ordinamento semver tag Git `alpha-*`, parsing pulito tabella `DELTA_QUEUE.md` (Sez. 5.2) e `TelegramUpdateConfig.txt` in Sez. 1.4.
- **`tools/release_sync.py`:** collaudo notifiche Discord + Telegram su topic (`--telegram` e `--all`), lettura runtime temporanea di `TelegramUpdateConfig.txt` rimossa in `finally`, token mai loggato e gestione limite 4096 caratteri.

---

## 12. Copertura `Alpha 0.7 — Step 7A.4`

- **`verify_project.gd`:**
  - 21 accessori sempre attivi (zero toggle ON/OFF), migrazione legacy v3 non distruttiva e cap anti-accumulo in `StatModifier.gd`.
  - Configurazione `project.godot`: BPTC/S3TC, Texture Streaming `448 MB`, `MSAA OFF`.
  - `SubViewport` in modalità `UPDATE_WHEN_VISIBLE` / `UPDATE_DISABLED`.
  - Owl Cave `MultiMeshInstance3D` e `<= 1` luce con ombre su tutte le 10 arene.
- **`LiveQaRunner.gd`:**
  - Budget permanente draw call **`<= 250`** su tutte le scene (`hub_3d` 328→186, `arena_01` 365→215, `owl_cave` 514→206, `training/monastero` 488→237, `dossier` 214–222).
- **Tooling & Contratti SIAG:**
  - `tools/import_studio_bundle.py --self-test`: **`41/41 PASS`**.
  - `tools/drive_sync_analyzer.py --self-test`: **`49/49 PASS`**.
  - `SIAG-3D-Asset-Forge`: `self-test` **`16/16 PASS`**, `validation` **`13/13 PASS`**, `hf_bridge` + `mesh_processor`.
  - `SIAG-Scene-Analyzer`: **`11/11 PASS`** (lettura `hardware_budget` da `sla_master_bible.json`).
  - Validazione schema JSON `docs/schemas/sla_master_bible.schema.json`: **PASS**.

---

## 13. Gap Noti per `Alpha 0.7+`

- Test E2E input 2P locale simultaneo (gamepad fisico / tastiera condivisa).
- Sostituzione dei 59 `.glb` di riserva in `res://assets/models/` con asset `SIAG-3D-Asset-Forge` approvati (`visual_approved: true`).
- Profilazione *frametime* prolungata (`60+ s`) su GPU di fascia bassa.
