# SLA_MASTER_BIBLE — The Slaughter~out!? (`Galax083/51`)

> Documento sintetico **auto-generato** da `tools/build_master_bible.py` incrociando lo stato reale di `C:\SLA`, `C:\SLA_Studio\` e `C:\3DForge`.
> Copie companion: `docs/sla_master_bible.json` (machine-readable per i 5 moduli SIAG).

| Campo | Valore Corrente |
| :--- | :--- |
| **Ultimo Build** | `2026-12-27T04:22:52Z` |
| **Engine Target** | `Godot 4.8 Forward+` (`1280x720`, `Y-Up`, `-Z Forward`, `1u = 1m`) |
| **Milestone Chiusa** | `Alpha 0.6.9` (`patch` · slot `10/10` · ultimo tag: `alpha-0.6.8`) |
| **Prossima Milestone** | **`Alpha 0.7`** — Prossima milestone principale |
| **HEAD `C:\SLA`** | `cb97736` (`main` · `DIRTY`) |
| **Moduli SIAG Attivi** | `5/5` in `C:\SLA_Studio` |
| **Stato `C:\3DForge`** | `d32d475` — **DEPRECATED (freeze / read-only fallback)** |
| **Google Drive Sync ID** | `1ld0j6fKRGQrjnEI2qm6i21x_a5vtg8Z_DWG8_IbYZ30` (`SLA_MASTER_BIBLE`) |

---

## 1. Canone & Cimitero Decisioni

### 1.1 Moduli Stabili Intoccabili (Core Congelato)
- **Combat Core (`1000 HP / SP / JP`):** `FighterActor`, `FighterSimulation`, `CombatDatabase` (`FP` disabilitata).
- **Roster & Moveset:** 7 fighter canonici × 15 mosse data-driven = **105 mosse** totali.
- **Arene & Modalità:** **10 arene** (`ArenaBuilder`), Torneo `4/8/12(bye)/16` (`TournamentBracket`), 2P locale.
- **Accessori & IA:** **21 accessori** (`StatModifier` toggle `ON/OFF`), Utility AI a 4 livelli (`FighterUtilityAI`, 10–15 Hz).
- **Persistenza & Routing:** salvataggio atomico v3 (`GameState.gd` + recovery `.bak`), `IdMeTerminalOverlay.gd`, `HubSceneRouter.gd`.
- **Diagnostica & Audit:** `PerfLogger.gd`, `DevOverlay.gd` (`F3`/`F9`), `EventBus.gd`, `TimeScaleManager.gd`.

### 1.2 Cimitero Decisioni & Deprecazioni Vincolanti
- **`C:\3DForge` (`d32d475`):** **DEPRECATED (freeze / read-only fallback)** fino a migrazione completa; **non cancellare** i `.glb` legacy ancora caricati in `res://assets/models/`.
- **Blender Legacy Vietato:** banditi `build_characters_blender.py`, `SlagBlender3D` e qualsiasi script `.glb` artigianale esterno.
- **Export Vietati Fuori Forge:** nessun `.glb`/`.gltf`/`.obj`/`.fbx`/`.blend` dai moduli SIAG diversi da `SIAG-3D-Asset-Forge`.
- **Principio SIAG-First:** dati di bilanciamento, VFX, audio, audit visivo e mesh 3D nascono nei 5 moduli `C:\SLA_Studio\` e entrano solo via bundle validati.
- **Vecchi Doc Chiusi:** ignorare i doc Drive `v1.1–v1.11` (`Beta 1.01`), tutti i file `.zip` in `Preview/` e la cartella `.smaltimento Ai`.
- **Varchi Sigillati (`LOCKED`):** `01 ~Nuovo Mondo~`, `02 Story Mode`, `Slug Bunker Protocol`, `Minigame Offline/Online`.
- **No Rewrite Gratis:** vietato riscrivere `project.godot`, `Autoload`, `InputMap`, `export_presets.cfg` o UID scene senza mandato esplicito.

### 1.3 Governance AI & Delega Subagenti
- **Chat Principale Fissa:** modello **Neon (Medium/High)** come direttore d'orchestra (non usare `Orchestrator` multi-modello).
- **Delega Obbligatoria:** `godot-coder` → `Gemini Helium (High)` per GDScript e logiche multi-file; `godot-fast` → `Gemini Helium (Low)` per JSON/dati/tweak.
- **Dichiarazione Trasparente:** ogni delega riporta esplicitamente subagente e parametro `Model` effettivamente passato.
- **Regola Stop:** completare una sola milestone alla volta, aggiornare `docs/HANDOFF.md` (max 30 righe) e chiudere per nuova sessione pulita.

### 1.4 Policy Google Drive (`readonly` + 2 Eccezioni Scritte)
- **Modalità Default:** `readonly` esclusivo su Root `1ApyJP411PjAWKtHFEGKgENs2eO-7Kq3X` e coda `Preview/` (`1MYJoonKDDkw5tc82h2oKmej0uV6TZWLB`).
- **Eccezione Scritta #1 — `AI_SYNC_BRIDGE`:** ID `1YPnG6PtZA_I4mgEH1rcLO7bv5A1e37wVosUP529Xfig` (ponte sync operativo Gemini ↔ Antigravity).
- **Eccezione Scritta #2 — `SLA_MASTER_BIBLE`:** ID `1ld0j6fKRGQrjnEI2qm6i21x_a5vtg8Z_DWG8_IbYZ30` (aggiornato da `build_master_bible.py --sync-drive`).
- **Segreti Runtime Temporanei:** `UrlDiscordUpdate.txt` (`1rFnaXgQBaN9UOPxEduxNERYb1gqJ8M5p`) e `TelegramUpdateConfig.txt` (`1_XUjxkqxDqnNBlZADN3tXP7IMHLyWnlhCY0g3Hk2FJ4`) — entrambi `BLOCKED` nel mirror, letti solo in file temporaneo rimosso in `finally` e mai loggati.
- **Vietato Caricare:** mai pushare codice, `.zip`, `HANDOFF.md`, `AGENT_RULES.md` o build su Google Drive.

### 1.5 Policy Git & Release
- **Repository Separati:** commit **sempre separati** tra `C:\SLA`, `C:\3DForge` (read-only) e i 5 repo in `C:\SLA_Studio\`.
- **Politica Permanente NO-UPLOAD di Default (tutte le versioni `Alpha X.Y` e `Alpha X.Y.Z`):** `tools/release_sync.py` gira in **`MODE=NO_UPLOAD_DEFAULT`** (check Godot, `git push`, `build_master_bible.py --sync-drive`, notifiche Discord/Telegram senza link `.zip`); **salta** tag Git, GitHub Release, `--export-win` e CI `release-windows.yml`.
- **Pubblicazione Esplicita (`--publish-release`):** tag Git `alpha-X.Y`, GitHub Release e build/export `.zip` (o CI `release-windows.yml`) sono abilitati **solo** passando esplicitamente `--publish-release` a `tools/release_sync.py` (`MODE=MAJOR_RELEASE`).
- **Retrocompatibilità Patch (`--patch-only`):** forzata senza upload/tag/Release/export/CI con header patch dedicato nelle notifiche.
- **Regola Versioning (10 versioni/ciclo `X.Y`):** `Alpha X.Y` .. `Alpha X.Y.9` → `Alpha X.(Y+1)` (es. `0.6.8` → `Alpha 0.6.9` → `Alpha 0.7`), tracciata in `docs/version_state.json`.
- **Staging Ignorato:** `_drive_import/` (con `.gdignore`), `assets/generated/_smoke_test/`, `tmp/live_qa/`, `tmp/studio_inbox/`, `builds/`.
- **Fonte di Verità Codice:** GitHub `Galax083/51` prevale sempre su qualsiasi bozza documentale esterna.

---

## 2. Bibbia Creativa & Contenuti

### 2.1 Roster Canonico (7 Fighter · Dossier `01`–`07` · 105 Mosse)
| # | Fighter | Codice Dossier | Arma Separata (Livello 2) | Socket Grip / Holster | Modalità Draw | Palette Chiave HEX |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `01` | **01 Nastysean** | `15120031570` | Unarmed / nessuna | — | — | `#FF6A00` `#E85D04` `#EAEAEA` `#D9A441` |
| `02` | **02 Sonny Sawjer** | `17120031570` | `chainsaw_sawjer` | `Socket_Hand_R` / `Socket_Back` | `always_held` | `#FF1E1E` `#FF6A00` `#E85D04` `#EAEAEA` |
| `03` | **03 SansQlv** | `29040073754` | Unarmed / nessuna | — | — | `#1C1C1E` `#2D3A4B` `#151517` `#EAEAEA` |
| `04` | **04 SansQlv (Risvegliato)** | `29040073757` | `bone_claws_awakened` | `Socket_Hand_R` / `Socket_Back` | `always_held` | `#EAE6DF` `#1C1C1E` `#2D3A4B` `#151517` |
| `05` | **05 Aledez** | `16070030333` | Unarmed / nessuna | — | — | `#6B4423` `#F2F2F2` `#3B587A` `#C8CDD4` |
| `06` | **06 DazZ** | `16070060666` | *(opzionale: artigli/aura)* | — | `optional` | `#1A171C` `#FF2424` `#4A1820` `#F2F2F2` |
| `07` | **07 Manuelito El Cabron** | `08050097132` | `goat_skull_totem` | `Socket_Hand_R` / `Socket_Hip_L` | `draw_on_attack` | `#2F3329` `#1B1C20` `#2648A8` `#C8CDD4` |

### 2.2 Silhouette & Dettagli Visivi Chiave per Fighter
- **01 Nastysean:** white oversized t-shirt (#EAEAEA), bright orange cargo pants (#E85D04), black sneakers with orange flames/laces. *Dettagli:* backward black snapback with orange visor (#FF6A00) and white graffiti tag, spiky black hair, blank white eyes.
- **02 Sonny Sawjer:** white oversized t-shirt (#EAEAEA), bright orange cargo pants (#E85D04), black sneakers with orange laces/flames. *Dettagli:* backward black snapback with orange visor (#FF6A00) and white graffiti, golden wheat stalk in mouth, red eyes on black sclera (#FF1E1E).
- **03 SansQlv:** black hoodie with raised hood (#1C1C1E), dark washed blue-grey baggy jeans (#2D3A4B), black sneakers (#151517). *Dettagli:* short straight black hair on forehead, scowling white eyes.
- **04 SansQlv (Risvegliato):** black hoodie (#1C1C1E), dark baggy jeans (#2D3A4B), black sneakers with white laces/sole (#151517). *Dettagli:* left half-face white bone skull (#EAE6DF) with glowing white pupil, skeletal left hand, large segmented bone wings/blades on back.
- **05 Aledez:** white tank top with 'ALEDEZ' text on chest (#F2F2F2), medium light-blue baggy jeans (#3B587A), chunky black-and-white sneakers. *Dettagli:* medium brown hair with middle part (#6B4423), black pixelated sunglasses (#111111/#FFFFFF), big smile.
- **06 DazZ:** white tank top (#F2F2F2), light-blue baggy jeans (#3B587A), chunky black-and-white sneakers. *Dettagli:* charred dark skin with black smoke aura around shoulders/arms, large curved black horns (#1A171C), spiky black hair.
- **07 Manuelito El Cabron:** long tattered black overcoat with lowered hood (#2F3329), black t-shirt, studded belt with chains, black cargo pants (#1B1C20), blue sneakers with white toe cap and sole (#2648A8). *Dettagli:* curly black mullet hair shaved on sides, blank staring white eyes, toothpick in mouth.

### 2.3 Contenuti Gameplay: 105 Mosse, 10 Arene, 21 Accessori
- **Moveset (105 mosse):** 15 mosse data-driven per ciascuno dei 7 fighter (Light, Heavy, Special `SP`, Jankie Link `JP`, Sostituzione `L1`).
- **Accessori (21):** oggetti equipaggiabili con `StatModifier` toggle `ON/OFF` (es. `trilly`, `goccia_di_mare`, `orologio_fermo`/`silvio_orologio`, `jeff` `-15%` `transform_drain_mult`).
- **Modalità Torneo & Training:** Scontro Diretto 1v1, Antico Torneo `4/8/12(bye)/16`, Stanza Allenamento `04` con dummy Mokujin Stage II e 5 drill guidati.
- **Onboarding & Dossier:** `SlugBunkerHub.tscn` (Hub 3D 12 varchi), `IdMeTerminalOverlay.tscn` (`ID | ME`), `TopSecretBunkerFile.tscn` (16 slot + viewport 3D).

| Slot | Arena ID (`ArenaBuilder`) | Tipologia / Note |
| :--- | :--- | :--- |
| `01` | `parcheggio_slug` | 15m×10m, wall/ceiling bounce, `GroundPotholeDecal` |
| `02` | `sala_attesa` | Interno Dreamcore / Bureau, prop reattivi |
| `03` | `owl_cave_arena` | Caverna Twin Peaks / luce soffusa |
| `04` | `ny_piazza_centrale` | Urbana notturna, test AI vs prop |
| `05` | `ny_madonnina` | Esterno shrine / copertura verticale |
| `06` | `silence_forest` | Foresta nebbiosa, check rapido E2E |
| `07` | `ny_cimitero` | Cimitero gotico, check rapido E2E |
| `08` | `arena_08_slot` | Batch A/B canonico (`ArenaBuilder`) |
| `09` | `arena_09_slot` | Batch A/B canonico (`ArenaBuilder`) |
| `10` | `arena_10_slot` | Batch A/B canonico (`ArenaBuilder`) |

### 2.4 Direzione Artistica 2026 Stylized PBR 2K / Dreamcore / Bureau Dossier
- **Stile 3D:** `2026 Stylized PBR 2K Streetwear` · budget **8.000–25.000 tris** fighter / **2.000–8.000 tris** armi · texture **`2048x2048`** (`1K/2K/4K`: `1024x1024/2048x2048/4096x4096`) · proporzioni compatte `~1:4`.
- **Convenzioni PBR Godot 4.8 & Gate `visual_approved`:** normal map **OpenGL (`+Y` up)**, texture **ORM impacchettate** (`R=AO`, `G=Roughness`, `B=Metallic`), 1 solo `SkinnedMesh` + 1 sola `Skin` per fighter; sviluppo **100% locale SIAG** (`CharacterModelBuilder` carica `.glb` da `res://assets/studio_3d/fighters/` solo se `visual_approved: true` **e** `source_pipeline` ∈ `{cloud_api, free_bridge}`; `offline_synthesizer` ammesso solo con `visual_approved: false` per smoke test tecnici).
- **Temi Ambientali:** `Dreamcore / Twin Peaks` · `Bureau Dossier CLASSIFIED` · `CRT Phosphor Terminal / Dark Glass Industrial`.

| Gruppo Palette | Valori HEX Canonici (`visual_reference_bible.json`) |
| :--- | :--- |
| `ui_crt` | bg: `#09140E` · phosphor_primary: `#39FF14` · phosphor_soft: `#5CE65C` · accent_cyan: `#2EC4E6` |
| `bureau_dossier` | manila_folder: `#D9C59A` · dossier_paper: `#EFE7D3` · stamp_red: `#B82525` · post_it: `#F5E663` |
| `dreamcore_bunker` | concrete_moss: `#1A2E25` · velvet_burgundy: `#4A1A1A` · hazard_yellow: `#D4A72C` · hazard_black: `#141414` |
| `streetwear_accents` | orange_visor: `#FF6A00` · cargo_orange: `#E85D04` · wheat_gold: `#D9A441` · silver_chain: `#C8CDD4` · blood_red: `#FF1E1E` · bone_white: `#EAE6DF` · demon_red: `#FF2424` · royal_blue: `#2648A8` |
| `arena02_waiting_room` | night_sky: `#101726` · dark_grass: `#233A22` · dirt_ground: `#4C3E2E` · warm_beige_sofa: `#C7A675` · warm_worklight: `#FFE2A8` · weathered_brick: `#7D4E3D` |

### 2.5 UI Diegetica: Schermata Iniziale & Antico Torneo
- **Schermata Iniziale (`tmp/drive_refs/Schizzo_Schermata_Iniziale.jpg`):** acid green grunge logo, green phosphor CRT terminal, icona `Id|me`.
- **Cartelle Dossier Destra:** `SLAUGHTERHOUSE RESEARCH FILES`, `SLUG BUNKER PROTOCOL`, `TOP SECRET BUNKER FILE`.
- **Antico Torneo (`tmp/drive_refs/Antico_Torneo_Ref.jpg`):** banner `蛞蝓 SLUG` · menu CRT: `01 Scontro Diretto`, `02 Antico Torneo`, `03 Abbigliamento & Potenziamenti`, `04 Stanza dell'Allenamento`.

### 2.6 Armi Separate Livello 2 & Monitor Diegetici Veo
- **Politica Armi Separate:** mai fuse nella mesh personaggio; `grip_origin = (0,0,0)`, sidecar `weapon_spec.json`, aggancio su 5 socket standard (`Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L`) + marker `VFX_Base`/`VFX_Tip`.
- **Catalogo Armi Override:** presente (`data/studio_overrides/weapons_catalog.json`, `3` armi registrate: `chainsaw_sawjer`, `bone_claws_awakened`, `goat_skull_totem`).
- **Monitor Diegetici Veo (`.ogv`):** Theora muto `640×360@24fps` validato via `tools/inspect_video_loop.py` → `DiegeticVideoMonitor.tscn` su Hub 3D, Top Secret Bunker File e Antico Torneo Shadow Slug.
- **Loop Previsti:** `hub_cctv_bunker.ogv`, `bunker_dreamcore_feed.ogv`, `shadow_slug_arena_loop.ogv` (`.ogv` presenti su disco: `0`; fallback `Dark Glass Industrial`, 0 errori).

---

## 3. Bibbia Tecnica C:\SLA

### 3.1 Stack, Coordinate & Repository
- **Engine:** `Godot 4.8 (Forward Plus, PBR)` · risoluzione base `1280x720` (`canvas_items`, aspect `expand`).
- **Coordinate:** `Y-Up, -Z Forward, 1u = 1m, minY = 0, grip_origin = (0,0,0)`.
- **Git `C:\SLA`:** commit `cb97736` · branch `main` · tag `alpha-0.6.8` · stato `DIRTY`.
- **Ultimo Commit:** `feat(tooling,siag,docs): Alpha 0.6.9 patch-only release policy, Drive refs sync, arena_material_`.

### 3.2 Architettura Core & Autoload
- **Scene Chiave:** `SlugBunkerHub.tscn`, `tournament_arena.tscn`, `TopSecretBunkerFile.tscn`, `DiegeticVideoMonitor.tscn`, `IdMeTerminalOverlay.tscn`.
- **Combat & AI:** `FighterActor.gd`, `FighterSimulation.gd`, `CombatDatabase.gd`, `FighterUtilityAI.gd`, `TournamentBracket.gd`, `TournamentMatch.gd`, `ArenaBuilder.gd`.
- **Visual & Override:** `CharacterModelBuilder.gd`, `StudioOverridesLoader.gd`, hook opzionale in `AudioManager.gd` (`Master`, `SFX`, `BGM`, `UI`, `Ambient`).
- **Collision Layer:** 9 layer dedicati (`World`, `ArenaWall`, `PlayerBody`, `EnemyBody`, `PlayerHurtbox`, `EnemyHurtbox`, `PlayerHitbox`, `EnemyHitbox`, `Destructibles`).
- **Fisica & Performance:** movimento/dash/knockback solo via `CharacterBody3D.velocity` + `move_and_slide()`; zero allocazioni o lookup in `_process`/`_physics_process`.

| Singleton Autoload (11) | Responsabilità Primaria |
| :--- | :--- |
| `EventBus` | Segnali globali tipizzati disaccoppiati tra moduli |
| `TimeScaleManager` | Controllo `Engine.time_scale` (hitstop, slow-mo, pausa) |
| `GameDatabase` | Catalogo centralizzato fighter, mosse, accessori e asset |
| `GameState` | Stato di sessione e salvataggio atomico v3 su `user://` |
| `AudioManager` | SFX, BGM, 5 bus audio e hook override studio |
| `SteamManager` | Integrazione Steam opzionale |
| `InputManager` | Astrazione input Tastiera/Mouse, Joypad e 2P locale |
| `InputPromptManager` | Glifi dinamici UI in base al dispositivo attivo |
| `HubSceneRouter` | Transizioni e routing pulito tra Hub, overlay e arene |
| `LiveQaRunner` | Runner in-engine per suite automatizzate Live-First QA |
| `DebugSuite` | Singleton core progetto |

### 3.3 Percorsi Runtime & Inventario Asset
| Percorso | Ruolo | Conteggio Locale |
| :--- | :--- | :--- |
| `res://assets/studio_3d/` | Destinazione esclusiva asset `SIAG-3D-Asset-Forge` (`fighters/`, `weapons/`, `props/`, `arenas/`) | `10` `.glb` |
| `res://data/studio_overrides/` | Override non distruttivi JSON + `weapons_catalog.json` | `weapons_catalog`: `SI` |
| `res://assets/models/` | Asset legacy `3DForge` / pre-`3DForge` (read-only fallback, non cancellare) | `59` `.glb` / `21` `.blueprint.json` |
| `res://assets/video/monitors/` | Loop `.ogv` Theora muti per `DiegeticVideoMonitor.tscn` | `0` `.ogv` |
| `res://resources/fighters/` | Definizioni dati lottatori (`*.tres`) | `7` `.tres` |
| `user://` / `user://live_qa_sandbox` | Salvataggio atomico v3 (`.bak` recovery) e sandbox QA isolata | runtime |

### 3.4 Suite QA (Headless + Live Vulkan Forward+)
- **Headless Boot & Parse:** `godot --headless --check-only --quit` + `godot --headless --quit` (0 `SCRIPT ERROR` / `Parse Error`).
- **Integrità Progetto:** `res://scenes/tools/verify_project.tscn` (check renderer `forward_plus`, 105 mosse, 10 arene, 5 bus audio, `Alpha 0.6.1–0.6.3`, `OBJECT_ORPHAN_NODE_COUNT == 0`).
- **Live Vulkan Forward+:** `tools/run_live_qa.py` + `LiveQaRunner.gd` in sandbox `user://live_qa_sandbox` (watchdog `20s`, anti-`NaN`, anti-fall `y < -2.0`, marker `[LIVE_QA_UI_ISSUE]`).
- **Self-Test Tooling:** `tools/import_studio_bundle.py --self-test` (`23/23 PASS`), `tools/inspect_video_loop.py --self-test` (`PASS`), `tools/studio_sync.py --sync --check-contracts` (`5/5 [OK]`).

| Suite Live QA | Scopo | Risoluzioni |
| :--- | :--- | :--- |
| `hub` | Navigazione Hub 3D `SlugBunkerHub`, varchi e interazioni | `1280x720` |
| `ui` | Integrità layout, leggibilità, focus e overlay dossier | `1280x720`, `1920x1080`, `1920x1200` |
| `versus` | Flusso scontro 1v1 rapido, HUD e fine match | `1280x720` |
| `tournament` | Progressione torneo `4/8/12/16` e reset tra round | `1280x720` |
| `training` | Stanza Allenamento `04`, Mokujin e reset stato (`drift < 0.15m`) | `1280x720` |
| `arenas` | Caricamento e sanity visiva delle 10 arene canoniche | `1280x720` |
| `gameplay` | Asserzioni E2E meccaniche, wall/ceiling bounce e data merge | `1280x720` |
| `scene-capture` | 21 PNG Vulkan Forward+ in `tmp/scene_captures/sla_scene_capture.zip` | `1280x720`, `1920x1080`, `1920x1200` |
| `full` | Esecuzione aggregata di tutte le suite Live QA | `1280x720` + UI `1080p/1200p` |

---

## 4. Bibbia Ecosistema SIAG (C:\SLA_Studio)

### 4.1 Tabella Completa dei 5 Repository
| ID Modulo | URL Origin | Branch / Commit | Stato | Scope | Output Attesi | Estensioni Ammesse |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`SIAG-Visual-Physics-Studio`** | `https://github.com/Galax083/SIAG-Visual-Physics-Studio` | `main` @ `0efc0cf` | `CLEAN` | `override-data-bundle` | `sla_bundle_manifest.json`, `combat_timings.json`, `vfx_presets.json`, `hitfeel_physics.json` | `.png`, `.gdshader`, `.json`, `.md` |
| **`SIAG-Core-World-Architect`** | `https://github.com/Galax083/SIAG-Core-World-Architect` | `main` @ `c867604` | `CLEAN` | `override-data-bundle` | `sla_bundle_manifest.json`, `moveset_balance.json`, `accessories_balance.json`, `utility_ai_profiles.json`, `BALANCE_DELTA.md` | `.json`, `.md` |
| **`SLIAG-Audio-Lab`** | `https://github.com/Galax083/SLIAG-Audio-Lab` | `main` @ `e392646` | `CLEAN` | `override-data-bundle` | `sla_bundle_manifest.json`, `audio_mapping.json` | `.wav`, `.json`, `.md` |
| **`SIAG-Scene-Analyzer`** | `https://github.com/Galax083/SIAG-Scene-Analyzer` | `main` @ `e05a071` | `CLEAN` | `read-only-visual-audit` | `sla_bundle_manifest.json`, `scene_audit_report.json`, `SCENE_FIX_BACKLOG.md` | `.json`, `.md` |
| **`SIAG-3D-Asset-Forge`** | `https://github.com/Galax083/SIAG-3D-Asset-Forge` | `main` @ `9425ec4` | `CLEAN` | `3d-asset-forge` | `sla_bundle_manifest.json`, `asset_meta.json` | `.glb`, `.png`, `.json`, `.md` |

### 4.2 Contratto di Scambio Bundle & Estensioni Vietate
- **Sviluppo 100% Locale SIAG & Politica Release:** la produzione creativa/tecnica avviene localmente nei 5 repo `C:\SLA_Studio\`; politica permanente **NO-UPLOAD di default** per tutte le versioni (`Alpha X.Y` e `Alpha X.Y.Z`, tag/GitHub Release/build `.zip` solo con flag esplicito `--publish-release`).
- **Manifest Obbligatorio:** ogni pacchetto importato include `sla_bundle_manifest.json` (`project_name`, `target_engine: Godot 4.8`, `source_app`).
- **Divieti Trasversali:** mai esportare `.gd`, `.tscn`, `.js`, `.cs`, `.exe`, `.bat`, `.ps1`, `.gltf`, `.obj`, `.fbx`, `.blend` verso `C:\SLA`.
- **Categorie `SIAG-3D-Asset-Forge` (`4`):** `fighter`, `weapon`, `prop` (`arena_prop`), `arena_material_kit` (texture PBR `albedo`/`normal_gl`/`orm` + `asset_meta.json` → `res://assets/studio_3d/arenas/<arena_id>/materials/`). Blocco importer per fighter `visual_approved: true` con `source_pipeline` assente o `offline_synthesizer`.
- **Profilo Read-Only Audit:** `SIAG-Scene-Analyzer` (`scope: read-only-visual-audit`) importa esclusivamente in `tmp/studio_audits/`, mai in `res://`.

### 4.3 Workflow Operativo (`studio_sync.py` + `import_studio_bundle.py`)
1. **Sync & Contratti:** `python tools/studio_sync.py --sync --check-contracts` verifica cloni, branch, hash e regole su tutti i 5 repo.
2. **Produzione Esterna:** ciascun tool SIAG genera un `.zip` conforme al proprio contratto (`expected_outputs` + `allowed_extensions`).
3. **Validazione Sicura:** `python tools/import_studio_bundle.py <bundle.zip>` esegue staging in `tmp/studio_inbox/` con guardie anti-zip-slip, anti-`NaN`/`Inf`, check dimensioni prop e filtro estensioni.
4. **Routing Pulito:** dati JSON/audio/shader verso `res://data/studio_overrides/` (non distruttivi), mesh 3D verso `res://assets/studio_3d/`, audit visivi verso `tmp/studio_audits/`.
5. **Verifica Post-Import:** eseguire `verify_project.tscn` + suite `LiveQaRunner` prima del commit separato su `C:\SLA`.

### 4.4 Mappa Responsabilità & Gate Sicurezza per i 5 Moduli
| Modulo | Responsabilità Primaria | Destinazione Import in `C:\SLA` |
| :--- | :--- | :--- |
| `SIAG-Visual-Physics-Studio` | Timing combattimento, preset VFX, hitfeel/physics, `.gdshader` e `.png` | `res://data/studio_overrides/` |
| `SIAG-Core-World-Architect` | Bilanciamento moveset (105), accessori (21), Utility AI e `BALANCE_DELTA.md` | `res://data/studio_overrides/` |
| `SLIAG-Audio-Lab` | Mapping audio su 5 bus (`Master`/`SFX`/`BGM`/`UI`/`Ambient`) e `.wav` | `res://data/studio_overrides/` |
| `SIAG-Scene-Analyzer` | Audit visivo read-only su `sla_scene_capture.zip`, report JSON e backlog | `tmp/studio_audits/` (mai `res://`) |
| `SIAG-3D-Asset-Forge` | Fighter, armi separate Livello 2, prop e arene `.glb` PBR/ORM + sidecar | `res://assets/studio_3d/` + `weapons_catalog.json` |

### 4.5 Vincoli Tecnici `SIAG-3D-Asset-Forge` (Godot 4.8 Forward+)
- **Sistema Coordinate:** `Y-Up`, `-Z Forward`, `1u = 1m`, `minY = 0` per fighter/prop centrati su `X=0, Z=0`; `grip_origin = (0,0,0)` per armi separate.
- **Rig & Mesh:** personaggi/creature con **1 solo `SkinnedMesh`** multi-gruppo, **1 sola `Skin`**, `colliderMode: "none"`.
- **Socket Standard (5):** `Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L` + marker `VFX_Base` / `VFX_Tip`.
- **Materiali PBR:** normal map **OpenGL (`+Y` up)**, texture **ORM impacchettate** (`R=AO`, `G=Roughness`, `B=Metallic`), sidecar `asset_meta.json` / `weapon_spec.json`.

---

## 5. Delta Drive & Conflitti Aperti

### 5.1 Conteggi per Tier (`docs/drive_manifest.json`)
- **Stato:** presente (`173` voci totali).
| Tier | Conteggio |
| :--- | :--- |
| `ACTIVE_BETA` | `144` |
| `BLOCKED` | `5` |
| `FROZEN_REF_ONLY` | `10` |
| `LEGACY_ARCHIVE` | `14` |

### 5.2 Riepilogo `DELTA_QUEUE.md` & Target SIAG
- **Stato:** presente (`183` righe estratte).
- **Distribuzione Target SIAG:** `3D-Asset-Forge`: `113`, `Core-World`: `70`.
| Voce Delta | Target SIAG | Stato |
| :--- | :--- | :--- |
| 03 Antico Torneo ShadowSlug/~ location/Arena 02: Whaiting room/Arena Slu | `3D-Asset-Forge` | `NEW (METADATA_ONLY)` |
| 03 Antico Torneo ShadowSlug/~ location/Arena 02: Whaiting room/📍 ARENA 0 | `3D-Asset-Forge` | `NEW (METADATA_ONLY)` |
| SLA_MASTER_BIBLE | `Core-World` | `NEW (METADATA_ONLY)` |
| TelegramUpdateConfig.txt | `Core-World` | `NEW (SKIPPED_BLOCKED)` |
| ~ TOP SECRET BUNKER FILE (database personaggi)/02 Sonny Sawjer [database | `3D-Asset-Forge` | `NEW (METADATA_ONLY)` |
| ~ TOP SECRET BUNKER FILE (database personaggi)/03 SansQlv [database]/58A | `3D-Asset-Forge` | `NEW (METADATA_ONLY)` |
| ~ TOP SECRET BUNKER FILE (database personaggi)/04 SansQlv (risvegliato)  | `3D-Asset-Forge` | `NEW (METADATA_ONLY)` |
| ~ TOP SECRET BUNKER FILE (database personaggi)/05 Aledez [database]/1A44 | `3D-Asset-Forge` | `NEW (METADATA_ONLY)` |
| ~ TOP SECRET BUNKER FILE (database personaggi)/06 DazZ [database]/F5FD7E | `3D-Asset-Forge` | `NEW (METADATA_ONLY)` |
| ~ TOP SECRET BUNKER FILE (database personaggi)/07 Manuelito El Cabron [d | `3D-Asset-Forge` | `NEW (METADATA_ONLY)` |
| 03 Antico Torneo ShadowSlug/~ location/Arena 02: Whaiting room/Arena Slu | `3D-Asset-Forge` | `MODIFIED (METADATA_ONLY)` |
| AI_SYNC_BRIDGE.md | `Core-World` | `MODIFIED (METADATA_ONLY)` |

### 5.3 Stato Fonti Locali Indicizzate
| Sorgente | Presente | Note |
| :--- | :--- | :--- |
| `docs/HANDOFF.md` | `SI` | attiva |
| `docs/version_state.json` | `SI` | attiva |
| `docs/ARCHITECTURE.md` | `SI` | attiva |
| `docs/ASSET_CATALOG.md` | `SI` | attiva |
| `docs/QA_MATRIX.md` | `SI` | attiva |
| `docs/VISUAL_REFERENCE_BIBLE.md` | `SI` | attiva |
| `docs/visual_reference_bible.json` | `SI` | attiva |
| `docs/drive_manifest.json` | `SI` | attiva |
| `docs/DRIVE_KNOWLEDGE_AUDIT.md` | `SI` | 53 righe |
| `tmp/drive_mirror/DELTA_QUEUE.md` | `SI` | attiva |
| `tools/studio_repos.json` | `SI` | attiva |
| `data/studio_overrides/weapons_catalog.json` | `SI` | attiva |

### 5.4 Conflitti / Gap Aperti
- Nessun conflitto strutturale rilevato sui file presenti.
- **[GAP QA]** Test E2E input 2P locale simultaneo (gamepad fisico / tastiera condivisa).
- **[GAP QA]** Migrazione dei restanti asset `.glb` legacy a `3DForge` (personaggi e prop pre-`3DForge`).
- **[GAP QA]** Profilazione *frametime* prolungata (`60+ s`) su GPU di fascia bassa.

### 5.5 Prossima Milestone — `Alpha 0.7` (Prossima milestone principale)
- **Obiettivo:** avviare il ciclo **`Alpha 0.7`** sul core stabilizzato post-`Alpha 0.6.9` (catalogo armi Livello 2: integrato (`3` armi)).
- **Priorità Pipeline:** nuovi asset `.glb` PBR/ORM da `SIAG-3D-Asset-Forge`, bundle dati SIAG via `tools/import_studio_bundle.py` e audit `SIAG-Scene-Analyzer`.
- **Gate QA Chiusura:** `verify_project.tscn` (0 orfani, 0 errori), `LiveQaRunner` (`gameplay`, `ui` `1080p`/`1200p`, `scene-capture`), `release_sync.py --master-bible`.
- **Delega Consigliata:** `[NEON + SUBAGENTI]` (`godot-coder` → `Gemini Helium (High)` per logica GDScript/Python; `godot-fast` → `Gemini Helium (Low)` per sidecar/JSON).
