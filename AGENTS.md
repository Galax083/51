# AGENTS.md — The Slaughter~out!? (`Galax083/51`)

## Pipeline 3D Obbligatoria (`3DForge`)
- **`3DForge`** (`C:\3DForge`, oppure `tools/3DForge/` se confinato) è l'**unica pipeline 3D autorizzata** per creare o rigenerare modelli `.glb` in questo repository.
- È vietato usare Blender legacy (`build_characters_blender.py`, `SlagBlender3D`) o script `.glb` artigianali fuori da `3DForge`.
- **Ciclo obbligatorio per ogni asset 3D:**
  1. `schema` (`npm run cli -- schema`)
  2. `validate` (`npm run cli -- validate <blueprint.json>`)
  3. `generate` (`npm run cli -- generate <blueprint.json|preset_id>`)
  4. `preview` (`npm run cli -- preview <blueprint.json|preset_id> --out <relative.png>`)
  5. **Ispezione visiva** del Contact Sheet PNG
  6. `export` (`npm run cli -- export <blueprint.json|preset_id> --out <relative.glb>`)
- **Vincoli Godot 4.8 (Forward+):**
  - Sistema coordinate: `Y-Up`, `-Z Forward`, `1u = 1m`, origine a pavimento (`minY = 0`), centrato su `X = 0, Z = 0`.
  - Normal map in convenzione **OpenGL (`+Y` up)**, texture **ORM impacchettate** (R=AO, G=Roughness, B=Metallic).
  - Ogni `.glb` esportato deve mantenere il proprio sidecar **`.blueprint.json`** nella stessa cartella.
  - Personaggi (`character`/`creature`): 1 solo `SkinnedMesh` multi-gruppo, 1 sola `Skin`, `colliderMode: "none"`.
- **Staging:** usa `_drive_import/` (ignorato da Git e con `.gdignore`) e `assets/generated/_smoke_test/` (ignorato da Git).
- **Regola Git:** commit **sempre separati** tra `51` (`C:\SLA`) e `3DForge` (`C:\3DForge`).
