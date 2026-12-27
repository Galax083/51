# Visual Reference Bible — The Slaughter~out!? (`Alpha 0.6.7`)

- **Schema Version:** `1`
- **Milestone:** `Alpha 0.6.9`
- **Target Apps:** `SIAG-3D-Asset-Forge`, `SIAG-Scene-Analyzer`
- **Fonti Canoniche:** 15 immagini di riferimento scaricate in sola lettura in `tmp/drive_refs/` da Google Drive.

## 1. Lista dei 15 File Sorgente (`tmp/drive_refs/`)

1. `tmp/drive_refs/01_Nastysean_Front.jpg`
2. `tmp/drive_refs/01_Nastysean_Modello3D.jpg`
3. `tmp/drive_refs/02_SonnySawjer_Front.jpg`
4. `tmp/drive_refs/02_SonnySawjer_Back.jpg`
5. `tmp/drive_refs/03_SansQlv_Front.jpg`
6. `tmp/drive_refs/03_SansQlv_Modello3D.jpg`
7. `tmp/drive_refs/04_SansQlvAwakened_Front.jpg`
8. `tmp/drive_refs/05_Aledez_Front.jpg`
9. `tmp/drive_refs/05_Aledez_Modello3D.jpg`
10. `tmp/drive_refs/06_DazZ_Front.jpg`
11. `tmp/drive_refs/06_DazZ_Back.jpg`
12. `tmp/drive_refs/07_Manuelito_Front.jpg`
13. `tmp/drive_refs/07_Manuelito_Modello3D.jpg`
14. `tmp/drive_refs/Schizzo_Schermata_Iniziale.jpg`
15. `tmp/drive_refs/Antico_Torneo_Ref.jpg`

### 1.1 Nuove Reference Drive Verificate (`tmp/drive_refs/alpha_069/` — `Alpha 0.6.9`)

1. `tmp/drive_refs/alpha_069/02_sonny_sawjer_ref.jpg` (`drive_id: 1GBgTLMu5T6Emeing0QZg6o46YJeuSyZd`)
2. `tmp/drive_refs/alpha_069/03_sansqlv_ref.jpg` (`drive_id: 1b5vdiLGXmqnVALdWjYcp0ok40674IRSY`)
3. `tmp/drive_refs/alpha_069/04_sansqlv_awakened_ref.jpg` (`drive_id: 1XKWc5Cd_Arr76GlQ1AJiwwJIZpKBs07f`)
4. `tmp/drive_refs/alpha_069/05_aledez_ref.jpg` (`drive_id: 1JSrxo9afOR0InyGA0BRjEUsF3zBC7kun`)
5. `tmp/drive_refs/alpha_069/06_dazz_ref.jpg` (`drive_id: 1D14XeGmQ1_-XZR2J23julPFmCJxJ1PJb`)
6. `tmp/drive_refs/alpha_069/07_manuelito_ref.jpg` (`drive_id: 1QmS_ILc3vot9j3NDIykYuZrGEdoLdmts`)
7. `tmp/drive_refs/alpha_069/arena02_waiting_room_blueprint.jpg` (`drive_id: 1IER84d0tJ7gbDxuRdIyNOKyjMxec9M4k`)
8. `tmp/drive_refs/alpha_069/arena02_waiting_room_panoramica.jpg` (`drive_id: 15qAh8Vs6gzr4TiJiWohPp_DYzckGPlZs`)
9. Doc Arena 02 (`drive_id: 19YkI0PSrA-URgzAhNhfkzl8RtfJBk5KA8WnUVpbdHs4`)

---

## 2. Direzione Artistica & Estetica

### 2.1 Stile 3D (`SIAG-3D-Asset-Forge`)
- **Estetica:** *2026 Stylized PBR 2K Streetwear*
- **Pipeline:** `SIAG-3D-Asset-Forge Reference-to-3D 2026 Dual-Mode (Approved Pack 2K -> Auto-Batch CLI -> Offline Deterministic Fallback)`
- **Budget poligonale fighter:** `8000–25000` tris (default `15000`)
- **Budget poligonale armi separate:** `2000–8000` tris (default `4000`)
- **Texture:** `2048x2048` default (opzioni: `1024x1024`, `2048x2048`, `4096x4096`), filtro `mipmap_anisotropic_modern`
- **Normal Map:** `OpenGL +Y`
- **Materiali PBR impacchettati (ORM):** `R = AO`, `G = Roughness`, `B = Metallic`
- **Proporzioni:** compatte, testa `~1:4` rispetto al corpo
- **Rig & Socket:** `1 SkinnedMesh + 1 Skin (16 rig bones + 5 standard sockets, colliderMode: none)` con 5 socket standard:
  - `Socket_Hand_R`
  - `Socket_Hand_L`
  - `Socket_Back`
  - `Socket_Hip_R`
  - `Socket_Hip_L`
- **Regola armi:** mai armi fuse nella mesh del personaggio; sempre asset separati agganciati via socket (Livello 2).
- **Gate di approvazione visiva:** `visual_approved: true` obbligatorio in `asset_meta.json` per ogni fighter in `res://assets/studio_3d/fighters/`.

### 2.2 Ambientazione
- **Dreamcore / Twin Peaks:** stanza bunker in cemento verde-muffa (`#1A2E25`), tendaggi pesanti velluto rosso bordeaux (`#4A1A1A`), segnaletica pavimento giallo/nero (`#D4A72C` / `#141414`).
- **Bureau Dossier CLASSIFIED:** cartelle manila (`#D9C59A`), carta dossier (`#EFE7D3`), timbri rosso carminio (`#B82525`), post-it (`#F5E663`).
- **CRT Phosphor Terminal / Dark Glass Industrial:** sfondo (`#09140E`), fosforo verde (`#39FF14` / `#5CE65C`), accento ciano/ghiaccio (`#2EC4E6`).

---

## 3. Palette HEX Canonica

### `ui_crt`
- `bg`: `#09140E`
- `phosphor_primary`: `#39FF14`
- `phosphor_soft`: `#5CE65C`
- `accent_cyan`: `#2EC4E6`

### `bureau_dossier`
- `manila_folder`: `#D9C59A`
- `dossier_paper`: `#EFE7D3`
- `stamp_red`: `#B82525`
- `post_it`: `#F5E663`

### `dreamcore_bunker`
- `concrete_moss`: `#1A2E25`
- `velvet_burgundy`: `#4A1A1A`
- `hazard_yellow`: `#D4A72C`
- `hazard_black`: `#141414`

### `streetwear_accents`
- `orange_visor`: `#FF6A00`
- `cargo_orange`: `#E85D04`
- `wheat_gold`: `#D9A441`
- `silver_chain`: `#C8CDD4`
- `blood_red`: `#FF1E1E`
- `bone_white`: `#EAE6DF`
- `demon_red`: `#FF2424`
- `royal_blue`: `#2648A8`

---

## 4. Schede dei 7 Fighter Canonici

### 01 — Nastysean (`nastysean`)
- **Dossier Code:** `15120031570`
- **Silhouette:** Streetwear compatto, snapback girato indietro, t-shirt oversized, cargo larghi, sneakers chunked.
- **Streetwear:** T-shirt bianca oversized (`#EAEAEA`), pantaloni cargo arancione vivo (`#E85D04`), sneakers nere con fiamme/lacci arancioni.
- **Palette HEX:** `#FF6A00`, `#E85D04`, `#EAEAEA`, `#D9A441`, `#C8CDD4`, `#141414`
- **Accessori:** Snapback nero girato indietro con visiera arancione (`#FF6A00`) e tag graffiti bianchi, capelli neri a punte, occhi bianchi vuoti, sorriso con spiga di grano (`#D9A441`), catena cubana + bracciale argento (`#C8CDD4`).
- **Arma separata (Livello 2):** Nessuna di base (brawler disarmato).

### 02 — Sonny Sawjer (`sonny_sawjer`)
- **Dossier Code:** `17120031570`
- **Reference Alpha 0.6.9:** `tmp/drive_refs/alpha_069/02_sonny_sawjer_ref.jpg` (`drive_id: 1GBgTLMu5T6Emeing0QZg6o46YJeuSyZd`) — turnaround 4-viste (Front / 3/4 / Side / Rear).
- **Silhouette:** Alter-ego di Nastysean con stessa silhouette streetwear ma occhi rosso sangue su sclera nera (`#FF1E1E`) e sorriso feroce.
- **Streetwear:** T-shirt bianca oversized (`#EAEAEA`), pantaloni cargo arancione vivo (`#E85D04`), sneakers nere con lacci/fiamme arancioni.
- **Palette HEX:** `#FF1E1E`, `#FF6A00`, `#E85D04`, `#EAEAEA`, `#C8CDD4`, `#141414`
- **Accessori:** Cappello nero girato all'indietro con visiera arancione (`#FF6A00`) e graffiti bianchi, spiga di grano dorata in bocca, occhi rossi su sclera nera, sorriso feroce, catena e bracciale argento (`#C8CDD4`).
- **Arma separata (Livello 2):** `chainsaw_sawjer` — motosega arancione insanguinata vista nella ref in mano sinistra; va SEMPRE generata come asset arma separato su `Socket_Hand_L`/`Socket_Hand_R`. Il fighter va generato disarmato (`unarmed, empty open hands`).
  - `grip_socket`: `Socket_Hand_R`
  - `alt_grip_socket`: `Socket_Hand_L`
  - `holster_socket`: `Socket_Back`
  - `draw_mode`: `always_held`
  - `impact_class`: `blade`
  - `vfx_trail_color`: `#FF1E1E`

### 03 — SansQlv (`sansqlv`)
- **Dossier Code:** `29040073754`
- **Reference Alpha 0.6.9:** `tmp/drive_refs/alpha_069/03_sansqlv_ref.jpg` (`drive_id: 1b5vdiLGXmqnVALdWjYcp0ok40674IRSY`) — turnaround 4-viste.
- **Silhouette:** Hoodie compatto con cappuccio alzato, jeans baggy grigio-blu lavato scuro, sneakers nere.
- **Streetwear:** Felpa nera con cappuccio alzato (`#1C1C1E`), jeans baggy grigio-blu lavato scuro (`#2D3A4B`), sneakers nere (`#151517`).
- **Palette HEX:** `#1C1C1E`, `#2D3A4B`, `#151517`, `#EAEAEA`
- **Accessori:** Capelli neri corti dritti sulla fronte, occhi bianchi aggrottati.
- **Arma separata (Livello 2):** Nessuna di base (disarmato, stile tecnico/aggressivo).

### 04 — SansQlv (Risvegliato) (`sansqlv_awakened`)
- **Dossier Code:** `29040073757`
- **Reference Alpha 0.6.9:** `tmp/drive_refs/alpha_069/04_sansqlv_awakened_ref.jpg` (`drive_id: 1XKWc5Cd_Arr76GlQ1AJiwwJIZpKBs07f`) — turnaround 4-viste.
- **Silhouette:** Stessa felpa nera con cappuccio e jeans baggy scuri + sneakers nere con lacci/suola bianchi; metà volto sinistro trasformato in teschio osseo bianco con pupilla bianca luminosa, mano sinistra scheletrica, grandi ali/lame ossee segmentate sulla schiena.
- **Streetwear:** Felpa nera con cappuccio (`#1C1C1E`), jeans baggy scuri (`#2D3A4B`), sneakers nere con lacci/suola bianchi (`#151517`).
- **Palette HEX:** `#EAE6DF`, `#1C1C1E`, `#2D3A4B`, `#151517`
- **Accessori:** Metà volto sinistro teschio osseo bianco (`#EAE6DF`) con pupilla bianca luminosa, mano sinistra scheletrica, grandi ali/lame ossee segmentate sulla schiena.
- **Arma separata (Livello 2):** `bone_claws_awakened` — artigli/lame ossee segmentate gestite separatamente via `Socket_Back` / `Socket_Hand_L`.
  - `grip_socket`: `Socket_Hand_R`
  - `alt_grip_socket`: `Socket_Hand_L`
  - `holster_socket`: `Socket_Back`
  - `draw_mode`: `always_held`
  - `impact_class`: `blade`
  - `vfx_trail_color`: `#EAE6DF`

### 05 — Aledez (`aledez`)
- **Dossier Code:** `16070030333`
- **Reference Alpha 0.6.9:** `tmp/drive_refs/alpha_069/05_aledez_ref.jpg` (`drive_id: 1JSrxo9afOR0InyGA0BRjEUsF3zBC7kun`) — turnaround 4-viste.
- **Silhouette:** Brawler agile in canotta e jeans baggy, proporzioni compatte streetwear.
- **Streetwear:** Canotta bianca con scritta `ALEDEZ` sul petto (`#F2F2F2`), jeans baggy azzurro medio (`#3B587A`), sneakers bianco-nere chunky.
- **Palette HEX:** `#6B4423`, `#F2F2F2`, `#3B587A`, `#C8CDD4`, `#111111`, `#FFFFFF`
- **Accessori:** Capelli castani medi con riga centrale (`#6B4423`), occhiali da sole pixelati neri (`#111111` / `#FFFFFF`), grande sorriso, orecchini a cerchio, catena grossa argento, bracciale e orologio (`#C8CDD4`).
- **Arma separata (Livello 2):** Nessuna di base (disarmato, brawler agile).

### 06 — DazZ (`dazz`)
- **Dossier Code:** `16070060666`
- **Reference Alpha 0.6.9:** `tmp/drive_refs/alpha_069/06_dazz_ref.jpg` (`drive_id: 1D14XeGmQ1_-XZR2J23julPFmCJxJ1PJb`) — turnaround 4-viste (nota: l'immagine porta per refuso l'etichetta testuale "ALEDEZ", ma è la ref canonica di DazZ).
- **Silhouette:** Alter-ego demoniaco di Aledez con grandi corna nere ricurve, aura di fumo nero attorno a spalle/braccia e artigli scuri.
- **Streetwear:** Canotta bianca (`#F2F2F2`), jeans baggy azzurri (`#3B587A`), sneakers bianco-nere chunky.
- **Palette HEX:** `#1A171C`, `#FF2424`, `#4A1820`, `#F2F2F2`, `#3B587A`, `#C8CDD4`
- **Accessori:** Pelle scura carbonizzata con aura di fumo nero attorno a spalle/braccia, grandi corna nere ricurve (`#1A171C`), capelli neri a punte, occhi e bocca dentata rosso neon incandescenti (`#FF2424`), catena e bracciale argento, artigli scuri (`#4A1820`).
- **Arma separata (Livello 2):** Opzionale artigli/aura (nessuna arma metallica fusa).

### 07 — Manuelito El Cabron (`manuelito`)
- **Dossier Code:** `08050097132`
- **Reference Alpha 0.6.9:** `tmp/drive_refs/alpha_069/07_manuelito_ref.jpg` (`drive_id: 1QmS_ILc3vot9j3NDIykYuZrGEdoLdmts`) — turnaround 4-viste.
- **Silhouette:** Lungo soprabito/cappotto nero strappato in fondo con cappuccio abbassato e catenina sul petto, pantaloni cargo neri con cintura borchiata e catene, sneakers blu con punta e suola bianche.
- **Streetwear:** Lungo soprabito/cappotto nero strappato in fondo con cappuccio abbassato (`#2F3329`), t-shirt nera, pantaloni cargo neri con cintura borchiata e catene (`#1B1C20`), sneakers blu con punta e suola bianche (`#2648A8`).
- **Palette HEX:** `#2F3329`, `#1B1C20`, `#2648A8`, `#C8CDD4`, `#EAE6DF`
- **Accessori:** Capelli neri ricci stile mullet rasati ai lati, occhi bianchi fissi, stuzzicadenti in bocca, catenina sul petto, cintura borchiata e catene.
- **Arma separata (Livello 2):** `goat_skull_totem` — teschio di capra con corna appeso alla cintura sul fianco sinistro nella ref; va SEMPRE generato come arma separata agganciata a `Socket_Hip_L` / `Socket_Hand_R`.
  - `grip_socket`: `Socket_Hand_R`
  - `holster_socket`: `Socket_Hip_L`
  - `draw_mode`: `draw_on_attack`
  - `impact_class`: `heavy`

---

## 5. Specifiche UI & Monitor Diegetici (`SIAG-Scene-Analyzer`)

### 5.1 Schermata Titolo (`Schizzo_Schermata_Iniziale.jpg`)
- Logo grunge verde acido.
- Terminale CRT verde fosforo a sinistra.
- 3 cartelle `CLASSIFIED` a destra:
  1. `SLAUGHTERHOUSE RESEARCH FILES`
  2. `SLUG BUNKER PROTOCOL`
  3. `TOP SECRET BUNKER FILE`
- Icona `Id|me`.

### 5.2 Antico Torneo ShadowSlug (`Antico_Torneo_Ref.jpg`)
- Menu CRT 4 voci:
  - `01 Scontro Diretto`
  - `02 Antico Torneo`
  - `03 Abbigliamento & Potenziamenti`
  - `04 Stanza dell'Allenamento`
- Pergamena orientale `蛞蝓 SLUG`.

### 5.3 Monitor Diegetici Veo (3 slot)
- `hub_cctv_bunker.ogv`
- `bunker_dreamcore_feed.ogv`
- `shadow_slug_arena_loop.ogv`
- **Fallback:** Dark Glass Industrial a 0 errori.

---

## 6. Arena 02 — `Ny: Waiting Room` (Sala d'attesa all'aperto)

- **Reference Drive:**
  - Blueprint top-down: `tmp/drive_refs/alpha_069/arena02_waiting_room_blueprint.jpg` (`drive_id: 1IER84d0tJ7gbDxuRdIyNOKyjMxec9M4k`)
  - Panoramica notturna: `tmp/drive_refs/alpha_069/arena02_waiting_room_panoramica.jpg` (`drive_id: 15qAh8Vs6gzr4TiJiWohPp_DYzckGPlZs`)
  - Doc: `drive_id: 19YkI0PSrA-URgzAhNhfkzl8RtfJBk5KA8WnUVpbdHs4`
- **Layout canonico:** Arena notturna all'aperto su terreno erboso/sterrato, zona combattimento `15m x 10m` (`Spawn P1` ovest/blu, `Spawn P2` est/rosso).
- **Landmark / Prop chiave:**
  - Falda boscosa fitta (nord)
  - Panchina in legno (centro-nord)
  - Pedana/pallet in legno (nord-ovest)
  - Fichi d'India / cactus (ovest)
  - Faretti da cantiere caldi su palo (ovest ed est)
  - Muro in mattoni in rovina (sud-ovest)
  - Divano beige / salottino all'aperto (est)
  - Badili / attrezzi da giardino piantati a terra
  - Ruota in legno con telone nero (sud-est)
  - Scarpata erbosa (sud)
- **Palette ambientazione (`arena02_waiting_room`):**
  - Cielo notturno blu profondo: `#101726`
  - Erba scura notturna: `#233A22`
  - Terra battuta: `#4C3E2E`
  - Divano beige caldo: `#C7A675`
  - Luce faretto calda: `#FFE2A8`
  - Mattoni consumati: `#7D4E3D`
