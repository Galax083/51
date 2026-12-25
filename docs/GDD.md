# The Slaughter~out!? Retrogame's — Game Design Document (v0.6 Unificata)

> **Sottotitolo:** `POST-NUCLEAR WINTER // SLUG BUNKER TERMINAL`  
> **Engine attivo:** **Godot 4.8 (GDScript, Forward+ PBR)** — target **Steam (Windows 64-bit / Linux / Steam Deck)**  
> **Regola asset:** La release `v0.6` unifica i contenuti originali `v0.6` con gli asset 3D texturizzati, le armi e la grafica UI HD prodotti dai sottoprogetti ufficiali `5.1.4` e `Preview`. Nessun video grezzo o foto non autorizzata è incluso in `res://`.

---

## 1. Direzione Visiva, Animazioni & Fisica (v0.6 Unificata)

- Renderer **Godot 4 Forward+ PBR** con ACES Filmic Tonemapping, HDR Glow/Bloom, SSAO, Nebbia Volumetrica, 4× MSAA e sky shader notturno.
- **9 personaggi GLB texturizzati** con espressioni facciali animate (respiro, blinking `Eye_L/R`, inclinazione `Brow_L/R`, `WheatStraw`), **8 armi 3D esterne** (`plasma_pistol` con `TipAnchor` orientato `-Z`, `brass_knuckles`, `katana_shadow`, `bone_blade`, `occult_grimoire`, `chainsaw_sawjer`, `owl_staff`, `slaughter_scythe`), **25 prop GLB** (`19` v5.1.4 + `6` v0.6) e `22` texture PBR in `assets/textures_v514/`.
- **UI HD & Tema Terminale:** `title_keyart.jpg`, `roster_backdrop.jpg`, `vs_owl_cave.jpg`, portrait/dossier card (`portrait_nastysean.jpg`, `portrait_sansqlv.jpg`, `card_aledez.jpg`, `card_manuelito.jpg`, `card_sonny_sawjer.jpg`), `jukebox_audio_terminal.png`, `icon.png`, `CornerBracketOverlay` e `SegmentedBar`.
- **Animazioni biomeccaniche corrette (`-Z` forward):** limiti anatomici su gomiti (`>= 0`), ginocchia (`<= 0`) e mantello (`<= 0`), blending `lerp_angle`, fix anti-volo per Nastysean e levitazione signature con `FloatHalo` per Manuelito.
- **Terreno PBR & Fisica:** `TerrainBuilder` genera la valle `180×180m` ondulata (`terrain_snow_rock.gdshader`) con piazzola piatta Est `(19, -14)` per `Poligono // Mokujin-X`, 2 rampe stunt e oggetti `RigidBody3D` distruttibili/esplosivi (`InteractivePhysicsProp` con `wood_crate`, `fuel_barrel` esplosivo e `concrete_ruin`).

---

## 2. Stato Modalità di Gioco (v0.6 Unificata)

| Voce Menu | Stato v0.6 (Godot 4.8) |
| :--- | :--- |
| **`~Nuovo Mondo~`** | **GIOCABILE** — Valle ondulata `180×180m`, `bunker_hatch`, `tournament_obelisk` + 2 statue gufo, `slaughter_citadel`, 3 `radio_beacon`, 5 `street_lamp` volumetrici, 6 bracieri tremolanti, `bunker_jukebox` WAV, **2 rampe stunt**, **Buggy corazzato** (pitch/roll, sterzo ruote anteriori, camera raycast dinamica), **~24 `InteractivePhysicsProp`**, collisori solidi su **52 pini / 26 rocce** / edifici, `PerimeterMountains`, **Poligono Est `Mokujin-X`**, proiettili plasma/runa Overworld, HUD `SegmentedBar` & **`[V]` Lista Mosse & Combo** |
| **`Story Mode [FILE #00]`** | **GIOCABILE** — Prologo 4 settori con prop v5.1.4 texturizzati, ventilatore rotante, neon flicker, `BlockedCrate` che esplode in 10 schegge fisiche (`+2 PT COMBO`), 8 `InteractivePhysicsProp`, Red Room `[Stanza Chiusa]`, Griglia Blu `Mokujin-X` orientato correttamente (`PI/2`), 5 Dossier FBI, scelta Karma (`LV. 1`) |
| **`Antico torneo Shadow Slug`** | **GIOCABILE** — Picchiaduro 3D Best-of-3 con **4 pulsanti unici**, **≥4 combo** per personaggio, **Presa imparabile `[G]/[J+K]`**, **Super Art `[L+U]`**, barra **Rage / Overdrive**, **3 modalità camera `[T]`**, **caduta fisica arma 3D al KO**, `VsSplashBanner`, raggi `beam`, trappole `trap`, fruste `pull`, raffiche, `Super Armor`, multi-hit, 7 effetti di stato, movelist `[V]`, forme Grip/Risveglio `[R]` e 5 arene 3D |
| **`[Stanza Chiusa]`** | Bloccata con glitch nel terminale + porta fisica nel Settore 2 |
| **`Minigame online`** | Roadmap successiva (GodotSteam P2P Lobby) |
| **`Album, trofei, e altra roba da collezione`** | **FUNZIONANTE** — 5 Dossier FBI, 11+ Trofei/Achievement Steam, Jukebox Records con banner `jukebox_audio_terminal.png`, Codex Arene |
| **`Impostazioni`** | **FUNZIONANTE** — **Auto-Cam Fluida** (ON di default), Bloom HDR, SSAO, Nebbia Volumetrica, Contorni 3D, Gore On/Off, Volumi |
| **`• Id\|me`** | **FUNZIONANTE** — Tag, Rank, Karma, Max Combo, **Punti Combo & Combo Sbloccate**, Scontri Torneo vinti, Radio-Fari, Dossier, Trofei |

---

## 3. Hook Architetturale, Input Adattivi & Roster Futuro

- **Sistema Risorse Combattimento (v1.5):** `1000 HP` base, barre **`SP` (`0–100`)** per speciali direzionali (`25 / 35 / 30 SP`) e **`JP` (`0–100`)** per *Jankie Link* (`100 JP` ~`260 HP`). **`Final Bar (FP)`** predisposta con `enabled = false` per la Beta. Risorsa Fumo/Vibe (`ResourceMeterHook`) rimossa definitivamente.
- **Input Adattivi:** `res://scripts/ui/InputPromptManager.gd` adatta automaticamente i glifi tra Tastiera/Mouse, PlayStation, Xbox, Switch e Gamepad generico.
- **Slaughter-boy futuri:** `slaughter_05`, `slaughter_06`, `slaughter_07` riservati.
- **Sonny Sawjer:** forma alternativa di Nastysean selezionabile solo fuori dal Prologo.

---

## 4. Pacchetti di Consegna Windows 64-bit
Esportazione release via `export_presets.cfg` (`Windows Desktop`, x86_64):
- `TheSlaughterOut_Windows64_v0.6.zip` — eseguibile pronto (`TheSlaughterOut.exe` + `TheSlaughterOut.pck` + `LEGGIMI_WINDOWS.txt`).
- `TheSlaughterOut_Godot4_Project_v0.6.zip` — sorgente completo apribile in Godot 4.8.
