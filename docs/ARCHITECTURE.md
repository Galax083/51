# Architettura — The Slaughter~out!? (`Galax083/51`)

## 1. Panoramica & Stack

- **Engine:** Godot 4.8 (`Forward Plus`, PBR)
- **Versione progetto:** `Alpha 0.6.7` (`project.godot`)
- **Risoluzione base:** `1280×720` (`canvas_items`, aspect `expand`)
- **Convenzioni spaziali 3D:** `Y-Up`, `-Z Forward`, `1u = 1m`, origine a pavimento (`minY = 0`), centrato su `X = 0, Z = 0`
- **Pipeline 3D esclusiva:** `SIAG-3D-Asset-Forge` (`C:\SLA_Studio\SIAG-3D-Asset-Forge`) — normali OpenGL (`+Y` up), texture ORM impacchettate (`R=AO, G=Roughness, B=Metallic`), sidecar `asset_meta.json` / `weapon_spec.json` obbligatorio per ogni asset esportato. Restano attivi solo i **59 `.glb` di riserva** già presenti in `res://assets/models/`.

---

## 2. Albero del Progetto (essenziale)

| Percorso | Contenuto principale |
| :--- | :--- |
| `scenes/hub/` | Scena principale `SlugBunkerHub.tscn` (Hub 3D + onboarding `ID Me`) |
| `scenes/tournament/` | `tournament_arena.tscn` (Versus, Torneo, Stanza Allenamento 04) |
| `scenes/title/` | Overlay `TitleScreen` |
| `scenes/ui/` | Interfacce e terminali UI (es. `IdMeTerminalOverlay`) |
| `scenes/weapons/` | `WeaponActor.tscn` (Sistema Armi Separate Livello 2) |
| `scenes/debug/` | `DebugOverlay.tscn` (SLA Debug Suite Completa) |
| `scripts/weapons/` | `WeaponActor.gd` (stati `EQUIPPED`/`DROPPED`, disarmo fisico, raccolta) |
| `scripts/debug/` | `DebugSuite.gd`, `DebugGizmos3D.gd`, `RuntimeWatchdog.gd`, `ReproSnapshotExporter.gd` |
| `data/studio_overrides/` | `weapons_catalog.json` (3 armi canoniche) |
| `scenes/open_world/`, `scenes/story/`, `scenes/tools/` | Scene ausiliarie e strumenti |
| `scripts/autoload/` | Singleton globali (`GameDatabase`, `GameState`, `AudioManager`, `InputManager`, `SteamManager`) |
| `scripts/core/` | `EventBus`, `TimeScaleManager`, utility e layer condivisi (`CollisionLayers`) |
| `scripts/data/` | Definizioni dati e risorse |
| `scripts/hub/` | Logica Hub 3D e routing (`HubSceneRouter.gd`) |
| `scripts/dossier/` | `TopSecretBunkerFile.gd` (fascicolo fighter, tab, lista 15 mosse e lancio drill) |
| `scripts/tournament/` | Combat core (`FighterActor`, `FighterSimulation`, `CombatDatabase`, `FighterUtilityAI`, `TournamentBracket`, `TournamentMatch`, `ArenaBuilder`, `TrainingComboDrill.gd`) |
| `scripts/visual/` | Costruzione modelli e visual (`CharacterModelBuilder.gd`, ecc.) |
| `scripts/title/`, `scripts/ui/`, `scripts/tools/` | Menu titolo, `InputPromptManager`, `LiveQaRunner` |
| `resources/fighters/` | Schede lottatori (`*.tres`) |
| `resources/input/` | Configurazioni input (tema UI centralizzato in `scripts/ui/UiThemeFactory.gd`) |
| `assets/models/` | Modelli `.glb` e sidecar `.blueprint.json` (`accessories/`, `characters/`, `props/`, `weapons/`) |
| `tools/` | Script esterni di automazione (es. `run_live_qa.py`) |
| `docs/` | Documentazione tecnica (`ARCHITECTURE.md`, `ASSET_CATALOG.md`, `references/`) |

---

## 3. Autoload (`project.godot`)

| Singleton | Script | Responsabilità |
| :--- | :--- | :--- |
| `EventBus` | `res://scripts/core/EventBus.gd` | Segnali globali disaccoppiati tra moduli |
| `TimeScaleManager` | `res://scripts/core/TimeScaleManager.gd` | Controllo `Engine.time_scale` (hitstop, slow-mo, pausa) |
| `GameDatabase` | `res://scripts/autoload/GameDatabase.gd` | Catalogo centralizzato di fighter, mosse, accessori e asset |
| `GameState` | `res://scripts/autoload/GameState.gd` | Stato di sessione e salvataggio atomico v3 su `user://` |
| `AudioManager` | `res://scripts/autoload/AudioManager.gd` | Gestione SFX, musica e bus audio |
| `SteamManager` | `res://scripts/autoload/SteamManager.gd` | Integrazione Steam opzionale |
| `InputManager` | `res://scripts/autoload/InputManager.gd` | Astrazione input multi-device (Tastiera/Mouse, Joypad, 2P locale) |
| `InputPromptManager` | `res://scripts/ui/InputPromptManager.gd` | Glifi dinamici e prompt UI in base al dispositivo attivo |
| `HubSceneRouter` | `res://scripts/hub/HubSceneRouter.gd` | Transizioni e routing pulito tra Hub, overlay e arene |
| `LiveQaRunner` | `res://scripts/tools/LiveQaRunner.gd` | Runner in-engine per il ciclo automatizzato Live-First QA |
| `DebugSuite` | `res://scripts/debug/DebugSuite.gd` | SLA Debug Suite Completa (default OFF al boot, hotkey `F3`/`F4`/`F5`/`F6`/`F7`/`F9`) |

### Moduli Core Congelati (Read-only)

- **Combat (`1000 HP / SP / JP`):** `FighterActor`, `FighterSimulation`, `CombatDatabase`
- **Roster & Mosse:** 7 fighter × 15 mosse (`105` totali)
- **Arene:** 10 arene (`ArenaBuilder`)
- **Torneo & Modalità:** Torneo `4/8/12/16` (`TournamentBracket`), 2P locale
- **Accessori:** 21 accessori sempre attivi (zero toggle ON/OFF), cap anti-accumulo in `StatModifier.gd` e migrazione salvataggio v3 non distruttiva.
- **IA:** Utility AI (`FighterUtilityAI`)
- **Persistenza:** salvataggio v3 atomico (`GameState.gd`)
- **Onboarding & Routing:** `IdMeTerminalOverlay.gd`, `HubSceneRouter.gd`

---

## 4. Flussi Core

1. **Avvio e Onboarding:**
   `SlugBunkerHub.tscn` (Hub 3D + terminale `ID Me`) → `HubSceneRouter` / `TitleScreen` overlay → `tournament_arena.tscn` (`TournamentMatch.gd` per Versus, Torneo o Stanza Allenamento 04) → ritorno pulito all'Hub.
2. **Pipeline Input & Collisioni:**
   Azioni unificate in `project.godot` (`move_*`, `jump`, `attack_light`, `attack_heavy`, `substitution`, `jankie_link`, `atk_1..4`, `interact`, `switch_*`), layer fisici centralizzati (`CollisionLayers`) e prompt aggiornati da `InputPromptManager`.
3. **Ciclo Live-First QA:**
   `tools/run_live_qa.py` avvia il gioco con sandbox isolata e dialoga con l'autoload `LiveQaRunner.gd`, salvando log/artefatti in `tmp/live_qa/`.

---

## 5. Percorsi Dati & Persistenza

- `user://` — salvataggio v3 atomico gestito da `GameState.gd`
- `user://live_qa_sandbox` — profilo isolato per test QA automatizzati
- `res://resources/fighters/*.tres` — definizioni fighter
- `res://assets/models/**` — modelli 3D e sidecar `.blueprint.json`
- `tmp/live_qa/` — output temporanei QA (ignorato da Git)
- `builds/` — export/build locali (ignorato da Git)

---

## 6. Ecosistema `C:\SLA_Studio\` & Bridge (`Alpha 0.6.1`–`Alpha 0.6.4`)

- **5 repo esterni separati in `C:\SLA_Studio\`** (mai annidati in `C:\SLA`, `5/5` scrivibili): `SIAG-Visual-Physics-Studio` (migrato su `Galax083/SIAG-Visual-Physics-Studio`, `upstream-legacy` preservato), `SIAG-Core-World-Architect`, `SLIAG-Audio-Lab`, **`SIAG-Scene-Analyzer`** (`e05a071`, `scope: "read-only-visual-audit"`, lettura `hardware_budget` da `sla_master_bible.json`) e **`SIAG-3D-Asset-Forge`** (`C:\SLA_Studio\SIAG-3D-Asset-Forge`, `scope: "3d-asset-forge"`, unico autorizzato a `.glb` + PBR + `asset_meta.json` / `weapon_spec.json` via `tools/import_studio_bundle.py`), gestiti tramite `tools/studio_sync.py` + `tools/studio_repos.json` (`5/5 [OK]`). Restano solo i **59 `.glb` di riserva** in `res://assets/models/` finché non sostituiti da asset `SIAG-3D-Asset-Forge` approvati.
- **Drive Full Mirror & Delta Analyzer (`Alpha 0.6.4`):** `tools/drive_sync_analyzer.py` (`tmp/drive_mirror/` con `.gdignore`, `docs/drive_manifest.json`, `docs/DRIVE_KNOWLEDGE_AUDIT.md`, blocco file `BLOCKED`).
- **Living Game Design & Version Bible (`Alpha 0.7 — Step 7A.4`):** `tools/build_master_bible.py` → `docs/SLA_MASTER_BIBLE.md` (7 sezioni) + `docs/sla_master_bible.json` validato da `docs/schemas/sla_master_bible.schema.json`. Politica release in `tools/release_sync.py`: patch `0.X.Y` / step intermedi (`--local-step`) solo locali (`< 950` car., NO push/tag/Release) vs principali `0.X` complete (`<= 2.000` car.).
- **Customizations SIAG-First (`Alpha 0.6.4`):** `GEMINI.md` rimosso e fuso in `AGENTS.md`, `.agents/rules/godot-48.md`, skill `gemini-sync` aggiornata e `.agents/skills/siag-studio/SKILL.md`.
- **Visual Capture Pipeline (`Alpha 0.6.2`):** `tools/run_live_qa.py --suite scene-capture` → `tmp/scene_captures/sla_scene_capture.zip` (`capture_index.json` + PNG `1280×720` / `1920×1080` / `1920×1200`) → `SIAG-Scene-Analyzer` → `tools/import_studio_bundle.py` (profilo `read-only-visual-audit` verso `tmp/studio_audits/`, mai in `res://`).
- **Pipeline Media Veo (`Alpha 0.6.3`):** `tools/inspect_video_loop.py` valida e converte in `.ogv` Theora muto (`640×360@24fps`, `res://assets/video/monitors/*.ogv`) → `DiegeticVideoMonitor.tscn` su Hub 3D, Top Secret Bunker File e Antico Torneo Shadow Slug.
- **Visual Reference Bible (`Alpha 0.6.3`):** `docs/VISUAL_REFERENCE_BIBLE.md` / `docs/VISUAL_REFERENCE_BIBLE.json`.
- **Importazione & validazione sicura (`tools/import_studio_bundle.py`):** staging in `tmp/studio_inbox/` (e `tmp/studio_audits/` per gli audit read-only), guardie anti-zip-slip, anti-`NaN`/`Inf`, divieto mesh 3D fuori `SIAG-3D-Asset-Forge` e validazione di `sla_bundle_manifest.json` (`23/23 PASS`).
- **Layer runtime non distruttivo:** `scripts/core/StudioOverridesLoader.gd` + hook opzionale in `scripts/autoload/AudioManager.gd` + 5 bus audio (`Master`, `SFX`, `BGM`, `UI`, `Ambient`) in `default_bus_layout.tres`.

---

## 7. Moduli `Alpha 0.6.5`

- **Sistema Armi Separate Livello 2:** `scripts/weapons/WeaponActor.gd`, `scenes/weapons/WeaponActor.tscn`, `data/studio_overrides/weapons_catalog.json`.
  - 3 armi canoniche: `chainsaw_sawjer`, `bone_claws_awakened`, `goat_skull_totem`.
  - Stati `EQUIPPED` / `DROPPED` con `RigidBody3D` su layer `DESTRUCTIBLES`/`DEBRIS_MASK`.
  - Clamp anti-OOB `y >= -2.0`, raccolta `<= 1.4m` e unarmed fallback `0.78x`.
- **SLA Debug Suite Completa:** Autoload `DebugSuite` (`scripts/debug/DebugSuite.gd`), `scenes/debug/DebugOverlay.tscn`, `DebugGizmos3D.gd`, `RuntimeWatchdog.gd`, `ReproSnapshotExporter.gd`.
  - Hook non distruttivi su `TimeScaleManager.gd`, `EventBus.gd` e `DevOverlay.gd`.
  - Hotkey `F3`/`F4`/`F5`/`F6`/`F7`/`F9`, **default OFF al boot**, dump in `tmp/debug_dumps/`.

---

## 8. Pipeline Reference-to-3D 2026 (`Alpha 0.6.7`)

- **Pipeline Dual-Mode (Stylized PBR 2K):** `SIAG-3D-Asset-Forge` (`https://github.com/Galax083/SIAG-3D-Asset-Forge`, commit `e5d703b`) produce asset 2K con texture ORM impacchettate (`R=AO, G=Roughness, B=Metallic`) e normal map OpenGL (`+Y` up), importati tramite `tools/import_studio_bundle.py`.
- **Switch prioritario non distruttivo:** risoluzione automatica `res://assets/studio_3d/` → fallback `res://assets/models/` senza rimuovere gli asset legacy ancora referenziati.
- **Bridge `Skeleton3D`:** sincronizzazione proxy `Skeleton3D` e socket standard tra `CharacterModelBuilder.gd` e `WeaponActor.gd`.

---

## 9. Budget Prestazioni GTX 650 Ti BOOST 2 GB VRAM (`Alpha 0.7 — Step 7A.4`)

- **`project.godot`:** compressione texture `BPTC/S3TC`, Texture Streaming `448 MB`, `MSAA OFF`.
- **`RenderPipeline2026.gd`:** `SHADOW_ORTHOGONAL` sui preset Low/Medium (`<= 1` luce con ombre sulle arene).
- **Batching & Merge:** merge statico in `LibraryPrefab` e batching `MultiMeshInstance3D` in `ArenaBuilder` / `SlugBunkerHub`.
- **`SubViewport`:** modalità `UPDATE_WHEN_VISIBLE` / `UPDATE_DISABLED` per eliminare render off-screen superflui.
- **Risultato:** draw call `<= 250` su tutte le scene (`hub_3d` 186, `arena_01` 215, `owl_cave` 206, `training/monastero` 237, `dossier` 214–222), frametime steady-state 48–56 ms.
