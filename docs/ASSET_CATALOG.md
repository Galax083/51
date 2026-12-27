# Catalogo Asset 3D — The Slaughter~out!? (`Galax083/51`)

## 1. Pipeline 3D Obbligatoria (`SIAG-3D-Asset-Forge` — Pivot `Alpha 0.6.3`)

L'unica pipeline autorizzata per creare, validare o rigenerare modelli `.glb` è **`SIAG-3D-Asset-Forge`** (`C:\SLA_Studio\SIAG-3D-Asset-Forge`), importati esclusivamente tramite `tools/import_studio_bundle.py` con sidecar obbligatorio `asset_meta.json` / `weapon_spec.json`.

- **Destinazioni runtime `SIAG-3D-Asset-Forge`:** `res://assets/studio_3d/{fighters,weapons,props,arenas}/` + `res://data/studio_overrides/weapons_catalog.json`.
- **Stato `C:\3DForge`:** **`DEPRECATED (freeze / read-only fallback fino a sostituzione completa degli asset legacy)`**. Non cancellare i `.glb` legacy ancora referenziati.

**Vincoli Godot 4.8 (Forward+):**
- Coordinate `Y-Up`, `-Z Forward`, `1u = 1m`, origine a pavimento (`minY = 0`), centrato su `X = 0, Z = 0`; `grip_origin = (0,0,0)` per armi separate.
- Normal map **OpenGL (`+Y` up)**, texture **ORM impacchettate** (`R=AO`, `G=Roughness`, `B=Metallic`).
- 5 socket standard (`Socket_Hand_R`, `Socket_Hand_L`, `Socket_Back`, `Socket_Hip_R`, `Socket_Hip_L`) + marker `VFX_Base`/`VFX_Tip`.
- Personaggi/creature: 1 solo `SkinnedMesh` multi-gruppo, 1 sola `Skin`, `colliderMode: "none"`.

---

## 2. Lotto 1 Canonico 2026 Stylized PBR 2K (`res://assets/studio_3d/`)

Tutti gli asset del Lotto 1 sono esportati da `SIAG-3D-Asset-Forge` (`e5d703b`) con texture **`2048x2048` ORM / OpenGL `+Y`**.

| Asset ID | Categoria | Percorso `.glb` | Tris | Peso | Texture |
| :--- | :--- | :--- | ---: | ---: | :--- |
| `nastysean` | `fighter` | `res://assets/studio_3d/fighters/nastysean.glb` | 15.144 | 4.67 MB | `2048x2048` ORM/OpenGL `+Y` |
| `sonny_sawjer` | `fighter` | `res://assets/studio_3d/fighters/sonny_sawjer.glb` | 15.144 | 4.62 MB | `2048x2048` ORM/OpenGL `+Y` |
| `sansqlv` | `fighter` | `res://assets/studio_3d/fighters/sansqlv.glb` | 14.792 | 4.43 MB | `2048x2048` ORM/OpenGL `+Y` |
| `sansqlv_awakened` | `fighter` | `res://assets/studio_3d/fighters/sansqlv_awakened.glb` | 15.116 | 3.24 MB | `2048x2048` ORM/OpenGL `+Y` |
| `aledez` | `fighter` | `res://assets/studio_3d/fighters/aledez.glb` | 15.174 | 4.86 MB | `2048x2048` ORM/OpenGL `+Y` |
| `dazz` | `fighter` | `res://assets/studio_3d/fighters/dazz.glb` | 14.886 | 3.37 MB | `2048x2048` ORM/OpenGL `+Y` |
| `manuelito` | `fighter` | `res://assets/studio_3d/fighters/manuelito.glb` | 15.272 | 3.87 MB | `2048x2048` ORM/OpenGL `+Y` |
| `chainsaw_sawjer` | `weapon` (Lv.2) | `res://assets/studio_3d/weapons/chainsaw_sawjer.glb` | 3.966 | 2.85 MB | `2048x2048` ORM/OpenGL `+Y` |
| `bone_claws_awakened` | `weapon` (Lv.2) | `res://assets/studio_3d/weapons/bone_claws_awakened.glb` | 4.060 | 3.04 MB | `2048x2048` ORM/OpenGL `+Y` |
| `goat_skull_totem` | `weapon` (Lv.2) | `res://assets/studio_3d/weapons/goat_skull_totem.glb` | 4.116 | 4.10 MB | `2048x2048` ORM/OpenGL `+Y` |

---

## 3. Monitor Diegetici Veo (`Alpha 0.6.3`)

- **Scena riutilizzabile:** `res://scenes/props/DiegeticVideoMonitor.tscn` (integrata su Hub 3D, Top Secret Bunker File e Antico Torneo Shadow Slug).
- **Media:** `res://assets/video/monitors/*.ogv` (Theora muto `640×360@24fps`, validati/convertiti tramite `tools/inspect_video_loop.py`).

---

## 3. Tabella Asset Legacy `3DForge` (21 modelli — freeze / read-only fallback)

I valori `Bounds (m)` riportano `targetHeightMeters` estratto dal rispettivo `.blueprint.json`.

| Asset ID | Categoria | Percorso `.glb` | Sidecar `.blueprint.json` | Arena / Scena d'uso | Bounds (m) | Collider |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `goccia_di_mare` | `accessories` | `assets/models/accessories/goccia_di_mare.glb` (530 KB) | `assets/models/accessories/goccia_di_mare.blueprint.json` | `GameDatabase.gd` (accessori equipaggiabili) | 0.26 m H | — |
| `jeff` | `accessories` | `assets/models/accessories/jeff.glb` (724 KB) | `assets/models/accessories/jeff.blueprint.json` | `GameDatabase.gd` (accessori equipaggiabili) | 0.30 m H | — |
| `silvio_orologio` | `accessories` | `assets/models/accessories/silvio_orologio.glb` (802 KB) | `assets/models/accessories/silvio_orologio.blueprint.json` | `GameDatabase.gd` (accessori equipaggiabili) | 0.24 m H | — |
| `trilly` | `accessories` | `assets/models/accessories/trilly.glb` (552 KB) | `assets/models/accessories/trilly.blueprint.json` | `GameDatabase.gd` (accessori equipaggiabili) | 0.28 m H | — |
| `mokujin_stage2` | `characters` | `assets/models/characters/mokujin_stage2.glb` (1313 KB) | `assets/models/characters/mokujin_stage2.blueprint.json` | `CharacterModelBuilder.gd` (fighter / allenamento) | 1.88 m H | — |
| `blue_drum` | `props` | `assets/models/props/blue_drum.glb` (818 KB) | `assets/models/props/blue_drum.blueprint.json` | Non referenziato (pronto per `ArenaBuilder` / Hub) | 0.96 m H | — |
| `bunker_terminal_fed` | `props` | `assets/models/props/bunker_terminal_fed.glb` (977 KB) | `assets/models/props/bunker_terminal_fed.blueprint.json` | Non referenziato (pronto per Hub Bunker) | 1.88 m H | — |
| `car_white_parked` | `props` | `assets/models/props/car_white_parked.glb` (1351 KB) | `assets/models/props/car_white_parked.blueprint.json` | Non referenziato (pronto per `ArenaBuilder` / esterni) | 1.48 m H | — |
| `concrete_ruin` | `props` | `assets/models/props/concrete_ruin.glb` (341 KB) | `assets/models/props/concrete_ruin.blueprint.json` | Non referenziato (pronto per `ArenaBuilder`) | 8.16 m H | — |
| `gravestone_monolith` | `props` | `assets/models/props/gravestone_monolith.glb` (647 KB) | `assets/models/props/gravestone_monolith.blueprint.json` | Non referenziato (pronto per `ArenaBuilder`) | 1.48 m H | — |
| `green_chair` | `props` | `assets/models/props/green_chair.glb` (386 KB) | `assets/models/props/green_chair.blueprint.json` | Non referenziato (pronto per Hub / interni) | 0.84 m H | — |
| `lodge_floor_lamp` | `props` | `assets/models/props/lodge_floor_lamp.glb` (546 KB) | `assets/models/props/lodge_floor_lamp.blueprint.json` | Non referenziato (pronto per Hub / interni) | 2.08 m H | — |
| `mook_yan_jong` | `props` | `assets/models/props/mook_yan_jong.glb` (901 KB) | `assets/models/props/mook_yan_jong.blueprint.json` | Non referenziato (pronto per Stanza Allenamento 04) | 1.76 m H | — |
| `oil_barrel` | `props` | `assets/models/props/oil_barrel.glb` (514 KB) | `assets/models/props/oil_barrel.blueprint.json` | Non referenziato (pronto per `ArenaBuilder` / Hub) | 1.14 m H | — |
| `pallet_barricade` | `props` | `assets/models/props/pallet_barricade.glb` (788 KB) | `assets/models/props/pallet_barricade.blueprint.json` | Non referenziato (pronto per `ArenaBuilder`) | 1.18 m H | — |
| `pedana_allenamento` | `props` | `assets/models/props/pedana_allenamento.glb` (684 KB) | `assets/models/props/pedana_allenamento.blueprint.json` | Non referenziato (pronto per Stanza Allenamento 04) | 0.18 m H | — |
| `shrine_madonnina` | `props` | `assets/models/props/shrine_madonnina.glb` (1341 KB) | `assets/models/props/shrine_madonnina.blueprint.json` | Non referenziato (pronto per `ArenaBuilder` / esterni) | 2.85 m H | — |
| `totem_pillar` | `props` | `assets/models/props/totem_pillar.glb` (958 KB) | `assets/models/props/totem_pillar.blueprint.json` | Non referenziato (pronto per `ArenaBuilder`) | 3.90 m H | — |
| `wooden_crate` | `props` | `assets/models/props/wooden_crate.glb` (573 KB) | `assets/models/props/wooden_crate.blueprint.json` | Non referenziato (pronto per `ArenaBuilder` / Hub) | 1.18 m H | — |
| `chainsaw_sawjer` | `weapons` | `assets/models/weapons/chainsaw_sawjer.glb` (779 KB) | `assets/models/weapons/chainsaw_sawjer.blueprint.json` | Non referenziato (arma `sonny_sawjer`) | 0.42 m H | — |
| `katana_shadow` | `weapons` | `assets/models/weapons/katana_shadow.glb` (716 KB) | `assets/models/weapons/katana_shadow.blueprint.json` | Non referenziato (arma ninja / `bat_samurai`) | 1.15 m H | — |

---

## 4. Asset Legacy Residui (pre-`3DForge`)

Modelli `.glb` senza sidecar `.blueprint.json` presenti in `assets/models/`, in attesa di migrazione futura a `3DForge`:

- **`characters/` (10 file):** `aledez.glb`, `bat_samurai.glb`, `manuelito.glb`, `mokujin.glb`, `nastysean.glb`, `nastysean_streetwear.glb`, `sansqlv.glb`, `scarecrow_fighter.glb`, `sonny_sawjer.glb`, `vecchio_mihay.glb`
- **`props/` (27 file):** `buggy.glb`, `bunker_console.glb`, `bunker_entrance.glb`, `bunker_hatch.glb`, `bunker_jukebox.glb`, `bunker_locker.glb`, `cyber_monolith.glb`, `dossier_folder.glb`, `fuel_barrel.glb`, `owl_statue.glb`, `park_bench.glb`, `pine_tree.glb`, `radio_beacon.glb`, `radio_tower.glb`, `rock_cluster.glb`, `ruined_pillar.glb`, `slaughter_citadel.glb`, `slaughterhouse_citadel.glb`, `stone_brazier.glb`, `street_lamp.glb`, `tournament_obelisk.glb`, `wood_crate.glb` *(+ eventuali duplicati/varianti legacy)*
- **`weapons/` (6 file):** `bone_blade.glb`, `brass_knuckles.glb`, `occult_grimoire.glb`, `owl_staff.glb`, `plasma_pistol.glb`, `slaughter_scythe.glb`
