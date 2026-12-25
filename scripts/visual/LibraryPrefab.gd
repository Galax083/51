class_name LibraryPrefab
extends StaticBody3D

## Base standard per i prefab PBR v1.2 (Mesh GLB + LOD + Collider 1:1 + Material .tres).
## Applica visibility range, LOD bias, ombre e materiale condiviso senza duplicarlo.

@export var shared_material: Material
@export var override_all_surfaces: bool = false
@export var visibility_range_end_m: float = 72.0
@export var visibility_fade_margin_m: float = 8.0
@export var lod_bias_value: float = 1.0
@export var cast_shadows: bool = true

func _ready() -> void:
	apply_prefab_settings()

func apply_prefab_settings() -> void:
	collision_layer = CollisionLayers.WORLD
	collision_mask = 0
	_configure_node(self)

func _configure_node(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.visibility_range_end = visibility_range_end_m
		mi.visibility_range_end_margin = visibility_fade_margin_m
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.lod_bias = lod_bias_value
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if shared_material != null and mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				if override_all_surfaces:
					mi.set_surface_override_material(s, shared_material)
				else:
					var active := mi.get_active_material(s)
					var has_albedo_tex := false
					if active is BaseMaterial3D:
						has_albedo_tex = (active as BaseMaterial3D).albedo_texture != null
					elif active is ShaderMaterial:
						has_albedo_tex = bool((active as ShaderMaterial).get_shader_parameter("use_albedo_tex"))
					if not has_albedo_tex:
						mi.set_surface_override_material(s, shared_material)
	for child in node.get_children():
		_configure_node(child)
