class_name WeaponActor
extends Node3D

## Sistema Armi Separate Livello 2 (WeaponActor) — Godot 4.8 Forward+.
## Coordinate: Y-Up, -Z Forward, 1u = 1m, grip_origin = (0, 0, 0).
## Gestisce catalogo studio/fallback, 5 socket standard, stato EQUIPPED/DROPPED,
## fisica dedicata anti-incastro (DESTRUCTIBLES / DEBRIS_MASK), clamp OOB,
## raccolta [E], scia VFX leggera e diagnostica runtime.

signal dropped(weapon_actor: WeaponActor, world_pos: Vector3)
signal picked_up(weapon_actor: WeaponActor, socket_name: String)

enum State {
	EQUIPPED,
	DROPPED,
}

const CATALOG_PATH: String = "res://data/studio_overrides/weapons_catalog.json"
const STUDIO_WEAPONS_DIR: String = "res://assets/studio_3d/weapons/"
const LEGACY_WEAPONS_DIR: String = "res://assets/models/weapons/"
const STANDARD_SOCKETS: Array[String] = [
	"Socket_Hand_R",
	"Socket_Hand_L",
	"Socket_Back",
	"Socket_Hip_R",
	"Socket_Hip_L",
]
const PICKUP_RADIUS_M: float = 1.4
const KILL_ZONE_Y: float = -2.0
const SAFE_DROP_Y: float = 0.65
const TRAIL_MAX_SAMPLES: int = 10
const TRAIL_SAMPLE_LIFETIME: float = 0.14

static var _catalog_cache: Dictionary = {}
static var _catalog_loaded: bool = false
static var _glb_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}

var weapon_id: String = ""
var display_name: String = ""
var owner_fighter: Node3D = null
var state: State = State.EQUIPPED
var active_socket: String = "Socket_Hand_R"
var grip_socket: String = "Socket_Hand_R"
var holster_socket: String = "Socket_Back"
var draw_mode: String = "always_held"
var impact_class: String = "blade"
var reach_m: float = 0.9
var damage_bonus: float = 1.0
var using_fallback_mesh: bool = false
var is_holstered: bool = false

var bounds_radius: float = 8.6
var bounds_rect: Vector2 = Vector2.ZERO
var clamp_count: int = 0
var last_clamp_reason: String = ""

var _spec: Dictionary = {}
var _mass: float = 2.5
var _friction: float = 0.65
var _bounce: float = 0.20
var _collider_size: Vector3 = Vector3(0.20, 0.20, 0.95)
var _vfx_base_local: Vector3 = Vector3(0.0, 0.0, -0.15)
var _vfx_tip_local: Vector3 = Vector3(0.0, 0.0, -0.95)
var _vfx_color: Color = Color("#ff7b1c")

var _visual_root: Node3D = null
var _vfx_base: Node3D = null
var _vfx_tip: Node3D = null
var _trail_mesh: MeshInstance3D = null
var _trail_imm_mesh: ImmediateMesh = null
var _trail_active: bool = false
var _trail_samples: Array[Dictionary] = []
var _pickup_prompt: Label3D = null
var _dropped_body: RigidBody3D = null

var _cached_pickup_dist: float = 999.0
var _cached_can_pickup: bool = false
var _cached_speed_mps: float = 0.0
var _cached_prompt_visible: bool = false


static func _build_fallback_catalog() -> Dictionary:
	return {
		"chainsaw_sawjer":
		{
			"weapon_id": "chainsaw_sawjer",
			"display_name": "Motosega di Sonny Sawjer",
			"owner_fighter_id": "sonny_sawjer",
			"grip_socket": "Socket_Hand_R",
			"holster_socket": "Socket_Back",
			"draw_mode": "always_held",
			"grip_origin": [0.0, 0.0, 0.0],
			"vfx_base": [0.0, 0.04, -0.18],
			"vfx_tip": [0.0, 0.04, -1.12],
			"reach_m": 1.12,
			"damage_bonus": 1.08,
			"impact_class": "chainsaw_rend",
			"physics":
			{
				"mass": 4.2,
				"friction": 0.65,
				"bounce": 0.18,
				"collider_size": [0.22, 0.24, 1.15],
			},
			"pbr_palette":
			{
				"primary": "#FF6A00",
				"secondary": "#2A2D34",
				"accent": "#C8CDD4",
				"vfx": "#FF3B1F",
			},
			"glb_path": "res://assets/studio_3d/weapons/chainsaw_sawjer/chainsaw_sawjer.glb",
			"weapon_spec_path": "res://assets/studio_3d/weapons/chainsaw_sawjer/weapon_spec.json",
			"fallback_style": "chainsaw",
		},
		"bone_claws_awakened":
		{
			"weapon_id": "bone_claws_awakened",
			"display_name": "Artigli Ossei (Risvegliato)",
			"owner_fighter_id": "sansqlv_awakened",
			"grip_socket": "Socket_Hand_R",
			"holster_socket": "Socket_Back",
			"draw_mode": "always_held",
			"grip_origin": [0.0, 0.0, 0.0],
			"vfx_base": [0.0, 0.02, -0.06],
			"vfx_tip": [0.0, 0.02, -0.68],
			"reach_m": 0.72,
			"damage_bonus": 1.06,
			"impact_class": "bone_slash",
			"physics":
			{
				"mass": 1.8,
				"friction": 0.55,
				"bounce": 0.25,
				"collider_size": [0.18, 0.16, 0.72],
			},
			"pbr_palette":
			{
				"primary": "#EAE6DF",
				"secondary": "#2D3A4B",
				"accent": "#1C1C1E",
				"vfx": "#A2FFBD",
			},
			"glb_path": "res://assets/studio_3d/weapons/bone_claws_awakened/bone_claws_awakened.glb",
			"weapon_spec_path": "res://assets/studio_3d/weapons/bone_claws_awakened/weapon_spec.json",
			"fallback_style": "bone_claws",
		},
		"goat_skull_totem":
		{
			"weapon_id": "goat_skull_totem",
			"display_name": "Totem Teschio Caprino",
			"owner_fighter_id": "manuelito",
			"grip_socket": "Socket_Hand_R",
			"holster_socket": "Socket_Hip_L",
			"draw_mode": "draw_on_attack",
			"grip_origin": [0.0, 0.0, 0.0],
			"vfx_base": [0.0, 0.0, -0.20],
			"vfx_tip": [0.0, 0.0, -1.28],
			"reach_m": 1.28,
			"damage_bonus": 1.10,
			"impact_class": "heavy_blunt",
			"physics":
			{
				"mass": 3.4,
				"friction": 0.70,
				"bounce": 0.20,
				"collider_size": [0.24, 0.24, 1.30],
			},
			"pbr_palette":
			{
				"primary": "#D8D0C0",
				"secondary": "#2F3329",
				"accent": "#2648A8",
				"vfx": "#B466FF",
			},
			"glb_path": "res://assets/studio_3d/weapons/goat_skull_totem/goat_skull_totem.glb",
			"weapon_spec_path": "res://assets/studio_3d/weapons/goat_skull_totem/weapon_spec.json",
			"fallback_style": "goat_totem",
			"hitbox_shape": "capsule",
			"hitbox_extents": [0.16, 0.16, 0.66],
			"hitbox_offset": [0.0, 0.02, -0.58],
		},
		"plasma_pistol":
		{
			"weapon_id": "plasma_pistol",
			"display_name": "Pistola al Plasma",
			"owner_fighter_id": "aledez",
			"grip_socket": "Socket_Hand_R",
			"holster_socket": "Socket_Hip_R",
			"draw_mode": "always_held",
			"grip_origin": [0.0, 0.0, 0.0],
			"vfx_base": [0.0, 0.02, -0.06],
			"vfx_tip": [0.0, 0.02, -0.52],
			"reach_m": 0.52,
			"damage_bonus": 1.05,
			"impact_class": "plasma",
			"physics":
			{
				"mass": 1.6,
				"friction": 0.60,
				"bounce": 0.20,
				"collider_size": [0.14, 0.16, 0.44],
			},
			"pbr_palette":
			{
				"primary": "#2A2438",
				"secondary": "#1A1822",
				"accent": "#D066FF",
				"vfx": "#D066FF",
			},
			"glb_path": "res://assets/models/weapons/plasma_pistol.glb",
			"weapon_spec_path": "",
			"fallback_style": "plasma_pistol",
			"hitbox_shape": "box",
			"hitbox_extents": [0.14, 0.16, 0.44],
			"hitbox_offset": [0.0, 0.02, -0.26],
		},
		"brass_knuckles":
		{
			"weapon_id": "brass_knuckles",
			"display_name": "Tirapugni d'Ottone",
			"owner_fighter_id": "nastysean",
			"grip_socket": "Socket_Hand_R",
			"holster_socket": "Socket_Hip_R",
			"draw_mode": "always_held",
			"grip_origin": [0.0, 0.0, 0.0],
			"vfx_base": [0.0, 0.01, -0.04],
			"vfx_tip": [0.0, 0.01, -0.44],
			"reach_m": 0.44,
			"damage_bonus": 1.04,
			"impact_class": "blunt",
			"physics":
			{
				"mass": 0.85,
				"friction": 0.68,
				"bounce": 0.24,
				"collider_size": [0.20, 0.16, 0.36],
			},
			"pbr_palette":
			{
				"primary": "#D4A43C",
				"secondary": "#3A3122",
				"accent": "#FF9C42",
				"vfx": "#FF9C42",
			},
			"glb_path": "res://assets/models/weapons/brass_knuckles.glb",
			"weapon_spec_path": "",
			"fallback_style": "brass_knuckles",
			"hitbox_shape": "box",
			"hitbox_extents": [0.20, 0.16, 0.36],
			"hitbox_offset": [0.0, 0.01, -0.22],
		},
	}


static func load_catalog(force_reload: bool = false) -> Dictionary:
	if _catalog_loaded and not force_reload:
		return _catalog_cache
	_catalog_loaded = true
	var fallback: Dictionary = _build_fallback_catalog()
	var raw: Dictionary = StudioOverridesLoader.load_json_safe(CATALOG_PATH)
	if raw.is_empty():
		_catalog_cache = fallback
		return _catalog_cache
	var weapons_var: Variant = raw.get("weapons", {})
	if not (weapons_var is Dictionary):
		_catalog_cache = fallback
		return _catalog_cache
	var weapons_dict: Dictionary = (weapons_var as Dictionary).duplicate(true)
	for k: String in fallback.keys():
		if not weapons_dict.has(k):
			weapons_dict[k] = fallback[k]
	_catalog_cache = weapons_dict
	return _catalog_cache


static func _load_cached_glb(path: String) -> PackedScene:
	if _glb_cache.has(path):
		return _glb_cache[path] as PackedScene
	var packed: PackedScene = null
	if ResourceLoader.exists(path):
		var loaded_res: Resource = load(path)
		if loaded_res is PackedScene:
			packed = loaded_res as PackedScene
	_glb_cache[path] = packed
	return packed


static func _load_cached_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			tex = res as Texture2D
	_texture_cache[path] = tex
	return tex


static func prewarm_weapon(w_id: String) -> void:
	if w_id.is_empty():
		return
	var catalog: Dictionary = load_catalog()
	var base_spec: Dictionary = catalog.get(w_id, {}) as Dictionary if catalog.get(w_id, {}) is Dictionary else {}
	var clean_id: String = w_id.to_lower()
	var studio_glb_path: String = "%s%s/%s.glb" % [STUDIO_WEAPONS_DIR, clean_id, clean_id]
	var legacy_glb_path: String = "%s%s.glb" % [LEGACY_WEAPONS_DIR, clean_id]
	var glb_path: String = str(base_spec.get("glb_path", ""))
	var glb_candidates: Array[String] = [studio_glb_path]
	if not glb_path.is_empty() and glb_path != studio_glb_path:
		glb_candidates.append(glb_path)
	if legacy_glb_path != studio_glb_path and legacy_glb_path != glb_path:
		glb_candidates.append(legacy_glb_path)
	for cand_path: String in glb_candidates:
		var packed: PackedScene = _load_cached_glb(cand_path)
		if packed != null:
			if cand_path.begins_with(STUDIO_WEAPONS_DIR):
				var base_dir: String = cand_path.get_base_dir()
				_load_first_existing_texture(
					[
						base_dir.path_join("%s_albedo.png" % clean_id),
						base_dir.path_join("%s_albedo.png" % w_id),
						base_dir.path_join("albedo.png"),
					]
				)
				_load_first_existing_texture(
					[
						base_dir.path_join("%s_normal_gl.png" % clean_id),
						base_dir.path_join("%s_normal_gl.png" % w_id),
						base_dir.path_join("normal_gl.png"),
					]
				)
				_load_first_existing_texture(
					[
						base_dir.path_join("%s_orm.png" % clean_id),
						base_dir.path_join("%s_orm.png" % w_id),
						base_dir.path_join("orm.png"),
					]
				)
			break


static func get_weapon_spec(w_id: String) -> Dictionary:
	if w_id.is_empty():
		return {}
	var catalog: Dictionary = load_catalog()
	var entry: Variant = catalog.get(w_id, null)
	if entry is Dictionary:
		return (entry as Dictionary).duplicate(true)
	return {}


static func get_default_weapon_for_fighter(f_id: String, form_id: String = "", data_weapon_id: String = "") -> String:
	var id_low: String = f_id.to_lower()
	var form_low: String = form_id.to_lower()
	if id_low == "sonny_sawjer":
		return "chainsaw_sawjer"
	if id_low == "sansqlv_awakened":
		return "bone_claws_awakened"
	if id_low == "sansqlv" and (form_low.contains("awakened") or form_low.contains("risvegliato")):
		return "bone_claws_awakened"
	if id_low == "manuelito":
		return "goat_skull_totem"
	if id_low == "aledez":
		return "plasma_pistol"
	if id_low in ["dazz", "nastysean", "sansqlv"]:
		return "brass_knuckles"
	var clean_data_id: String = data_weapon_id.strip_edges().to_lower()
	if not clean_data_id.is_empty():
		if clean_data_id == "bone_blade":
			return "bone_claws_awakened"
		if clean_data_id == "occult_grimoire":
			return "goat_skull_totem"
		var catalog: Dictionary = load_catalog()
		if catalog.has(clean_data_id):
			return clean_data_id
		return clean_data_id
	return ""


func _enter_tree() -> void:
	if not is_in_group("weapons"):
		add_to_group("weapons")


func setup(
	w_id: String,
	owner_actor: Node3D = null,
	arena_bounds_radius: float = 8.6,
	arena_bounds_rect: Vector2 = Vector2.ZERO
) -> void:
	weapon_id = w_id
	owner_fighter = owner_actor
	bounds_radius = maxf(1.5, arena_bounds_radius)
	bounds_rect = arena_bounds_rect
	name = "WeaponActor_%s" % (weapon_id if not weapon_id.is_empty() else "generic")

	var catalog: Dictionary = load_catalog()
	var base_spec: Dictionary = {}
	if catalog.has(weapon_id) and catalog[weapon_id] is Dictionary:
		base_spec = (catalog[weapon_id] as Dictionary).duplicate(true)
	else:
		base_spec = {
			"weapon_id": weapon_id,
			"display_name": weapon_id,
			"grip_socket": "Socket_Hand_R",
			"holster_socket": "Socket_Back",
			"draw_mode": "always_held",
			"vfx_base": [0.0, 0.0, -0.14],
			"vfx_tip": [0.0, 0.0, -0.92],
			"reach_m": 0.92,
			"damage_bonus": 1.0,
			"impact_class": "blade",
			"physics":
			{
				"mass": 2.4,
				"friction": 0.65,
				"bounce": 0.20,
				"collider_size": [0.18, 0.18, 0.95],
			},
			"pbr_palette":
			{
				"primary": "#9AA2AD",
				"secondary": "#282C33",
				"accent": "#5C6573",
				"vfx": "#5CE1FF",
			},
			"fallback_style": "generic",
		}

	var clean_id: String = weapon_id.to_lower()
	var studio_glb_path: String = "%s%s/%s.glb" % [STUDIO_WEAPONS_DIR, clean_id, clean_id]
	var legacy_glb_path: String = "%s%s.glb" % [LEGACY_WEAPONS_DIR, clean_id]
	var glb_path: String = str(base_spec.get("glb_path", ""))
	var sidecar_path: String = str(base_spec.get("weapon_spec_path", base_spec.get("spec_path", "")))
	if sidecar_path.is_empty():
		var studio_sidecar: String = "%s%s/weapon_spec.json" % [STUDIO_WEAPONS_DIR, clean_id]
		if FileAccess.file_exists(studio_sidecar):
			sidecar_path = studio_sidecar
		elif not glb_path.is_empty():
			sidecar_path = glb_path.get_base_dir().path_join("weapon_spec.json")
	if not sidecar_path.is_empty() and FileAccess.file_exists(sidecar_path):
		var sidecar: Dictionary = StudioOverridesLoader.load_json_safe(sidecar_path)
		if not sidecar.is_empty():
			for sk: Variant in sidecar.keys():
				if sk == "physics" and sidecar[sk] is Dictionary and base_spec.get("physics") is Dictionary:
					var merged_phys: Dictionary = (base_spec["physics"] as Dictionary).duplicate(true)
					var incoming_phys: Dictionary = sidecar[sk] as Dictionary
					for pk: Variant in incoming_phys.keys():
						merged_phys[pk] = incoming_phys[pk]
					base_spec["physics"] = merged_phys
				else:
					base_spec[sk] = sidecar[sk]

	_spec = base_spec
	display_name = str(_spec.get("display_name", weapon_id))
	grip_socket = str(_spec.get("grip_socket", "Socket_Hand_R"))
	holster_socket = str(_spec.get("holster_socket", "Socket_Back"))
	draw_mode = str(_spec.get("draw_mode", "always_held"))
	impact_class = str(_spec.get("impact_class", "blade"))
	var raw_reach: Variant = _spec.get("reach_m", _spec.get("reach_meters", 0.92))
	reach_m = _safe_float(raw_reach, 0.92)
	damage_bonus = _safe_float(_spec.get("damage_bonus", 1.0), 1.0)
	active_socket = grip_socket

	var root_hitbox: Variant = _spec.get("hitbox_extents", [0.20, 0.20, 0.95])
	_collider_size = _parse_vec3(root_hitbox, Vector3(0.20, 0.20, 0.95))
	var phys_var: Variant = _spec.get("physics", {})
	if phys_var is Dictionary:
		var phys: Dictionary = phys_var as Dictionary
		var raw_mass: Variant = phys.get("mass", phys.get("mass_kg", 2.5))
		_mass = maxf(0.25, _safe_float(raw_mass, 2.5))
		_friction = clampf(_safe_float(phys.get("friction", 0.65), 0.65), 0.0, 1.0)
		_bounce = clampf(_safe_float(phys.get("bounce", 0.20), 0.20), 0.0, 1.0)
		var raw_col_size: Variant = phys.get("collider_size", phys.get("hitbox_extents", root_hitbox))
		_collider_size = _parse_vec3(raw_col_size, Vector3(0.20, 0.20, 0.95))

	_vfx_base_local = _parse_vec3(_spec.get("vfx_base", [0.0, 0.0, -0.15]), Vector3(0.0, 0.0, -0.15))
	_vfx_tip_local = _parse_vec3(_spec.get("vfx_tip", [0.0, 0.0, -0.95]), Vector3(0.0, 0.0, -0.95))

	var palette: Dictionary = (
		_spec.get("pbr_palette", {}) as Dictionary if _spec.get("pbr_palette", {}) is Dictionary else {}
	)
	var vfx_hex: String = str(palette.get("vfx", _spec.get("vfx_trail_color", "#ff7b1c")))
	_vfx_color = _parse_color(vfx_hex, Color("#ff7b1c"))

	_clear_visual_and_body()
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	using_fallback_mesh = true
	var glb_candidates: Array[String] = [studio_glb_path]
	if not glb_path.is_empty() and glb_path != studio_glb_path:
		glb_candidates.append(glb_path)
	if legacy_glb_path != studio_glb_path and legacy_glb_path != glb_path:
		glb_candidates.append(legacy_glb_path)

	for cand_path: String in glb_candidates:
		var packed: PackedScene = _load_cached_glb(cand_path)
		if packed == null:
			continue
		var inst: Node = packed.instantiate()
		if inst is Node3D:
			var model_node: Node3D = inst as Node3D
			model_node.name = "WeaponModelGLB"
			_visual_root.add_child(model_node)
			if cand_path.begins_with(STUDIO_WEAPONS_DIR):
				_apply_optional_pbr_overrides(model_node, cand_path.get_base_dir())
			using_fallback_mesh = false
			break
		elif inst != null:
			inst.queue_free()

	if using_fallback_mesh:
		var style_id: String = str(_spec.get("fallback_style", "generic"))
		_build_fallback_mesh(_visual_root, style_id, palette)

	_ensure_vfx_markers_and_trail()
	_ensure_pickup_prompt()
	state = State.EQUIPPED
	is_holstered = false
	clamp_count = 0
	last_clamp_reason = ""
	_cached_speed_mps = 0.0
	_cached_pickup_dist = 0.0
	_cached_can_pickup = false
	_cached_prompt_visible = false


func is_equipped() -> bool:
	return state == State.EQUIPPED


func is_dropped() -> bool:
	return state == State.DROPPED


func get_spec() -> Dictionary:
	return _spec.duplicate(true)


func get_dropped_body() -> RigidBody3D:
	if _dropped_body != null and is_instance_valid(_dropped_body):
		return _dropped_body
	return null


func attach_to_socket(socket_node: Node3D, socket_name: String = "Socket_Hand_R") -> void:
	if socket_node == null or not is_instance_valid(socket_node):
		return
	_ensure_visual_attached_to_self()
	_cleanup_dropped_body()
	if get_parent() != socket_node:
		if get_parent() != null:
			get_parent().remove_child(self)
		socket_node.add_child(self)
	transform = Transform3D.IDENTITY
	active_socket = socket_name
	is_holstered = (socket_name == holster_socket and draw_mode == "draw_on_attack")
	state = State.EQUIPPED
	_cached_speed_mps = 0.0
	_cached_pickup_dist = 0.0
	_cached_can_pickup = false
	if _pickup_prompt != null and is_instance_valid(_pickup_prompt):
		_pickup_prompt.visible = false
	_cached_prompt_visible = false
	set_trail_active(false)


func set_holstered(holstered: bool, sockets: Dictionary) -> void:
	if draw_mode != "draw_on_attack" or state != State.EQUIPPED:
		return
	if is_holstered == holstered:
		return
	var target_name: String = holster_socket if holstered else grip_socket
	var sock_var: Variant = sockets.get(target_name, null)
	if sock_var is Node3D and is_instance_valid(sock_var as Node3D):
		attach_to_socket(sock_var as Node3D, target_name)
		is_holstered = holstered


func set_trail_active(active: bool) -> void:
	var should_active := active and state == State.EQUIPPED and not is_holstered
	_trail_active = should_active
	if not should_active:
		_clear_trail_ribbon()
		return
	if _trail_mesh != null and is_instance_valid(_trail_mesh):
		if _trail_samples.is_empty():
			_push_trail_sample()


func _clear_trail_ribbon() -> void:
	_trail_samples.clear()
	if _trail_imm_mesh != null:
		_trail_imm_mesh.clear_surfaces()
	if _trail_mesh != null and is_instance_valid(_trail_mesh):
		_trail_mesh.visible = false


func _push_trail_sample() -> void:
	var seg: Dictionary = get_reach_segment_world()
	if not bool(seg.get("valid", false)):
		return
	var bpos: Vector3 = seg.get("base", Vector3.ZERO)
	var tpos: Vector3 = seg.get("tip", Vector3.ZERO)
	if not _is_finite_vec3(bpos) or not _is_finite_vec3(tpos):
		return
	_trail_samples.append({"base": bpos, "tip": tpos, "age": 0.0})
	while _trail_samples.size() > TRAIL_MAX_SAMPLES:
		_trail_samples.pop_front()


func _process(delta: float) -> void:
	if _trail_mesh == null or not is_instance_valid(_trail_mesh) or _trail_imm_mesh == null:
		return
	if not _trail_active or state != State.EQUIPPED or is_holstered:
		if _trail_mesh.visible or not _trail_samples.is_empty():
			_clear_trail_ribbon()
		return
	for i in range(_trail_samples.size() - 1, -1, -1):
		var s_entry: Dictionary = _trail_samples[i]
		s_entry["age"] = float(s_entry.get("age", 0.0)) + delta
		if float(s_entry["age"]) >= TRAIL_SAMPLE_LIFETIME:
			_trail_samples.remove_at(i)
	var seg: Dictionary = get_reach_segment_world()
	if bool(seg.get("valid", false)):
		var bpos: Vector3 = seg.get("base", Vector3.ZERO)
		var tpos: Vector3 = seg.get("tip", Vector3.ZERO)
		if _is_finite_vec3(bpos) and _is_finite_vec3(tpos):
			var should_append := _trail_samples.is_empty()
			if not should_append:
				var last_s: Dictionary = _trail_samples[_trail_samples.size() - 1]
				var last_tip: Vector3 = last_s.get("tip", tpos)
				var last_base: Vector3 = last_s.get("base", bpos)
				should_append = (
					last_tip.distance_squared_to(tpos) > 0.0004 or last_base.distance_squared_to(bpos) > 0.0004
				)
			if should_append:
				_trail_samples.append({"base": bpos, "tip": tpos, "age": 0.0})
				while _trail_samples.size() > TRAIL_MAX_SAMPLES:
					_trail_samples.pop_front()
	_rebuild_trail_ribbon()


func _rebuild_trail_ribbon() -> void:
	_trail_imm_mesh.clear_surfaces()
	var count := _trail_samples.size()
	if count < 2:
		_trail_mesh.visible = false
		return
	if _trail_mesh.is_inside_tree():
		_trail_mesh.global_transform = Transform3D.IDENTITY
	var max_alpha := 0.35 if GameState.reduce_flash_enabled else 0.82
	var tip_col := _vfx_color.lightened(0.28)
	var base_col := _vfx_color.darkened(0.12)
	_trail_imm_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(count):
		var u := float(i) / float(count - 1)
		var s_entry: Dictionary = _trail_samples[i]
		var age_fade := clampf(1.0 - float(s_entry.get("age", 0.0)) / TRAIL_SAMPLE_LIFETIME, 0.0, 1.0)
		var alpha := u * u * age_fade * max_alpha
		var bpos: Vector3 = s_entry.get("base", Vector3.ZERO)
		var tpos: Vector3 = s_entry.get("tip", Vector3.ZERO)
		_trail_imm_mesh.surface_set_color(Color(base_col.r, base_col.g, base_col.b, alpha * 0.45))
		_trail_imm_mesh.surface_set_uv(Vector2(u, 0.0))
		_trail_imm_mesh.surface_add_vertex(bpos)
		_trail_imm_mesh.surface_set_color(Color(tip_col.r, tip_col.g, tip_col.b, alpha))
		_trail_imm_mesh.surface_set_uv(Vector2(u, 1.0))
		_trail_imm_mesh.surface_add_vertex(tpos)
	_trail_imm_mesh.surface_end()
	_trail_mesh.visible = true


func drop_to_arena(world_parent: Node3D, drop_transform: Transform3D, impulse: Vector3 = Vector3.ZERO) -> RigidBody3D:
	if state == State.DROPPED and _dropped_body != null and is_instance_valid(_dropped_body):
		return _dropped_body
	var target_parent: Node3D = world_parent
	if target_parent == null or not is_instance_valid(target_parent):
		target_parent = get_parent() as Node3D
	if target_parent == null or not is_instance_valid(target_parent):
		return null

	set_trail_active(false)
	_cleanup_dropped_body()

	var safe_tf: Transform3D = drop_transform
	if not _is_finite_vec3(safe_tf.origin):
		safe_tf.origin = Vector3(0.0, SAFE_DROP_Y, 0.0)
	if safe_tf.origin.y < 0.45:
		safe_tf.origin.y = SAFE_DROP_Y
	safe_tf.origin = _clamp_pos_xz(safe_tf.origin)

	var rb: RigidBody3D = RigidBody3D.new()
	rb.name = "DroppedWeaponBody_%s" % (weapon_id if not weapon_id.is_empty() else "generic")
	rb.set_meta("managed_by_weapon_actor", true)
	rb.set_meta("weapon_actor", self)
	rb.collision_layer = CollisionLayers.DESTRUCTIBLES
	rb.collision_mask = CollisionLayers.DEBRIS_MASK
	rb.mass = _mass
	rb.linear_damp = 0.25
	rb.angular_damp = 0.35

	var pmat: PhysicsMaterial = PhysicsMaterial.new()
	pmat.friction = _friction
	pmat.bounce = _bounce
	rb.physics_material_override = pmat

	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "WeaponCollider"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(maxf(0.10, _collider_size.x), maxf(0.10, _collider_size.y), maxf(0.18, _collider_size.z))
	col.shape = box
	rb.add_child(col)

	target_parent.add_child(rb)
	if rb.is_inside_tree():
		rb.global_transform = safe_tf
	else:
		rb.transform = safe_tf

	# Reparenta WeaponActor al world_parent così non segue più l'animazione del fighter
	if get_parent() != target_parent:
		if get_parent() != null:
			get_parent().remove_child(self)
		target_parent.add_child(self)
	if is_inside_tree():
		global_transform = safe_tf
	else:
		transform = safe_tf

	# Reparenta _visual_root sul RigidBody3D così mesh + VFX_Base + VFX_Tip seguono la fisica reale
	if _visual_root != null and is_instance_valid(_visual_root):
		if _visual_root.get_parent() != rb:
			if _visual_root.get_parent() != null:
				_visual_root.get_parent().remove_child(_visual_root)
			rb.add_child(_visual_root)
		_visual_root.transform = Transform3D.IDENTITY

	_dropped_body = rb
	state = State.DROPPED
	is_holstered = false

	var launch_impulse: Vector3 = impulse
	if launch_impulse == Vector3.ZERO:
		launch_impulse = Vector3(randf_range(-2.2, 2.2), 3.6, randf_range(-2.2, 2.2))
	if rb.is_inside_tree():
		rb.apply_central_impulse(launch_impulse)
		rb.apply_torque_impulse(Vector3(randf_range(-1.8, 1.8), randf_range(-1.8, 1.8), randf_range(-1.8, 1.8)))
		_cached_speed_mps = rb.linear_velocity.length()

	if _pickup_prompt != null and is_instance_valid(_pickup_prompt):
		_pickup_prompt.visible = false
		if _pickup_prompt.is_inside_tree():
			_pickup_prompt.global_position = safe_tf.origin + Vector3(0.0, 0.72, 0.0)
	_cached_prompt_visible = false

	dropped.emit(self, safe_tf.origin)
	return rb


func can_be_picked_up_by(actor: Node3D) -> bool:
	if state != State.DROPPED:
		return false
	if actor == null or not is_instance_valid(actor):
		return false
	var wpos: Vector3 = _get_weapon_world_pos()
	var apos: Vector3 = actor.global_position if actor.is_inside_tree() else actor.position
	return wpos.distance_to(apos) <= PICKUP_RADIUS_M


func pickup_by(socket_node: Node3D, socket_name: String = "") -> bool:
	if socket_node == null or not is_instance_valid(socket_node):
		return false
	var target_socket: String = socket_name if not socket_name.is_empty() else grip_socket
	_ensure_visual_attached_to_self()
	_cleanup_dropped_body()
	attach_to_socket(socket_node, target_socket)
	picked_up.emit(self, target_socket)
	return true


func get_reach_segment_world() -> Dictionary:
	var has_markers: bool = (
		_vfx_base != null and is_instance_valid(_vfx_base) and _vfx_tip != null and is_instance_valid(_vfx_tip)
	)
	if not has_markers:
		return {"base": Vector3.ZERO, "tip": Vector3.ZERO, "length": 0.0, "valid": false}
	var bpos: Vector3 = _vfx_base.global_position if _vfx_base.is_inside_tree() else _vfx_base.position
	var tpos: Vector3 = _vfx_tip.global_position if _vfx_tip.is_inside_tree() else _vfx_tip.position
	return {
		"base": bpos,
		"tip": tpos,
		"length": bpos.distance_to(tpos),
		"valid": true,
	}


func play_impact_sfx(world_pos: Vector3) -> void:
	var sfx_id: String = "hit"
	match impact_class:
		"chainsaw_rend":
			sfx_id = "heavy_hit"
		"bone_slash":
			sfx_id = "hit"
		"heavy_blunt":
			sfx_id = "slam"
		_:
			sfx_id = "hit"
	if Engine.is_editor_hint():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	if tree.root.has_node("AudioManager"):
		var am: Node = tree.root.get_node("AudioManager")
		if am.has_method("play_sfx"):
			am.call("play_sfx", sfx_id)
		elif am.has_method("play_sfx_3d"):
			am.call("play_sfx_3d", self, sfx_id, world_pos)


func get_debug_state() -> Dictionary:
	var seg: Dictionary = get_reach_segment_world()
	var wpos: Vector3 = _get_weapon_world_pos()
	return {
		"weapon_id": weapon_id,
		"state": "EQUIPPED" if state == State.EQUIPPED else "DROPPED",
		"active_socket": active_socket,
		"impact_class": impact_class,
		"draw_mode": draw_mode,
		"speed_mps": _cached_speed_mps,
		"pickup_distance_m": _cached_pickup_dist,
		"can_pickup": _cached_can_pickup,
		"clamp_count": clamp_count,
		"last_clamp_reason": last_clamp_reason,
		"world_pos": wpos,
		"vfx_base": seg.get("base", Vector3.ZERO),
		"vfx_tip": seg.get("tip", Vector3.ZERO),
		"reach_m": float(seg.get("length", reach_m)),
		"using_fallback_mesh": using_fallback_mesh,
	}


func _physics_process(_delta: float) -> void:
	if state != State.DROPPED:
		return
	if _dropped_body == null or not is_instance_valid(_dropped_body):
		return

	var pos: Vector3 = _dropped_body.global_position if _dropped_body.is_inside_tree() else _dropped_body.position
	var vel: Vector3 = _dropped_body.linear_velocity
	var clamped_reason: String = ""

	if not _is_finite_vec3(pos) or not _is_finite_vec3(vel):
		pos = Vector3(0.0, SAFE_DROP_Y, 0.0)
		clamped_reason = "nan_inf"
	else:
		if pos.y < KILL_ZONE_Y:
			pos.y = SAFE_DROP_Y
			clamped_reason = "kill_zone_y"
		if bounds_rect != Vector2.ZERO:
			var max_x: float = maxf(0.8, bounds_rect.x - 0.35)
			var max_z: float = maxf(0.8, bounds_rect.y - 0.35)
			if pos.x > max_x or pos.x < -max_x or pos.z > max_z or pos.z < -max_z:
				pos.x = clampf(pos.x, -max_x, max_x)
				pos.z = clampf(pos.z, -max_z, max_z)
				pos.y = SAFE_DROP_Y
				clamped_reason = "arena_rect"
		else:
			var max_r: float = maxf(1.0, bounds_radius - 0.35)
			var d_sq: float = pos.x * pos.x + pos.z * pos.z
			if d_sq > max_r * max_r:
				var inv_d: float = max_r / sqrt(d_sq)
				pos.x *= inv_d
				pos.z *= inv_d
				pos.y = SAFE_DROP_Y
				clamped_reason = "arena_radius"

	if not clamped_reason.is_empty():
		if _dropped_body.is_inside_tree():
			_dropped_body.global_position = pos
		else:
			_dropped_body.position = pos
		_dropped_body.linear_velocity = Vector3.ZERO
		_dropped_body.angular_velocity = Vector3.ZERO
		clamp_count += 1
		last_clamp_reason = clamped_reason
		_cached_speed_mps = 0.0
	else:
		_cached_speed_mps = vel.length()

	if is_inside_tree():
		global_position = pos
	else:
		position = pos

	var dist: float = 999.0
	var can_pick: bool = false
	if owner_fighter != null and is_instance_valid(owner_fighter):
		var opos: Vector3 = owner_fighter.global_position if owner_fighter.is_inside_tree() else owner_fighter.position
		dist = pos.distance_to(opos)
		can_pick = dist <= PICKUP_RADIUS_M
	_cached_pickup_dist = dist
	_cached_can_pickup = can_pick

	if _pickup_prompt != null and is_instance_valid(_pickup_prompt):
		if _pickup_prompt.is_inside_tree():
			_pickup_prompt.global_position = Vector3(pos.x, pos.y + 0.72, pos.z)
		if _cached_prompt_visible != can_pick:
			_cached_prompt_visible = can_pick
			_pickup_prompt.visible = can_pick


func cleanup_dropped_body() -> void:
	_cleanup_dropped_body(false)


func _exit_tree() -> void:
	_cleanup_dropped_body(true)


func _clear_visual_and_body() -> void:
	_cleanup_dropped_body()
	if _visual_root != null and is_instance_valid(_visual_root):
		_visual_root.queue_free()
	_visual_root = null
	_vfx_base = null
	_vfx_tip = null
	_trail_mesh = null
	_trail_imm_mesh = null
	_trail_active = false
	_trail_samples.clear()
	if _pickup_prompt != null and is_instance_valid(_pickup_prompt):
		_pickup_prompt.queue_free()
	_pickup_prompt = null


func _ensure_visual_attached_to_self() -> void:
	if _visual_root != null and is_instance_valid(_visual_root):
		if _visual_root.get_parent() != self:
			if _visual_root.get_parent() != null:
				_visual_root.get_parent().remove_child(_visual_root)
			add_child(_visual_root)
		_visual_root.transform = Transform3D.IDENTITY


func _cleanup_dropped_body(defer_parent_removal: bool = false) -> void:
	if _dropped_body != null and is_instance_valid(_dropped_body):
		var body: RigidBody3D = _dropped_body
		_dropped_body = null
		# Salvaguarda: non distruggere _visual_root se era ancora figlio di body
		if _visual_root != null and is_instance_valid(_visual_root) and _visual_root.get_parent() == body:
			if not is_queued_for_deletion():
				body.remove_child(_visual_root)
				add_child(_visual_root)
				_visual_root.transform = Transform3D.IDENTITY
			else:
				_visual_root = null
		var body_parent: Node = body.get_parent()
		if body_parent != null and not defer_parent_removal:
			body_parent.remove_child(body)
		if not body.is_queued_for_deletion():
			body.queue_free()
	else:
		_dropped_body = null


func _get_weapon_world_pos() -> Vector3:
	if state == State.DROPPED and _dropped_body != null and is_instance_valid(_dropped_body):
		return _dropped_body.global_position if _dropped_body.is_inside_tree() else _dropped_body.position
	return global_position if is_inside_tree() else position


func _clamp_pos_xz(pos: Vector3) -> Vector3:
	var out: Vector3 = pos
	if bounds_rect != Vector2.ZERO:
		var max_x: float = maxf(0.8, bounds_rect.x - 0.35)
		var max_z: float = maxf(0.8, bounds_rect.y - 0.35)
		out.x = clampf(out.x, -max_x, max_x)
		out.z = clampf(out.z, -max_z, max_z)
	else:
		var max_r: float = maxf(1.0, bounds_radius - 0.35)
		var d_sq: float = out.x * out.x + out.z * out.z
		if d_sq > max_r * max_r:
			var inv_d: float = max_r / sqrt(d_sq)
			out.x *= inv_d
			out.z *= inv_d
	return out


static func _local_pos_in_root(node: Node3D, root: Node3D) -> Vector3:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf.origin


func _ensure_vfx_markers_and_trail() -> void:
	if _visual_root == null:
		return
	var existing_base: Node = _visual_root.find_child("VFX_Base", true, false)
	if existing_base is Node3D:
		_vfx_base = existing_base as Node3D
	else:
		var base_marker: Marker3D = Marker3D.new()
		base_marker.name = "VFX_Base"
		base_marker.position = _vfx_base_local
		_visual_root.add_child(base_marker)
		_vfx_base = base_marker

	var existing_tip: Node = _visual_root.find_child("VFX_Tip", true, false)
	if existing_tip is Node3D:
		_vfx_tip = existing_tip as Node3D
	else:
		var tip_marker: Marker3D = Marker3D.new()
		tip_marker.name = "VFX_Tip"
		tip_marker.position = _vfx_tip_local
		_visual_root.add_child(tip_marker)
		_vfx_tip = tip_marker

	_trail_mesh = MeshInstance3D.new()
	_trail_mesh.name = "WeaponTrailRibbon"
	_trail_mesh.top_level = true
	_trail_imm_mesh = ImmediateMesh.new()
	_trail_mesh.mesh = _trail_imm_mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mesh.material_override = mat
	_trail_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_mesh.visible = false
	_trail_samples.clear()
	_trail_active = false
	_visual_root.add_child(_trail_mesh)


func _ensure_pickup_prompt() -> void:
	_pickup_prompt = Label3D.new()
	_pickup_prompt.name = "PickupPrompt"
	_pickup_prompt.text = "[E] RACCOGLI"
	_pickup_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_pickup_prompt.font_size = 36
	_pickup_prompt.outline_size = 8
	_pickup_prompt.modulate = Color("#ffe066")
	_pickup_prompt.no_depth_test = true
	_pickup_prompt.visible = false
	add_child(_pickup_prompt)


func _apply_optional_pbr_overrides(model_node: Node3D, base_dir: String) -> void:
	var clean_id: String = weapon_id.to_lower()
	var albedo_tex: Texture2D = _load_first_existing_texture(
		[
			base_dir.path_join("%s_albedo.png" % clean_id),
			base_dir.path_join("%s_albedo.png" % weapon_id),
			base_dir.path_join("albedo.png"),
		]
	)
	var normal_tex: Texture2D = _load_first_existing_texture(
		[
			base_dir.path_join("%s_normal_gl.png" % clean_id),
			base_dir.path_join("%s_normal_gl.png" % weapon_id),
			base_dir.path_join("normal_gl.png"),
		]
	)
	var orm_tex: Texture2D = _load_first_existing_texture(
		[
			base_dir.path_join("%s_orm.png" % clean_id),
			base_dir.path_join("%s_orm.png" % weapon_id),
			base_dir.path_join("orm.png"),
		]
	)
	var outline_on: bool = GameState != null and GameState.outline_enabled
	PbrMaterialFactory.apply_studio_glb_pbr_overrides(
		model_node,
		albedo_tex,
		normal_tex,
		orm_tex,
		-1,
		Color("#d8e8ff"),
		0.34,
		true,
		CharacterModelBuilder.get_outline_material() if outline_on else null,
		outline_on
	)


static func _load_first_existing_texture(paths: Array[String]) -> Texture2D:
	for p: String in paths:
		var tex: Texture2D = _load_cached_texture(p)
		if tex != null:
			return tex
	return null


func _make_ps2_mat(
	col: Color, rough: float, metal: float, emissive_col: Color = Color.BLACK, emission_energy: float = 0.0
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emissive_col
		mat.emission_energy_multiplier = emission_energy
	return mat


func _add_box_part(
	parent: Node3D, part_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = part_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_fallback_mesh(parent: Node3D, style_id: String, palette: Dictionary) -> void:
	var c_prim: Color = _parse_color(str(palette.get("primary", "#ff6a00")), Color("#ff6a00"))
	var c_sec: Color = _parse_color(str(palette.get("secondary", "#2a2d34")), Color("#2a2d34"))
	var c_acc: Color = _parse_color(str(palette.get("accent", "#c8cdd4")), Color("#c8cdd4"))
	var c_vfx: Color = _parse_color(str(palette.get("vfx", "#ff3b1f")), Color("#ff3b1f"))

	var mat_prim: StandardMaterial3D = _make_ps2_mat(c_prim, 0.52, 0.18)
	var mat_sec: StandardMaterial3D = _make_ps2_mat(c_sec, 0.72, 0.25)
	var mat_acc: StandardMaterial3D = _make_ps2_mat(c_acc, 0.36, 0.82)
	var mat_vfx: StandardMaterial3D = _make_ps2_mat(c_vfx, 0.25, 0.0, c_vfx, 1.8)

	match style_id:
		"chainsaw":
			_add_box_part(parent, "GripRear", Vector3(0.08, 0.11, 0.18), Vector3(0.0, 0.0, 0.02), mat_sec)
			_add_box_part(parent, "EngineBody", Vector3(0.20, 0.22, 0.34), Vector3(0.0, 0.04, -0.22), mat_prim)
			_add_box_part(parent, "TopHandle", Vector3(0.22, 0.04, 0.06), Vector3(0.0, 0.17, -0.20), mat_sec)
			_add_box_part(parent, "SideVent", Vector3(0.22, 0.10, 0.14), Vector3(0.0, 0.04, -0.26), mat_sec)
			_add_box_part(parent, "GuideBar", Vector3(0.035, 0.13, 0.78), Vector3(0.0, 0.04, -0.74), mat_acc)
			for i: int in range(6):
				var z_t: float = -0.44 - float(i) * 0.115
				_add_box_part(
					parent, "ToothTop_%d" % i, Vector3(0.045, 0.032, 0.055), Vector3(0.0, 0.115, z_t), mat_vfx
				)
				_add_box_part(
					parent, "ToothBot_%d" % i, Vector3(0.045, 0.032, 0.055), Vector3(0.0, -0.035, z_t), mat_acc
				)
		"bone_claws":
			_add_box_part(parent, "KnuckleBracer", Vector3(0.14, 0.08, 0.16), Vector3(0.0, 0.0, -0.02), mat_sec)
			_add_box_part(parent, "StrapBand", Vector3(0.15, 0.09, 0.04), Vector3(0.0, 0.0, -0.08), mat_acc)
			var offsets_x: Array[float] = [-0.055, 0.0, 0.055]
			var lengths_z: Array[float] = [0.54, 0.64, 0.52]
			for i: int in range(3):
				var l: float = lengths_z[i]
				_add_box_part(
					parent,
					"ClawBase_%d" % i,
					Vector3(0.032, 0.045, l * 0.65),
					Vector3(offsets_x[i], 0.02, -0.08 - l * 0.30),
					mat_prim
				)
				_add_box_part(
					parent,
					"ClawTip_%d" % i,
					Vector3(0.020, 0.028, l * 0.42),
					Vector3(offsets_x[i], 0.005, -0.08 - l * 0.78),
					mat_vfx,
					Vector3(-12.0, 0.0, 0.0)
				)
		"goat_totem":
			_add_box_part(parent, "StaffGrip", Vector3(0.065, 0.065, 0.36), Vector3(0.0, 0.0, -0.04), mat_sec)
			_add_box_part(parent, "ShaftMain", Vector3(0.055, 0.055, 0.96), Vector3(0.0, 0.0, -0.62), mat_sec)
			_add_box_part(parent, "CobaltWrap", Vector3(0.082, 0.082, 0.16), Vector3(0.0, 0.0, -0.88), mat_acc)
			_add_box_part(parent, "GoatSkull", Vector3(0.20, 0.19, 0.24), Vector3(0.0, 0.02, -1.16), mat_prim)
			_add_box_part(
				parent,
				"GoatSnout",
				Vector3(0.11, 0.09, 0.16),
				Vector3(0.0, -0.04, -1.29),
				mat_prim,
				Vector3(14.0, 0.0, 0.0)
			)
			_add_box_part(
				parent,
				"HornL",
				Vector3(0.05, 0.05, 0.26),
				Vector3(-0.12, 0.14, -1.06),
				mat_prim,
				Vector3(32.0, -28.0, 0.0)
			)
			_add_box_part(
				parent,
				"HornR",
				Vector3(0.05, 0.05, 0.26),
				Vector3(0.12, 0.14, -1.06),
				mat_prim,
				Vector3(32.0, 28.0, 0.0)
			)
			_add_box_part(parent, "EyeL", Vector3(0.036, 0.028, 0.03), Vector3(-0.06, 0.04, -1.27), mat_vfx)
			_add_box_part(parent, "EyeR", Vector3(0.036, 0.028, 0.03), Vector3(0.06, 0.04, -1.27), mat_vfx)
		_:
			_add_box_part(parent, "Hilt", Vector3(0.05, 0.05, 0.22), Vector3(0.0, 0.0, 0.0), mat_sec)
			_add_box_part(parent, "Guard", Vector3(0.18, 0.05, 0.05), Vector3(0.0, 0.0, -0.13), mat_acc)
			_add_box_part(parent, "Blade", Vector3(0.035, 0.08, 0.78), Vector3(0.0, 0.0, -0.54), mat_prim)


static func _safe_float(v: Variant, fallback: float) -> float:
	if v is float:
		var f: float = v as float
		if not is_nan(f) and not is_inf(f):
			return f
	elif v is int:
		return float(v as int)
	return fallback


static func _parse_vec3(v: Variant, fallback: Vector3) -> Vector3:
	if v is Vector3:
		var vv: Vector3 = v as Vector3
		return vv if _is_finite_vec3(vv) else fallback
	if v is Array:
		var arr: Array = v as Array
		if arr.size() >= 3:
			var out: Vector3 = Vector3(
				_safe_float(arr[0], fallback.x), _safe_float(arr[1], fallback.y), _safe_float(arr[2], fallback.z)
			)
			return out if _is_finite_vec3(out) else fallback
	return fallback


static func _parse_color(hex_str: String, fallback: Color) -> Color:
	if hex_str.is_empty():
		return fallback
	if Color.html_is_valid(hex_str):
		return Color.html(hex_str)
	return fallback


static func _is_finite_vec3(v: Vector3) -> bool:
	return not (is_nan(v.x) or is_inf(v.x) or is_nan(v.y) or is_inf(v.y) or is_nan(v.z) or is_inf(v.z))
