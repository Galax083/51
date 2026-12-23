extends Node3D

## Prologo Story Mode — FILE #00: WINTER PROTOCOL
## 4 settori interconnessi in Forward+ PBR con illuminazione volumetrica,
## shader HDR, 5 Dossier FBI, 3 Relay, Mokujin-X con Gore On/Off e scelta Karma.

const TITLE_SCENE_PATH := "res://scenes/title/title_screen.tscn"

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
var _interactables: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _ring_vfx: Array[Dictionary] = []

var _mokujin_rig: Node3D
var _mokujin_pos := Vector3(20.5, 0.0, -19.0)
var _mokujin_hit_timer: float = 0.0
var _combo_count: int = 0
var _combo_decay: float = 0.0
var _plasma_target: Node3D
var _karma_triggered: bool = false
var _active_interactable: Dictionary = {}
var _time_acc: float = 0.0

func _ready() -> void:
	SteamManager.set_rich_presence("Story Mode — FILE #00: Bunker Slug")
	GameState.unlock_trophy("first_step")
	GameState.settings_changed.connect(_on_settings_changed)
	AudioManager.play_music("slug_lofi")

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

func _build_environment() -> void:
	_env = CharacterModelBuilder.create_modern_environment(
		Color("#05090b"),
		Color("#162320"),
		0.52,
		Color("#10241c"),
		0.018
	)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

func _add_solid_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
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

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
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

	var mat := CharacterModelBuilder.make_pbr_mat(Color("#e8f2ff"), 0.25, 0.1, true, Color("#39ff6d"), 2.1)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.42, 0.08, 0.56)
	_add_mesh(marker, bm, mat, Vector3(0, 0.65, 0), Vector3(12, 24, 0))

	var light := OmniLight3D.new()
	light.position = Vector3(0, 1.0, 0)
	light.light_color = Color("#39ff6d")
	light.light_energy = 1.6
	light.omni_range = 4.2
	marker.add_child(light)

	_interactables.append({
		"id": "dossier_" + dossier_id,
		"pos": pos,
		"radius": 2.4,
		"prompt": "[E] Leggi %s — %s" % [d["code"], d["title"]],
		"type": "dossier",
		"dossier_id": dossier_id,
		"node": marker,
	})

func _add_relay_indicator(parent: Node3D, key: String, pos: Vector3) -> void:
	var mat := CharacterModelBuilder.make_pbr_mat(Color("#ff3044"), 0.2, 0.3, false, Color("#ff3044"), 2.6)
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	var lamp := _add_mesh(parent, sm, mat, pos)
	lamp.name = "RelayLamp_" + key
	_relay_lamps[key] = lamp

func _mark_relay_done(key: String) -> void:
	if _relays_done.get(key, false):
		return
	_relays_done[key] = true
	AudioManager.play_sfx("relay_on")
	var lamp: MeshInstance3D = _relay_lamps.get(key)
	if lamp:
		lamp.material_override = CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.2, 0.3, false, Color("#39ff6d"), 3.4)
	var count := _count_relays()
	_hud.show_toast("RELAY ATTIVO! (%d/3)" % count)
	_refresh_objectives()
	if count >= 3 and not _airlock_open:
		_open_airlock()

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

	var concrete := CharacterModelBuilder.make_pbr_mat(Color("#1e2724"), 0.56, 0.08, false, Color.BLACK, 0.0, false, true)
	var floor_mat := CharacterModelBuilder.make_pbr_mat(Color("#141c1a"), 0.34, 0.12, false, Color.BLACK, 0.0, false, true)
	var steel := CharacterModelBuilder.make_pbr_mat(Color("#35413e"), 0.32, 0.86, true)

	_add_solid_box(sec, "Floor", Vector3(14.0, 0.4, 15.0), Vector3(0, -0.2, -0.5), floor_mat)
	_add_solid_box(sec, "WallSouth", Vector3(14.0, 5.2, 0.5), Vector3(0, 2.6, 6.8), concrete)
	_add_solid_box(sec, "WallWest", Vector3(0.5, 5.2, 15.0), Vector3(-6.8, 2.6, -0.5), concrete)
	_add_solid_box(sec, "WallEast", Vector3(0.5, 5.2, 15.0), Vector3(6.8, 2.6, -0.5), concrete)
	# Muro Nord con varco centrale largo 3.4m
	_add_solid_box(sec, "WallNorthL", Vector3(5.3, 5.2, 0.5), Vector3(-4.35, 2.6, -7.8), concrete)
	_add_solid_box(sec, "WallNorthR", Vector3(5.3, 5.2, 0.5), Vector3(4.35, 2.6, -7.8), concrete)
	# Travi soffitto, strisce neon HDR e tubazioni industriali moderne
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

	# Armadietti in acciaio spazzolato
	for i in range(3):
		_add_solid_box(sec, "Locker_%d" % i, Vector3(0.95, 2.4, 0.65), Vector3(-5.8, 1.2, 1.2 - i * 1.1), steel)

	# Scala / Botola sul soffitto (omaggio al risveglio nel Bunker)
	var ladder_mat := CharacterModelBuilder.make_pbr_mat(Color("#525e58"), 0.38, 0.85, false)
	for sx in [-0.35, 0.35]:
		_add_mesh(sec, BoxMesh.new(), ladder_mat, Vector3(-5.6 + sx, 2.5, 4.6)).scale = Vector3(0.08, 4.8, 0.08)
	for i in range(8):
		_add_mesh(sec, BoxMesh.new(), ladder_mat, Vector3(-5.6, 0.5 + i * 0.56, 4.6)).scale = Vector3(0.75, 0.07, 0.07)

	# Teschio stilizzato verde infuocato sopra console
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

	# Monitor TV moderno con schermata verde statica
	var crt_frame := _add_solid_box(sec, "MonitorDesk", Vector3(1.4, 1.0, 1.6), Vector3(5.2, 0.5, -1.2), steel)
	var screen_mat := CharacterModelBuilder.make_pbr_mat(Color("#123b22"), 0.12, 0.2, false, Color("#39ff6d"), 2.1)
	var screen := _add_mesh(sec, BoxMesh.new(), screen_mat, Vector3(4.9, 1.5, -1.2))
	screen.scale = Vector3(0.14, 0.95, 1.45)
	crt_frame.visible = true

	# Jukebox interattivo Slaughterhouse Records
	var juke_mat := CharacterModelBuilder.make_pbr_mat(Color("#2a161f"), 0.28, 0.65, true, Color("#ff6e2b"), 0.85)
	_add_solid_box(sec, "Jukebox", Vector3(1.15, 1.85, 0.8), Vector3(-4.4, 0.92, -3.5), juke_mat)
	_interactables.append({
		"id": "jukebox",
		"pos": Vector3(-4.4, 0.0, -3.5),
		"radius": 2.6,
		"prompt": "[E] Cambia Traccia — Jukebox Slaughterhouse Records",
		"type": "jukebox",
	})

	# Dossier #1
	_add_dossier_pickup(sec, "slug_bunker_protocol", Vector3(3.4, 0.0, -1.2))

	# Cassa pesante rinforzata che blocca il varco Nord (da sfondare con SansQlv [2]+[F])
	var crate_mat := CharacterModelBuilder.make_pbr_mat(Color("#6b4b2a"), 0.66, 0.25, true, Color("#ff8a2b"), 0.22)
	_crate_node = _add_solid_box(sec, "BlockedCrate", Vector3(3.0, 2.2, 1.4), Vector3(0.0, 1.1, -7.2), crate_mat)
	_interactables.append({
		"id": "crate_hint",
		"pos": Vector3(0.0, 0.0, -6.2),
		"radius": 2.8,
		"prompt": "[2] SansQlv + [F] Sfondamento Pesante per abbattere la cassa",
		"type": "hint",
	})

	var key_light := OmniLight3D.new()
	key_light.position = Vector3(0.0, 4.4, -0.5)
	key_light.light_color = Color("#b8ffd0")
	key_light.light_energy = 4.2
	key_light.omni_range = 15.0
	key_light.shadow_enabled = true
	sec.add_child(key_light)

	var warm_fill := OmniLight3D.new()
	warm_fill.position = Vector3(-4.0, 2.6, -3.2)
	warm_fill.light_color = Color("#ff8e3c")
	warm_fill.light_energy = 2.4
	warm_fill.omni_range = 8.0
	sec.add_child(warm_fill)

func _build_sector_2_generators() -> void:
	var sec := Node3D.new()
	sec.name = "Sector2_Generators"
	add_child(sec)

	var concrete := CharacterModelBuilder.make_pbr_mat(Color("#1b2226"), 0.60, 0.12, false, Color.BLACK, 0.0, false, true)
	var floor_mat := CharacterModelBuilder.make_pbr_mat(Color("#12171b"), 0.30, 0.20, false, Color.BLACK, 0.0, false, true)
	var plat_mat := CharacterModelBuilder.make_pbr_mat(Color("#2a4a3f"), 0.36, 0.72, true, Color("#39ff6d"), 0.35)

	_add_solid_box(sec, "Floor", Vector3(22.0, 0.4, 18.0), Vector3(0, -0.2, -17.0), floor_mat)
	_add_solid_box(sec, "WallWest", Vector3(0.5, 6.0, 18.0), Vector3(-11.0, 3.0, -17.0), concrete)
	# Muro Est con varco verso Settore 3 Griglia Blu (z da -16 a -22)
	_add_solid_box(sec, "WallEastS", Vector3(0.5, 6.0, 8.0), Vector3(11.0, 3.0, -12.0), concrete)
	_add_solid_box(sec, "WallEastN", Vector3(0.5, 6.0, 4.0), Vector3(11.0, 3.0, -24.0), concrete)
	# Muro Nord con Airlock
	_add_solid_box(sec, "WallNorthL", Vector3(9.0, 6.0, 0.5), Vector3(-6.5, 3.0, -26.0), concrete)
	_add_solid_box(sec, "WallNorthR", Vector3(9.0, 6.0, 0.5), Vector3(6.5, 3.0, -26.0), concrete)

	# Porta Airlock (si alza a 3/3 Relay)
	var airlock_mat := CharacterModelBuilder.make_pbr_mat(Color("#2d393f"), 0.28, 0.88, true, Color("#ffaa33"), 0.45)
	_airlock_door = _add_solid_box(sec, "AirlockDoor", Vector3(4.0, 4.4, 0.55), Vector3(0.0, 2.2, -26.0), airlock_mat)

	# Alcova Ovest: Twin Peaks Red Room + Porta [Stanza Chiusa]
	var curtain_mat := CharacterModelBuilder.make_pbr_mat(Color("#6b0714"), 0.72, 0.0, false, Color("#40030a"), 0.4, true)
	var red_door_mat := CharacterModelBuilder.make_pbr_mat(Color("#2a0408"), 0.26, 0.35, true, Color("#ff1e3d"), 1.6)
	_add_mesh(sec, BoxMesh.new(), curtain_mat, Vector3(-10.4, 2.5, -17.0)).scale = Vector3(0.25, 5.0, 5.6)
	_add_solid_box(sec, "StanzaChiusaDoor", Vector3(0.45, 3.2, 1.9), Vector3(-10.1, 1.6, -17.0), red_door_mat)
	# Chevron pavimento rosso/bianco
	for i in range(6):
		var cmat := CharacterModelBuilder.make_pbr_mat(Color("#eaeaea") if i % 2 == 0 else Color("#120608"), 0.18, 0.1, false)
		var stripe := _add_mesh(sec, BoxMesh.new(), cmat, Vector3(-8.8, 0.02, -19.2 + i * 0.85))
		stripe.scale = Vector3(2.8, 0.03, 0.42)
	var red_light := OmniLight3D.new()
	red_light.position = Vector3(-8.2, 3.2, -17.0)
	red_light.light_color = Color("#ff1f3d")
	red_light.light_energy = 4.6
	red_light.omni_range = 9.0
	red_light.shadow_enabled = true
	sec.add_child(red_light)
	_interactables.append({
		"id": "stanza_chiusa",
		"pos": Vector3(-8.5, 0.0, -17.0),
		"radius": 2.6,
		"prompt": "[E] Ispeziona porta [Stanza Chiusa]",
		"type": "stanza_chiusa",
	})

	# RELAY 1 (Est — Piattaforme acrobatiche Nastysean + Dossier #2)
	_add_solid_box(sec, "Plat1", Vector3(2.8, 0.4, 2.8), Vector3(4.8, 1.3, -11.5), plat_mat)
	_add_solid_box(sec, "Plat2", Vector3(2.8, 0.4, 2.8), Vector3(7.4, 2.6, -14.2), plat_mat)
	_add_solid_box(sec, "Plat3", Vector3(3.4, 0.4, 3.4), Vector3(7.4, 3.6, -18.5), plat_mat)
	_add_relay_indicator(sec, "platform", Vector3(7.4, 5.2, -18.5))
	_interactables.append({
		"id": "relay_platform",
		"pos": Vector3(7.4, 3.8, -18.5),
		"radius": 2.4,
		"prompt": "[E] Attiva Relay Piattaforme (1/3)",
		"type": "relay_platform",
	})
	_add_dossier_pickup(sec, "slaughterhouse_research", Vector3(7.4, 3.8, -19.8))

	# RELAY 2 (Ovest alto — Bersaglio Plasma per Aledez [3]+[F])
	var target_mat := CharacterModelBuilder.make_pbr_mat(Color("#d066ff"), 0.14, 0.4, true, Color("#d066ff"), 3.4)
	var tm := SphereMesh.new()
	tm.radius = 0.55
	tm.height = 1.1
	_plasma_target = _add_mesh(sec, tm, target_mat, Vector3(-7.6, 4.3, -22.2))
	_add_relay_indicator(sec, "plasma", Vector3(-7.6, 5.6, -22.2))
	_interactables.append({
		"id": "plasma_hint",
		"pos": Vector3(-5.2, 0.0, -22.2),
		"radius": 3.0,
		"prompt": "[3] Aledez + [F] Colpo Plasma verso il bersaglio viola in alto",
		"type": "hint",
	})

	# RELAY 3 (Centro — Console Occulta Manuelito [4]+[F] + scritte nascoste + Dossier #3)
	var console_mat := CharacterModelBuilder.make_pbr_mat(Color("#182438"), 0.28, 0.72, true, Color("#4da8ff"), 1.2)
	_add_solid_box(sec, "OccultConsole", Vector3(1.5, 1.35, 1.0), Vector3(0.0, 0.67, -18.2), console_mat)
	_add_relay_indicator(sec, "occult", Vector3(0.0, 2.1, -18.2))
	_add_dossier_pickup(sec, "project_shadow_slug", Vector3(-2.0, 0.0, -18.2))
	_interactables.append({
		"id": "occult_hint",
		"pos": Vector3(0.0, 0.0, -16.8),
		"radius": 2.6,
		"prompt": "[4] Manuelito + [F] Sigillo Occulto sulla console blu",
		"type": "hint",
	})

	# Scritte/Rune nascoste rivelate da Manuelito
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

	var gen_light := OmniLight3D.new()
	gen_light.position = Vector3(0.0, 5.2, -17.0)
	gen_light.light_color = Color("#8ed6ff")
	gen_light.light_energy = 4.6
	gen_light.omni_range = 20.0
	gen_light.shadow_enabled = true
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

	# Mokujin-X infetto
	_mokujin_rig = CharacterModelBuilder.build_character("mokujin")
	_mokujin_rig.position = _mokujin_pos
	sec.add_child(_mokujin_rig)

	_interactables.append({
		"id": "mokujin_hint",
		"pos": _mokujin_pos,
		"radius": 3.4,
		"prompt": "[F] Colpisci Mokujin-X (5+ hit = FATALITY!)",
		"type": "hint",
	})

	# Terminale Movelist [V]
	var term_mat := CharacterModelBuilder.make_pbr_mat(Color("#122640"), 0.2, 0.7, true, Color("#29a3ff"), 1.8)
	_add_solid_box(sec, "MovelistTerminal", Vector3(1.1, 1.8, 0.7), Vector3(14.0, 0.9, -15.0), term_mat)
	_interactables.append({
		"id": "movelist_term",
		"pos": Vector3(14.0, 0.0, -15.0),
		"radius": 2.4,
		"prompt": "[E] Terminale Movelist & Tecniche",
		"type": "movelist",
	})

	_add_dossier_pickup(sec, "mokujin_x", Vector3(26.0, 0.0, -14.2))
	_add_dossier_pickup(sec, "shadowslug_owl_cave", Vector3(14.5, 0.0, -23.0))

	var blue_light := OmniLight3D.new()
	blue_light.position = Vector3(20.5, 5.2, -19.0)
	blue_light.light_color = Color("#29a3ff")
	blue_light.light_energy = 5.0
	blue_light.omni_range = 18.0
	blue_light.shadow_enabled = true
	sec.add_child(blue_light)

func _build_sector_4_exterior() -> void:
	var sec := Node3D.new()
	sec.name = "Sector4_Exterior"
	add_child(sec)

	var snow_mat := CharacterModelBuilder.make_pbr_mat(Color("#cfdbe6"), 0.78, 0.0, false, Color("#213044"), 0.12, false, true)
	var wood_mat := CharacterModelBuilder.make_pbr_mat(Color("#4c3220"), 0.82, 0.0, true)
	var dark_iron := CharacterModelBuilder.make_pbr_mat(Color("#1b2024"), 0.34, 0.85, true)
	var pine_mat := CharacterModelBuilder.make_pbr_mat(Color("#153024"), 0.85, 0.0, true)
	var house_mat := CharacterModelBuilder.make_pbr_mat(Color("#0c0f14"), 0.7, 0.2, false)
	var win_mat := CharacterModelBuilder.make_pbr_mat(Color("#ff3a4d"), 0.1, 0.0, false, Color("#ff2b4a"), 3.6)

	_add_solid_box(sec, "SnowGround", Vector3(44.0, 0.5, 28.0), Vector3(0, -0.25, -40.0), snow_mat)

	# Lampione arancione solitario + panchina (iconico Night Garden / Winter)
	_add_solid_box(sec, "LampPost", Vector3(0.22, 5.2, 0.22), Vector3(-2.6, 2.6, -34.0), dark_iron)
	var bulb := _add_mesh(sec, SphereMesh.new(), CharacterModelBuilder.make_pbr_mat(Color("#ffae33"), 0.1, 0.0, false, Color("#ff9824"), 5.2), Vector3(-2.6, 5.25, -34.0))
	bulb.scale = Vector3(0.45, 0.45, 0.45)
	_add_solid_box(sec, "Bench", Vector3(2.2, 0.55, 0.8), Vector3(0.0, 0.28, -34.0), wood_mat)

	var sodium := OmniLight3D.new()
	sodium.position = Vector3(-2.6, 4.9, -34.0)
	sodium.light_color = Color("#ff9d3b")
	sodium.light_energy = 7.2
	sodium.omni_range = 18.0
	sodium.shadow_enabled = true
	sec.add_child(sodium)

	# Pini innevati
	for p in [Vector3(-9, 0, -36), Vector3(-13, 0, -42), Vector3(9, 0, -36), Vector3(13, 0, -41), Vector3(-6, 0, -46), Vector3(7, 0, -45)]:
		_add_mesh(sec, CylinderMesh.new(), wood_mat, p + Vector3(0, 1.0, 0)).scale = Vector3(0.35, 1.0, 0.35)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.08
		cone.bottom_radius = 1.65
		cone.height = 4.2
		_add_mesh(sec, cone, pine_mat, p + Vector3(0, 3.6, 0))

	# Sagoma monumentale della SlaughterHouse in lontananza
	_add_solid_box(sec, "SlaughterHouseMain", Vector3(14.0, 12.0, 6.0), Vector3(0.0, 6.0, -52.0), house_mat)
	for wx in [-3.5, 0.0, 3.5]:
		_add_mesh(sec, BoxMesh.new(), win_mat, Vector3(wx, 7.6, -48.9)).scale = Vector3(0.9, 1.5, 0.1)

	# Particelle neve radioattiva (GPUParticles3D moderna)
	var snow_fx := GPUParticles3D.new()
	snow_fx.name = "RadioactiveSnow"
	snow_fx.position = Vector3(0.0, 9.0, -38.0)
	snow_fx.amount = 420
	snow_fx.lifetime = 5.0
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(20.0, 1.5, 14.0)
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

	_interactables.append({
		"id": "karma_trigger",
		"pos": Vector3(0.0, 0.0, -34.0),
		"radius": 3.4,
		"prompt": "[E] Osserva la SlaughterHouse (Scelta Karma finale)",
		"type": "karma",
	})

func _spawn_player_and_hud() -> void:
	_player = PlayerController.new()
	_player.position = Vector3(0.0, 0.2, 3.6)
	_player.character_switched.connect(_on_character_switched)
	_player.ability_used.connect(_on_player_ability)
	add_child(_player)

	var hud_scene: PackedScene = load("res://scenes/ui/game_hud.tscn")
	_hud = hud_scene.instantiate() as GameHud
	_hud.pause_toggled.connect(func(paused: bool): _player.movement_locked = paused)
	_hud.karma_selected.connect(_on_karma_selected)
	_hud.return_to_title_requested.connect(func(): get_tree().change_scene_to_file(TITLE_SCENE_PATH))
	add_child(_hud)
	_hud.update_active_character(_player.active_char_id)

func _on_character_switched(char_id: String) -> void:
	if _hud:
		_hud.update_active_character(char_id)

func _on_player_ability(char_id: String, origin: Vector3, forward: Vector3) -> void:
	# VFX ad hoc e interazioni con puzzle / Mokujin
	match char_id:
		"sansqlv":
			_spawn_ring_vfx(origin - Vector3(0, 0.8, 0), Color("#6bff8a"), 4.2)
			if _crate_intact and origin.distance_to(_crate_node.global_position) < 4.2:
				_crate_intact = false
				_crate_node.queue_free()
				GameState.unlock_trophy("crate_smash")
				AudioManager.play_sfx("fatality")
				_hud.start_dialogue(GameDatabase.CRATE_CLEARED_LINE)
		"aledez":
			var orb_mat := CharacterModelBuilder.make_pbr_mat(Color("#e08cff"), 0.08, 0.0, false, Color("#d066ff"), 5.0)
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.44
			var orb := _add_mesh(self, sm, orb_mat, origin + forward * 0.7)
			_projectiles.append({"node": orb, "vel": forward * 24.0, "life": 2.2})
		"manuelito":
			_spawn_ring_vfx(origin - Vector3(0, 0.8, 0), Color("#4da8ff"), 6.5)
			if origin.distance_to(Vector3(0.0, 1.0, -18.2)) < 6.8:
				for r in _occult_runes:
					r.visible = true
				_mark_relay_done("occult")

	# Controllo attacco corpo a corpo su Mokujin-X
	if char_id != "aledez" and origin.distance_to(_mokujin_pos + Vector3(0, 1.0, 0)) < 3.6:
		_hit_mokujin(char_id)

func _spawn_ring_vfx(pos: Vector3, color: Color, target_scale: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.78
	tm.outer_radius = 0.96
	var mat := CharacterModelBuilder.make_pbr_mat(color, 0.1, 0.0, false, color, 4.2)
	var mi := _add_mesh(self, tm, mat, pos)
	mi.scale = Vector3(0.3, 0.3, 0.3)
	_ring_vfx.append({"node": mi, "t": 0.0, "dur": 0.42, "target": target_scale})

func _hit_mokujin(_char_id: String) -> void:
	_combo_count += 1
	_combo_decay = 2.6
	_mokujin_hit_timer = 0.26
	GameState.register_combo(_combo_count)
	AudioManager.play_sfx("fatality" if _combo_count >= 5 else "hit")
	_spawn_impact_burst(_mokujin_pos + Vector3(0, 1.2, 0), _combo_count >= 5)
	_hud.show_combo(_combo_count, "BRUTAL! / FATALITY!" if _combo_count >= 5 else "")

func _spawn_impact_burst(pos: Vector3, is_finisher: bool) -> void:
	var burst_col := Color("#ff182e") if GameState.gore_enabled else Color("#39ff6d")
	var mat := CharacterModelBuilder.make_pbr_mat(burst_col, 0.15, 0.0, false, burst_col, 4.0)
	var count := 16 if is_finisher else 7
	for i in range(count):
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.14, 0.14) if is_finisher else Vector3(0.09, 0.09, 0.09)
		var mi := _add_mesh(self, bm, mat, pos)
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.6), randf_range(-1.0, 1.0)).normalized()
		_projectiles.append({"node": mi, "vel": dir * randf_range(4.0, 9.5), "life": 0.55, "gravity": true})

func _process(delta: float) -> void:
	_time_acc += delta
	if _player and _hud:
		_player.movement_locked = _hud.is_blocking_input()

	if _plasma_target and is_instance_valid(_plasma_target):
		_plasma_target.position.y = 4.3 + sin(_time_acc * 2.5) * 0.25

	# Aggiorna Mokujin-X
	if _mokujin_rig:
		if _mokujin_hit_timer > 0.0:
			_mokujin_hit_timer -= delta
			CharacterModelBuilder.animate_rig(_mokujin_rig, "hit", _time_acc)
		else:
			CharacterModelBuilder.animate_rig(_mokujin_rig, "idle", _time_acc)
	if _combo_decay > 0.0:
		_combo_decay -= delta
		if _combo_decay <= 0.0:
			_combo_count = 0
			_hud.show_combo(0)

	# Aggiorna proiettili plasma & particelle impatto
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
				if _plasma_target and not _relays_done["plasma"] and node.global_position.distance_to(_plasma_target.global_position) < 1.35:
					_mark_relay_done("plasma")
					_plasma_target.material_override = CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.14, 0.2, false, Color("#39ff6d"), 3.6)
					p["life"] = 0.0
				elif node.global_position.distance_to(_mokujin_pos + Vector3(0, 1.1, 0)) < 1.4:
					_hit_mokujin("aledez")
					p["life"] = 0.0
		if float(p["life"]) <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			_projectiles.remove_at(i)

	# Aggiorna onde VFX
	for i in range(_ring_vfx.size() - 1, -1, -1):
		var r: Dictionary = _ring_vfx[i]
		r["t"] = float(r["t"]) + delta
		var prog := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var node: Node3D = r["node"]
		if is_instance_valid(node):
			var s := lerpf(0.3, float(r["target"]), prog)
			node.scale = Vector3(s, s, s)
		if prog >= 1.0:
			if is_instance_valid(node):
				node.queue_free()
			_ring_vfx.remove_at(i)

	_update_nearest_interactable()

func _update_nearest_interactable() -> void:
	if not _player or not _hud:
		return
	var best: Dictionary = {}
	var best_d := 999.0
	for item in _interactables:
		if item["type"] == "dossier" and GameState.dossiers_found.has(item["dossier_id"]):
			continue
		if item["type"] == "relay_platform" and _relays_done["platform"]:
			continue
		if item["id"] == "crate_hint" and not _crate_intact:
			continue
		if item["id"] == "karma_trigger" and _karma_triggered:
			continue
		var d := _player.global_position.distance_to(item["pos"])
		if d < float(item["radius"]) and d < best_d:
			best = item
			best_d = d
	_active_interactable = best
	_hud.set_prompt(best.get("prompt", "") if not best.is_empty() else "")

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
		"karma":
			AudioManager.play_music("winter_wind")
			_hud.show_karma_choice()

func _on_karma_selected(choice: Dictionary) -> void:
	_karma_triggered = true
	GameState.apply_karma_choice(int(choice["delta"]), str(choice["karma_label"]))
	AudioManager.play_sfx("relay_on")
	_hud.start_dialogue([
		{
			"speaker": "EPILOGO — RANK: LV. 1",
			"tone": "alert",
			"text": str(choice["outcome"]) + " Profilo Id|me aggiornato: KARMA %s." % str(choice["karma_label"]),
		},
	], func(): get_tree().change_scene_to_file(TITLE_SCENE_PATH))

func _refresh_objectives() -> void:
	if _hud:
		_hud.update_objectives(_count_relays(), 3, GameState.dossiers_found.size(), GameDatabase.DOSSIERS.size())
