extends Node3D

## Prologo Story Mode — FILE #00: WINTER PROTOCOL (v0.6 unificata).
## Combina ventilatore rotante, neon tremolante, rottura cassa in 10 schegge fisiche,
## 8 InteractivePhysicsProp nei settori 1-3 e Mokujin-X orientato verso -X con tutti
## i prop GLB texturizzati v5.1.4, prompt adattivi InputPromptManager e proiettili multipli.

const TITLE_SCENE_PATH := "res://scenes/title/title_screen.tscn"
const STRAGER_TAPE_POS := Vector3(7.2, 0.16, -53.0)
const STRAGER_SHRINE_POS := Vector3(0.0, 0.16, -54.0)

const MOKUJIN_STAGE_ATTACK_CHAIN: int = 0
const MOKUJIN_STAGE_GUARD: int = 1
const MOKUJIN_STAGE_GUARD_BREAK: int = 2
const MOKUJIN_STAGE_SUBSTITUTION: int = 3
const MOKUJIN_STAGE_DONE: int = 4
const MOKUJIN_CHAIN_TARGET: int = 3
const MOKUJIN_TELEGRAPH_COOLDOWN_SEC: float = 1.15
const MOKUJIN_TELEGRAPH_WINDUP_SEC: float = 1.15
const MOKUJIN_TELEGRAPH_STRIKE_SEC: float = 0.45
const MOKUJIN_ENGAGE_RADIUS_SQ: float = 42.25  # 6.5m^2

var _env: Environment
var _player: PlayerController
var _hud: GameHud

var _relays_done: Dictionary = {"platform": false, "plasma": false, "occult": false}
var _crate_node: Node3D
var _crate_intact: bool = true
var _airlock_door: Node3D
var _airlock_open: bool = false
var _occult_runes: Array[Node3D] = []
var _relay_lamps: Dictionary = {}
var _relay_labels: Dictionary = {}
var _relay_rings: Dictionary = {}
var _interactables: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _ring_vfx: Array[Dictionary] = []
var _vfx_pool: VfxPool = null

var _mokujin_rig: Node3D
var _mokujin_pos := Vector3(20.5, 0.0, -19.0)
var _mokujin_hit_timer: float = 0.0
var _mokujin_drill_stage: int = MOKUJIN_STAGE_ATTACK_CHAIN
var _mokujin_drill_skipped: bool = false
var _mokujin_drill_entered: bool = false
var _mokujin_chain_hits: int = 0
var _mokujin_telegraph_phase: int = 0
var _mokujin_telegraph_timer: float = MOKUJIN_TELEGRAPH_COOLDOWN_SEC
var _mokujin_sub_pressed_in_window: bool = false
var _mokujin_telegraph_ring: MeshInstance3D = null
var _mokujin_warn_mat: Material = null
var _mokujin_guard_mat: Material = null
var _mokujin_stage_label: Label3D = null
var _combo_count: int = 0
var _combo_decay: float = 0.0
var _plasma_target: Node3D
var _plasma_target_label: Label3D
var _plasma_target_ring: MeshInstance3D
var _karma_triggered: bool = false
var _active_interactable: Dictionary = {}
var _time_acc: float = 0.0
var _ceiling_fan: Node3D
var _flicker_light: OmniLight3D
var _interact_timer: float = 0.0
var _last_prompt_sent: String = ""
var _strager_events: Dictionary = {}
var _strager_radio_lamp: MeshInstance3D
var _strager_radio_label: Label3D
var _strager_radio_ring: MeshInstance3D
var _strager_runes: Array[Node3D] = []
var _strager_shrine_on: bool = false
var _exterior_snow_fx: GPUParticles3D
var _strager_flicker_lights: Array[Dictionary] = []
var _strager_tape_lamp: MeshInstance3D
var _strager_tape_label: Label3D
var _strager_tape_ring: MeshInstance3D
var _strager_shrine_light: OmniLight3D
var _ambient_timer: float = 0.0
var _ambient_weights_cur: Dictionary = {"strager_wind": 0.0, "strager_tape": 0.0, "strager_shrine": 0.0}
var _strager_jukebox_manual: bool = false
var _phys_props_cache: Array = []
var _phys_props_refresh: float = 0.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if has_node("/root/GameState"):
		if GameState.settings_changed.is_connected(_on_settings_changed):
			GameState.settings_changed.disconnect(_on_settings_changed)
		if GameState.locale_changed.is_connected(_on_locale_changed):
			GameState.locale_changed.disconnect(_on_locale_changed)
	if is_instance_valid(AudioManager):
		AudioManager.stop_all_ambient()
		AudioManager.set_music_duck(0.0)


func _configure_omni_perf(l: OmniLight3D, fade_begin: float = 24.0, fade_len: float = 8.0) -> void:
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = fade_begin
	l.distance_fade_length = fade_len


func _spawn_physics_prop(parent: Node3D, kind: String, pos: Vector3, scale_val: float = 1.0) -> InteractivePhysicsProp:
	var prop := InteractivePhysicsProp.new()
	prop.setup(kind, pos, scale_val)
	parent.add_child(prop)
	return prop


func _ready() -> void:
	SteamManager.set_rich_presence("Story Mode — FILE #00: Bunker Slug")
	GameState.unlock_trophy("first_step")
	GameState.settings_changed.connect(_on_settings_changed)
	if not GameState.locale_changed.is_connected(_on_locale_changed):
		GameState.locale_changed.connect(_on_locale_changed)
	AudioManager.play_music("slug_lofi")
	_vfx_pool = VfxPool.new()
	_vfx_pool.name = "VfxPool"
	add_child(_vfx_pool)
	_vfx_pool.initialize_pools()
	_vfx_pool.prewarm_shaders()

	_build_environment()
	_build_sector_1_studio()
	_build_sector_2_generators()
	_build_sector_3_blue_grid()
	_build_sector_4_exterior()
	_spawn_player_and_hud()

	_refresh_objectives()
	_hud.start_dialogue(GameDatabase.INTRO_DIALOGUE)


func _on_settings_changed() -> void:
	CharacterModelBuilder.apply_environment_settings(_env)
	CharacterModelBuilder.apply_outline_setting(self, GameState.outline_enabled)


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_mokujin_stage_label()
	_sync_mokujin_interactable_prompt()


func _build_environment() -> void:
	_env = CharacterModelBuilder.create_modern_environment(
		Color("#05090b"), Color("#162320"), 0.52, Color("#10241c"), 0.018
	)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)


func _add_solid_box(
	parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = rot_deg
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	parent.add_child(body)
	return body


func _add_prop_collider(
	parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees = rot_deg
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	parent.add_child(body)
	return body


func _add_mesh(
	parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_dossier_pickup(parent: Node3D, dossier_id: String, pos: Vector3) -> void:
	var d := GameDatabase.get_dossier(dossier_id)
	var marker := Node3D.new()
	marker.name = "Dossier_" + dossier_id
	marker.position = pos
	parent.add_child(marker)

	var folder := CharacterModelBuilder.instantiate_prop("dossier_folder", Vector3.ONE * 1.1)
	folder.position = Vector3(0, 0.65, 0)
	folder.rotation_degrees = Vector3(12, 24, 0)
	marker.add_child(folder)

	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.0, 0)
	light.light_color = Color("#39ff6d")
	light.light_energy = 1.6
	light.omni_range = 4.2
	_configure_omni_perf(light, 16.0, 6.0)
	marker.add_child(light)

	(
		_interactables
		. append(
			{
				"id": "dossier_" + dossier_id,
				"pos": pos,
				"radius": 2.4,
				"prompt": "{INTERACT} Leggi %s — %s" % [d["code"], d["title"]],
				"type": "dossier",
				"dossier_id": dossier_id,
				"node": marker,
			}
		)
	)


func _make_world_state_label(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	text: String,
	color: Color,
	max_range: float = 18.0,
	font_sz: int = 30
) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = node_name
	lbl.text = text
	lbl.position = pos
	lbl.modulate = color
	lbl.font_size = font_sz
	lbl.outline_size = 10
	lbl.outline_modulate = Color("#050a06")
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.visibility_range_end = max_range
	lbl.visibility_range_end_margin = 3.0
	parent.add_child(lbl)
	return lbl


func _add_relay_indicator(parent: Node3D, key: String, pos: Vector3) -> void:
	var mat := CharacterModelBuilder.make_pbr_mat(Color("#ff3044"), 0.2, 0.3, false, Color("#ff3044"), 2.6)
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	var lamp := _add_mesh(parent, sm, mat, pos)
	lamp.name = "RelayLamp_" + key
	_relay_lamps[key] = lamp
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.28
	ring_mesh.outer_radius = 0.36
	var ring_mat := CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.16, 0.2, false, Color("#39ff6d"), 3.2)
	var ring := _add_mesh(parent, ring_mesh, ring_mat, pos)
	ring.name = "RelayRing_" + key
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	_relay_rings[key] = ring
	_relay_labels[key] = _make_world_state_label(
		parent, "RelayLabel_" + key, pos + Vector3(0.0, 0.52, 0.0), "○ RELAY: OFF", Color("#ffd6dc"), 18.0, 30
	)


func _mark_relay_done(key: String) -> void:
	if _relays_done.get(key, false):
		return
	_relays_done[key] = true
	AudioManager.play_sfx("relay_on")
	var lamp: MeshInstance3D = _relay_lamps.get(key)
	if lamp:
		lamp.material_override = CharacterModelBuilder.make_pbr_mat(
			Color("#39ff6d"), 0.2, 0.3, false, Color("#39ff6d"), 3.4
		)
		lamp.scale = Vector3.ONE * 1.25
	var ring: MeshInstance3D = _relay_rings.get(key)
	if ring and is_instance_valid(ring):
		ring.visible = true
	var lbl: Label3D = _relay_labels.get(key)
	if lbl and is_instance_valid(lbl):
		lbl.text = "✓ RELAY: ON"
		lbl.modulate = Color("#d8ffbf")
	var count := _count_relays()
	_hud.show_toast("RELAY ATTIVO! (%d/3)" % count)
	_refresh_objectives()
	if count >= 3 and not _airlock_open:
		_open_airlock()


func _mark_plasma_target_hit() -> void:
	_mark_relay_done("plasma")
	if _plasma_target and is_instance_valid(_plasma_target):
		_plasma_target.material_override = CharacterModelBuilder.make_pbr_mat(
			Color("#39ff6d"), 0.14, 0.2, false, Color("#39ff6d"), 3.6
		)
		_plasma_target.position.y = 4.3
		_plasma_target.scale = Vector3.ONE * 0.88
	if _plasma_target_ring and is_instance_valid(_plasma_target_ring):
		_plasma_target_ring.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		_plasma_target_ring.material_override = CharacterModelBuilder.make_pbr_mat(
			Color("#39ff6d"), 0.14, 0.2, false, Color("#39ff6d"), 3.4
		)
	if _plasma_target_label and is_instance_valid(_plasma_target_label):
		_plasma_target_label.text = "✓ BERSAGLIO PLASMA [COLPITO]"
		_plasma_target_label.modulate = Color("#d8ffbf")


func _count_relays() -> int:
	var c := 0
	for v in _relays_done.values():
		if v:
			c += 1
	return c


func _open_airlock() -> void:
	_airlock_open = true
	GameState.unlock_trophy("all_relays")
	if _airlock_door and is_instance_valid(_airlock_door):
		var tw := create_tween()
		tw.tween_property(_airlock_door, "position:y", 6.2, 1.4).set_trans(Tween.TRANS_SINE)
	_hud.start_dialogue(GameDatabase.RELAY_COMPLETE_LINE)


func _build_sector_1_studio() -> void:
	var sec := Node3D.new()
	sec.name = "Sector1_Studio"
	add_child(sec)

	var concrete := CharacterModelBuilder.make_pbr_mat(
		Color("#1e2724"), 0.56, 0.08, false, Color.BLACK, 0.0, false, true
	)
	var floor_mat := CharacterModelBuilder.make_pbr_mat(
		Color("#141c1a"), 0.34, 0.12, false, Color.BLACK, 0.0, false, true
	)
	var steel := CharacterModelBuilder.make_pbr_mat(Color("#35413e"), 0.32, 0.86, true)

	_add_solid_box(sec, "Floor", Vector3(14.0, 0.4, 15.0), Vector3(0, -0.2, -0.5), floor_mat)
	_add_solid_box(sec, "WallSouth", Vector3(14.0, 5.2, 0.5), Vector3(0, 2.6, 6.8), concrete)
	_add_solid_box(sec, "WallWest", Vector3(0.5, 5.2, 15.0), Vector3(-6.8, 2.6, -0.5), concrete)
	_add_solid_box(sec, "WallEast", Vector3(0.5, 5.2, 15.0), Vector3(6.8, 2.6, -0.5), concrete)
	_add_solid_box(sec, "WallNorthL", Vector3(5.3, 5.2, 0.5), Vector3(-4.35, 2.6, -7.8), concrete)
	_add_solid_box(sec, "WallNorthR", Vector3(5.3, 5.2, 0.5), Vector3(4.35, 2.6, -7.8), concrete)

	var neon_mat := CharacterModelBuilder.make_pbr_mat(Color("#7bffaa"), 0.1, 0.0, false, Color("#39ff6d"), 3.2)
	for bz in [3.2, -1.2, -5.2]:
		_add_solid_box(sec, "CeilingBeam_%s" % str(bz), Vector3(13.6, 0.45, 0.55), Vector3(0, 4.9, bz), steel)
		var strip := _add_mesh(sec, BoxMesh.new(), neon_mat, Vector3(0, 4.62, bz))
		strip.scale = Vector3(4.6, 0.08, 0.14)
	for py in [3.2, 3.6]:
		var pipe := CylinderMesh.new()
		pipe.top_radius = 0.09
		pipe.bottom_radius = 0.09
		pipe.height = 14.2
		_add_mesh(sec, pipe, steel, Vector3(6.45, py, -0.5), Vector3(90, 0, 0))

	for i in range(3):
		var lk := CharacterModelBuilder.instantiate_prop("bunker_locker", Vector3.ONE)
		lk.name = "Locker_%d" % i
		lk.position = Vector3(-5.8, 0.0, 1.2 - i * 1.1)
		lk.rotation_degrees = Vector3(0, 90, 0)
		sec.add_child(lk)
		_add_prop_collider(lk, "Locker_%d_Col" % i, Vector3(0.9, 2.0, 0.65), Vector3(0.0, 1.0, 0.0))

	var ladder_mat := CharacterModelBuilder.make_pbr_mat(Color("#525e58"), 0.38, 0.85, false)
	for sx in [-0.35, 0.35]:
		_add_mesh(sec, BoxMesh.new(), ladder_mat, Vector3(-5.6 + sx, 2.5, 4.6)).scale = Vector3(0.08, 4.8, 0.08)
	for i in range(8):
		_add_mesh(sec, BoxMesh.new(), ladder_mat, Vector3(-5.6, 0.5 + i * 0.56, 4.6)).scale = Vector3(0.75, 0.07, 0.07)

	var skull_mat := CharacterModelBuilder.make_pbr_mat(Color("#d9ebe0"), 0.35, 0.0, true, Color("#39ff6d"), 0.8)
	var flame_mat := CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.1, 0.0, false, Color("#39ff6d"), 3.6)
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.68
	_add_mesh(sec, sm, skull_mat, Vector3(5.3, 1.65, 2.4))
	var fm := CylinderMesh.new()
	fm.top_radius = 0.02
	fm.bottom_radius = 0.26
	fm.height = 0.72
	_add_mesh(sec, fm, flame_mat, Vector3(5.3, 2.25, 2.4))

	var desk := CharacterModelBuilder.instantiate_prop("bunker_console", Vector3.ONE)
	desk.name = "MonitorDesk"
	desk.position = Vector3(5.2, 0.0, -1.2)
	desk.rotation_degrees = Vector3(0, -90, 0)
	sec.add_child(desk)
	_add_prop_collider(desk, "MonitorDesk_Col", Vector3(1.6, 1.5, 0.9), Vector3(0.0, 0.75, 0.0))

	var juke := CharacterModelBuilder.instantiate_prop("bunker_jukebox", Vector3.ONE)
	juke.name = "Jukebox"
	juke.position = Vector3(-4.4, 0.0, -3.5)
	juke.rotation_degrees = Vector3(0, 35, 0)
	sec.add_child(juke)
	_add_prop_collider(juke, "Jukebox_Col", Vector3(1.0, 1.9, 0.85), Vector3(0.0, 0.95, 0.0))
	(
		_interactables
		. append(
			{
				"id": "jukebox",
				"pos": Vector3(-4.4, 0.0, -3.5),
				"radius": 2.6,
				"prompt": "{INTERACT} Cambia Traccia — Jukebox Slaughterhouse Records",
				"type": "jukebox",
			}
		)
	)

	_add_dossier_pickup(sec, "slug_bunker_protocol", Vector3(3.4, 0.0, -1.2))

	_ceiling_fan = Node3D.new()
	_ceiling_fan.name = "CeilingFan"
	_ceiling_fan.position = Vector3(0.0, 4.45, -1.0)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.22
	hub.bottom_radius = 0.22
	hub.height = 0.35
	_add_mesh(_ceiling_fan, hub, steel, Vector3.ZERO)
	for bi in range(4):
		var blade := _add_mesh(_ceiling_fan, BoxMesh.new(), steel, Vector3.ZERO)
		blade.scale = Vector3(2.4, 0.04, 0.24)
		blade.rotation_degrees = Vector3(0.0, float(bi) * 90.0, 0.0)
		blade.position = Vector3(
			cos(deg_to_rad(float(bi) * 90.0)) * 1.15, -0.05, sin(deg_to_rad(float(bi) * 90.0)) * 1.15
		)
	sec.add_child(_ceiling_fan)

	var crate_body := StaticBody3D.new()
	crate_body.name = "BlockedCrate"
	crate_body.position = Vector3(0.0, 1.1, -7.2)
	var crate_cs := CollisionShape3D.new()
	var crate_bs := BoxShape3D.new()
	crate_bs.size = Vector3(3.0, 2.2, 1.4)
	crate_cs.shape = crate_bs
	crate_body.add_child(crate_cs)
	for cx in [-0.95, 0.0, 0.95]:
		var wc := CharacterModelBuilder.instantiate_prop("wood_crate", Vector3(1.05, 2.1, 1.35))
		wc.position = Vector3(cx, -1.05, 0.0)
		crate_body.add_child(wc)
	sec.add_child(crate_body)
	_crate_node = crate_body

	_spawn_physics_prop(sec, "crate", Vector3(-3.9, 0.04, 2.8))
	_spawn_physics_prop(sec, "crate", Vector3(-3.9, 0.04, 1.3))
	_spawn_physics_prop(sec, "explosive_barrel", Vector3(4.2, 0.04, 3.8))

	(
		_interactables
		. append(
			{
				"id": "crate_hint",
				"pos": Vector3(0.0, 0.0, -6.2),
				"radius": 2.8,
				"prompt": "[2] SansQlv + {LIGHT}/{HEAVY} Sfondamento Pesante per abbattere la cassa",
				"type": "hint",
			}
		)
	)

	_flicker_light = OmniLight3D.new()
	_flicker_light.position = Vector3(0.0, 4.4, -0.5)
	_flicker_light.light_color = Color("#b8ffd0")
	_flicker_light.light_energy = 4.2
	_flicker_light.omni_range = 15.0
	_configure_omni_perf(_flicker_light, 22.0, 8.0)
	sec.add_child(_flicker_light)

	var warm_fill := OmniLight3D.new()
	warm_fill.position = Vector3(-4.0, 2.6, -3.2)
	warm_fill.light_color = Color("#ff8e3c")
	warm_fill.light_energy = 2.4
	warm_fill.omni_range = 8.0
	_configure_omni_perf(warm_fill, 18.0, 6.0)
	sec.add_child(warm_fill)


func _build_sector_2_generators() -> void:
	var sec := Node3D.new()
	sec.name = "Sector2_Generators"
	add_child(sec)

	var concrete := CharacterModelBuilder.make_pbr_mat(
		Color("#1b2226"), 0.60, 0.12, false, Color.BLACK, 0.0, false, true
	)
	var floor_mat := CharacterModelBuilder.make_pbr_mat(
		Color("#12171b"), 0.30, 0.20, false, Color.BLACK, 0.0, false, true
	)
	var plat_mat := CharacterModelBuilder.make_pbr_mat(Color("#2a4a3f"), 0.36, 0.72, true, Color("#39ff6d"), 0.35)

	_add_solid_box(sec, "Floor", Vector3(22.0, 0.4, 18.0), Vector3(0, -0.2, -17.0), floor_mat)
	_add_solid_box(sec, "WallWest", Vector3(0.5, 6.0, 18.0), Vector3(-11.0, 3.0, -17.0), concrete)
	_add_solid_box(sec, "WallEastS", Vector3(0.5, 6.0, 8.0), Vector3(11.0, 3.0, -12.0), concrete)
	_add_solid_box(sec, "WallEastN", Vector3(0.5, 6.0, 4.0), Vector3(11.0, 3.0, -24.0), concrete)
	_add_solid_box(sec, "WallNorthL", Vector3(9.0, 6.0, 0.5), Vector3(-6.5, 3.0, -26.0), concrete)
	_add_solid_box(sec, "WallNorthR", Vector3(9.0, 6.0, 0.5), Vector3(6.5, 3.0, -26.0), concrete)

	var airlock_mat := CharacterModelBuilder.make_pbr_mat(Color("#2d393f"), 0.28, 0.88, true, Color("#ffaa33"), 0.45)
	_airlock_door = _add_solid_box(sec, "AirlockDoor", Vector3(4.0, 4.4, 0.55), Vector3(0.0, 2.2, -26.0), airlock_mat)

	var curtain_mat := CharacterModelBuilder.make_pbr_mat(
		Color("#6b0714"), 0.72, 0.0, false, Color("#40030a"), 0.4, true
	)
	var red_door_mat := CharacterModelBuilder.make_pbr_mat(Color("#2a0408"), 0.26, 0.35, true, Color("#ff1e3d"), 1.6)
	_add_mesh(sec, BoxMesh.new(), curtain_mat, Vector3(-10.4, 2.5, -17.0)).scale = Vector3(0.25, 5.0, 5.6)
	_add_solid_box(sec, "StanzaChiusaDoor", Vector3(0.45, 3.2, 1.9), Vector3(-10.1, 1.6, -17.0), red_door_mat)
	for i in range(6):
		var cmat := CharacterModelBuilder.make_pbr_mat(
			Color("#eaeaea") if i % 2 == 0 else Color("#120608"), 0.18, 0.1, false
		)
		var stripe := _add_mesh(sec, BoxMesh.new(), cmat, Vector3(-8.8, 0.02, -19.2 + i * 0.85))
		stripe.scale = Vector3(2.8, 0.03, 0.42)
	var red_light := OmniLight3D.new()
	red_light.position = Vector3(-8.2, 3.2, -17.0)
	red_light.light_color = Color("#ff1f3d")
	red_light.light_energy = 4.6
	red_light.omni_range = 9.0
	_configure_omni_perf(red_light, 22.0, 8.0)
	sec.add_child(red_light)
	(
		_interactables
		. append(
			{
				"id": "stanza_chiusa",
				"pos": Vector3(-8.5, 0.0, -17.0),
				"radius": 2.6,
				"prompt": "{INTERACT} Ispeziona porta [Stanza Chiusa]",
				"type": "stanza_chiusa",
			}
		)
	)

	_add_solid_box(sec, "Plat1", Vector3(2.8, 0.4, 2.8), Vector3(4.8, 1.3, -11.5), plat_mat)
	_add_solid_box(sec, "Plat2", Vector3(2.8, 0.4, 2.8), Vector3(7.4, 2.6, -14.2), plat_mat)
	_add_solid_box(sec, "Plat3", Vector3(3.4, 0.4, 3.4), Vector3(7.4, 3.6, -18.5), plat_mat)
	_add_relay_indicator(sec, "platform", Vector3(7.4, 5.2, -18.5))
	(
		_interactables
		. append(
			{
				"id": "relay_platform",
				"pos": Vector3(7.4, 3.8, -18.5),
				"radius": 2.4,
				"prompt": "{INTERACT} Attiva Relay Piattaforme (1/3)",
				"type": "relay_platform",
			}
		)
	)
	_add_dossier_pickup(sec, "slaughterhouse_research", Vector3(7.4, 3.8, -19.8))

	var target_mat := CharacterModelBuilder.make_pbr_mat(Color("#d066ff"), 0.14, 0.4, true, Color("#d066ff"), 3.4)
	var tm := SphereMesh.new()
	tm.radius = 0.55
	tm.height = 1.1
	_plasma_target = _add_mesh(sec, tm, target_mat, Vector3(-7.6, 4.3, -22.2))
	_plasma_target.name = "PlasmaTarget"
	var pt_ring_mesh := TorusMesh.new()
	pt_ring_mesh.inner_radius = 0.70
	pt_ring_mesh.outer_radius = 0.80
	_plasma_target_ring = _add_mesh(_plasma_target, pt_ring_mesh, target_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	_plasma_target_ring.name = "PlasmaTargetRing"
	_plasma_target_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plasma_target_label = _make_world_state_label(
		_plasma_target,
		"PlasmaTargetLabel",
		Vector3(0.0, -0.82, 0.0),
		"◎ BERSAGLIO PLASMA [DA COLPIRE]",
		Color("#f3d4ff"),
		20.0,
		28
	)
	_add_relay_indicator(sec, "plasma", Vector3(-7.6, 5.6, -22.2))
	(
		_interactables
		. append(
			{
				"id": "plasma_hint",
				"pos": Vector3(-5.2, 0.0, -22.2),
				"radius": 3.0,
				"prompt": "[3] Aledez + {LIGHT} Colpo Plasma verso il bersaglio sferico sospeso sul lato ovest",
				"type": "hint",
			}
		)
	)

	var oc_desk := CharacterModelBuilder.instantiate_prop("bunker_console", Vector3.ONE * 1.05)
	oc_desk.name = "OccultConsole"
	oc_desk.position = Vector3(0.0, 0.0, -18.2)
	sec.add_child(oc_desk)
	_add_relay_indicator(sec, "occult", Vector3(0.0, 2.1, -18.2))
	_add_dossier_pickup(sec, "project_shadow_slug", Vector3(-2.0, 0.0, -18.2))
	(
		_interactables
		. append(
			{
				"id": "occult_hint",
				"pos": Vector3(0.0, 0.0, -16.8),
				"radius": 2.6,
				"prompt": "[4] Manuelito + {LIGHT}/{HEAVY} Sigillo Occulto sulla console occulta al centro sala",
				"type": "hint",
			}
		)
	)

	var rune_mat := CharacterModelBuilder.make_pbr_mat(Color("#4da8ff"), 0.1, 0.0, false, Color("#4da8ff"), 3.6)
	for pos in [Vector3(-1.8, 2.4, -25.6), Vector3(0.0, 3.2, -25.6), Vector3(1.8, 2.4, -25.6)]:
		var lbl := Label3D.new()
		lbl.text = "I GUFI ASCOLTANO" if pos.x == 0.0 else "ᚱᚢᚾᛖ"
		lbl.position = pos
		lbl.modulate = Color("#4da8ff")
		lbl.font_size = 44
		lbl.visible = false
		sec.add_child(lbl)
		_occult_runes.append(lbl)
		var ring := _add_mesh(sec, TorusMesh.new(), rune_mat, pos - Vector3(0, 0.8, 0), Vector3(90, 0, 0))
		ring.scale = Vector3(0.5, 0.5, 0.5)
		ring.visible = false
		_occult_runes.append(ring)

	_spawn_physics_prop(sec, "crate", Vector3(-4.2, 0.04, -12.0))
	_spawn_physics_prop(sec, "explosive_barrel", Vector3(2.4, 0.04, -14.2))
	_spawn_physics_prop(sec, "crate", Vector3(3.8, 0.04, -14.2))

	var gen_light := OmniLight3D.new()
	gen_light.position = Vector3(0.0, 5.2, -17.0)
	gen_light.light_color = Color("#8ed6ff")
	gen_light.light_energy = 4.6
	gen_light.omni_range = 20.0
	_configure_omni_perf(gen_light, 26.0, 8.0)
	sec.add_child(gen_light)


func _build_sector_3_blue_grid() -> void:
	var sec := Node3D.new()
	sec.name = "Sector3_BlueGrid"
	add_child(sec)

	var grid_mat := ShaderMaterial.new()
	grid_mat.shader = load("res://shaders/blue_grid.gdshader")
	var wall_mat := CharacterModelBuilder.make_pbr_mat(Color("#081428"), 0.35, 0.45, false, Color("#1577ff"), 0.45)

	_add_solid_box(sec, "GridFloor", Vector3(19.0, 0.4, 16.0), Vector3(20.5, -0.2, -19.0), grid_mat)
	_add_solid_box(sec, "GridWallE", Vector3(0.5, 6.0, 16.0), Vector3(30.0, 3.0, -19.0), wall_mat)
	_add_solid_box(sec, "GridWallN", Vector3(19.0, 6.0, 0.5), Vector3(20.5, 3.0, -27.0), wall_mat)
	_add_solid_box(sec, "GridWallS", Vector3(19.0, 6.0, 0.5), Vector3(20.5, 3.0, -11.0), wall_mat)

	# Mokujin-X orientato verso l'ingresso Ovest (-X)
	_mokujin_rig = CharacterModelBuilder.build_character("mokujin")
	_mokujin_rig.position = _mokujin_pos
	_mokujin_rig.rotation.y = PI * 0.5
	sec.add_child(_mokujin_rig)

	_mokujin_warn_mat = CharacterModelBuilder.make_pbr_mat(Color("#ff5238"), 0.12, 0.0, false, Color("#ff3b2f"), 4.2)
	_mokujin_guard_mat = CharacterModelBuilder.make_pbr_mat(Color("#38d9ff"), 0.14, 0.0, false, Color("#38d9ff"), 3.6)
	var mk_torus := TorusMesh.new()
	mk_torus.inner_radius = 0.95
	mk_torus.outer_radius = 1.15
	_mokujin_telegraph_ring = _add_mesh(
		sec, mk_torus, _mokujin_warn_mat, _mokujin_pos + Vector3(0.0, 0.12, 0.0), Vector3(90.0, 0.0, 0.0)
	)
	_mokujin_telegraph_ring.name = "MokujinTelegraphRing"
	_mokujin_telegraph_ring.visible = false

	_mokujin_stage_label = Label3D.new()
	_mokujin_stage_label.name = "MokujinStageLabel"
	_mokujin_stage_label.position = _mokujin_pos + Vector3(0.0, 2.35, 0.0)
	_mokujin_stage_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mokujin_stage_label.font_size = 36
	_mokujin_stage_label.modulate = Color("#5ce1ff")
	sec.add_child(_mokujin_stage_label)
	_refresh_mokujin_stage_label()

	_spawn_physics_prop(sec, "crate", Vector3(24.5, 0.04, -22.5))
	_spawn_physics_prop(sec, "explosive_barrel", Vector3(26.0, 0.04, -22.0))

	(
		_interactables
		. append(
			{
				"id": "mokujin_hint",
				"pos": _mokujin_pos,
				"radius": 5.2,
				"prompt": _get_mokujin_drill_prompt(),
				"type": "mokujin_drill",
			}
		)
	)

	var term_m := CharacterModelBuilder.instantiate_prop("cyber_monolith", Vector3.ONE * 0.55)
	term_m.name = "MovelistTerminal"
	term_m.position = Vector3(14.0, 0.0, -15.0)
	sec.add_child(term_m)
	(
		_interactables
		. append(
			{
				"id": "movelist_term",
				"pos": Vector3(14.0, 0.0, -15.0),
				"radius": 2.4,
				"prompt": "{INTERACT} Terminale Lista Mosse & Combo",
				"type": "movelist",
			}
		)
	)

	_add_dossier_pickup(sec, "mokujin_x", Vector3(26.0, 0.0, -14.2))
	_add_dossier_pickup(sec, "shadowslug_owl_cave", Vector3(14.5, 0.0, -23.0))

	var blue_light := OmniLight3D.new()
	blue_light.position = Vector3(20.5, 5.2, -19.0)
	blue_light.light_color = Color("#29a3ff")
	blue_light.light_energy = 5.0
	blue_light.omni_range = 18.0
	_configure_omni_perf(blue_light, 26.0, 8.0)
	sec.add_child(blue_light)


func _build_sector_4_exterior() -> void:
	var sec := Node3D.new()
	sec.name = "Sector4_Exterior"
	add_child(sec)

	# Unica DirectionalLight3D esterna (luce lunare fredda con ombre)
	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	moon.light_color = Color("#b7d2f0")
	moon.light_energy = 1.05
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = 75.0
	sec.add_child(moon)

	var snow_mat := CharacterModelBuilder.make_pbr_mat(
		Color("#cfdbe6"), 0.78, 0.0, false, Color("#213044"), 0.10, false, true
	)
	var stone_mat := CharacterModelBuilder.make_pbr_mat(
		Color("#2a3238"), 0.68, 0.10, false, Color.BLACK, 0.0, false, true
	)
	var curb_mat := CharacterModelBuilder.make_pbr_mat(
		Color("#3a434a"), 0.62, 0.16, false, Color.BLACK, 0.0, false, true
	)
	var iron_mat := CharacterModelBuilder.make_pbr_mat(Color("#1e2328"), 0.36, 0.84, false)
	var wall_ext_mat := CharacterModelBuilder.make_pbr_mat(
		Color("#20262b"), 0.64, 0.14, false, Color.BLACK, 0.0, false, true
	)
	var hall_floor_mat := CharacterModelBuilder.make_pbr_mat(
		Color("#171c20"), 0.32, 0.22, false, Color.BLACK, 0.0, false, true
	)
	var runner_mat := CharacterModelBuilder.make_pbr_mat(Color("#6b0e1e"), 0.74, 0.0, false, Color("#2d040b"), 0.25)
	var steel_mat := CharacterModelBuilder.make_pbr_mat(Color("#35413e"), 0.30, 0.86, true)

	# Terreno innevato espanso (52m x 52m: z=-25..-77)
	_add_solid_box(sec, "SnowGround", Vector3(52.0, 0.5, 52.0), Vector3(0.0, -0.25, -51.0), snow_mat)

	# Viale lastricato verso la SlaughterHouse ("Strager House")
	_add_solid_box(sec, "ApproachRoad", Vector3(6.4, 0.08, 18.4), Vector3(0.0, 0.04, -37.0), stone_mat)
	for sx in [-3.35, 3.35]:
		_add_solid_box(sec, "RoadCurb_%s" % str(sx), Vector3(0.35, 0.16, 18.4), Vector3(sx, 0.08, -37.0), curb_mat)

	var bunker_ext := CharacterModelBuilder.instantiate_prop("bunker_entrance", Vector3.ONE * 1.1)
	bunker_ext.name = "BunkerExteriorHatch"
	bunker_ext.position = Vector3(0.0, 0.0, -27.2)
	bunker_ext.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	sec.add_child(bunker_ext)

	# Doppi lampioni ambrati lungo il viale (senza ombre dinamiche)
	for side in [-1.0, 1.0]:
		var lx: float = side * 4.2
		var slamp := CharacterModelBuilder.instantiate_prop("street_lamp", Vector3.ONE)
		slamp.position = Vector3(lx, 0.0, -33.5)
		slamp.rotation_degrees = Vector3(0.0, -90.0 if side < 0.0 else 90.0, 0.0)
		sec.add_child(slamp)
		CharacterModelBuilder.add_volumetric_cone(
			sec, Vector3(side * 3.1, 5.2, -33.5), Color("#ff9d3b"), 3.0, 5.2, 0.18
		)
		var sodium := OmniLight3D.new()
		sodium.position = Vector3(side * 3.1, 4.8, -33.5)
		sodium.light_color = Color("#ff9d3b")
		sodium.light_energy = 5.4
		sodium.omni_range = 16.0
		_configure_omni_perf(sodium, 28.0, 10.0)
		sec.add_child(sodium)

	# Cancellata in ferro battuto e pilastri in pietra con gufi & bracieri (z=-42)
	for side in [-1.0, 1.0]:
		var px: float = side * 4.8
		_add_solid_box(sec, "GatePillar_%s" % str(side), Vector3(1.2, 3.8, 1.2), Vector3(px, 1.9, -42.0), curb_mat)
		var owl := CharacterModelBuilder.instantiate_prop("owl_statue", Vector3.ONE * 0.85)
		owl.position = Vector3(px, 3.8, -42.0)
		sec.add_child(owl)

		var ep_x: float = side * 14.0
		_add_solid_box(
			sec, "FenceEndPillar_%s" % str(side), Vector3(1.0, 3.0, 1.0), Vector3(ep_x, 1.5, -42.0), curb_mat
		)
		# Muretto base + corrimano + sbarre verticali
		var seg_cx: float = side * 9.4
		_add_solid_box(
			sec, "FenceBase_%s" % str(side), Vector3(8.4, 0.7, 0.45), Vector3(seg_cx, 0.35, -42.0), stone_mat
		)
		var top_rail := _add_mesh(sec, BoxMesh.new(), iron_mat, Vector3(seg_cx, 2.35, -42.0))
		top_rail.scale = Vector3(8.4, 0.08, 0.08)
		top_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for pi in range(9):
			var rx: float = side * (5.6 + float(pi) * 0.95)
			var bar := _add_mesh(sec, BoxMesh.new(), iron_mat, Vector3(rx, 1.52, -42.0))
			bar.scale = Vector3(0.08, 1.7, 0.08)
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Bracieri gemelli ai lati dell'ingresso
		var br_pos := Vector3(side * 3.2, 0.0, -40.8)
		var brz := CharacterModelBuilder.instantiate_prop("stone_brazier", Vector3.ONE * 1.05)
		brz.position = br_pos
		sec.add_child(brz)
		var fm := CylinderMesh.new()
		fm.top_radius = 0.03
		fm.bottom_radius = 0.28
		fm.height = 0.65
		var flame := _add_mesh(
			sec,
			fm,
			CharacterModelBuilder.make_pbr_mat(Color("#ff8a24"), 0.1, 0.0, false, Color("#ff6a18"), 3.6),
			br_pos + Vector3(0.0, 1.35, 0.0)
		)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bl := OmniLight3D.new()
		bl.position = br_pos + Vector3(0.0, 1.7, 0.0)
		bl.light_color = Color("#ff8a24")
		bl.light_energy = 3.6
		bl.omni_range = 11.0
		_configure_omni_perf(bl, 26.0, 8.0)
		sec.add_child(bl)
		_strager_flicker_lights.append({"light": bl, "base": 3.6, "phase": side * 1.7})

	# Placca runica emissiva sul pilastro Ovest del cancello (indizio gufi)
	var owl_plaque_mesh := BoxMesh.new()
	owl_plaque_mesh.size = Vector3(0.06, 0.72, 0.56)
	var owl_plaque := _add_mesh(
		sec,
		owl_plaque_mesh,
		CharacterModelBuilder.make_pbr_mat(Color("#4da8ff"), 0.2, 0.3, false, Color("#4da8ff"), 2.4),
		Vector3(-4.18, 1.55, -42.0)
	)
	owl_plaque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(
		_interactables
		. append(
			{
				"id": "strager_gate_owl",
				"pos": Vector3(-3.6, 0.0, -42.0),
				"radius": 2.4,
				"prompt": "{INTERACT} Leggi Iscrizione dei Gufi — Cancello (+1 PT)",
				"type": "strager_gate_owl",
			}
		)
	)

	# Interactables del cortile esterno
	var bench := CharacterModelBuilder.instantiate_prop("park_bench", Vector3.ONE)
	bench.name = "Bench"
	bench.position = Vector3(-2.6, 0.0, -32.2)
	bench.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	sec.add_child(bench)
	(
		_interactables
		. append(
			{
				"id": "strager_bench",
				"pos": Vector3(-2.6, 0.0, -32.2),
				"radius": 2.6,
				"prompt": "{INTERACT} Esamina la panchina (Indizio Strager House)",
				"type": "strager_bench",
			}
		)
	)

	var west_cons := CharacterModelBuilder.instantiate_prop("bunker_console", Vector3.ONE)
	west_cons.name = "FieldConsoleWest"
	west_cons.position = Vector3(-7.2, 0.0, -35.8)
	west_cons.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	sec.add_child(west_cons)
	(
		_interactables
		. append(
			{
				"id": "strager_blueprint",
				"pos": Vector3(-7.2, 0.0, -35.8),
				"radius": 2.7,
				"prompt": "{INTERACT} Terminale da campo — Planimetria Strager House (+2 PT)",
				"type": "strager_blueprint",
			}
		)
	)

	var east_radio := CharacterModelBuilder.instantiate_prop("radio_beacon", Vector3.ONE * 0.9)
	east_radio.name = "EmergencyRadioEast"
	east_radio.position = Vector3(7.2, 0.0, -35.8)
	east_radio.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	sec.add_child(east_radio)
	var rl_mesh := SphereMesh.new()
	rl_mesh.radius = 0.22
	rl_mesh.height = 0.44
	_strager_radio_lamp = _add_mesh(
		sec,
		rl_mesh,
		CharacterModelBuilder.make_pbr_mat(Color("#ff3044"), 0.2, 0.2, false, Color("#ff3044"), 3.2),
		Vector3(7.2, 2.35, -35.8)
	)
	_strager_radio_lamp.name = "StragerRadioLamp"
	_strager_radio_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sr_ring_mesh := TorusMesh.new()
	sr_ring_mesh.inner_radius = 0.30
	sr_ring_mesh.outer_radius = 0.38
	_strager_radio_ring = _add_mesh(
		sec,
		sr_ring_mesh,
		CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.16, 0.2, false, Color("#39ff6d"), 3.4),
		Vector3(7.2, 2.35, -35.8)
	)
	_strager_radio_ring.name = "StragerRadioRing"
	_strager_radio_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strager_radio_ring.visible = false
	_strager_radio_label = _make_world_state_label(
		sec, "StragerRadioLabel", Vector3(7.2, 2.85, -35.8), "○ RADIO EMERGENZA [OFF]", Color("#ffd6dc"), 20.0, 28
	)
	(
		_interactables
		. append(
			{
				"id": "strager_radio",
				"pos": Vector3(7.2, 0.0, -35.8),
				"radius": 2.7,
				"prompt": "{INTERACT} Ripristina Radio di Emergenza (+2 PT)",
				"type": "strager_radio",
			}
		)
	)

	# Prop fisici distruttibili nel cortile
	_spawn_physics_prop(sec, "crate", Vector3(-5.6, 0.04, -38.8))
	_spawn_physics_prop(sec, "explosive_barrel", Vector3(5.8, 0.04, -38.4))

	# Cittadella SlaughterHouse monumentale alle spalle dell'abside
	var cit := CharacterModelBuilder.instantiate_prop("slaughter_citadel", Vector3.ONE * 1.15)
	cit.name = "SlaughterHouseMain"
	cit.position = Vector3(0.0, 0.0, -68.0)
	sec.add_child(cit)

	# Sala Monumentale Esplorabile: SlaughterHouse ("Strager House"), z=-46..-64, 18m x 6.5m
	_add_solid_box(sec, "StragerFloor", Vector3(18.4, 0.16, 18.4), Vector3(0.0, 0.08, -55.0), hall_floor_mat)
	var runner := _add_mesh(sec, BoxMesh.new(), runner_mat, Vector3(0.0, 0.18, -53.9))
	runner.scale = Vector3(3.6, 0.04, 15.8)
	runner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Facciata Sud aperta con arco ampio (6.8m x 3.9m)
	_add_solid_box(sec, "StragerFacadeL", Vector3(5.6, 6.5, 0.6), Vector3(-6.2, 3.25, -46.0), wall_ext_mat)
	_add_solid_box(sec, "StragerFacadeR", Vector3(5.6, 6.5, 0.6), Vector3(6.2, 3.25, -46.0), wall_ext_mat)
	_add_solid_box(sec, "StragerFacadeLintel", Vector3(6.8, 2.6, 0.6), Vector3(0.0, 5.2, -46.0), wall_ext_mat)
	var sign_lbl := Label3D.new()
	sign_lbl.name = "StragerHouseSign"
	sign_lbl.text = "SLAUGHTERHOUSE // STRAGER HOUSE"
	sign_lbl.position = Vector3(0.0, 4.75, -45.62)
	sign_lbl.modulate = Color("#ff5b6e")
	sign_lbl.outline_modulate = Color("#080c12")
	sign_lbl.outline_size = 8
	sign_lbl.font_size = 44
	sec.add_child(sign_lbl)

	# Muri perimetrali, soffitto e travi d'acciaio
	_add_solid_box(sec, "StragerWallW", Vector3(0.6, 6.5, 18.4), Vector3(-9.0, 3.25, -55.0), wall_ext_mat)
	_add_solid_box(sec, "StragerWallE", Vector3(0.6, 6.5, 18.4), Vector3(9.0, 3.25, -55.0), wall_ext_mat)
	_add_solid_box(sec, "StragerWallN", Vector3(18.4, 6.5, 0.6), Vector3(0.0, 3.25, -64.0), wall_ext_mat)
	_add_solid_box(sec, "StragerCeiling", Vector3(18.8, 0.35, 18.8), Vector3(0.0, 6.65, -55.0), stone_mat)
	for bz in [-49.5, -55.0, -60.5]:
		_add_solid_box(sec, "StragerBeam_%s" % str(bz), Vector3(17.8, 0.45, 0.55), Vector3(0.0, 6.22, bz), steel_mat)

	# Luci interne senza ombre con distance fade
	for lcfg in [
		{"pos": Vector3(0.0, 4.2, -48.5), "col": Color("#ff9d3b"), "e": 3.4, "r": 12.0},
		{"pos": Vector3(-6.2, 3.8, -53.0), "col": Color("#38b6ff"), "e": 3.6, "r": 12.0},
		{"pos": Vector3(6.2, 3.8, -53.0), "col": Color("#ff3b5c"), "e": 3.4, "r": 12.0},
		{"pos": Vector3(0.0, 4.8, -55.0), "col": Color("#34d97b"), "e": 3.8, "r": 14.0},
		{"pos": Vector3(0.0, 4.0, -61.5), "col": Color("#b466ff"), "e": 4.2, "r": 12.0},
	]:
		var ol := OmniLight3D.new()
		ol.position = lcfg["pos"]
		ol.light_color = lcfg["col"]
		ol.light_energy = lcfg["e"]
		ol.omni_range = lcfg["r"]
		_configure_omni_perf(ol, 24.0, 8.0)
		sec.add_child(ol)

	# Ala Ovest: Archivio, Armadietti, Cilindri Specimen
	var arch_term := CharacterModelBuilder.instantiate_prop("bunker_console", Vector3.ONE * 1.05)
	arch_term.name = "StragerArchiveTerminal"
	arch_term.position = Vector3(-7.2, 0.16, -53.0)
	arch_term.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	sec.add_child(arch_term)
	_add_prop_collider(arch_term, "StragerArchiveTerminal_Col", Vector3(1.6, 1.5, 0.9), Vector3(0.0, 0.75, 0.0))
	(
		_interactables
		. append(
			{
				"id": "strager_archive",
				"pos": Vector3(-6.2, 0.16, -53.0),
				"radius": 2.9,
				"prompt": "{INTERACT} Leggi Archivio Strager House (+3 PT)",
				"type": "strager_archive",
			}
		)
	)
	for li in range(2):
		var lk := CharacterModelBuilder.instantiate_prop("bunker_locker", Vector3.ONE)
		lk.name = "StragerLocker_%d" % li
		lk.position = Vector3(-8.1, 0.16, -56.2 - float(li) * 1.4)
		lk.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		sec.add_child(lk)
		_add_prop_collider(lk, "StragerLocker_%d_Col" % li, Vector3(0.9, 2.0, 0.65), Vector3(0.0, 1.0, 0.0))
	var spec_mat := StandardMaterial3D.new()
	spec_mat.albedo_color = Color(0.18, 0.95, 0.56, 0.42)
	spec_mat.emission_enabled = true
	spec_mat.emission = Color("#28d876")
	spec_mat.emission_energy_multiplier = 1.6
	spec_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for sz in [-50.2, -48.8]:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.42
		cyl.bottom_radius = 0.42
		cyl.height = 2.4
		var pod := _add_mesh(sec, cyl, spec_mat, Vector3(-7.4, 1.36, sz))
		pod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(
		_interactables
		. append(
			{
				"id": "strager_specimen",
				"pos": Vector3(-6.2, 0.16, -49.5),
				"radius": 2.4,
				"prompt": "{INTERACT} Ispeziona Cilindri Specimen — Ala Ovest (+2 PT)",
				"type": "strager_specimen",
			}
		)
	)
	_spawn_physics_prop(sec, "crate", Vector3(-5.6, 0.22, -57.2))

	# Ala Est: Registratore Inverso & Jukebox
	var tape_deck := CharacterModelBuilder.instantiate_prop("bunker_console", Vector3.ONE)
	tape_deck.name = "StragerTapeDeck"
	tape_deck.position = Vector3(7.2, 0.16, -53.0)
	tape_deck.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	sec.add_child(tape_deck)
	_add_prop_collider(tape_deck, "StragerTapeDeck_Col", Vector3(1.6, 1.5, 0.9), Vector3(0.0, 0.75, 0.0))
	var tl_mesh := SphereMesh.new()
	tl_mesh.radius = 0.14
	tl_mesh.height = 0.28
	_strager_tape_lamp = _add_mesh(
		sec,
		tl_mesh,
		CharacterModelBuilder.make_pbr_mat(Color("#ff9d3b"), 0.2, 0.2, false, Color("#ff9d3b"), 3.0),
		Vector3(7.2, 1.55, -53.0)
	)
	_strager_tape_lamp.name = "StragerTapeLamp"
	_strager_tape_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st_ring_mesh := TorusMesh.new()
	st_ring_mesh.inner_radius = 0.20
	st_ring_mesh.outer_radius = 0.27
	_strager_tape_ring = _add_mesh(
		sec,
		st_ring_mesh,
		CharacterModelBuilder.make_pbr_mat(Color("#b466ff"), 0.16, 0.2, false, Color("#b466ff"), 3.4),
		Vector3(7.2, 1.55, -53.0)
	)
	_strager_tape_ring.name = "StragerTapeRing"
	_strager_tape_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strager_tape_ring.visible = false
	_strager_tape_label = _make_world_state_label(
		sec, "StragerTapeLabel", Vector3(7.2, 2.02, -53.0), "■ NASTRO INVERSO [FERMO]", Color("#fff1cc"), 18.0, 28
	)
	(
		_interactables
		. append(
			{
				"id": "strager_tape",
				"pos": Vector3(6.2, 0.16, -53.0),
				"radius": 2.9,
				"prompt": "{INTERACT} Riproduci Nastro Inverso — Area Est (+2 PT)",
				"type": "strager_tape",
			}
		)
	)
	var ejuke := CharacterModelBuilder.instantiate_prop("bunker_jukebox", Vector3.ONE)
	ejuke.name = "StragerJukebox"
	ejuke.position = Vector3(7.8, 0.16, -56.6)
	ejuke.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	sec.add_child(ejuke)
	_add_prop_collider(ejuke, "StragerJukebox_Col", Vector3(1.0, 1.9, 0.85), Vector3(0.0, 0.95, 0.0))
	(
		_interactables
		. append(
			{
				"id": "strager_jukebox",
				"pos": Vector3(7.2, 0.16, -56.6),
				"radius": 2.6,
				"prompt": "{INTERACT} Cambia Traccia — Jukebox Strager House",
				"type": "jukebox",
			}
		)
	)
	_spawn_physics_prop(sec, "explosive_barrel", Vector3(5.6, 0.22, -50.4))

	# Navata Centrale: Altare di Risonanza del Gufo
	var dais_m := CylinderMesh.new()
	dais_m.top_radius = 2.6
	dais_m.bottom_radius = 2.85
	dais_m.height = 0.24
	_add_mesh(sec, dais_m, curb_mat, Vector3(0.0, 0.28, -54.0))
	var shrine_rune_mat := CharacterModelBuilder.make_pbr_mat(Color("#4da8ff"), 0.1, 0.0, false, Color("#4da8ff"), 3.6)
	var seal_ring := _add_mesh(sec, TorusMesh.new(), shrine_rune_mat, Vector3(0.0, 0.42, -54.0))
	seal_ring.scale = Vector3(1.6, 0.3, 1.6)
	seal_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seal_ring.visible = false
	_strager_runes.append(seal_ring)
	for sx in [-2.2, 2.2]:
		var owl_s := CharacterModelBuilder.instantiate_prop("owl_statue", Vector3.ONE * 1.15)
		owl_s.position = Vector3(sx, 0.16, -54.0)
		sec.add_child(owl_s)
	var shrine_lbl := Label3D.new()
	shrine_lbl.text = "ᚱ  LA STRAGER HOUSE RICORDA  ᚱ"
	shrine_lbl.position = Vector3(0.0, 3.3, -54.0)
	shrine_lbl.modulate = Color("#4da8ff")
	shrine_lbl.font_size = 42
	shrine_lbl.visible = false
	sec.add_child(shrine_lbl)
	_strager_runes.append(shrine_lbl)
	_strager_shrine_light = OmniLight3D.new()
	_strager_shrine_light.name = "StragerShrineLight"
	_strager_shrine_light.position = Vector3(0.0, 2.2, -54.0)
	_strager_shrine_light.light_color = Color("#4da8ff")
	_strager_shrine_light.light_energy = 0.35
	_strager_shrine_light.omni_range = 10.0
	_configure_omni_perf(_strager_shrine_light, 22.0, 8.0)
	sec.add_child(_strager_shrine_light)
	(
		_interactables
		. append(
			{
				"id": "strager_shrine",
				"pos": Vector3(0.0, 0.16, -54.0),
				"radius": 3.2,
				"prompt": "{INTERACT} Attiva Altare del Gufo (+3 PT) — o usa Sigillo di Manuelito",
				"type": "strager_shrine",
			}
		)
	)

	# Abside Nord: Monolite Cyber & Scelta Karma Finale
	var mono := CharacterModelBuilder.instantiate_prop("cyber_monolith", Vector3.ONE)
	mono.name = "StragerMonolith"
	mono.position = Vector3(0.0, 0.16, -62.0)
	sec.add_child(mono)
	(
		_interactables
		. append(
			{
				"id": "karma_trigger",
				"pos": Vector3(0.0, 0.16, -60.2),
				"radius": 3.6,
				"prompt": "{INTERACT} Interroga il Monolite della Strager House (Scelta Karma finale)",
				"type": "karma",
			}
		)
	)

	# 8 pini ai fianchi con collider tronco
	for p in [
		Vector3(-12.0, 0.0, -31.0),
		Vector3(12.0, 0.0, -31.0),
		Vector3(-16.0, 0.0, -37.0),
		Vector3(16.0, 0.0, -37.0),
		Vector3(-15.0, 0.0, -49.0),
		Vector3(15.0, 0.0, -49.0),
		Vector3(-16.0, 0.0, -58.0),
		Vector3(16.0, 0.0, -58.0),
	]:
		var pine := CharacterModelBuilder.instantiate_prop("pine_tree", Vector3.ONE * 1.15)
		pine.position = p
		pine.rotation_degrees = Vector3(0.0, p.x * 23.0 + p.z * 7.0, 0.0)
		sec.add_child(pine)
		var tcol := StaticBody3D.new()
		tcol.position = p + Vector3(0.0, 2.2, 0.0)
		var tcs := CollisionShape3D.new()
		var tcyl := CylinderShape3D.new()
		tcyl.radius = 0.52
		tcyl.height = 4.4
		tcs.shape = tcyl
		tcol.add_child(tcs)
		sec.add_child(tcol)

	# Neve radioattiva alleggerita (attiva solo all'esterno z < -25)
	var snow_fx := GPUParticles3D.new()
	snow_fx.name = "RadioactiveSnow"
	snow_fx.position = Vector3(0.0, 9.0, -40.0)
	snow_fx.amount = 220
	snow_fx.lifetime = 5.0
	snow_fx.emitting = false
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(22.0, 1.5, 16.0)
	pmat.direction = Vector3(0.15, -1.0, 0.0)
	pmat.spread = 18.0
	pmat.initial_velocity_min = 1.4
	pmat.initial_velocity_max = 2.8
	pmat.gravity = Vector3(0, -0.4, 0)
	snow_fx.process_material = pmat
	var flake := BoxMesh.new()
	flake.size = Vector3(0.08, 0.08, 0.08)
	var flake_mat := CharacterModelBuilder.make_pbr_mat(Color("#e8f7ff"), 0.2, 0.0, false, Color("#c2f0d8"), 0.8)
	flake.material = flake_mat
	snow_fx.draw_pass_1 = flake
	sec.add_child(snow_fx)
	_exterior_snow_fx = snow_fx


func _spawn_player_and_hud() -> void:
	_player = PlayerController.new()
	_player.position = Vector3(0.0, 0.2, 3.6)
	_player.character_switched.connect(_on_character_switched)
	_player.attack_performed.connect(_on_player_attack)
	_player.auto_cam_changed.connect(
		func(on: bool):
			if _hud:
				_hud.show_toast("AUTO-CAM: %s" % ("ATTIVA" if on else "DISATTIVA"), 1.6)
	)
	add_child(_player)

	var hud_scene: PackedScene = load("res://scenes/ui/game_hud.tscn")
	_hud = hud_scene.instantiate() as GameHud
	_hud.pause_toggled.connect(func(paused: bool): _player.movement_locked = paused)
	_hud.karma_selected.connect(_on_karma_selected)
	_hud.return_to_title_requested.connect(_return_to_hub)
	add_child(_hud)
	_hud.update_active_character(_player.active_char_id)


func _on_character_switched(char_id: String) -> void:
	if _hud:
		_hud.update_active_character(char_id)


func _spawn_crate_shatter(origin: Vector3) -> void:
	VfxFactory.spawn_debris_chunks(self, origin, Color("#7d522c"), 10, -4.5, 5.5, 1.0)


func _activate_strager_shrine() -> void:
	if _strager_shrine_on:
		return
	_strager_shrine_on = true
	_strager_events["strager_shrine"] = true
	for rn in _strager_runes:
		if is_instance_valid(rn):
			rn.visible = true
	if _strager_shrine_light and is_instance_valid(_strager_shrine_light):
		_strager_shrine_light.light_energy = 4.5
	GameState.add_combo_points(3)
	AudioManager.play_sfx("shrine_chime")
	if _hud:
		_hud.show_toast("ALTARE DEL GUFO IN RISONANZA (+3 PT)!", 2.4)


func _try_smash_crate(origin: Vector3) -> void:
	if (
		_crate_intact
		and is_instance_valid(_crate_node)
		and origin.distance_squared_to(_crate_node.global_position) < 4.6 * 4.6
	):
		_crate_intact = false
		var cpos := _crate_node.global_position
		_crate_node.queue_free()
		_spawn_crate_shatter(cpos)
		GameState.add_combo_points(2)
		GameState.unlock_trophy("crate_smash")
		AudioManager.play_sfx("fatality")
		_hud.start_dialogue(GameDatabase.CRATE_CLEARED_LINE)


func _on_player_attack(char_id: String, move_info: Dictionary, origin: Vector3, forward: Vector3) -> void:
	var mname := str(move_info.get("name", ""))
	var slbl := str(move_info.get("step_label", ""))
	var mkind := str(move_info.get("kind", "light")).to_lower()
	var is_heavy_atk: bool = mkind == "heavy" or mkind == "finisher"
	var proj_count := int(move_info.get("proj_count", 0))
	var reach := float(move_info.get("reach", 4.2))
	var vfx_kind := str(move_info.get("vfx_kind", "melee"))
	var fwd := Vector3(forward.x, 0.0, forward.z).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	if not mname.is_empty() and _hud:
		_hud.show_toast(
			("» %s [%s]" % [mname.to_upper(), slbl]) if not slbl.is_empty() else ("» %s" % mname.to_upper()), 0.95
		)

	if vfx_kind == "beam":
		var beam_col := Color("#d066ff") if char_id == "aledez" else Color("#4da8ff")
		var end_pos := origin + forward.normalized() * maxf(reach, 14.0)
		var seg := end_pos - origin
		var seg_len := maxf(0.1, seg.length())
		var seg_dir := seg / seg_len
		_spawn_muzzle_flash(origin, beam_col)
		VfxFactory.spawn_line_beam(self, _ring_vfx, origin, end_pos, beam_col, 0.16, 0.30)
		if _plasma_target and not _relays_done["plasma"]:
			var tv := _plasma_target.global_position - origin
			var tt := clampf(tv.dot(seg_dir), 0.0, seg_len)
			if (origin + seg_dir * tt).distance_squared_to(_plasma_target.global_position) < 1.9 * 1.9:
				_mark_plasma_target_hit()
		var mk_v := (_mokujin_pos + Vector3(0.0, 1.1, 0.0)) - origin
		var mt := clampf(mk_v.dot(seg_dir), 0.0, seg_len)
		if (origin + seg_dir * mt).distance_squared_to(_mokujin_pos + Vector3(0.0, 1.1, 0.0)) < 1.8 * 1.8:
			_hit_mokujin(char_id, is_heavy_atk)
		return
	if vfx_kind == "quake_slam":
		var ground_c := Vector3(_player.global_position.x, _player.global_position.y + 0.06, _player.global_position.z)
		_spawn_ring_vfx(ground_c, Color("#39ff6d"), reach * 1.25)
		_spawn_ring_vfx(ground_c + Vector3(0, 0.22, 0), Color("#a2ffbd"), reach * 0.78)
		VfxFactory.spawn_bone_pillars(self, _ring_vfx, ground_c, fwd, Color("#39ff6d"), 5)
		_try_smash_crate(origin)
		if origin.distance_squared_to(_mokujin_pos + Vector3(0, 1.0, 0)) < (reach + 1.0) * (reach + 1.0):
			_hit_mokujin(char_id, true)
		return
	if vfx_kind == "seal_implosion":
		var sc := _player.global_position + fwd * 2.8
		sc.y = _player.global_position.y + 0.06
		VfxFactory.spawn_occult_seal(self, _ring_vfx, sc, Color("#b466ff"), 2.8, _vfx_pool)
		if (
			origin.distance_squared_to(Vector3(0.0, 1.0, -18.2)) < 7.2 * 7.2
			or sc.distance_squared_to(Vector3(0.0, 1.0, -18.2)) < 5.5 * 5.5
		):
			for r in _occult_runes:
				r.visible = true
			_mark_relay_done("occult")
		if sc.distance_squared_to(Vector3(0.0, 0.2, -54.0)) < 5.5 * 5.5:
			_activate_strager_shrine()
		if sc.distance_squared_to(_mokujin_pos + Vector3(0, 1.0, 0)) < 4.2 * 4.2:
			_hit_mokujin(char_id, true)
		return

	match char_id:
		"sansqlv":
			_spawn_ring_vfx(origin - Vector3(0, 0.8, 0), Color("#66ff33"), reach)
			_try_smash_crate(origin)
		"aledez":
			if proj_count > 0:
				_spawn_muzzle_flash(origin, Color("#d066ff"))
				for pi in range(proj_count):
					var spread := (float(pi) - float(proj_count - 1) * 0.5) * 0.12
					var dir := forward.rotated(Vector3.UP, spread).normalized()
					var bolt := VfxFactory.spawn_bolt_node(self, origin + dir * 0.45, dir, Color("#d066ff"), pi == 0)
					_projectiles.append({"node": bolt, "vel": dir * 26.0, "life": 2.2, "is_heavy": is_heavy_atk})
			else:
				_spawn_ring_vfx(origin - Vector3(0, 0.7, 0), Color("#d066ff"), 3.2)
		"manuelito":
			_spawn_ring_vfx(
				origin - Vector3(0, 0.8, 0), Color("#4da8ff"), 6.5 if vfx_kind != "occult_wave" else reach * 1.3
			)
			if origin.distance_squared_to(Vector3(0.0, 1.0, -18.2)) < 6.8 * 6.8:
				for r in _occult_runes:
					r.visible = true
				_mark_relay_done("occult")
			if origin.distance_squared_to(Vector3(0.0, 0.2, -54.0)) < 5.2 * 5.2:
				_activate_strager_shrine()
			if proj_count > 0 or vfx_kind == "rune_dart":
				var cnt := maxi(1, proj_count)
				var rmat := CharacterModelBuilder.make_pbr_mat(
					Color("#4da8ff"), 0.08, 0.0, false, Color("#4da8ff"), 5.0
				)
				var orb_mesh := VfxFactory.get_orb_sphere()
				for pi in range(cnt):
					var spread := (float(pi) - float(cnt - 1) * 0.5) * 0.16
					var dir := forward.rotated(Vector3.UP, spread).normalized()
					var orb := _add_mesh(self, orb_mesh, rmat, origin + dir * 0.55)
					_projectiles.append({"node": orb, "vel": dir * 22.0, "life": 2.0, "is_heavy": is_heavy_atk})
		_:
			_spawn_ring_vfx(origin - Vector3(0, 0.7, 0), Color("#ff8a24"), 2.9)

	if char_id != "aledez" and origin.distance_squared_to(_mokujin_pos + Vector3(0, 1.0, 0)) < 3.8 * 3.8:
		_hit_mokujin(char_id, is_heavy_atk)


func _spawn_muzzle_flash(pos: Vector3, color: Color) -> void:
	if GameState.reduce_flash_enabled:
		return
	if _vfx_pool != null:
		_vfx_pool.spawn_muzzle_flash(_ring_vfx, pos, color)
	else:
		VfxFactory.spawn_muzzle_flash(self, _ring_vfx, pos, color)


func _spawn_ring_vfx(pos: Vector3, color: Color, target_scale: float) -> void:
	if _vfx_pool != null:
		_vfx_pool.spawn_ring(_ring_vfx, pos, color, target_scale, 0.42, 4.2)
	else:
		VfxFactory.spawn_ring(self, _ring_vfx, pos, color, target_scale, 0.42, 4.2)


func _hit_mokujin(char_id: String, is_heavy: bool = false) -> void:
	_combo_count += 1
	_combo_decay = 2.6
	_mokujin_hit_timer = 0.26
	GameState.record_char_hit(char_id, 1)
	GameState.register_combo(_combo_count)
	AudioManager.play_sfx("fatality" if _combo_count >= 5 else "hit")
	_spawn_impact_burst(_mokujin_pos + Vector3(0, 1.2, 0), _combo_count >= 5)
	if _hud:
		_hud.show_combo(_combo_count, "BRUTAL! / FATALITY!" if _combo_count >= 5 else "")
	_on_mokujin_drill_hit(is_heavy)


func _is_player_in_sector_3() -> bool:
	if _player == null:
		return false
	var pos: Vector3 = _player.global_position
	return pos.x > 11.0 and pos.z > -27.5 and pos.z < -10.5


func _get_mokujin_drill_prompt() -> String:
	if _mokujin_drill_skipped:
		return tr("PROLOGUE_MOKUJIN_PROMPT_SKIPPED")
	match _mokujin_drill_stage:
		MOKUJIN_STAGE_ATTACK_CHAIN:
			return tr("PROLOGUE_MOKUJIN_STAGE_1_PROMPT") % [_mokujin_chain_hits, MOKUJIN_CHAIN_TARGET]
		MOKUJIN_STAGE_GUARD:
			return tr("PROLOGUE_MOKUJIN_STAGE_2_PROMPT")
		MOKUJIN_STAGE_GUARD_BREAK:
			return tr("PROLOGUE_MOKUJIN_STAGE_3_PROMPT")
		MOKUJIN_STAGE_SUBSTITUTION:
			return tr("PROLOGUE_MOKUJIN_STAGE_4_PROMPT")
		_:
			return tr("PROLOGUE_MOKUJIN_PROMPT_DONE")


func _refresh_mokujin_stage_label() -> void:
	if _mokujin_stage_label == null or not is_instance_valid(_mokujin_stage_label):
		return
	if _mokujin_drill_skipped:
		_mokujin_stage_label.text = tr("PROLOGUE_MOKUJIN_TAG_FREE")
		_mokujin_stage_label.modulate = Color("#9fb3c8")
		return
	match _mokujin_drill_stage:
		MOKUJIN_STAGE_ATTACK_CHAIN:
			_mokujin_stage_label.text = tr("PROLOGUE_MOKUJIN_TAG_1") % [_mokujin_chain_hits, MOKUJIN_CHAIN_TARGET]
			_mokujin_stage_label.modulate = Color("#5ce1ff")
		MOKUJIN_STAGE_GUARD:
			_mokujin_stage_label.text = tr("PROLOGUE_MOKUJIN_TAG_2")
			_mokujin_stage_label.modulate = Color("#ffbe3b")
		MOKUJIN_STAGE_GUARD_BREAK:
			_mokujin_stage_label.text = tr("PROLOGUE_MOKUJIN_TAG_3")
			_mokujin_stage_label.modulate = Color("#38d9ff")
		MOKUJIN_STAGE_SUBSTITUTION:
			_mokujin_stage_label.text = tr("PROLOGUE_MOKUJIN_TAG_4")
			_mokujin_stage_label.modulate = Color("#ff5c8a")
		_:
			_mokujin_stage_label.text = tr("PROLOGUE_MOKUJIN_TAG_DONE")
			_mokujin_stage_label.modulate = Color("#39ff6d")


func _sync_mokujin_interactable_prompt() -> void:
	var prompt_str: String = _get_mokujin_drill_prompt()
	for item: Dictionary in _interactables:
		if str(item.get("id", "")) == "mokujin_hint":
			item["prompt"] = prompt_str
			break
	if str(_active_interactable.get("id", "")) == "mokujin_hint" and _hud != null:
		_last_prompt_sent = prompt_str
		_hud.set_prompt(prompt_str)


func _advance_mokujin_stage(next_stage: int, pass_key: String) -> void:
	_mokujin_drill_stage = next_stage
	_mokujin_telegraph_phase = 0
	_mokujin_telegraph_timer = MOKUJIN_TELEGRAPH_COOLDOWN_SEC
	_mokujin_sub_pressed_in_window = false
	if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
		_mokujin_telegraph_ring.visible = (next_stage == MOKUJIN_STAGE_GUARD_BREAK)
		if next_stage == MOKUJIN_STAGE_GUARD_BREAK and _mokujin_guard_mat != null:
			_mokujin_telegraph_ring.material_override = _mokujin_guard_mat
			_mokujin_telegraph_ring.scale = Vector3.ONE
	_refresh_mokujin_stage_label()
	_sync_mokujin_interactable_prompt()
	if _hud != null:
		_hud.show_toast(tr(pass_key), 3.0)
	if next_stage == MOKUJIN_STAGE_DONE:
		GameState.add_combo_points(3)
		if GameState.has_method("certify_training_combo"):
			GameState.certify_training_combo("prologue_sector3_mokujin")
		AudioManager.play_sfx("dossier")
	else:
		AudioManager.play_sfx("relay_on")


func _on_mokujin_drill_hit(is_heavy: bool) -> void:
	if _mokujin_drill_skipped or _mokujin_drill_stage >= MOKUJIN_STAGE_DONE:
		return
	if _mokujin_drill_stage == MOKUJIN_STAGE_ATTACK_CHAIN:
		_mokujin_chain_hits += 1
		_refresh_mokujin_stage_label()
		_sync_mokujin_interactable_prompt()
		if _mokujin_chain_hits >= MOKUJIN_CHAIN_TARGET:
			_advance_mokujin_stage(MOKUJIN_STAGE_GUARD, "PROLOGUE_MOKUJIN_PASS_1")
	elif _mokujin_drill_stage == MOKUJIN_STAGE_GUARD_BREAK:
		if is_heavy:
			_spawn_ring_vfx(_mokujin_pos + Vector3(0.0, 1.0, 0.0), Color("#38d9ff"), 3.2)
			_advance_mokujin_stage(MOKUJIN_STAGE_SUBSTITUTION, "PROLOGUE_MOKUJIN_PASS_3")
		elif _hud != null:
			_hud.show_toast(tr("PROLOGUE_MOKUJIN_FAIL_GUARD_BREAK"), 2.4)


func _update_mokujin_guided_drill(delta: float) -> void:
	if _player == null or _mokujin_rig == null:
		return
	var in_sec3: bool = _is_player_in_sector_3()
	if (
		in_sec3
		and not _mokujin_drill_entered
		and not _mokujin_drill_skipped
		and _mokujin_drill_stage < MOKUJIN_STAGE_DONE
	):
		_mokujin_drill_entered = true
		if _hud != null:
			_hud.show_toast(tr("PROLOGUE_MOKUJIN_INTRO"), 4.2)

	if _mokujin_drill_skipped or _mokujin_drill_stage >= MOKUJIN_STAGE_DONE or not in_sec3:
		if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
			_mokujin_telegraph_ring.visible = false
		return

	if _mokujin_drill_stage == MOKUJIN_STAGE_GUARD_BREAK:
		if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
			_mokujin_telegraph_ring.visible = true
			if _mokujin_guard_mat != null:
				_mokujin_telegraph_ring.material_override = _mokujin_guard_mat
			var shield_s: float = 1.0 + sin(_time_acc * 5.0) * 0.08
			_mokujin_telegraph_ring.scale = Vector3(shield_s, shield_s, 1.0)
		return

	if _mokujin_drill_stage != MOKUJIN_STAGE_GUARD and _mokujin_drill_stage != MOKUJIN_STAGE_SUBSTITUTION:
		if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
			_mokujin_telegraph_ring.visible = false
		return

	var near_mokujin: bool = _player.global_position.distance_squared_to(_mokujin_pos) <= MOKUJIN_ENGAGE_RADIUS_SQ
	if not near_mokujin:
		_mokujin_telegraph_phase = 0
		_mokujin_telegraph_timer = MOKUJIN_TELEGRAPH_COOLDOWN_SEC
		_mokujin_sub_pressed_in_window = false
		if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
			_mokujin_telegraph_ring.visible = false
		return

	_mokujin_telegraph_timer -= delta
	if _mokujin_telegraph_phase == 0:
		if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
			_mokujin_telegraph_ring.visible = false
		if _mokujin_telegraph_timer <= 0.0:
			_mokujin_telegraph_phase = 1
			_mokujin_telegraph_timer = MOKUJIN_TELEGRAPH_WINDUP_SEC
			_mokujin_sub_pressed_in_window = false
			if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
				_mokujin_telegraph_ring.material_override = _mokujin_warn_mat
				_mokujin_telegraph_ring.visible = true
			AudioManager.play_sfx("ui_beep")
	elif _mokujin_telegraph_phase == 1:
		if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
			var frac: float = clampf(1.0 - (_mokujin_telegraph_timer / MOKUJIN_TELEGRAPH_WINDUP_SEC), 0.0, 1.0)
			var warn_s: float = 0.85 + frac * 0.75
			_mokujin_telegraph_ring.scale = Vector3(warn_s, warn_s, 1.0)
		if (
			_mokujin_drill_stage == MOKUJIN_STAGE_SUBSTITUTION
			and _mokujin_telegraph_timer <= 0.45
			and (_mokujin_sub_pressed_in_window or Input.is_action_pressed("substitution"))
		):
			_complete_mokujin_substitution()
			return
		if _mokujin_telegraph_timer <= 0.0:
			_mokujin_telegraph_phase = 2
			_mokujin_telegraph_timer = MOKUJIN_TELEGRAPH_STRIKE_SEC
			_spawn_ring_vfx(_mokujin_pos + Vector3(0.0, 0.9, 0.0), Color("#ff5238"), 3.4)
			AudioManager.play_sfx("hit")
	else:
		if _mokujin_drill_stage == MOKUJIN_STAGE_GUARD:
			if Input.is_action_pressed("block"):
				_spawn_ring_vfx(_player.global_position + Vector3(0.0, 1.0, 0.0), Color("#38d9ff"), 2.4)
				_advance_mokujin_stage(MOKUJIN_STAGE_GUARD_BREAK, "PROLOGUE_MOKUJIN_PASS_2")
				return
		elif _mokujin_drill_stage == MOKUJIN_STAGE_SUBSTITUTION:
			if _mokujin_sub_pressed_in_window or Input.is_action_pressed("substitution"):
				_complete_mokujin_substitution()
				return
		if _mokujin_telegraph_timer <= 0.0:
			_mokujin_telegraph_phase = 0
			_mokujin_telegraph_timer = MOKUJIN_TELEGRAPH_COOLDOWN_SEC
			_mokujin_sub_pressed_in_window = false
			if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
				_mokujin_telegraph_ring.visible = false
			if _hud != null:
				var fail_key: String = (
					"PROLOGUE_MOKUJIN_FAIL_GUARD"
					if _mokujin_drill_stage == MOKUJIN_STAGE_GUARD
					else "PROLOGUE_MOKUJIN_FAIL_SUB"
				)
				_hud.show_toast(tr(fail_key), 2.5)


func _complete_mokujin_substitution() -> void:
	if _player != null:
		_spawn_ring_vfx(_player.global_position + Vector3(0.0, 0.9, 0.0), Color("#ff5c8a"), 2.6)
		_player.global_position = _mokujin_pos + Vector3(2.2, 0.15, 0.0)
		_spawn_ring_vfx(_player.global_position + Vector3(0.0, 0.9, 0.0), Color("#38d9ff"), 2.6)
	AudioManager.play_sfx("switch")
	_advance_mokujin_stage(MOKUJIN_STAGE_DONE, "PROLOGUE_MOKUJIN_PASS_4")


func skip_mokujin_drill() -> void:
	_mokujin_drill_skipped = true
	_mokujin_telegraph_phase = 0
	_mokujin_sub_pressed_in_window = false
	if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
		_mokujin_telegraph_ring.visible = false
	_refresh_mokujin_stage_label()
	_sync_mokujin_interactable_prompt()
	if _hud != null:
		_hud.show_toast(tr("PROLOGUE_MOKUJIN_SKIPPED_TOAST"), 2.8)


func restart_mokujin_drill() -> void:
	_mokujin_drill_skipped = false
	_mokujin_drill_stage = MOKUJIN_STAGE_ATTACK_CHAIN
	_mokujin_chain_hits = 0
	_mokujin_telegraph_phase = 0
	_mokujin_telegraph_timer = MOKUJIN_TELEGRAPH_COOLDOWN_SEC
	_mokujin_sub_pressed_in_window = false
	if _mokujin_telegraph_ring != null and is_instance_valid(_mokujin_telegraph_ring):
		_mokujin_telegraph_ring.visible = false
	_refresh_mokujin_stage_label()
	_sync_mokujin_interactable_prompt()
	if _hud != null:
		_hud.show_toast(tr("PROLOGUE_MOKUJIN_RESTART_TOAST"), 2.6)


func get_mokujin_drill_state() -> Dictionary:
	return {
		"stage": _mokujin_drill_stage,
		"skipped": _mokujin_drill_skipped,
		"completed": _mokujin_drill_stage >= MOKUJIN_STAGE_DONE,
		"chain_hits": _mokujin_chain_hits,
		"telegraph_phase": _mokujin_telegraph_phase,
		"prompt": _get_mokujin_drill_prompt(),
	}


func _spawn_impact_burst(pos: Vector3, is_finisher: bool) -> void:
	var burst_col := Color("#ff182e") if GameState.gore_enabled else Color("#39ff6d")
	var count := 16 if is_finisher else 7
	if GameState.reduce_flash_enabled:
		count = maxi(3, count / 2)
	if _vfx_pool != null:
		_vfx_pool.emit_particles("sparks", pos, burst_col, count)
	else:
		VfxFactory.spawn_spark_burst(self, _projectiles, pos, burst_col, count, 0.55, is_finisher, false)


func _process(delta: float) -> void:
	_time_acc += delta
	if _player and _hud:
		_player.movement_locked = _hud.is_blocking_input()

	if _ceiling_fan and is_instance_valid(_ceiling_fan):
		_ceiling_fan.rotation.y += delta * 2.2
	if _flicker_light and is_instance_valid(_flicker_light):
		_flicker_light.light_energy = 4.2 + sin(_time_acc * 9.0) * 0.18 + (-1.6 if fmod(_time_acc, 5.3) < 0.06 else 0.0)
	if _exterior_snow_fx and is_instance_valid(_exterior_snow_fx) and _player:
		var want_snow := _player.global_position.z < -25.0
		if _exterior_snow_fx.emitting != want_snow:
			_exterior_snow_fx.emitting = want_snow
	if _player and _player.global_position.z < -24.0:
		for fl_info in _strager_flicker_lights:
			var fl: OmniLight3D = fl_info["light"]
			if is_instance_valid(fl):
				fl.light_energy = float(fl_info["base"]) + sin(_time_acc * 8.2 + float(fl_info["phase"])) * 0.55
		if _strager_shrine_on:
			if _strager_runes.size() >= 1 and is_instance_valid(_strager_runes[0]):
				_strager_runes[0].rotation.y += delta * 0.75
			if _strager_runes.size() >= 2 and is_instance_valid(_strager_runes[1]):
				_strager_runes[1].position.y = 3.3 + sin(_time_acc * 2.2) * 0.14
			if _strager_shrine_light and is_instance_valid(_strager_shrine_light):
				_strager_shrine_light.light_energy = 4.2 + sin(_time_acc * 3.1) * 0.75
		elif _strager_shrine_light and is_instance_valid(_strager_shrine_light):
			_strager_shrine_light.light_energy = 0.35 + sin(_time_acc * 1.4) * 0.15
		if _strager_tape_lamp and is_instance_valid(_strager_tape_lamp) and _strager_events.has("strager_tape"):
			_strager_tape_lamp.scale = Vector3.ONE * (1.0 + sin(_time_acc * 6.5) * 0.16)
		if _strager_tape_ring and is_instance_valid(_strager_tape_ring) and _strager_tape_ring.visible:
			_strager_tape_ring.rotation.y += delta * 2.4

	_ambient_timer -= delta
	if _ambient_timer <= 0.0:
		_ambient_timer = 0.06
		_update_strager_ambient(0.06)

	if _plasma_target and is_instance_valid(_plasma_target) and not _relays_done["plasma"]:
		_plasma_target.position.y = 4.3 + sin(_time_acc * 2.5) * 0.25

	if (
		_mokujin_rig
		and (
			_mokujin_hit_timer > 0.0
			or (_player and _player.global_position.distance_squared_to(_mokujin_pos) < 28.0 * 28.0)
		)
	):
		_update_mokujin_guided_drill(delta)
		if _mokujin_hit_timer > 0.0:
			_mokujin_hit_timer -= delta
			CharacterModelBuilder.animate_rig(_mokujin_rig, "hit", _time_acc, "grappler", 0.5, delta)
		elif _mokujin_telegraph_phase == 1:
			CharacterModelBuilder.animate_rig(_mokujin_rig, "heavy_1", _time_acc, "grappler", 0.5, delta)
		elif _mokujin_telegraph_phase == 2:
			CharacterModelBuilder.animate_rig(_mokujin_rig, "hook_r", _time_acc, "grappler", 0.5, delta)
		else:
			CharacterModelBuilder.animate_rig(_mokujin_rig, "idle", _time_acc, "grappler", 0.5, delta)
	if _combo_decay > 0.0:
		_combo_decay -= delta
		if _combo_decay <= 0.0:
			_combo_count = 0
			_hud.show_combo(0)

	var phys_props: Array = []
	if not _projectiles.is_empty():
		_phys_props_refresh -= delta
		if _phys_props_refresh <= 0.0:
			_phys_props_refresh = 0.35
			_phys_props_cache = get_tree().get_nodes_in_group("physics_props")
		phys_props = _phys_props_cache
	else:
		_phys_props_refresh = 0.0
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		p["life"] = float(p["life"]) - delta
		var node: Node3D = p["node"]
		var vel: Vector3 = p["vel"]
		if p.get("gravity", false):
			vel.y -= 16.0 * delta
			p["vel"] = vel
		if is_instance_valid(node):
			node.position += vel * delta
			if not p.get("gravity", false):
				if (
					_plasma_target
					and not _relays_done["plasma"]
					and node.global_position.distance_squared_to(_plasma_target.global_position) < 1.35 * 1.35
				):
					_mark_plasma_target_hit()
					p["life"] = 0.0
				elif node.global_position.distance_squared_to(_mokujin_pos + Vector3(0, 1.1, 0)) < 1.4 * 1.4:
					_hit_mokujin("aledez", bool(p.get("is_heavy", false)))
					p["life"] = 0.0
				else:
					for pp in phys_props:
						if (
							is_instance_valid(pp)
							and pp is RigidBody3D
							and (
								node.global_position.distance_squared_to(pp.global_position + Vector3(0, 0.55, 0))
								< 1.1 * 1.1
							)
						):
							if pp.has_method("take_damage"):
								pp.call("take_damage", 20.0, vel.normalized() * 180.0)
							p["life"] = 0.0
							break
		if float(p["life"]) <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			_projectiles.remove_at(i)

	VfxFactory.update_vfx_list(_ring_vfx, delta, _vfx_pool)

	_interact_timer -= delta
	if _interact_timer <= 0.0:
		_interact_timer = 0.08
		_update_nearest_interactable()


func _update_strager_ambient(step_dt: float) -> void:
	if not _player:
		return
	var p: Vector3 = _player.global_position
	var t_wind: float = 0.0
	var t_tape: float = 0.0
	var t_shrine: float = 0.0
	if p.z >= -24.0:
		_strager_jukebox_manual = false
		if not is_zero_approx(AudioManager.get_music_duck()):
			AudioManager.set_music_duck(0.0)
	else:
		var ext_f := clampf((-24.0 - p.z) / 5.0, 0.0, 1.0)
		var indoor_f := clampf((-45.0 - p.z) / 3.5, 0.0, 1.0) if absf(p.x) < 9.2 else 0.0
		t_wind = ext_f * lerpf(0.92, 0.30, indoor_f)
		var tape_prox := clampf(1.0 - p.distance_to(STRAGER_TAPE_POS) / 13.5, 0.0, 1.0)
		tape_prox *= tape_prox
		t_tape = tape_prox * (0.95 if _strager_events.has("strager_tape") else 0.34 * maxf(indoor_f, 0.25))
		var shrine_prox := pow(clampf(1.0 - p.distance_to(STRAGER_SHRINE_POS) / 15.5, 0.0, 1.0), 1.5)
		t_shrine = maxf(shrine_prox * 0.96, indoor_f * 0.28) if _strager_shrine_on else shrine_prox * 0.28 * indoor_f
		if not _strager_jukebox_manual:
			AudioManager.set_music_duck(lerpf(0.0, -7.5, ext_f))
	var targets: Dictionary = {
		"strager_wind": t_wind,
		"strager_tape": t_tape,
		"strager_shrine": t_shrine,
	}
	var alpha := minf(1.0, step_dt * 4.5)
	for k in targets.keys():
		var lid: String = str(k)
		var cur: float = float(_ambient_weights_cur.get(lid, 0.0))
		var tgt: float = float(targets[lid])
		var next_w := lerpf(cur, tgt, alpha)
		if next_w < 0.004 and tgt <= 0.004:
			next_w = 0.0
		_ambient_weights_cur[lid] = next_w
		if absf(next_w - cur) > 0.002 or (next_w == 0.0 and cur > 0.0):
			AudioManager.set_ambient_layer(lid, next_w)


func _update_nearest_interactable() -> void:
	if not _player or not _hud:
		return
	var best: Dictionary = {}
	var best_d2 := 999999.0
	for item in _interactables:
		if item["type"] == "dossier" and GameState.dossiers_found.has(item["dossier_id"]):
			continue
		if item["type"] == "relay_platform" and _relays_done["platform"]:
			continue
		if item["id"] == "crate_hint" and not _crate_intact:
			continue
		if item["id"] == "karma_trigger" and _karma_triggered:
			continue
		if _strager_events.has(item["id"]):
			continue
		var r := float(item["radius"])
		var d2 := _player.global_position.distance_squared_to(item["pos"])
		if d2 < r * r and d2 < best_d2:
			best = item
			best_d2 = d2
	_active_interactable = best
	var prompt_str: String = str(best.get("prompt", "")) if not best.is_empty() else ""
	if prompt_str != _last_prompt_sent:
		_last_prompt_sent = prompt_str
		_hud.set_prompt(prompt_str)


func _unhandled_input(event: InputEvent) -> void:
	if not _hud:
		return
	if event.is_action_pressed("pause"):
		if _hud.is_blocking_input():
			_hud.close_overlay()
		else:
			_hud.show_pause()
	elif event.is_action_pressed("help") and not _hud.is_blocking_input():
		_hud.show_help()
	elif event.is_action_pressed("movelist") and not _hud.is_blocking_input():
		_hud.show_movelist(_player.active_char_id)
	elif event.is_action_pressed("substitution") and not _hud.is_blocking_input():
		if _mokujin_drill_stage == MOKUJIN_STAGE_SUBSTITUTION and not _mokujin_drill_skipped:
			_mokujin_sub_pressed_in_window = true
	elif event.is_action_pressed("interact") and not _hud.is_blocking_input():
		_execute_interaction()


func _execute_interaction() -> void:
	if _active_interactable.is_empty():
		return
	match _active_interactable["type"]:
		"dossier":
			var did: String = _active_interactable["dossier_id"]
			GameState.unlock_dossier(did)
			AudioManager.play_sfx("dossier")
			var node: Node3D = _active_interactable.get("node")
			if node and is_instance_valid(node):
				node.visible = false
			_refresh_objectives()
			_hud.show_dossier(did)
		"jukebox":
			if str(_active_interactable.get("id", "")) == "strager_jukebox":
				_strager_jukebox_manual = true
				AudioManager.set_music_duck(0.0)
			var tracks := AudioManager.get_track_list()
			var cur := AudioManager.get_current_track()
			var idx := 0
			for i in range(tracks.size()):
				if tracks[i]["id"] == cur:
					idx = (i + 1) % tracks.size()
					break
			AudioManager.play_music(tracks[idx]["id"])
			_hud.show_toast("JUKEBOX: %s" % tracks[idx]["title"])
		"stanza_chiusa":
			AudioManager.play_sfx("glitch")
			GameState.unlock_trophy("red_room_whisper")
			_hud.start_dialogue(GameDatabase.STANZA_CHIUSA_WHISPER)
		"relay_platform":
			_mark_relay_done("platform")
		"movelist":
			_hud.show_movelist(_player.active_char_id)
		"mokujin_drill":
			if _mokujin_drill_skipped or _mokujin_drill_stage >= MOKUJIN_STAGE_DONE:
				restart_mokujin_drill()
			else:
				skip_mokujin_drill()
		"strager_bench":
			_strager_events["strager_bench"] = true
			AudioManager.play_sfx("dossier")
			(
				_hud
				. start_dialogue(
					[
						{
							"speaker": "APPUNTO INCISO",
							"tone": "normal",
							"text":
							(
								"Sulla panchina è incisa una data: 'Settore 4 — Strager House'. "
								+ "Qualcuno ha osservato il cancello per giorni prima del protocollo invernale."
							)
						},
					]
				)
			)
		"strager_gate_owl":
			_strager_events["strager_gate_owl"] = true
			GameState.add_combo_points(1)
			AudioManager.play_sfx("shrine_chime")
			_hud.show_toast("ISCRIZIONE DEI GUFI DECIFRATA (+1 PT)")
			(
				_hud
				. start_dialogue(
					[
						{
							"speaker": "ISCRIZIONE DEI GUFI — CANCELLO",
							"tone": "dreamcore",
							"text":
							(
								"Il vento che fischia tra le sbarre porta l'eco di un nastro nell'Ala Est. "
								+ "Se l'Altare del Gufo dorme, sveglialo o spezza il silenzio col Sigillo di Manuelito."
							)
						},
					]
				)
			)
		"strager_blueprint":
			_strager_events["strager_blueprint"] = true
			GameState.add_combo_points(2)
			AudioManager.play_sfx("relay_on")
			_hud.show_toast("PLANIMETRIA STRAGER HOUSE SCARICATA (+2 PT)")
			(
				_hud
				. start_dialogue(
					[
						{
							"speaker": "TERMINALE DA CAMPO",
							"tone": "alert",
							"text":
							(
								"Struttura principale accessibile: Ala Ovest (Archivio), Ala Est (Nastro Inverso), "
								+ "Navata Centrale (Altare del Gufo) e Abside Nord (Monolite)."
							)
						},
					]
				)
			)
		"strager_radio":
			_strager_events["strager_radio"] = true
			GameState.add_combo_points(2)
			AudioManager.play_sfx("radio_static")
			if _strager_radio_lamp and is_instance_valid(_strager_radio_lamp):
				_strager_radio_lamp.material_override = CharacterModelBuilder.make_pbr_mat(
					Color("#39ff6d"), 0.2, 0.2, false, Color("#39ff6d"), 3.6
				)
				_strager_radio_lamp.scale = Vector3.ONE * 1.25
			if _strager_radio_ring and is_instance_valid(_strager_radio_ring):
				_strager_radio_ring.visible = true
			if _strager_radio_label and is_instance_valid(_strager_radio_label):
				_strager_radio_label.text = "★ RADIO EMERGENZA [ONLINE]"
				_strager_radio_label.modulate = Color("#d8ffbf")
			_hud.show_toast("RADIO EMERGENZA ONLINE (+2 PT)")
			(
				_hud
				. start_dialogue(
					[
						{
							"speaker": "RADIO — FREQUENZA 144.8",
							"tone": "alert",
							"text":
							"...qui avamposto esterno. Se ricevete dalla Strager House, NON aprite la Stanza Chiusa nel Settore 2."
						},
					]
				)
			)
		"strager_specimen":
			_strager_events["strager_specimen"] = true
			GameState.add_combo_points(2)
			AudioManager.play_sfx("occult")
			_hud.show_toast("CAMPIONE SHADOW SLUG ANALIZZATO (+2 PT)")
			(
				_hud
				. start_dialogue(
					[
						{
							"speaker": "REGISTRO SPECIMEN #04 — ALA OVEST",
							"tone": "alert",
							"text":
							(
								"Il fluido reattivo nei cilindri vibra alla stessa frequenza del Nastro Inverso a Est "
								+ "e dell'Altare del Gufo. Ogni impulso avvicina il risveglio del Monolite."
							)
						},
					]
				)
			)
		"strager_archive":
			_strager_events["strager_archive"] = true
			GameState.add_combo_points(3)
			AudioManager.play_sfx("dossier")
			_hud.show_toast("ARCHIVIO STRAGER HOUSE DECIFRATO (+3 PT)")
			(
				_hud
				. start_dialogue(
					[
						{
							"speaker": "ARCHIVIO — ALA OVEST",
							"tone": "normal",
							"text":
							(
								"Progetto Strager House: i cilindri specimen contenevano campioni del siero "
								+ "Shadow Slug. Le firme bio-energetiche puntano tutte verso l'Abside Nord."
							)
						},
					]
				)
			)
		"strager_tape":
			_strager_events["strager_tape"] = true
			GameState.add_combo_points(2)
			AudioManager.play_sfx("tape_reverse")
			if _strager_tape_lamp and is_instance_valid(_strager_tape_lamp):
				_strager_tape_lamp.material_override = CharacterModelBuilder.make_pbr_mat(
					Color("#b466ff"), 0.16, 0.2, false, Color("#b466ff"), 3.8
				)
			if _strager_tape_ring and is_instance_valid(_strager_tape_ring):
				_strager_tape_ring.visible = true
			if _strager_tape_label and is_instance_valid(_strager_tape_label):
				_strager_tape_label.text = "▶ NASTRO INVERSO [IN PLAY]"
				_strager_tape_label.modulate = Color("#e8ccff")
			_hud.show_toast("NASTRO INVERSO RIPRODOTTO (+2 PT)")
			(
				_hud
				. start_dialogue(
					[
						{
							"speaker": "NASTRO INVERSO — ALA EST",
							"tone": "dreamcore",
							"text":
							(
								"...a-a-ascoltano i gufi... il monolite decide chi varca la soglia... "
								+ "tornate al torneo se cercate la forma vera..."
							)
						},
					]
				)
			)
		"strager_shrine":
			_activate_strager_shrine()
			(
				_hud
				. start_dialogue(
					[
						{
							"speaker": "ALTARE DEL GUFO",
							"tone": "dreamcore",
							"text":
							(
								"Le rune azzurre si accendono sul pavimento. L'Abside Nord è pronta: "
								+ "avvicinati al Monolite per la scelta finale."
							)
						},
					]
				)
			)
		"karma":
			AudioManager.set_music_duck(0.0)
			AudioManager.play_music("winter_wind")
			_hud.show_karma_choice()


func _on_karma_selected(choice: Dictionary) -> void:
	_karma_triggered = true
	GameState.apply_karma_choice(int(choice["delta"]), str(choice["karma_label"]))
	AudioManager.play_sfx("relay_on")
	(
		_hud
		. start_dialogue(
			[
				{
					"speaker": "EPILOGO — RANK: LV. 1",
					"tone": "alert",
					"text":
					str(choice["outcome"]) + " Profilo Id|me aggiornato: KARMA %s." % str(choice["karma_label"]),
				},
			],
			_return_to_hub
		)
	)


func _return_to_hub() -> void:
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("return_to_hub", "story_mode")
	elif get_tree() != null:
		get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func _refresh_objectives() -> void:
	if _hud:
		_hud.update_objectives(_count_relays(), 3, GameState.dossiers_found.size(), GameDatabase.DOSSIERS.size())
