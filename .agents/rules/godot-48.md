---
trigger: glob
globs: "**/*.gd, **/*.gdshader"
---

# Regole Godot 4.8 Forward+ & GDScript 4 (`Alpha 0.1 → Alpha 0.10`)

- Usa esclusivamente sintassi **GDScript 4 / Godot 4.8 Forward+**.
- È vietata qualsiasi sintassi Godot 3: `export var` (usa `@export`), `onready` (usa `@onready`), `yield` (usa `await`), `Spatial` (usa `Node3D`), `KinematicBody` (usa `CharacterBody3D`), `instance()` (usa `instantiate()`), vecchio `connect("sig", obj, "fn")` (usa `sig.connect(fn)`), `move_and_slide(vel, up)` (usa `velocity = ...; move_and_slide()`).
- **Tipizzazione statica obbligatoria** su tutto il codice nuovo o modificato (`var x: Type`, parametri e return type espliciti).
- **Zero allocazioni in loop critici:** niente creazioni di `Array`/`Dictionary` né chiamate `get_node()`/`find_child()` dentro `_process()` o `_physics_process()`. Cache i nodi in `@onready` o al setup.
- **Movimento fisico:** dash, affondi, spostamenti e knockback devono usare esclusivamente `CharacterBody3D.velocity` + `move_and_slide()` (mai modifica diretta di `global_position`).
- **Stabilità `Beta 1.01`:** non riscrivere moduli stabili verificati se non richiesto esplicitamente dalla `Alpha 0.X` attiva.
- **Coda roadmap:** fonte unica `Preview/` su Google Drive (`readonly`) filtrata su `Bug e Miglioramenti Videogioco Alpha 0.*` (esegui sempre e solo la singola versione successiva a `docs/HANDOFF.md`; ignora `Versioni/`, `.zip`, `v1.1–v1.11` e `.smaltimento Ai`).
- **Doppia verifica headless obbligatoria** prima di chiudere ogni edit/versione:
  1. Boot progetto: `~/tools/godot/godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
  2. Check sintassi mirato su ogni `.gd` modificato/creato: `~/tools/godot/godot --headless --path . --script res://<percorso>.gd --check-only 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
  3. Suite integrità progetto: `~/tools/godot/godot --headless --path . res://scenes/tools/verify_project.tscn` (**0 errori**, **0 nodi orfani**).
- Tutti i controlli devono restituire zero errori prima di procedere al rilascio `python3 tools/release_sync.py --version 0.X --tag alpha-0.X --title "Alpha 0.X" --all --export-win`.
- **Pipeline 3D (`SIAG-3D-Asset-Forge` — Pivot `Alpha 0.6.3`):** nuova pipeline 3D ufficiale (`C:\SLA_Studio\SIAG-3D-Asset-Forge`, `https://github.com/manzuweek-web/SIAG-3D-Asset-Forge`), import esclusivo tramite `tools/import_studio_bundle.py`. `C:\3DForge` è `DEPRECATED (freeze / read-only fallback)` fino alla sostituzione completa degli asset legacy (non cancellare i `.glb` legacy ancora caricati). Vincoli: `Y-Up`, `-Z Forward`, `1u = 1m`, `minY = 0` per fighter/prop, `grip_origin = (0,0,0)` per armi separate, 5 socket standard (`Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L`), `VFX_Base`/`VFX_Tip`, normal map OpenGL (`+Y` up), ORM impacchettato, sidecar `asset_meta.json` / `weapon_spec.json`. Commit sempre separati tra `C:\SLA`, `C:\3DForge` (read-only) e i 5 repo in `C:\SLA_Studio\`.
