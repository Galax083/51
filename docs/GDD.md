# The Slaughter~out!? Retrogame's — Game Design Document (v0.4)

> **Sottotitolo:** `POST-NUCLEAR WINTER // SLUG BUNKER TERMINAL`  
> **Engine attivo:** **Godot 4.8 (GDScript, Forward+ PBR)** — target **Steam (Windows 64-bit / Linux / Steam Deck)**  
> **Regola asset esterni:** Tutti i file provenienti da Google Drive (`Crazy/`, `Crazy/smaltimento`, foto e clip video) sono **esclusivamente materiale di ispirazione** per grafica, animazioni, personaggi e ambientazioni. **Nessun file Drive compare nel gioco** salvo espressa richiesta futura.

---

## 1. Direzione Visiva Moderna (Standard Attuali)

Il progetto adotta **standard grafici 3D moderni** su **Godot 4 Forward+ PBR**:
- Materiali PBR (`StandardMaterial3D` con normal map procedurali, roughness/metallic, rim lighting, filtro lineare con mipmap).
- ACES Filmic Tonemapping, HDR Glow/Bloom, SSAO, Nebbia Volumetrica, 4× MSAA, `ProceduralSkyMaterial` per gli esterni notturni innevati.
- Rig 3D stilizzati multi-parte con **contorni netti opzionali** (toggle in Impostazioni) e contrasto cromatico **Dreamcore / Twin Peaks**.

---

## 2. Stato Modalità di Gioco (v0.4 — Milestone 2)

| Voce Menu | Stato v0.4 (Godot 4.8) |
| :--- | :--- |
| **`~Nuovo Mondo~`** | **GIOCABILE** — Hub 3D aperto `180×180m`, valle innevata, tempesta `GPUParticles3D`, **Buggy corazzato guidabile** (*Slug Interceptor*), 3 Radio-Fari, accesso diretto a Bunker Slug & Torneo 1v1 |
| **`Story Mode [FILE #00]`** | **GIOCABILE** — Prologo 4 settori con dettagli PBR/neon industriali, Red Room `[Stanza Chiusa]`, Griglia Blu `Mokujin-X`, 5 Dossier FBI, scelta Karma (`LV. 1`) |
| **`Antico torneo Shadow Slug`** | **GIOCABILE** — Picchiaduro 3D 1v1 Best-of-3 con IA reattiva, **Sonny Sawjer** selezionabile, **forme Grip/Risveglio** commutabili in-game `[R]`, attacchi leggero/pesante/parata, **5 arene 3D** (`Owl Cave`, `Night Garden`, `Moonlit Clearing`, `Night Village Ring`, `Griglia Blu`) e VFX `Gore On/Off` |
| **`[Stanza Chiusa]`** | Bloccata con glitch nel terminale + porta fisica nel Settore 2 |
| **`Minigame online`** | Roadmap Milestone 3–4 (GodotSteam P2P Lobby) |
| **`Album, trofei, e altra roba da collezione`** | **FUNZIONANTE** — 5 Dossier FBI, 11 Trofei/Achievement Steam, Jukebox procedurale, Codex Arene |
| **`Impostazioni`** | **FUNZIONANTE** — Bloom HDR, SSAO, Nebbia Volumetrica, Contorni 3D, Gore On/Off, Volumi |
| **`• Id\|me`** | **FUNZIONANTE** — Tag, Rank, Karma, Max Combo, Scontri Torneo vinti, Radio-Fari, Dossier, Trofei |

---

## 3. Hook Architetturale & Roster Futuro

- **Risorsa Fumo / Vibe:** isolata in `res://scripts/data/ResourceMeterHook.gd` (in attesa di redesign).
- **Slaughter-boy futuri:** `slaughter_05`, `slaughter_06`, `slaughter_07` riservati.
- **Sfidanti giocabili nel Torneo 1v1:** *Vecchio Mihay*, *Spaventapasseri Slaughterhouse*, *Samurai Oscuro (Bat-Ronin)*, *Mokujin-X*, *Sonny Sawjer*, più i 4 Slaughter-boy.

---

## 4. Pacchetti di Consegna Windows 64-bit
Esportazione release via `export_presets.cfg` (`Windows Desktop`, x86_64):
- `TheSlaughterOut_Windows64_v0.4.zip` — eseguibile pronto (`TheSlaughterOut.exe` + `TheSlaughterOut.pck`).
- `TheSlaughterOut_Godot4_Project_v0.4.zip` — sorgente completo apribile in Godot 4.8.
