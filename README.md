# The Slaughter~out!? Retrogame's (Godot 4.8 — Forward+ PBR)

Versione nativa reale del gioco destinata a **Steam (Windows 64-bit / Linux / Steam Deck)**, costruita con **Godot 4.8 (GDScript)** e renderer moderno **Forward+ PBR** (ACES Tonemapping, HDR Glow/Bloom, SSAO, Nebbia Volumetrica, 4x MSAA, contorni stilizzati opzionali).

> **Nota sugli asset:** I file presenti su Google Drive sono usati **solo come ispirazione** per design, animazioni, personaggi e ambientazioni. **Nessuna immagine o video Drive è inclusa nel progetto.** Tutti i modelli 3D, shader, texture procedurali e audio sono generati nativamente in Godot.

## Come aprire il progetto su Windows (64-bit)

1. Scarica e installa **Godot 4.8 (Standard — non .NET)** da https://godotengine.org/download/windows/.
2. Apri il **Project Manager** di Godot e clicca **Import**.
3. Seleziona il file `project.godot` nella cartella `the-slaughter-out/`.
4. Premi **F5** (Play) per avviare il gioco dal Terminale Iniziale (`title_screen.tscn`).
5. Per esportare l'eseguibile Windows (`builds/windows/TheSlaughterOut.exe`), installa i template ufficiali da **Editor → Manage Export Templates** e usa il preset **Windows Desktop** già configurato in `export_presets.cfg`.

## Requisiti consigliati (Forward+)
- GPU compatibile con **Vulkan 1.2+** o **Direct3D 12** (Windows 10/11 64-bit).
- Se testi su hardware molto datato, puoi attivare il fallback da Project Settings → Rendering Method → `gl_compatibility`.

## Comandi di gioco (Prologo `FILE #00`)
- `WASD` / `Frecce` (o stick sinistro): Movimento
- `Spazio` (o pulsante sud gamepad): Salto
- `1`–`4` / `Q`: Tag-Switch Slaughter-boy (`Nastysean`, `SansQlv`, `Aledez`, `Manuelito`)
- `F` / Click sinistro: Abilità del personaggio attivo
- `E`: Interagisci (Dossier FBI, Jukebox, Console, Relay, `[Stanza Chiusa]`, Karma)
- `J` / `L` oppure tasto destro mouse trascinato: Ruota camera
- `V`: Movelist e stili del personaggio attivo
- `H`: Pannello comandi
- `Esc`: Pausa e impostazioni grafiche/audio

## Predisposizione Steam (GodotSteam)
L'autoload `scripts/autoload/SteamManager.gd` rileva automaticamente il singleton `Steam` se presente. Finché non aggiungi l'addon **GodotSteam GDExtension** in `res://addons/godotsteam/`, il gioco gira regolarmente in modalità locale senza errori.
- Per salvare i dati su **Steam Cloud**, configura Auto-Cloud puntando a `save_profile.cfg` dentro la directory `user://` di Godot.
- Gli ID achievement in `GameDatabase.TROPHIES` vengono mappati come `ACH_<ID_MAIUSCOLO>`.

## Verifica headless da riga di comando
```bash
godot --headless --path . --import
godot --headless --path . res://scenes/tools/verify_project.tscn
```
