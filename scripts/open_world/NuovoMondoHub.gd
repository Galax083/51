extends Node3D

## Hub 3D aperto ~Nuovo Mondo~ — Valle post-nucleare invernale unificata (180x180m, v0.6).
## Combina terreno ondulato PBR (TerrainBuilder), 2 rampe stunt e ~24 prop fisici
## distruttibili (InteractivePhysicsProp) con tutti i modelli GLB texturizzati v5.1.4,
## Poligono // Mokujin-X a Est, Jukebox WAV, collisori solidi su alberi/rocce/edifici,
## PerimeterMountains MultiMesh, proiettili plasma/runa Overworld e HUD Slug Bunker.

const TITLE_SCENE_PATH := "res://scenes/title/title_screen.tscn"
const STORY_SCENE_PATH := "res://scenes/story/bunker_prologue.tscn"
const TOURNAMENT_SCENE_PATH := "res://scenes/tournament/tournament_arena.tscn"

var _env: Environment
var _player: PlayerController
var _buggy: NuclearBuggy
var _in_vehicle: bool = false
var _interactables: Array[Dictionary] = []
var _active_interactable: Dictionary = {}
var _beacon_beams: Dictionary = {}
var _projectiles: Array[Dictionary] = []
var _vfx_list: Array[Dictionary] = []
var _vfx_pool: VfxPool = null
var _flicker_lights: Array[Dictionary] = []

var _mokujin_rig: Node3D
var _mokujin_pos := Vector3(19.0, 0.0, -14.0)
var _mokujin_hit_timer: float = 0.0
var _combo_count: int = 0
var _combo_decay: float = 0.0
var _time_acc: float = 0.0
var _last_speed_kmh: int = -1

var _hud_root: Control
var _active_char_lbl: Label
var _ability_hint_lbl: Label
var _points_lbl: Label
var _device_lbl: Label
var _status_lbl: Label
var _beacon_bar: UiThemeFactory.SegmentedBar
var _energy_bar: UiThemeFactory.SegmentedBar
var _party_btns: Dictionary = {}
var _combo_lbl: Label
var _move_toast_lbl: Label
var _move_toast_timer: float = 0.0
var _move_toast_sticky: bool = false
var _log_overlay: NotificationLogOverlay = null
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _speed_lbl: Label
var _overlay_layer: Control
var _overlay_title: Label
var _overlay_tag: Label
var _overlay_body: VBoxContainer
var _overlay_close_btn: Button
var _overlay_scroll: ScrollContainer
var _overlay_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _overlay_kind: String = ""
var _paused: bool = false
var _last_prompt_raw: String = ""
var _interact_timer: float = 0.0
var _compass_lbl: Label
var _last_compass_text: String = ""
var _combo_tween: Tween
var _rank_lbl: Label
var _beacon_targets: Array[Dictionary] = []

func _on_input_device_changed(_d: String) -> void:
	_refresh_all_hud()

func _on_combo_points_changed(_p: int) -> void:
	if _points_lbl:
		_points_lbl.text = "PT COMBO: %d" % GameState.combo_points

func _ready() -> void:
	SteamManager.set_rich_presence("~Nuovo Mondo~ — Esplorazione Valle Post-Nucleare")
	AudioManager.play_music("winter_wind")
	GameState.settings_changed.connect(_on_settings_changed)
	if has_node("/root/InputPromptManager"):
		InputPromptManager.input_device_changed.connect(_on_input_device_changed)
	GameState.combo_points_changed.connect(_on_combo_points_changed)
	_vfx_pool = VfxPool.new()
	_vfx_pool.name = "VfxPool"
	add_child(_vfx_pool)
	_vfx_pool.initialize_pools()
	_vfx_pool.prewarm_shaders()

	_build_world()
	_spawn_actors()
	_build_hud()
	_refresh_all_hud()

func _on_settings_changed() -> void:
	CharacterModelBuilder.apply_environment_settings(_env)
	CharacterModelBuilder.apply_outline_setting(self, GameState.outline_enabled)
	if _hud_root and is_instance_valid(_hud_root):
		_hud_root.theme = UiThemeFactory.create_terminal_theme()
	UiThemeFactory.refresh_node_high_contrast(self)

func _add_cylinder_collider(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos + Vector3(0.0, height * 0.5, 0.0)
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	col.shape = cs
	sb.add_child(col)
	parent.add_child(sb)
	return sb

func _add_box_collider(parent: Node3D, node_name: String, pos: Vector3, size: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos + Vector3(0.0, size.y * 0.5, 0.0)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)
	parent.add_child(sb)
	return sb

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _place_prop(prop_name: String, node_name: String, x: float, z: float, scale_val: float = 1.0, yaw_deg: float = 0.0, y_offset: float = 0.0) -> Node3D:
	var p := CharacterModelBuilder.instantiate_prop(prop_name, Vector3.ONE * scale_val)
	p.name = node_name
	p.position = Vector3(x, TerrainBuilder.get_height_at(x, z) + y_offset, z)
	p.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	add_child(p)
	return p

func _spawn_physics_prop(kind: String, x: float, z: float, y_extra: float = 0.05, scale_val: float = 1.0, yaw_deg: float = 0.0) -> InteractivePhysicsProp:
	var prop := InteractivePhysicsProp.new()
	var y := TerrainBuilder.get_height_at(x, z) + y_extra
	prop.setup(kind, Vector3(x, y, z), scale_val)
	prop.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	add_child(prop)
	return prop

func _configure_mesh_perf(node: Node, cull_dist: float, cast_shadows: bool = true) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.visibility_range_end = cull_dist
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_configure_mesh_perf(c, cull_dist, cast_shadows)

func _configure_omni_perf(nl: OmniLight3D) -> void:
	nl.shadow_enabled = false
	nl.distance_fade_enabled = true
	nl.distance_fade_begin = 38.0
	nl.distance_fade_length = 14.0

func _build_world() -> void:
	_env = CharacterModelBuilder.create_sky_environment(
		Color("#060c18"),
		Color("#213444"),
		Color("#151f28"),
		0.58,
		Color("#182c36"),
		0.0072
	)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-38, 30, 0)
	moon.light_color = Color("#c2e0ff")
	moon.light_energy = 1.65
	moon.shadow_enabled = true
	add_child(moon)

	var rim_fill := DirectionalLight3D.new()
	rim_fill.rotation_degrees = Vector3(-22, -142, 0)
	rim_fill.light_color = Color("#39ff6d")
	rim_fill.light_energy = 0.28
	rim_fill.shadow_enabled = false
	add_child(rim_fill)

	# Terreno ondulato 180x180m PBR con shader neve/roccia/strada asfaltata
	var terrain := TerrainBuilder.build_valley_terrain()
	add_child(terrain)

	# Segnaletica stradale tratteggiata e piloni guida verdi lungo l'asse piatto centrale
	var dash_mat := CharacterModelBuilder.make_pbr_mat(Color("#c4ab4b"), 0.55, 0.05, false, Color("#d4b445"), 0.22)
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.28, 0.05, 3.4)
	for zi in range(13):
		var dz := 12.0 - float(zi) * 5.6
		var dmi := _add_mesh(self, dash_mesh, dash_mat, Vector3(0.0, TerrainBuilder.get_height_at(0.0, dz) + 0.04, dz))
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var curb_mat := CharacterModelBuilder.make_pbr_mat(Color("#3a4448"), 0.65, 0.1, false, Color.BLACK, 0.0, false, true)
	var pylon_mat := CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.15, 0.2, false, Color("#39ff6d"), 2.4)
	var pylon_mesh := CylinderMesh.new()
	pylon_mesh.top_radius = 0.08
	pylon_mesh.bottom_radius = 0.11
	pylon_mesh.height = 1.0
	for sx in [-4.95, 4.95]:
		for pz in [6.0, -8.0, -24.0, -40.0, -56.0]:
			var pmi := _add_mesh(self, pylon_mesh, pylon_mat, Vector3(sx, TerrainBuilder.get_height_at(sx, pz) + 0.5, pz))
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 1. Bunker Hatch (Story Mode entrance)
	var bh_x := 0.0
	var bh_z := 18.0
	var bh_y := TerrainBuilder.get_height_at(bh_x, bh_z)
	_place_prop("bunker_hatch", "BunkerHatch", bh_x, bh_z, 1.0, 180.0)
	_add_box_collider(self, "BunkerHatchCol", Vector3(bh_x, bh_y, bh_z), Vector3(7.0, 2.4, 5.4))
	var b_light := OmniLight3D.new()
	b_light.position = Vector3(bh_x, bh_y + 2.6, bh_z - 3.2)
	b_light.light_color = Color("#39ff6d")
	b_light.light_energy = 4.2
	b_light.omni_range = 14.0
	_configure_omni_perf(b_light)
	add_child(b_light)
	var hatch_lbl := Label3D.new()
	hatch_lbl.text = "BUNKER SLUG // STORY MODE"
	hatch_lbl.position = Vector3(bh_x, bh_y + 3.9, bh_z)
	hatch_lbl.modulate = Color("#66ff33")
	hatch_lbl.font_size = 46
	hatch_lbl.outline_size = 10
	hatch_lbl.outline_modulate = Color("#050a06")
	hatch_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(hatch_lbl)
	_interactables.append({
		"id": "bunker_hatch",
		"pos": Vector3(bh_x, bh_y, 14.5),
		"radius": 4.2,
		"prompt": "{INTERACT} Entra nel Bunker Slug (Story Mode FILE #00)",
		"type": "story",
	})

	# 2. Obelisco Torneo + Statue Gufo
	var ob_x := -24.0
	var ob_z := -6.0
	var ob_y := TerrainBuilder.get_height_at(ob_x, ob_z)
	_place_prop("tournament_obelisk", "TournamentObelisk", ob_x, ob_z, 1.0, 0.0)
	_add_box_collider(self, "TournamentObeliskCol", Vector3(ob_x, ob_y, ob_z), Vector3(3.2, 7.2, 3.2))
	var ob_lbl := Label3D.new()
	ob_lbl.text = "TORNEO SHADOW SLUG // 1v1"
	ob_lbl.position = Vector3(ob_x, ob_y + 9.2, ob_z)
	ob_lbl.modulate = Color("#ff9d2e")
	ob_lbl.font_size = 44
	ob_lbl.outline_size = 10
	ob_lbl.outline_modulate = Color("#050a06")
	ob_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(ob_lbl)
	var ob_light := OmniLight3D.new()
	ob_light.position = Vector3(ob_x, ob_y + 4.4, ob_z + 2.8)
	ob_light.light_color = Color("#ff9433")
	ob_light.light_energy = 7.4
	ob_light.omni_range = 22.0
	_configure_omni_perf(ob_light)
	add_child(ob_light)
	_interactables.append({
		"id": "tournament_obelisk",
		"pos": Vector3(ob_x, ob_y, -2.5),
		"radius": 4.6,
		"prompt": "{INTERACT} Entra nell'Antico Torneo Shadow Slug (1v1)",
		"type": "tournament",
	})

	for os_pos in [Vector2(-29.0, -3.5), Vector2(-19.0, -3.5)]:
		var oy := TerrainBuilder.get_height_at(os_pos.x, os_pos.y)
		var owl_p := Vector3(os_pos.x, oy, os_pos.y)
		_place_prop("owl_statue", "OwlStatue_%d" % int(os_pos.x), os_pos.x, os_pos.y, 0.72, 15.0 if os_pos.x < -24.0 else -15.0)
		_add_cylinder_collider(self, "OwlCol_%d" % int(os_pos.x), owl_p, 0.9, 3.2)

	# 3. 4 Lampioni stradali equidistanti lungo la superstrada centrale
	for ld in [
		{"pos": Vector2(-5.8, 2.0), "rot": 90.0},
		{"pos": Vector2(5.8, -18.0), "rot": -90.0},
		{"pos": Vector2(-5.8, -38.0), "rot": 90.0},
		{"pos": Vector2(5.8, -58.0), "rot": -90.0},
	]:
		var lp2: Vector2 = ld["pos"]
		var ly := TerrainBuilder.get_height_at(lp2.x, lp2.y)
		var lp := Vector3(lp2.x, ly, lp2.y)
		var lamp_node := _place_prop("street_lamp", "StreetLamp_%d_%d" % [int(lp2.x), int(lp2.y)], lp2.x, lp2.y, 1.0, float(ld["rot"]))
		_configure_mesh_perf(lamp_node, 110.0, false)
		_add_cylinder_collider(self, "LampCol_%d_%d" % [int(lp2.x), int(lp2.y)], lp, 0.25, 4.8)
		CharacterModelBuilder.add_volumetric_cone(self, lp + Vector3(0.0, 5.1, 0.0), Color("#ff9d3b"), 3.2, 5.2, 0.16)
		var nl := OmniLight3D.new()
		nl.position = lp + Vector3(0.0, 4.6, 0.0)
		nl.light_color = Color("#ff9d3b")
		nl.light_energy = 5.2
		nl.omni_range = 16.0
		_configure_omni_perf(nl)
		add_child(nl)

	# 4. 4 Bracieri scenici (2 Obelisco Torneo, 2 ingresso Cittadella SlaughterHouse)
	var flame_mat := CharacterModelBuilder.make_pbr_mat(Color("#ff8c2e"), 0.1, 0.0, false, Color("#ff6a18"), 4.2)
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.26
	flame_mesh.height = 0.56
	for bp2 in [
		Vector2(-20.2, -0.5), Vector2(-27.8, -0.5),
		Vector2(-6.2, -64.0), Vector2(6.2, -64.0),
	]:
		var by := TerrainBuilder.get_height_at(bp2.x, bp2.y)
		var bp := Vector3(bp2.x, by, bp2.y)
		var br_node := _place_prop("stone_brazier", "Brazier_%d_%d" % [int(bp2.x), int(bp2.y)], bp2.x, bp2.y, 1.05, 0.0)
		_configure_mesh_perf(br_node, 95.0, false)
		_add_cylinder_collider(self, "BrazierCol_%d_%d" % [int(bp2.x), int(bp2.y)], bp, 0.52, 1.5)
		var fmi := _add_mesh(self, flame_mesh, flame_mat, bp + Vector3(0.0, 1.38, 0.0))
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fl := OmniLight3D.new()
		fl.position = bp + Vector3(0.0, 1.75, 0.0)
		fl.light_color = Color("#ff7c29")
		fl.light_energy = 4.0
		fl.omni_range = 11.0
		_configure_omni_perf(fl)
		add_child(fl)
		_flicker_lights.append({"light": fl, "base": 4.0, "phase": bp.x * 0.7 + bp.z * 0.4})

	# 5. Cittadella SlaughterHouse con collisore solido
	var cit_y := TerrainBuilder.get_height_at(0.0, -78.0)
	_place_prop("slaughter_citadel", "SlaughterHouseCitadel", 0.0, -78.0, 1.45, 0.0)
	_add_box_collider(self, "CitadelCol", Vector3(0.0, cit_y, -78.0), Vector3(28.0, 26.0, 16.0))
	var sh_light := OmniLight3D.new()
	sh_light.position = Vector3(0.0, cit_y + 12.0, -64.0)
	sh_light.light_color = Color("#ff2442")
	sh_light.light_energy = 9.5
	sh_light.omni_range = 36.0
	_configure_omni_perf(sh_light)
	add_child(sh_light)

	# 6. Poligono di combattimento Est // Mokujin-X + Monolite Lista Mosse
	var mk_y := TerrainBuilder.get_height_at(19.0, -14.0)
	_mokujin_pos = Vector3(19.0, mk_y, -14.0)
	var outpost_pad := _add_mesh(self, CylinderMesh.new(), curb_mat, Vector3(19.0, mk_y + 0.04, -14.0))
	outpost_pad.scale = Vector3(11.0, 0.08, 11.0)
	_mokujin_rig = CharacterModelBuilder.build_character("mokujin")
	_mokujin_rig.position = _mokujin_pos
	add_child(_mokujin_rig)
	_add_cylinder_collider(self, "MokujinCol", _mokujin_pos, 0.48, 1.85)
	var mk_lbl := Label3D.new()
	mk_lbl.text = "POLIGONO // MOKUJIN-X"
	mk_lbl.position = _mokujin_pos + Vector3(0.0, 2.8, 0.0)
	mk_lbl.modulate = Color("#5ce1ff")
	mk_lbl.font_size = 38
	mk_lbl.outline_size = 10
	mk_lbl.outline_modulate = Color("#050a06")
	mk_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(mk_lbl)
	_interactables.append({
		"id": "mokujin_hub_hint",
		"pos": _mokujin_pos,
		"radius": 4.5,
		"prompt": "{LIGHT} / {HEAVY} Testa Combo su Mokujin-X  •  {MOVELIST} Lista Mosse",
		"type": "hint",
	})

	var tm_y := TerrainBuilder.get_height_at(13.5, -14.0)
	_place_prop("cyber_monolith", "MovelistMonolith", 13.5, -14.0, 0.58, 0.0)
	_add_cylinder_collider(self, "MonolithCol", Vector3(13.5, tm_y, -14.0), 0.75, 3.0)
	_interactables.append({
		"id": "hub_movelist_term",
		"pos": Vector3(13.5, tm_y, -14.0),
		"radius": 3.0,
		"prompt": "{INTERACT} Apri Lista Mosse & Combo Sbloccabili",
		"type": "movelist",
	})

	# Panchina, Console e Jukebox WAV vicino all'ingresso del Bunker
	var bench_pos := Vector3(-6.8, TerrainBuilder.get_height_at(-6.8, 8.5), 8.5)
	_place_prop("park_bench", "ParkBench", bench_pos.x, bench_pos.z, 1.0, 90.0)
	_add_box_collider(self, "BenchCol", bench_pos, Vector3(0.9, 1.0, 2.2))

	var console_pos := Vector3(5.6, TerrainBuilder.get_height_at(5.6, 14.0), 14.0)
	_place_prop("bunker_console", "BunkerConsole", console_pos.x, console_pos.z, 1.0, -145.0)
	_add_box_collider(self, "ConsoleCol", console_pos, Vector3(1.8, 1.6, 1.2))

	var juke_pos := Vector3(3.4, TerrainBuilder.get_height_at(3.4, 9.8), 9.8)
	_place_prop("bunker_jukebox", "BunkerJukebox", juke_pos.x, juke_pos.z, 1.1, -162.0)
	_add_box_collider(self, "JukeboxCol", juke_pos, Vector3(1.1, 1.9, 0.9))
	var juke_light := OmniLight3D.new()
	juke_light.position = juke_pos + Vector3(-0.3, 1.5, -0.8)
	juke_light.light_color = Color("#39ff6d")
	juke_light.light_energy = 2.6
	juke_light.omni_range = 7.5
	_configure_omni_perf(juke_light)
	add_child(juke_light)
	_interactables.append({
		"id": "hub_jukebox",
		"pos": juke_pos,
		"radius": 3.2,
		"prompt": "{INTERACT} Cambia Traccia Audio (Slug Bunker Jukebox)",
		"type": "jukebox",
	})

	# 7. Radio-Fari con collisori solidi
	var beacon_defs := [
		{"id": "beacon_east", "x": 32.0, "z": 6.0, "name": "Radio-Faro Est"},
		{"id": "beacon_west", "x": -44.0, "z": -28.0, "name": "Radio-Faro Ovest"},
		{"id": "beacon_north", "x": 26.0, "z": -48.0, "name": "Radio-Faro Nord"},
	]
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.22
	beam_mesh.bottom_radius = 0.22
	beam_mesh.height = 46.0
	for bd in beacon_defs:
		var bid := str(bd["id"])
		var bx := float(bd["x"])
		var bz := float(bd["z"])
		var by := TerrainBuilder.get_height_at(bx, bz)
		var bpos := Vector3(bx, by, bz)
		var active := GameState.beacons_activated.has(bid)
		var bcol := Color("#66ff33") if active else Color("#ff2b4a")
		_place_prop("radio_beacon", bid + "_Tower", bx, bz, 1.0, 0.0)
		_add_cylinder_collider(self, bid + "_Col", bpos, 0.92, 8.5)
		var beam_mat := CharacterModelBuilder.make_pbr_mat(bcol, 0.1, 0.0, false, bcol, 3.8)
		var beam := _add_mesh(self, beam_mesh, beam_mat, bpos + Vector3(0, 32.0, 0))
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beacon_beams[bid] = beam
		_beacon_targets.append({"id": bid, "name": str(bd["name"]), "pos": bpos})
		_interactables.append({
			"id": bid,
			"pos": bpos,
			"radius": 4.8,
			"prompt": "{INTERACT} Attiva %s" % str(bd["name"]),
			"type": "beacon",
			"beacon_id": bid,
		})

	# 8. 4 Pilastri monumentali simmetrici sul viale della Cittadella
	for pcoord in [
		Vector2(-11.5, -46.0), Vector2(11.5, -46.0),
		Vector2(-11.5, -60.0), Vector2(11.5, -60.0),
	]:
		var px: float = pcoord.x
		var pz: float = pcoord.y
		var py := TerrainBuilder.get_height_at(px, pz)
		var ppos := Vector3(px, py, pz)
		var pil := _place_prop("ruined_pillar", "RuinedPillar_%d_%d" % [int(px), int(pz)], px, pz, 1.0, (px + pz) * 7.0)
		_configure_mesh_perf(pil, 110.0, true)
		_add_cylinder_collider(self, "PillarCol_%d_%d" % [int(px), int(pz)], ppos, 0.95, 7.0)

	# 9. Due Rampe stunt per il Buggy corazzato
	add_child(TerrainBuilder.build_stunt_ramp(Vector3(0.0, TerrainBuilder.get_height_at(0.0, -24.0), -24.0), 0.0, 5.8, 9.2, 2.1))
	add_child(TerrainBuilder.build_stunt_ramp(Vector3(24.0, TerrainBuilder.get_height_at(24.0, -28.0), -28.0), -35.0, 5.4, 8.6, 2.0))

	# 10. 16 Oggetti fisici interattivi organizzati in 5 cluster tattici (niente caos sparso)
	var prop_layout := [
		# Bunker Supply Drop (3)
		["crate", 4.2, 4.6], ["crate", 4.2, 3.0], ["explosive_barrel", 2.6, 3.8],
		# Poligono Mokujin-X (4)
		["crate", 23.0, -11.5], ["explosive_barrel", 23.8, -13.2], ["crate", 22.8, -16.8], ["barricade", 15.2, -10.5],
		# Posto di blocco superstrada (2)
		["barricade", -3.8, -12.0], ["explosive_barrel", 3.6, -12.0],
		# Campo Torneo Shadow Slug (2)
		["crate", -19.2, -1.8], ["explosive_barrel", -28.6, -8.5],
		# Radio-Fari (5)
		["crate", 29.2, 4.5], ["explosive_barrel", 30.6, 7.4],
		["crate", -40.8, -26.0], ["explosive_barrel", -41.8, -29.2],
		["crate", 23.4, -45.6],
	]
	for p in prop_layout:
		_spawn_physics_prop(str(p[0]), float(p[1]), float(p[2]), 0.05, 1.0, (float(p[1]) + float(p[2])) * 3.0)

	# 11. 28 Pini innevati in 4 boschi scenici coerenti (visibilità pulita su strada e avamposti)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var pine_spots := [
		# Bosco Ovest dei Gufi (7)
		Vector3(-36, 0, -14), Vector3(-42, 0, -10), Vector3(-38, 0, -2),
		Vector3(-48, 0, -20), Vector3(-54, 0, -34), Vector3(-36, 0, -36), Vector3(-44, 0, -44),
		# Barriera Frangivento Est del Poligono (7)
		Vector3(34, 0, -8), Vector3(38, 0, -16), Vector3(36, 0, -24),
		Vector3(44, 0, -12), Vector3(42, 0, 12), Vector3(38, 0, 18), Vector3(48, 0, 2),
		# Foresta Nord Cittadella SlaughterHouse (7)
		Vector3(-24, 0, -56), Vector3(-32, 0, -62), Vector3(-18, 0, -68),
		Vector3(24, 0, -58), Vector3(34, 0, -56), Vector3(20, 0, -68), Vector3(38, 0, -46),
		# Crinale Sud del Bunker (7)
		Vector3(-16, 0, 24), Vector3(-24, 0, 18), Vector3(-18, 0, 32),
		Vector3(14, 0, 24), Vector3(22, 0, 18), Vector3(18, 0, 34), Vector3(0, 0, 34),
	]
	for i in range(pine_spots.size()):
		var pt: Vector3 = pine_spots[i]
		var hs := rng.randf_range(0.95, 1.48)
		var ty := TerrainBuilder.get_height_at(pt.x, pt.z)
		var pine_node := _place_prop("pine_tree", "Pine_%d" % i, pt.x, pt.z, hs, rng.randf_range(0.0, 360.0))
		_configure_mesh_perf(pine_node, 95.0, true)
		_add_cylinder_collider(self, "PineCol_%d" % i, Vector3(pt.x, ty, pt.z), 0.48 * hs, 4.6 * hs)

	# 12. 14 Affioramenti rocciosi naturali lungo i crinali e vicino ai fari
	var rock_spots := [
		Vector3(-56, 0, -18), Vector3(-50, 0, -42), Vector3(-34, 0, 12), Vector3(-28, 0, -28),
		Vector3(52, 0, -18), Vector3(48, 0, -34), Vector3(36, 0, 24), Vector3(28, 0, -2),
		Vector3(-28, 0, -68), Vector3(28, 0, -68), Vector3(-42, 0, -58), Vector3(42, 0, -60),
		Vector3(-12, 0, 38), Vector3(12, 0, 38),
	]
	for i in range(rock_spots.size()):
		var rt: Vector3 = rock_spots[i]
		var rs := rng.randf_range(1.1, 1.95)
		var ry := TerrainBuilder.get_height_at(rt.x, rt.z)
		var rock_node := _place_prop("rock_cluster", "Rock_%d" % i, rt.x, rt.z, rs, rng.randf_range(0.0, 360.0))
		_configure_mesh_perf(rock_node, 90.0, true)
		_add_cylinder_collider(self, "RockCol_%d" % i, Vector3(rt.x, ry, rt.z), 1.15 * rs, 2.2 * rs)

	# 13. Catena montuosa perimetrale MultiMesh
	var snow_mat := CharacterModelBuilder.make_pbr_mat(Color("#cedde9"), 0.78, 0.0, false, Color("#1a2a38"), 0.08, false, true)
	_build_mountain_ring(rng, snow_mat)

	# Tempesta di neve GPUParticles3D alleggerita
	var snow := GPUParticles3D.new()
	snow.name = "BlizzardParticles"
	snow.position = Vector3(0, 18, -10)
	snow.amount = 280
	snow.lifetime = 5.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(48.0, 2.5, 48.0)
	pm.direction = Vector3(0.22, -1.0, 0.08)
	pm.spread = 22.0
	pm.initial_velocity_min = 2.2
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0, -0.5, 0)
	snow.process_material = pm
	var flake := BoxMesh.new()
	flake.size = Vector3(0.11, 0.11, 0.11)
	flake.material = CharacterModelBuilder.make_pbr_mat(Color("#e8f7ff"), 0.2, 0.0, false, Color("#cceeff"), 0.9)
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.draw_pass_1 = flake
	add_child(snow)

func _build_mountain_ring(rng: RandomNumberGenerator, snow_mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 2.4
	cone.bottom_radius = 18.0
	cone.height = 28.0
	cone.radial_segments = 6
	cone.material = snow_mat
	mm.mesh = cone
	var peak_count := 28
	mm.instance_count = peak_count
	for i in range(peak_count):
		var ang := (float(i) / float(peak_count)) * TAU
		var rad := rng.randf_range(92.0, 118.0)
		var sc := Vector3(rng.randf_range(0.85, 1.65), rng.randf_range(0.75, 1.9), rng.randf_range(0.85, 1.65))
		var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(sc)
		var pos := Vector3(cos(ang) * rad, 9.0 * sc.y - 4.0, sin(ang) * rad - 8.0)
		mm.set_instance_transform(i, Transform3D(basis, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "PerimeterMountains"
	mmi.multimesh = mm
	add_child(mmi)

	var walls := StaticBody3D.new()
	walls.name = "PerimeterArenaWalls"
	walls.collision_layer = CollisionLayers.ARENA_WALL
	walls.collision_mask = 0
	var wall_defs := [
		{"pos": Vector3(-82.5, 10.0, 0.0), "size": Vector3(1.2, 24.0, 166.2)},
		{"pos": Vector3(82.5, 10.0, 0.0), "size": Vector3(1.2, 24.0, 166.2)},
		{"pos": Vector3(0.0, 10.0, -82.5), "size": Vector3(166.2, 24.0, 1.2)},
		{"pos": Vector3(0.0, 10.0, 82.5), "size": Vector3(166.2, 24.0, 1.2)},
	]
	for i in range(wall_defs.size()):
		var wd: Dictionary = wall_defs[i]
		var col := CollisionShape3D.new()
		col.name = "Wall_%d" % i
		var bs := BoxShape3D.new()
		bs.size = wd["size"]
		col.shape = bs
		col.position = wd["pos"]
		walls.add_child(col)
	add_child(walls)

func _spawn_actors() -> void:
	_player = PlayerController.new()
	_player.position = Vector3(0.0, TerrainBuilder.get_height_at(0.0, 10.0) + 0.25, 10.0)
	_player.character_switched.connect(_on_character_switched)
	_player.attack_performed.connect(_on_player_attack)
	_player.auto_cam_changed.connect(func(on: bool):
		_show_move_toast("AUTO-CAM: %s" % ("ATTIVA" if on else "DISATTIVA"), 1.6)
	)
	add_child(_player)

	_buggy = NuclearBuggy.new()
	_buggy.position = Vector3(9.5, TerrainBuilder.get_height_at(9.5, 8.5) + 0.35, 8.5)
	_buggy.rotation_degrees = Vector3(0, 18, 0)
	add_child(_buggy)

func _on_character_switched(_char_id: String) -> void:
	_refresh_active_char_hud()

func _on_player_attack(char_id: String, move_info: Dictionary, origin: Vector3, forward: Vector3) -> void:
	var mname := str(move_info.get("name", ""))
	if not mname.is_empty():
		var slbl := str(move_info.get("step_label", ""))
		_show_move_toast(("» %s [%s]" % [mname.to_upper(), slbl]) if not slbl.is_empty() else ("» %s" % mname.to_upper()), 1.1)

	var proj_count := int(move_info.get("proj_count", 0))
	var dmg := float(move_info.get("dmg", 10.0))
	var reach := float(move_info.get("reach", 3.4))
	var vfx_kind := str(move_info.get("vfx_kind", "melee"))
	var fwd := Vector3(forward.x, 0.0, forward.z).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD

	if vfx_kind == "beam":
		var beam_col := Color("#d066ff") if char_id == "aledez" else Color("#4da8ff")
		var end_pos := origin + fwd * reach
		var space := get_world_3d().direct_space_state
		if space:
			var rq := PhysicsRayQueryParameters3D.create(origin, end_pos)
			rq.exclude = [_player.get_rid()]
			var rhit := space.intersect_ray(rq)
			if not rhit.is_empty():
				end_pos = rhit["position"]
				var col = rhit.get("collider")
				if col is RigidBody3D and col.has_method("take_damage"):
					col.call_deferred("take_damage", dmg * 1.4, fwd * 220.0 + Vector3(0, 30.0, 0))
		_spawn_muzzle_flash(origin, beam_col)
		VfxFactory.spawn_line_beam(self, _vfx_list, origin, end_pos, beam_col, 0.16, 0.30)
		_spawn_spark_burst(end_pos, beam_col, 14)
		# Colpisce Mokujin-X e prop fisici lungo il corridoio del raggio
		var seg := end_pos - origin
		var seg_len := maxf(0.1, seg.length())
		var seg_dir := seg / seg_len
		var mk_v := (_mokujin_pos + Vector3(0.0, 1.1, 0.0)) - origin
		var proj_t := clampf(mk_v.dot(seg_dir), 0.0, seg_len)
		if (origin + seg_dir * proj_t).distance_squared_to(_mokujin_pos + Vector3(0.0, 1.1, 0.0)) < 1.8 * 1.8:
			_hit_mokujin(char_id, dmg)
		for pp in get_tree().get_nodes_in_group("physics_props"):
			if is_instance_valid(pp) and pp is RigidBody3D:
				var pv := (pp as Node3D).global_position - origin
				var pt := clampf(pv.dot(seg_dir), 0.0, seg_len)
				if (origin + seg_dir * pt).distance_squared_to((pp as Node3D).global_position) < 1.5 * 1.5:
					if pp.has_method("take_damage"):
						pp.call_deferred("take_damage", dmg * 1.3, seg_dir * 200.0 + Vector3(0, 40.0, 0))
	elif vfx_kind == "quake_slam":
		var ground_c := Vector3(_player.global_position.x, TerrainBuilder.get_height_at(_player.global_position.x, _player.global_position.z) + 0.08, _player.global_position.z)
		_spawn_ring_vfx(ground_c, Color("#39ff6d"), reach * 1.25)
		_spawn_ring_vfx(ground_c + Vector3(0, 0.24, 0), Color("#a2ffbd"), reach * 0.78)
		VfxFactory.spawn_bone_pillars(self, _vfx_list, ground_c, fwd, Color("#39ff6d"), 5)
		_spawn_spark_burst(ground_c + fwd * 1.6 + Vector3(0, 0.5, 0), Color("#66ff33"), 14)
		_resolve_melee_world_hit(origin, fwd, reach, dmg, char_id)
	elif vfx_kind == "seal_implosion":
		var sc := _player.global_position + fwd * 2.8
		sc.y = TerrainBuilder.get_height_at(sc.x, sc.z) + 0.04
		VfxFactory.spawn_occult_seal(self, _vfx_list, sc, Color("#b466ff"), 2.8, _vfx_pool)
		_spawn_spark_burst(sc + Vector3(0, 0.8, 0), Color("#4da8ff"), 12)
		if sc.distance_squared_to(_mokujin_pos) < 3.8 * 3.8:
			_hit_mokujin(char_id, dmg)
		for pp in get_tree().get_nodes_in_group("physics_props"):
			if is_instance_valid(pp) and pp is RigidBody3D:
				var rb := pp as RigidBody3D
				var d := rb.global_position - sc
				if d.length_squared() < 4.5 * 4.5:
					var dir_in := -d.normalized()
					if rb.has_method("take_damage"):
						rb.call_deferred("take_damage", dmg, dir_in * 140.0 + Vector3(0, 90.0, 0))
					else:
						rb.apply_central_impulse(dir_in * 10.0 + Vector3(0, 5.0, 0))
	elif (char_id == "aledez" or vfx_kind == "bolt") and proj_count > 0:
		_spawn_muzzle_flash(origin, Color("#d066ff"))
		for pi in range(proj_count):
			var spread := (float(pi) - float(proj_count - 1) * 0.5) * 0.11
			var dir := forward.rotated(Vector3.UP, spread).normalized()
			_spawn_energy_bolt(origin + dir * 0.35, dir, Color("#d066ff"), 30.0, dmg, pi == 0)
	elif char_id == "manuelito" and proj_count > 0:
		_spawn_muzzle_flash(origin, Color("#4da8ff"))
		for pi in range(proj_count):
			var spread := (float(pi) - float(proj_count - 1) * 0.5) * 0.16
			var dir := forward.rotated(Vector3.UP, spread).normalized()
			_spawn_energy_bolt(origin + dir * 0.4, dir, Color("#4da8ff"), 24.0, dmg, pi == 0)
	elif vfx_kind == "occult_wave":
		var wc := origin - Vector3(0.0, 0.55, 0.0) + fwd * 1.4
		_spawn_ring_vfx(wc, Color("#4da8ff"), reach * 1.3)
		_spawn_spark_burst(wc + Vector3(0, 0.4, 0), Color("#b466ff"), 10)
		_resolve_melee_world_hit(origin, fwd, reach, dmg, char_id)
	else:
		var ring_col := Color("#66ff33") if char_id == "sansqlv" else (Color("#ff8a24") if char_id == "nastysean" else (Color("#4da8ff") if char_id == "manuelito" else Color("#d066ff")))
		_spawn_ring_vfx(origin - Vector3(0.0, 0.75, 0.0), ring_col, reach * 1.15)
		_resolve_melee_world_hit(origin, fwd, reach, dmg, char_id)

func _spawn_muzzle_flash(pos: Vector3, col: Color) -> void:
	if _vfx_pool != null:
		_vfx_pool.spawn_muzzle_flash(_vfx_list, pos, col)
	else:
		VfxFactory.spawn_muzzle_flash(self, _vfx_list, pos, col)

func _spawn_energy_bolt(pos: Vector3, dir: Vector3, col: Color, speed: float, dmg: float, with_light: bool = true) -> void:
	var bolt := VfxFactory.spawn_bolt_node(self, pos, dir, col, with_light)
	_projectiles.append({
		"node": bolt, "vel": dir * speed, "life": 2.0,
		"col": col, "dmg": dmg, "char_id": _player.active_char_id,
	})

func _spawn_ring_vfx(pos: Vector3, col: Color, target_scale: float) -> void:
	if _vfx_pool != null:
		_vfx_pool.spawn_ring(_vfx_list, pos, col, target_scale, 0.38, 4.4)
	else:
		VfxFactory.spawn_ring(self, _vfx_list, pos, col, target_scale, 0.38, 4.4)

func _spawn_spark_burst(pos: Vector3, col: Color, count: int = 8) -> void:
	var eff_count := maxi(3, count / 2) if GameState.reduce_flash_enabled else count
	if _vfx_pool != null:
		_vfx_pool.emit_particles("sparks", pos, col, eff_count)
	else:
		VfxFactory.spawn_spark_burst(self, _vfx_list, pos, col, eff_count, 0.42, false, true)

func _resolve_melee_world_hit(origin: Vector3, forward: Vector3, reach: float, dmg: float, char_id: String) -> void:
	if origin.distance_squared_to(_mokujin_pos + Vector3(0, 1.0, 0)) < (reach + 1.1) * (reach + 1.1):
		_hit_mokujin(char_id, dmg)
	var space := get_world_3d().direct_space_state
	if space:
		var q := PhysicsShapeQueryParameters3D.new()
		var sph := SphereShape3D.new()
		sph.radius = reach * 0.9
		q.shape = sph
		q.transform = Transform3D(Basis.IDENTITY, origin + forward * 0.85)
		q.exclude = [_player.get_rid()]
		var hits := space.intersect_shape(q, 16)
		for h in hits:
			var col = h.get("collider")
			if col is RigidBody3D:
				var rb := col as RigidBody3D
				var push := (rb.global_position - origin)
				push.y = 0.4
				if rb.has_method("take_damage"):
					rb.call_deferred("take_damage", dmg, push.normalized() * 160.0)
				else:
					rb.apply_central_impulse(push.normalized() * 14.0)

func _hit_mokujin(char_id: String, _dmg: float) -> void:
	_combo_count += 1
	_combo_decay = 2.6
	_mokujin_hit_timer = 0.28
	GameState.record_char_hit(char_id, 1)
	GameState.register_combo(_combo_count)
	AudioManager.play_sfx("fatality" if _combo_count >= 5 else "hit")
	_spawn_spark_burst(_mokujin_pos + Vector3(0, 1.2, 0), Color("#ff182e") if GameState.gore_enabled else Color("#66ff33"), 12 if _combo_count >= 5 else 7)
	if _combo_lbl:
		_combo_lbl.visible = true
		_combo_lbl.text = ("%d HIT COMBO!\nBRUTAL!" % _combo_count) if _combo_count >= 5 else ("%d HIT COMBO!" % _combo_count)
		if is_inside_tree():
			if _combo_tween != null and _combo_tween.is_valid():
				_combo_tween.kill()
			_combo_lbl.pivot_offset = _combo_lbl.size * 0.5
			_combo_lbl.scale = Vector2(1.22, 1.22)
			_combo_tween = create_tween()
			_combo_tween.tween_property(_combo_lbl, "scale", Vector2.ONE, 0.14)

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HubHud"
	add_child(canvas)

	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://shaders/vignette_grade.gdshader")
	vig.material = vmat
	canvas.add_child(vig)

	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.theme = UiThemeFactory.create_terminal_theme()
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_hud_root)

	var tl := PanelContainer.new()
	tl.position = Vector2(20, 18)
	tl.custom_minimum_size = Vector2(390, 0)
	tl.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1))
	_hud_root.add_child(tl)
	UiThemeFactory.add_corner_brackets(tl, UiThemeFactory.COL_ACCENT, 18.0, 1.2)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 6)
	tl.add_child(tl_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	tl_vb.add_child(hdr)
	_active_char_lbl = Label.new()
	_active_char_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_char_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_font_size(_active_char_lbl, 17, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_active_char_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	hdr.add_child(_active_char_lbl)

	var pt_chip := PanelContainer.new()
	pt_chip.add_theme_stylebox_override("panel", UiThemeFactory.make_capsule_chip_style(Color(1.0, 1.0, 1.0, 0.12), Color(1.0, 1.0, 1.0, 0.22)))
	hdr.add_child(pt_chip)
	_points_lbl = Label.new()
	_points_lbl.text = "PT COMBO: %d" % GameState.combo_points
	UiThemeFactory.apply_caption(_points_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_points_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	pt_chip.add_child(_points_lbl)

	_rank_lbl = Label.new()
	_rank_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rank_lbl.text = "RANK: %s  •  KARMA: %s" % [GameState.rank, GameState.karma_label]
	UiThemeFactory.apply_caption(_rank_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_rank_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	tl_vb.add_child(_rank_lbl)

	_energy_bar = UiThemeFactory.SegmentedBar.new(16, UiThemeFactory.COL_ACCENT, Vector2(340, 12))
	_energy_bar.ratio = 1.0
	tl_vb.add_child(_energy_bar)

	_ability_hint_lbl = Label.new()
	_ability_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_ability_hint_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_ability_hint_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	tl_vb.add_child(_ability_hint_lbl)

	var seg_wrap := PanelContainer.new()
	var seg_sb := UiThemeFactory.make_capsule_chip_style(Color(0.02, 0.03, 0.05, 0.56), Color(1.0, 1.0, 1.0, 0.14))
	seg_sb.content_margin_left = 4
	seg_sb.content_margin_right = 4
	seg_sb.content_margin_top = 4
	seg_sb.content_margin_bottom = 4
	seg_wrap.add_theme_stylebox_override("panel", seg_sb)
	tl_vb.add_child(seg_wrap)
	var party_row := HBoxContainer.new()
	party_row.add_theme_constant_override("separation", 4)
	seg_wrap.add_child(party_row)
	for i in range(GameDatabase.PLAYABLE_PROLOGUE_IDS.size()):
		var cid := GameDatabase.PLAYABLE_PROLOGUE_IDS[i]
		var ch := GameDatabase.get_character(cid)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = "%d %s" % [i + 1, str(ch["name"]).split(" ")[0]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_party_btn_pressed.bind(cid))
		UiThemeFactory.apply_label(btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		party_row.add_child(btn)
		_party_btns[cid] = btn

	var tr := PanelContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -380
	tr.offset_right = -20
	tr.offset_top = 18
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.grow_vertical = Control.GROW_DIRECTION_END
	tr.custom_minimum_size = Vector2(360, 0)
	tr.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1))
	_hud_root.add_child(tr)
	UiThemeFactory.add_corner_brackets(tr, UiThemeFactory.COL_CYAN, 18.0, 1.2)

	var tr_vb := VBoxContainer.new()
	tr_vb.add_theme_constant_override("separation", 6)
	tr.add_child(tr_vb)

	var tr_hdr := HBoxContainer.new()
	tr_vb.add_child(tr_hdr)
	var tr_title := Label.new()
	tr_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tr_title.text = "NUOVO MONDO"
	UiThemeFactory.apply_label(tr_title, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	tr_title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	tr_hdr.add_child(tr_title)
	tr_hdr.add_child(UiThemeFactory.make_status_pill("VALLE v1.1", UiThemeFactory.COL_CYAN))

	_beacon_bar = UiThemeFactory.SegmentedBar.new(12, UiThemeFactory.COL_ACCENT, Vector2(320, 12))
	_beacon_bar.ratio = float(GameState.beacons_activated.size()) / 3.0
	tr_vb.add_child(_beacon_bar)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_status_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_status_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	tr_vb.add_child(_status_lbl)

	_compass_lbl = Label.new()
	_compass_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compass_lbl.text = "RADAR: INIZIALIZZAZIONE..."
	UiThemeFactory.apply_caption(_compass_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_compass_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	tr_vb.add_child(_compass_lbl)

	_device_lbl = Label.new()
	_device_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_device_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_device_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	tr_vb.add_child(_device_lbl)

	_combo_lbl = Label.new()
	_combo_lbl.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_combo_lbl.offset_left = -360
	_combo_lbl.offset_right = -26
	_combo_lbl.offset_top = -40
	_combo_lbl.offset_bottom = 40
	_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiThemeFactory.style_combo_label(_combo_lbl, 34, UiThemeFactory.COL_DANGER)
	_combo_lbl.visible = false
	_hud_root.add_child(_combo_lbl)

	# Dynamic Island move/status pill (top-center)
	var island := PanelContainer.new()
	island.name = "DynamicIslandToast"
	island.set_anchors_preset(Control.PRESET_CENTER_TOP)
	island.offset_left = -200
	island.offset_right = 200
	island.offset_top = 18
	island.grow_horizontal = Control.GROW_DIRECTION_BOTH
	island.grow_vertical = Control.GROW_DIRECTION_END
	island.custom_minimum_size = Vector2(380, 0)
	island.add_theme_stylebox_override("panel", UiThemeFactory.make_dynamic_island_style(UiThemeFactory.COL_ACCENT))
	island.visible = false
	island.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(island)
	_move_toast_lbl = Label.new()
	_move_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_move_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_move_toast_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_move_toast_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	island.add_child(_move_toast_lbl)
	_move_toast_lbl.set_meta("island_panel", island)

	var speed_pill := PanelContainer.new()
	speed_pill.name = "SpeedometerPill"
	speed_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_pill.offset_left = -330
	speed_pill.offset_right = -22
	speed_pill.offset_bottom = -20
	speed_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	speed_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	speed_pill.custom_minimum_size = Vector2(280, 0)
	speed_pill.add_theme_stylebox_override("panel", UiThemeFactory.make_dynamic_island_style(UiThemeFactory.COL_WARN))
	speed_pill.visible = false
	_hud_root.add_child(speed_pill)
	_speed_lbl = Label.new()
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_subheading(_speed_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_speed_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	_speed_lbl.visible = false
	speed_pill.add_child(_speed_lbl)
	_speed_lbl.set_meta("speed_pill", speed_pill)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -300
	_prompt_panel.offset_right = 300
	_prompt_panel.offset_bottom = -40
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.custom_minimum_size = Vector2(560, 0)
	_prompt_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dynamic_island_style(UiThemeFactory.COL_ACCENT))
	_prompt_panel.visible = false
	_hud_root.add_child(_prompt_panel)
	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_prompt_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_prompt_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_prompt_panel.add_child(_prompt_lbl)

	_overlay_layer = Control.new()
	_overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.visible = false
	_hud_root.add_child(_overlay_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -450
	panel.offset_right = 450
	panel.offset_top = -265
	panel.offset_bottom = 265
	panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1))
	_overlay_layer.add_child(panel)
	UiThemeFactory.add_corner_brackets(panel, UiThemeFactory.COL_ACCENT, 22.0, 1.2)

	var ov_vb := VBoxContainer.new()
	ov_vb.add_theme_constant_override("separation", 10)
	panel.add_child(ov_vb)

	var ov_hdr := HBoxContainer.new()
	ov_hdr.add_theme_constant_override("separation", 10)
	ov_vb.add_child(ov_hdr)
	var tag_p := UiThemeFactory.make_dossier_tag("BUNKER FILE")
	_overlay_tag = tag_p.get_child(0) as Label
	ov_hdr.add_child(tag_p)
	_overlay_title = Label.new()
	_overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_heading(_overlay_title)
	_overlay_title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	ov_hdr.add_child(_overlay_title)
	_overlay_close_btn = Button.new()
	_overlay_close_btn.text = "CHIUDI"
	_overlay_close_btn.pressed.connect(_close_overlay)
	ov_hdr.add_child(_overlay_close_btn)

	_overlay_scroll = ScrollContainer.new()
	_overlay_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ov_vb.add_child(_overlay_scroll)
	_overlay_body = VBoxContainer.new()
	_overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_body.add_theme_constant_override("separation", 8)
	_overlay_scroll.add_child(_overlay_body)

	_log_overlay = NotificationLogOverlay.new()
	_log_overlay.closed.connect(_on_log_overlay_closed)
	_hud_root.add_child(_log_overlay)

func _show_move_toast(text: String, dur: float = 1.6, category: String = "world") -> void:
	GameState.log_notification(text, category, "NuovoMondoHub")
	if _move_toast_lbl:
		var eff_dur: float = GameState.get_scaled_notification_duration(dur)
		_move_toast_sticky = eff_dur < 0.0
		_move_toast_lbl.text = ("%s  [B: Chiudi]" % text) if _move_toast_sticky else text
		_move_toast_lbl.visible = true
		if _move_toast_lbl.has_meta("island_panel"):
			var ip: PanelContainer = _move_toast_lbl.get_meta("island_panel")
			if is_instance_valid(ip):
				ip.visible = true
		_move_toast_timer = 0.0 if _move_toast_sticky else eff_dur

func _dismiss_move_toast() -> void:
	_move_toast_sticky = false
	_move_toast_timer = 0.0
	if _move_toast_lbl:
		_move_toast_lbl.visible = false
		if _move_toast_lbl.has_meta("island_panel"):
			var ip: PanelContainer = _move_toast_lbl.get_meta("island_panel")
			if is_instance_valid(ip):
				ip.visible = false

func toggle_notification_log(force_state: Variant = null) -> void:
	if _log_overlay == null:
		return
	var next: bool = (not _log_overlay.visible) if force_state == null else bool(force_state)
	if next:
		if _overlay_layer != null and _overlay_layer.visible:
			_overlay_layer.visible = false
			_overlay_kind = ""
			_overlay_focus_scope.close(false)
		_paused = true
		if _player != null:
			_player.movement_locked = true
		_log_overlay.open_log()
	else:
		_log_overlay.close_log()

func _on_log_overlay_closed() -> void:
	if _overlay_layer == null or not _overlay_layer.visible:
		_paused = false
		if _player != null:
			_player.movement_locked = _in_vehicle

func _refresh_all_hud() -> void:
	_refresh_active_char_hud()
	_refresh_status()
	if _device_lbl:
		_device_lbl.text = InputPromptManager.get_compact_device_hint()
	if _overlay_layer and _overlay_layer.visible:
		if _overlay_kind == "movelist":
			_show_movelist()
		elif _overlay_kind == "help":
			_show_help()

func _refresh_active_char_hud() -> void:
	if not _player or not _active_char_lbl:
		return
	var cid := _player.active_char_id
	var ch := GameDatabase.get_character(cid)
	if ch.is_empty():
		return
	var acc: Color = ch.get("accent_color", UiThemeFactory.COL_ACCENT)
	_active_char_lbl.text = "%s  ·  %s" % [ch["name"], ch["role"]]
	_ability_hint_lbl.text = InputPromptManager.format_tokens("%s  •  %s" % [str(ch["ability_name"]), str(ch["ability_hint"])])
	if _energy_bar:
		_energy_bar.fill_color = acc
		_energy_bar.queue_redraw()
	for k in _party_btns.keys():
		var b: Button = _party_btns[k]
		var sel: bool = str(k) == cid
		if sel:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(acc, acc, 1))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT_DARK)
		else:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 0.06), 1))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)

func _refresh_status() -> void:
	if _beacon_bar:
		_beacon_bar.ratio = float(GameState.beacons_activated.size()) / 3.0
	if _status_lbl:
		_status_lbl.text = InputPromptManager.format_tokens(
			"RADIO-FARI: %d/3  •  {MOVELIST} Lista Mosse\n{HELP} Comandi  {INTERACT} Buggy/Fari  {PAUSE} Pausa" % GameState.beacons_activated.size()
		)

func _clear_overlay() -> void:
	for c in _overlay_body.get_children():
		c.queue_free()

func _on_party_btn_pressed(char_id: String) -> void:
	if _paused or _in_vehicle or _player == null:
		return
	if _overlay_layer != null and _overlay_layer.visible:
		return
	_player.switch_character(char_id)

func _close_overlay() -> void:
	_overlay_layer.visible = false
	_overlay_kind = ""
	_paused = false
	_player.movement_locked = _in_vehicle
	if _buggy != null:
		_buggy.movement_locked = false
	_overlay_focus_scope.close(true)

func _open_overlay_focus() -> void:
	_overlay_focus_scope.set_scroll_container(_overlay_scroll)
	_overlay_focus_scope.open(_overlay_layer, null, _overlay_close_btn, [], _overlay_body)

func _toggle_pause() -> void:
	if _overlay_layer.visible:
		_close_overlay()
		return
	_clear_overlay()
	_overlay_kind = "pause"
	_paused = true
	_player.movement_locked = true
	if _buggy != null:
		_buggy.movement_locked = true
	_overlay_tag.text = "IMPOSTAZIONI"
	_overlay_title.text = "~NUOVO MONDO~ — PAUSA"
	for t in [
		{"key": "auto_camera", "label": "Auto-Cam Fluida (Consigliata)", "val": GameState.auto_camera},
		{"key": "bloom_enabled", "label": "HDR Glow / Bloom", "val": GameState.bloom_enabled},
		{"key": "ssao_enabled", "label": "SSAO", "val": GameState.ssao_enabled},
		{"key": "volumetric_fog_enabled", "label": "Nebbia Volumetrica", "val": GameState.volumetric_fog_enabled},
		{"key": "outline_enabled", "label": "Contorni 3D Stilizzati", "val": GameState.outline_enabled},
	]:
		var chk := CheckButton.new()
		chk.text = t["label"]
		chk.button_pressed = t["val"]
		chk.toggled.connect(func(v: bool): GameState.set_setting(t["key"], v))
		_overlay_body.add_child(chk)
	var dur_row := HBoxContainer.new()
	dur_row.add_theme_constant_override("separation", 10)
	_overlay_body.add_child(dur_row)
	var dur_lbl := Label.new()
	dur_lbl.text = "Durata Notifiche / Banner:"
	dur_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_label(dur_lbl)
	dur_row.add_child(dur_lbl)
	var dur_opt := OptionButton.new()
	dur_opt.custom_minimum_size = Vector2(260, 30)
	var sel_idx: int = 0
	for i in range(GameState.NOTIFICATION_DURATION_OPTIONS.size()):
		var sc: float = GameState.NOTIFICATION_DURATION_OPTIONS[i]
		dur_opt.add_item(GameState.get_notification_duration_label(sc), i)
		if is_equal_approx(GameState.notification_duration_scale, sc):
			sel_idx = i
	dur_opt.select(sel_idx)
	dur_opt.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < GameState.NOTIFICATION_DURATION_OPTIONS.size():
			GameState.set_setting("notification_duration_scale", GameState.NOTIFICATION_DURATION_OPTIONS[idx])
	)
	dur_row.add_child(dur_opt)
	var log_btn := Button.new()
	log_btn.name = "PauseNotificationLogBtn"
	log_btn.text = "REGISTRO NOTIFICHE E COMBATTIMENTO [N]"
	log_btn.pressed.connect(func() -> void: toggle_notification_log(true))
	_overlay_body.add_child(log_btn)
	var resume := Button.new()
	resume.text = "RIPRENDI"
	resume.pressed.connect(_close_overlay)
	_overlay_body.add_child(resume)
	var back := Button.new()
	back.text = "TORNA AL TERMINALE"
	back.pressed.connect(_return_to_hub)
	_overlay_body.add_child(back)
	_overlay_layer.visible = true
	_open_overlay_focus()

func _return_to_hub() -> void:
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("return_to_hub", "nuovo_mondo")
	elif get_tree() != null:
		get_tree().change_scene_to_file(TITLE_SCENE_PATH)

func _go_to_scene(scene_path: String, destination_title: String = "") -> void:
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("go_to_scene_async", scene_path, true, "", destination_title)
	elif get_tree() != null:
		get_tree().change_scene_to_file(scene_path)

func _show_movelist() -> void:
	_clear_overlay()
	_overlay_kind = "movelist"
	_player.movement_locked = true
	if _buggy != null:
		_buggy.movement_locked = true
	var cid := _player.active_char_id
	var ch := GameDatabase.get_character(cid)
	_overlay_tag.text = InputPromptManager.get_device_label()
	_overlay_title.text = "LISTA MOSSE & COMBO — %s" % str(ch.get("name", "")).to_upper()
	var hdr := Label.new()
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr.text = "Punti Combo disponibili: %d  |  Spara ai barili o colpisci Mokujin-X nel poligono a Est per guadagnare punti!" % GameState.combo_points
	hdr.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	_overlay_body.add_child(hdr)

	for combo in CombatDatabase.get_combos_for_character(cid):
		var combo_id := str(combo["id"])
		var unlocked := GameState.is_combo_unlocked(combo_id)
		var cost := int(combo.get("cost", 0))
		var card := PanelContainer.new()
		var card_bg := Color(0.10, 0.16, 0.14, 0.86) if unlocked else Color(0.08, 0.10, 0.14, 0.78)
		card.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT if unlocked else Color(1.0, 1.0, 1.0, 0.16), card_bg, 1))
		_overlay_body.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		row.add_child(vb)
		var thdr := HBoxContainer.new()
		thdr.add_theme_constant_override("separation", 8)
		vb.add_child(thdr)
		thdr.add_child(UiThemeFactory.make_status_pill(str(combo.get("tier", "BASE")), UiThemeFactory.COL_CYAN if unlocked else UiThemeFactory.COL_WARN))
		var t_lbl := Label.new()
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.text = str(combo["name"])
		UiThemeFactory.apply_body(t_lbl)
		t_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT if unlocked else UiThemeFactory.COL_DOSSIER)
		thdr.add_child(t_lbl)
		var c_lbl := Label.new()
		c_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c_lbl.text = "%s  •  DMG %.0f" % [InputPromptManager.format_steps(combo.get("steps", [])), float(combo.get("dmg", 0.0))]
		UiThemeFactory.apply_label(c_lbl)
		c_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if unlocked else UiThemeFactory.COL_MUTED)
		vb.add_child(c_lbl)
		var d_lbl := Label.new()
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.text = str(combo.get("desc", ""))
		d_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		UiThemeFactory.apply_caption(d_lbl)
		vb.add_child(d_lbl)
		if not unlocked:
			var ub := Button.new()
			ub.text = "SBLOCCA (%d PT)" % cost
			ub.disabled = GameState.combo_points < cost
			ub.pressed.connect(func():
				if GameState.unlock_combo(combo_id, true):
					AudioManager.play_sfx("relay_on")
					_show_move_toast("SBLOCCATA: %s!" % str(combo["name"]), 2.0)
					_show_movelist()
			)
			row.add_child(ub)
	_overlay_layer.visible = true
	_open_overlay_focus()

func _show_help() -> void:
	_clear_overlay()
	_overlay_kind = "help"
	_player.movement_locked = true
	if _buggy != null:
		_buggy.movement_locked = true
	_overlay_tag.text = InputPromptManager.get_device_label()
	_overlay_title.text = "COMANDI — ~NUOVO MONDO~"
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = InputPromptManager.format_tokens(
		"• {MOVE}: Movimento   • {JUMP}: Salto\n"
		+ "• [1-4] / {SWITCH_NEXT}: Switch Personaggi\n"
		+ "• {LIGHT}: Attacco Leggero / Sparo Plasma (AleDez)\n"
		+ "• {HEAVY}: Attacco Pesante / Finisher Combo\n"
		+ "• {DASH}: Scatto rapido\n"
		+ "• {CAM_HOLD} o {CAM_ROT}: Ruota camera (tasto dedicato)\n"
		+ "• {AUTO_CAM}: Attiva/Disattiva Auto-Cam\n"
		+ "• {INTERACT}: Radio-Fari, Buggy, Bunker, Torneo, Jukebox\n"
		+ "• {MOVELIST}: Lista Mosse & Combo sbloccabili"
	)
	_overlay_body.add_child(l)
	_overlay_layer.visible = true
	_open_overlay_focus()

func _find_safe_dismount_position() -> Vector3:
	var bpos: Vector3 = _buggy.global_position
	var bx: Vector3 = _buggy.transform.basis.x
	var bz: Vector3 = _buggy.transform.basis.z
	var offsets: Array[Vector3] = [
		bx * 3.0,
		-bx * 3.0,
		bz * 3.6,
		-bz * 3.6,
		(bx + bz).normalized() * 3.4,
		(-bx + bz).normalized() * 3.4,
	]
	var world := get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null
	var exclude: Array[RID] = [_buggy.get_rid(), _player.get_rid()]
	var mask: int = CollisionLayers.WORLD | CollisionLayers.ARENA_WALL | CollisionLayers.DESTRUCTIBLES
	var origin_ray: Vector3 = bpos + Vector3(0.0, 1.1, 0.0)
	for off in offsets:
		var raw: Vector3 = bpos + off
		var ground_y: float = TerrainBuilder.get_height_at(raw.x, raw.z)
		if absf(ground_y - bpos.y) > 3.5:
			continue
		var candidate := Vector3(raw.x, ground_y + 0.15, raw.z)
		if space != null:
			var q_lat := PhysicsRayQueryParameters3D.create(origin_ray, Vector3(raw.x, ground_y + 1.1, raw.z), mask, exclude)
			if not space.intersect_ray(q_lat).is_empty():
				continue
			var q_head := PhysicsRayQueryParameters3D.create(Vector3(raw.x, ground_y + 0.35, raw.z), Vector3(raw.x, ground_y + 1.85, raw.z), mask, exclude)
			if not space.intersect_ray(q_head).is_empty():
				continue
		return candidate
	return bpos + Vector3(0.0, 2.4, 0.0)

func _toggle_vehicle() -> void:
	_in_vehicle = not _in_vehicle
	_buggy.set_driven(_in_vehicle)
	_player.visible = not _in_vehicle
	_player.movement_locked = _in_vehicle
	var pcam := _player.get_node_or_null("CameraPivot/PlayerCameraSpring/PlayerCamera") as Camera3D
	if pcam:
		pcam.current = not _in_vehicle
	if not _in_vehicle:
		_player.velocity = Vector3.ZERO
		_player.global_position = _find_safe_dismount_position()
	_speed_lbl.visible = _in_vehicle
	if _speed_lbl.has_meta("speed_pill"):
		var sp: PanelContainer = _speed_lbl.get_meta("speed_pill")
		if is_instance_valid(sp):
			sp.visible = _in_vehicle
	_last_speed_kmh = -1
	AudioManager.play_sfx("switch")

func _update_compass(focus_pos: Vector3) -> void:
	if _compass_lbl == null:
		return
	var best_name := ""
	var best_vec := Vector3.ZERO
	var best_d2 := 9999999.0
	for bt in _beacon_targets:
		var bid := str(bt["id"])
		if GameState.beacons_activated.has(bid):
			continue
		var bp: Vector3 = bt["pos"]
		var d2 := Vector2(bp.x - focus_pos.x, bp.z - focus_pos.z).length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best_name = str(bt["name"]).to_upper()
			best_vec = bp - focus_pos
	var text := ""
	if best_name.is_empty():
		var cit_vec := Vector3(0.0, 0.0, -78.0) - focus_pos
		var cd := int(roundf(Vector2(cit_vec.x, cit_vec.z).length()))
		text = "RADAR: TUTTI I FARI ATTIVI • CITTADELLA %dm [N]" % cd
	else:
		var dist := int(roundf(sqrt(best_d2)))
		var ang := atan2(best_vec.x, -best_vec.z)
		var dirs := ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
		var idx := int(roundf(ang / (PI * 0.25))) % 8
		if idx < 0:
			idx += 8
		text = "RADAR: %s • %dm [%s]" % [best_name, dist, dirs[idx]]
	if text != _last_compass_text:
		_last_compass_text = text
		_compass_lbl.text = text

func _process(delta: float) -> void:
	if _paused or (_log_overlay != null and _log_overlay.visible):
		return
	_time_acc += delta
	var focus_pos: Vector3 = _buggy.global_position if _in_vehicle else _player.global_position

	if not _move_toast_sticky and _move_toast_timer > 0.0:
		_move_toast_timer -= delta
		if _move_toast_timer <= 0.0:
			_move_toast_timer = 0.0
			_dismiss_move_toast()

	for fl_info in _flicker_lights:
		var fl: OmniLight3D = fl_info["light"]
		if is_instance_valid(fl) and fl.global_position.distance_squared_to(focus_pos) < 55.0 * 55.0:
			fl.light_energy = float(fl_info["base"]) + sin(_time_acc * 7.5 + float(fl_info["phase"])) * 0.6

	if _mokujin_rig and (_mokujin_hit_timer > 0.0 or focus_pos.distance_squared_to(_mokujin_pos) < 42.0 * 42.0):
		if _mokujin_hit_timer > 0.0:
			_mokujin_hit_timer -= delta
			CharacterModelBuilder.animate_rig(_mokujin_rig, "hit", _time_acc, "grappler", 0.5, delta)
		else:
			CharacterModelBuilder.animate_rig(_mokujin_rig, "idle", _time_acc, "grappler", 0.5, delta)
	if _combo_decay > 0.0:
		_combo_decay -= delta
		if _combo_decay <= 0.0:
			_combo_count = 0
			if _combo_lbl:
				_combo_lbl.visible = false

	var space := get_world_3d().direct_space_state
	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		p["life"] = float(p["life"]) - delta
		var n: Node3D = p["node"]
		if is_instance_valid(n):
			var prev_pos: Vector3 = n.global_position
			var p_vel: Vector3 = p["vel"]
			var next_pos: Vector3 = prev_pos + p_vel * delta
			var hit_something := false
			if next_pos.distance_squared_to(_mokujin_pos + Vector3(0.0, 1.1, 0.0)) < 1.9:
				_hit_mokujin(str(p.get("char_id", "aledez")), float(p.get("dmg", 10.0)))
				_spawn_spark_burst(next_pos, p["col"], 10)
				hit_something = true
			elif space:
				var rq := PhysicsRayQueryParameters3D.create(prev_pos, next_pos)
				rq.exclude = [_player.get_rid()]
				var rhit := space.intersect_ray(rq)
				if not rhit.is_empty():
					var hpos: Vector3 = rhit["position"]
					_spawn_spark_burst(hpos, p["col"], 9)
					var col = rhit.get("collider")
					if col is RigidBody3D:
						var rb := col as RigidBody3D
						if rb.has_method("take_damage"):
							rb.call_deferred("take_damage", float(p.get("dmg", 18.0)), p_vel.normalized() * 180.0 + Vector3(0, 20.0, 0))
						else:
							rb.apply_central_impulse(p_vel.normalized() * 14.0 + Vector3(0, 2.0, 0))
							if rb.has_meta("explosive") and rb.has_method("trigger_explode"):
								rb.call_deferred("trigger_explode")
					hit_something = true
			if hit_something:
				p["life"] = 0.0
			else:
				n.global_position = next_pos
		if float(p["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_projectiles.remove_at(i)

	for i in range(_vfx_list.size() - 1, -1, -1):
		var v: Dictionary = _vfx_list[i]
		var kind := str(v.get("kind", "spark"))
		var n: Node = v["node"]
		var is_pooled := bool(v.get("pooled", false))
		if is_pooled and (not is_instance_valid(n) or int(n.get_meta("pool_gen", -1)) != int(v.get("pool_gen", -2))):
			var stale_last := _vfx_list.size() - 1
			if i != stale_last:
				_vfx_list[i] = _vfx_list[stale_last]
			_vfx_list.pop_back()
			continue
		var expired := false
		if kind == "spark":
			v["life"] = float(v["life"]) - delta
			var vel: Vector3 = v["vel"]
			vel.y -= 16.0 * delta
			v["vel"] = vel
			if is_instance_valid(n):
				(n as Node3D).position += vel * delta
			expired = float(v["life"]) <= 0.0
		elif kind == "flash":
			v["t"] = float(v["t"]) + delta
			var prog := clampf(float(v["t"]) / float(v["dur"]), 0.0, 1.0)
			if is_instance_valid(n) and n is OmniLight3D:
				var base_e := float(v.get("base_energy", 8.5 * (0.22 if GameState.reduce_flash_enabled else 1.0)))
				(n as OmniLight3D).light_energy = lerpf(base_e, 0.0, prog)
			expired = prog >= 1.0
		elif kind == "beam":
			v["t"] = float(v["t"]) + delta
			var prog := clampf(float(v["t"]) / float(v["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var br := float(v.get("base_r", 0.14)) * lerpf(1.0, 0.08, prog)
				(n as Node3D).scale = Vector3(br, float(v.get("base_len", 1.0)), br)
			expired = prog >= 1.0
		elif kind == "pillar":
			v["t"] = float(v["t"]) + delta
			var prog := clampf(float(v["t"]) / float(v["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var sy := sin(prog * PI) * float(v.get("target", 1.35))
				(n as Node3D).scale = Vector3(1.0, maxf(0.08, sy), 1.0)
			expired = prog >= 1.0
		else:
			v["t"] = float(v["t"]) + delta
			var prog := clampf(float(v["t"]) / float(v["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var s := lerpf(0.32, float(v["target"]), prog)
				(n as Node3D).scale = Vector3(s, s, s)
			expired = prog >= 1.0
		if expired:
			if is_pooled:
				if is_instance_valid(n):
					if _vfx_pool != null:
						_vfx_pool.release_node(n)
					elif n is Node3D:
						(n as Node3D).visible = false
			elif is_instance_valid(n):
				n.queue_free()
			var last_idx := _vfx_list.size() - 1
			if i != last_idx:
				_vfx_list[i] = _vfx_list[last_idx]
			_vfx_list.pop_back()

	_interact_timer -= delta
	var do_scan := _interact_timer <= 0.0
	if do_scan:
		_interact_timer = 0.08
		_update_compass(focus_pos)

	if _in_vehicle:
		var kmh := _buggy.get_speed_kmh()
		if kmh != _last_speed_kmh:
			_last_speed_kmh = kmh
			_speed_lbl.text = InputPromptManager.format_tokens("%d KM/H  {DASH} Boost  {INTERACT} Scendi" % kmh)
		_prompt_panel.visible = false
		return

	if not do_scan:
		return

	var best: Dictionary = {}
	var best_d2 := 999999.0
	if _player.global_position.distance_squared_to(_buggy.global_position) < 4.8 * 4.8:
		best = {"type": "buggy", "prompt": "{INTERACT} Guida Buggy Corazzato — Slug Interceptor"}
	else:
		for item in _interactables:
			if item["type"] == "beacon" and GameState.beacons_activated.has(item["beacon_id"]):
				continue
			var r := float(item["radius"])
			var d2: float = _player.global_position.distance_squared_to(item["pos"])
			if d2 < r * r and d2 < best_d2:
				best = item
				best_d2 = d2
	_active_interactable = best
	var p_raw := str(best.get("prompt", ""))
	if p_raw != _last_prompt_raw:
		_last_prompt_raw = p_raw
		_prompt_lbl.text = InputPromptManager.format_tokens(p_raw) if not p_raw.is_empty() else ""
	_prompt_panel.visible = not p_raw.is_empty() and not _overlay_layer.visible

func _input(event: InputEvent) -> void:
	if _log_overlay != null and _log_overlay.visible:
		if _log_overlay.handle_overlay_input(event):
			get_viewport().set_input_as_handled()
			return
	if _overlay_layer != null and _overlay_layer.visible:
		if _overlay_focus_scope.handle_input(event, _overlay_scroll):
			return

func _unhandled_input(event: InputEvent) -> void:
	if _log_overlay != null and _log_overlay.visible:
		if _log_overlay.handle_overlay_input(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_N:
				toggle_notification_log()
				get_viewport().set_input_as_handled()
				return
			elif ke.physical_keycode == KEY_B and _move_toast_sticky:
				_dismiss_move_toast()
				get_viewport().set_input_as_handled()
				return
	if _overlay_layer != null and _overlay_layer.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_overlay()
		return
	if event.is_action_pressed("pause"):
		_toggle_pause()
	elif event.is_action_pressed("movelist") and not _in_vehicle:
		if _overlay_layer.visible and _overlay_kind == "movelist":
			_close_overlay()
		else:
			_show_movelist()
	elif event.is_action_pressed("help") and not _in_vehicle:
		if _overlay_layer.visible and _overlay_kind == "help":
			_close_overlay()
		else:
			_show_help()
	elif event.is_action_pressed("interact") and not _overlay_layer.visible:
		if _in_vehicle:
			_toggle_vehicle()
		elif not _active_interactable.is_empty():
			match str(_active_interactable["type"]):
				"buggy":
					_toggle_vehicle()
				"story":
					_go_to_scene(STORY_SCENE_PATH, "02 Story Mode")
				"tournament":
					_go_to_scene(TOURNAMENT_SCENE_PATH, "Antico Torneo ShadowSlug")
				"movelist":
					_show_movelist()
				"jukebox":
					var tracks := AudioManager.get_track_list()
					var cur := AudioManager.get_current_track()
					var idx := 0
					for i in range(tracks.size()):
						if str(tracks[i]["id"]) == cur:
							idx = (i + 1) % tracks.size()
							break
					AudioManager.play_music(str(tracks[idx]["id"]))
					AudioManager.play_sfx("relay_on")
					_show_move_toast("JUKEBOX: %s" % str(tracks[idx]["title"]), 2.2)
				"beacon":
					var bid := str(_active_interactable["beacon_id"])
					if GameState.unlock_beacon(bid):
						AudioManager.play_sfx("relay_on")
						var bm: MeshInstance3D = _beacon_beams.get(bid)
						if bm:
							bm.material_override = CharacterModelBuilder.make_pbr_mat(Color("#66ff33"), 0.1, 0.0, false, Color("#66ff33"), 4.0)
						_show_move_toast("RADIO-FARO ATTIVO! +3 PT COMBO", 2.2)
						_refresh_status()
