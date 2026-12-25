# Libreria Materiali & Asset PBR (`res://assets/library/`) — v1.2

Standard asset centralizzato per **The Slaughter~out!?** (Godot `4.8` Forward+ 2026).

## Macro-famiglie di Materiali Condivisi (`materials/*.tres`)
Tutte le texture sorgente sono seamless e salvate in `textures/` tramite [generate_pbr_library.py](file:///home/antigravity/the-slaughter-out/tools/generate_pbr_library.py).

| Materiale `.tres` | Texel Density | Mappa Albedo / Normal / Roughness | Uso |
| :--- | :--- | :--- | :--- |
| `concrete.tres` | **2K** (`2048×2048`) | `mat_concrete_*` | Muri, pavimenti bunker, rovine cemento (Triplanar) |
| `asphalt.tres` | **2K** (`2048×2048`) | `mat_asphalt_*` | Strade, cortili esterni (Triplanar) |
| `stone.tres` | **2K** (`2048×2048`) | `mat_stone_*` | Pietra scolpita, statue, pilastri, rocce (Triplanar) |
| `stone_interior.tres` | **2K** (`2048×2048`) | `mat_stone_*` (`CULL_FRONT`) | Pareti interne grotte/arene chiuse (Triplanar) |
| `marble.tres` | **2K** (`2048×2048`) | `mat_marble_*` | Superfici lucide/cerimoniali con clearcoat (Triplanar) |
| `wood_monastery.tres` | **2K** (`2048×2048`) | `mat_wood_monastery_*` | Legno scuro, casse, panchine, monastero (Triplanar) |
| `rusted_iron.tres` | **1K** (`1024×1024`) | `mat_rusted_iron_*` | Barili, lampioni, travi metalliche arrugginite |
| `vegetation.tres` | **1K** (`1024×1024`) | `mat_vegetation_*` | Pini, aghi, fogliame con backlight |
| `char_fabric.tres` | **2K** (`2048×2048`) | `mat_char_fabric_*` | Tessuti personaggi (UV standard) |
| `char_skin.tres` | **2K** (`2048×2048`) | `mat_char_skin_*` | Pelle personaggi con subsurface scattering |
| `char_metal.tres` | **2K** (`2048×2048`) | `mat_char_metal_*` | Metalli, armi e armature personaggi |

## Regole di Importazione & Budget
- **Compressione VRAM obbligatoria:** `compress/mode=2` (BPTC/S3TC) + `mipmaps/generate=true` su tutte le texture in `res://assets/` (escluse `icon.png` e `icon.svg`).
- **Normal map:** `compress/normal_map=1` su tutte le mappe `*_normal.png`.
- **LOD automatici:** `meshes/generate_lods=true` e `meshes/create_shadow_meshes=true` su tutti i `.glb`.
- **Vietati materiali inline nei `.tscn`:** nessun `[sub_resource type="StandardMaterial3D"`, `ORMMaterial3D` o `ShaderMaterial` dentro le scene.

## Standard Prefab (`prefabs/prop_*.tscn`)
Ogni prefab eredita `LibraryPrefab` (`StaticBody3D`) e contiene:
1. `Visual`: istanza `.glb` con mesh + LOD automatici generati in importazione.
2. `Collider`: `CollisionShape3D` 1:1 misurato sull'AABB reale del modello.
3. `shared_material`: riferimento diretto a un `StandardMaterial3D` condiviso (`.tres`), mai duplicato inline.
4. `Occluder` (`OccluderInstance3D` con `BoxOccluder3D` all'80%): presente sui prop grandi (`concrete_ruin`, `ruined_pillar`, `owl_statue`, `rock_cluster`).
5. `visibility_range_end` + fade morbido configurati automaticamente a runtime da `LibraryPrefab`.
