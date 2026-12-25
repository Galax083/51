---
trigger: glob
globs:
  - "**/*.gd"
  - "**/*.gdshader"
---

# Regole Godot 4.8 Forward+ & GDScript 4

- Usa esclusivamente sintassi GDScript 4 / Godot 4.8 Forward+.
- È vietata qualsiasi sintassi Godot 3: `export var` (usa `@export`), `onready` (usa `@onready`), `yield` (usa `await`), `Spatial` (usa `Node3D`), `KinematicBody` (usa `CharacterBody3D`), `instance()` (usa `instantiate()`), vecchio `connect("sig", obj, "fn")` (usa `sig.connect(fn)`), `move_and_slide(vel, up)` (usa `velocity = ...; move_and_slide()`).
- Dopo ogni modifica a `.gd` o `.gdshader`, verifica sempre da terminale:
  `~/tools/godot/godot --headless --path ~/the-slaughter-out --quit 2>&1 | grep -E "SCRIPT ERROR|Parse Error"`
