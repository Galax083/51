extends Node3D

## Controller principale degli scontri 1v1 nell'Antico Torneo Shadow Slug (v0.6 unificata).
## Combina: 4 pulsanti + combo, Presa (G / J+K), Super/Rage (L+U), raggi beam,
## trappole runiche, fruste pull, raffiche, VS Splash Owl Cave, HUD a segmenti,
## 3 modalità camera ([T]), drop fisico dell'arma al K.O. e Lista Mosse [V] adattativa.

const TITLE_SCENE_PATH := "res://scenes/title/title_screen.tscn"
const CAM_MODE_NAMES := ["AUTO-ORBITA", "CLASSICA 2.5D", "DINAMICA SPALLA"]

var _env: Environment
var _camera: Camera3D
var _player_fighter: FighterActor
var _enemy_fighter: FighterActor
var _bounds_radius: float = 8.8
var _arena_name_cached: String = "ARENA"

var _p_rounds: int = 0
var _e_rounds: int = 0
var _round_num: int = 1
var _round_timer: float = 99.0
var _phase: String = "intro"
var _phase_timer: float = 1.6
var _flash_timer: float = 0.0
var _hitstop_timer: float = 0.0
var _shake_strength: float = 0.0
var _super_zoom_timer: float = 0.0
var _cam_side_sign: float = 1.0
var _cam_pos_smooth := Vector3(0, 2.8, 9.2)
var _cam_look_smooth := Vector3(0, 1.2, 0)
var _vfx_list: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _traps: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _dropped_weapons: Array[RigidBody3D] = []

var _p_hp_bar: UiThemeFactory.SegmentedBar
var _e_hp_bar: UiThemeFactory.SegmentedBar
var _p_super_bar: UiThemeFactory.SegmentedBar
var _p_rage_bar: UiThemeFactory.SegmentedBar
var _e_rage_bar: UiThemeFactory.SegmentedBar
var _p_info_lbl: Label
var _e_info_lbl: Label
var _p_status_lbl: Label
var _e_status_lbl: Label
var _p_move_lbl: Label
var _p_chain_lbl: Label
var _cam_mode_lbl: Label
var _controls_bar: Label
var _timer_lbl: Label
var _banner_lbl: Label
var _combo_lbl: Label
var _movelist_panel: PanelContainer
var _movelist_body: Label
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
	if has_node("/root/InputPromptManager"):
		InputPromptManager.input_device_changed.connect(func(_d: String): _refresh_controls_and_movelist())

	var arena_data := ArenaBuilder.build_arena(arena_id)
	add_child(arena_data["root"])
	_env = arena_data["env"]
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_camera = Camera3D.new()
	_camera.name = "MatchCamera"
	_camera.fov = 50.0
	_camera.position = _cam_pos_smooth
	_camera.current = true
	add_child(_camera)

	_bounds_radius = float(arena_data.get("bounds_radius", 8.8))

	_player_fighter = FighterActor.new()
	_player_fighter.name = "PlayerFighter"
	add_child(_player_fighter)
	_player_fighter.setup(p_id, p_form, false, _bounds_radius)

	_enemy_fighter = FighterActor.new()
	_enemy_fighter.name = "EnemyFighter"
	add_child(_enemy_fighter)
	_enemy_fighter.setup(e_id, "", true, _bounds_radius)

	_player_fighter.opponent = _enemy_fighter
	_enemy_fighter.opponent = _player_fighter

	_player_fighter.hp_changed.connect(func(hp: float, mx: float): _p_hp_bar.ratio = hp / maxf(1.0, mx))
	_player_fighter.super_cd_changed.connect(func(r: float): _p_super_bar.ratio = r)
	_player_fighter.rage_changed.connect(func(rg: float): _p_rage_bar.ratio = rg / FighterActor.MAX_RAGE)
	_player_fighter.combo_sequence_changed.connect(func(txt: String): _p_chain_lbl.text = txt)
	_player_fighter.statuses_changed.connect(func(st: Array): _update_status_label(_p_status_lbl, st))
	_player_fighter.form_changed.connect(func(_fl: String):
		_update_name_labels()
		_refresh_movelist_text()
		_flash_banner("%s!" % _player_fighter.get_form_label(), 0.7)
	)
	_connect_fighter_vfx(_player_fighter)

	_enemy_fighter.hp_changed.connect(func(hp: float, mx: float): _e_hp_bar.ratio = hp / maxf(1.0, mx))
	_enemy_fighter.rage_changed.connect(func(rg: float): _e_rage_bar.ratio = rg / FighterActor.MAX_RAGE)
	_enemy_fighter.statuses_changed.connect(func(st: Array): _update_status_label(_e_status_lbl, st))
	_enemy_fighter.form_changed.connect(func(_fl: String): _update_name_labels())
	_connect_fighter_vfx(_enemy_fighter)

	_build_hud(arena_id)
	_refresh_controls_and_movelist()
	_start_round()

func _connect_fighter_vfx(f: FighterActor) -> void:
	f.move_triggered.connect(_on_move_triggered)
	f.projectile_requested.connect(_on_projectile_requested)
	f.beam_requested.connect(_on_beam_requested)
	f.trap_requested.connect(_on_trap_requested)
	f.pull_requested.connect(_on_pull_requested)
	f.attack_landed.connect(_on_attack_landed)
	f.status_tick_damaged.connect(_on_status_tick)
	f.knocked_out.connect(_on_fighter_ko)
	f.weapon_dropped.connect(_on_weapon_dropped)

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

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 30
	top.offset_right = -30
	top.offset_top = 16
	top.offset_bottom = 136
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 18)
	root.add_child(top)

	var p_col := VBoxContainer.new()
	p_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_col.add_theme_constant_override("separation", 4)
	top.add_child(p_col)
	_p_info_lbl = Label.new()
	_p_info_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	p_col.add_child(_p_info_lbl)
	_p_hp_bar = UiThemeFactory.SegmentedBar.new(20, UiThemeFactory.COL_ACCENT, Vector2(0, 24))
	_p_hp_bar.ratio = 1.0
	p_col.add_child(_p_hp_bar)

	var p_sub := HBoxContainer.new()
	p_sub.add_theme_constant_override("separation", 12)
	p_col.add_child(p_sub)
	var sup_tag := Label.new()
	sup_tag.text = "SUPER"
	sup_tag.add_theme_font_size_override("font_size", 11)
	sup_tag.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	p_sub.add_child(sup_tag)
	_p_super_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_CYAN, Vector2(130, 10))
	_p_super_bar.ratio = 1.0
	p_sub.add_child(_p_super_bar)
	var rg_tag := Label.new()
	rg_tag.text = "RAGE"
	rg_tag.add_theme_font_size_override("font_size", 11)
	rg_tag.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	p_sub.add_child(rg_tag)
	_p_rage_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_WARN, Vector2(130, 10))
	_p_rage_bar.ratio = 0.0
	p_sub.add_child(_p_rage_bar)

	_p_status_lbl = Label.new()
	_p_status_lbl.add_theme_font_size_override("font_size", 12)
	p_col.add_child(_p_status_lbl)

	var mid_col := VBoxContainer.new()
	mid_col.custom_minimum_size = Vector2(118, 0)
	mid_col.add_theme_constant_override("separation", 2)
	top.add_child(mid_col)
	_timer_lbl = Label.new()
	_timer_lbl.text = "99"
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 38)
	_timer_lbl.add_theme_color_override("font_color", Color.WHITE)
	mid_col.add_child(_timer_lbl)
	_cam_mode_lbl = Label.new()
	_cam_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cam_mode_lbl.add_theme_font_size_override("font_size", 10)
	_cam_mode_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	mid_col.add_child(_cam_mode_lbl)

	var e_col := VBoxContainer.new()
	e_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_col.add_theme_constant_override("separation", 4)
	top.add_child(e_col)
	_e_info_lbl = Label.new()
	_e_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_e_info_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	e_col.add_child(_e_info_lbl)
	_e_hp_bar = UiThemeFactory.SegmentedBar.new(20, UiThemeFactory.COL_DANGER, Vector2(0, 24))
	_e_hp_bar.ratio = 1.0
	e_col.add_child(_e_hp_bar)
	_e_rage_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_WARN, Vector2(160, 10))
	_e_rage_bar.ratio = 0.0
	_e_rage_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	e_col.add_child(_e_rage_bar)
	_e_status_lbl = Label.new()
	_e_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_e_status_lbl.add_theme_font_size_override("font_size", 12)
	e_col.add_child(_e_status_lbl)

	_p_move_lbl = Label.new()
	_p_move_lbl.position = Vector2(36, 128)
	_p_move_lbl.add_theme_font_size_override("font_size", 16)
	_p_move_lbl.add_theme_color_override("font_color", Color("#9be8ff"))
	root.add_child(_p_move_lbl)

	_p_chain_lbl = Label.new()
	_p_chain_lbl.position = Vector2(36, 152)
	_p_chain_lbl.add_theme_font_size_override("font_size", 14)
	_p_chain_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	root.add_child(_p_chain_lbl)

	_combo_lbl = Label.new()
	_combo_lbl.position = Vector2(36, 178)
	_combo_lbl.add_theme_font_size_override("font_size", 28)
	_combo_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	root.add_child(_combo_lbl)

	_banner_lbl = Label.new()
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_banner_lbl.offset_left = -380
	_banner_lbl.offset_right = 380
	_banner_lbl.offset_top = -50
	_banner_lbl.offset_bottom = 50
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.add_theme_font_size_override("font_size", 46)
	_banner_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	root.add_child(_banner_lbl)

	# Poster intro VS Owl Cave (v5.1.4)
	if ResourceLoader.exists("res://assets/ui/vs_owl_cave.jpg") and _round_num == 1:
		var vs_rect := TextureRect.new()
		vs_rect.name = "VsSplashBanner"
		vs_rect.texture = load("res://assets/ui/vs_owl_cave.jpg")
		vs_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vs_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		vs_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		vs_rect.modulate = Color(1, 1, 1, 0.86)
		vs_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(vs_rect)
		var tw := create_tween()
		tw.tween_interval(0.9)
		tw.tween_property(vs_rect, "modulate:a", 0.0, 0.55)
		tw.tween_callback(vs_rect.queue_free)

	_movelist_panel = PanelContainer.new()
	_movelist_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_movelist_panel.offset_left = -400
	_movelist_panel.offset_right = -24
	_movelist_panel.offset_top = -190
	_movelist_panel.offset_bottom = 190
	_movelist_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, Color(0.02, 0.06, 0.03, 0.94), 2))
	_movelist_panel.visible = false
	root.add_child(_movelist_panel)
	UiThemeFactory.add_corner_brackets(_movelist_panel, UiThemeFactory.COL_ACCENT, 16.0, 2.5)
	_movelist_body = Label.new()
	_movelist_body.add_theme_font_size_override("font_size", 13)
	_movelist_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_movelist_panel.add_child(_movelist_body)

	var arena_info := GameDatabase.get_arena(arena_id)
	_arena_name_cached = str(arena_info.get("name", "ARENA"))
	_controls_bar = Label.new()
	_controls_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_controls_bar.offset_left = 14
	_controls_bar.offset_right = -14
	_controls_bar.offset_top = -34
	_controls_bar.offset_bottom = -6
	_controls_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_bar.add_theme_font_size_override("font_size", 12)
	_controls_bar.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	root.add_child(_controls_bar)

	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -260
	_end_panel.offset_right = 260
	_end_panel.offset_top = -120
	_end_panel.offset_bottom = 120
	_end_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2))
	_end_panel.visible = false
	root.add_child(_end_panel)
	UiThemeFactory.add_corner_brackets(_end_panel, UiThemeFactory.COL_ACCENT, 18.0, 2.5)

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

func _refresh_controls_and_movelist() -> void:
	if _controls_bar:
		_controls_bar.text = InputPromptManager.format_tokens(
			"%s  •  {MOVE} Muovi  {DASH} Dash  {ATK1} A1  {ATK2} A2  {ATK3} A3  {ATK4} A4  {GRAB} Presa  {SUPER} Super  {BLOCK} Parata  {TRANSFORM} Forma  {AUTO_CAM} Cam  {MOVELIST} Mosse" % _arena_name_cached
		)
	if _cam_mode_lbl:
		_cam_mode_lbl.text = InputPromptManager.format_tokens("{AUTO_CAM} %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode % CAM_MODE_NAMES.size()])
	_refresh_movelist_text()

func _refresh_movelist_text() -> void:
	if _movelist_body == null or _player_fighter == null:
		return
	var ms := _player_fighter.moveset
	var btns: Dictionary = ms.get("buttons", {})
	var combos: Dictionary = ms.get("combos", {})
	var lines: Array[String] = []
	lines.append("LISTA MOSSE — %s [%s]" % [_player_fighter.fighter_id.to_upper(), _player_fighter.get_form_label()])
	lines.append("%s  •  %s" % [str(ms.get("archetype", "")), InputPromptManager.get_device_label()])
	lines.append("────────────────────────────")
	lines.append(InputPromptManager.format_tokens("1 {ATK1}: %s" % str(btns.get("1", {}).get("name", "-"))))
	lines.append(InputPromptManager.format_tokens("2 {ATK2}: %s" % str(btns.get("2", {}).get("name", "-"))))
	lines.append(InputPromptManager.format_tokens("3 {ATK3}: %s" % str(btns.get("3", {}).get("name", "-"))))
	lines.append(InputPromptManager.format_tokens("4 {ATK4}: %s" % str(btns.get("4", {}).get("name", "-"))))
	lines.append("")
	lines.append("COMBO:")
	for k in combos.keys():
		lines.append("  %s → %s" % [str(k), str(combos[k].get("name", ""))])
	lines.append("")
	lines.append(InputPromptManager.format_tokens("PRESA {GRAB}: %s" % str(ms.get("grab", {}).get("name", "-"))))
	lines.append(InputPromptManager.format_tokens("SUPER {SUPER}: %s" % str(ms.get("super", {}).get("name", "-"))))
	_movelist_body.text = "\n".join(lines)

func _update_status_label(lbl: Label, statuses: Array) -> void:
	if lbl == null:
		return
	var tags: Array[String] = []
	for s in statuses:
		var meta: Dictionary = CombatDatabase.STATUS_META.get(str(s), {})
		tags.append("[%s]" % str(meta.get("short", s)))
	lbl.text = "  ".join(tags)
	if not statuses.is_empty():
		var first_meta: Dictionary = CombatDatabase.STATUS_META.get(str(statuses[0]), {})
		lbl.add_theme_color_override("font_color", first_meta.get("color", Color.WHITE))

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
	for dw in _dropped_weapons:
		if is_instance_valid(dw):
			dw.queue_free()
	_dropped_weapons.clear()
	_round_timer = 99.0
	_phase = "intro"
	_phase_timer = 1.6
	_player_fighter.match_active = false
	_enemy_fighter.match_active = false
	_player_fighter.reset_for_round(Vector3(-3.0, 0.2, 0.0))
	_enemy_fighter.reset_for_round(Vector3(3.0, 0.2, 0.0))
	_banner_lbl.text = "ROUND %d" % _round_num
	_banner_lbl.visible = true
	_combo_lbl.text = ""
	_p_move_lbl.text = ""
	_p_chain_lbl.text = ""
	_update_name_labels()

func _on_weapon_dropped(_victim: FighterActor, w_node: Node3D) -> void:
	var gt: Transform3D = w_node.get_meta("detached_global_transform", Transform3D.IDENTITY)
	var rb := RigidBody3D.new()
	rb.name = "DroppedWeapon"
	rb.global_transform = gt
	rb.mass = 2.0
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.18, 0.18, 0.95)
	col.shape = bs
	rb.add_child(col)
	w_node.position = Vector3.ZERO
	w_node.rotation = Vector3.ZERO
	rb.add_child(w_node)
	add_child(rb)
	rb.apply_central_impulse(Vector3(randf_range(-3.0, 3.0), 4.8, randf_range(-3.0, 3.0)))
	rb.apply_torque_impulse(Vector3(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)))
	_dropped_weapons.append(rb)

func _on_move_triggered(attacker: FighterActor, mv: Dictionary) -> void:
	var trail_col: Color = mv.get("trail", Color.WHITE)
	var kind := str(mv.get("kind", "melee"))
	var mv_name := str(mv.get("name", "")).to_upper()
	if attacker == _player_fighter:
		_p_move_lbl.text = "» " + mv_name
		_p_move_lbl.add_theme_color_override("font_color", trail_col)
	var an := str(mv.get("anim", ""))
	if an == "super_art" or an == "overdrive_pose":
		_super_zoom_timer = 0.55
		_flash_banner(mv_name + "!", 0.75)
	if kind == "aoe":
		_spawn_ring_vfx(attacker.global_position + Vector3(0, 0.2, 0), trail_col, float(mv.get("reach", 4.6)))
	elif kind == "melee" or kind == "dash" or kind == "grab":
		var tgt := attacker.opponent.global_position if attacker.opponent else attacker.global_position + Vector3.FORWARD
		_spawn_slash_arc(attacker.global_position + Vector3(0, 1.15, 0), trail_col, tgt)

func _on_projectile_requested(attacker: FighterActor, mv: Dictionary, origin: Vector3, forward: Vector3) -> void:
	var col: Color = mv.get("proj_color", Color("#d066ff"))
	var spd := float(mv.get("proj_speed", 20.0))
	var burst := maxi(1, int(mv.get("burst_count", 1)))
	for b in range(burst):
		var spread := (float(b) - float(burst - 1) * 0.5) * 0.08
		var dir := forward.rotated(Vector3.UP, spread)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.25 if burst > 1 else 0.30
		sm.height = sm.radius * 2.0
		mi.mesh = sm
		mi.material_override = CharacterModelBuilder.make_pbr_mat(col, 0.08, 0.0, false, col, 5.5)
		mi.position = origin + dir * (float(b) * 0.45)
		add_child(mi)
		var pl := OmniLight3D.new()
		pl.light_color = col; pl.light_energy = 2.8; pl.omni_range = 5.5
		mi.add_child(pl)
		_projectiles.append({"node": mi, "vel": dir * spd, "attacker": attacker, "move": mv, "dmg_scale": 1.0 / float(burst), "life": 1.6})

func _spawn_line_fx(origin: Vector3, end_pos: Vector3, color: Color, radius: float, dur: float) -> void:
	var vec := end_pos - origin
	var length := maxf(0.1, vec.length())
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius * 1.15
	cm.height = length
	mi.mesh = cm
	mi.material_override = CharacterModelBuilder.make_pbr_mat(color, 0.06, 0.0, false, color, 6.2)
	add_child(mi)
	mi.global_position = (origin + end_pos) * 0.5
	var up := vec.normalized()
	if absf(up.dot(Vector3.UP)) < 0.99:
		mi.look_at(end_pos, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_vfx_list.append({"kind": "beam", "node": mi, "t": 0.0, "dur": dur, "target": 0.05})

func _on_beam_requested(_attacker: FighterActor, mv: Dictionary, origin: Vector3, end_pos: Vector3) -> void:
	var col: Color = mv.get("trail", Color("#5ce1ff"))
	var an := str(mv.get("anim", ""))
	_spawn_line_fx(origin, end_pos, col, 0.24 if (an == "super_art" or an == "overdrive_pose") else 0.14, 0.28)
	_shake_strength = maxf(_shake_strength, 0.26)

func _on_pull_requested(_attacker: FighterActor, mv: Dictionary, origin: Vector3, target_pos: Vector3) -> void:
	var col: Color = mv.get("trail", Color("#ff2b4a"))
	_spawn_line_fx(origin, target_pos, col, 0.07, 0.22)

func _on_trap_requested(attacker: FighterActor, mv: Dictionary, target_pos: Vector3) -> void:
	var col: Color = mv.get("trail", Color("#b466ff"))
	var rad := float(mv.get("trap_radius", 2.9))
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = rad * 0.72
	tm.outer_radius = rad * 0.85
	mi.mesh = tm
	mi.material_override = CharacterModelBuilder.make_pbr_mat(col, 0.12, 0.0, false, col, 3.8)
	mi.position = Vector3(target_pos.x, 0.08, target_pos.z)
	add_child(mi)
	_traps.append({"node": mi, "pos": Vector3(target_pos.x, 0.0, target_pos.z), "radius": rad, "timer": 0.55, "attacker": attacker, "move": mv, "color": col})

func _spawn_ring_vfx(pos: Vector3, color: Color, target_scale: float) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.78
	tm.outer_radius = 0.96
	mi.mesh = tm
	mi.material_override = CharacterModelBuilder.make_pbr_mat(color, 0.1, 0.0, false, color, 4.6)
	mi.position = pos
	mi.scale = Vector3(0.3, 0.3, 0.3)
	add_child(mi)
	_vfx_list.append({"kind": "ring", "node": mi, "t": 0.0, "dur": 0.42, "target": target_scale})

func _spawn_slash_arc(origin: Vector3, color: Color, target: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.18
	mi.mesh = tm
	mi.material_override = CharacterModelBuilder.make_pbr_mat(color, 0.08, 0.0, false, color, 4.4)
	mi.position = origin
	mi.rotation_degrees = Vector3(randf_range(-30, 30), atan2(target.x - origin.x, target.z - origin.z) * 57.3, randf_range(-40, 40))
	mi.scale = Vector3(0.65, 0.28, 0.65)
	add_child(mi)
	_vfx_list.append({"kind": "slash", "node": mi, "t": 0.0, "dur": 0.16, "target": 1.35})

func _spawn_popup(pos: Vector3, text: String, color: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos + Vector3(randf_range(-0.3, 0.3), 1.85, 0.0)
	lbl.modulate = color
	lbl.font_size = 42
	lbl.outline_size = 10
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)
	_popups.append({"node": lbl, "life": 0.85, "vel_y": 1.65})

func _on_status_tick(victim: FighterActor, dmg: float, status_id: String) -> void:
	var meta: Dictionary = CombatDatabase.STATUS_META.get(status_id, {})
	var col: Color = meta.get("color", Color.WHITE)
	_spawn_popup(victim.global_position, "-%d %s" % [int(ceilf(dmg)), str(meta.get("short", status_id))], col)
	_spawn_burst(victim.global_position + Vector3(0, 1.1, 0), col, 5)

func _on_attack_landed(attacker: FighterActor, victim: FighterActor, dmg: float, mv: Dictionary, is_blocked: bool, is_finisher: bool, applied_status: String) -> void:
	var pos := victim.global_position + Vector3(0, 1.15, 0)
	var base_dmg := float(mv.get("dmg", 7.0))
	var is_heavy := base_dmg >= 14.0
	var an := str(mv.get("anim", ""))
	var is_super := an == "super_art" or an == "overdrive_pose"
	_shake_strength = maxf(_shake_strength, 0.46 if (is_finisher or is_super) else (0.22 if is_heavy else 0.10))
	_hitstop_timer = 0.15 if (is_finisher or is_super) else (0.065 if is_heavy else 0.030)

	if is_blocked:
		_spawn_burst(pos, Color("#88c8ff"), 6)
		_spawn_popup(victim.global_position, "PARATA -%d" % int(roundf(dmg)), Color("#88c8ff"))
	else:
		var burst_col := Color("#ff182e") if GameState.gore_enabled else Color("#39ff6d")
		_spawn_burst(pos, burst_col, 22 if (is_finisher or is_super) else (12 if is_heavy else 6))
		_spawn_popup(victim.global_position, "-%d" % int(roundf(dmg)), mv.get("trail", Color.WHITE))
		if str(mv.get("kind", "")) == "grab":
			_spawn_popup(victim.global_position + Vector3(0, 0.65, 0), "PRESA!", Color("#ffb833"))
		if not applied_status.is_empty():
			var meta: Dictionary = CombatDatabase.STATUS_META.get(applied_status, {})
			_spawn_popup(victim.global_position + Vector3(0, 0.35, 0), "%s!" % str(meta.get("label", applied_status)), meta.get("color", Color.YELLOW))

	if attacker == _player_fighter and not is_blocked and attacker.combo_hits >= 2:
		_combo_lbl.text = "%d HIT COMBO!" % attacker.combo_hits
	if is_finisher:
		_banner_lbl.text = "BRUTAL! / FATALITY!"
		_banner_lbl.visible = true

func _spawn_burst(pos: Vector3, color: Color, count: int) -> void:
	var mat := CharacterModelBuilder.make_pbr_mat(color, 0.12, 0.0, false, color, 4.4)
	for i in range(count):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.10, 0.10, 0.10)
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		add_child(mi)
		var v := Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.6), randf_range(-1.0, 1.0)).normalized() * randf_range(4.2, 10.5)
		_vfx_list.append({"kind": "spark", "node": mi, "vel": v, "life": 0.45})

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

func _update_tournament_camera(delta: float) -> void:
	if not (_player_fighter and _enemy_fighter and _camera):
		return
	var p1 := _player_fighter.global_position
	var p2 := _enemy_fighter.global_position
	var mid := (p1 + p2) * 0.5
	var sep_vec := p2 - p1
	sep_vec.y = 0.0
	var dist := maxf(1.8, sep_vec.length())
	var mode := GameState.tournament_cam_mode % CAM_MODE_NAMES.size()
	var zoom_bias := -1.8 if _super_zoom_timer > 0.0 else 0.0

	var cam_dir := Vector3(0, 0, 1)
	var cam_dist := clampf(5.6 + dist * 0.65 + zoom_bias, 4.8, 12.6)
	var cam_h := 2.45 + maxf(p1.y, p2.y) * 0.45 + dist * 0.09

	if mode == 0 and sep_vec.length_squared() > 0.25:
		var axis := sep_vec.normalized()
		var auto_side := Vector3(-axis.z, 0.0, axis.x)
		if auto_side.dot(Vector3(0, 0, 1)) < -0.55 and _cam_side_sign > 0.0:
			_cam_side_sign = -1.0
		elif auto_side.dot(Vector3(0, 0, 1)) > 0.55 and _cam_side_sign < 0.0:
			_cam_side_sign = 1.0
		cam_dir = (auto_side * _cam_side_sign).normalized()
	elif mode == 2 and sep_vec.length_squared() > 0.25:
		var axis := sep_vec.normalized()
		var side := Vector3(-axis.z, 0.0, axis.x)
		cam_dir = (side * 0.78 - axis * 0.62).normalized()
		cam_dist = clampf(4.9 + dist * 0.58 + zoom_bias, 4.4, 11.4)
		cam_h = 2.65 + dist * 0.08

	var target_pos := mid + cam_dir * cam_dist
	target_pos.y = maxf(1.45, cam_h)
	var flat_cam := Vector2(target_pos.x, target_pos.z)
	var max_cam_r := _bounds_radius + 3.2
	if flat_cam.length() > max_cam_r:
		flat_cam = flat_cam.normalized() * max_cam_r
		target_pos.x = flat_cam.x
		target_pos.z = flat_cam.y

	_cam_pos_smooth = _cam_pos_smooth.lerp(target_pos, minf(1.0, 5.5 * delta))
	_cam_look_smooth = _cam_look_smooth.lerp(mid + Vector3(0, 1.25, 0), minf(1.0, 8.0 * delta))

	var final_pos := _cam_pos_smooth
	if _shake_strength > 0.0:
		final_pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake_strength
		_shake_strength = maxf(0.0, _shake_strength - delta * 1.8)
	_camera.global_position = final_pos
	if _camera.global_position.distance_to(_cam_look_smooth) > 0.1:
		_camera.look_at(_cam_look_smooth, Vector3.UP)

func _process(delta: float) -> void:
	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		return

	if _super_zoom_timer > 0.0:
		_super_zoom_timer -= delta

	for i in range(_traps.size() - 1, -1, -1):
		var tr: Dictionary = _traps[i]
		tr["timer"] = float(tr["timer"]) - delta
		var tn: Node3D = tr["node"]
		if is_instance_valid(tn):
			tn.rotation.y += delta * 4.5
		if float(tr["timer"]) <= 0.0:
			var tpos: Vector3 = tr["pos"]
			var rad: float = float(tr["radius"])
			var att: FighterActor = tr["attacker"]
			var mv: Dictionary = tr["move"]
			_spawn_ring_vfx(tpos + Vector3(0, 0.25, 0), tr["color"], rad)
			AudioManager.play_sfx("slam")
			if is_instance_valid(att) and att.opponent and is_instance_valid(att.opponent) and att.opponent._state != "ko":
				var flat_dist := Vector2(att.opponent.global_position.x - tpos.x, att.opponent.global_position.z - tpos.z).length()
				if flat_dist <= rad:
					att.apply_move_to_victim(mv, att.opponent)
			if is_instance_valid(tn):
				tn.queue_free()
			_traps.remove_at(i)

	for i in range(_projectiles.size() - 1, -1, -1):
		var pr: Dictionary = _projectiles[i]
		pr["life"] = float(pr["life"]) - delta
		var n: Node3D = pr["node"]
		var att: FighterActor = pr["attacker"]
		var mv: Dictionary = pr["move"]
		if is_instance_valid(n):
			n.position += pr["vel"] * delta
			if is_instance_valid(att) and att.opponent and is_instance_valid(att.opponent) and att.opponent._state != "ko":
				if n.global_position.distance_to(att.opponent.global_position + Vector3(0, 1.15, 0)) < 1.25:
					att.apply_move_to_victim(mv, att.opponent, float(pr.get("dmg_scale", 1.0)))
					pr["life"] = 0.0
		if float(pr["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_projectiles.remove_at(i)

	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		pop["life"] = float(pop["life"]) - delta
		var lbl: Label3D = pop["node"]
		if is_instance_valid(lbl):
			lbl.position.y += float(pop["vel_y"]) * delta
			lbl.modulate.a = clampf(float(pop["life"]) / 0.85, 0.0, 1.0)
		if float(pop["life"]) <= 0.0:
			if is_instance_valid(lbl):
				lbl.queue_free()
			_popups.remove_at(i)

	for i in range(_vfx_list.size() - 1, -1, -1):
		var p: Dictionary = _vfx_list[i]
		var kind := str(p.get("kind", "spark"))
		var n: Node3D = p["node"]
		if kind == "spark":
			p["life"] = float(p["life"]) - delta
			var vel: Vector3 = p["vel"]
			vel.y -= 16.0 * delta
			p["vel"] = vel
			if is_instance_valid(n):
				n.position += vel * delta
			if float(p["life"]) <= 0.0:
				if is_instance_valid(n): n.queue_free()
				_vfx_list.remove_at(i)
		elif kind == "beam":
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var thin := lerpf(1.0, 0.08, prog)
				n.scale = Vector3(thin, 1.0, thin)
			if prog >= 1.0:
				if is_instance_valid(n): n.queue_free()
				_vfx_list.remove_at(i)
		else:
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var s := lerpf(0.35, float(p["target"]), prog)
				n.scale = Vector3(s, s if kind == "ring" else 0.25, s)
			if prog >= 1.0:
				if is_instance_valid(n): n.queue_free()
				_vfx_list.remove_at(i)

	_update_tournament_camera(delta)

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
	elif event.is_action_pressed("movelist"):
		if _movelist_panel:
			_movelist_panel.visible = not _movelist_panel.visible
	elif event.is_action_pressed("toggle_auto_cam"):
		GameState.tournament_cam_mode = (GameState.tournament_cam_mode + 1) % CAM_MODE_NAMES.size()
		_cam_mode_lbl.text = InputPromptManager.format_tokens("{AUTO_CAM} %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode])
		_flash_banner("CAMERA: %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode], 0.8)
