extends Node3D

## Controller principale degli scontri 1v1 nell'Antico Torneo Shadow Slug (v0.6 unificata).
## Combina: 4 pulsanti + combo, Presa (G / J+K), Super/Rage (L+U), raggi beam,
## trappole runiche, fruste pull, raffiche, VS Splash Owl Cave, HUD a segmenti,
## 3 modalità camera ([T]), drop fisico dell'arma al K.O. e Lista Mosse [V] adattativa.

const TITLE_SCENE_PATH := "res://scenes/title/title_screen.tscn"
const CAM_MODE_NAMES := ["STORM AUTO-CAM", "CLASSICA 2.5D", "SPALLA P1"]

var _env: Environment
var _cam_pivot: Node3D
var _cam_spring: SpringArm3D
var _camera: Camera3D
var _cut_camera: Camera3D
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
var _cut_timer: float = 0.0
var _cut_kind: String = ""
var _cut_focus_attacker: FighterActor = null
var _cut_focus_victim: FighterActor = null
var _cam_side_sign: float = 1.0
var _cam_orbit_held: bool = false
var _manual_yaw_offset: float = 0.0
var _manual_pitch_offset: float = 0.0
var _manual_cam_timer: float = 0.0
var _cam_spring_len_smooth: float = 7.4
var _cam_fov_smooth: float = 50.0
var _cam_look_smooth := Vector3(0, 1.25, 0)
var _vfx_list: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _traps: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _dropped_weapons: Array[RigidBody3D] = []

var _p_hp_bar: UiThemeFactory.SegmentedBar
var _e_hp_bar: UiThemeFactory.SegmentedBar
var _p_hp_lbl: Label
var _e_hp_lbl: Label
var _p_sp_bar: UiThemeFactory.SegmentedBar
var _e_sp_bar: UiThemeFactory.SegmentedBar
var _p_jp_bar: UiThemeFactory.SegmentedBar
var _e_jp_bar: UiThemeFactory.SegmentedBar
var _p_sub_lbl: Label
var _e_sub_lbl: Label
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
var _last_round_sec: int = -1

func _on_input_device_changed(_d: String) -> void:
	_refresh_controls_and_movelist()

func _ready() -> void:
	var match_cfg := GameState.pending_match
	var p_id := str(match_cfg.get("player_id", "nastysean"))
	var p_form := str(match_cfg.get("form_id", ""))
	var e_id := str(match_cfg.get("opponent_id", "sonny_sawjer"))
	var arena_id := str(match_cfg.get("arena_id", "owl_cave_arena"))

	RenderPipeline2026.configure_viewport(get_viewport())
	SteamManager.set_rich_presence("Torneo Shadow Slug — %s vs %s" % [p_id.to_upper(), e_id.to_upper()])
	AudioManager.play_music("slug_lofi")
	GameState.settings_changed.connect(_on_settings_changed)
	if has_node("/root/InputPromptManager"):
		InputPromptManager.input_device_changed.connect(_on_input_device_changed)

	var arena_data := ArenaBuilder.build_arena(arena_id)
	add_child(arena_data["root"])
	_env = arena_data["env"]
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_cam_pivot = Node3D.new()
	_cam_pivot.name = "MatchCameraPivot"
	_cam_pivot.position = _cam_look_smooth
	add_child(_cam_pivot)

	_cam_spring = SpringArm3D.new()
	_cam_spring.name = "MatchCameraSpring"
	_cam_spring.collision_mask = CollisionLayers.CAMERA_MASK
	var sp := SphereShape3D.new()
	sp.radius = 0.28
	_cam_spring.shape = sp
	_cam_spring.margin = 0.25
	_cam_spring.spring_length = _cam_spring_len_smooth
	_cam_pivot.add_child(_cam_spring)

	_camera = Camera3D.new()
	_camera.name = "MatchCamera"
	_camera.fov = _cam_fov_smooth
	_camera.position = Vector3.ZERO
	_camera.current = true
	_cam_spring.add_child(_camera)

	_cut_camera = Camera3D.new()
	_cut_camera.name = "CameraCut"
	_cut_camera.fov = 40.0
	_cut_camera.current = false
	add_child(_cut_camera)

	_bounds_radius = float(arena_data.get("bounds_radius", 8.8))

	_player_fighter = FighterActor.new()
	_player_fighter.name = "PlayerFighter"
	add_child(_player_fighter)
	_player_fighter.setup(p_id, p_form, false, _bounds_radius)

	_enemy_fighter = FighterActor.new()
	_enemy_fighter.name = "EnemyFighter"
	add_child(_enemy_fighter)
	_enemy_fighter.setup(e_id, "", true, _bounds_radius)

	_cam_spring.add_excluded_object(_player_fighter.get_rid())
	_cam_spring.add_excluded_object(_enemy_fighter.get_rid())

	_player_fighter.opponent = _enemy_fighter
	_enemy_fighter.opponent = _player_fighter

	_player_fighter.hp_changed.connect(func(hp_v: float, mx: float):
		_p_hp_bar.ratio = hp_v / maxf(1.0, mx)
		if _p_hp_lbl: _p_hp_lbl.text = "%d / %d HP" % [int(roundf(hp_v)), int(roundf(mx))]
	)
	_player_fighter.sp_changed.connect(func(sp_v: float, mx: float): _p_sp_bar.ratio = sp_v / maxf(1.0, mx))
	_player_fighter.jp_changed.connect(func(jp_v: float, mx: float): _p_jp_bar.ratio = jp_v / maxf(1.0, mx))
	_player_fighter.sub_cd_changed.connect(func(r: float):
		if _p_sub_lbl:
			_p_sub_lbl.text = "L1 PRONTA" if r >= 0.99 else "L1 %d%%" % int(roundf(r * 100.0))
			_p_sub_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if r >= 0.99 else UiThemeFactory.COL_MUTED)
	)
	_player_fighter.combo_sequence_changed.connect(func(txt: String): _p_chain_lbl.text = txt)
	_player_fighter.statuses_changed.connect(func(st: Array): _update_status_label(_p_status_lbl, st))
	_player_fighter.form_changed.connect(func(_fl: String):
		_update_name_labels()
		_refresh_movelist_text()
		_flash_banner("%s!" % _player_fighter.get_form_label(), 0.7)
	)
	_connect_fighter_vfx(_player_fighter)

	_enemy_fighter.hp_changed.connect(func(hp_v: float, mx: float):
		_e_hp_bar.ratio = hp_v / maxf(1.0, mx)
		if _e_hp_lbl: _e_hp_lbl.text = "%d / %d HP" % [int(roundf(hp_v)), int(roundf(mx))]
	)
	_enemy_fighter.sp_changed.connect(func(sp_v: float, mx: float): _e_sp_bar.ratio = sp_v / maxf(1.0, mx))
	_enemy_fighter.jp_changed.connect(func(jp_v: float, mx: float): _e_jp_bar.ratio = jp_v / maxf(1.0, mx))
	_enemy_fighter.sub_cd_changed.connect(func(r: float):
		if _e_sub_lbl:
			_e_sub_lbl.text = "L1 PRONTA" if r >= 0.99 else "L1 %d%%" % int(roundf(r * 100.0))
			_e_sub_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER if r >= 0.99 else UiThemeFactory.COL_MUTED)
	)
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
	f.substitution_triggered.connect(_on_substitution_triggered)
	f.guard_broken.connect(_on_guard_broken)
	f.clash_occurred.connect(_on_clash_occurred)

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
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 16
	top.offset_bottom = 128
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 14)
	root.add_child(top)

	var p_card := PanelContainer.new()
	p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_card.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1))
	top.add_child(p_card)
	UiThemeFactory.add_corner_brackets(p_card, UiThemeFactory.COL_ACCENT, 18.0, 1.2)

	var p_col := VBoxContainer.new()
	p_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_col.add_theme_constant_override("separation", 5)
	p_card.add_child(p_col)
	var p_head_row := HBoxContainer.new()
	p_col.add_child(p_head_row)
	_p_info_lbl = Label.new()
	_p_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_info_lbl.add_theme_font_size_override("font_size", 14)
	_p_info_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	p_head_row.add_child(_p_info_lbl)
	_p_hp_lbl = Label.new()
	_p_hp_lbl.text = "1000 / 1000 HP"
	_p_hp_lbl.add_theme_font_size_override("font_size", 12)
	_p_hp_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	p_head_row.add_child(_p_hp_lbl)

	_p_hp_bar = UiThemeFactory.SegmentedBar.new(20, UiThemeFactory.COL_ACCENT, Vector2(0, 20))
	_p_hp_bar.ratio = 1.0
	p_col.add_child(_p_hp_bar)

	var p_sub := HBoxContainer.new()
	p_sub.add_theme_constant_override("separation", 8)
	p_col.add_child(p_sub)
	var sp_tag := Label.new()
	sp_tag.text = "SP"
	sp_tag.add_theme_font_size_override("font_size", 10)
	sp_tag.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	p_sub.add_child(sp_tag)
	_p_sp_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_CYAN, Vector2(106, 9))
	_p_sp_bar.ratio = 0.0
	p_sub.add_child(_p_sp_bar)
	var jp_tag := Label.new()
	jp_tag.text = "JP"
	jp_tag.add_theme_font_size_override("font_size", 10)
	jp_tag.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	p_sub.add_child(jp_tag)
	_p_jp_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_WARN, Vector2(106, 9))
	_p_jp_bar.ratio = 0.0
	p_sub.add_child(_p_jp_bar)
	_p_sub_lbl = Label.new()
	_p_sub_lbl.text = "L1 PRONTA"
	_p_sub_lbl.add_theme_font_size_override("font_size", 10)
	_p_sub_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	p_sub.add_child(_p_sub_lbl)

	_p_status_lbl = Label.new()
	_p_status_lbl.add_theme_font_size_override("font_size", 11)
	_p_status_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	p_col.add_child(_p_status_lbl)

	var mid_panel := PanelContainer.new()
	mid_panel.custom_minimum_size = Vector2(148, 0)
	mid_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dynamic_island_style(UiThemeFactory.COL_ACCENT))
	top.add_child(mid_panel)
	var mid_col := VBoxContainer.new()
	mid_col.add_theme_constant_override("separation", 1)
	mid_panel.add_child(mid_col)
	_timer_lbl = Label.new()
	_timer_lbl.text = "99"
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.style_outlined_label(_timer_lbl, 38, Color.WHITE, 4)
	mid_col.add_child(_timer_lbl)
	_cam_mode_lbl = Label.new()
	_cam_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cam_mode_lbl.add_theme_font_size_override("font_size", 10)
	_cam_mode_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	mid_col.add_child(_cam_mode_lbl)

	var e_card := PanelContainer.new()
	e_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_card.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 0.45, 0.52, 0.28), UiThemeFactory.COL_BG, 1))
	top.add_child(e_card)
	UiThemeFactory.add_corner_brackets(e_card, UiThemeFactory.COL_DANGER, 18.0, 1.2)

	var e_col := VBoxContainer.new()
	e_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_col.add_theme_constant_override("separation", 5)
	e_card.add_child(e_col)
	var e_head_row := HBoxContainer.new()
	e_col.add_child(e_head_row)
	_e_hp_lbl = Label.new()
	_e_hp_lbl.text = "1000 / 1000 HP"
	_e_hp_lbl.add_theme_font_size_override("font_size", 12)
	_e_hp_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	e_head_row.add_child(_e_hp_lbl)
	_e_info_lbl = Label.new()
	_e_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_e_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_e_info_lbl.add_theme_font_size_override("font_size", 14)
	_e_info_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	e_head_row.add_child(_e_info_lbl)

	_e_hp_bar = UiThemeFactory.SegmentedBar.new(20, UiThemeFactory.COL_DANGER, Vector2(0, 20))
	_e_hp_bar.ratio = 1.0
	e_col.add_child(_e_hp_bar)
	var e_sub := HBoxContainer.new()
	e_sub.alignment = BoxContainer.ALIGNMENT_END
	e_sub.add_theme_constant_override("separation", 8)
	e_col.add_child(e_sub)
	_e_sub_lbl = Label.new()
	_e_sub_lbl.text = "L1 PRONTA"
	_e_sub_lbl.add_theme_font_size_override("font_size", 10)
	_e_sub_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	e_sub.add_child(_e_sub_lbl)
	var esp_tag := Label.new()
	esp_tag.text = "SP"
	esp_tag.add_theme_font_size_override("font_size", 10)
	esp_tag.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	e_sub.add_child(esp_tag)
	_e_sp_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_CYAN, Vector2(106, 9))
	_e_sp_bar.ratio = 0.0
	e_sub.add_child(_e_sp_bar)
	var ejp_tag := Label.new()
	ejp_tag.text = "JP"
	ejp_tag.add_theme_font_size_override("font_size", 10)
	ejp_tag.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	e_sub.add_child(ejp_tag)
	_e_jp_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_WARN, Vector2(106, 9))
	_e_jp_bar.ratio = 0.0
	e_sub.add_child(_e_jp_bar)
	_e_status_lbl = Label.new()
	_e_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_e_status_lbl.add_theme_font_size_override("font_size", 11)
	_e_status_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	e_col.add_child(_e_status_lbl)

	_p_move_lbl = Label.new()
	_p_move_lbl.position = Vector2(30, 140)
	UiThemeFactory.style_outlined_label(_p_move_lbl, 16, Color("#9be8ff"), 4)
	root.add_child(_p_move_lbl)

	_p_chain_lbl = Label.new()
	_p_chain_lbl.position = Vector2(30, 164)
	UiThemeFactory.style_outlined_label(_p_chain_lbl, 14, UiThemeFactory.COL_ACCENT, 4)
	root.add_child(_p_chain_lbl)

	_combo_lbl = Label.new()
	_combo_lbl.position = Vector2(30, 190)
	UiThemeFactory.style_combo_label(_combo_lbl, 30, UiThemeFactory.COL_WARN)
	root.add_child(_combo_lbl)

	_banner_lbl = Label.new()
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_banner_lbl.offset_left = -380
	_banner_lbl.offset_right = 380
	_banner_lbl.offset_top = -50
	_banner_lbl.offset_bottom = 50
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.style_outlined_label(_banner_lbl, 46, UiThemeFactory.COL_ACCENT, 6)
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
	_movelist_panel.offset_left = -460
	_movelist_panel.offset_right = -22
	_movelist_panel.offset_top = -250
	_movelist_panel.offset_bottom = 250
	_movelist_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1))
	_movelist_panel.visible = false
	root.add_child(_movelist_panel)
	UiThemeFactory.add_corner_brackets(_movelist_panel, UiThemeFactory.COL_ACCENT, 18.0, 1.2)
	var mv_scroll := ScrollContainer.new()
	mv_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_movelist_panel.add_child(mv_scroll)
	_movelist_body = Label.new()
	_movelist_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_body.add_theme_font_size_override("font_size", 12)
	_movelist_body.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_movelist_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mv_scroll.add_child(_movelist_body)

	var arena_info := GameDatabase.get_arena(arena_id)
	_arena_name_cached = str(arena_info.get("name", "ARENA"))
	var dock_panel := PanelContainer.new()
	dock_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock_panel.offset_left = -560
	dock_panel.offset_right = 560
	dock_panel.offset_top = -46
	dock_panel.offset_bottom = -12
	dock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dynamic_island_style(Color(1.0, 1.0, 1.0, 0.16)))
	root.add_child(dock_panel)
	_controls_bar = Label.new()
	_controls_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_bar.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_controls_bar.add_theme_font_size_override("font_size", 11)
	_controls_bar.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	dock_panel.add_child(_controls_bar)

	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -260
	_end_panel.offset_right = 260
	_end_panel.offset_top = -128
	_end_panel.offset_bottom = 128
	_end_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1))
	_end_panel.visible = false
	root.add_child(_end_panel)
	UiThemeFactory.add_corner_brackets(_end_panel, UiThemeFactory.COL_ACCENT, 20.0, 1.2)

	var evb := VBoxContainer.new()
	evb.add_theme_constant_override("separation", 12)
	_end_panel.add_child(evb)
	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 28)
	_end_title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	evb.add_child(_end_title)
	var rematch := Button.new()
	rematch.text = "RIVINCITA"
	rematch.custom_minimum_size = Vector2(0, 42)
	rematch.pressed.connect(func(): get_tree().reload_current_scene())
	evb.add_child(rematch)
	var back := Button.new()
	back.text = "TORNA AL TERMINALE"
	back.custom_minimum_size = Vector2(0, 42)
	back.pressed.connect(func(): get_tree().change_scene_to_file(TITLE_SCENE_PATH))
	evb.add_child(back)

	_update_name_labels()

func _refresh_controls_and_movelist() -> void:
	if _controls_bar:
		_controls_bar.text = InputPromptManager.format_tokens(
			"%s  •  {MOVE} Muovi  {LIGHT} Legg  {HEAVY} Pes(Ten=GB)  {SUBSTITUTION} Sost(L1)  {SPECIAL} Spec/JL  {GRAB} Presa  {BLOCK} Parata  {DASH} Dash  {MOVELIST} 15 Mosse" % _arena_name_cached
		)
	if _cam_mode_lbl:
		_cam_mode_lbl.text = InputPromptManager.format_tokens("{AUTO_CAM} %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode % CAM_MODE_NAMES.size()])
	_refresh_movelist_text()

func _refresh_movelist_text() -> void:
	if _movelist_body == null or _player_fighter == null:
		return
	var ms := _player_fighter.moveset
	var fd: FighterData = _player_fighter.fighter_data
	var lines: Array[String] = []
	lines.append("15 MOSSE — %s [%s]" % [_player_fighter.fighter_id.to_upper(), _player_fighter.get_form_label()])
	lines.append("%s  •  %s" % [str(ms.get("archetype", "")), InputPromptManager.get_device_label()])
	var eff_mod := _player_fighter.get_effective_stat_modifier()
	if not eff_mod.label.is_empty():
		lines.append("MOD: %s" % eff_mod.label)
	lines.append("──────────────────────────────")
	if fd != null and not fd.moves.is_empty():
		lines.append("1000 HP • SP 0-100 • JP 0-100 (S/A/R frame)")
		for mv in fd.moves:
			if mv == null:
				continue
			var tag := ""
			if mv.sp_cost > 0.0:
				tag = " [%d SP]" % int(mv.sp_cost)
			elif mv.jp_cost > 0.0:
				tag = " [%d JP]" % int(mv.jp_cost)
			var flags := ""
			if mv.breaks_guard: flags += " GB"
			if mv.hits_low: flags += " LOW"
			if mv.launch_velocity > 0.0: flags += " LAUNCH"
			lines.append("%02d. %s — %s%s%s (%d/%d/%df)" % [
				mv.slot_index, mv.input_notation, mv.move_name, tag, flags,
				mv.startup_frames, mv.active_frames, mv.recovery_frames
			])
	else:
		var btns: Dictionary = ms.get("buttons", {})
		lines.append("1 {LIGHT}: %s" % str(btns.get("1", {}).get("name", "-")))
		lines.append("2 {HEAVY}: %s" % str(btns.get("2", {}).get("name", "-")))
		lines.append("3 {SUBSTITUTION}: Sostituzione L1")
		lines.append("4 {SPECIAL}: %s" % str(btns.get("4", {}).get("name", "-")))
	lines.append("")
	lines.append("PRESA {GRAB}  •  PARATA {BLOCK}  •  DASH {DASH}")
	_movelist_body.text = InputPromptManager.format_tokens("\n".join(lines))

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
	_end_camera_cut()
	_manual_yaw_offset = 0.0
	_manual_pitch_offset = 0.0
	_manual_cam_timer = 0.0
	for dw in _dropped_weapons:
		if is_instance_valid(dw):
			dw.queue_free()
	_dropped_weapons.clear()
	_round_timer = 99.0
	_last_round_sec = -1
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
	rb.collision_layer = CollisionLayers.DESTRUCTIBLES
	rb.collision_mask = CollisionLayers.DEBRIS_MASK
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

func _on_substitution_triggered(actor: FighterActor) -> void:
	_spawn_burst(actor.global_position + Vector3(0, 1.0, 0), Color("#b0f0ff"), 12)
	_spawn_ring_vfx(actor.global_position + Vector3(0, 0.35, 0), Color("#5ce1ff"), 2.4)
	_flash_banner("SOSTITUZIONE!", 0.45)

func _on_guard_broken(victim: FighterActor) -> void:
	_spawn_burst(victim.global_position + Vector3(0, 1.15, 0), Color("#ffb833"), 16)
	_spawn_popup(victim.global_position + Vector3(0, 0.5, 0), "GUARD BREAK!", Color("#ffb833"))
	_shake_strength = maxf(_shake_strength, 0.35)
	_hitstop_timer = 0.09
	_flash_banner("GUARD BREAK!", 0.65)
	AudioManager.play_sfx("slam")

func _on_clash_occurred(_a: FighterActor, _b: FighterActor, midpoint: Vector3) -> void:
	_spawn_burst(midpoint, Color("#5ce1ff"), 18)
	_spawn_ring_vfx(midpoint, Color("#5ce1ff"), 2.8)
	_spawn_popup(midpoint, "CLASH!", Color("#5ce1ff"))
	_shake_strength = maxf(_shake_strength, 0.30)
	_hitstop_timer = 0.08
	_flash_banner("CLASH!", 0.50)
	AudioManager.play_sfx("switch")

func _on_move_triggered(attacker: FighterActor, mv: Dictionary) -> void:
	var trail_col: Color = mv.get("trail", Color.WHITE)
	var kind := str(mv.get("kind", "melee"))
	var mv_name := str(mv.get("name", "")).to_upper()
	if attacker == _player_fighter:
		_p_move_lbl.text = "» " + mv_name
		_p_move_lbl.add_theme_color_override("font_color", trail_col)
	var an := str(mv.get("anim", ""))
	if kind == "grab":
		trigger_camera_cut(attacker, attacker.opponent, "grab", 0.55)
	elif an == "super_art" or an == "overdrive_pose" or bool(mv.get("is_jankie_link", false)):
		_super_zoom_timer = 0.55
		trigger_camera_cut(attacker, attacker.opponent, "jankie_link", 0.75)
		_flash_banner(mv_name + "!", 0.75)
	if attacker.fighter_id == "sonny_sawjer" and (an == "slash_h" or an == "chainsaw_rip" or an == "dash_slash" or an == "spin_slash" or an == "overdrive_pose"):
		VfxFactory.spawn_spark_burst(self, _vfx_list, attacker.get_weapon_tip_pos(), Color("#ff7b1c"), 10, 0.34, false, true)
	if attacker.fighter_id == "sansqlv" and (an == "sans_quake_slam" or an == "ground_pound"):
		var fwd := (attacker.opponent.global_position - attacker.global_position).normalized() if attacker.opponent else Vector3.FORWARD
		VfxFactory.spawn_bone_pillars(self, _vfx_list, Vector3(attacker.global_position.x, 0.0, attacker.global_position.z), fwd, trail_col, 5)
	if attacker.fighter_id == "manuelito" and an == "occult_nova":
		VfxFactory.spawn_occult_seal(self, _vfx_list, Vector3(attacker.global_position.x, 0.0, attacker.global_position.z), trail_col, 2.8)
	if kind == "aoe":
		_spawn_ring_vfx(attacker.global_position + Vector3(0, 0.2, 0), trail_col, float(mv.get("reach", 4.6)))
	elif kind == "melee" or kind == "dash" or kind == "grab":
		var tgt := attacker.opponent.global_position if attacker.opponent else attacker.global_position + Vector3.FORWARD
		_spawn_slash_arc(attacker.global_position + Vector3(0, 1.15, 0), trail_col, tgt)

func _on_projectile_requested(attacker: FighterActor, mv: Dictionary, origin: Vector3, forward: Vector3) -> void:
	var col: Color = mv.get("proj_color", Color("#d066ff"))
	var spd := float(mv.get("proj_speed", 20.0))
	var burst := maxi(1, int(mv.get("burst_count", 1)))
	var sm := VfxFactory.get_proj_sphere(burst > 1)
	var mat := CharacterModelBuilder.make_pbr_mat(col, 0.08, 0.0, false, col, 5.5)
	for b in range(burst):
		var spread := (float(b) - float(burst - 1) * 0.5) * 0.08
		var dir := forward.rotated(Vector3.UP, spread)
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = mat
		mi.position = origin + dir * (float(b) * 0.45)
		add_child(mi)
		if b == 0:
			var pl := OmniLight3D.new()
			pl.light_color = col; pl.light_energy = 2.8; pl.omni_range = 5.5
			pl.shadow_enabled = false
			pl.distance_fade_enabled = true
			pl.distance_fade_begin = 18.0
			pl.distance_fade_length = 6.0
			mi.add_child(pl)
		_projectiles.append({"node": mi, "vel": dir * spd, "attacker": attacker, "move": mv, "dmg_scale": 1.0 / float(burst), "life": 1.6})

func _spawn_line_fx(origin: Vector3, end_pos: Vector3, color: Color, radius: float, dur: float) -> void:
	VfxFactory.spawn_line_beam(self, _vfx_list, origin, end_pos, color, radius, dur)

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
	VfxFactory.spawn_ring(self, _vfx_list, pos, color, target_scale, 0.42, 4.6)

func _spawn_slash_arc(origin: Vector3, color: Color, target: Vector3) -> void:
	VfxFactory.spawn_slash_arc(self, _vfx_list, origin, color, target)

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
	var base_dmg := float(mv.get("dmg", 80.0))
	var is_heavy := base_dmg >= 110.0
	var is_super := bool(mv.get("is_jankie_link", false)) or base_dmg >= 200.0
	_shake_strength = maxf(_shake_strength, 0.46 if (is_finisher or is_super) else (0.22 if is_heavy else 0.10))
	_hitstop_timer = 0.15 if (is_finisher or is_super) else (0.065 if is_heavy else 0.030)

	if is_blocked:
		_spawn_burst(pos, Color("#88c8ff"), 6)
		_spawn_popup(victim.global_position, "PARATA -%d" % int(roundf(dmg)), Color("#88c8ff"))
	else:
		var burst_col := Color("#ff182e") if GameState.gore_enabled else Color("#39ff6d")
		var burst_count := 22 if (is_finisher or is_super) else (12 if is_heavy else 6)
		if GameState.reduce_flash_enabled:
			burst_count = maxi(3, burst_count / 2)
		_spawn_burst(pos, burst_col, burst_count)
		_spawn_popup(victim.global_position, "-%d" % int(roundf(dmg)), mv.get("trail", Color.WHITE))
		if str(mv.get("kind", "")) == "grab":
			_spawn_popup(victim.global_position + Vector3(0, 0.65, 0), "PRESA!", Color("#ffb833"))
		if not applied_status.is_empty():
			var meta: Dictionary = CombatDatabase.STATUS_META.get(applied_status, {})
			_spawn_popup(victim.global_position + Vector3(0, 0.35, 0), "%s!" % str(meta.get("label", applied_status)), meta.get("color", Color.YELLOW))

	if attacker == _player_fighter or victim == _player_fighter:
		var r_weak := 0.55 if (is_finisher or is_super) else (0.35 if is_heavy else 0.18)
		var r_strong := 0.85 if (is_finisher or is_super) else (0.55 if is_heavy else 0.25)
		var r_dur := 0.28 if (is_finisher or is_super) else (0.16 if is_heavy else 0.08)
		InputManager.play_rumble(r_weak * (0.45 if is_blocked else 1.0), r_strong * (0.45 if is_blocked else 1.0), r_dur)

	if attacker == _player_fighter and not is_blocked and attacker.combo_hits >= 2:
		_combo_lbl.text = "%d HIT COMBO!" % attacker.combo_hits
	if is_finisher:
		_banner_lbl.text = "BRUTAL! / FATALITY!"
		_banner_lbl.visible = true

func _spawn_burst(pos: Vector3, color: Color, count: int) -> void:
	VfxFactory.spawn_spark_burst(self, _vfx_list, pos, color, count, 0.45, false, true)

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

func trigger_camera_cut(attacker: FighterActor, victim: FighterActor, cut_kind: String, duration: float = 0.55) -> void:
	if _cut_camera == null or _camera == null:
		return
	_cut_focus_attacker = attacker
	_cut_focus_victim = victim
	_cut_kind = cut_kind
	_cut_timer = maxf(0.15, duration)
	_cut_camera.fov = 36.0 if cut_kind == "jankie_link" else 42.0
	_update_cut_camera()
	_camera.current = false
	_cut_camera.current = true

func _end_camera_cut() -> void:
	_cut_timer = 0.0
	_cut_kind = ""
	_cut_focus_attacker = null
	_cut_focus_victim = null
	if _cut_camera != null:
		_cut_camera.current = false
	if _camera != null:
		_camera.current = true

func _update_cut_camera() -> void:
	if _cut_camera == null or _cut_focus_attacker == null or not is_instance_valid(_cut_focus_attacker):
		return
	var a_pos := _cut_focus_attacker.global_position
	var v_pos := _cut_focus_victim.global_position if (_cut_focus_victim != null and is_instance_valid(_cut_focus_victim)) else (a_pos + Vector3.FORWARD * 2.0)
	var axis := v_pos - a_pos
	axis.y = 0.0
	if axis.length_squared() < 0.01:
		axis = Vector3.FORWARD
	axis = axis.normalized()
	var side := Vector3(-axis.z, 0.0, axis.x)
	var focus := a_pos.lerp(v_pos, 0.35) + Vector3(0.0, 1.32, 0.0)
	var dist := 3.1 if _cut_kind == "jankie_link" else 3.7
	var h := 0.25 if _cut_kind == "jankie_link" else 0.55
	var desired := focus + side * dist - axis * 1.15 + Vector3(0.0, h, 0.0)
	var world := get_world_3d()
	if world != null and world.direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(focus, desired, CollisionLayers.CAMERA_MASK)
		var hit := world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hit_p: Vector3 = hit["position"]
			var back := (focus - hit_p).normalized()
			desired = hit_p + back * 0.35
	_cut_camera.global_position = desired
	if _cut_camera.global_position.distance_squared_to(focus) > 0.04:
		_cut_camera.look_at(focus, Vector3.UP)

func _update_tournament_camera(delta: float) -> void:
	if not (_player_fighter and _enemy_fighter and _camera and _cam_pivot and _cam_spring):
		return
	var p1 := _player_fighter.global_position
	var p2 := _enemy_fighter.global_position
	var mid := (p1 + p2) * 0.5
	var sep_vec := p2 - p1
	sep_vec.y = 0.0
	var dist := maxf(1.8, sep_vec.length())
	var mode := GameState.tournament_cam_mode % CAM_MODE_NAMES.size()
	var zoom_bias := -1.6 if _super_zoom_timer > 0.0 else 0.0

	var cam_rot := Input.get_axis("cam_right", "cam_left")
	if absf(cam_rot) > InputManager.STICK_DEADZONE:
		_manual_yaw_offset += cam_rot * delta * 1.9
		_manual_cam_timer = 2.0

	if _manual_cam_timer > 0.0:
		_manual_cam_timer -= delta
	elif not _cam_orbit_held:
		_manual_yaw_offset = lerp_angle(_manual_yaw_offset, 0.0, minf(1.0, 2.8 * delta))
		_manual_pitch_offset = lerpf(_manual_pitch_offset, 0.0, minf(1.0, 2.8 * delta))

	var base_dir := Vector3(0.0, 0.0, 1.0)
	var target_len := clampf(5.0 + dist * 0.62 + zoom_bias, 4.2, 10.6)
	var height_bias := maxf(p1.y, p2.y) * 0.35 + dist * 0.04
	var elev_angle := 0.32

	if mode == 0 and sep_vec.length_squared() > 0.25:
		var axis := sep_vec.normalized()
		var auto_side := Vector3(-axis.z, 0.0, axis.x)
		if auto_side.dot(Vector3(0, 0, 1)) < -0.55 and _cam_side_sign > 0.0:
			_cam_side_sign = -1.0
		elif auto_side.dot(Vector3(0, 0, 1)) > 0.55 and _cam_side_sign < 0.0:
			_cam_side_sign = 1.0
		base_dir = (auto_side * _cam_side_sign * 0.86 - axis * 0.30).normalized()
		elev_angle = 0.28 + clampf(dist * 0.012, 0.0, 0.14)
	elif mode == 2 and sep_vec.length_squared() > 0.25:
		var axis := sep_vec.normalized()
		var side := Vector3(-axis.z, 0.0, axis.x)
		base_dir = (side * 0.72 - axis * 0.69).normalized()
		target_len = clampf(4.6 + dist * 0.55 + zoom_bias, 4.0, 9.8)
		elev_angle = 0.34

	var yawed_dir := base_dir.rotated(Vector3.UP, _manual_yaw_offset)
	yawed_dir.y = 0.0
	if yawed_dir.length_squared() < 0.001:
		yawed_dir = Vector3.BACK
	yawed_dir = yawed_dir.normalized()

	var pitch := clampf(elev_angle + _manual_pitch_offset, 0.08, 0.92)
	var cam_dir := (yawed_dir * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
	var look_dir := -cam_dir
	if absf(look_dir.dot(Vector3.UP)) >= 0.96:
		look_dir = (look_dir + Vector3(0.0, 0.0, -0.25)).normalized()

	_cam_look_smooth = _cam_look_smooth.lerp(mid + Vector3(0.0, 1.25 + height_bias, 0.0), minf(1.0, 8.0 * delta))
	_cam_pivot.global_position = _cam_look_smooth
	_cam_spring.global_basis = Basis.looking_at(look_dir, Vector3.UP)

	_cam_spring_len_smooth = lerpf(_cam_spring_len_smooth, target_len, minf(1.0, 6.0 * delta))
	_cam_spring.spring_length = _cam_spring_len_smooth

	var fov_kick := -4.0 if _super_zoom_timer > 0.0 else 0.0
	var target_fov := clampf(48.0 + dist * 1.35 + fov_kick, 44.0, 64.0)
	_cam_fov_smooth = lerpf(_cam_fov_smooth, target_fov, minf(1.0, 5.5 * delta))
	_camera.fov = _cam_fov_smooth

	if _shake_strength > 0.0:
		var shake_scale := GameState.screen_shake_percent
		_camera.h_offset = randf_range(-1.0, 1.0) * _shake_strength * 0.45 * shake_scale
		_camera.v_offset = randf_range(-1.0, 1.0) * _shake_strength * 0.45 * shake_scale
		_shake_strength = maxf(0.0, _shake_strength - delta * 1.8)
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0

	if _cut_timer > 0.0:
		_cut_timer -= delta
		if _cut_timer <= 0.0:
			_end_camera_cut()
		else:
			_update_cut_camera()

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
		var n: Node = p["node"]
		if kind == "spark":
			p["life"] = float(p["life"]) - delta
			var vel: Vector3 = p["vel"]
			vel.y -= 16.0 * delta
			p["vel"] = vel
			if is_instance_valid(n):
				(n as Node3D).position += vel * delta
			if float(p["life"]) <= 0.0:
				if is_instance_valid(n): n.queue_free()
				_vfx_list.remove_at(i)
		elif kind == "flash":
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n) and n is OmniLight3D:
				(n as OmniLight3D).light_energy = lerpf(1.8 if GameState.reduce_flash_enabled else 7.5, 0.0, prog)
			if prog >= 1.0:
				if is_instance_valid(n): n.queue_free()
				_vfx_list.remove_at(i)
		elif kind == "pillar":
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var sy := sin(prog * PI) * float(p.get("target", 1.35))
				(n as Node3D).scale = Vector3(1.0, maxf(0.08, sy), 1.0)
			if prog >= 1.0:
				if is_instance_valid(n): n.queue_free()
				_vfx_list.remove_at(i)
		elif kind == "beam":
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var thin := lerpf(1.0, 0.08, prog)
				var br := float(p.get("base_r", 0.14)) * thin
				(n as Node3D).scale = Vector3(br, float(p.get("base_len", 1.0)), br)
			if prog >= 1.0:
				if is_instance_valid(n): n.queue_free()
				_vfx_list.remove_at(i)
		else:
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var s := lerpf(0.35, float(p["target"]), prog)
				(n as Node3D).scale = Vector3(s, s if kind == "ring" else 0.25, s)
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
			var sec := int(ceilf(_round_timer))
			if sec != _last_round_sec:
				_last_round_sec = sec
				_timer_lbl.text = str(sec)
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
	_end_camera_cut()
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
	if event.is_action_pressed("cam_orbit_hold"):
		_cam_orbit_held = true
	elif event.is_action_released("cam_orbit_hold"):
		_cam_orbit_held = false
	elif event is InputEventMouseMotion and _cam_orbit_held:
		var mm := event as InputEventMouseMotion
		_manual_yaw_offset -= mm.relative.x * 0.0052
		_manual_pitch_offset = clampf(_manual_pitch_offset + mm.relative.y * 0.0038, -0.22, 0.56)
		_manual_cam_timer = 2.2
	elif event.is_action_pressed("pause"):
		get_tree().change_scene_to_file(TITLE_SCENE_PATH)
	elif event.is_action_pressed("movelist"):
		if _movelist_panel:
			_movelist_panel.visible = not _movelist_panel.visible
	elif event.is_action_pressed("toggle_auto_cam"):
		GameState.tournament_cam_mode = (GameState.tournament_cam_mode + 1) % CAM_MODE_NAMES.size()
		_cam_mode_lbl.text = InputPromptManager.format_tokens("{AUTO_CAM} %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode])
		_flash_banner("CAMERA: %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode], 0.8)
