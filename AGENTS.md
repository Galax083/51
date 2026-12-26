# AGENTS.md — The Slaughter~out!? (`Galax083/51`)

## Pipeline 3D Obbligatoria (`SIAG-3D-Asset-Forge` — Pivot `Alpha 0.6.3`)
- **`SIAG-3D-Asset-Forge`** (`C:\SLA_Studio\SIAG-3D-Asset-Forge`, `https://github.com/manzuweek-web/SIAG-3D-Asset-Forge`) è la **nuova pipeline 3D ufficiale** per creare, validare e rigenerare modelli `.glb` in questo repository.
- **`C:\3DForge`** è **`DEPRECATED (freeze / read-only fallback)`** fino alla sostituzione completa degli asset legacy in `res://` (**non cancellare** i `.glb` legacy ancora caricati).
- È vietato usare Blender legacy (`build_characters_blender.py`, `SlagBlender3D`) o script `.glb` artigianali fuori dalla pipeline ufficiale.
- **Import esclusivo tramite:** `tools/import_studio_bundle.py`.
- **Vincoli Godot 4.8 (Forward+):**
  - Sistema coordinate: `Y-Up`, `-Z Forward`, `1u = 1m`; `minY = 0` per fighter/prop, centrato su `X = 0, Z = 0`; `grip_origin = (0,0,0)` per armi separate.
  - 5 socket standard: `Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L`, più marker `VFX_Base`/`VFX_Tip`.
  - Normal map in convenzione **OpenGL (`+Y` up)**, texture **ORM impacchettate** (R=AO, G=Roughness, B=Metallic).
  - Sidecar obbligatorio accanto all'asset esportato: `asset_meta.json` / `weapon_spec.json` (mantenendo `.blueprint.json` solo per gli asset legacy `3DForge` esistenti).
  - Personaggi (`character`/`creature`): 1 solo `SkinnedMesh` multi-gruppo, 1 sola `Skin`, `colliderMode: "none"`.
- **Staging:** usa `_drive_import/` (ignorato da Git e con `.gdignore`) e `assets/generated/_smoke_test/` (ignorato da Git).
- **Regola Git:** commit **sempre separati** tra `C:\SLA`, `C:\3DForge` (read-only) e i 5 repo in `C:\SLA_Studio\`.
