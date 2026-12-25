# The Slaughter~out!? — Game Design Document (`Alpha 0.1 Baseline`)

> **Engine:** **Godot 4.8 (GDScript, Forward+)** · **Target:** Windows 64-bit / Linux / Steam Deck (60 FPS default su `Medium`)  
> **Base:** costruito sopra **`Beta 1.01`** (`tag: beta-1.01`) · **Fonte di verità:** GitHub `Galax083/51` (Drive `readonly`)

---

## 1. Premessa Narrativa & Nuovo Entry Point (`SlugBunkerHub.tscn`)

- **Identità narrativa:** il giocatore è un **investigatore esterno** (profilo agente federale/analista FBI) che accede a un terminale sotterraneo per esaminare fascicoli, simulazioni di combattimento e prove di un mondo post-nucleare.
- **Entry Point — Hub 3D Esplorabile (`SlugBunkerHub.tscn`):** spazio concettuale sospeso nel vuoto con estetica *Twin Peaks / Red Room / Goofy* (raggio `18–25 m`), esterni visibili oltre la vetrata con il capannone *Slaughter House* e neve volumetrica.
- **Stanze fisiche attive:**
  - `Antico Torneo ShadowSlug` — Hub Combattimento (Scontro Diretto 1v1, Torneo `4/8/12(bye)/16`, Armadio 21 accessori con toggle `ON/OFF`, Stanza dell'Allenamento `04`).
  - `Top Secret Bunker File` — database investigativo dei 7 fighter ufficiali con anteprima/test combo rapido.
  - `ID Me` — profilo e configurazione identità iniziale dell'investigatore.
  - `Album, Trofei & Prove` — dossier, reperti raccolti, jukebox e achievement.
  - `Slaughterhouse Research Files` — archivio lore, info, social e merchandising.
  - `Impostazioni` — preset grafici 2026 (`Low/Medium/High/Ultra`), audio 5 bus, accessibilità e controlli.
- **Varchi fisicamente sigillati (`LOCKED`):** `01 ~Nuovo Mondo~`, `02 Story Mode`, `Slug Bunker Protocol`, `Minigame Offline` e `Minigame Online`.

---

## 2. Combat System Ufficiale

- **Risorse:** **`1000 HP`** base, **`SP` (`0–100`)** per mosse speciali direzionali e **`JP` (`0–100`)** per *Jankie Link*. **`FP` (Final Bar)** disabilitata (`enabled = false`).
- **Roster ufficiale (7 fighter × 15 mosse data-driven = 105 mosse):** `Nastysean`, `Sonny Sawjer`, `SansQlv`, `SansQlv Risvegliato`, `Aledez`, `DazZ`, `Manuelito El Cabron`.
- **Difesa & Mobilità:** Parata su `L2`, sistema **Guard Break** progressivo, **Sostituzione** difensiva su `L1` con cooldown stile *Naruto Storm*.
- **Fisica & Collisioni:** 9 `CollisionLayer` dedicati (`World`, `ArenaWall`, `PlayerBody`, `EnemyBody`, `PlayerHurtbox`, `EnemyHurtbox`, `PlayerHitbox`, `EnemyHitbox`, `Destructibles`), Pushbox e Hurtbox separate; movimento, dash e knockback gestiti solo via `CharacterBody3D.velocity` + `move_and_slide()`.
- **Controlli ergonomici:** mappatura adattiva Pad/PC con calcolo `dot product` relativo al bersaglio.
- **Modalità stabili ereditate da `Beta 1.01`:** 10 arene buildate, Torneo `4/8/12(bye)/16`, 2P locale (`1P vs CPU`, `Pad vs Pad`, `KB+Mouse vs Pad`, `Tastiera Condivisa`), Armadio 21 accessori (`ON/OFF`), Utility AI a 4 difficoltà (`easy`/`normal`/`hard`/`master`), `PerfLogger.gd` e `DevOverlay.gd` (`F3`/`F9`).

---

## 3. Standard Visivo, Audio & Prestazioni 2026

- **UI:** tema unificato **Dark Glass Industrial** con copia conforme **1:1** delle reference Drive su 7 fighter e 10 arene.
- **Selezione Personaggi 3D:** presentazione scenica stile *Naruto Storm*.
- **Rendering:** **Cel/Toon-PBR 2026** + `Blend Shapes` facciali, **Shader Pre-Warming** all'avvio, 4 preset grafici scalabili (`SETTINGS_VERSION = 3`: `Low` 0.75 FSR 2.2, `Medium` default 60 FPS nativo, `High` SSAO + Fog leggera + 2 shadow lights + MSAA/TAA, `Ultra` SSAO + SSIL + SDFGI + Fog completa + 3 shadow lights).
- **Audio:** 5 Audio Bus con ducking dinamico su impatti, voci e transizioni.

---

## 4. Architettura Core (`Alpha 0.1`)

- **`EventBus.gd`** (Autoload): bus segnali tipizzati (`move_landed`, `jankie_link_started`, `substitution_triggered`, `match_finished`, `trophy_unlocked`, `evidence_collected`, `input_device_changed`, `settings_applied`).
- **`TimeScaleManager.gd`** (Autoload): gestione centralizzata di `Engine.time_scale` (hit-stop, KO slow-mo) con coda a priorità e reset garantito a `1.0` su cambio scena / `tree_exited`.
- **`FighterUtilityAI.gd`**: logica decisionale IA estratta da `FighterActor.gd`, eseguita a **10–15 Hz** (accumulatore `0.075 s`).
- **`TitleScreen.gd` modularizzato:** sottopannelli logici (Hub Combattimento, Selezione Personaggi, Selezione Arene) separati in componenti riutilizzabili per il futuro richiamo da `SlugBunkerHub.tscn` (`Alpha 0.2–0.3`).
- **`verify_project.gd`:** check orfani (`OBJECT_ORPHAN_NODE_COUNT == 0`), audit 7×15 mosse / 21 accessori / 10 arene / materiali inline, hook predisposto per `SlugBunkerHub.tscn`.

---

## 5. Estensioni Pianificate per Milestone (Alpha 0.2 → Alpha 0.10)

> Queste funzionalità sono **vincolate alla rispettiva milestone** e **NON vanno implementate in `Alpha 0.1`**:

- **`Alpha 0.2`:** *Anomalie Ambientali Red Room* nell'Hub 3D (micro-eventi atmosferici rari ogni 90–150 s: neon flicker + glitch CRT, sussurro spazializzato 3D o silhouette dietro la vetrata innevata).
- **`Alpha 0.5`:** *Input History Tape* (ultimi 12 input con icone adattive + durata frame) e *Frame Data Bar* (`Startup`/`Active`/`Recovery` + vantaggio hit/block) nella Stanza dell'Allenamento insieme al Drill Guidato.
- **`Alpha 0.6`:** *Hub 3D Reattivo ai Progressi (`DynamicHubProps.gd`)* (oggetti fisici persistenti nell'Hub legati ai progressi `ID Me`: trofei, polaroid sulla lavagna FBI, monitor campione) + *Incarichi Investigativi (`Bunker Contracts`)* (3 obiettivi dinamici che alzano il Rank Investigatore).
- **`Alpha 0.7`:** *Assegnazione Dispositivi 2P Locale + Controller Hot-Plug* (pausa automatica immediata su disconnessione gamepad durante un match).
- **`Alpha 0.9`:** *AssetPoolManager.gd* unificato (VFX/Decal/proiettili) + *Hot-Reload Bilanciamento JSON (`DevBalanceLoader.gd`)* richiamabile da `DevOverlay` (`F9`) tramite `user://balance_override.json`.
- **`Alpha 0.10`:** Audit *Safe-Zone* responsive su `1280×720`, `1920×1080`, `1920×1200` (16:10 handheld) e `21:9` + predisposizione leggera dell'interfaccia input-log per futuro `ReplayRecorder.gd` (post-Alpha).
