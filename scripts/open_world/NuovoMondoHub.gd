extends Node3D

## Hub 3D aperto ~Nuovo Mondo~ — Valle post-nucleare invernale (180x180m).
## Contiene: Bunker Slug Hatch (-> Story Mode), Obelisco Shadow Slug (-> Torneo 3D),
## Buggy corazzato guidabile, 3 Radio-Fari da attivare e la cittadella SlaughterHouse.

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

var _status_lbl: Label
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _speed_lbl: Label
var _pause_panel: PanelContainer
var _paused: bool = false

func _ready() -> void:
	SteamManager.set_rich_presence("~Nuovo Mondo~ — Esplorazione Valle Post-Nucleare")
	AudioManager.play_music("winter_wind")
	GameState.settings_changed.connect(_on_settings_changed)

	_build_world()
	_spawn_actors()
	_build_hud()
	_refresh_status()

func _on_settings_changed() -> void:
	CharacterModelBuilder.apply_environment_settings(_env)
	CharacterModelBuilder.apply_outline_setting(self, GameState.outline_enabled)

func _add_solid_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = node_name
	b.position = pos
	b.rotation_degrees = rot_deg
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	b.add_child(mi)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	b.add_child(col)
	parent.add_child(b)
	return b

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _build_world() -> void:
	_env = CharacterModelBuilder.create_sky_environment(
		Color("#050a14"),
		Color("#1e2d3b"),
		Color("#151f28"),
		0.54,
		Color("#182b33"),
		0.0085
	)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-40, 28, 0)
	moon.light_color = Color("#b8dcff")
	moon.light_energy = 1.45
	moon.shadow_enabled = true
	add_child(moon)

	# Terreno innevato 180x180m
	var snow_mat := CharacterModelBuilder.make_pbr_mat(Color("#cad8e6"), 0.80, 0.0, false, Color("#182633"), 0.08, false, true)
	_add_solid_box(self, "ValleyFloor", Vector3(180.0, 1.0, 180.0), Vector3(0, -0.5, 0), snow_mat)

	# Strada asfaltata ghiacciata verso la SlaughterHouse
	var road_mat := CharacterModelBuilder.make_pbr_mat(Color("#1f2428"), 0.42, 0.12, false, Color.BLACK, 0.0, false, true)
	_add_mesh(self, BoxMesh.new(), road_mat, Vector3(0, 0.02, -20.0)).scale = Vector3(8.5, 0.04, 128.0)

	# 1. Bunker Slug Surface Hatch (origine Sud)
	var bunker_mat := CharacterModelBuilder.make_pbr_mat(Color("#2a3630"), 0.44, 0.72, true, Color("#39ff6d"), 0.45)
	_add_solid_box(self, "BunkerHatch", Vector3(6.8, 2.2, 5.2), Vector3(0.0, 1.1, 18.0), bunker_mat)
	var hatch_lbl := Label3D.new()
	hatch_lbl.text = "BUNKER SLUG // STORY MODE"
	hatch_lbl.position = Vector3(0.0, 3.3, 18.0)
	hatch_lbl.modulate = Color("#39ff6d")
	hatch_lbl.font_size = 46
	hatch_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(hatch_lbl)
	_interactables.append({
		"id": "bunker_hatch",
		"pos": Vector3(0.0, 0.0, 14.5),
		"radius": 4.2,
		"prompt": "[E] Entra nel Bunker Slug (Story Mode FILE #00)",
		"type": "story",
	})

	# 2. Obelisco Antico Torneo Shadow Slug (Ovest)
	var obelisk_mat := CharacterModelBuilder.make_pbr_mat(Color("#2b2320"), 0.56, 0.25, true, Color("#ff8e2b"), 1.2)
	_add_solid_box(self, "TournamentObelisk", Vector3(2.8, 7.6, 2.8), Vector3(-24.0, 3.8, -6.0), obelisk_mat)
	var ob_lbl := Label3D.new()
	ob_lbl.text = "TORNEO SHADOW SLUG // 1v1"
	ob_lbl.position = Vector3(-24.0, 8.8, -6.0)
	ob_lbl.modulate = Color("#ff9d2e")
	ob_lbl.font_size = 44
	ob_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(ob_lbl)
	var ob_light := OmniLight3D.new()
	ob_light.position = Vector3(-24.0, 4.2, -3.5)
	ob_light.light_color = Color("#ff9433")
	ob_light.light_energy = 6.5
	ob_light.omni_range = 18.0
	add_child(ob_light)
	_interactables.append({
		"id": "tournament_obelisk",
		"pos": Vector3(-24.0, 0.0, -3.2),
		"radius": 4.4,
		"prompt": "[E] Entra nell'Antico Torneo Shadow Slug (1v1)",
		"type": "tournament",
	})

	# 3. Cittadella SlaughterHouse all'orizzonte Nord
	var house_mat := CharacterModelBuilder.make_pbr_mat(Color("#0c1015"), 0.65, 0.25, false)
	var red_win := CharacterModelBuilder.make_pbr_mat(Color("#ff2442"), 0.1, 0.0, false, Color("#ff2442"), 4.2)
	_add_solid_box(self, "SlaughterHouseCitadel", Vector3(26.0, 22.0, 12.0), Vector3(0.0, 11.0, -76.0), house_mat)
	for wx in [-7.0, 0.0, 7.0]:
		_add_mesh(self, BoxMesh.new(), red_win, Vector3(wx, 14.0, -69.8)).scale = Vector3(1.8, 3.2, 0.18)

	# 4. Tre Radio-Fari sparsi nella valle
	var beacon_defs := [
		{"id": "beacon_east", "pos": Vector3(32.0, 0.0, 6.0), "name": "Radio-Faro Est"},
		{"id": "beacon_west", "pos": Vector3(-44.0, 0.0, -28.0), "name": "Radio-Faro Ovest"},
		{"id": "beacon_north", "pos": Vector3(26.0, 0.0, -48.0), "name": "Radio-Faro Nord"},
	]
	for bd in beacon_defs:
		var bid := str(bd["id"])
		var bpos: Vector3 = bd["pos"]
		var active := GameState.beacons_activated.has(bid)
		var bcol := Color("#39ff6d") if active else Color("#ff2b4a")
		var pole_mat := CharacterModelBuilder.make_pbr_mat(Color("#2d363a"), 0.32, 0.85, true)
		_add_solid_box(self, bid + "_Pole", Vector3(0.8, 9.0, 0.8), bpos + Vector3(0, 4.5, 0), pole_mat)
		var beam_mat := CharacterModelBuilder.make_pbr_mat(bcol, 0.1, 0.0, false, bcol, 3.8)
		var beam_mesh := CylinderMesh.new()
		beam_mesh.top_radius = 0.22
		beam_mesh.bottom_radius = 0.22
		beam_mesh.height = 48.0
		var beam := _add_mesh(self, beam_mesh, beam_mat, bpos + Vector3(0, 26.0, 0))
		_beacon_beams[bid] = beam
		_interactables.append({
			"id": bid,
			"pos": bpos,
			"radius": 4.2,
			"prompt": "[E] Attiva %s" % str(bd["name"]),
			"type": "beacon",
			"beacon_id": bid,
		})

	# 5. Pilastri autostrada distrutti & foreste di pini innevati
	var pillar_mat := CharacterModelBuilder.make_pbr_mat(Color("#474d52"), 0.78, 0.05, true, Color.BLACK, 0.0, false, true)
	for px in [-14.0, 14.0]:
		for pz in [-14.0, -34.0, -54.0]:
			_add_solid_box(self, "RuinedPillar_%d_%d" % [int(px), int(pz)], Vector3(1.8, 7.2, 1.8), Vector3(px, 3.6, pz), pillar_mat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var trunk_mat := CharacterModelBuilder.make_pbr_mat(Color("#473020"), 0.85, 0.0, false)
	var pine_mat := CharacterModelBuilder.make_pbr_mat(Color("#153026"), 0.86, 0.0, false)
	for i in range(44):
		var tx := rng.randf_range(-74.0, 74.0)
		var tz := rng.randf_range(-68.0, 62.0)
		if absf(tx) < 10.0 and tz > -62.0 and tz < 26.0:
			continue
		if Vector2(tx + 24.0, tz + 6.0).length() < 9.0:
			continue
		var hs := rng.randf_range(0.85, 1.55)
		var tm := CylinderMesh.new()
		tm.top_radius = 0.18 * hs
		tm.bottom_radius = 0.30 * hs
		tm.height = 2.6 * hs
		_add_mesh(self, tm, trunk_mat, Vector3(tx, 1.3 * hs, tz))
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08
		cm.bottom_radius = 2.1 * hs
		cm.height = 5.0 * hs
		_add_mesh(self, cm, pine_mat, Vector3(tx, 4.2 * hs, tz))

	# Tempesta di neve GPUParticles3D
	var snow := GPUParticles3D.new()
	snow.name = "BlizzardParticles"
	snow.position = Vector3(0, 14, -10)
	snow.amount = 720
	snow.lifetime = 5.5
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(62.0, 3.0, 62.0)
	pm.direction = Vector3(0.22, -1.0, 0.08)
	pm.spread = 22.0
	pm.initial_velocity_min = 2.2
	pm.initial_velocity_max = 4.2
	pm.gravity = Vector3(0, -0.5, 0)
	snow.process_material = pm
	var flake := BoxMesh.new()
	flake.size = Vector3(0.11, 0.11, 0.11)
	flake.material = CharacterModelBuilder.make_pbr_mat(Color("#e8f7ff"), 0.2, 0.0, false, Color("#cceeff"), 0.9)
	snow.draw_pass_1 = flake
	add_child(snow)

func _spawn_actors() -> void:
	_player = PlayerController.new()
	_player.position = Vector3(0.0, 0.2, 10.0)
	add_child(_player)

	_buggy = NuclearBuggy.new()
	_buggy.position = Vector3(9.5, 0.3, 8.5)
	_buggy.rotation_degrees = Vector3(0, 18, 0)
	add_child(_buggy)

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HubHud"
	add_child(canvas)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiThemeFactory.create_terminal_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)

	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(20, 18)
	root.add_child(top_panel)
	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	top_panel.add_child(_status_lbl)

	_speed_lbl = Label.new()
	_speed_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_speed_lbl.offset_left = -260
	_speed_lbl.offset_right = -24
	_speed_lbl.offset_top = -68
	_speed_lbl.offset_bottom = -20
	_speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_lbl.add_theme_font_size_override("font_size", 24)
	_speed_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	_speed_lbl.visible = false
	root.add_child(_speed_lbl)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -260
	_prompt_panel.offset_right = 260
	_prompt_panel.offset_top = -90
	_prompt_panel.offset_bottom = -40
	_prompt_panel.visible = false
	root.add_child(_prompt_panel)
	_prompt_lbl = Label.new()
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_prompt_panel.add_child(_prompt_lbl)

	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -220
	_pause_panel.offset_right = 220
	_pause_panel.offset_top = -100
	_pause_panel.offset_bottom = 100
	_pause_panel.visible = false
	root.add_child(_pause_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_pause_panel.add_child(vb)
	var pt := Label.new()
	pt.text = "~NUOVO MONDO~ — PAUSA"
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(pt)
	var resume := Button.new()
	resume.text = "RIPRENDI"
	resume.pressed.connect(_toggle_pause)
	vb.add_child(resume)
	var back := Button.new()
	back.text = "TORNA AL TERMINALE"
	back.pressed.connect(func(): get_tree().change_scene_to_file(TITLE_SCENE_PATH))
	vb.add_child(back)

func _refresh_status() -> void:
	_status_lbl.text = "~NUOVO MONDO~ // VALLE INNEVATA\nRADIO-FARI: %d/3  •  [1-4] Switch  [E] Interagisci / Buggy  [Esc] Pausa" % GameState.beacons_activated.size()

func _toggle_pause() -> void:
	_paused = not _paused
	_pause_panel.visible = _paused
	_player.movement_locked = _paused or _in_vehicle

func _toggle_vehicle() -> void:
	_in_vehicle = not _in_vehicle
	_buggy.set_driven(_in_vehicle)
	_player.visible = not _in_vehicle
	_player.movement_locked = _in_vehicle
	var pcam := _player.get_node_or_null("CameraPivot/PlayerCamera") as Camera3D
	if pcam:
		pcam.current = not _in_vehicle
	if not _in_vehicle:
		_player.global_position = _buggy.global_position + _buggy.transform.basis.x * 3.0 + Vector3(0, 0.5, 0)
	_speed_lbl.visible = _in_vehicle
	AudioManager.play_sfx("switch")

func _process(_delta: float) -> void:
	if _in_vehicle:
		_speed_lbl.text = "%d KM/H  [Shift] Boost  [E] Scendi" % _buggy.get_speed_kmh()
		_prompt_panel.visible = false
		return

	var best: Dictionary = {}
	var best_d := 999.0
	if _player.global_position.distance_to(_buggy.global_position) < 4.8:
		best = {"type": "buggy", "prompt": "[E] Guida Buggy Corazzato — Slug Interceptor"}
		best_d = 0.0
	else:
		for item in _interactables:
			if item["type"] == "beacon" and GameState.beacons_activated.has(item["beacon_id"]):
				continue
			var d := _player.global_position.distance_to(item["pos"])
			if d < float(item["radius"]) and d < best_d:
				best = item
				best_d = d
	_active_interactable = best
	_prompt_panel.visible = not best.is_empty() and not _paused
	_prompt_lbl.text = str(best.get("prompt", ""))

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_toggle_pause()
	elif event.is_action_pressed("interact") and not _paused:
		if _in_vehicle:
			_toggle_vehicle()
		elif not _active_interactable.is_empty():
			match str(_active_interactable["type"]):
				"buggy":
					_toggle_vehicle()
				"story":
					get_tree().change_scene_to_file(STORY_SCENE_PATH)
				"tournament":
					get_tree().change_scene_to_file(TOURNAMENT_SCENE_PATH)
				"beacon":
					var bid := str(_active_interactable["beacon_id"])
					if GameState.unlock_beacon(bid):
						AudioManager.play_sfx("relay_on")
						var bm: MeshInstance3D = _beacon_beams.get(bid)
						if bm:
							bm.material_override = CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.1, 0.0, false, Color("#39ff6d"), 4.0)
						_refresh_status()
