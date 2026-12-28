class_name ArenaMaterialKitLoader
extends RefCounted

## Loader runtime non distruttivo per Material Kit PBR 2K (`arena_material_kit`)
## prodotti da `SIAG-3D-Asset-Forge` e importati in:
##   res://assets/studio_3d/arenas/<arena_id>/materials/
##
## Se il kit non è presente, è vuoto, manca `asset_meta.json`/texture oppure ha
## `visual_approved == false`, esce silenziosamente senza toccare la scena
## (0 errori, 0 warning).

const ARENAS_BASE_DIR: String = "res://assets/studio_3d/arenas"
const MATERIALS_SUBDIR: String = "materials"
const META_FILENAME: String = "asset_meta.json"

const DEFAULT_ALBEDO_FILE: String = "albedo.png"
const DEFAULT_NORMAL_FILE: String = "normal_gl.png"
const DEFAULT_ORM_FILE: String = "orm.png"

const EXCLUDED_ANCESTOR_SUBSTRINGS: PackedStringArray = [
	"dressingprops",
	"hubperimeterprops",
	"interactables",
	"hubcctvmonitor",
	"diegeticvideomonitor",
	"redroomcurtains",
	"redroominlay",
	"exteriorperimeter",
	"ambientparticles",
	"postnuclearsnow",
	"groundfogdrift",
	"owlcagemodule",
	"arenaprop_",
	"playerfighter",
	"enemyfighter",
	"rig_",
	"weapon",
	"bunkerterminalfed",
]

const EXCLUDED_NAME_SUBSTRINGS: PackedStringArray = [
	"monitor",
	"screen",
	"video",
	"cctv",
	"vfx",
	"particle",
	"ember",
	"snow",
	"fog",
	"decal",
	"pothole",
	"rune",
	"glow",
	"eye",
	"lantern",
	"lamp",
	"flame",
	"sign",
	"label",
	"curtain",
	"velvet",
	"window",
	"door",
	"hoist",
	"crop",
	"cactus",
	"prickly",
	"barrel",
	"drum",
	"crate",
	"chair",
	"car_",
	"pallet",
	"prop",
	"fighter",
	"rig",
	"weapon",
	"bag",
	"sash",
	"owlstatue",
	"statue",
	"brazier",
	"bench",
	"tree",
	"pine",
	"rock",
	"stripe",
	"parkline",
	"strip",
	"bracket",
	"canopy",
	"foliage",
	"reed",
	"shrub",
	"debris",
]

const STRUCTURAL_NAME_SUBSTRINGS: PackedStringArray = [
	"floor",
	"platformdeck",
	"walkway",
	"wall",
	"pillar",
	"column",
	"col_",
	"curb",
	"pedestal",
	"balustrade",
	"undercore",
	"floatingbase",
	"caveshell",
	"elevator",
	"housebody",
	"houseroof",
	"beam",
	"lintel",
	"sideisland",
	"slab",
	"step",
]

static var _texture_cache: Dictionary = {}
static var _meta_cache: Dictionary = {}
static var _material_cache: Dictionary = {}
static var _mesh_name_structural_cache: Dictionary = {}
static var _ancestor_excluded_cache: Dictionary = {}
static var _excluded_ancestor_regex: RegEx = null
static var _excluded_name_regex: RegEx = null
static var _structural_name_regex: RegEx = null
static var _fallback_decode_count: int = 0


static func clear_cache() -> void:
	_texture_cache.clear()
	_meta_cache.clear()
	_material_cache.clear()
	_mesh_name_structural_cache.clear()
	_ancestor_excluded_cache.clear()
	_fallback_decode_count = 0


static func get_cache_stats() -> Dictionary:
	return {
		"textures": _texture_cache.size(),
		"metas": _meta_cache.size(),
		"materials": _material_cache.size(),
		"mesh_names": _mesh_name_structural_cache.size(),
		"ancestor_names": _ancestor_excluded_cache.size(),
		"fallback_decodes": _fallback_decode_count,
	}


static func _is_triplanar_allowed_for_preset() -> bool:
	var preset_id: String = (
		str(GameState.graphics_preset).to_lower() if RenderPipeline2026.has_class_gamestate() else "medium"
	)
	return preset_id == "high" or preset_id == "ultra"


static func apply_material_kit_if_present(root: Node, arena_id: String) -> Dictionary:
	if root == null:
		return _make_result(false, "not_present_or_unapproved", 0)

	var clean_id: String = arena_id.strip_edges().to_lower()
	if clean_id.is_empty() or clean_id.contains("..") or clean_id.contains("/") or clean_id.contains("\\"):
		return _make_result(false, "not_present_or_unapproved", 0)

	var mat_dir: String = "%s/%s/%s" % [ARENAS_BASE_DIR, clean_id, MATERIALS_SUBDIR]
	var allow_triplanar: bool = _is_triplanar_allowed_for_preset()
	var mat_key: String = "%s|%d" % [clean_id, 1 if allow_triplanar else 0]

	var kit_mat: StandardMaterial3D = _material_cache.get(mat_key, null) as StandardMaterial3D
	if kit_mat == null:
		var kit_entry: Dictionary = _resolve_or_cache_kit_meta(clean_id, mat_dir)
		if not bool(kit_entry.get("valid", false)):
			return _make_result(false, "not_present_or_unapproved", 0)

		var meta: Dictionary = kit_entry.get("meta", {}) as Dictionary
		var tex_paths: Dictionary = kit_entry.get("tex_paths", {}) as Dictionary
		var albedo_path: String = str(tex_paths.get("albedo", ""))
		var normal_path: String = str(tex_paths.get("normal_gl", ""))
		var orm_path: String = str(tex_paths.get("orm", ""))
		if albedo_path.is_empty() or normal_path.is_empty() or orm_path.is_empty():
			return _make_result(false, "not_present_or_unapproved", 0)

		var albedo_tex: Texture2D = _load_texture_silent(albedo_path)
		var normal_tex: Texture2D = _load_texture_silent(normal_path)
		var orm_tex: Texture2D = _load_texture_silent(orm_path)
		if albedo_tex == null or normal_tex == null or orm_tex == null:
			return _make_result(false, "not_present_or_unapproved", 0)

		kit_mat = _build_pbr_material(albedo_tex, normal_tex, orm_tex, meta, allow_triplanar)
		_material_cache[mat_key] = kit_mat

	var updated_count: int = _apply_to_structural_meshes(root, root, kit_mat)

	return {
		"applied": true,
		"reason": "applied",
		"meshes_updated": updated_count,
		"arena_id": clean_id,
		"material_dir": mat_dir,
	}


static func _resolve_or_cache_kit_meta(clean_id: String, mat_dir: String) -> Dictionary:
	if _meta_cache.has(clean_id):
		return _meta_cache[clean_id] as Dictionary

	var invalid_entry: Dictionary = {"valid": false}
	var abs_mat_dir: String = ProjectSettings.globalize_path(mat_dir)
	if not DirAccess.dir_exists_absolute(abs_mat_dir):
		_meta_cache[clean_id] = invalid_entry
		return invalid_entry

	var files: PackedStringArray = _list_dir_files(abs_mat_dir)
	if files.is_empty():
		_meta_cache[clean_id] = invalid_entry
		return invalid_entry

	var meta_path: String = mat_dir.path_join(META_FILENAME)
	var meta: Dictionary = _load_json_dict_silent(meta_path)
	if meta.is_empty():
		_meta_cache[clean_id] = invalid_entry
		return invalid_entry

	if meta.has("visual_approved") and not bool(meta.get("visual_approved", false)):
		_meta_cache[clean_id] = invalid_entry
		return invalid_entry

	var tex_paths: Dictionary = _resolve_texture_paths(mat_dir, files, meta)
	if (
		str(tex_paths.get("albedo", "")).is_empty()
		or str(tex_paths.get("normal_gl", "")).is_empty()
		or str(tex_paths.get("orm", "")).is_empty()
	):
		_meta_cache[clean_id] = invalid_entry
		return invalid_entry

	var valid_entry: Dictionary = {
		"valid": true,
		"mat_dir": mat_dir,
		"meta": meta,
		"tex_paths": tex_paths,
	}
	_meta_cache[clean_id] = valid_entry
	return valid_entry


static func _make_result(applied: bool, reason: String, meshes_updated: int) -> Dictionary:
	return {
		"applied": applied,
		"reason": reason,
		"meshes_updated": meshes_updated,
	}


static func _list_dir_files(abs_dir: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return result
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not entry.begins_with(".") and not dir.current_is_dir():
			result.append(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	return result


static func _load_json_dict_silent(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var f: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return {}
	var text: String = f.get_as_text()
	f.close()
	if text.strip_edges().is_empty():
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return {}
	var data: Variant = parser.data
	if data is Dictionary:
		return data as Dictionary
	return {}


static func _resolve_texture_paths(mat_dir: String, files: PackedStringArray, meta: Dictionary) -> Dictionary:
	var textures_meta: Dictionary = {}
	var raw_textures: Variant = meta.get("textures", null)
	if raw_textures is Dictionary:
		textures_meta = raw_textures as Dictionary

	var albedo_path: String = _find_texture_path(
		mat_dir,
		files,
		meta,
		textures_meta,
		["albedo", "albedo_texture", "base_color"],
		DEFAULT_ALBEDO_FILE,
		"_albedo.png"
	)
	var normal_path: String = _find_texture_path(
		mat_dir,
		files,
		meta,
		textures_meta,
		["normal_gl", "normal", "normal_texture"],
		DEFAULT_NORMAL_FILE,
		"_normal_gl.png"
	)
	var orm_path: String = _find_texture_path(
		mat_dir, files, meta, textures_meta, ["orm", "orm_texture"], DEFAULT_ORM_FILE, "_orm.png"
	)

	return {
		"albedo": albedo_path,
		"normal_gl": normal_path,
		"orm": orm_path,
	}


static func _find_texture_path(
	mat_dir: String,
	files: PackedStringArray,
	meta: Dictionary,
	textures_meta: Dictionary,
	keys: Array[String],
	exact_default: String,
	suffix_pattern: String
) -> String:
	for k: String in keys:
		var candidate_raw: Variant = textures_meta.get(k, meta.get(k, ""))
		if candidate_raw is String:
			var candidate: String = (candidate_raw as String).strip_edges()
			if not candidate.is_empty() and not candidate.contains(".."):
				var resolved: String = candidate if candidate.begins_with("res://") else mat_dir.path_join(candidate)
				if _file_exists_any(resolved):
					return resolved

	var exact_res: String = mat_dir.path_join(exact_default)
	if _file_exists_any(exact_res):
		return exact_res

	for file_name: String in files:
		if file_name.to_lower().ends_with(suffix_pattern):
			var res_path: String = mat_dir.path_join(file_name)
			if _file_exists_any(res_path):
				return res_path

	return ""


static func _file_exists_any(res_path: String) -> bool:
	return ResourceLoader.exists(res_path) or FileAccess.file_exists(res_path)


static func _load_texture_silent(res_path: String) -> Texture2D:
	if _texture_cache.has(res_path):
		return _texture_cache[res_path] as Texture2D

	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE)
		if loaded is Texture2D:
			var tex: Texture2D = loaded as Texture2D
			_texture_cache[res_path] = tex
			return tex
		return null

	if FileAccess.file_exists(res_path):
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			var img_tex: ImageTexture = ImageTexture.create_from_image(img)
			_fallback_decode_count += 1
			_texture_cache[res_path] = img_tex
			return img_tex

	return null


static func _build_pbr_material(
	albedo_tex: Texture2D, normal_tex: Texture2D, orm_tex: Texture2D, meta: Dictionary, allow_triplanar: bool = true
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_texture = albedo_tex

	# Normal map in convenzione OpenGL (+Y up)
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	if meta.has("normal_scale"):
		var ns_raw: Variant = meta.get("normal_scale", 1.0)
		if ns_raw is float or ns_raw is int:
			mat.normal_scale = float(ns_raw)

	# ORM impacchettata: R = AO, G = Roughness, B = Metallic
	mat.ao_enabled = true
	mat.ao_texture = orm_tex
	mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	mat.roughness = 1.0
	mat.roughness_texture = orm_tex
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN

	mat.metallic = 1.0
	mat.metallic_texture = orm_tex
	mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE

	if allow_triplanar and meta.has("uv1_triplanar") and bool(meta.get("uv1_triplanar", false)):
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true

	var raw_uv_scale: Variant = meta.get("uv1_scale", null)
	if raw_uv_scale is Array and (raw_uv_scale as Array).size() >= 3:
		var arr: Array = raw_uv_scale as Array
		mat.uv1_scale = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	elif raw_uv_scale is float or raw_uv_scale is int:
		var s: float = float(raw_uv_scale)
		mat.uv1_scale = Vector3(s, s, s)

	return mat


static func _ensure_regex_compiled() -> void:
	if _excluded_ancestor_regex == null:
		_excluded_ancestor_regex = _compile_substring_regex(EXCLUDED_ANCESTOR_SUBSTRINGS)
	if _excluded_name_regex == null:
		_excluded_name_regex = _compile_substring_regex(EXCLUDED_NAME_SUBSTRINGS)
	if _structural_name_regex == null:
		_structural_name_regex = _compile_substring_regex(STRUCTURAL_NAME_SUBSTRINGS)


static func _compile_substring_regex(tokens: PackedStringArray) -> RegEx:
	var escaped: PackedStringArray = PackedStringArray()
	for tok: String in tokens:
		var esc: String = tok
		for ch: String in ["\\", ".", "+", "*", "?", "^", "$", "(", ")", "[", "]", "{", "}", "|"]:
			esc = esc.replace(ch, "\\" + ch)
		escaped.append(esc)
	var re: RegEx = RegEx.new()
	re.compile("|".join(escaped))
	return re


static func _is_structural_mesh_name(own_name: String) -> bool:
	if _mesh_name_structural_cache.has(own_name):
		return bool(_mesh_name_structural_cache[own_name])
	_ensure_regex_compiled()
	var result: bool = _excluded_name_regex.search(own_name) == null and _structural_name_regex.search(own_name) != null
	_mesh_name_structural_cache[own_name] = result
	return result


static func _is_excluded_ancestor_name(anc_name: String) -> bool:
	if _ancestor_excluded_cache.has(anc_name):
		return bool(_ancestor_excluded_cache[anc_name])
	_ensure_regex_compiled()
	var result: bool = _excluded_ancestor_regex.search(anc_name) != null
	_ancestor_excluded_cache[anc_name] = result
	return result


static func _apply_to_structural_meshes(node: Node, root: Node, mat: StandardMaterial3D) -> int:
	var updated: int = 0
	var lower_name: String = str(node.name).to_lower()
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null and _is_structural_mesh_name(lower_name):
			mi.material_override = mat
			updated += 1

	# Prune excluded ancestor subtrees top-down (never prune root itself,
	# matching `while cur != null and cur != root`).
	if node != root and _is_excluded_ancestor_name(lower_name):
		return updated

	var child_count: int = node.get_child_count()
	for i: int in range(child_count):
		updated += _apply_to_structural_meshes(node.get_child(i), root, mat)
	return updated


static func _is_structural_target(mi: MeshInstance3D, root: Node) -> bool:
	if mi.mesh == null:
		return false

	var own_name: String = str(mi.name).to_lower()
	if not _is_structural_mesh_name(own_name):
		return false

	var cur: Node = mi.get_parent()
	while cur != null and cur != root:
		if _is_excluded_ancestor_name(str(cur.name).to_lower()):
			return false
		cur = cur.get_parent()

	return true
