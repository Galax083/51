class_name CollisionLayers
extends RefCounted

## Matrice ufficiale dei 9 Collision Layer 3D (v1.3).
## Allineata 1:1 a [layer_names] in project.godot.

const WORLD := 1 << 0           # Layer 1: terreni, pavimenti, prop statici, strutture
const ARENA_WALL := 1 << 1      # Layer 2: muri invisibili / perimetro arene & valle
const PLAYER_BODY := 1 << 2     # Layer 3: CharacterBody3D giocatore & buggy
const ENEMY_BODY := 1 << 3      # Layer 4: CharacterBody3D avversari / AI
const PLAYER_HURTBOX := 1 << 4  # Layer 5: Area3D hurtbox giocatore
const ENEMY_HURTBOX := 1 << 5   # Layer 6: Area3D hurtbox avversari
const PLAYER_HITBOX := 1 << 6   # Layer 7: Area3D hitbox armi / attacchi giocatore
const ENEMY_HITBOX := 1 << 7    # Layer 8: Area3D hitbox armi / attacchi avversari
const DESTRUCTIBLES := 1 << 8   # Layer 9: casse, barili esplosivi, detriti, armi cadute

const CAMERA_MASK := WORLD | ARENA_WALL
const PLAYER_BODY_MASK := WORLD | ARENA_WALL | ENEMY_BODY | DESTRUCTIBLES
const ENEMY_BODY_MASK := WORLD | ARENA_WALL | PLAYER_BODY | DESTRUCTIBLES
const DESTRUCTIBLE_MASK := WORLD | ARENA_WALL | PLAYER_BODY | ENEMY_BODY | DESTRUCTIBLES
const DEBRIS_MASK := WORLD | ARENA_WALL
