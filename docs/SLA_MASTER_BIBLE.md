# The Slaughter~out!? — Living Game Design & Version Bible

> Guida viva e condivisa tra autore e assistenti. Le parti descrittive sono pensate per essere lette a colpo d'occhio; i riquadri contrassegnati come generati vengono aggiornati in automatico dal compilatore.

## A Colpo d'Occhio

- **Dove siamo oggi:** Siamo appena entrati nel ciclo Beta 1.1.1, dopo aver chiuso Beta 1.1. Il cuore del gioco e' gia' giocabile dall'inizio alla fine: puoi entrare nel bunker, esplorare i fascicoli, affrontare incontri singoli, tornei e la stanza d'allenamento.
- **Cosa c'e' gia' nel gioco:** Nel gioco trovi sette lottatori con identita' visiva ben distinta e il manichino da allenamento, centocinque mosse complessive, dieci arene gia' costruite, ventuno accessori sempre attivi con limiti di equilibrio, un torneo fino a sedici partecipanti e sfide in locale anche in due giocatori.
- **Cosa stiamo rifinendo adesso:** Stiamo rendendo il gioco fluido e reattivo anche su computer piu' datati, rifinendo i modelli dei personaggi con la nuova fabbrica grafica interna, portando i filmati sui monitor del bunker e adottando una guida piu' chiara per chiunque voglia seguire i progressi.
- **Prossimo passo concreto:** Il passo successivo consiste nel tagliare le chiamate grafiche superflue nelle arene e nell'allenamento, riprendere la produzione del pilota Sonny Sawjer con la sua motosega e pubblicare aggiornamenti locali leggibili prima del grande pacchetto completo dedicato a questa fase.

<!-- BEGIN GENERATED: snapshot_meta -->
| Informazione | Valore Corrente |
| :--- | :--- |
| Aggiornamento | `2026-12-27T18:39:00Z` |
| Ultima versione chiusa | `Beta 1.1` (tag `beta-1.01`) |
| Ciclo attivo | **`Beta 1.1.1`** |
| Stato locale progetto | `0b3047f` (`main` · `DIRTY`) |
| Moduli creativi connessi | `5/5` in `C:\SLA_Studio` |
| Sincronizzazione Drive | `1ld0j6fKRGQrjnEI2qm6i21x_a5vtg8Z_DWG8_IbYZ30` (`SLA_MASTER_BIBLE`) |
<!-- END GENERATED: snapshot_meta -->

---

## 1. Visione, Pilastri e Anti-Pilastri

Il giocatore veste i panni di un investigatore esterno entrato in un bunker sospeso nel vuoto per esaminare fascicoli, nastri e simulazioni di combattimento legate a un mondo post-nucleare.

### Pilastri
- Picchiaduro d'atmosfera sporca e investigativa: il giocatore e' un analista dentro un bunker sospeso nel vuoto.
- Identita' visiva netta e leggibile: streetwear scuro, fascicoli consumati e terminali verdi a fosforo.
- Combattimento diretto ma leggibile: risorse chiare, difese reattive e zero sovraccarico numerico.
- Scorrevolezza garantita anche su schede video storiche grazie a limiti hardware severi.

### Anti-Pilastri
- Niente barre superflue o effetti caotici che nascondono la lettura degli attacchi.
- Niente menu complicati con interruttori di attivazione per ogni singolo accessorio.
- Niente strumenti esterni obsoleti o asset artigianali fuori dalla catena di produzione ufficiale.
- Niente riscritture distruttive di scene, impostazioni o moduli stabili senza un motivo preciso.

---

## 2. Roster, Armi e Accessori

Il cast canonico comprende **7 fighter ufficiali** piu' il manichino da allenamento **Mokujin Stage II**. Ogni fighter dispone di 15 mosse data-driven per un totale di **105 mosse**.

<!-- BEGIN GENERATED: roster_table -->
| # | Fighter | Codice Dossier | Arma Separata (Livello 2) | Socket Grip / Holster | Modalita' | Palette HEX |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `01` | **01 Nastysean** | `15120031570` | Unarmed | — | — | `#FF6A00` `#E85D04` `#EAEAEA` `#D9A441` |
| `02` | **02 Sonny Sawjer** | `17120031570` | `chainsaw_sawjer` | `Socket_Hand_R` / `Socket_Back` | `always_held` | `#FF1E1E` `#FF6A00` `#E85D04` `#EAEAEA` |
| `03` | **03 SansQlv** | `29040073754` | Unarmed | — | — | `#1C1C1E` `#2D3A4B` `#151517` `#EAEAEA` |
| `04` | **04 SansQlv (Risvegliato)** | `29040073757` | `bone_claws_awakened` | `Socket_Hand_R` / `Socket_Back` | `always_held` | `#EAE6DF` `#1C1C1E` `#2D3A4B` `#151517` |
| `05` | **05 Aledez** | `16070030333` | Unarmed | — | — | `#6B4423` `#F2F2F2` `#3B587A` `#C8CDD4` |
| `06` | **06 DazZ** | `16070060666` | *(opzionale)* | — | `optional` | `#1A171C` `#FF2424` `#4A1820` `#F2F2F2` |
| `07` | **07 Manuelito El Cabron** | `08050097132` | `goat_skull_totem` | `Socket_Hand_R` / `Socket_Hip_L` | `draw_on_attack` | `#2F3329` `#1B1C20` `#2648A8` `#C8CDD4` |
| `D1` | **Mokujin Stage II** | `TRAINING` | Unarmed (dummy) | — | — | `#B59B73` `#6B4423` |
<!-- END GENERATED: roster_table -->

### Silhouette e Dettagli Visivi dei 7 Fighter
- **01 Nastysean:** white oversized t-shirt (#EAEAEA), bright orange cargo pants (#E85D04), black sneakers with orange flames/laces. *Dettagli:* backward black snapback with orange visor (#FF6A00) and white graffiti tag, spiky black hair, blank white eyes.
- **02 Sonny Sawjer:** white oversized t-shirt (#EAEAEA), bright orange cargo pants (#E85D04), black sneakers with orange laces/flames. *Dettagli:* backward black snapback with orange visor (#FF6A00) and white graffiti, golden wheat stalk in mouth, red eyes on black sclera (#FF1E1E).
- **03 SansQlv:** black hoodie with raised hood (#1C1C1E), dark washed blue-grey baggy jeans (#2D3A4B), black sneakers (#151517). *Dettagli:* short straight black hair on forehead, scowling white eyes.
- **04 SansQlv (Risvegliato):** black hoodie (#1C1C1E), dark baggy jeans (#2D3A4B), black sneakers with white laces/sole (#151517). *Dettagli:* left half-face white bone skull (#EAE6DF) with glowing white pupil, skeletal left hand, large segmented bone wings/blades on back.
- **05 Aledez:** white tank top with 'ALEDEZ' text on chest (#F2F2F2), medium light-blue baggy jeans (#3B587A), chunky black-and-white sneakers. *Dettagli:* medium brown hair with middle part (#6B4423), black pixelated sunglasses (#111111/#FFFFFF), big smile.
- **06 DazZ:** white tank top (#F2F2F2), light-blue baggy jeans (#3B587A), chunky black-and-white sneakers. *Dettagli:* charred dark skin with black smoke aura around shoulders/arms, large curved black horns (#1A171C), spiky black hair.
- **07 Manuelito El Cabron:** long tattered black overcoat with lowered hood (#2F3329), black t-shirt, studded belt with chains, black cargo pants (#1B1C20), blue sneakers with white toe cap and sole (#2648A8). *Dettagli:* curly black mullet hair shaved on sides, blank staring white eyes, toothpick in mouth.

### Le 3 Armi Separate Livello 2 Canoniche
Le armi non vengono mai fuse nella mesh del personaggio: nascono come file separati con origine sull'impugnatura e si agganciano ai 5 socket standard.

<!-- BEGIN GENERATED: weapons_table -->
| Weapon ID | Nome | Proprietario | Grip | Holster | Draw Mode | Livello |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `chainsaw_sawjer` | Motosega di Sawjer | `sonny_sawjer` | `Socket_Hand_R` | `Socket_Back` | `always_held` | `2` |
| `bone_claws_awakened` | Artigli d'Osso Risvegliati | `sansqlv_awakened` | `Socket_Hand_R` | `Socket_Back` | `always_held` | `2` |
| `goat_skull_totem` | Totem Teschio di Capra | `manuelito` | `Socket_Hand_R` | `Socket_Hip_L` | `draw_on_attack` | `2` |
<!-- END GENERATED: weapons_table -->

### 21 Accessori Sempre Attivi (con Cap Anti-Accumulo)
- **Politica canonica (`always_active_with_caps`):** i **21 accessori** del gioco restano **sempre attivi**, **senza toggle ON/OFF** manuali.
- **Cap anti-accumulo:** ogni statistica modificata (danno, difesa, rigenerazione, consumo trasformazione es. `jeff` `-15%`) e' limitata da soglie massime/minime per impedire combinazioni sbilanciate.
- **Catalogo armi override:** importato (`3` voci in `weapons_catalog.json`).

---

## 3. Arene, Hub 3D e Atmosfera

Il gioco ruota attorno all'Hub 3D esplorabile **SlugBunkerHub** (12 varchi fisici, inclusi quelli sigillati per le espansioni future) e a **10 arene** di combattimento. L'atmosfera fonde estetica *Dreamcore / Twin Peaks*, fascicoli *Bureau CLASSIFIED* e terminali verdi *CRT Phosphor*.

<!-- BEGIN GENERATED: arenas_table -->
| Slot | Arena ID | Note Sceniche |
| :--- | :--- | :--- |
| `01` | `parcheggio_slug` | 15m x 10m, wall/ceiling bounce, `GroundPotholeDecal` |
| `02` | `sala_attesa` | Interno Dreamcore / Bureau, prop reattivi |
| `03` | `owl_cave_arena` | Caverna Twin Peaks, luce soffusa |
| `04` | `ny_piazza_centrale` | Urbana notturna, test IA vs prop |
| `05` | `ny_madonnina` | Esterno shrine con copertura verticale |
| `06` | `silence_forest` | Foresta nebbiosa, check rapido E2E |
| `07` | `ny_cimitero` | Cimitero gotico, check rapido E2E |
| `08` | `arena_08_slot` | Arena canonica Batch A/B |
| `09` | `arena_09_slot` | Arena canonica Batch A/B |
| `10` | `arena_10_slot` | Arena canonica Batch A/B |
<!-- END GENERATED: arenas_table -->

| Gruppo Palette | Valori HEX Canonici |
| :--- | :--- |
| `ui_crt` | bg: `#09140E` · phosphor_primary: `#39FF14` · phosphor_soft: `#5CE65C` · accent_cyan: `#2EC4E6` |
| `bureau_dossier` | manila_folder: `#D9C59A` · dossier_paper: `#EFE7D3` · stamp_red: `#B82525` · post_it: `#F5E663` |
| `dreamcore_bunker` | concrete_moss: `#1A2E25` · velvet_burgundy: `#4A1A1A` · hazard_yellow: `#D4A72C` · hazard_black: `#141414` |
| `streetwear_accents` | orange_visor: `#FF6A00` · cargo_orange: `#E85D04` · wheat_gold: `#D9A441` · silver_chain: `#C8CDD4` · blood_red: `#FF1E1E` · bone_white: `#EAE6DF` · demon_red: `#FF2424` · royal_blue: `#2648A8` |
| `arena02_waiting_room` | night_sky: `#101726` · dark_grass: `#233A22` · dirt_ground: `#4C3E2E` · warm_beige_sofa: `#C7A675` · warm_worklight: `#FFE2A8` · weathered_brick: `#7D4E3D` |

- **Varchi sigillati (`LOCKED`):** `01 ~Nuovo Mondo~`, `02 Story Mode`, `Slug Bunker Protocol`, `Minigame Offline/Online`.
- **Monitor diegetici video:** `DiegeticVideoMonitor.tscn` con loop `.ogv` Theora muti (presenti su disco: `0`; fallback `Dark Glass Industrial`).

### Stanze Fisiche Attive nell'Hub 3D
| Stanza / Terminale | Ruolo nel Bunker |
| :--- | :--- |
| **Antico Torneo ShadowSlug** | Hub combattimento: Scontro Diretto 1v1, Torneo `4/8/12(bye)/16`, Accessori e Allenamento `04`. |
| **Top Secret Bunker File** | Database investigativo dei 7 fighter con viewport 3D e 5 drill guidati. |
| **ID Me** | Profilo investigatore, salvataggio atomico v3 e stato progressi. |
| **Album, Trofei & Prove** | Reperti raccolti, jukebox, fascicoli e obiettivi sbloccati. |
| **Slaughterhouse Research Files** | Archivio lore, informazioni di progetto e collegamenti ufficiali. |
| **Impostazioni** | Qualita' grafica, audio su 5 bus, accessibilita' e controlli. |

### UI Diegetica e Direzione Artistica 2026
- **Schermata Iniziale:** acid green grunge logo, green phosphor CRT terminal, cartelle dossier: `SLAUGHTERHOUSE RESEARCH FILES`, `SLUG BUNKER PROTOCOL`, `TOP SECRET BUNKER FILE`.
- **Antico Torneo:** banner `蛞蝓 SLUG` con menu CRT: `01 Scontro Diretto`, `02 Antico Torneo`, `03 Abbigliamento & Potenziamenti`, `04 Stanza dell'Allenamento`.
- **Stile 3D:** `2026 Stylized PBR 2K Streetwear` · fighter `8000-25000` tris · armi `2000-8000` tris · texture `2048x2048`.

---

## 4. Regole di Combattimento e Bilanciamento

| Sistema / Risorsa | Valore Canonico | Note di Bilanciamento |
| :--- | :--- | :--- |
| **Salute (`HP`)** | `1000` | Base uniforme per tutti i 7 fighter e il dummy Mokujin. |
| **Speciale (`SP`)** | `0-100` | Alimenta le mosse speciali direzionali. |
| **Jankie Link (`JP`)** | `0-100` | Catene avanzate e burst tattico. |
| **Final Bar (`FP`)** | `DISABILITATA` | Tenuta spenta per mantenere chiarezza in combattimento. |
| **Parata / Guard Break** | `L2` | Rottura guardia progressiva con drop arma separata. |
| **Sostituzione** | `L1` | Manovra difensiva con cooldown stile arena fighter. |
| **Moveset** | `7 x 15 = 105` | Dati guidati da file esterni senza hardcode in scena. |
| **Accessori (`21`)** | `always_active_with_caps` | Tutti attivi senza toggle ON/OFF; cap su bonus e costi (es. `jeff` `-15%`). |
| **Intelligenza Artificiale** | `4 livelli` | `easy`, `normal`, `hard`, `master` (10-15 Hz su `FighterUtilityAI`). |

### Modalita' di Gioco Attive
- **Scontro Diretto 1v1:** 1P vs CPU, Pad vs Pad, KB+Mouse vs Pad o tastiera condivisa.
- **Antico Torneo:** tabelloni da `4`, `8`, `12` (con bye) e `16` partecipanti con reset completo tra round.
- **Stanza Allenamento 04:** dummy **Mokujin Stage II**, reset istantaneo e 5 drill guidati (`base`, `guard_break`, `special_sp`, `jankie_link`, `substitution_l1`).

---

## 5. Roadmap & Registro Schede Patch Locali

### Opzione A — Percorso Versioni Principali
| Milestone | Obiettivo Principale |
| :--- | :--- |
| **`Alpha 0.7`** | Fabbrica 3D canonica, budget prestazionale su hardware datato, Bibbia vivente e politica release 0.X/0.X.Y. |
| **`Alpha 0.8`** | Completamento modelli 2K approvati, armi separate rifinite, arene PBR 2K e loop video diegetici sui monitor. |
| **`Alpha 0.9`** | Bilanciamento finale 105 mosse e 21 accessori con cap, hot-reload dati, pool VFX/decal e polish audio. |
| **`Beta 1.0`** | Feature freeze, rifinitura responsive 16:9/16:10/21:9, QA E2E completa e prima build pubblica stabile. |
| **`Post-Beta 1.1+`** | Replay, nuovi contenuti narrativi nei varchi oggi sigillati, modalità extra e supporto post-lancio. |

### Registro Schede Patch Locali (`0.7.1 - 0.7.9`, Triage P0 / P1 / P2)
Le patch `0.X.1-0.X.9` sono **solo locali**: nessun `git push`, nessun tag Git, nessuna GitHub Release, nessun export Windows; solo verifica locale, aggiornamento Bibbia/ponte e changelog umano `< 950` caratteri su Discord/Telegram.

<!-- BEGIN GENERATED: patch_cards_table -->
| Patch | Priorita' | Focus | Stato |
| :--- | :--- | :--- | :--- |
| `0.7.1` | **P0** | Ottimizzazione draw call e frame pacing arena/training/preview 3D (target 60 FPS / <= 250 draw call). | `pianificata` |
| `0.7.2` | **P0** | Rilancio pilota Sonny Sawjer + motosega texturizzati e validazione visiva utente. | `in attesa quota` |
| `0.7.3` | **P1** | Import batch monitor diegetici video .ogv al posto del fallback Dark Glass. | `pianificata` |
| `0.7.4` | **P1** | Accessori sempre attivi con cap anti-accumulo e verifica equilibrio in torneo/training. | `pianificata` |
| `0.7.5` | **P1** | Assegnazione dispositivi 2P locale e pausa automatica su disconnessione gamepad. | `pianificata` |
| `0.7.6` | **P2** | Polish leggibilità UI su 1280x720, 1920x1080 e 1920x1200. | `pianificata` |
| `0.7.7` | **P2** | Rifinitura audio dinamico e volumi su 5 bus. | `pianificata` |
| `0.7.8` | **P2** | Audit visivo completo di chiusura ciclo e pulizia warning minori. | `pianificata` |
| `0.7.9` | **P1** | Congelamento finale patch e preparazione rilascio principale Alpha 0.8. | `pianificata` |
<!-- END GENERATED: patch_cards_table -->

---

## 6. Registro delle Decisioni & Cimitero delle Idee Scartate

### Decision Log
| ID | Ambito | Decisione Confermata |
| :--- | :--- | :--- |
| `DEC-01` | **Bibbia Vivente** | 7 sezioni canoniche + apertura umana + validazione schema automatica. |
| `DEC-02` | **Accessori** | Tutti e 21 sempre attivi senza toggle ON/OFF, governati da cap anti-accumulo. |
| `DEC-03` | **Release 0.X.Y vs 0.X** | Patch 0.X.Y solo locali (changelog < 950 car.); release 0.X complete (changelog <= 2.000 car.). |
| `DEC-04` | **Segreti release** | Credenziali Discord/Telegram esclusivamente in C:\SLA\.env.local (DRIVE_FETCH=0). |
| `DEC-05` | **Budget hardware** | Target fisso GTX 650 Ti BOOST 2 GB VRAM: 60 FPS, max 250 draw call, 1600 MiB VRAM, 512 MB streaming. |

### Cimitero delle Idee Scartate
- Vecchio generatore 3D esterno rimosso definitivamente dal disco locale (i 59 modelli in res://assets/models/ restano come sola riserva).
- Blender legacy e script di generazione mesh esterni fuori dalla pipeline ufficiale.
- Interruttori ON/OFF manuali sui 21 accessori.
- Vecchi documenti di progetto v1.1-v1.11 (Beta 1.01), archivi zip nella coda di anteprima e cartella di smaltimento.
- Barra finale FP disabilitata e varchi narrativi ancora sigillati fino alle milestone dedicate.

---

## 7. Appendice Tecnica (per l'AI)

### 7.1 Budget Hardware Target
<!-- BEGIN GENERATED: hardware_budget -->
| Parametro | Valore Vincolante |
| :--- | :--- |
| `gpu_target` | **`GTX 650 Ti BOOST 2 GB VRAM`** |
| `target_fps` | `60` |
| `max_draw_calls` | `250` |
| `max_vram_mib` | `1600` |
| `texture_streaming_mb` | `512` |
<!-- END GENERATED: hardware_budget -->

### 7.2 I 5 Moduli SIAG (`Galax083/*`)
<!-- BEGIN GENERATED: siag_repos -->
| ID Modulo | URL Origin | Branch / Commit | Stato | Scope |
| :--- | :--- | :--- | :--- | :--- |
| **`SIAG-Visual-Physics-Studio`** | `https://github.com/Galax083/SIAG-Visual-Physics-Studio` | `main` @ `0efc0cf` | `CLEAN` | `override-data-bundle` |
| **`SIAG-Core-World-Architect`** | `https://github.com/Galax083/SIAG-Core-World-Architect` | `main` @ `c867604` | `CLEAN` | `override-data-bundle` |
| **`SLIAG-Audio-Lab`** | `https://github.com/Galax083/SLIAG-Audio-Lab` | `main` @ `e392646` | `CLEAN` | `override-data-bundle` |
| **`SIAG-Scene-Analyzer`** | `https://github.com/Galax083/SIAG-Scene-Analyzer` | `main` @ `a324904` | `CLEAN` | `read-only-visual-audit` |
| **`SIAG-3D-Asset-Forge`** | `https://github.com/Galax083/SIAG-3D-Asset-Forge` | `main` @ `7f0cb36` | `CLEAN` | `3d-asset-forge` |
<!-- END GENERATED: siag_repos -->

| Modulo SIAG | Responsabilita' Primaria | Destinazione in `C:\SLA` |
| :--- | :--- | :--- |
| `SIAG-Visual-Physics-Studio` | Timing, preset VFX, hitfeel, `.gdshader` e `.png` | `res://data/studio_overrides/` |
| `SIAG-Core-World-Architect` | Bilanciamento 105 mosse, 21 accessori e Utility AI | `res://data/studio_overrides/` |
| `SLIAG-Audio-Lab` | Mapping audio su 5 bus (`Master`/`SFX`/`BGM`/`UI`/`Ambient`) e `.wav` | `res://data/studio_overrides/` |
| `SIAG-Scene-Analyzer` | Audit visivo read-only di `sla_scene_capture.zip` | `tmp/studio_audits/` (mai `res://`) |
| `SIAG-3D-Asset-Forge` | Fighter, armi separate, prop e kit materiali `.glb` PBR/ORM | `res://assets/studio_3d/` |

### 7.3 Contratti Bundle & Coordinate Godot 4.8 Forward+
- **Coordinate:** `Y-Up`, `-Z Forward`, `1u = 1m`, `minY = 0` (fighter/prop centrati `X=0, Z=0`), `grip_origin = (0,0,0)` armi.
- **Rig & Materiali:** 1 solo `SkinnedMesh` + 1 sola `Skin`, `colliderMode: "none"`, normal map **OpenGL (`+Y` up)**, texture **ORM impacchettate** (`R=AO, G=Roughness, B=Metallic`).
- **Socket Standard (5):** `Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L` + `VFX_Base`/`VFX_Tip`.
- **Gate import:** `tools/import_studio_bundle.py` (manifest `sla_bundle_manifest.json`, staging `tmp/studio_inbox/`, audit in `tmp/studio_audits/`, fighter `visual_approved: true` solo da `cloud_api`/`free_bridge`).
- **Estensioni vietate fuori Forge:** `.glb`, `.gltf`, `.obj`, `.fbx`, `.blend`, `.gd`, `.tscn`, `.js`, `.cs`, `.exe`, `.bat`, `.ps1`.

### 7.4 Percorsi Runtime, Autoload, QA Matrix & Moduli Protetti
| Autoload (11) | Responsabilita' Primaria |
| :--- | :--- |
| `EventBus` | Segnali globali tipizzati disaccoppiati |
| `TimeScaleManager` | Controllo `Engine.time_scale` (hitstop, slow-mo, pausa) |
| `GameDatabase` | Catalogo centralizzato fighter, mosse, accessori e asset |
| `GameState` | Stato di sessione e salvataggio atomico v3 su `user://` |
| `AudioManager` | SFX, BGM, 5 bus audio e hook override studio |
| `SteamManager` | Integrazione Steam opzionale |
| `InputManager` | Astrazione input tastiera/mouse, joypad e 2P locale |
| `InputPromptManager` | Glifi dinamici in base al dispositivo attivo |
| `HubSceneRouter` | Transizioni pulite tra Hub, overlay e arene |
| `LiveQaRunner` | Runner in-engine per suite automatizzate Live QA |
| `DebugSuite` | Singleton core progetto |

<!-- BEGIN GENERATED: runtime_counts -->
| Percorso | Ruolo | Conteggio |
| :--- | :--- | :--- |
| `res://assets/studio_3d/` | Asset ufficiali `SIAG-3D-Asset-Forge` | `10` `.glb` |
| `res://assets/models/` | Modelli di riserva legacy (non cancellare) | `59` `.glb` / `21` `.blueprint.json` |
| `res://assets/video/monitors/` | Loop `.ogv` Theora muti per monitor | `0` `.ogv` |
| `res://resources/fighters/` | Definizioni lottatori | `7` `.tres` |
| `res://data/studio_overrides/` | Override JSON non distruttivi | `weapons_catalog`: `SI` |
<!-- END GENERATED: runtime_counts -->

<!-- BEGIN GENERATED: qa_status -->
| Verifica QA | Esito / Riferimento |
| :--- | :--- |
| Headless Boot & Parse | `godot --headless --check-only --quit` + `--quit` (`0` err) |
| Verify Project | `res://scenes/tools/verify_project.tscn` (`OBJECT_ORPHAN_NODE_COUNT == 0`) |
| Live QA Vulkan Forward+ | `tools/run_live_qa.py` (`hub`, `ui`, `versus`, `tournament`, `training`, `arenas`, `gameplay`, `scene-capture`, `full`) |
| Self-test tooling | `import_studio_bundle`: `41/41 PASS` · `drive_sync_analyzer`: `49/49 PASS` |
<!-- END GENERATED: qa_status -->

| Suite Live QA | Scopo | Risoluzioni |
| :--- | :--- | :--- |
| `hub` | Navigazione `SlugBunkerHub`, varchi e interazioni | `1280x720` |
| `ui` | Layout, leggibilita', focus e overlay dossier | `1280x720`, `1920x1080`, `1920x1200` |
| `versus` | Flusso 1v1 rapido, HUD e fine match | `1280x720` |
| `tournament` | Progressione torneo `4/8/12/16` e reset tra round | `1280x720` |
| `training` | Allenamento `04`, Mokujin e reset (`drift < 0.15m`) | `1280x720` |
| `arenas` | Caricamento e sanity visiva delle 10 arene | `1280x720` |
| `gameplay` | Meccaniche E2E, bounce, data merge e armi separate | `1280x720` |
| `scene-capture` | 21 PNG Vulkan Forward+ in `sla_scene_capture.zip` | `1280x720`, `1920x1080`, `1920x1200` |
| `full` | Esecuzione aggregata di tutte le suite | `1280x720` + UI `1080p/1200p` |

### 7.5 Politica Release (`tools/release_sync.py`)
| Modalita' | Trigger | Push `main` | Tag / Release / `.zip` | Discord / Telegram | Limite Changelog |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `LOCAL_STEP` | `--local-step` | NO | NO | NO | N/A |
| `LOCAL_PATCH_0XY` | `0.X.Y` (3 segmenti) | NO | NO | SI (italiano umano) | `< 950` car. |
| `MAJOR_RELEASE_0X` | `0.X` (2 segmenti) | SI | SI (`alpha-0.X` / `beta-1.0`) | SI + sync Drive Bibbia | `<= 2.000` car. |

- **Moduli protetti (no rewrite gratis):** `FighterActor`, `FighterSimulation`, `CombatDatabase`, `FighterUtilityAI`, `TournamentBracket`, `ArenaBuilder`, `GameState`, `IdMeTerminalOverlay`, `HubSceneRouter`, `EventBus`, `TimeScaleManager`, `PerfLogger`, `DevOverlay`.
- **Segreti release:** letti esclusivamente da `C:\SLA\.env.local` o env var (`DRIVE_FETCH=0`, redaction `***REDACTED***`).
- **Policy Drive:** `readonly` su Root e `Preview/`; uniche eccezioni in scrittura: `AI_SYNC_BRIDGE` e `SLA_MASTER_BIBLE`.

### 7.6 Stato Fonti, Delta Drive & Conflitti Aperti
<!-- BEGIN GENERATED: drive_delta -->
- **Drive manifest:** `presente` (`172` voci).
  - `ACTIVE_BETA`: `144` · `BLOCKED`: `4` · `FROZEN_REF_ONLY`: `10` · `LEGACY_ARCHIVE`: `14`
- **Delta queue:** `presente` (`235` righe).
  - `3D-Asset-Forge`: `163` · `Core-World`: `72`

| Sorgente Locale | Presente |
| :--- | :--- |
| `docs/HANDOFF.md` | `SI` |
| `docs/version_state.json` | `SI` |
| `docs/ARCHITECTURE.md` | `SI` |
| `docs/ASSET_CATALOG.md` | `SI` |
| `docs/QA_MATRIX.md` | `SI` |
| `docs/VISUAL_REFERENCE_BIBLE.md` | `SI` |
| `docs/visual_reference_bible.json` | `SI` |
| `docs/drive_manifest.json` | `SI` |
| `docs/DRIVE_KNOWLEDGE_AUDIT.md` | `SI` |
| `tmp/drive_mirror/DELTA_QUEUE.md` | `SI` |
| `tools/studio_repos.json` | `SI` |
| `data/studio_overrides/weapons_catalog.json` | `SI` |
| `docs/schemas/sla_master_bible.schema.json` | `SI` |
<!-- END GENERATED: drive_delta -->

<!-- BEGIN GENERATED: open_conflicts -->
- **[STATO]** Allineamento milestone: `docs/HANDOFF.md` cita `Alpha 0.7` mentre la pianificazione punta a `Beta 1.1.1`.
- **[GAP QA]** Test E2E input 2P locale simultaneo (gamepad fisico / tastiera condivisa).
- **[GAP QA]** Sostituzione dei 59 `.glb` di riserva in `res://assets/models/` con asset `SIAG-3D-Asset-Forge` approvati (`visual_approved: true`).
- **[GAP QA]** Profilazione *frametime* prolungata (`60+ s`) su GPU di fascia bassa.
<!-- END GENERATED: open_conflicts -->
