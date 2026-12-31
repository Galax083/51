# The Slaughter~out!? Retrogame's — Versione Finale (`Alpha 0.7` · Progetto Deprecato)

> [!WARNING]
> **PROGETTO DEPRECATO / ARCHIVIATO** — Questa è la **versione finale congelata** (`alpha-0.7-final`) di *The Slaughter~out!?* su Godot 4.8 Forward+. Lo sviluppo attivo su questo repository è terminato e il progetto viene mantenuto su GitHub esclusivamente a scopo di archivio e riferimento.

> **Download Windows (64-bit):** [`TheSlaughterOut_Windows64_alpha-0.7-final.zip`](https://github.com/Galax083/51/releases/download/alpha-0.7-final/TheSlaughterOut_Windows64_alpha-0.7-final.zip)  
> **Release GitHub:** [`alpha-0.7-final`](https://github.com/Galax083/51/releases/tag/alpha-0.7-final)

## Stato finale implementato (`Alpha 0.7` — Final Snapshot)
- **Combat System & Hitbox 3D Data-Driven:** 7 fighter giocabili × 15 mosse (`105` mosse) + `Mokujin Stage II`, pipeline hitbox/hurtbox 3D data-driven (`HitboxPipelineVerify`), hitstop via `TimeScaleManager`, frame-driven attack phases, hit-reaction direzionali, Weapon Actor Livello 2 (`chainsaw_sawjer`, `bone_claws_awakened`, `goat_skull_totem`), Utility AI, Torneo `4/8/12/16` e 2P locale.
- **Animazioni & Visual PBR 2026:** animazioni glTF baked con retargeting `SkeletonProfileHumanoid`, blend shapes facciali, emissive masks localizzate, rim lighting P1/P2, key art 1440p PNG e ritratti reattivi.
- **Training, Tutorial & Dossier:** modalità Tutorial Interattivo guidato, Stanza Allenamento 04 con Combo Drill, save-state in memoria e banca reversal a 5 slot, stanza investigativa *Top Secret Bunker File* a 16 slot con viewer 3D interattivo.
- **Hub 3D, `ID Me` & Telemetria:** *Slug Bunker Hub* 3D con monitor diegetici, salvataggi atomici v3 (`user://profiles/<slug_uid>/save_data.json`), storico match (50 voci) e statistiche per fighter, localizzazione gettext `IT`/`EN`, remapping tastiera/gamepad e accessibilità (High Contrast, scala testo, zero-flash, durata notifiche 2×).
- **21 Accessori sempre attivi** con cap anti-accumulo in `StatModifier.gd`.
- **Ottimizzazione GPU (`GTX 650 Ti BOOST 2 GB VRAM`):** BPTC/S3TC, texture streaming 448 MB, `SHADOW_ORTHOGONAL` su Low/Medium, batching `MultiMeshInstance3D` + merge `LibraryPrefab` (`<= 250` draw calls).
- **CI & Qualità:** suite `verify_project.tscn`, `DevToolsBootstrapper` (esclusione script debug/QA dall'export release Windows), lint UI theme, `gdlint`/`gdformat`/`ruff`/`gitleaks`.
- **Ecosistema esterno `SIAG`:** i 5 moduli creativi (`SIAG-3D-Asset-Forge`, `SIAG-Scene-Analyzer`, `SIAG-Core-World-Architect`, `SIAG-Visual-Physics-Studio`, `SLIAG-Audio-Lab`) vivono in repository separati sotto `Galax083/*`.

## Comandi principali
- **Esplorazione (`Story Mode` / `~Nuovo Mondo~`):**
  - `WASD` / `Frecce`: Movimento • `Spazio`: Salto • `C`: Scatto rapido (Dash)
  - `1`–`4` / `Q`: Tag-Switch Slaughter-boy
  - `Click Sx` / `F`: Attacco leggero / Sparo Plasma (AleDez) • `Click Dx` / `K`: Attacco pesante / Finisher
  - `E`: Interagisci (Dossier, Jukebox, Relay, Radio-Fari, Lista Mosse, **Entra/Esci Buggy**)
  - `T`: Attiva/Disattiva **Auto-Cam Fluida** (ON di default)
  - `Rotella / Alt + Mouse` o `J` / `L`: Ruota camera manualmente (nessuna camera libera accidentale)
  - `V`: Lista Mosse & Combo • `H`: Guida comandi • `Esc`: Pausa
- **Guida Buggy (`~Nuovo Mondo~`):**
  - `W/S`: Accelera / Frena • `A/D`: Sterzo • `Shift`: Nitro Boost • `E`: Scendi
  - `Rotella / Alt + Mouse` o `J` / `L`: Ruota camera
- **Antico Torneo Shadow Slug (`1v1`):**
  - `WASD`: Muovi • `Spazio`: Salta • `C`: Dash
  - `J/F/LMB`: Atk 1 • `K/RMB`: Atk 2 • `L`: Atk 3 • `U/I`: Atk 4
  - `G` / `J+K`: **Presa imparabile** • `L+U`: **Super Art** (potenziata in **Rage 100%**)
  - `Shift`: Parata • `R`: Forma Grip / Risveglio • `T`: Cambia camera Arena (3 modalità) • `V`: Movelist • `Esc`: Terminale

*(I glifi su schermo si adattano automaticamente quando colleghi un controller PlayStation, Xbox o Switch.)*

## Come avviare su Windows (64-bit)
- **Eseguibile pronto:** estrai `TheSlaughterOut_Windows64_alpha-0.7-final.zip` e avvia `TheSlaughterOut.exe` (mantieni `TheSlaughterOut.pck` nella stessa cartella). Richiede GPU **Vulkan 1.2+** o **Direct3D 12**.
- **Progetto sorgente:** apri `project.godot` in **Godot 4.8 Standard** e premi **F5**.

## Verifica headless
```bash
godot --headless --path . --import --quit
godot --headless --path . res://scenes/tools/verify_project.tscn
```
