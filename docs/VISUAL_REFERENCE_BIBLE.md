# Visual Reference Bible — The Slaughter~out!? (`Alpha 0.6.7`)

- **Schema Version:** `1`
- **Milestone:** `Alpha 0.6.7`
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
- **Silhouette:** Alter-ego di Nastysean con stessa silhouette streetwear ma occhi rosso sangue luminescenti (`#FF1E1E`).
- **Streetwear:** T-shirt bianca oversized (`#EAEAEA`), pantaloni cargo arancione vivo (`#E85D04`), sneakers nere con dettagli arancioni.
- **Palette HEX:** `#FF1E1E`, `#FF6A00`, `#E85D04`, `#EAEAEA`, `#C8CDD4`, `#141414`
- **Accessori:** Snapback nero girato indietro con visiera arancione, catena cubana + bracciale argento, occhi rosso sangue luminescenti (`#FF1E1E`).
- **Arma separata (Livello 2):** `chainsaw_sawjer` — motosega insanguinata arancione/acciaio
  - `grip_socket`: `Socket_Hand_R`
  - `holster_socket`: `Socket_Back`
  - `draw_mode`: `always_held`
  - `impact_class`: `blade`
  - `vfx_trail_color`: `#FF1E1E`

### 03 — SansQlv (`sansqlv`)
- **Dossier Code:** `29040073754`
- **Silhouette:** Hoodie compatto con cappuccio tirato su, jeans grunge, sneakers nere.
- **Streetwear:** Felpa con cappuccio antracite/nera (`#1C1C1E`), jeans blu grunge (`#2D3A4B`), sneakers nere (`#151517`).
- **Palette HEX:** `#1C1C1E`, `#2D3A4B`, `#151517`, `#EAEAEA`
- **Accessori:** Frangia nera sotto il cappuccio, occhi bianchi accigliati.
- **Arma separata (Livello 2):** Nessuna di base (stile tecnico/aggressivo).

### 04 — SansQlv (Risvegliato) (`sansqlv_awakened`)
- **Dossier Code:** `29040073757`
- **Silhouette:** Felpa nera con cappuccio e jeans scuri, asimmetria cranica con metà volto destro teschio osseo bianco e 6 spine ossee dorsali.
- **Streetwear:** Felpa nera con cappuccio (`#1C1C1E`), jeans scuri (`#2D3A4B`), sneakers nere (`#151517`).
- **Palette HEX:** `#EAE6DF`, `#1C1C1E`, `#2D3A4B`, `#151517`
- **Accessori:** Metà volto destro teschio osseo bianco (`#EAE6DF`), 6 spine ossee dorsali su `Socket_Back`.
- **Arma separata (Livello 2):** `bone_claws_awakened` — artigli/lame ossee gemelle bianche
  - `grip_socket`: `Socket_Hand_R`
  - `holster_socket`: `Socket_Back`
  - `draw_mode`: `always_held`
  - `impact_class`: `blade`
  - `vfx_trail_color`: `#EAE6DF`

### 05 — Aledez (`aledez`)
- **Dossier Code:** `16070030333`
- **Silhouette:** Brawler agile in canotta e jeans baggy, proporzioni compatte streetwear.
- **Streetwear:** Canotta bianca con stampa `"ALEDEZ"` (`#F2F2F2`), jeans baggy blu denim (`#3B587A`), sneakers chunky bianco/nero.
- **Palette HEX:** `#6B4423`, `#F2F2F2`, `#3B587A`, `#C8CDD4`, `#111111`, `#FFFFFF`
- **Accessori:** Capelli castani spettinati (`#6B4423`), occhiali pixel 8-bit `"Deal With It"` (`#111111` / `#FFFFFF`), orecchino, catena cubana + bracciale argento (`#C8CDD4`).
- **Arma separata (Livello 2):** Nessuna di base (brawler agile).

### 06 — DazZ (`dazz`)
- **Dossier Code:** `16070060666`
- **Silhouette:** Alter-ego demoniaco di Aledez con grandi corna ricurve nere, aura fumo nero e mani artigliate.
- **Streetwear:** Canotta bianca (`#F2F2F2`), jeans baggy blu denim (`#3B587A`), sneakers bianco/nero.
- **Palette HEX:** `#1A171C`, `#FF2424`, `#4A1820`, `#F2F2F2`, `#3B587A`, `#C8CDD4`
- **Accessori:** Pelle scura, grandi corna ricurve nere (`#1A171C`), occhi e ghigno seghettato rosso fuoco (`#FF2424`), aura fumo nero, mani artigliate bordeaux scuro (`#4A1820`), catena cubana argento.
- **Arma separata (Livello 2):** Opzionale artigli/aura (nessuna arma metallica fusa).

### 07 — Manuelito El Cabron (`manuelito`)
- **Dossier Code:** `08050097132`
- **Silhouette:** Soprabito/trench lacero lungo con cappuccio e catene metalliche, cargo scuri e sneakers blu royal.
- **Streetwear:** Trench/soprabito lacero verde-marrone scuro con cappuccio (`#2F3329`), t-shirt nera, cintura borchiata, pantaloni cargo neri (`#1B1C20`), sneakers blu royal con punta bianca (`#2648A8`).
- **Palette HEX:** `#2F3329`, `#1B1C20`, `#2648A8`, `#C8CDD4`, `#EAE6DF`
- **Accessori:** Capelli ricci/afro neri con rasatura laterale, occhi bianchi vuoti, catene metalliche su petto/fianchi.
- **Arma separata (Livello 2):** `goat_skull_totem` — teschio di capra cornuto agganciato a `Socket_Hip_L`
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
