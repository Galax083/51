# The Slaughter~out!? Retrogame's — Game Design Document (v0.3)

> **Sottotitolo:** `POST-NUCLEAR WINTER // SLUG BUNKER TERMINAL`  
> **Engine attivo:** **Godot 4.8 (GDScript, Forward+ PBR)** — target **Steam (Windows 64-bit / Linux / Steam Deck)**  
> **Prototipo web precedente:** dismesso ed eliminato.  
> **Regola asset esterni:** Tutti i file provenienti da Google Drive (`Crazy/`, `Crazy/smaltimento`, foto e clip video) sono **esclusivamente materiale di ispirazione** per grafica, animazioni, personaggi e ambientazioni. **Nessun file Drive compare nel gioco** salvo espressa richiesta futura.

---

## 1. Direzione Visiva Moderna (Standard Attuali)

Su scelta di design, il progetto **abbandona lo stile retro PS2** e adotta **standard grafici 3D moderni** su **Godot 4 Forward+ PBR**:

- **Materiali PBR** (`StandardMaterial3D` con mappe normal/roughness procedurali ad alta definizione e filtro lineare con mipmap).
- **Illuminazione moderna:** ACES Filmic Tonemapping, HDR Glow / Bloom, SSAO, nebbia volumetrica, ombre morbide dinamiche e luci ad alto contrasto (verde fosforo, rosso cremisi Twin Peaks, arancione lampione sodium-vapor, blu elettrico della sala simulazione).
- **Estetica stilizzata:** personaggi e props 3D articolati con **contorni netti stilizzati** opzionali (disattivabili in Impostazioni), mood **Dreamcore / Twin Peaks**, UI squadrata ad alta leggibilità (dark-glass opaco senza sfocature CRT né pixelazione).
- **Tono:** contrasto voluto tra **chibi/arcade**, **Dreamcore inquietante** e **splatter / Fatality** (toggle **Gore On/Off**).

---

## 2. Struttura del Menu Iniziale (`SLUG BUNKER TERMINAL`)

| Voce Menu | Ruolo Design | Stato v0.3 (Godot 4) |
| :--- | :--- | :--- |
| **`~Nuovo Mondo~`** | Hub 3D libero / Sandbox / Veicoli / Costruzione bunker | Card Roadmap (Milestone 2) |
| **`Story Mode`** | Campagna 3D a capitoli (Dossier FBI, Platform, Beat 'em up, Boss) | **GIOCABILE** (`FILE #00: WINTER PROTOCOL`) |
| **`Antico torneo Shadow Slug`** | Picchiaduro 3D/2.5D arcade, Tag 2v2, Training Griglia Blu | Roster Preview con **Turntable 3D live** + Sfidanti + 5 Arene |
| **`[Stanza Chiusa]`** | Modalità segreta Dreamcore / Twin Peaks / Boss Rush | Bloccata con glitch + porta fisica nel Settore 2 |
| **`Minigame online`** | Party multiplayer via **GodotSteam** (*Demolition Derby*, *Nuclear Motocross*, *Riot Survival*) | Card Roadmap (Milestone 3–4) |
| **`Album, trofei, e altra roba da collezione`** | Dossier FBI, Trofei/Steam Achievement, Jukebox procedurale, Codex Arene | **FUNZIONANTE** |
| **`Impostazioni`** | Bloom HDR, SSAO, Nebbia Volumetrica, Contorni 3D, Gore On/Off, Volumi | **FUNZIONANTE** (salvate in `user://save_profile.cfg`) |
| **`• Id\|me`** | Carta identità agente FBI (`Tag`, `Rank`, `Karma`, Combo, Dossier) | **FUNZIONANTE** (editabile e persistente) |

---

## 3. Roster Personaggi

### Slaughter-boy Attivi nel Prologo (Tag-Switch `1`–`4` / `Q`)
1. **Nastysean** (`Atk 4/5`, `Def 4/5`, `St 4/5`) — *Rushdown / Agile*. Abilità: **Scatto & Salto Acrobatico / Splitter Kick**. Forma: *Katana-grip*.
2. **SansQlv** (`Atk 5/5`, `Def 5/5`, `St 3/5`) — *Heavy Grappler / Tank* (dinastia ShadowSlug). Abilità: **Sfondamento Pesante / Bone Slam**. Forme: *Shadow-grip*, *Katana-grip*, *Risvegliato / Marchiato*.
3. **Aledez** (`Atk 3/5`, `Def 3/5`, `St 2/5`) — *Zoner / Acrobata*. Abilità: **Colpo Plasma**. Forme: *Shadow-grip*, *Katana-grip (Ronin)*, *Risveglio dal Coma (Demon)*.
4. **Manuelito El Cabron** (`Atk 4/5`, `Def 3/5`, `St 4/5`) — *Occultista / Control*. Abilità: **Sigillo Occulto / Rune Blast**. Forma: *Forma Demoniaca*.

### Forma Alternativa Separata (Fuori Partita)
- **Sonny Sawjer** — *Forma alternativa horror/splatter di **Nastysean***, selezionabile **fuori partita come slot separato** (`is_alternate_form_of = "nastysean"`, `selectable_in_prologue = false`). Motosega arancione, *Sawjer Combo*, forme *Risveglio* e *Stadio Finale*.

### Slot Riservati (Futuri)
- `slaughter_05`, `slaughter_06`, `slaughter_07` — TBD.

### Sfidanti Ospiti del Torneo (Concept)
- *Vecchio Mihay*, *Brawler & Mastino*, *Samurai Oscuro (Bat-Ronin)*, *Spaventapasseri Slaughterhouse*, *Street Fighter #01*.

### Arene Ufficiali (5)
- `OWL CAVE ARENA`, `STAGE: NIGHT GARDEN`, `MOONLIT CLEARING`, `NIGHT VILLAGE RING`, `GRIGLIA BLU // MOKUJIN-X` (esplorabile nel Settore 3).

---

## 4. Hook Risorsa Combattimento (`ResourceMeterHook.gd`)

Il sistema **Barra del Fumo / Tacche Vibe** resta in fase di redesign ed è isolato in `res://scripts/data/ResourceMeterHook.gd` (stub neutro disaccoppiato dal controller).

---

## 5. Prologo Story Mode — `FILE #00: WINTER PROTOCOL`

4 settori 3D interconnessi:
1. **Settore 1 — Dormitorio & Studio *Slaughterhouse Records***: armadietti in acciaio PBR, scala/botola, teschio infuocato verde, monitor statico, Jukebox interattivo, **Dossier #1** e cassa rinforzata bloccante da sfondare con **SansQlv (`2` + `F`)**.
2. **Settore 2 — Corridoio Liminale & Sala Generatori**:
   - Alcova Ovest **Twin Peaks / Red Room** (tende rosse, pavimento chevron, porta **`[Stanza Chiusa]`**).
   - **Relay 1 (Est — Nastysean):** 3 piattaforme sospese + **Dossier #2**.
   - **Relay 2 (Ovest alto — Aledez):** bersaglio viola da colpire col **Colpo Plasma**.
   - **Relay 3 (Centro — Manuelito):** console occulta + rune/scritte 3D nascoste + **Dossier #3**.
3. **Settore 3 — Sala Simulazione Griglia Blu (`TRAINING // MOKUJIN-X`)**: pavimento HDR neon blu (`blue_grid.gdshader`), **`Mokujin-X`** 3D con combo counter e burst **`BRUTAL! / FATALITY!`** (sangue se `Gore: ON`, scintille se `Gore: OFF`), **Dossier #4**, **Dossier #5 (`FILE #00-E`)** e Terminale Movelist **`[V]`**.
4. **Settore 4 — Airlock & Inverno Post-Nucleare**: si sblocca a 3/3 Relay attivi. Neve radioattiva (`GPUParticles3D`), pini innevati, lampione arancione sodium-vapor + panchina, sagoma monumentale della **SlaughterHouse** e **scelta Karma** (`Pure` / `Normal` / `Slaughter`) che aggiorna `Id|me` a **`RANK: LV. 1`**.

---

## 6. Architettura Godot 4 (`res://`)

- `scripts/autoload/GameDatabase.gd` — Dati lore, roster, forme, sfidanti, arene, 5 dossier, dialoghi, trofei.
- `scripts/autoload/GameState.gd` — Profilo `Id|me` e impostazioni moderne su `user://save_profile.cfg` (`ConfigFile`).
- `scripts/autoload/AudioManager.gd` — Sintesi procedurale `AudioStreamWAV` (SFX + 3 tracce Jukebox/ambient).
- `scripts/autoload/SteamManager.gd` — Wrapper GodotSteam ready (fallback locale sicuro senza addon).
- `scripts/data/ResourceMeterHook.gd` — Stub disaccoppiato per il redesign Fumo/Vibe.
- `scripts/visual/CharacterModelBuilder.gd` — Materiali PBR procedurali, Environment ACES/Volumetrico e 6 rig 3D articolati.
- `shaders/` — `stylized_outline.gdshader`, `blue_grid.gdshader`, `vignette_grade.gdshader`.
- `scenes/title/title_screen.tscn` + `scripts/title/TitleScreen.gd`.
- `scenes/story/bunker_prologue.tscn` + `scripts/world/BunkerPrologue.gd`.
- `scenes/ui/game_hud.tscn` + `scripts/ui/GameHud.gd` + `scripts/ui/UiThemeFactory.gd`.
- `scripts/player/PlayerController.gd`.
