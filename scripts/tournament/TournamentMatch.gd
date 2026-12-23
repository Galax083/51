extends Node3D

## Controller principale degli scontri 1v1 nell'Antico Torneo Shadow Slug.
## Best-of-3 round, camera dinamica 3D, VFX Gore/Arcade, HUD moderno.

const TITLE_SCENE_PATH := "res://scenes/title/title_screen.tscn"

var _env: Environment
var _camera: Camera3D
var _player_fighter: FighterActor
var _enemy_fighter: FighterActor

var _p_rounds: int = 0
var _e_rounds: int = 0
var _round_num: int = 1
var _round_timer: float = 99.0
var _phase: String = "intro"
var _phase_timer: float = 1.6
var _shake_strength: float = 0.0
var _vfx_list: Array[Dictionary] = []

var _p_hp_bar: ProgressBar
var _e_hp_bar: ProgressBar
var _p_info_lbl: Label
var _e_info_lbl: Label
var _timer_lbl: Label
var _banner_lbl: Label
var _combo_lbl: Label
var _end_panel: PanelContainer
var _end_title: Label

func _ready() -> void:
	var match_cfg := GameState.pending_match
	var p_id := str(match_cfg.get("player_id", "nastysean"))
	var p_form := str(match_cfg.get("form_id", ""))
	var e_id := str(match_cfg.get("opponent_id", "vecchio_mihay"))
	var arena_id := str(match_cfg.get("arena_id", "owl_cave_arena"))

	SteamManager.set_rich_presence("Torneo Shadow Slug — %s vs %s" % [p_id.to_upper(), e_id.to_upper()])
	AudioManager.play_music("slug_lofi")
	GameState.settings_changed.connect(_on_settings_changed)

	var arena_data := ArenaBuilder.build_arena(arena_id)
	add_child(arena_data["root"])
	_env = arena_data["env"]
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_camera = Camera3D.new()
	_camera.name = "MatchCamera"
	_camera.fov = 52.0
	_camera.position = Vector3(0, 3.0, 9.8)
	_camera.current = true
	add_child(_camera)

	var bounds := float(arena_data.get("bounds_radius", 8.8))

	_player_fighter = FighterActor.new()
	_player_fighter.name = "PlayerFighter"
	add_child(_player_fighter)
	_player_fighter.setup(p_id, p_form, false, bounds)
	_player_fighter.hp_changed.connect(func(hp: float, _m: float): _p_hp_bar.value = hp)
	_player_fighter.form_changed.connect(func(_fl: String):
		_update_name_labels()
		_flash_banner("%s!" % _player_fighter.get_form_label(), 0.7)
	)
	_player_fighter.attack_landed.connect(_on_attack_landed)
	_player_fighter.knocked_out.connect(_on_fighter_ko)

	_enemy_fighter = FighterActor.new()
	_enemy_fighter.name = "EnemyFighter"
	add_child(_enemy_fighter)
	_enemy_fighter.setup(e_id, "", true, bounds)
	_enemy_fighter.hp_changed.connect(func(hp: float, _m: float): _e_hp_bar.value = hp)
	_enemy_fighter.form_changed.connect(func(_fl: String): _update_name_labels())
	_enemy_fighter.attack_landed.connect(_on_attack_landed)
	_enemy_fighter.knocked_out.connect(_on_fighter_ko)

	# CRITICO: collega reciprocamente i due combattenti per input, IA e collisione colpi
	_player_fighter.opponent = _enemy_fighter
	_enemy_fighter.opponent = _player_fighter

	_build_hud(arena_id)
	_start_round()

func _on_settings_changed() -> void:
	CharacterModelBuilder.apply_environment_settings(_env)
	CharacterModelBuilder.apply_outline_setting(self, GameState.outline_enabled)

func _build_hud(arena_id: String) -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "TournamentHud"
	add_child(canvas)

	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://shaders/vignette_grade.gdshader")
	vig.material = vmat
	canvas.add_child(vig)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiThemeFactory.create_terminal_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)

	# Barra superiore fighting game
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 36
	top.offset_right = -36
	top.offset_top = 22
	top.offset_bottom = 112
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 18)
	root.add_child(top)

	var hp_bg := UiThemeFactory.make_panel_style(Color(0.25, 0.35, 0.30, 0.8), Color(0.05, 0.06, 0.07, 0.92), 2)
	hp_bg.content_margin_left = 0; hp_bg.content_margin_right = 0; hp_bg.content_margin_top = 0; hp_bg.content_margin_bottom = 0
	var p_fill := UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, Color("#29d95a"), 0)
	p_fill.content_margin_left = 0; p_fill.content_margin_right = 0; p_fill.content_margin_top = 0; p_fill.content_margin_bottom = 0
	var e_fill := UiThemeFactory.make_panel_style(UiThemeFactory.COL_DANGER, Color("#e8233f"), 0)
	e_fill.content_margin_left = 0; e_fill.content_margin_right = 0; e_fill.content_margin_top = 0; e_fill.content_margin_bottom = 0

	var p_col := VBoxContainer.new()
	p_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(p_col)
	_p_info_lbl = Label.new()
	_p_info_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	p_col.add_child(_p_info_lbl)
	_p_hp_bar = ProgressBar.new()
	_p_hp_bar.max_value = FighterActor.MAX_HP
	_p_hp_bar.value = FighterActor.MAX_HP
	_p_hp_bar.custom_minimum_size = Vector2(0, 26)
	_p_hp_bar.show_percentage = false
	_p_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_p_hp_bar.add_theme_stylebox_override("fill", p_fill)
	p_col.add_child(_p_hp_bar)

	_timer_lbl = Label.new()
	_timer_lbl.text = "99"
	_timer_lbl.custom_minimum_size = Vector2(82, 0)
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 38)
	_timer_lbl.add_theme_color_override("font_color", Color.WHITE)
	top.add_child(_timer_lbl)

	var e_col := VBoxContainer.new()
	e_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(e_col)
	_e_info_lbl = Label.new()
	_e_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_e_info_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	e_col.add_child(_e_info_lbl)
	_e_hp_bar = ProgressBar.new()
	_e_hp_bar.max_value = FighterActor.MAX_HP
	_e_hp_bar.value = FighterActor.MAX_HP
	_e_hp_bar.custom_minimum_size = Vector2(0, 26)
	_e_hp_bar.show_percentage = false
	_e_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_e_hp_bar.add_theme_stylebox_override("fill", e_fill)
	e_col.add_child(_e_hp_bar)

	_banner_lbl = Label.new()
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_banner_lbl.offset_left = -360
	_banner_lbl.offset_right = 360
	_banner_lbl.offset_top = -50
	_banner_lbl.offset_bottom = 50
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 46)
	_banner_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	root.add_child(_banner_lbl)

	_combo_lbl = Label.new()
	_combo_lbl.position = Vector2(40, 126)
	_combo_lbl.add_theme_font_size_override("font_size", 24)
	_combo_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	root.add_child(_combo_lbl)

	var arena_info := GameDatabase.get_arena(arena_id)
	var controls_bar := Label.new()
	controls_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	controls_bar.offset_left = 24
	controls_bar.offset_right = -24
	controls_bar.offset_top = -36
	controls_bar.offset_bottom = -10
	controls_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_bar.add_theme_font_size_override("font_size", 13)
	controls_bar.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	controls_bar.text = "%s  •  [WASD] Muovi  [Spazio] Salta  [F/Click] Leggero  [K] Pesante  [Shift] Parata  [R] Forma Grip/Risveglio  [Esc] Terminale" % str(arena_info.get("name", "ARENA"))
	root.add_child(controls_bar)

	# Pannello fine match
	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -260
	_end_panel.offset_right = 260
	_end_panel.offset_top = -120
	_end_panel.offset_bottom = 120
	_end_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2))
	_end_panel.visible = false
	root.add_child(_end_panel)

	var evb := VBoxContainer.new()
	evb.add_theme_constant_override("separation", 12)
	_end_panel.add_child(evb)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 28)
	evb.add_child(_end_title)

	var rematch := Button.new()
	rematch.text = "RIVINCITA"
	rematch.pressed.connect(func(): get_tree().reload_current_scene())
	evb.add_child(rematch)

	var back := Button.new()
	back.text = "TORNA AL TERMINALE"
	back.pressed.connect(func(): get_tree().change_scene_to_file(TITLE_SCENE_PATH))
	evb.add_child(back)

	_update_name_labels()

var _flash_timer: float = 0.0

func _flash_banner(text: String, dur: float = 0.7) -> void:
	if _banner_lbl == null or _phase != "fight":
		return
	_banner_lbl.text = text
	_banner_lbl.visible = true
	_flash_timer = dur

func _update_name_labels() -> void:
	var pp := GameDatabase.get_fighter_profile(_player_fighter.fighter_id)
	var ep := GameDatabase.get_fighter_profile(_enemy_fighter.fighter_id)
	_p_info_lbl.text = "%s [%s]  •  %s" % [str(pp.get("name", "P1")), _player_fighter.get_form_label(), "●".repeat(mini(2, _p_rounds)) + "○".repeat(maxi(0, 2 - _p_rounds))]
	_e_info_lbl.text = "%s  •  %s [%s]" % ["●".repeat(mini(2, _e_rounds)) + "○".repeat(maxi(0, 2 - _e_rounds)), str(ep.get("name", "CPU")), _enemy_fighter.get_form_label()]

func _start_round() -> void:
	_round_timer = 99.0
	_phase = "intro"
	_phase_timer = 1.6
	_player_fighter.match_active = false
	_enemy_fighter.match_active = false
	_player_fighter.reset_for_round(Vector3(-3.2, 0.2, 0.0))
	_enemy_fighter.reset_for_round(Vector3(3.2, 0.2, 0.0))
	_banner_lbl.text = "ROUND %d" % _round_num
	_banner_lbl.visible = true
	_combo_lbl.text = ""
	_update_name_labels()

func _on_attack_landed(attacker: FighterActor, victim: FighterActor, _dmg: float, is_heavy: bool, is_blocked: bool, is_finisher: bool) -> void:
	var pos := victim.global_position + Vector3(0, 1.15, 0)
	_shake_strength = 0.36 if is_finisher else (0.20 if is_heavy else 0.09)
	if is_blocked:
		_spawn_burst(pos, Color("#88c8ff"), 5)
	elif GameState.gore_enabled:
		_spawn_burst(pos, Color("#ff182e"), 18 if is_finisher else (10 if is_heavy else 6))
	else:
		_spawn_burst(pos, Color("#39ff6d"), 14 if is_finisher else 7)
	if attacker == _player_fighter and not is_blocked and attacker.combo_hits >= 2:
		_combo_lbl.text = "%d HIT COMBO!" % attacker.combo_hits
	if is_finisher:
		_banner_lbl.text = "BRUTAL! / FATALITY!"
		_banner_lbl.visible = true

func _spawn_burst(pos: Vector3, color: Color, count: int) -> void:
	var mat := CharacterModelBuilder.make_pbr_mat(color, 0.14, 0.0, false, color, 4.0)
	for i in range(count):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11, 0.11, 0.11)
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		add_child(mi)
		var v := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.6), randf_range(-1.0, 1.0)).normalized() * randf_range(4.0, 9.5)
		_vfx_list.append({"node": mi, "vel": v, "life": 0.45})

func _on_fighter_ko(victim: FighterActor) -> void:
	if _phase != "fight":
		return
	_player_fighter.match_active = false
	_enemy_fighter.match_active = false
	if victim == _enemy_fighter:
		_p_rounds += 1
		_player_fighter.set_victory()
		_banner_lbl.text = "K.O.! — PUNTO P1"
	else:
		_e_rounds += 1
		_enemy_fighter.set_victory()
		_banner_lbl.text = "K.O.! — PUNTO CPU"
	_banner_lbl.visible = true
	_update_name_labels()
	_phase = "round_end"
	_phase_timer = 2.0

func _process(delta: float) -> void:
	# Aggiorna VFX
	for i in range(_vfx_list.size() - 1, -1, -1):
		var p: Dictionary = _vfx_list[i]
		p["life"] = float(p["life"]) - delta
		var vel: Vector3 = p["vel"]
		vel.y -= 16.0 * delta
		p["vel"] = vel
		var n: Node3D = p["node"]
		if is_instance_valid(n):
			n.position += vel * delta
		if float(p["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_vfx_list.remove_at(i)

	# Camera dinamica stile picchiaduro 3D
	if _player_fighter and _enemy_fighter:
		var mid := (_player_fighter.global_position + _enemy_fighter.global_position) * 0.5
		var dist := _player_fighter.global_position.distance_to(_enemy_fighter.global_position)
		var cam_z := clampf(6.8 + dist * 0.65, 7.6, 13.8)
		var target_pos := Vector3(mid.x, 2.85 + dist * 0.10, mid.z + cam_z)
		_camera.position = _camera.position.lerp(target_pos, minf(1.0, 6.0 * delta))
		if _shake_strength > 0.0:
			_camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake_strength
			_shake_strength = maxf(0.0, _shake_strength - delta * 1.6)
		_camera.look_at(mid + Vector3(0, 1.25, 0), Vector3.UP)

	match _phase:
		"intro":
			_phase_timer -= delta
			if _phase_timer <= 0.7 and _banner_lbl.text != "FIGHT!":
				_banner_lbl.text = "FIGHT!"
				AudioManager.play_sfx("relay_on")
			if _phase_timer <= 0.0:
				_banner_lbl.visible = false
				_phase = "fight"
				_player_fighter.match_active = true
				_enemy_fighter.match_active = true
		"fight":
			if _flash_timer > 0.0:
				_flash_timer -= delta
				if _flash_timer <= 0.0 and _banner_lbl.visible:
					_banner_lbl.visible = false
			_round_timer = maxf(0.0, _round_timer - delta)
			_timer_lbl.text = str(int(ceilf(_round_timer)))
			if _round_timer <= 0.0:
				_on_fighter_ko(_enemy_fighter if _player_fighter.hp >= _enemy_fighter.hp else _player_fighter)
		"round_end":
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				if _p_rounds >= 2 or _e_rounds >= 2:
					_finish_match()
				else:
					_round_num += 1
					_start_round()

func _finish_match() -> void:
	_phase = "match_end"
	_banner_lbl.visible = false
	_end_panel.visible = true
	if _p_rounds >= 2:
		_end_title.text = "VITTORIA! — CAMPIONE"
		_end_title.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
		GameState.record_tournament_win(_player_fighter.fighter_id)
	else:
		_end_title.text = "SCONFITTA — RITENTA"
		_end_title.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_tree().change_scene_to_file(TITLE_SCENE_PATH)
