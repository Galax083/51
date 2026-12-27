---
trigger: glob
globs: "**/*.gd, **/*.gdshader"
---

# Regole Godot 4.8 Forward+ & GDScript 4 (`Alpha 0.6.4`)

- Usa esclusivamente sintassi **GDScript 4 / Godot 4.8 Forward+**.
- È vietata qualsiasi sintassi Godot 3: `export var` (`@export`), `onready` (`@onready`), `yield` (`await`), `Spatial` (`Node3D`), `KinematicBody` (`CharacterBody3D`), `instance()` (`instantiate()`), vecchio `connect("sig", obj, "fn")` (`sig.connect(fn)`), `move_and_slide(vel, up)` (`velocity = ...; move_and_slide()`).
- **Tipizzazione statica obbligatoria** su tutto il codice nuovo o modificato (`var x: Type`, parametri e return type espliciti).
- **Zero allocazioni in loop critici:** niente creazioni di `Array`/`Dictionary` né chiamate `get_node()`/`find_child()` dentro `_process()` o `_physics_process()`. Cache i nodi in `@onready` o al setup.
- **Movimento fisico:** dash, affondi, spostamenti e knockback devono usare esclusivamente `CharacterBody3D.velocity` + `move_and_slide()` (mai modifica diretta di `global_position`).
- **Principio SIAG-First & Master Bible:** la fonte canonica unica è `docs/SLA_MASTER_BIBLE.md` (e `docs/sla_master_bible.json`). Prima di creare a mano VFX/shader, armi, asset 3D, bilanciamenti o audio, usa il modulo SIAG competente in `C:\SLA_Studio\` e importa via `tools/import_studio_bundle.py`.
- **Doppia verifica headless obbligatoria** prima di chiudere ogni edit/versione:
  1. Boot progetto: `~/tools/godot/godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
  2. Check sintassi mirato su ogni `.gd` modificato/creato: `~/tools/godot/godot --headless --path . --script res://<percorso>.gd --check-only 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
  3. Suite integrità progetto: `~/tools/godot/godot --headless --path . res://scenes/tools/verify_project.tscn` (**0 errori**, **0 nodi orfani**).
- Tutti i controlli devono restituire zero errori prima di procedere al rilascio `python3 tools/release_sync.py --version 0.X --tag alpha-0.X --title "Alpha 0.X" --all --export-win`.
- **Pipeline 3D (`SIAG-3D-Asset-Forge`):** unica pipeline 3D ufficiale (`C:\SLA_Studio\SIAG-3D-Asset-Forge`, `https://github.com/Galax083/SIAG-3D-Asset-Forge`), import esclusivo tramite `tools/import_studio_bundle.py`. Standard **2026 Stylized PBR 2K** e 3 armi separate canoniche: `chainsaw_sawjer`, `bone_claws_awakened`, `goat_skull_totem`. Vincoli: `Y-Up`, `-Z Forward`, `1u = 1m`, `minY = 0` per fighter/prop, `grip_origin = (0,0,0)` per armi separate, 5 socket standard (`Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L`), `VFX_Base`/`VFX_Tip`, normal map OpenGL (`+Y` up), ORM impacchettato, sidecar `asset_meta.json` / `weapon_spec.json`. Commit sempre separati tra `C:\SLA` e i 5 repo in `C:\SLA_Studio\`.
- **Budget Prestazioni GTX 650 Ti BOOST 2 GB VRAM:**
  - Target **60 FPS** su Low/Medium; VRAM gioco **`< 1.600 MiB`**.
  - Compressione VRAM **BPTC/S3TC**, Texture Streaming **`384–512 MB`**.
  - Draw call **`<= 150–250`** (materiali `.tres` condivisi, `MultiMeshInstance3D`).
  - Max **1 `DirectionalLight3D`** con ombre su Low/Medium; **zero ombre `PointLight2D`**; **MSAA OFF** su 2 GB VRAM.
  - Tutti i `SubViewport` su `UPDATE_WHEN_VISIBLE`.
- **21 Accessori sempre attivi:** nessun toggle ON/OFF; ogni accessorio equipaggiato applica sempre il proprio `StatModifier` con cap di sicurezza anti-accumulo.
