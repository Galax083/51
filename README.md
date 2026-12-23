# The Slaughter~out!? Retrogame's (v0.4 — Godot 4.8 Forward+ PBR)

Versione nativa per **Steam (Windows 64-bit / Linux / Steam Deck)** costruita con **Godot 4.8 (GDScript)** e renderer moderno **Forward+ PBR** (ACES Tonemapping, HDR Glow/Bloom, SSAO, Nebbia Volumetrica, 4× MSAA).

> **Nota asset:** I file presenti su Google Drive sono usati **solo come ispirazione**. Nessuna immagine o video Drive è presente nel progetto: tutti i modelli 3D, forme Grip/Risveglio, 5 arene, veicolo buggy, shader e tracce audio sono generati nativamente in Godot.

## Modalità giocabili in v0.4
1. **Story Mode (`FILE #00: WINTER PROTOCOL`)** — Prologo 3D a 4 settori nel Bunker Slug con 5 Dossier FBI, Red Room `[Stanza Chiusa]`, Griglia Blu `Mokujin-X` e scelta Karma finale.
2. **Antico Torneo Shadow Slug (`1v1`)** — Picchiaduro 3D Best-of-3 con IA, **Sonny Sawjer**, forme **Grip/Risveglio** (`[R]`), 3 sfidanti ospiti (`Vecchio Mihay`, `Spaventapasseri`, `Samurai Oscuro`), `Mokujin-X` e **5 arene 3D**.
3. **`~Nuovo Mondo~` (Hub 3D aperto)** — Valle innevata post-nucleare `180×180m` con **buggy corazzato guidabile**, 3 Radio-Fari da riattivare e accessi diretti a Bunker Slug e Torneo.
4. **Album, Trofei, Impostazioni & `• Id|me`** — Profilo persistente pronto per Steam Cloud e GodotSteam.

## Comandi principali
- **Esplorazione (`Story Mode` / `~Nuovo Mondo~`):**
  - `WASD` / `Frecce`: Movimento • `Spazio`: Salto
  - `1`–`4` / `Q`: Tag-Switch Slaughter-boy • `F` / Click sx: Abilità
  - `E`: Interagisci (Dossier, Jukebox, Relay, Porta, Radio-Fari, **Entra/Esci Buggy**)
  - `J` / `L` o Click dx trascinato: Ruota camera • `V`: Movelist • `H`: Guida • `Esc`: Pausa
- **Guida Buggy (`~Nuovo Mondo~`):**
  - `W/S`: Accelera / Frena • `A/D`: Sterzo • `Shift`: Nitro Boost • `E`: Scendi
- **Antico Torneo Shadow Slug (`1v1` v0.5 — Combat System differenziato):**
  - `WASD`: Muovi • `Spazio`: Salta • `F` / Click sx: Combo leggera 1→2→3 (unica per personaggio)
  - `K`: Attacco Pesante (lancio / guardia spezzata) • `U` / Click dx: Mossa Speciale (dash, AoE o proiettile 3D)
  - `Shift`: Parata • `R`: Trasforma Forma Grip/Risveglio • `Esc`: Torna al Terminale
  - Effetti di stato inflitti: `BLEED`, `BURN`, `SHOCK`, `CURSE`, `ARMOR_BREAK`, `POISON`, `STUN`

## Come avviare su Windows (64-bit)
- **Eseguibile pronto:** estrai `TheSlaughterOut_Windows64_v0.5.zip` e avvia `TheSlaughterOut.exe` (mantieni `TheSlaughterOut.pck` nella stessa cartella). Richiede GPU **Vulkan 1.2+** o **Direct3D 12**.
- **Progetto sorgente:** apri `project.godot` in **Godot 4.8 Standard** e premi **F5**.

## Verifica headless
```bash
godot --headless --path . --import
godot --headless --path . res://scenes/tools/verify_project.tscn
```
