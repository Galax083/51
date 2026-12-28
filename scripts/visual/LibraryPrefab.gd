class_name LibraryPrefab
extends StaticBody3D

## Base standard per i prefab PBR v1.2 (Mesh GLB + LOD + Collider 1:1 + Material .tres).
## Applica visibility range, LOD bias, ombre e materiale condiviso senza duplicarlo.

static var _merged_mesh_cache: Dictionary = {}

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
	_try_merge_static_visual()


func _try_merge_static_visual() -> void:
	var visual: Node3D = get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	var cache_key: String = (
		"%s|%s" % [scene_file_path, str(shared_material.get_rid()) if shared_material != null else "none"]
	)
	if not scene_file_path.is_empty() and _merged_mesh_cache.has(cache_key):
		_replace_visual_with_merged(visual, _merged_mesh_cache[cache_key] as Array)
		return

	var mesh_nodes: Array[MeshInstance3D] = []
	_collect_static_meshes(visual, mesh_nodes)
	if mesh_nodes.size() <= 1:
		return

	var groups: Dictionary = {}
	for mi: MeshInstance3D in mesh_nodes:
		var rel: Transform3D = _compute_relative_transform(mi, visual)
		for s: int in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			var key_id: int = mat.get_instance_id() if mat != null else 0
			if not groups.has(key_id):
				groups[key_id] = {"mat": mat, "items": []}
			(groups[key_id]["items"] as Array).append({"mesh": mi.mesh, "surf": s, "xform": rel})

	var merged_entries: Array = []
	for key_id: Variant in groups.keys():
		var g: Dictionary = groups[key_id] as Dictionary
		var items: Array = g["items"] as Array
		var mat: Material = g["mat"] as Material
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any_added: bool = false
		for item_v: Variant in items:
			var item: Dictionary = item_v as Dictionary
			var m: Mesh = item["mesh"] as Mesh
			if m is ArrayMesh:
				var am_src: ArrayMesh = m as ArrayMesh
				var s_idx: int = int(item["surf"])
				if am_src.surface_get_primitive_type(s_idx) == Mesh.PRIMITIVE_TRIANGLES:
					st.append_from(m, s_idx, item["xform"] as Transform3D)
					any_added = true
			else:
				st.append_from(m, int(item["surf"]), item["xform"] as Transform3D)
				any_added = true
		if not any_added:
			return
		var merged_mesh: ArrayMesh = st.commit()
		if merged_mesh == null:
			return
		merged_entries.append({"mesh": merged_mesh, "mat": mat})

	if merged_entries.size() >= mesh_nodes.size():
		return
	if not scene_file_path.is_empty():
		_merged_mesh_cache[cache_key] = merged_entries
	_replace_visual_with_merged(visual, merged_entries)


func _replace_visual_with_merged(visual: Node3D, merged_entries: Array) -> void:
	for ch: Node in visual.get_children():
		visual.remove_child(ch)
		ch.queue_free()
	var idx: int = 0
	for entry_v: Variant in merged_entries:
		var entry: Dictionary = entry_v as Dictionary
		var mi := MeshInstance3D.new()
		mi.name = "MergedVisual_%d" % idx
		mi.mesh = entry["mesh"] as ArrayMesh
		mi.material_override = entry["mat"] as Material
		mi.visibility_range_end = visibility_range_end_m
		mi.visibility_range_end_margin = visibility_fade_margin_m
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.lod_bias = lod_bias_value
		mi.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if cast_shadows
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		visual.add_child(mi)
		idx += 1


func _collect_static_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null and mi.skin == null and mi.skeleton.is_empty():
			out.append(mi)
	for ch: Node in node.get_children():
		_collect_static_meshes(ch, out)


func _compute_relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _configure_node(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.visibility_range_end = visibility_range_end_m
		mi.visibility_range_end_margin = visibility_fade_margin_m
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.lod_bias = lod_bias_value
		mi.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if cast_shadows
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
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
