# The Slaughter~out!? Retrogame's (`Alpha 0.3` — Godot 4.8 Forward+ PBR)

Versione nativa unificata per **Steam (Windows 64-bit / Linux / Steam Deck)** costruita con **Godot 4.8 (GDScript)** e renderer moderno **Forward+ PBR** (ACES Tonemapping, HDR Glow/Bloom, SSAO, Nebbia Volumetrica, 4× MSAA).

> **Download Windows (64-bit):** [`TheSlaughterOut_Windows64_alpha-0.3.zip`](https://github.com/Galax083/51/releases/download/alpha-0.3/TheSlaughterOut_Windows64_alpha-0.3.zip)

## Novità principali (`Alpha 0.3` + `3DForge`)
- **Hub 3D & Router Asincrono (`SlugBunkerHub.tscn` + `HubSceneRouter.gd`):** transizioni `Hub 3D ↔ Sotto-stanze ↔ Arena` con caricamento asincrono, dissolvenza Dark Glass + scanline (`0.35 s`) e ripristino esatto dello spawn sul varco di provenienza.
- **12 Varchi nell'Hub:** 6 attivi bidirezionali (`Antico Torneo ShadowSlug`, `Top Secret Bunker File`, `Id|me`, `Album, Trofei & Prove`, `Slaughterhouse Research Files`, `Impostazioni`), 5 sigillati con catene/beacon/popup non bloccante e porta uscita diegetica.
- **Pipeline 3D `3DForge`:** unica pipeline autorizzata per asset `.glb` (`Y-Up`, `-Z Forward`, normal map OpenGL `+Y`, texture ORM condivise, sidecar `.blueprint.json`); migrati i primi 3 prop pilota (`oil_barrel`, `wooden_crate`, `concrete_ruin`).
- **Base stabile (`Beta 1.01` / `Alpha 0.1–0.2`):** combat core `1000 HP / SP / JP`, 7 fighter × 15 mosse data-driven (`105`), 10 arene buildate, Torneo `4/8/12(bye)/16`, 2P locale, Armadio 21 accessori (`ON/OFF`), Utility AI a 4 difficoltà, `PerfLogger.gd` e `DevOverlay.gd` (`F3`/`F9`).

> **Nota asset:** La build integra i modelli 3D texturizzati, le armi, le texture PBR, l'icona e la grafica UI HD prodotti dai sottoprogetti ufficiali `5.1.4` e `Preview`. Nessun video grezzo o foto non autorizzata è incluso nel progetto (`res://`).

## Dettagli precedenti (`v0.6` Unificata con 5.1.x & Preview)
- **Grafica & Asset 3D texturizzati (`5.1.4`):** 9 personaggi GLB con texture PBR incorporate ed espressioni facciali animate (respiro, blinking `Eye_L/R`, sopracciglia, paglia `WheatStraw`), **8 armi 3D esterne** (`plasma_pistol` con `TipAnchor` forward `-Z`, `brass_knuckles`, `katana_shadow`, `bone_blade`, `occult_grimoire`, `chainsaw_sawjer`, `owl_staff`, `slaughter_scythe`), **25 prop GLB** (`19` v5.1.4 + `6` v0.6), key art HD (`title_keyart.jpg`, `roster_backdrop.jpg`, `vs_owl_cave.jpg`, ritratti/dossier card lottatori, `jukebox_audio_terminal.png`) e `icon.png`.
- **Animazioni biomeccanicamente corrette (`-Z` forward):** hard-clamp su gomiti (`>= 0`), ginocchia (`<= 0`) e mantello (`<= 0`), blending fluido `lerp_angle`, fix anti-volo per Nastysean (niente boost verticale in aria) e **levitazione signature con `FloatHalo` per Manuelito**.
- **Combat System 1v1 a 4 pulsanti + Rage/Overdrive:** 4 attacchi unici (`[J/F/LMB]`, `[K/RMB]`, `[L]`, `[U/I]`), **≥4 combo** concatenabili, **Presa imparabile** (`[G]` / `[J+K]`), **Super Art** (`[L+U]`), barra **Rage / Overdrive**, **3 modalità camera** (`[T]`), **caduta fisica dell'arma 3D al KO** (`RigidBody3D`), `VsSplashBanner`, `SegmentedBar` HUD e 7 effetti di stato (`BLEED`, `BURN`, `SHOCK`, `CURSE`, `ARMOR_BREAK`, `POISON`, `STUN`).
- **Combo sbloccabili & Prompt adattivi:** sistema `PT COMBO` persistente e **Lista Mosse & Combo (`[V]`)** sbloccabile con punti in Story Mode e `~Nuovo Mondo~`; **`InputPromptManager`** rileva automaticamente Tastiera/Mouse, PlayStation, Xbox e Switch.
- **Mondo 3D interattivo con fisica reale:** terreno ondulato `180×180m` (`TerrainBuilder`, shader PBR neve/roccia/asfalto), 2 rampe stunt, **Buggy corazzato** con allineamento pitch/roll ai pendii, sterzo ruote anteriori, camera raycast dinamica e speronamento, **~24 `InteractivePhysicsProp`** (casse distruttibili in schegge e barili esplosivi a catena), collisori solidi su **52 pini, 26 rocce** e tutti gli edifici, **`PerimeterMountains`**, **Poligono Est `Mokujin-X`**, **`bunker_jukebox` WAV** e **proiettili plasma/runa in Overworld** (AleDez / Manuelito).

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
- **Antico Torneo Shadow Slug (`1v1` v0.6):**
  - `WASD`: Muovi • `Spazio`: Salta • `C`: Dash
  - `J/F/LMB`: Atk 1 • `K/RMB`: Atk 2 • `L`: Atk 3 • `U/I`: Atk 4
  - `G` / `J+K`: **Presa imparabile** • `L+U`: **Super Art** (potenziata in **Rage 100%**)
  - `Shift`: Parata • `R`: Forma Grip / Risveglio • `T`: Cambia camera Arena (3 modalità) • `V`: Movelist • `Esc`: Terminale

*(I glifi su schermo si adattano automaticamente quando colleghi un controller PlayStation, Xbox o Switch.)*

## Come avviare su Windows (64-bit)
- **Eseguibile pronto:** estrai `TheSlaughterOut_Windows64_v0.6.zip` e avvia `TheSlaughterOut.exe` (mantieni `TheSlaughterOut.pck` nella stessa cartella). Richiede GPU **Vulkan 1.2+** o **Direct3D 12**.
- **Progetto sorgente:** apri `project.godot` in **Godot 4.8 Standard** e premi **F5**.

## Verifica headless
```bash
godot --headless --path . --import
godot --headless --path . res://scenes/tools/verify_project.tscn
```
