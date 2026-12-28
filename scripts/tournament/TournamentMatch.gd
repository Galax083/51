extends Node3D

## Controller principale degli scontri 1v1 e Stanza dell'Allenamento (04) — v1.6:
##  - HUD Dark Glass Industrial responsive (MarginContainer, zero taglio/duplicazione Player 2)
##  - Glifi dinamici InputGlyphSet (.tres) aggiornati live su input_device_changed
##  - Round State Machine: vs_intro -> intro -> fight -> ko_slowmo -> round_end -> match_end
##  - Slow-Motion + Zoom Camera al K.O., Double K.O., Time Over, Best of 3 / Best of 5
##  - Riepilogo match e Rivincita Istantanea in RAM (zero reload scena)
##  - Stanza dell'Allenamento (04): dummy (Fermo/Parata/Contrattacca/CPU), reset rapido,
##    toggle Hitbox/Hurtbox 3D, swap fighter/dummy e checklist live delle 15 mosse.

const TITLE_SCENE_PATH := "res://scenes/title/title_screen.tscn"
const DIEGETIC_MONITOR_SCENE_PATH := "res://scenes/props/DiegeticVideoMonitor.tscn"
const CAM_MODE_NAMES := ["STORM AUTO-CAM", "CLASSICA 2.5D", "SPALLA P1"]
const DUMMY_MODES := [
	{"id": "stand", "label": "Fermo"},
	{"id": "block", "label": "Parata"},
	{"id": "guard_after_first", "label": "Parata dopo 1° Colpo"},
	{"id": "counter", "label": "Contrattacca"},
	{"id": "record_playback", "label": "Registra / Riproduci"},
	{"id": "cpu", "label": "CPU"},
]

var _env: Environment
var _arena_cam: ArenaCameraController = null
var _cam_pivot: Node3D
var _cam_spring: SpringArm3D
var _camera: Camera3D
var _cut_camera: Camera3D
var _player_fighter: FighterActor
var _enemy_fighter: FighterActor
var _bounds_radius: float = 8.8
var _arena_bounds_rect: Vector2 = Vector2.ZERO
var _arena_name_cached: String = "ARENA"
var _arena_id_cached: String = "owl_cave_arena"
var _arena_root: Node3D
var _arena_ground_fx_color: Color = Color("#b8afa2")

# Match config & Round State Machine
var _is_training: bool = false
var _best_of: int = 3
var _rounds_to_win: int = 2
var _p_rounds: int = 0
var _e_rounds: int = 0
var _round_num: int = 1
var _round_timer: float = 99.0
var _phase: String = "vs_intro"
var _phase_timer: float = 0.65
var _ko_slowmo_timer: float = 0.0
var _pending_ko_p1: bool = false
var _pending_ko_p2: bool = false
var _flash_timer: float = 0.0
var _flash_sticky: bool = false
var _awaiting_manual_round_advance: bool = false
var _p_combo_sticky: bool = false
var _e_combo_sticky: bool = false
var _vs_splash_rect: TextureRect = null
var _vs_splash_tween: Tween = null
var _log_overlay: NotificationLogOverlay = null
var _match_paused_by_ui: bool = false
var _hitstop_timer: float = 0.0
var _vfx_pool: VfxPool = null
var _patto_overlay: ColorRect = null
var _cam_return_blend: float = 0.0

const JANKIE_CUT_PROFILES: Dictionary = {
	"nastysean": {"fov": 34.0, "dist": 3.0, "height": 0.30, "side_sign": 1.0, "axis_bias": 1.10},
	"sonny_sawjer": {"fov": 38.0, "dist": 3.4, "height": 0.20, "side_sign": -1.0, "axis_bias": 1.25},
	"sansqlv": {"fov": 36.0, "dist": 3.1, "height": 0.35, "side_sign": 1.0, "axis_bias": 1.00},
	"sansqlv_awakened": {"fov": 32.0, "dist": 2.8, "height": 0.40, "side_sign": -1.0, "axis_bias": 0.90},
	"aledez": {"fov": 37.0, "dist": 3.3, "height": 0.15, "side_sign": 1.0, "axis_bias": 1.30},
	"dazz": {"fov": 35.0, "dist": 2.9, "height": 0.28, "side_sign": -1.0, "axis_bias": 1.05},
	"manuelito": {"fov": 33.0, "dist": 2.7, "height": 0.45, "side_sign": 1.0, "axis_bias": 0.85},
}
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

# Match telemetry (for Combo/Damage HUD & End Summary)
var _p_combo_hits: int = 0
var _p_combo_damage: float = 0.0
var _p_combo_display_timer: float = 0.0
var _e_combo_hits: int = 0
var _e_combo_damage: float = 0.0
var _e_combo_display_timer: float = 0.0
var _p_total_dmg_dealt: float = 0.0
var _e_total_dmg_dealt: float = 0.0
var _p_max_combo: int = 0
var _e_max_combo: int = 0
var _match_elapsed: float = 0.0

# HUD refs
var _hud_root: Control
var _p_card: PanelContainer
var _e_card: PanelContainer
var _p_portrait_slot: Control
var _e_portrait_slot: Control
var _p_hp_bar: UiThemeFactory.SegmentedBar
var _e_hp_bar: UiThemeFactory.SegmentedBar
var _p_guard_bar: UiThemeFactory.SegmentedBar
var _e_guard_bar: UiThemeFactory.SegmentedBar
var _p_guard_ratio: float = 1.0
var _e_guard_ratio: float = 1.0
var _guard_pulse_time: float = 0.0
var _p_hp_lbl: Label
var _e_hp_lbl: Label
var _p_sp_bar: UiThemeFactory.SegmentedBar
var _e_sp_bar: UiThemeFactory.SegmentedBar
var _p_sp_val_lbl: Label
var _e_sp_val_lbl: Label
var _p_jp_bar: UiThemeFactory.SegmentedBar
var _e_jp_bar: UiThemeFactory.SegmentedBar
var _p_jp_val_lbl: Label
var _e_jp_val_lbl: Label
var _p_jl_ready_pill: PanelContainer
var _e_jl_ready_pill: PanelContainer
var _p_sub_lbl: Label
var _e_sub_lbl: Label
var _p_sub_ratio: float = 1.0
var _e_sub_ratio: float = 1.0
var _p_deny_lbl: Label
var _e_deny_lbl: Label
var _p_deny_timer: float = 0.0
var _e_deny_timer: float = 0.0
var _p_deny_tween: Tween = null
var _e_deny_tween: Tween = null
var _p_info_lbl: Label
var _e_info_lbl: Label
var _p_status_flow: HFlowContainer
var _e_status_flow: HFlowContainer
var _p_status_pills: Dictionary = {}
var _e_status_pills: Dictionary = {}
var _p_move_lbl: Label
var _p_chain_lbl: Label
var _e_move_lbl: Label
var _e_chain_lbl: Label
var _round_pill_lbl: Label
var _device_pill_lbl: Label
var _cam_mode_lbl: Label
var _controls_bar: Label
var _controls_flow: HFlowContainer
var _movelist_hint_chip: PanelContainer
var _movelist_hint_lbl: Label
var _timer_lbl: Label
var _banner_lbl: Label
var _combo_panel: PanelContainer
var _combo_lbl: Label
var _combo_dmg_lbl: Label
var _combo_tween: Tween
var _e_combo_panel: PanelContainer
var _e_combo_lbl: Label
var _e_combo_dmg_lbl: Label
var _e_combo_tween: Tween
var _movelist_layer: CanvasLayer = null
var _movelist_overlay: TournamentMovelistOverlay = null
var _movelist_paused: bool = false
var _movelist_panel: PanelContainer
var _movelist_scroll: ScrollContainer
var _movelist_body: Label
var _movelist_slot: int = 1
var _movelist_tab_row: HBoxContainer
var _movelist_p1_btn: Button
var _movelist_p2_btn: Button
var _pause_overlay: MatchPauseOverlay = null
var _pause_hold_panel: PanelContainer = null
var _pause_hold_bar: UiThemeFactory.SegmentedBar = null
var _pause_hold_lbl: Label = null
var _pause_hold_active: bool = false
var _pause_hold_elapsed: float = 0.0
const PAUSE_HOLD_DURATION: float = 0.6
var _end_panel: PanelContainer
var _rematch_btn: Button
var _char_select_btn: Button
var _stage_select_btn: Button
var _end_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _pause_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _pause_layer: CanvasLayer = null
var _pause_root: _PauseInputBridge = null
var _pause_panel: PanelContainer = null
var _pause_resume_btn: Button = null
var _pause_movelist_btn: Button = null
var _pause_restart_btn: Button = null
var _pause_exit_btn: Button = null
var _pause_exit_confirm_box: VBoxContainer = null
var _pause_confirm_exit_btn: Button = null
var _pause_cancel_exit_btn: Button = null
var _pause_setting_checks: Dictionary = {}
var _pause_input_preset_chk: CheckButton = null
var _pause_notif_dur_opt: OptionButton = null
var _movelist_opened_from_pause: bool = false

class _PauseInputBridge extends Control:
	var _match_owner: Node = null

	func _init(owner_node: Node) -> void:
		_match_owner = owner_node
		name = "MatchPauseRoot"
		process_mode = Node.PROCESS_MODE_WHEN_PAUSED
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		visible = false

	func _input(event: InputEvent) -> void:
		if _match_owner != null and is_instance_valid(_match_owner):
			_match_owner.call("_handle_paused_input", event)

	func _unhandled_input(event: InputEvent) -> void:
		if _match_owner != null and is_instance_valid(_match_owner):
			_match_owner.call("_handle_paused_unhandled_input", event)
var _p2_is_local: bool = false
var _match_mode: String = "match"
var _reconnect_layer: CanvasLayer = null
var _reconnect_modal: GamepadReconnectModal = null
var _p1_using_gamepad: bool = false
var _slot_disconnected: Dictionary = {1: false, 2: false}
var _slot_bound_device: Dictionary = {1: -1, 2: -1}
var _end_title: Label
var _end_summary_lbl: Label
var _last_round_sec: int = -1

# Training Room (04) state & UI
var _training_panel: PanelContainer
var _training_panel_hdr: Label = null
var _training_checklist_panel: PanelContainer
var _training_checklist_hdr: Label
var _training_checklist_box: VBoxContainer
var _training_move_labels: Dictionary = {}
var _completed_moves: Dictionary = {}
var _debug_boxes_enabled: bool = false
var _training_auto_regen: bool = true
var _training_regen_hp: bool = true
var _training_regen_sp: bool = true
var _training_regen_jp: bool = true
var _training_regen_sub: bool = true
var _training_spawn_preset: String = "center"
var _training_telemetry_visible: bool = true
var _training_dummy_ids: Array[String] = []
var _training_dummy_mode_opt: OptionButton = null
var _training_rec_btn: Button = null
var _training_play_btn: Button = null
var _training_pos_left_btn: Button = null
var _training_pos_center_btn: Button = null
var _training_pos_right_btn: Button = null
var _training_reset_btn: Button = null
var _training_regen_hp_btn: Button = null
var _training_regen_sp_btn: Button = null
var _training_regen_jp_btn: Button = null
var _training_regen_sub_btn: Button = null
var _training_telemetry: TrainingTelemetry = null
var _dummy_recorder: TrainingDummyRecorder = null
var _tape_chip_normal_sb: StyleBoxFlat = null
var _tape_chip_latest_sb: StyleBoxFlat = null

# Training Telemetry & Combo Drill HUD (Alpha 0.6+)
const DRILL_TAPE_SLOTS: int = 12
var _combo_drill: TrainingComboDrill = null
var _drill_hud_panel: PanelContainer = null
var _drill_title_lbl: Label = null
var _drill_input_lbl: Label = null
var _drill_badge_lbl: Label = null
var _drill_tape_labels: Array[Label] = []
var _drill_fd_track: Control = null
var _drill_fd_startup: ColorRect = null
var _drill_fd_active: ColorRect = null
var _drill_fd_recovery: ColorRect = null
var _drill_fd_cursor: ColorRect = null
var _drill_fd_lbl: Label = null
var _drill_fd_phase_lbl: Label = null
var _last_fd_s: int = -1
var _last_fd_a: int = -1
var _last_fd_r: int = -1
var _last_fd_ah: int = -999
var _last_fd_ab: int = -999
var _last_fd_phase: String = ""
var _last_fd_cur: int = -1

func _exit_tree() -> void:
	_cancel_pause_hold()
	if _pause_overlay != null and is_instance_valid(_pause_overlay):
		_pause_overlay.close_immediate(false)
	_pause_focus_scope.close(false)
	_end_focus_scope.close(false)
	_movelist_paused = false
	_movelist_opened_from_pause = false
	_reset_time_scale()
	if _training_telemetry != null and is_instance_valid(_training_telemetry):
		var cb_ti := Callable(self, "_on_drill_input_recorded")
		if _training_telemetry.input_recorded.is_connected(cb_ti):
			_training_telemetry.input_recorded.disconnect(cb_ti)
	if _combo_drill != null and is_instance_valid(_combo_drill):
		var cb_ds := Callable(self, "_on_drill_state_changed")
		if _combo_drill.drill_state_changed.is_connected(cb_ds):
			_combo_drill.drill_state_changed.disconnect(cb_ds)
		var cb_dc := Callable(self, "_on_drill_completed")
		if _combo_drill.drill_completed.is_connected(cb_dc):
			_combo_drill.drill_completed.disconnect(cb_dc)
		var cb_di := Callable(self, "_on_drill_input_recorded")
		if _combo_drill.input_recorded.is_connected(cb_di):
			_combo_drill.input_recorded.disconnect(cb_di)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		gs.call("set_combat_active", false)
		gs.call("flush_progress_if_dirty")
		var cb_settings := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_settings):
			gs.disconnect("settings_changed", cb_settings)
	if has_node("/root/InputPromptManager"):
		var ipm: Node = get_node("/root/InputPromptManager")
		var cb_dev := Callable(self, "_on_input_device_changed")
		if ipm.has_signal("input_device_changed") and ipm.is_connected("input_device_changed", cb_dev):
			ipm.disconnect("input_device_changed", cb_dev)
	if has_node("/root/EventBus"):
		var eb: Node = get_node("/root/EventBus")
		var cb_disc := Callable(self, "_on_gamepad_disconnected")
		if eb.has_signal("gamepad_disconnected") and eb.is_connected("gamepad_disconnected", cb_disc):
			eb.disconnect("gamepad_disconnected", cb_disc)
		var cb_rec := Callable(self, "_on_gamepad_reconnected")
		if eb.has_signal("gamepad_reconnected") and eb.is_connected("gamepad_reconnected", cb_rec):
			eb.disconnect("gamepad_reconnected", cb_rec)
	if has_node("/root/InputManager"):
		var im: Node = get_node("/root/InputManager")
		im.call("clear_all_player_devices")
		var cb_slots := Callable(self, "_on_joypad_slots_changed")
		if im.has_signal("joypad_slots_changed") and im.is_connected("joypad_slots_changed", cb_slots):
			im.disconnect("joypad_slots_changed", cb_slots)
	if _reconnect_modal != null and is_instance_valid(_reconnect_modal):
		_reconnect_modal.close_modal()
		if _reconnect_modal.pad_assigned.is_connected(_on_reconnect_pad_assigned):
			_reconnect_modal.pad_assigned.disconnect(_on_reconnect_pad_assigned)
		if _reconnect_modal.keyboard_fallback_requested.is_connected(_on_reconnect_keyboard_fallback):
			_reconnect_modal.keyboard_fallback_requested.disconnect(_on_reconnect_keyboard_fallback)
		if _reconnect_modal.resume_requested.is_connected(_on_reconnect_resume_requested):
			_reconnect_modal.resume_requested.disconnect(_on_reconnect_resume_requested)
		if _reconnect_modal.return_to_hub_requested.is_connected(_on_reconnect_return_to_hub):
			_reconnect_modal.return_to_hub_requested.disconnect(_on_reconnect_return_to_hub)

func _reset_time_scale() -> void:
	if has_node("/root/TimeScaleManager"):
		get_node("/root/TimeScaleManager").clear_all()
	else:
		Engine.time_scale = 1.0

func _on_input_device_changed(_d: String) -> void:
	_refresh_controls_and_movelist()

func _on_joypad_slots_changed() -> void:
	_refresh_controls_and_movelist()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_reset_time_scale()
	var match_cfg := GameState.pending_match
	var p_id := str(match_cfg.get("player_id", "nastysean"))
	var p_form := str(match_cfg.get("form_id", ""))
	_is_training = (str(match_cfg.get("mode", "match")) == "training")
	var e_id := "mokujin" if _is_training else str(match_cfg.get("opponent_id", "sonny_sawjer"))
	_arena_id_cached = str(match_cfg.get("arena_id", "owl_cave_arena"))
	_best_of = 5 if int(match_cfg.get("best_of", 3)) == 5 else 3
	_rounds_to_win = (_best_of / 2) + 1
	var initial_dummy_mode := "stand" if _is_training else str(match_cfg.get("dummy_mode", "stand"))

	RenderPipeline2026.configure_viewport(get_viewport())
	SteamManager.set_rich_presence(
		("Stanza Allenamento — %s" % p_id.to_upper()) if _is_training
		else ("Torneo Shadow Slug — %s vs %s" % [p_id.to_upper(), e_id.to_upper()])
	)
	AudioManager.play_arena_music(_arena_id_cached)
	_vfx_pool = VfxPool.new()
	_vfx_pool.name = "VfxPool"
	add_child(_vfx_pool)
	_vfx_pool.initialize_pools()
	_vfx_pool.prewarm_shaders()
	_build_patto_overlay()
	GameState.settings_changed.connect(_on_settings_changed)
	if has_node("/root/InputPromptManager"):
		InputPromptManager.input_device_changed.connect(_on_input_device_changed)
	if has_node("/root/EventBus"):
		var eb: Node = get_node("/root/EventBus")
		var cb_disc := Callable(self, "_on_gamepad_disconnected")
		if eb.has_signal("gamepad_disconnected") and not eb.is_connected("gamepad_disconnected", cb_disc):
			eb.connect("gamepad_disconnected", cb_disc)
		var cb_rec := Callable(self, "_on_gamepad_reconnected")
		if eb.has_signal("gamepad_reconnected") and not eb.is_connected("gamepad_reconnected", cb_rec):
			eb.connect("gamepad_reconnected", cb_rec)
	if has_node("/root/InputManager"):
		InputManager.joypad_slots_changed.connect(_on_joypad_slots_changed)

	var t_build0 := Time.get_ticks_usec()
	var arena_data := ArenaBuilder.build_arena(_arena_id_cached, {
		"cage_enabled": bool(match_cfg.get("cage_enabled", GameState.owl_cave_cage_enabled)),
		"is_training": _is_training,
	})
	var build_ms := float(Time.get_ticks_usec() - t_build0) / 1000.0
	_arena_root = arena_data["root"]
	add_child(_arena_root)
	_env = arena_data["env"]
	PerfLogger.log_event("ARENA", "Built %s in %.1f ms (preset=%s scale=%.2f ssao=%s ssil=%s sdfgi=%s fog=%s)" % [
		_arena_id_cached, build_ms, GameState.graphics_preset, GameState.scaling_3d_scale,
		str(GameState.ssao_enabled), str(GameState.ssil_enabled), str(GameState.sdfgi_enabled), str(GameState.volumetric_fog_enabled)
	])
	var ar_meta_init := GameDatabase.get_arena(_arena_id_cached)
	_arena_ground_fx_color = ar_meta_init.get("ground_fx_color", Color("#b8afa2"))
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_arena_cam = ArenaCameraController.new()
	_arena_cam.name = "ArenaCameraController"
	add_child(_arena_cam)
	_cam_pivot = _arena_cam.get_pivot()
	_cam_spring = _arena_cam.get_spring_arm()
	_camera = _arena_cam.get_camera()
	_cut_camera = _arena_cam.get_cut_camera()

	_bounds_radius = float(arena_data.get("bounds_radius", 8.8))
	var bounds_rect: Vector2 = arena_data.get("bounds_rect", Vector2.ZERO)
	_arena_bounds_rect = bounds_rect
	var canopy_zone: Dictionary = arena_data.get("canopy_ceiling_zone", {})
	_arena_cam.configure_arena_bounds(_bounds_radius, bounds_rect, canopy_zone)
	_build_arena_diegetic_monitor(bounds_rect)

	_match_mode = str(match_cfg.get("mode", "match"))
	var p2_mode: String = str(match_cfg.get("p2_control_mode", "cpu"))
	var diff: String = str(match_cfg.get("ai_difficulty", GameState.ai_difficulty))
	var p1_scheme := "p1_default"
	var p2_scheme := "cpu"
	match p2_mode:
		"pad_vs_pad":
			p1_scheme = "pad_0"
			p2_scheme = "pad_1"
		"kbm_vs_pad":
			p1_scheme = "kbm_only"
			p2_scheme = "pad_0"
		"shared_kb":
			p1_scheme = "kb_shared_p1"
			p2_scheme = "kb_shared_p2"
		_:
			p1_scheme = "p1_default"
			p2_scheme = "cpu"
	_p2_is_local = (p2_scheme != "cpu")

	_player_fighter = FighterActor.new()
	_player_fighter.name = "PlayerFighter"
	add_child(_player_fighter)
	_player_fighter.setup(p_id, p_form, false, _bounds_radius)
	if _player_fighter.has_method("configure_arena_geometry"):
		_player_fighter.call("configure_arena_geometry", bounds_rect, canopy_zone)
	_player_fighter.configure_control(1, p1_scheme)
	for mod in GameState.get_active_wardrobe_modifiers():
		_player_fighter.apply_stat_modifier(mod)

	_enemy_fighter = FighterActor.new()
	_enemy_fighter.name = "EnemyFighter"
	add_child(_enemy_fighter)
	_enemy_fighter.setup(e_id, "", not _p2_is_local, _bounds_radius)
	if _enemy_fighter.has_method("configure_arena_geometry"):
		_enemy_fighter.call("configure_arena_geometry", bounds_rect, canopy_zone)
	_enemy_fighter.configure_control(2, p2_scheme)
	_enemy_fighter.set_ai_difficulty(diff)
	_init_slot_device_bindings(p1_scheme, p2_scheme)

	_arena_cam.set_fighters(_player_fighter, _enemy_fighter)

	_player_fighter.opponent = _enemy_fighter
	_enemy_fighter.opponent = _player_fighter

	_connect_fighter_signals(_player_fighter, false)
	_connect_fighter_signals(_enemy_fighter, true)

	if _is_training:
		_player_fighter.training_mode = true
		_player_fighter.set_training_resource_refills(_training_regen_hp, _training_regen_sp, _training_regen_jp, _training_regen_sub)
		_enemy_fighter.training_mode = true
		_enemy_fighter.set_training_resource_refills(_training_regen_hp, _training_regen_sp, _training_regen_jp, _training_regen_sub)
		_enemy_fighter.set_training_dummy_mode(initial_dummy_mode)
		_dummy_recorder = TrainingDummyRecorder.new()
		_enemy_fighter.training_recorder = _dummy_recorder
		_training_telemetry = TrainingTelemetry.new()
		_training_telemetry.name = "TrainingTelemetry"
		add_child(_training_telemetry)
		_training_telemetry.setup(_player_fighter)
		_training_telemetry.input_recorded.connect(_on_drill_input_recorded)
		var drill_cfg_raw: Variant = match_cfg.get("combo_drill", {})
		var drill_cfg: Dictionary = drill_cfg_raw as Dictionary if drill_cfg_raw is Dictionary else {}
		if not drill_cfg.is_empty():
			_combo_drill = TrainingComboDrill.new()
			_combo_drill.name = "TrainingComboDrill"
			add_child(_combo_drill)
			_combo_drill.attach_telemetry(_training_telemetry)
			if _combo_drill.setup(self, _player_fighter, _enemy_fighter, drill_cfg):
				_combo_drill.drill_state_changed.connect(_on_drill_state_changed)
				_combo_drill.drill_completed.connect(_on_drill_completed)
			else:
				_combo_drill.queue_free()
				_combo_drill = null

	_build_hud(_arena_id_cached)
	_build_pause_overlay()
	_build_reconnect_overlay()
	_refresh_controls_and_movelist()
	if _is_training:
		_rebuild_training_checklist()
		reset_training_state()
	else:
		_start_round()

func _build_arena_diegetic_monitor(bounds_rect: Vector2) -> void:
	if not ResourceLoader.exists(DIEGETIC_MONITOR_SCENE_PATH):
		return
	var packed: PackedScene = load(DIEGETIC_MONITOR_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var monitor_node: Node = packed.instantiate()
	var monitor: DiegeticVideoMonitor = monitor_node as DiegeticVideoMonitor
	if monitor == null:
		monitor_node.queue_free()
		return
	var half_z: float = bounds_rect.y if bounds_rect != Vector2.ZERO else _bounds_radius
	var outer_z: float = half_z + 1.85
	monitor.name = "ShadowSlugArenaMonitor"
	monitor.video_path = "res://assets/video/monitors/shadow_slug_arena_loop.ogv"
	monitor.monitor_title = "SHADOW SLUG // ARENA FEED"
	monitor.caption_text = "Feed Arena Shadow Slug: trasmissione video ciclica dello scontro nel torneo."
	monitor.caption_enabled = true
	monitor.screen_size = Vector2(3.84, 2.16)
	monitor.accent_color = Color("#ff3b5c")
	# Montato in alto sul fondo esterno dell'arena, fuori da bounds_rect e sopra y = 3.6.
	monitor.position = Vector3(0.0, 4.85, -outer_z)
	monitor.rotation = Vector3(deg_to_rad(8.0), 0.0, 0.0)
	add_child(monitor)

func _connect_fighter_signals(f: FighterActor, is_enemy: bool) -> void:
	if not is_enemy:
		f.hp_changed.connect(func(hp_v: float, mx: float) -> void:
			if _p_hp_bar: _p_hp_bar.ratio = hp_v / maxf(1.0, mx)
			if _p_hp_lbl: _p_hp_lbl.text = "%d / %d HP" % [int(roundf(hp_v)), int(roundf(mx))]
		)
		f.sp_changed.connect(func(sp_v: float, mx: float) -> void:
			_update_sp_display(_p_sp_bar, _p_sp_val_lbl, sp_v, mx)
		)
		f.jp_changed.connect(func(jp_v: float, mx: float) -> void:
			_update_jp_display(_p_jp_bar, _p_jp_val_lbl, _p_jl_ready_pill, jp_v, mx)
		)
		f.guard_changed.connect(func(g_v: float, mx: float) -> void:
			_p_guard_ratio = clampf(g_v / maxf(1.0, mx), 0.0, 1.0)
			_update_guard_bar(_p_guard_bar, _p_guard_ratio, f.sim.state == FighterSimulation.State.GUARD_BROKEN)
		)
		f.sub_cd_changed.connect(func(r: float) -> void:
			_p_sub_ratio = clampf(r, 0.0, 1.0)
			_refresh_substitution_labels()
		)
		f.combo_sequence_changed.connect(func(txt: String) -> void:
			if _p_chain_lbl: _p_chain_lbl.text = txt
		)
		f.statuses_changed.connect(func(_st: Array) -> void:
			_reconcile_status_pills(f, _p_status_flow, _p_status_pills)
		)
		f.action_denied.connect(func(action_id: String, reason: String, detail: Dictionary) -> void:
			_on_fighter_action_denied(f, false, action_id, reason, detail)
		)
		f.form_changed.connect(func(_fl: String) -> void:
			_update_name_labels()
			_refresh_movelist_text()
			_flash_banner("%s!" % f.get_form_label(), 0.7)
		)
	else:
		f.hp_changed.connect(func(hp_v: float, mx: float) -> void:
			if _e_hp_bar: _e_hp_bar.ratio = hp_v / maxf(1.0, mx)
			if _e_hp_lbl: _e_hp_lbl.text = "%d / %d HP" % [int(roundf(hp_v)), int(roundf(mx))]
		)
		f.sp_changed.connect(func(sp_v: float, mx: float) -> void:
			_update_sp_display(_e_sp_bar, _e_sp_val_lbl, sp_v, mx)
		)
		f.jp_changed.connect(func(jp_v: float, mx: float) -> void:
			_update_jp_display(_e_jp_bar, _e_jp_val_lbl, _e_jl_ready_pill, jp_v, mx)
		)
		f.guard_changed.connect(func(g_v: float, mx: float) -> void:
			_e_guard_ratio = clampf(g_v / maxf(1.0, mx), 0.0, 1.0)
			_update_guard_bar(_e_guard_bar, _e_guard_ratio, f.sim.state == FighterSimulation.State.GUARD_BROKEN)
		)
		f.sub_cd_changed.connect(func(r: float) -> void:
			_e_sub_ratio = clampf(r, 0.0, 1.0)
			_refresh_substitution_labels()
		)
		f.combo_sequence_changed.connect(func(txt: String) -> void:
			if _e_chain_lbl: _e_chain_lbl.text = txt
		)
		f.statuses_changed.connect(func(_st: Array) -> void:
			_reconcile_status_pills(f, _e_status_flow, _e_status_pills)
		)
		f.action_denied.connect(func(action_id: String, reason: String, detail: Dictionary) -> void:
			_on_fighter_action_denied(f, true, action_id, reason, detail)
		)
		f.form_changed.connect(func(_fl: String) -> void:
			_update_name_labels()
			if _p2_is_local:
				_refresh_movelist_text()
				_flash_banner("%s!" % f.get_form_label(), 0.7)
		)

	_connect_fighter_vfx(f)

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
	if _hud_root and is_instance_valid(_hud_root):
		_hud_root.theme = UiThemeFactory.create_terminal_theme()
	if _pause_root and is_instance_valid(_pause_root):
		_pause_root.theme = UiThemeFactory.create_terminal_theme()
	if _pause_panel and is_instance_valid(_pause_panel):
		_pause_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 1))
		_apply_pause_button_styles()
	if _movelist_overlay and is_instance_valid(_movelist_overlay):
		_movelist_overlay.theme = UiThemeFactory.create_terminal_theme()
	if _p_card and is_instance_valid(_p_card):
		_p_card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT))
	if _e_card and is_instance_valid(_e_card):
		_e_card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_DANGER))
	UiThemeFactory.refresh_node_high_contrast(self)
	if not GameState.is_notification_sticky():
		if _flash_sticky:
			_flash_sticky = false
			if _banner_lbl != null and _phase == "fight":
				_banner_lbl.visible = false
				_apply_banner_layout(false)
		_p_combo_sticky = false
		_e_combo_sticky = false
	_refresh_timer_label()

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

	var hud_bbc := BackBufferCopy.new()
	hud_bbc.name = "HudGlassBackBufferCopy"
	hud_bbc.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	canvas.add_child(hud_bbc)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiThemeFactory.create_terminal_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)
	_hud_root = root

	# Responsive MarginContainer wrapper (zero clipping/duplication on Player 2)
	var safe_margin := MarginContainer.new()
	safe_margin.name = "HudSafeMargin"
	safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_margin.add_theme_constant_override("margin_left", 18)
	safe_margin.add_theme_constant_override("margin_right", 18)
	safe_margin.add_theme_constant_override("margin_top", 12)
	safe_margin.add_theme_constant_override("margin_bottom", 12)
	root.add_child(safe_margin)

	var hud_vbox := VBoxContainer.new()
	hud_vbox.name = "HudRootLayout"
	hud_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_vbox.add_theme_constant_override("separation", 8)
	safe_margin.add_child(hud_vbox)

	# Top row: P1 Card | Center Island | P2 Card
	var top := HBoxContainer.new()
	top.name = "TopHudBar"
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
	hud_vbox.add_child(top)

	# --- P1 DARK GLASS CARD ---
	_p_card = PanelContainer.new()
	_p_card.name = "P1HudCard"
	_p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_card.size_flags_stretch_ratio = 1.0
	_p_card.custom_minimum_size = Vector2(280, 0)
	_p_card.clip_contents = false
	_p_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT))
	UiThemeFactory.attach_glass_blur_backdrop(_p_card, Color(0.032, 0.048, 0.068, 0.70), 2.4)
	top.add_child(_p_card)

	var p_row := HBoxContainer.new()
	p_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_row.add_theme_constant_override("separation", 10)
	_p_card.add_child(p_row)

	_p_portrait_slot = Control.new()
	_p_portrait_slot.custom_minimum_size = Vector2(54, 54)
	_p_portrait_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_p_portrait_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_row.add_child(_p_portrait_slot)

	var p_col := VBoxContainer.new()
	p_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_col.add_theme_constant_override("separation", 4)
	p_row.add_child(p_col)

	var p_head_row := HBoxContainer.new()
	p_head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_head_row.add_theme_constant_override("separation", 8)
	p_col.add_child(p_head_row)
	_p_info_lbl = Label.new()
	_p_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_p_info_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_p_info_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	p_head_row.add_child(_p_info_lbl)
	_p_hp_lbl = Label.new()
	_p_hp_lbl.text = "1000 / 1000 HP"
	UiThemeFactory.apply_caption(_p_hp_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_p_hp_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	p_head_row.add_child(_p_hp_lbl)

	_p_hp_bar = UiThemeFactory.SegmentedBar.new(20, UiThemeFactory.COL_ACCENT, Vector2(0, 18))
	_p_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_hp_bar.ratio = 1.0
	p_col.add_child(_p_hp_bar)

	_p_guard_bar = UiThemeFactory.SegmentedBar.new(12, UiThemeFactory.COL_ACCENT, Vector2(0, 6))
	_p_guard_bar.name = "P1GuardBar"
	_p_guard_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_guard_bar.ratio = 1.0
	p_col.add_child(_p_guard_bar)

	var p_sp_row := HBoxContainer.new()
	p_sp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_sp_row.add_theme_constant_override("separation", 6)
	p_col.add_child(p_sp_row)
	var sp_tag := Label.new()
	sp_tag.text = "SP"
	UiThemeFactory.apply_caption(sp_tag, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	sp_tag.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	p_sp_row.add_child(sp_tag)
	_p_sp_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_CYAN, Vector2(64, 12))
	_p_sp_bar.name = "P1SpBar"
	_p_sp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_sp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_p_sp_bar.threshold_ratios = PackedFloat32Array([0.25, 0.30, 0.35])
	_p_sp_bar.ratio = 0.0
	p_sp_row.add_child(_p_sp_bar)
	_p_sp_val_lbl = Label.new()
	_p_sp_val_lbl.name = "P1SpValueLabel"
	_p_sp_val_lbl.text = "0/100"
	UiThemeFactory.apply_caption(_p_sp_val_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_p_sp_val_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	p_sp_row.add_child(_p_sp_val_lbl)

	var p_jp_row := HBoxContainer.new()
	p_jp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_jp_row.add_theme_constant_override("separation", 6)
	p_col.add_child(p_jp_row)
	var jp_tag := Label.new()
	jp_tag.text = "JP"
	UiThemeFactory.apply_caption(jp_tag, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	jp_tag.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	p_jp_row.add_child(jp_tag)
	_p_jp_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_WARN, Vector2(64, 12))
	_p_jp_bar.name = "P1JpBar"
	_p_jp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_jp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_p_jp_bar.ratio = 0.0
	p_jp_row.add_child(_p_jp_bar)
	_p_jp_val_lbl = Label.new()
	_p_jp_val_lbl.name = "P1JpValueLabel"
	_p_jp_val_lbl.text = "0/100"
	UiThemeFactory.apply_caption(_p_jp_val_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_p_jp_val_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	p_jp_row.add_child(_p_jp_val_lbl)
	_p_jl_ready_pill = UiThemeFactory.make_status_pill("JANKIE PRONTO!", UiThemeFactory.COL_WARN)
	_p_jl_ready_pill.name = "P1JankieReadyPill"
	if _p_jl_ready_pill.get_child_count() > 0 and _p_jl_ready_pill.get_child(0) is Label:
		(_p_jl_ready_pill.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
	_p_jl_ready_pill.visible = false
	p_jp_row.add_child(_p_jl_ready_pill)
	_p_sub_lbl = Label.new()
	_p_sub_lbl.name = "P1SubStatusLabel"
	UiThemeFactory.apply_caption(_p_sub_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_p_sub_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	p_jp_row.add_child(_p_sub_lbl)

	_p_deny_lbl = Label.new()
	_p_deny_lbl.name = "P1DenyCalloutLabel"
	_p_deny_lbl.visible = false
	_p_deny_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_p_deny_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_p_deny_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	p_col.add_child(_p_deny_lbl)

	_p_status_flow = HFlowContainer.new()
	_p_status_flow.name = "P1StatusPills"
	_p_status_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_status_flow.add_theme_constant_override("h_separation", 6)
	_p_status_flow.add_theme_constant_override("v_separation", 4)
	p_col.add_child(_p_status_flow)

	# --- CENTER MATCH ISLAND ---
	var mid_panel := PanelContainer.new()
	mid_panel.name = "CenterMatchIsland"
	mid_panel.custom_minimum_size = Vector2(142, 0)
	mid_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT, Color(0.025, 0.036, 0.052, 0.90), 1))
	UiThemeFactory.attach_glass_blur_backdrop(mid_panel, Color(0.02, 0.03, 0.045, 0.78), 2.8)
	top.add_child(mid_panel)
	var mid_col := VBoxContainer.new()
	mid_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_col.add_theme_constant_override("separation", 1)
	mid_panel.add_child(mid_col)
	_round_pill_lbl = Label.new()
	_round_pill_lbl.text = "TRAINING 04" if _is_training else ("ROUND 1 • BO%d" % _best_of)
	_round_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.apply_caption(_round_pill_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_round_pill_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN if _is_training else UiThemeFactory.COL_ACCENT)
	mid_col.add_child(_round_pill_lbl)
	_timer_lbl = Label.new()
	_timer_lbl.text = "∞" if _is_training else "99"
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.style_outlined_label(_timer_lbl, 34, Color.WHITE, 4, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	mid_col.add_child(_timer_lbl)
	_cam_mode_lbl = Label.new()
	_cam_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.apply_caption(_cam_mode_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_cam_mode_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	mid_col.add_child(_cam_mode_lbl)
	_device_pill_lbl = Label.new()
	_device_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.apply_caption(_device_pill_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_device_pill_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	mid_col.add_child(_device_pill_lbl)

	# --- P2 DARK GLASS CARD (mirrored, zero clipping) ---
	_e_card = PanelContainer.new()
	_e_card.name = "P2HudCard"
	_e_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_e_card.size_flags_stretch_ratio = 1.0
	_e_card.custom_minimum_size = Vector2(280, 0)
	_e_card.clip_contents = false
	_e_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_e_card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_DANGER))
	UiThemeFactory.attach_glass_blur_backdrop(_e_card, Color(0.050, 0.032, 0.044, 0.70), 2.4)
	top.add_child(_e_card)

	var e_row := HBoxContainer.new()
	e_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e_row.add_theme_constant_override("separation", 10)
	_e_card.add_child(e_row)

	var e_col := VBoxContainer.new()
	e_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e_col.add_theme_constant_override("separation", 4)
	e_row.add_child(e_col)

	var e_head_row := HBoxContainer.new()
	e_head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e_head_row.add_theme_constant_override("separation", 8)
	e_col.add_child(e_head_row)
	_e_hp_lbl = Label.new()
	_e_hp_lbl.text = "1000 / 1000 HP"
	UiThemeFactory.apply_caption(_e_hp_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_e_hp_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	e_head_row.add_child(_e_hp_lbl)
	_e_info_lbl = Label.new()
	_e_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_e_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_e_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_e_info_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_e_info_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	e_head_row.add_child(_e_info_lbl)

	_e_hp_bar = UiThemeFactory.SegmentedBar.new(20, UiThemeFactory.COL_DANGER, Vector2(0, 18))
	_e_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_e_hp_bar.ratio = 1.0
	e_col.add_child(_e_hp_bar)

	_e_guard_bar = UiThemeFactory.SegmentedBar.new(12, UiThemeFactory.COL_ACCENT, Vector2(0, 6))
	_e_guard_bar.name = "P2GuardBar"
	_e_guard_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_e_guard_bar.ratio = 1.0
	e_col.add_child(_e_guard_bar)

	var e_sp_row := HBoxContainer.new()
	e_sp_row.alignment = BoxContainer.ALIGNMENT_END
	e_sp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e_sp_row.add_theme_constant_override("separation", 6)
	e_col.add_child(e_sp_row)
	_e_sp_val_lbl = Label.new()
	_e_sp_val_lbl.name = "P2SpValueLabel"
	_e_sp_val_lbl.text = "0/100"
	UiThemeFactory.apply_caption(_e_sp_val_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_e_sp_val_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	e_sp_row.add_child(_e_sp_val_lbl)
	_e_sp_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_CYAN, Vector2(64, 12))
	_e_sp_bar.name = "P2SpBar"
	_e_sp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_e_sp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_e_sp_bar.threshold_ratios = PackedFloat32Array([0.25, 0.30, 0.35])
	_e_sp_bar.ratio = 0.0
	e_sp_row.add_child(_e_sp_bar)
	var esp_tag := Label.new()
	esp_tag.text = "SP"
	UiThemeFactory.apply_caption(esp_tag, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	esp_tag.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	e_sp_row.add_child(esp_tag)

	var e_jp_row := HBoxContainer.new()
	e_jp_row.alignment = BoxContainer.ALIGNMENT_END
	e_jp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e_jp_row.add_theme_constant_override("separation", 6)
	e_col.add_child(e_jp_row)
	_e_sub_lbl = Label.new()
	_e_sub_lbl.name = "P2SubStatusLabel"
	UiThemeFactory.apply_caption(_e_sub_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_e_sub_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	e_jp_row.add_child(_e_sub_lbl)
	_refresh_substitution_labels()
	_e_jl_ready_pill = UiThemeFactory.make_status_pill("JANKIE PRONTO!", UiThemeFactory.COL_WARN)
	_e_jl_ready_pill.name = "P2JankieReadyPill"
	if _e_jl_ready_pill.get_child_count() > 0 and _e_jl_ready_pill.get_child(0) is Label:
		(_e_jl_ready_pill.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
	_e_jl_ready_pill.visible = false
	e_jp_row.add_child(_e_jl_ready_pill)
	_e_jp_val_lbl = Label.new()
	_e_jp_val_lbl.name = "P2JpValueLabel"
	_e_jp_val_lbl.text = "0/100"
	UiThemeFactory.apply_caption(_e_jp_val_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_e_jp_val_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	e_jp_row.add_child(_e_jp_val_lbl)
	_e_jp_bar = UiThemeFactory.SegmentedBar.new(10, UiThemeFactory.COL_WARN, Vector2(64, 12))
	_e_jp_bar.name = "P2JpBar"
	_e_jp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_e_jp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_e_jp_bar.ratio = 0.0
	e_jp_row.add_child(_e_jp_bar)
	var ejp_tag := Label.new()
	ejp_tag.text = "JP"
	UiThemeFactory.apply_caption(ejp_tag, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	ejp_tag.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	e_jp_row.add_child(ejp_tag)

	_e_deny_lbl = Label.new()
	_e_deny_lbl.name = "P2DenyCalloutLabel"
	_e_deny_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_e_deny_lbl.visible = false
	_e_deny_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_e_deny_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_e_deny_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	e_col.add_child(_e_deny_lbl)

	_e_status_flow = HFlowContainer.new()
	_e_status_flow.name = "P2StatusPills"
	_e_status_flow.alignment = FlowContainer.ALIGNMENT_END
	_e_status_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_e_status_flow.add_theme_constant_override("h_separation", 6)
	_e_status_flow.add_theme_constant_override("v_separation", 4)
	e_col.add_child(_e_status_flow)

	_e_portrait_slot = Control.new()
	_e_portrait_slot.custom_minimum_size = Vector2(54, 54)
	_e_portrait_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_e_portrait_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e_row.add_child(_e_portrait_slot)

	# --- SUB-TOP FEEDBACK & COMBO / DAMAGE PANEL ---
	var mid_row := HBoxContainer.new()
	mid_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud_vbox.add_child(mid_row)

	var left_col := VBoxContainer.new()
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_theme_constant_override("separation", 4)
	mid_row.add_child(left_col)

	_p_move_lbl = Label.new()
	UiThemeFactory.style_outlined_label(_p_move_lbl, 15, Color("#9be8ff"), 4)
	left_col.add_child(_p_move_lbl)

	_p_chain_lbl = Label.new()
	UiThemeFactory.style_outlined_label(_p_chain_lbl, 13, UiThemeFactory.COL_ACCENT, 4)
	left_col.add_child(_p_chain_lbl)

	_combo_panel = PanelContainer.new()
	_combo_panel.name = "ComboDamagePanel"
	_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_panel.visible = false
	_combo_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_WARN, Color(0.06, 0.045, 0.025, 0.84), 1))
	left_col.add_child(_combo_panel)
	var combo_vb := VBoxContainer.new()
	combo_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combo_vb.add_theme_constant_override("separation", 1)
	_combo_panel.add_child(combo_vb)
	_combo_lbl = Label.new()
	UiThemeFactory.style_combo_label(_combo_lbl, 26, UiThemeFactory.COL_WARN)
	combo_vb.add_child(_combo_lbl)
	_combo_dmg_lbl = Label.new()
	UiThemeFactory.apply_label(_combo_dmg_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_combo_dmg_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	combo_vb.add_child(_combo_dmg_lbl)

	if _is_training:
		_build_training_controls(left_col)

	var mid_center := VBoxContainer.new()
	mid_center.name = "CenterDrillSlot"
	mid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_center.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mid_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_center.alignment = BoxContainer.ALIGNMENT_BEGIN
	mid_row.add_child(mid_center)

	if _is_training:
		_build_training_drill_hud(mid_center)

	if _is_training:
		_build_training_checklist_panel(mid_row)
	elif _p2_is_local:
		var right_col := VBoxContainer.new()
		right_col.name = "P2RightColumn"
		right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_col.add_theme_constant_override("separation", 4)
		mid_row.add_child(right_col)

		_e_move_lbl = Label.new()
		_e_move_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiThemeFactory.style_outlined_label(_e_move_lbl, 15, Color("#ff9bb8"), 4)
		right_col.add_child(_e_move_lbl)

		_e_chain_lbl = Label.new()
		_e_chain_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiThemeFactory.style_outlined_label(_e_chain_lbl, 13, UiThemeFactory.COL_DANGER, 4)
		right_col.add_child(_e_chain_lbl)

		_e_combo_panel = PanelContainer.new()
		_e_combo_panel.name = "P2ComboDamagePanel"
		_e_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_e_combo_panel.visible = false
		_e_combo_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_DANGER, Color(0.06, 0.025, 0.035, 0.84), 1))
		right_col.add_child(_e_combo_panel)
		var e_combo_vb := VBoxContainer.new()
		e_combo_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		e_combo_vb.add_theme_constant_override("separation", 1)
		_e_combo_panel.add_child(e_combo_vb)
		_e_combo_lbl = Label.new()
		_e_combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiThemeFactory.style_combo_label(_e_combo_lbl, 26, UiThemeFactory.COL_DANGER)
		e_combo_vb.add_child(_e_combo_lbl)
		_e_combo_dmg_lbl = Label.new()
		_e_combo_dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiThemeFactory.apply_label(_e_combo_dmg_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		_e_combo_dmg_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		e_combo_vb.add_child(_e_combo_dmg_lbl)

	# --- BOTTOM CONTROLS DOCK (Responsive, zero ellipsis truncation) ---
	var arena_info := GameDatabase.get_arena(arena_id)
	_arena_name_cached = str(arena_info.get("name", "ARENA"))
	var dock_panel := PanelContainer.new()
	dock_panel.name = "ControlsDockPanel"
	dock_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dock_sb: StyleBoxFlat = UiThemeFactory.make_dynamic_island_style(Color(1.0, 1.0, 1.0, 0.18))
	dock_sb.content_margin_left = 14
	dock_sb.content_margin_right = 14
	dock_sb.content_margin_top = 6
	dock_sb.content_margin_bottom = 6
	dock_panel.add_theme_stylebox_override("panel", dock_sb)
	hud_vbox.add_child(dock_panel)

	var dock_row := HBoxContainer.new()
	dock_row.name = "ControlsDockRow"
	dock_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_row.add_theme_constant_override("separation", 10)
	dock_panel.add_child(dock_row)

	_controls_flow = HFlowContainer.new()
	_controls_flow.name = "ControlsBindingsFlow"
	_controls_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_controls_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_flow.add_theme_constant_override("h_separation", 8)
	_controls_flow.add_theme_constant_override("v_separation", 4)
	dock_row.add_child(_controls_flow)

	_movelist_hint_chip = UiThemeFactory.make_status_pill("Mosse", UiThemeFactory.COL_ACCENT)
	_movelist_hint_chip.name = "MovelistHintChip"
	_movelist_hint_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	_movelist_hint_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_movelist_hint_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _movelist_hint_chip.get_child_count() > 0 and _movelist_hint_chip.get_child(0) is Label:
		_movelist_hint_lbl = _movelist_hint_chip.get_child(0) as Label
		_movelist_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	dock_row.add_child(_movelist_hint_chip)
	_controls_bar = _movelist_hint_lbl

	# --- CENTER BANNER (VS / ROUND / FIGHT / KO / DOUBLE KO / TIME OVER) ---
	_banner_lbl = Label.new()
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_banner_lbl.offset_left = -420
	_banner_lbl.offset_right = 420
	_banner_lbl.offset_top = -56
	_banner_lbl.offset_bottom = 56
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiThemeFactory.style_outlined_label(_banner_lbl, 48, UiThemeFactory.COL_ACCENT, 6)
	root.add_child(_banner_lbl)

	# Poster intro VS Owl Cave (non-training round 1)
	if not _is_training and ResourceLoader.exists("res://assets/ui/vs_owl_cave.jpg") and _round_num == 1:
		var vs_rect := TextureRect.new()
		vs_rect.name = "VsSplashBanner"
		vs_rect.texture = load("res://assets/ui/vs_owl_cave.jpg")
		vs_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vs_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		vs_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		vs_rect.modulate = Color(1, 1, 1, 0.86)
		vs_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(vs_rect)
		_vs_splash_rect = vs_rect
		var vs_eff: float = GameState.get_scaled_notification_duration(1.0)
		if vs_eff > 0.0:
			_vs_splash_tween = create_tween()
			_vs_splash_tween.tween_interval(0.55 * (vs_eff / 1.0))
			_vs_splash_tween.tween_property(vs_rect, "modulate:a", 0.0, 0.45 * (vs_eff / 1.0))
			_vs_splash_tween.tween_callback(_dismiss_vs_splash)

	# --- PAUSED CARD MOVELIST OVERLAY (dedicated CanvasLayer, PROCESS_MODE_WHEN_PAUSED) ---
	_movelist_layer = CanvasLayer.new()
	_movelist_layer.name = "TournamentMovelistLayer"
	_movelist_layer.layer = 15
	_movelist_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	add_child(_movelist_layer)

	_movelist_overlay = TournamentMovelistOverlay.new()
	_movelist_overlay.setup(_p2_is_local)
	_movelist_overlay.close_requested.connect(_close_movelist)
	_movelist_overlay.slot_selected.connect(_set_movelist_slot)
	_movelist_layer.add_child(_movelist_overlay)

	_movelist_panel = _movelist_overlay.panel
	_movelist_scroll = _movelist_overlay.scroll_container
	_movelist_body = _movelist_overlay.summary_label
	_movelist_tab_row = _movelist_overlay.tab_row
	_movelist_p1_btn = _movelist_overlay.tab_p1_btn
	_movelist_p2_btn = _movelist_overlay.tab_p2_btn

	# --- END MATCH SUMMARY & INSTANT REMATCH ---
	_end_panel = PanelContainer.new()
	_end_panel.name = "MatchEndPanel"
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -280
	_end_panel.offset_right = 280
	_end_panel.offset_top = -220
	_end_panel.offset_bottom = 220
	_end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_end_panel.custom_minimum_size = Vector2(560, 0)
	_end_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2))
	_end_panel.visible = false
	root.add_child(_end_panel)

	var evb := VBoxContainer.new()
	evb.add_theme_constant_override("separation", 10)
	_end_panel.add_child(evb)
	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_font_size(_end_title, 26, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_end_title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	evb.add_child(_end_title)
	_end_summary_lbl = Label.new()
	_end_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_end_summary_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_end_summary_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	evb.add_child(_end_summary_lbl)
	_rematch_btn = Button.new()
	_rematch_btn.name = "InstantRematchButton"
	_rematch_btn.text = "↺  RIVINCITA ISTANTANEA"
	_rematch_btn.custom_minimum_size = Vector2(0, 42)
	_rematch_btn.pressed.connect(instant_rematch)
	evb.add_child(_rematch_btn)
	_char_select_btn = Button.new()
	_char_select_btn.name = "PostMatchCharSelectButton"
	_char_select_btn.text = "⚔  SELEZIONA PERSONAGGIO"
	_char_select_btn.custom_minimum_size = Vector2(0, 40)
	_char_select_btn.pressed.connect(_return_to_hub_with_overlay.bind("roster"))
	evb.add_child(_char_select_btn)
	_stage_select_btn = Button.new()
	_stage_select_btn.name = "PostMatchStageSelectButton"
	_stage_select_btn.text = "🗺  SELEZIONA ARENA"
	_stage_select_btn.custom_minimum_size = Vector2(0, 40)
	_stage_select_btn.pressed.connect(_return_to_hub_with_overlay.bind("arenas"))
	evb.add_child(_stage_select_btn)
	var back := Button.new()
	back.name = "PostMatchReturnButton"
	back.text = "TORNA AL TERMINALE"
	back.custom_minimum_size = Vector2(0, 40)
	back.pressed.connect(_return_to_hub_or_title)
	evb.add_child(back)

	_log_overlay = NotificationLogOverlay.new()
	_log_overlay.closed.connect(_on_log_overlay_closed)
	root.add_child(_log_overlay)

	# --- 2P HOLD-TO-PAUSE COMPACT BADGE (hidden during active combat unless holding pause) ---
	_pause_hold_panel = PanelContainer.new()
	_pause_hold_panel.name = "PauseHoldBadge"
	_pause_hold_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_pause_hold_panel.offset_left = -310
	_pause_hold_panel.offset_right = -20
	_pause_hold_panel.offset_top = -84
	_pause_hold_panel.offset_bottom = -20
	_pause_hold_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_hold_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT, Color(0.055, 0.082, 0.072, 0.92), 1))
	_pause_hold_panel.visible = false
	root.add_child(_pause_hold_panel)

	var hold_vb := VBoxContainer.new()
	hold_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_vb.add_theme_constant_override("separation", 5)
	_pause_hold_panel.add_child(hold_vb)

	_pause_hold_lbl = Label.new()
	_pause_hold_lbl.text = "2P LOCALE · TIENI PREMUTO PAUSA (0.6s)"
	_pause_hold_lbl.add_theme_font_size_override("font_size", 11)
	_pause_hold_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	hold_vb.add_child(_pause_hold_lbl)

	_pause_hold_bar = UiThemeFactory.SegmentedBar.new(12, Color("#39ff14"), Vector2(250, 10))
	_pause_hold_bar.ratio = 0.0
	hold_vb.add_child(_pause_hold_bar)

	# --- DEDICATED MATCH PAUSE OVERLAY (PROCESS_MODE_WHEN_PAUSED, visible=false during live combat) ---
	_pause_overlay = MatchPauseOverlay.new()
	_pause_overlay.restart_requested.connect(_on_pause_restart_requested)
	_pause_overlay.exit_requested.connect(_on_pause_exit_requested)
	add_child(_pause_overlay)

	_rebuild_portraits()
	_update_name_labels()

func _is_match_timer_disabled() -> bool:
	return GameState.disable_match_timer_enabled and (_is_training or not _p2_is_local)

func _refresh_timer_label() -> void:
	if _timer_lbl == null:
		return
	if _is_training or _is_match_timer_disabled():
		_timer_lbl.text = "∞"
	else:
		_timer_lbl.text = str(int(ceilf(_round_timer)))

func _dismiss_vs_splash() -> void:
	if _vs_splash_tween != null and _vs_splash_tween.is_valid():
		_vs_splash_tween.kill()
	_vs_splash_tween = null
	if _vs_splash_rect != null and is_instance_valid(_vs_splash_rect):
		_vs_splash_rect.queue_free()
	_vs_splash_rect = null

func _apply_banner_layout(compact_top_edge: bool) -> void:
	if _banner_lbl == null:
		return
	if compact_top_edge:
		_banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_banner_lbl.offset_left = -360
		_banner_lbl.offset_right = 360
		_banner_lbl.offset_top = 112
		_banner_lbl.offset_bottom = 160
		UiThemeFactory.style_outlined_label(_banner_lbl, 24, UiThemeFactory.COL_ACCENT, 4)
	else:
		_banner_lbl.set_anchors_preset(Control.PRESET_CENTER)
		_banner_lbl.offset_left = -420
		_banner_lbl.offset_right = 420
		_banner_lbl.offset_top = -56
		_banner_lbl.offset_bottom = 56
		UiThemeFactory.style_outlined_label(_banner_lbl, 48, UiThemeFactory.COL_ACCENT, 6)

func _sync_ui_pause_state() -> void:
	var should_pause: bool = (_log_overlay != null and _log_overlay.visible)
	if should_pause == _match_paused_by_ui:
		return
	_match_paused_by_ui = should_pause
	if _player_fighter != null and is_instance_valid(_player_fighter) and _enemy_fighter != null and is_instance_valid(_enemy_fighter):
		if should_pause:
			_player_fighter.match_active = false
			_enemy_fighter.match_active = false
		elif _phase == "fight":
			_player_fighter.match_active = true
			_enemy_fighter.match_active = true

func toggle_notification_log(force_state: Variant = null) -> void:
	if _log_overlay == null:
		return
	var next: bool = (not _log_overlay.visible) if force_state == null else bool(force_state)
	if next:
		if _pause_root != null and is_instance_valid(_pause_root) and _pause_root.visible:
			_close_pause_modal(true)
		_log_overlay.open_log()
	else:
		_log_overlay.close_log()
	_sync_ui_pause_state()

func _on_log_overlay_closed() -> void:
	_sync_ui_pause_state()

func dismiss_sticky_banners() -> void:
	if _flash_sticky:
		_flash_sticky = false
		_flash_timer = 0.0
		if _banner_lbl != null and _phase == "fight":
			_banner_lbl.visible = false
			_apply_banner_layout(false)
	if _p_combo_sticky:
		_p_combo_sticky = false
		_p_combo_display_timer = 0.0
		if _combo_panel != null:
			_combo_panel.visible = false
			_p_combo_damage = 0.0
			_p_combo_hits = 0
	if _e_combo_sticky:
		_e_combo_sticky = false
		_e_combo_display_timer = 0.0
		if _e_combo_panel != null:
			_e_combo_panel.visible = false
			_e_combo_damage = 0.0
			_e_combo_hits = 0

func advance_round_manually() -> bool:
	if _phase != "round_end":
		return false
	_awaiting_manual_round_advance = false
	_phase_timer = 0.0
	if _p_rounds >= _rounds_to_win or _e_rounds >= _rounds_to_win:
		_finish_match()
	else:
		_round_num += 1
		_start_round()
	return true

func _rebuild_portraits() -> void:
	if _p_portrait_slot != null:
		for c in _p_portrait_slot.get_children():
			c.queue_free()
		_p_portrait_slot.add_child(UiThemeFactory.make_portrait_badge(_player_fighter.fighter_id, UiThemeFactory.COL_ACCENT, Vector2(54, 54)))
	if _e_portrait_slot != null:
		for c in _e_portrait_slot.get_children():
			c.queue_free()
		_e_portrait_slot.add_child(UiThemeFactory.make_portrait_badge(_enemy_fighter.fighter_id, UiThemeFactory.COL_DANGER, Vector2(54, 54)))

func _build_training_controls(parent: Control) -> void:
	_training_panel = PanelContainer.new()
	_training_panel.name = "TrainingControlPanel"
	_training_panel.custom_minimum_size = Vector2(256, 0)
	_training_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT, Color(0.025, 0.045, 0.038, 0.88), 1))
	parent.add_child(_training_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_training_panel.add_child(vb)

	_training_panel_hdr = Label.new()
	_training_panel_hdr.text = "04 STANZA ALLENAMENTO %s" % InputPromptManager.format_tokens("{TRAINING_PANEL}")
	_training_panel_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_training_panel_hdr, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_panel_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	vb.add_child(_training_panel_hdr)

	var p_opt := OptionButton.new()
	p_opt.name = "TrainingP1Select"
	var p_idx: int = 0
	for i: int in range(GameDatabase.ROSTER_ORDER.size()):
		var cid: String = GameDatabase.ROSTER_ORDER[i]
		p_opt.add_item("P1: %s" % str(GameDatabase.get_fighter_profile(cid).get("name", cid)), i)
		if cid == _player_fighter.fighter_id:
			p_idx = i
	p_opt.selected = p_idx
	p_opt.item_selected.connect(func(idx: int) -> void:
		swap_training_fighter(false, GameDatabase.ROSTER_ORDER[idx])
	)
	vb.add_child(p_opt)

	var d_opt := OptionButton.new()
	d_opt.name = "TrainingDummySelect"
	_training_dummy_ids.clear()
	_training_dummy_ids.append("mokujin")
	d_opt.add_item("Dummy: Mokujin Infetto", 0)
	for i: int in range(GameDatabase.ROSTER_ORDER.size()):
		var cid: String = GameDatabase.ROSTER_ORDER[i]
		_training_dummy_ids.append(cid)
		d_opt.add_item("Dummy: %s" % str(GameDatabase.get_fighter_profile(cid).get("name", cid)), i + 1)
	var d_idx: int = _training_dummy_ids.find(_enemy_fighter.fighter_id)
	d_opt.selected = d_idx if d_idx >= 0 else 0
	d_opt.disabled = false
	d_opt.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < _training_dummy_ids.size():
			swap_training_fighter(true, _training_dummy_ids[idx])
	)
	vb.add_child(d_opt)

	var m_opt := OptionButton.new()
	m_opt.name = "TrainingDummyModeSelect"
	_training_dummy_mode_opt = m_opt
	var m_idx: int = 0
	for i: int in range(DUMMY_MODES.size()):
		m_opt.add_item("Dummy: %s" % str(DUMMY_MODES[i]["label"]), i)
		if str(DUMMY_MODES[i]["id"]) == _enemy_fighter.training_dummy_mode:
			m_idx = i
	m_opt.selected = m_idx
	m_opt.item_selected.connect(func(idx: int) -> void:
		set_training_dummy_behavior(str(DUMMY_MODES[idx]["id"]))
	)
	vb.add_child(m_opt)

	# Record / Playback controls
	var rec_row := HBoxContainer.new()
	rec_row.name = "TrainingRecordPlaybackRow"
	rec_row.add_theme_constant_override("separation", 4)
	vb.add_child(rec_row)

	_training_rec_btn = Button.new()
	_training_rec_btn.name = "TrainingRecordButton"
	_training_rec_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_rec_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_rec_btn.pressed.connect(toggle_dummy_recording)
	rec_row.add_child(_training_rec_btn)

	_training_play_btn = Button.new()
	_training_play_btn.name = "TrainingPlayButton"
	_training_play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_play_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_play_btn.pressed.connect(toggle_dummy_playback)
	rec_row.add_child(_training_play_btn)

	# Positional Corner Reset Row
	var pos_row := HBoxContainer.new()
	pos_row.name = "TrainingSpawnPresetRow"
	pos_row.add_theme_constant_override("separation", 3)
	vb.add_child(pos_row)

	_training_pos_left_btn = Button.new()
	_training_pos_left_btn.name = "TrainingPosLeftButton"
	_training_pos_left_btn.text = "Angolo SX"
	_training_pos_left_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_pos_left_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_pos_left_btn.pressed.connect(func() -> void:
		set_training_spawn_preset("left_corner", true)
	)
	pos_row.add_child(_training_pos_left_btn)

	_training_pos_center_btn = Button.new()
	_training_pos_center_btn.name = "TrainingPosCenterButton"
	_training_pos_center_btn.text = "Centro"
	_training_pos_center_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_pos_center_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_pos_center_btn.pressed.connect(func() -> void:
		set_training_spawn_preset("center", true)
	)
	pos_row.add_child(_training_pos_center_btn)

	_training_pos_right_btn = Button.new()
	_training_pos_right_btn.name = "TrainingPosRightButton"
	_training_pos_right_btn.text = "Angolo DX"
	_training_pos_right_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_pos_right_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_pos_right_btn.pressed.connect(func() -> void:
		set_training_spawn_preset("right_corner", true)
	)
	pos_row.add_child(_training_pos_right_btn)

	_training_reset_btn = Button.new()
	_training_reset_btn.name = "TrainingResetButton"
	_training_reset_btn.text = "↺ RESET %s" % InputPromptManager.format_tokens("{TRAINING_RESET}")
	UiThemeFactory.apply_caption(_training_reset_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_reset_btn.pressed.connect(func() -> void:
		reset_training_state(_training_spawn_preset)
	)
	vb.add_child(_training_reset_btn)

	# 4 Independent Resource Refill Pills (HP / SP / JP / L1)
	var refill_row := HBoxContainer.new()
	refill_row.name = "TrainingResourceRefillRow"
	refill_row.add_theme_constant_override("separation", 3)
	vb.add_child(refill_row)

	_training_regen_hp_btn = Button.new()
	_training_regen_hp_btn.name = "TrainingRegenHpButton"
	_training_regen_hp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_regen_hp_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_regen_hp_btn.pressed.connect(func() -> void:
		set_training_resource_regen("hp", not _training_regen_hp)
	)
	refill_row.add_child(_training_regen_hp_btn)

	_training_regen_sp_btn = Button.new()
	_training_regen_sp_btn.name = "TrainingRegenSpButton"
	_training_regen_sp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_regen_sp_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_regen_sp_btn.pressed.connect(func() -> void:
		set_training_resource_regen("sp", not _training_regen_sp)
	)
	refill_row.add_child(_training_regen_sp_btn)

	_training_regen_jp_btn = Button.new()
	_training_regen_jp_btn.name = "TrainingRegenJpButton"
	_training_regen_jp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_regen_jp_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_regen_jp_btn.pressed.connect(func() -> void:
		set_training_resource_regen("jp", not _training_regen_jp)
	)
	refill_row.add_child(_training_regen_jp_btn)

	_training_regen_sub_btn = Button.new()
	_training_regen_sub_btn.name = "TrainingRegenSubButton"
	_training_regen_sub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_caption(_training_regen_sub_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_regen_sub_btn.pressed.connect(func() -> void:
		set_training_resource_regen("sub", not _training_regen_sub)
	)
	refill_row.add_child(_training_regen_sub_btn)

	var tel_chk := CheckButton.new()
	tel_chk.name = "ToggleTelemetryButton"
	tel_chk.text = "Telemetria Frame"
	UiThemeFactory.apply_caption(tel_chk, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	tel_chk.button_pressed = _training_telemetry_visible
	tel_chk.toggled.connect(set_training_telemetry_visible)
	vb.add_child(tel_chk)

	var hb_chk := CheckButton.new()
	hb_chk.name = "ToggleHitboxButton"
	hb_chk.text = "Hitbox / Hurtbox 3D"
	UiThemeFactory.apply_caption(hb_chk, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	hb_chk.button_pressed = _debug_boxes_enabled
	hb_chk.toggled.connect(toggle_debug_boxes)
	vb.add_child(hb_chk)

	if _arena_id_cached == "owl_cave_arena":
		var cage_chk := CheckButton.new()
		cage_chk.name = "TrainingOwlCageToggle"
		cage_chk.text = "Gabbia Metallica (Owl Cave)"
		UiThemeFactory.apply_caption(cage_chk, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		cage_chk.button_pressed = GameState.owl_cave_cage_enabled
		cage_chk.toggled.connect(func(on: bool) -> void:
			set_owl_cave_cage_enabled(on)
		)
		vb.add_child(cage_chk)

	_refresh_training_panel_buttons()

func _build_training_checklist_panel(parent: Control) -> void:
	_training_checklist_panel = PanelContainer.new()
	_training_checklist_panel.name = "TrainingChecklistPanel"
	_training_checklist_panel.custom_minimum_size = Vector2(276, 0)
	_training_checklist_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_training_checklist_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT, Color(0.032, 0.048, 0.072, 0.84), 1))
	parent.add_child(_training_checklist_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_training_checklist_panel.add_child(vb)

	var hdr_row := HBoxContainer.new()
	vb.add_child(hdr_row)
	_training_checklist_hdr = Label.new()
	_training_checklist_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_training_checklist_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_training_checklist_hdr.text = "CHECKLIST 15 MOSSE (0 / 15)"
	UiThemeFactory.apply_caption(_training_checklist_hdr, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_training_checklist_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	hdr_row.add_child(_training_checklist_hdr)

	var clr_btn := Button.new()
	clr_btn.text = "↺"
	clr_btn.custom_minimum_size = Vector2(28, 28)
	UiThemeFactory.apply_caption(clr_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	clr_btn.pressed.connect(func():
		_completed_moves.clear()
		_rebuild_training_checklist()
	)
	hdr_row.add_child(clr_btn)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	_training_checklist_box = VBoxContainer.new()
	_training_checklist_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_training_checklist_box.add_theme_constant_override("separation", 2)
	sc.add_child(_training_checklist_box)

func _rebuild_training_checklist() -> void:
	if _training_checklist_box == null or _player_fighter == null:
		return
	for c in _training_checklist_box.get_children():
		c.queue_free()
	_training_move_labels.clear()
	var fd: FighterData = _player_fighter.fighter_data
	if fd == null or fd.moves.is_empty():
		return
	for mv in fd.moves:
		if mv == null:
			continue
		var lbl := Label.new()
		var done: bool = _completed_moves.has(mv.move_id)
		var notation: String = InputPromptManager.format_tokens(mv.input_notation)
		lbl.text = "%s %02d. %s — %s" % ["[✓]" if done else "[ ]", mv.slot_index, mv.move_name, notation]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_caption(lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if done else UiThemeFactory.COL_DOSSIER)
		_training_checklist_box.add_child(lbl)
		_training_move_labels[mv.move_id] = lbl
	_update_training_checklist_header()

func _mark_training_move_done(move_id: String) -> void:
	if not _is_training or move_id.is_empty():
		return
	if _completed_moves.has(move_id):
		return
	_completed_moves[move_id] = true
	if _training_move_labels.has(move_id):
		var lbl: Label = _training_move_labels[move_id]
		if is_instance_valid(lbl):
			lbl.text = lbl.text.replace("[ ]", "[✓]")
			lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_update_training_checklist_header()

func _update_training_checklist_header() -> void:
	if _training_checklist_hdr == null:
		return
	var total := maxi(1, _training_move_labels.size())
	_training_checklist_hdr.text = "CHECKLIST 15 MOSSE (%d / %d)" % [_completed_moves.size(), total]

func set_training_dummy_behavior(mode: String) -> void:
	if _enemy_fighter == null:
		return
	if mode != "record_playback":
		_stop_dummy_recording_and_playback(false)
	_enemy_fighter.set_training_dummy_mode(mode)
	_sync_dummy_mode_dropdown(mode)
	_refresh_training_panel_buttons()
	_flash_banner("DUMMY: %s" % mode.to_upper(), 0.7)

func _sync_dummy_mode_dropdown(mode: String) -> void:
	if _training_dummy_mode_opt == null or not is_instance_valid(_training_dummy_mode_opt):
		return
	for i: int in range(DUMMY_MODES.size()):
		if str(DUMMY_MODES[i]["id"]) == mode:
			_training_dummy_mode_opt.selected = i
			return

func set_training_telemetry_visible(enabled: bool) -> void:
	_training_telemetry_visible = enabled
	if _drill_hud_panel != null and is_instance_valid(_drill_hud_panel):
		_drill_hud_panel.visible = enabled

func set_training_resource_regen(resource_id: String, enabled: bool) -> void:
	match resource_id.to_lower():
		"hp":
			_training_regen_hp = enabled
		"sp":
			_training_regen_sp = enabled
		"jp":
			_training_regen_jp = enabled
		"sub", "l1":
			_training_regen_sub = enabled
	_training_auto_regen = _training_regen_hp or _training_regen_sp or _training_regen_jp or _training_regen_sub
	if _player_fighter != null and is_instance_valid(_player_fighter):
		_player_fighter.set_training_resource_refills(_training_regen_hp, _training_regen_sp, _training_regen_jp, _training_regen_sub)
	if _enemy_fighter != null and is_instance_valid(_enemy_fighter):
		_enemy_fighter.set_training_resource_refills(_training_regen_hp, _training_regen_sp, _training_regen_jp, _training_regen_sub)
	_refresh_training_panel_buttons()

func set_training_spawn_preset(preset: String, apply_now: bool = false) -> void:
	var norm: String = preset if preset in ["center", "left_corner", "right_corner"] else "center"
	_training_spawn_preset = norm
	_refresh_training_panel_buttons()
	if apply_now:
		reset_training_state(norm)

func toggle_dummy_recording() -> void:
	if not _is_training or _dummy_recorder == null or _player_fighter == null or _enemy_fighter == null:
		return
	if _dummy_recorder.is_recording():
		var frames: int = _dummy_recorder.stop_recording()
		_enemy_fighter.training_recording_input = false
		_enemy_fighter.training_remote_channel = null
		_player_fighter.training_input_suspended = false
		if _training_telemetry != null:
			_training_telemetry.set_capture_enabled(true)
		_refresh_training_panel_buttons()
		_flash_banner("REC SALVATA (%d FRAME)" % frames if frames > 0 else "REC ANNULLATA", 0.9)
	else:
		_dummy_recorder.stop_playback()
		_enemy_fighter.set_training_dummy_mode("record_playback")
		_sync_dummy_mode_dropdown("record_playback")
		_player_fighter.training_input_suspended = true
		_enemy_fighter.training_recorder = _dummy_recorder
		_enemy_fighter.training_remote_channel = _player_fighter._get_input_channel()
		_enemy_fighter.training_recording_input = true
		if _training_telemetry != null:
			_training_telemetry.set_capture_enabled(false)
		_dummy_recorder.start_recording()
		_refresh_training_panel_buttons()
		_flash_banner("● REC DUMMY ATTIVA", 0.9)

func toggle_dummy_playback(loop: bool = true) -> void:
	if not _is_training or _dummy_recorder == null or _enemy_fighter == null:
		return
	if _dummy_recorder.is_recording():
		toggle_dummy_recording()
	if _dummy_recorder.is_playing():
		_dummy_recorder.stop_playback()
		_refresh_training_panel_buttons()
		_flash_banner("PLAYBACK DUMMY STOP", 0.7)
		return
	if not _dummy_recorder.has_recording():
		_flash_banner("NESSUNA REGISTRAZIONE DUMMY", 0.8)
		return
	_enemy_fighter.training_recorder = _dummy_recorder
	_enemy_fighter.set_training_dummy_mode("record_playback")
	_sync_dummy_mode_dropdown("record_playback")
	_dummy_recorder.start_playback(loop)
	_refresh_training_panel_buttons()
	_flash_banner("▶ PLAYBACK DUMMY (%d F)" % _dummy_recorder.get_frame_count(), 0.8)

func _stop_dummy_recording_and_playback(clear_buffer: bool = false) -> void:
	if _player_fighter != null and is_instance_valid(_player_fighter):
		_player_fighter.training_input_suspended = false
	if _enemy_fighter != null and is_instance_valid(_enemy_fighter):
		_enemy_fighter.training_recording_input = false
		_enemy_fighter.training_remote_channel = null
	if _training_telemetry != null and is_instance_valid(_training_telemetry):
		_training_telemetry.set_capture_enabled(true)
	if _dummy_recorder != null:
		if clear_buffer:
			_dummy_recorder.clear()
		else:
			_dummy_recorder.stop_recording()
			_dummy_recorder.stop_playback()
	_refresh_training_panel_buttons()

func _refresh_training_panel_buttons() -> void:
	if _training_panel_hdr != null and is_instance_valid(_training_panel_hdr):
		_training_panel_hdr.text = "04 STANZA ALLENAMENTO %s" % InputPromptManager.format_tokens("{TRAINING_PANEL}")
	if _training_reset_btn != null and is_instance_valid(_training_reset_btn):
		_training_reset_btn.text = "↺ RESET %s" % InputPromptManager.format_tokens("{TRAINING_RESET}")
	if _training_rec_btn != null and is_instance_valid(_training_rec_btn):
		var is_rec: bool = _dummy_recorder != null and _dummy_recorder.is_recording()
		_training_rec_btn.text = "■ STOP REC" if is_rec else ("● REC %s" % InputPromptManager.format_tokens("{TRAINING_REC}"))
		_training_rec_btn.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER if is_rec else UiThemeFactory.COL_TEXT)
	if _training_play_btn != null and is_instance_valid(_training_play_btn):
		var is_play: bool = _dummy_recorder != null and _dummy_recorder.is_playing()
		var has_rec: bool = _dummy_recorder != null and _dummy_recorder.has_recording()
		_training_play_btn.text = "■ STOP" if is_play else ("▶ PLAY %s" % InputPromptManager.format_tokens("{TRAINING_PLAY}"))
		_training_play_btn.disabled = not has_rec and not is_play
		_training_play_btn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if is_play else (UiThemeFactory.COL_CYAN if has_rec else UiThemeFactory.COL_MUTED))
	if _training_pos_left_btn != null and is_instance_valid(_training_pos_left_btn):
		_training_pos_left_btn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if _training_spawn_preset == "left_corner" else UiThemeFactory.COL_DOSSIER)
	if _training_pos_center_btn != null and is_instance_valid(_training_pos_center_btn):
		_training_pos_center_btn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if _training_spawn_preset == "center" else UiThemeFactory.COL_DOSSIER)
	if _training_pos_right_btn != null and is_instance_valid(_training_pos_right_btn):
		_training_pos_right_btn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if _training_spawn_preset == "right_corner" else UiThemeFactory.COL_DOSSIER)
	if _training_regen_hp_btn != null and is_instance_valid(_training_regen_hp_btn):
		_training_regen_hp_btn.text = "HP ON" if _training_regen_hp else "HP OFF"
		_training_regen_hp_btn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if _training_regen_hp else UiThemeFactory.COL_MUTED)
	if _training_regen_sp_btn != null and is_instance_valid(_training_regen_sp_btn):
		_training_regen_sp_btn.text = "SP ON" if _training_regen_sp else "SP OFF"
		_training_regen_sp_btn.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN if _training_regen_sp else UiThemeFactory.COL_MUTED)
	if _training_regen_jp_btn != null and is_instance_valid(_training_regen_jp_btn):
		_training_regen_jp_btn.text = "JP ON" if _training_regen_jp else "JP OFF"
		_training_regen_jp_btn.add_theme_color_override("font_color", UiThemeFactory.COL_WARN if _training_regen_jp else UiThemeFactory.COL_MUTED)
	if _training_regen_sub_btn != null and is_instance_valid(_training_regen_sub_btn):
		_training_regen_sub_btn.text = "L1 ON" if _training_regen_sub else "L1 OFF"
		_training_regen_sub_btn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if _training_regen_sub else UiThemeFactory.COL_MUTED)

func toggle_debug_boxes(enabled: bool) -> void:
	_debug_boxes_enabled = enabled
	if _player_fighter:
		_player_fighter.set_debug_boxes_visible(enabled)
	if _enemy_fighter:
		_enemy_fighter.set_debug_boxes_visible(enabled)

func set_owl_cave_cage_enabled(enabled: bool) -> bool:
	GameState.owl_cave_cage_enabled = enabled
	var changed := ArenaBuilder.set_owl_cage_enabled(_arena_root, enabled)
	if changed:
		_flash_banner("OWL CAVE: GABBIA ATTIVA" if enabled else "OWL CAVE: ARENA APERTA", 0.9)
	return changed

func swap_training_fighter(is_dummy: bool, new_fighter_id: String) -> void:
	if not _is_training:
		return
	var target := _enemy_fighter if is_dummy else _player_fighter
	if target == null:
		return
	_stop_dummy_recording_and_playback(true)
	var prev_dummy_mode := target.training_dummy_mode
	target.setup(new_fighter_id, "", is_dummy, _bounds_radius)
	target.training_mode = true
	target.set_training_resource_refills(_training_regen_hp, _training_regen_sp, _training_regen_jp, _training_regen_sub)
	if is_dummy:
		target.training_recorder = _dummy_recorder
		target.set_training_dummy_mode(prev_dummy_mode)
	else:
		if _training_telemetry != null and is_instance_valid(_training_telemetry):
			_training_telemetry.set_player(_player_fighter)
	target.set_debug_boxes_visible(_debug_boxes_enabled)
	if not is_dummy:
		_completed_moves.clear()
		_rebuild_training_checklist()
	_rebuild_portraits()
	_update_name_labels()
	_refresh_movelist_text()
	reset_training_state()

func _get_training_spawn_positions(preset: String) -> Array[Vector3]:
	var max_x: float = (_arena_bounds_rect.x - 1.15) if _arena_bounds_rect != Vector2.ZERO else (_bounds_radius - 1.15)
	max_x = maxf(3.2, max_x)
	match preset:
		"left_corner":
			return [Vector3(-max_x + 2.4, 0.02, 0.0), Vector3(-max_x, 0.02, 0.0)]
		"right_corner":
			return [Vector3(max_x - 2.4, 0.02, 0.0), Vector3(max_x, 0.02, 0.0)]
		_:
			return [Vector3(-2.8, 0.02, 0.0), Vector3(2.8, 0.02, 0.0)]

func _clear_training_spawn_zone(p1_pos: Vector3 = Vector3(-2.8, 0.02, 0.0), p2_pos: Vector3 = Vector3(2.8, 0.02, 0.0)) -> void:
	if _arena_root == null:
		return
	var p1_spawn: Vector2 = Vector2(p1_pos.x, p1_pos.z)
	var p2_spawn: Vector2 = Vector2(p2_pos.x, p2_pos.z)
	var radius_sq: float = 2.4 * 2.4
	var nodes: Array[Node] = _arena_root.find_children("*", "RigidBody3D", true, false)
	for node: Node in nodes:
		var rb: RigidBody3D = node as RigidBody3D
		if rb == null or not is_instance_valid(rb):
			continue
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		var pos: Vector3 = rb.global_position
		var pos_xz: Vector2 = Vector2(pos.x, pos.z)
		if pos_xz.distance_squared_to(p1_spawn) <= radius_sq or pos_xz.distance_squared_to(p2_spawn) <= radius_sq:
			pos.z = 4.2 if pos.z >= 0.0 else -4.2
			rb.global_position = pos
		rb.sleeping = true

func reset_training_state(spawn_preset: String = "") -> void:
	_close_movelist(false)
	_stop_dummy_recording_and_playback(false)
	_clear_denial_feedback()
	_clear_dynamic_entities()
	var active_preset: String = spawn_preset if spawn_preset in ["center", "left_corner", "right_corner"] else _training_spawn_preset
	var spawn_pair: Array[Vector3] = _get_training_spawn_positions(active_preset)
	var p1_spawn: Vector3 = spawn_pair[0]
	var p2_spawn: Vector3 = spawn_pair[1]
	_clear_training_spawn_zone(p1_spawn, p2_spawn)
	_p_combo_hits = 0
	_p_combo_damage = 0.0
	_p_combo_display_timer = 0.0
	if _combo_panel:
		_combo_panel.visible = false
	_phase = "fight"
	GameState.set_combat_active(true)
	_timer_lbl.text = "∞"
	if _banner_lbl:
		_banner_lbl.visible = false
	if _end_panel:
		_end_panel.visible = false
	_player_fighter.reset_for_round(p1_spawn)
	_enemy_fighter.reset_for_round(p2_spawn)
	if _training_regen_sp:
		_player_fighter.add_sp(_player_fighter.sim.max_sp)
		_enemy_fighter.add_sp(_enemy_fighter.sim.max_sp)
	if _training_regen_jp:
		_player_fighter.add_jp(_player_fighter.sim.max_jp)
		_enemy_fighter.add_jp(_enemy_fighter.sim.max_jp)
	_player_fighter.match_active = true
	_enemy_fighter.match_active = true
	_update_name_labels()
	if _combo_drill != null and is_instance_valid(_combo_drill):
		_combo_drill.apply_drill_setup()
	_refresh_drill_tape_ui()
	_update_drill_frame_data_ui()

func _build_training_drill_hud(parent: Control) -> void:
	var has_drill: bool = (_combo_drill != null and is_instance_valid(_combo_drill))
	_drill_hud_panel = PanelContainer.new()
	_drill_hud_panel.name = "TrainingDrillHudPanel"
	_drill_hud_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_drill_hud_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_drill_hud_panel.custom_minimum_size = Vector2(460, 0)
	_drill_hud_panel.visible = _training_telemetry_visible
	_drill_hud_panel.add_theme_stylebox_override(
		"panel",
		UiThemeFactory.make_dark_glass_panel_style(
			UiThemeFactory.COL_CYAN if has_drill else UiThemeFactory.COL_ACCENT,
			Color(0.024, 0.042, 0.036, 0.88) if not has_drill else Color(0.028, 0.044, 0.068, 0.88),
			1
		)
	)
	parent.add_child(_drill_hud_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_drill_hud_panel.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	_drill_title_lbl = Label.new()
	_drill_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drill_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_drill_title_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_drill_title_lbl.text = "■ TELEMETRIA LIBERA" if not has_drill else ""
	_drill_title_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT if has_drill else UiThemeFactory.COL_ACCENT)
	top_row.add_child(_drill_title_lbl)

	_drill_badge_lbl = Label.new()
	_drill_badge_lbl.text = "IN CORSO" if has_drill else "60 FPS LOCKED"
	UiThemeFactory.apply_caption(_drill_badge_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_drill_badge_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN if has_drill else UiThemeFactory.COL_MUTED)
	top_row.add_child(_drill_badge_lbl)

	if has_drill:
		_drill_input_lbl = Label.new()
		_drill_input_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_caption(_drill_input_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		_drill_input_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
		vb.add_child(_drill_input_lbl)
	else:
		_drill_input_lbl = null

	# Input History Tape (12 slot pre-allocati, zero allocazioni per-frame)
	var tape_row := HBoxContainer.new()
	tape_row.name = "InputHistoryTape"
	tape_row.add_theme_constant_override("separation", 3)
	vb.add_child(tape_row)
	var tape_tag := Label.new()
	tape_tag.text = "INPUT"
	UiThemeFactory.apply_caption(tape_tag, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	tape_tag.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	tape_row.add_child(tape_tag)

	_drill_tape_labels.clear()
	_tape_chip_normal_sb = StyleBoxFlat.new()
	_tape_chip_normal_sb.bg_color = Color(0.07, 0.11, 0.10, 0.88)
	_tape_chip_normal_sb.border_color = Color(0.20, 0.65, 0.42, 0.35)
	_tape_chip_normal_sb.set_border_width_all(1)
	_tape_chip_normal_sb.set_corner_radius_all(3)
	_tape_chip_normal_sb.content_margin_left = 3
	_tape_chip_normal_sb.content_margin_right = 3
	_tape_chip_normal_sb.content_margin_top = 1
	_tape_chip_normal_sb.content_margin_bottom = 1

	_tape_chip_latest_sb = StyleBoxFlat.new()
	_tape_chip_latest_sb.bg_color = UiThemeFactory.COL_ACCENT
	_tape_chip_latest_sb.border_color = UiThemeFactory.COL_ACCENT
	_tape_chip_latest_sb.set_border_width_all(1)
	_tape_chip_latest_sb.set_corner_radius_all(3)
	_tape_chip_latest_sb.content_margin_left = 3
	_tape_chip_latest_sb.content_margin_right = 3
	_tape_chip_latest_sb.content_margin_top = 1
	_tape_chip_latest_sb.content_margin_bottom = 1

	for i: int in range(DRILL_TAPE_SLOTS):
		var chip := Label.new()
		chip.name = "TapeSlot_%d" % i
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.custom_minimum_size = Vector2(30, 22)
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip.autowrap_mode = TextServer.AUTOWRAP_OFF
		chip.text = "·"
		UiThemeFactory.apply_caption(chip, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		chip.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		chip.add_theme_stylebox_override("normal", _tape_chip_normal_sb)
		tape_row.add_child(chip)
		_drill_tape_labels.append(chip)

	# Frame Data Bar segmentata (Startup | Active | Recovery) + cursore live
	_drill_fd_track = Control.new()
	_drill_fd_track.name = "FrameDataBarTrack"
	_drill_fd_track.custom_minimum_size = Vector2(0, 12)
	_drill_fd_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drill_fd_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_drill_fd_track)

	var fd_hbox := HBoxContainer.new()
	fd_hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	fd_hbox.add_theme_constant_override("separation", 1)
	fd_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drill_fd_track.add_child(fd_hbox)

	_drill_fd_startup = ColorRect.new()
	_drill_fd_startup.color = Color("#38b6ff")
	_drill_fd_startup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drill_fd_startup.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drill_fd_startup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fd_hbox.add_child(_drill_fd_startup)

	_drill_fd_active = ColorRect.new()
	_drill_fd_active.color = Color("#ff3b5c")
	_drill_fd_active.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drill_fd_active.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drill_fd_active.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fd_hbox.add_child(_drill_fd_active)

	_drill_fd_recovery = ColorRect.new()
	_drill_fd_recovery.color = Color("#7c899c")
	_drill_fd_recovery.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drill_fd_recovery.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_drill_fd_recovery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fd_hbox.add_child(_drill_fd_recovery)

	_drill_fd_cursor = ColorRect.new()
	_drill_fd_cursor.color = Color(1.0, 1.0, 1.0, 0.95)
	_drill_fd_cursor.size = Vector2(3, 14)
	_drill_fd_cursor.position = Vector2(0, -1)
	_drill_fd_cursor.visible = false
	_drill_fd_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drill_fd_track.add_child(_drill_fd_cursor)

	var fd_row := HBoxContainer.new()
	fd_row.add_theme_constant_override("separation", 6)
	vb.add_child(fd_row)
	_drill_fd_lbl = Label.new()
	_drill_fd_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drill_fd_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_drill_fd_lbl.text = "S:0 A:0 R:0  |  HIT +0  BLK +0"
	UiThemeFactory.apply_caption(_drill_fd_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_drill_fd_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	fd_row.add_child(_drill_fd_lbl)
	_drill_fd_phase_lbl = Label.new()
	_drill_fd_phase_lbl.text = "IDLE"
	UiThemeFactory.apply_caption(_drill_fd_phase_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_drill_fd_phase_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	fd_row.add_child(_drill_fd_phase_lbl)

	if has_drill:
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 6)
		vb.add_child(btn_row)

		var retry_btn := Button.new()
		retry_btn.name = "DrillRetryButton"
		retry_btn.text = "Ripeti Drill %s" % InputPromptManager.format_tokens("{TRAINING_RESET}")
		retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiThemeFactory.apply_caption(retry_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		retry_btn.pressed.connect(reset_training_state)
		btn_row.add_child(retry_btn)

		var back_btn := Button.new()
		back_btn.name = "DrillReturnDossierButton"
		back_btn.text = "Torna al Fascicolo"
		back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiThemeFactory.apply_caption(back_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		back_btn.pressed.connect(return_to_dossier_from_drill)
		btn_row.add_child(back_btn)

		_on_drill_state_changed(_combo_drill.get_state_dict())

func _on_drill_state_changed(state: Dictionary) -> void:
	if _drill_hud_panel == null:
		return
	var slot_num: int = int(state.get("target_move_index", 0)) + 1
	var mv_name: String = str(state.get("move_name", "MOSSA"))
	var nota: String = str(state.get("input_notation", ""))
	var done: bool = bool(state.get("completed", false))
	if _drill_title_lbl != null:
		_drill_title_lbl.text = "DRILL %02d • %s" % [slot_num, mv_name]
	if _drill_input_lbl != null:
		_drill_input_lbl.text = InputPromptManager.format_tokens(nota)
	if _drill_badge_lbl != null:
		if done:
			_drill_badge_lbl.text = "✓ COMPLETATA!"
			_drill_badge_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
		else:
			_drill_badge_lbl.text = "IN CORSO"
			_drill_badge_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)

func _on_drill_completed(_fighter_id: String, _move_index: int, move_id: String) -> void:
	_mark_training_move_done(move_id)
	if _combo_drill != null:
		_on_drill_state_changed(_combo_drill.get_state_dict())
	_flash_banner("✓ DRILL COMPLETATA!", 1.2)

func _on_drill_input_recorded(_entry: Dictionary) -> void:
	_refresh_drill_tape_ui()

func _refresh_drill_tape_ui() -> void:
	if _training_telemetry == null or not is_instance_valid(_training_telemetry) or _drill_tape_labels.is_empty():
		return
	var hist: Array[Dictionary] = _training_telemetry.get_input_history_ref()
	var count: int = mini(hist.size(), DRILL_TAPE_SLOTS)
	var offset: int = DRILL_TAPE_SLOTS - count
	var start_idx: int = hist.size() - count
	for i: int in range(DRILL_TAPE_SLOTS):
		var lbl: Label = _drill_tape_labels[i]
		var is_latest: bool = (count > 0 and i == DRILL_TAPE_SLOTS - 1)
		if i < offset:
			lbl.text = "·"
			lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
			if _tape_chip_normal_sb != null:
				lbl.add_theme_stylebox_override("normal", _tape_chip_normal_sb)
		else:
			var entry: Dictionary = hist[start_idx + (i - offset)]
			lbl.text = str(entry.get("label", entry.get("token", "")))
			if is_latest and _tape_chip_latest_sb != null:
				lbl.add_theme_stylebox_override("normal", _tape_chip_latest_sb)
				lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT_DARK)
			else:
				if _tape_chip_normal_sb != null:
					lbl.add_theme_stylebox_override("normal", _tape_chip_normal_sb)
				lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)

func _update_drill_frame_data_ui() -> void:
	if _training_telemetry == null or not is_instance_valid(_training_telemetry) or _drill_fd_track == null:
		return
	_training_telemetry.refresh_live_frame_data()
	var s_f: int = _training_telemetry.live_startup_frames
	var a_f: int = _training_telemetry.live_active_frames
	var r_f: int = _training_telemetry.live_recovery_frames
	var ah: int = _training_telemetry.live_advantage_hit
	var ab: int = _training_telemetry.live_advantage_block
	var cur: int = _training_telemetry.live_current_frame
	var ph: String = _training_telemetry.live_phase

	if s_f != _last_fd_s or a_f != _last_fd_a or r_f != _last_fd_r or ah != _last_fd_ah or ab != _last_fd_ab:
		_last_fd_s = s_f
		_last_fd_a = a_f
		_last_fd_r = r_f
		_last_fd_ah = ah
		_last_fd_ab = ab
		_drill_fd_startup.size_flags_stretch_ratio = float(maxi(1, s_f))
		_drill_fd_active.size_flags_stretch_ratio = float(maxi(1, a_f))
		_drill_fd_recovery.size_flags_stretch_ratio = float(maxi(1, r_f))
		if _drill_fd_lbl != null:
			_drill_fd_lbl.text = "S:%d A:%d R:%d  |  HIT %+d  BLK %+d" % [s_f, a_f, r_f, ah, ab]

	if ph != _last_fd_phase:
		_last_fd_phase = ph
		if _drill_fd_phase_lbl != null:
			_drill_fd_phase_lbl.text = ph
			if ph == "STARTUP":
				_drill_fd_phase_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
			elif ph == "ACTIVE":
				_drill_fd_phase_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
			elif ph == "RECOVERY":
				_drill_fd_phase_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
			else:
				_drill_fd_phase_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)

	if cur != _last_fd_cur:
		_last_fd_cur = cur
		var total_f: int = maxi(1, s_f + a_f + r_f)
		if ph == "IDLE":
			_drill_fd_cursor.visible = false
		else:
			_drill_fd_cursor.visible = true
			var frac: float = clampf(float(cur) / float(total_f), 0.0, 1.0)
			_drill_fd_cursor.position.x = clampf(frac * _drill_fd_track.size.x - 1.5, 0.0, maxf(0.0, _drill_fd_track.size.x - 3.0))

func return_to_dossier_from_drill() -> void:
	_reset_time_scale()
	var fid: String = _combo_drill.get_fighter_id() if (_combo_drill != null and is_instance_valid(_combo_drill)) else _player_fighter.fighter_id
	var target_scene: String = _combo_drill.get_return_to() if (_combo_drill != null and is_instance_valid(_combo_drill)) else TrainingComboDrill.DEFAULT_RETURN_SCENE
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if "pending_dossier_state" in gs:
			gs.set("pending_dossier_state", {"fighter_id": fid, "tab": 2})
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("go_to_scene_async", target_scene, false)
	else:
		get_tree().change_scene_to_file(target_scene)

func _get_substitution_glyph() -> String:
	var ipm := get_node_or_null("/root/InputPromptManager")
	if ipm != null and ipm.has_method("glyph"):
		var g := str(ipm.call("glyph", "SUBSTITUTION"))
		if not g.is_empty():
			return g
	return "[L]"

func _refresh_substitution_labels() -> void:
	var glyph := _get_substitution_glyph()
	if _p_sub_lbl:
		var p_ready := _p_sub_ratio >= 0.99
		_p_sub_lbl.text = "%s PRONTA" % glyph if p_ready else "%s %d%%" % [glyph, int(roundf(_p_sub_ratio * 100.0))]
		_p_sub_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if p_ready else UiThemeFactory.COL_MUTED)
	if _e_sub_lbl:
		var e_ready := _e_sub_ratio >= 0.99
		_e_sub_lbl.text = "%s PRONTA" % glyph if e_ready else "%s %d%%" % [glyph, int(roundf(_e_sub_ratio * 100.0))]
		_e_sub_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER if e_ready else UiThemeFactory.COL_MUTED)

func _update_guard_bar(bar: UiThemeFactory.SegmentedBar, ratio: float, is_guard_broken: bool) -> void:
	if bar == null:
		return
	var clamped := clampf(ratio, 0.0, 1.0)
	bar.ratio = clamped
	if is_guard_broken or clamped < 0.25:
		if GameState.reduce_flash_enabled:
			bar.fill_color = UiThemeFactory.COL_DANGER
		else:
			var pulse := 0.5 - 0.5 * cos(_guard_pulse_time * 8.0)
			bar.fill_color = UiThemeFactory.COL_DANGER.lerp(UiThemeFactory.COL_WARN, pulse * 0.45)
	elif clamped <= 0.5:
		bar.fill_color = UiThemeFactory.COL_WARN
	else:
		bar.fill_color = UiThemeFactory.COL_ACCENT

func _format_dock_token(raw: String, channel: PlayerInputChannel = null) -> String:
	var fmt: String = InputManager.format_tokens_for_channel(raw, channel) if channel != null else InputPromptManager.format_tokens(raw)
	return fmt.replace(" / ", "/").replace("[G/LMB+RMB]", "[G]").replace("Shift SX", "Shift")

func _build_dock_text_chip(text_val: String, accent: Color = UiThemeFactory.COL_DOSSIER, chip_name: String = "") -> PanelContainer:
	var chip := PanelContainer.new()
	if not chip_name.is_empty():
		chip.name = chip_name
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb: StyleBoxFlat = UiThemeFactory.make_capsule_chip_style(
		Color(0.055, 0.075, 0.110, 0.92),
		Color(accent.r, accent.g, accent.b, 0.45)
	)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.text = text_val
	UiThemeFactory.apply_caption(lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	chip.add_child(lbl)
	return chip

func _build_dock_binding_chip(key_token: String, action_label: String, accent: Color = UiThemeFactory.COL_DOSSIER) -> PanelContainer:
	return _build_dock_text_chip("%s %s" % [_format_dock_token(key_token), action_label], accent)

func _refresh_controls_and_movelist() -> void:
	_refresh_substitution_labels()
	if _controls_flow != null:
		var old_chips: Array[Node] = _controls_flow.get_children()
		for ch_node: Node in old_chips:
			_controls_flow.remove_child(ch_node)
			ch_node.free()
		if _p2_is_local and _player_fighter != null and _enemy_fighter != null:
			var p1_tpl: String = "P1 ({DEVICE_LABEL}): {MOVE} Muovi {LIGHT} Legg {HEAVY} Pes/GB {SUBSTITUTION} Sub {SPECIAL} Spec {GRAB} Presa {BLOCK} Parata {DASH} Dash {TRANSFORM} Forma"
			var p2_tpl: String = "P2 ({DEVICE_LABEL}): {MOVE} Muovi {LIGHT} Legg {HEAVY} Pes/GB {SUBSTITUTION} Sub {SPECIAL} Spec {GRAB} Presa {BLOCK} Parata {DASH} Dash {TRANSFORM} Forma"
			var p1_bar: String = _format_dock_token(p1_tpl, _player_fighter.input_channel)
			var p2_bar: String = _format_dock_token(p2_tpl, _enemy_fighter.input_channel)
			_controls_flow.add_child(_build_dock_text_chip(p1_bar, UiThemeFactory.COL_CYAN, "P1ControlsSummaryChip"))
			_controls_flow.add_child(_build_dock_text_chip(p2_bar, UiThemeFactory.COL_DANGER, "P2ControlsSummaryChip"))
		else:
			var core_bindings: Array[Array] = [
				["{MOVE}", "Muovi", UiThemeFactory.COL_DOSSIER],
				["{LIGHT}", "Leggero", UiThemeFactory.COL_DOSSIER],
				["{HEAVY}", "Pes/GB", UiThemeFactory.COL_DOSSIER],
				["{SPECIAL}", "Spec/JL", UiThemeFactory.COL_CYAN],
				["{SUBSTITUTION}", "L1 Sost.", UiThemeFactory.COL_ACCENT],
				["{GRAB}", "Presa", UiThemeFactory.COL_WARN],
				["{BLOCK}", "Parata", UiThemeFactory.COL_DOSSIER],
				["{DASH}", "Dash", UiThemeFactory.COL_DOSSIER],
			]
			for entry: Array in core_bindings:
				_controls_flow.add_child(_build_dock_binding_chip(str(entry[0]), str(entry[1]), entry[2] as Color))
			if _is_training:
				_controls_flow.add_child(_build_dock_binding_chip("{TRAINING_PANEL}", "Pannello", UiThemeFactory.COL_CYAN))
				_controls_flow.add_child(_build_dock_binding_chip("{TRAINING_RESET}", "Reset", UiThemeFactory.COL_WARN))
				_controls_flow.add_child(_build_dock_binding_chip("{TRAINING_REC}", "Rec", UiThemeFactory.COL_DANGER))
				_controls_flow.add_child(_build_dock_binding_chip("{TRAINING_PLAY}", "Play", UiThemeFactory.COL_ACCENT))
				_refresh_training_panel_buttons()
				if _training_telemetry != null and is_instance_valid(_training_telemetry):
					_training_telemetry.refresh_input_labels()
					_refresh_drill_tape_ui()
	if _movelist_hint_lbl != null:
		_movelist_hint_lbl.text = "%s Mosse" % _format_dock_token("{MOVELIST}")
	if _cam_mode_lbl:
		_cam_mode_lbl.text = InputPromptManager.format_tokens("{AUTO_CAM} %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode % CAM_MODE_NAMES.size()])
	if _device_pill_lbl:
		var gset := InputPromptManager.get_active_glyph_set()
		_device_pill_lbl.text = InputPromptManager.get_device_label()
		if gset != null:
			_device_pill_lbl.add_theme_color_override("font_color", gset.accent_color)
	_refresh_movelist_text()
	if _pause_overlay != null and is_instance_valid(_pause_overlay) and _pause_overlay.is_overlay_open():
		_pause_overlay.refresh_live_data(_build_pause_context())
	if _combo_drill != null and is_instance_valid(_combo_drill) and _drill_input_lbl != null:
		_drill_input_lbl.text = InputPromptManager.format_tokens(_combo_drill.get_target_move_notation())

func _set_movelist_slot(slot: int) -> void:
	_movelist_slot = 2 if (slot == 2 and _p2_is_local and _enemy_fighter != null) else 1
	_refresh_movelist_text()

func _refresh_movelist_text() -> void:
	if _movelist_overlay == null or _player_fighter == null:
		return
	var active_slot: int = 2 if (_p2_is_local and _movelist_slot == 2 and _enemy_fighter != null) else 1
	var target_fighter: FighterActor = _enemy_fighter if active_slot == 2 else _player_fighter
	_movelist_overlay.refresh_for_fighter(target_fighter, active_slot, _player_fighter, _enemy_fighter)

func _open_movelist(requested_slot: int = -1, from_pause: bool = false) -> void:
	if _movelist_overlay == null or _phase == "match_end":
		return
	if _reconnect_modal != null and _reconnect_modal.visible:
		return
	_movelist_opened_from_pause = from_pause
	if from_pause:
		_pause_focus_scope.close(false)
		if _pause_root != null and is_instance_valid(_pause_root):
			_pause_root.visible = false
		if _pause_layer != null and is_instance_valid(_pause_layer):
			_pause_layer.visible = false
	if requested_slot == 1 or requested_slot == 2:
		_movelist_slot = requested_slot if (_p2_is_local and _enemy_fighter != null) else 1
	_refresh_movelist_text()
	_movelist_paused = true
	_set_match_paused(true)
	_movelist_overlay.open_overlay()
	AudioManager.play_sfx("ui_select")

func _close_movelist(allow_return_to_pause: bool = true) -> void:
	var return_to_pause: bool = allow_return_to_pause and _movelist_opened_from_pause
	_movelist_opened_from_pause = false
	var was_open: bool = _movelist_paused or (_movelist_overlay != null and _movelist_overlay.visible)
	if _movelist_overlay != null:
		_movelist_overlay.close_overlay(not return_to_pause)
	_movelist_paused = false
	if return_to_pause:
		_open_pause_modal()
		return
	if not was_open:
		return
	var reconnect_active: bool = _reconnect_modal != null and _reconnect_modal.visible
	var pause_active: bool = _pause_root != null and is_instance_valid(_pause_root) and _pause_root.visible
	var debug_paused: bool = has_node("/root/TimeScaleManager") and bool(get_node("/root/TimeScaleManager").call("is_debug_paused"))
	if not reconnect_active and not pause_active and not debug_paused:
		_set_match_paused(false)

func get_movelist_overlay() -> TournamentMovelistOverlay:
	return _movelist_overlay

func _update_sp_display(bar: UiThemeFactory.SegmentedBar, val_lbl: Label, sp_v: float, mx: float) -> void:
	var safe_mx: float = maxf(1.0, mx)
	if bar != null:
		bar.ratio = sp_v / safe_mx
	if val_lbl != null:
		val_lbl.text = "%d/%d" % [int(floorf(sp_v)), int(roundf(safe_mx))]
		val_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN if sp_v >= 25.0 else UiThemeFactory.COL_DOSSIER)

func _update_jp_display(bar: UiThemeFactory.SegmentedBar, val_lbl: Label, ready_pill: PanelContainer, jp_v: float, mx: float) -> void:
	var safe_mx: float = maxf(1.0, mx)
	var is_ready: bool = jp_v >= safe_mx - 0.01
	if bar != null:
		bar.ratio = jp_v / safe_mx
		var target_col: Color = Color("#ffe14d") if is_ready else UiThemeFactory.COL_WARN
		if bar.fill_color != target_col:
			bar.fill_color = target_col
			bar.queue_redraw()
	if val_lbl != null:
		val_lbl.text = "%d/%d" % [int(floorf(jp_v)), int(roundf(safe_mx))]
		val_lbl.add_theme_color_override("font_color", Color("#ffe14d") if is_ready else UiThemeFactory.COL_DOSSIER)
	if ready_pill != null:
		ready_pill.visible = is_ready

func _clear_denial_feedback() -> void:
	_p_deny_timer = 0.0
	_e_deny_timer = 0.0
	if _p_deny_lbl != null:
		_p_deny_lbl.visible = false
		_p_deny_lbl.text = ""
	if _e_deny_lbl != null:
		_e_deny_lbl.visible = false
		_e_deny_lbl.text = ""

func _on_fighter_action_denied(fighter: FighterActor, is_enemy: bool, action_id: String, reason: String, detail: Dictionary) -> void:
	if fighter == null or fighter.is_ai:
		return
	AudioManager.play_sfx("ui_deny")

	var deny_lbl: Label = _e_deny_lbl if is_enemy else _p_deny_lbl
	var flash_target: Control = null
	var msg: String = ""

	if action_id == "special" and reason == "low_sp":
		var req_sp: int = int(roundf(float(detail.get("required_sp", 25.0))))
		var missing_sp: int = maxi(1, int(ceilf(float(detail.get("missing_sp", 1.0)))))
		msg = "SERVONO %d SP (-%d SP)" % [req_sp, missing_sp]
		flash_target = _e_sp_bar if is_enemy else _p_sp_bar
	elif action_id == "substitution":
		flash_target = _e_sub_lbl if is_enemy else _p_sub_lbl
		if reason == "cooldown":
			var rem: float = maxf(0.1, float(detail.get("remaining_cd", 0.1)))
			msg = "L1 IN RICARICA (%.1fs)" % rem
		else:
			msg = "L1 NON DISPONIBILE ORA"
	else:
		return

	if deny_lbl != null:
		deny_lbl.text = msg
		deny_lbl.visible = true
		deny_lbl.modulate = Color(1.0, 1.0, 1.0, 1.0)
	if is_enemy:
		_e_deny_timer = 1.35
	else:
		_p_deny_timer = 1.35

	if flash_target != null and is_inside_tree():
		var flash_col: Color = Color(1.0, 0.55, 0.62, 1.0) if GameState.reduce_flash_enabled else Color(1.6, 0.35, 0.45, 1.0)
		var flash_dur: float = 0.18 if GameState.reduce_flash_enabled else 0.28
		if is_enemy:
			if _e_deny_tween != null and _e_deny_tween.is_valid():
				_e_deny_tween.kill()
			flash_target.modulate = flash_col
			_e_deny_tween = create_tween()
			_e_deny_tween.tween_property(flash_target, "modulate", Color.WHITE, flash_dur)
		else:
			if _p_deny_tween != null and _p_deny_tween.is_valid():
				_p_deny_tween.kill()
			flash_target.modulate = flash_col
			_p_deny_tween = create_tween()
			_p_deny_tween.tween_property(flash_target, "modulate", Color.WHITE, flash_dur)

func _reconcile_status_pills(fighter: FighterActor, flow: HFlowContainer, pill_map: Dictionary) -> void:
	if flow == null or fighter == null:
		return
	# Remove expired pills
	var to_remove: Array[String] = []
	for sid_var: Variant in pill_map.keys():
		var sid: String = str(sid_var)
		if not fighter.active_statuses.has(sid):
			to_remove.append(sid)
	for sid: String in to_remove:
		var entry: Dictionary = pill_map[sid]
		var panel_node: PanelContainer = entry.get("panel") as PanelContainer
		if panel_node != null and is_instance_valid(panel_node):
			if panel_node.get_parent() == flow:
				flow.remove_child(panel_node)
			panel_node.free()
		pill_map.erase(sid)

	# Add or refresh active status pills
	for sid_var: Variant in fighter.active_statuses.keys():
		var sid: String = str(sid_var)
		var st_data: Dictionary = fighter.active_statuses[sid]
		var rem_sec: float = maxf(0.0, float(st_data.get("timer", 0.0)))
		var tenths: int = int(ceilf(rem_sec * 10.0))
		if pill_map.has(sid):
			var existing: Dictionary = pill_map[sid]
			if int(existing.get("last_tenths", -1)) != tenths:
				existing["last_tenths"] = tenths
				var lbl: Label = existing.get("label") as Label
				if lbl != null and is_instance_valid(lbl):
					lbl.text = "%s %.1fs" % [str(existing.get("base_label", sid)), float(tenths) * 0.1]
		else:
			var meta: Dictionary = CombatDatabase.STATUS_META.get(sid, {})
			var it_label: String = str(meta.get("label", sid))
			var st_col: Color = meta.get("color", UiThemeFactory.COL_WARN)
			var pill: PanelContainer = UiThemeFactory.make_status_pill("%s %.1fs" % [it_label, float(tenths) * 0.1], st_col)
			pill.name = "StatusPill_%s" % sid
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pill_lbl: Label = pill.get_child(0) as Label if pill.get_child_count() > 0 else null
			if pill_lbl != null:
				pill_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
				pill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			flow.add_child(pill)
			pill_map[sid] = {
				"panel": pill,
				"label": pill_lbl,
				"base_label": it_label,
				"last_tenths": tenths,
			}

func _tick_status_pill_timers(fighter: FighterActor, pill_map: Dictionary) -> void:
	if fighter == null or pill_map.is_empty():
		return
	for sid_var: Variant in pill_map:
		if not fighter.active_statuses.has(sid_var):
			continue
		var st_data: Dictionary = fighter.active_statuses[sid_var]
		var rem_sec: float = maxf(0.0, float(st_data.get("timer", 0.0)))
		var tenths: int = int(ceilf(rem_sec * 10.0))
		var entry: Dictionary = pill_map[sid_var]
		if int(entry["last_tenths"]) != tenths:
			entry["last_tenths"] = tenths
			var lbl: Label = entry["label"] as Label
			if lbl != null and is_instance_valid(lbl):
				lbl.text = "%s %.1fs" % [str(entry["base_label"]), float(tenths) * 0.1]

func _flash_banner(text: String, dur: float = 0.7) -> void:
	GameState.log_notification(text, "combat", "TournamentMatch")
	if _banner_lbl == null or _phase != "fight":
		return
	var eff_dur: float = GameState.get_scaled_notification_duration(dur)
	_flash_sticky = eff_dur < 0.0
	_apply_banner_layout(_flash_sticky)
	_banner_lbl.text = ("%s  [B: Chiudi]" % text) if _flash_sticky else text
	_banner_lbl.visible = true
	_flash_timer = 0.0 if _flash_sticky else eff_dur

func _update_name_labels() -> void:
	var pp := GameDatabase.get_fighter_profile(_player_fighter.fighter_id)
	var ep := GameDatabase.get_fighter_profile(_enemy_fighter.fighter_id)
	if _is_training:
		_p_info_lbl.text = "%s [%s]  •  P1" % [str(pp.get("name", "P1")), _player_fighter.get_form_label()]
		if _enemy_fighter.fighter_id == "mokujin":
			_e_info_lbl.text = "MOKUJIN INFETTO (2° STADIO)"
		else:
			_e_info_lbl.text = "DUMMY  •  %s [%s]" % [str(ep.get("name", "DUMMY")), _enemy_fighter.get_form_label()]
		if _round_pill_lbl:
			_round_pill_lbl.text = "TRAINING 04"
	else:
		var p_pips := "●".repeat(mini(_rounds_to_win, _p_rounds)) + "○".repeat(maxi(0, _rounds_to_win - _p_rounds))
		var e_pips := "●".repeat(mini(_rounds_to_win, _e_rounds)) + "○".repeat(maxi(0, _rounds_to_win - _e_rounds))
		_p_info_lbl.text = "%s [%s]  %s" % [str(pp.get("name", "P1")), _player_fighter.get_form_label(), p_pips]
		if _enemy_fighter.fighter_id == "mokujin":
			_e_info_lbl.text = "%s  MOKUJIN INFETTO (2° STADIO)" % e_pips
		else:
			_e_info_lbl.text = "%s  %s [%s]" % [e_pips, str(ep.get("name", "CPU")), _enemy_fighter.get_form_label()]
		if _round_pill_lbl:
			_round_pill_lbl.text = "ROUND %d • BO%d" % [_round_num, _best_of]

func _clear_dynamic_entities() -> void:
	for dw in _dropped_weapons:
		if is_instance_valid(dw):
			dw.queue_free()
	_dropped_weapons.clear()
	for pr in _projectiles:
		if is_instance_valid(pr.get("node")):
			(pr["node"] as Node).queue_free()
	_projectiles.clear()
	for tr in _traps:
		if is_instance_valid(tr.get("node")):
			(tr["node"] as Node).queue_free()
	_traps.clear()
	for pop in _popups:
		if is_instance_valid(pop.get("node")):
			(pop["node"] as Node).queue_free()
	_popups.clear()
	for vf in _vfx_list:
		if is_instance_valid(vf.get("node")):
			(vf["node"] as Node).queue_free()
	_vfx_list.clear()

func _start_round() -> void:
	_close_movelist(false)
	_clear_denial_feedback()
	_reset_time_scale()
	_end_camera_cut()
	_manual_yaw_offset = 0.0
	_manual_pitch_offset = 0.0
	_manual_cam_timer = 0.0
	if _arena_cam != null:
		_arena_cam.reset_for_round()
	_clear_dynamic_entities()
	_round_timer = 99.0
	_last_round_sec = -1
	_pending_ko_p1 = false
	_pending_ko_p2 = false
	_ko_slowmo_timer = 0.0
	_p_combo_hits = 0
	_p_combo_damage = 0.0
	_p_combo_display_timer = 0.0
	_p_combo_sticky = false
	_e_combo_hits = 0
	_e_combo_damage = 0.0
	_e_combo_display_timer = 0.0
	_e_combo_sticky = false
	_flash_sticky = false
	_flash_timer = 0.0
	_awaiting_manual_round_advance = false
	_apply_banner_layout(false)
	_player_fighter.match_active = false
	_enemy_fighter.match_active = false
	_player_fighter.reset_for_round(Vector3(-3.0, 0.2, 0.0))
	_enemy_fighter.reset_for_round(Vector3(3.0, 0.2, 0.0))
	if _combo_panel:
		_combo_panel.visible = false
	if _e_combo_panel:
		_e_combo_panel.visible = false
	_p_move_lbl.text = ""
	_p_chain_lbl.text = ""
	if _e_move_lbl:
		_e_move_lbl.text = ""
	if _e_chain_lbl:
		_e_chain_lbl.text = ""
	_refresh_timer_label()
	if _round_num == 1:
		_phase = "vs_intro"
		_phase_timer = 0.65
		_banner_lbl.text = "VS"
	else:
		_phase = "intro"
		_phase_timer = 1.2
		_banner_lbl.text = "ROUND %d" % _round_num
	_banner_lbl.visible = true
	GameState.log_notification("ROUND %d" % _round_num, "combat", "TournamentMatch")
	_update_name_labels()

func instant_rematch() -> void:
	_reset_time_scale()
	if _match_mode == "tournament_bracket":
		if bool(GameState.active_tournament.get("active", false)):
			var nxt: Dictionary = TournamentBracket.get_next_player_match(GameState.active_tournament)
			if not nxt.is_empty():
				GameState.pending_match = {
					"player_id": str(nxt["player_id"]),
					"form_id": str(GameState.active_tournament.get("player_form", "")),
					"opponent_id": str(nxt["opponent_id"]),
					"arena_id": str(nxt["arena_id"]),
					"mode": "tournament_bracket",
					"best_of": _best_of,
					"dummy_mode": "stand",
					"cage_enabled": GameState.owl_cave_cage_enabled,
					"p2_control_mode": "cpu",
					"ai_difficulty": str(GameState.active_tournament.get("difficulty", GameState.ai_difficulty)),
				}
				get_tree().reload_current_scene()
				return
		_return_to_hub_or_title()
		return
	_p_rounds = 0
	_e_rounds = 0
	_round_num = 1
	_p_total_dmg_dealt = 0.0
	_e_total_dmg_dealt = 0.0
	_p_max_combo = 0
	_e_max_combo = 0
	_match_elapsed = 0.0
	if _end_panel:
		_end_panel.visible = false
	_end_focus_scope.close(true)
	_start_round()

func _on_weapon_dropped(_victim: FighterActor, w_node: Node3D) -> void:
	if w_node == null or not is_instance_valid(w_node):
		return
	if w_node is RigidBody3D and w_node.has_meta("managed_by_weapon_actor"):
		return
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

func _build_patto_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PattoFilterLayer"
	layer.layer = 4
	add_child(layer)
	_patto_overlay = ColorRect.new()
	_patto_overlay.name = "PattoFilterOverlay"
	_patto_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_patto_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/library/vfx/vfx_patto_bw_red.gdshader") as Shader
	mat.set_shader_parameter("intensity", 0.92)
	_patto_overlay.material = mat
	_patto_overlay.visible = false
	layer.add_child(_patto_overlay)

func _on_substitution_triggered(actor: FighterActor) -> void:
	var sub_col := Color("#5ce1ff")
	match actor.fighter_id:
		"sonny_sawjer":
			sub_col = Color("#d8b85c") # Ombra di Paglia
		"sansqlv_awakened":
			sub_col = Color("#a2ffbd") # Sostituzione Ossea
		"manuelito":
			sub_col = Color("#b466ff") # Sostituzione d'Ombra
		"dazz":
			sub_col = Color("#ff4d8d") # Passo d'Ombra
		"aledez":
			sub_col = Color("#d066ff") # Ribaltamento d'Angolo
	_spawn_burst(actor.global_position + Vector3(0, 1.0, 0), sub_col, 14)
	_spawn_ring_vfx(actor.global_position + Vector3(0, 0.35, 0), sub_col, 2.5)
	_flash_banner("SOSTITUZIONE!", 0.45)
	if _vfx_pool != null:
		_vfx_pool.emit_particles("smoke", actor.global_position + Vector3(0, 0.6, 0), sub_col)
	AudioManager.play_sfx_3d(self, "switch", actor.global_position)
	var sub_victim := _enemy_fighter if actor == _player_fighter else _player_fighter
	if not _is_training:
		trigger_camera_cut(actor, sub_victim, "substitution", 0.28)
	if _is_training and actor == _player_fighter:
		_mark_training_move_done("m15_substitution")

func _on_guard_broken(victim: FighterActor) -> void:
	_spawn_burst(victim.global_position + Vector3(0, 1.15, 0), Color("#ffb833"), 16)
	_spawn_popup(victim.global_position + Vector3(0, 0.5, 0), "GUARD BREAK!", Color("#ffb833"))
	_add_camera_shake(0.35)
	_hitstop_timer = 0.048
	if _vfx_pool != null:
		_vfx_pool.emit_particles("sparks", victim.global_position + Vector3(0, 1.15, 0), Color("#ffb833"))
	_flash_banner("GUARD BREAK!", 0.65)
	AudioManager.play_sfx("slam")

func _on_clash_occurred(_a: FighterActor, _b: FighterActor, midpoint: Vector3) -> void:
	_spawn_burst(midpoint, Color("#5ce1ff"), 18)
	_spawn_ring_vfx(midpoint, Color("#5ce1ff"), 2.8)
	_spawn_popup(midpoint, "CLASH!", Color("#5ce1ff"))
	_add_camera_shake(0.30)
	_hitstop_timer = 0.032
	_flash_banner("CLASH!", 0.50)
	AudioManager.play_sfx("switch")

func _on_move_triggered(attacker: FighterActor, mv: Dictionary) -> void:
	var trail_col: Color = mv.get("trail", Color.WHITE)
	var kind := str(mv.get("kind", "melee"))
	var mv_name := str(mv.get("name", "")).to_upper()
	if attacker == _player_fighter:
		_p_move_lbl.text = "» " + mv_name
		_p_move_lbl.add_theme_color_override("font_color", trail_col)
		if _is_training:
			var mv_id := str(mv.get("move_id", ""))
			if mv_id.is_empty() and attacker.sim.active_move != null:
				mv_id = attacker.sim.active_move.move_id
			_mark_training_move_done(mv_id)
	elif attacker == _enemy_fighter and _p2_is_local and _e_move_lbl != null:
		_e_move_lbl.text = mv_name + " «"
		_e_move_lbl.add_theme_color_override("font_color", trail_col)
	var an := str(mv.get("anim", ""))
	if kind == "grab":
		trigger_camera_cut(attacker, attacker.opponent, "grab", 0.55)
	elif an == "super_art" or an == "overdrive_pose" or bool(mv.get("is_jankie_link", false)):
		_super_zoom_timer = 0.55
		if _arena_cam != null:
			_arena_cam.trigger_super_zoom(0.55)
		trigger_camera_cut(attacker, attacker.opponent, "jankie_link", 0.75)
		_flash_banner(mv_name + "!", 0.75)
	if attacker.fighter_id == "sonny_sawjer" and (an == "slash_h" or an == "chainsaw_rip" or an == "dash_slash" or an == "spin_slash" or an == "overdrive_pose"):
		_spawn_burst(attacker.get_weapon_tip_pos(), Color("#ff7b1c"), 10)
	if attacker.fighter_id == "sansqlv" and (an == "sans_quake_slam" or an == "ground_pound"):
		var fwd := (attacker.opponent.global_position - attacker.global_position).normalized() if attacker.opponent else Vector3.FORWARD
		VfxFactory.spawn_bone_pillars(self, _vfx_list, Vector3(attacker.global_position.x, 0.0, attacker.global_position.z), fwd, trail_col, 5)
	var mv_id_fx := str(mv.get("move_id", ""))
	if mv_id_fx.is_empty() and attacker.sim.active_move != null:
		mv_id_fx = attacker.sim.active_move.move_id
	if mv_id_fx == "m10_air_slam" or an == "overhead_slam" or an == "sans_quake_slam" or an == "ground_pound":
		spawn_ground_impact_vfx(attacker.global_position, 1.35)
	if attacker.fighter_id == "manuelito" and an == "occult_nova":
		VfxFactory.spawn_occult_seal(self, _vfx_list, Vector3(attacker.global_position.x, 0.0, attacker.global_position.z), trail_col, 2.8, _vfx_pool)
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
	_add_camera_shake(0.26)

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
	if _vfx_pool != null:
		_vfx_pool.spawn_ring(_vfx_list, pos, color, target_scale, 0.42, 4.6)
	else:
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
	var scaled: float = GameState.get_scaled_notification_duration(0.85)
	var eff_life: float = (0.85 * 3.0) if scaled < 0.0 else scaled
	var eff_vel_y: float = 1.65 * (0.85 / maxf(0.85, eff_life))
	_popups.append({"node": lbl, "life": eff_life, "max_life": eff_life, "vel_y": eff_vel_y})

func _on_status_tick(victim: FighterActor, dmg: float, status_id: String) -> void:
	var meta: Dictionary = CombatDatabase.STATUS_META.get(status_id, {})
	var col: Color = meta.get("color", Color.WHITE)
	var tick_text: String = "-%d %s" % [int(ceilf(dmg)), str(meta.get("short", status_id))]
	_spawn_popup(victim.global_position, tick_text, col)
	GameState.log_notification("%s: %s" % [victim.fighter_id.to_upper(), tick_text], "combat", "TournamentMatch")
	_spawn_burst(victim.global_position + Vector3(0, 1.1, 0), col, 5)

func _on_attack_landed(attacker: FighterActor, victim: FighterActor, dmg: float, mv: Dictionary, is_blocked: bool, is_finisher: bool, applied_status: String) -> void:
	var pos := victim.global_position + Vector3(0, 1.15, 0)
	var base_dmg := float(mv.get("dmg", 80.0))
	var is_heavy := base_dmg >= 110.0
	var is_super := bool(mv.get("is_jankie_link", false)) or base_dmg >= 200.0
	_add_camera_shake(0.46 if (is_finisher or is_super) else (0.22 if is_heavy else 0.10))
	_hitstop_timer = 0.050 if (is_finisher or is_super) else (0.040 if is_heavy else 0.032)

	if attacker == _player_fighter:
		_p_total_dmg_dealt += dmg
	elif attacker == _enemy_fighter:
		_e_total_dmg_dealt += dmg

	if is_blocked:
		_spawn_burst(pos, Color("#88c8ff"), 6)
		_spawn_popup(victim.global_position, "PARATA -%d" % int(roundf(dmg)), Color("#88c8ff"))
	else:
		var burst_col := Color("#ff182e") if GameState.gore_enabled else Color("#39ff6d")
		var burst_count := 22 if (is_finisher or is_super) else (12 if is_heavy else 6)
		_spawn_burst(pos, burst_col, burst_count)
		_spawn_popup(victim.global_position, "-%d" % int(roundf(dmg)), mv.get("trail", Color.WHITE))
		if str(mv.get("kind", "")) == "grab":
			_spawn_popup(victim.global_position + Vector3(0, 0.65, 0), "PRESA!", Color("#ffb833"))
			GameState.log_notification("PRESA! (%s -> %s)" % [attacker.fighter_id.to_upper(), victim.fighter_id.to_upper()], "combat", "TournamentMatch")
		if not applied_status.is_empty():
			var meta: Dictionary = CombatDatabase.STATUS_META.get(applied_status, {})
			var st_lbl: String = "%s!" % str(meta.get("label", applied_status))
			_spawn_popup(victim.global_position + Vector3(0, 0.35, 0), st_lbl, meta.get("color", Color.YELLOW))
			GameState.log_notification("STATO %s su %s" % [st_lbl, victim.fighter_id.to_upper()], "combat", "TournamentMatch")
		if is_heavy or is_finisher or is_super or str(mv.get("move_id", "")) == "m10_air_slam":
			spawn_ground_impact_vfx(victim.global_position, 1.45 if (is_finisher or is_super) else 1.0)
			if _vfx_pool != null:
				_vfx_pool.emit_particles("sparks", pos, Color("#ffd27a"))
				_vfx_pool.emit_particles("blood_dust" if GameState.gore_enabled else "smoke", pos, burst_col)
				_vfx_pool.spawn_decal(Vector3(victim.global_position.x, 0.05, victim.global_position.z), burst_col.darkened(0.5), 0.8, 4.0)
			AudioManager.play_sfx_3d(self, "hit", pos)

	var r_scale: float = 0.45 if is_blocked else 1.0
	var r_weak: float = (0.55 if (is_finisher or is_super) else (0.35 if is_heavy else 0.18)) * r_scale
	var r_strong: float = (0.85 if (is_finisher or is_super) else (0.55 if is_heavy else 0.25)) * r_scale
	var r_dur: float = 0.28 if (is_finisher or is_super) else (0.16 if is_heavy else 0.08)
	if attacker != null and not attacker.is_ai:
		InputManager.play_rumble_for_slot(attacker.player_slot, r_weak, r_strong, r_dur)
	if victim != null and not victim.is_ai and victim != attacker:
		InputManager.play_rumble_for_slot(victim.player_slot, r_weak, r_strong, r_dur)

	if attacker == _player_fighter and not is_blocked:
		if attacker.combo_hits <= 1:
			_p_combo_damage = dmg
		else:
			_p_combo_damage += dmg
		_p_combo_hits = attacker.combo_hits
		_p_max_combo = maxi(_p_max_combo, _p_combo_hits)
		var p_combo_dur: float = GameState.get_scaled_notification_duration(2.4)
		_p_combo_sticky = p_combo_dur < 0.0
		_p_combo_display_timer = 0.0 if _p_combo_sticky else p_combo_dur
		if _combo_panel and _combo_lbl and _combo_dmg_lbl:
			_combo_lbl.text = "%d HIT COMBO" % _p_combo_hits if _p_combo_hits >= 2 else "COLPO!"
			_combo_dmg_lbl.text = "DAMAGE: %d HP" % int(roundf(_p_combo_damage))
			_combo_panel.visible = true
			if is_inside_tree():
				if _combo_tween != null and _combo_tween.is_valid():
					_combo_tween.kill()
				_combo_panel.pivot_offset = _combo_panel.size * 0.5
				_combo_panel.scale = Vector2(1.14, 1.14)
				_combo_tween = create_tween()
				_combo_tween.tween_property(_combo_panel, "scale", Vector2.ONE, 0.14)
	elif attacker == _enemy_fighter and _p2_is_local and not is_blocked:
		if attacker.combo_hits <= 1:
			_e_combo_damage = dmg
		else:
			_e_combo_damage += dmg
		_e_combo_hits = attacker.combo_hits
		_e_max_combo = maxi(_e_max_combo, _e_combo_hits)
		var e_combo_dur: float = GameState.get_scaled_notification_duration(2.4)
		_e_combo_sticky = e_combo_dur < 0.0
		_e_combo_display_timer = 0.0 if _e_combo_sticky else e_combo_dur
		if _e_combo_panel and _e_combo_lbl and _e_combo_dmg_lbl:
			_e_combo_lbl.text = "%d HIT COMBO" % _e_combo_hits if _e_combo_hits >= 2 else "COLPO!"
			_e_combo_dmg_lbl.text = "DAMAGE: %d HP" % int(roundf(_e_combo_damage))
			_e_combo_panel.visible = true
			if is_inside_tree():
				if _e_combo_tween != null and _e_combo_tween.is_valid():
					_e_combo_tween.kill()
				_e_combo_panel.pivot_offset = _e_combo_panel.size * 0.5
				_e_combo_panel.scale = Vector2(1.14, 1.14)
				_e_combo_tween = create_tween()
				_e_combo_tween.tween_property(_e_combo_panel, "scale", Vector2.ONE, 0.14)

	if is_finisher and not _is_training:
		_banner_lbl.text = "BRUTAL! / K.O.!"
		_banner_lbl.visible = true

func _spawn_burst(pos: Vector3, color: Color, count: int) -> void:
	var eff_count := maxi(3, count / 2) if GameState.reduce_flash_enabled else count
	if _vfx_pool != null:
		_vfx_pool.emit_particles("sparks", pos, color, eff_count)
	else:
		VfxFactory.spawn_spark_burst(self, _vfx_list, pos, color, eff_count, 0.45, false, true)

func spawn_ground_impact_vfx(world_pos: Vector3, intensity: float = 1.0) -> void:
	var ground_pos := Vector3(world_pos.x, 0.08, world_pos.z)
	_spawn_ring_vfx(ground_pos, _arena_ground_fx_color, 1.8 + intensity * 1.4)
	_spawn_burst(ground_pos + Vector3(0.0, 0.12, 0.0), _arena_ground_fx_color, maxi(6, int(10.0 * intensity)))
	VfxFactory.spawn_debris_chunks(self, ground_pos + Vector3(0.0, 0.18, 0.0), _arena_ground_fx_color, clampi(int(roundf(4.0 * intensity)), 3, 8), 0.0, 3.2 + intensity, 0.35)
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("physics_props"):
			if not is_instance_valid(node) or not (node is RigidBody3D):
				continue
			var rb := node as RigidBody3D
			var d_vec := rb.global_position - ground_pos
			var dist := d_vec.length()
			if dist <= 4.5 and dist > 0.01:
				rb.sleeping = false
				var falloff := 1.0 - (dist / 4.5)
				var push := (d_vec.normalized() + Vector3(0.0, 0.45, 0.0)).normalized() * (14.0 * intensity * falloff)
				rb.apply_central_impulse(push)

func _on_fighter_ko(victim: FighterActor) -> void:
	if _is_training:
		return
	if victim == _player_fighter:
		_pending_ko_p1 = true
	else:
		_pending_ko_p2 = true

	if _phase == "ko_slowmo":
		# Double KO detected inside slow-mo window
		return
	if _phase != "fight":
		return

	if _player_fighter.hp <= 0.0:
		_pending_ko_p1 = true
	if _enemy_fighter.hp <= 0.0:
		_pending_ko_p2 = true

	_player_fighter.match_active = false
	_enemy_fighter.match_active = false
	_hitstop_timer = 0.0
	_phase = "ko_slowmo"
	_ko_slowmo_timer = 0.85
	if has_node("/root/TimeScaleManager"):
		get_node("/root/TimeScaleManager").request_scale("ko_slowmo", 0.25, TimeScaleManager.PRIORITY_KO_SLOWMO)
	else:
		Engine.time_scale = 0.25
	var focus_att := _player_fighter if victim == _enemy_fighter else _enemy_fighter
	trigger_camera_cut(focus_att, victim, "ko", 1.1)
	_banner_lbl.text = "DOUBLE K.O.!" if (_pending_ko_p1 and _pending_ko_p2) else "K.O.!"
	_banner_lbl.visible = true

func _finalize_ko_slowmo() -> void:
	if has_node("/root/TimeScaleManager"):
		get_node("/root/TimeScaleManager").release_scale("ko_slowmo")
	else:
		Engine.time_scale = 1.0
	_end_camera_cut()
	if _pending_ko_p1 and _pending_ko_p2:
		_banner_lbl.text = "DOUBLE K.O.!"
		if _p_rounds + 1 < _rounds_to_win and _e_rounds + 1 < _rounds_to_win:
			_p_rounds += 1
			_e_rounds += 1
		else:
			if _p_rounds < _rounds_to_win - 1:
				_p_rounds += 1
			if _e_rounds < _rounds_to_win - 1:
				_e_rounds += 1
	elif _pending_ko_p2:
		_p_rounds += 1
		_player_fighter.set_victory()
		_banner_lbl.text = "K.O.! — PUNTO P1"
	else:
		_e_rounds += 1
		_enemy_fighter.set_victory()
		_banner_lbl.text = "K.O.! — PUNTO %s" % ("P2" if _p2_is_local else "CPU")
	_flash_sticky = false
	_apply_banner_layout(false)
	_banner_lbl.visible = true
	GameState.log_notification(_banner_lbl.text, "combat", "TournamentMatch")
	_update_name_labels()
	_phase = "round_end"
	_phase_timer = 1.6
	_awaiting_manual_round_advance = GameState.manual_round_advance_enabled
	if _awaiting_manual_round_advance:
		_banner_lbl.text += "\n[INVIO / SPAZIO: CONTINUA]"
	GameState.set_combat_active(false)
	GameState.flush_progress_if_dirty()

func resolve_time_over() -> void:
	if _is_training or _phase != "fight":
		return
	_player_fighter.match_active = false
	_enemy_fighter.match_active = false
	if is_equal_approx(_player_fighter.hp, _enemy_fighter.hp):
		_banner_lbl.text = "TIME OVER — PAREGGIO!"
		if _p_rounds + 1 < _rounds_to_win and _e_rounds + 1 < _rounds_to_win:
			_p_rounds += 1
			_e_rounds += 1
	elif _player_fighter.hp > _enemy_fighter.hp:
		_p_rounds += 1
		_player_fighter.set_victory()
		_banner_lbl.text = "TIME OVER — PUNTO P1"
	else:
		_e_rounds += 1
		_enemy_fighter.set_victory()
		_banner_lbl.text = "TIME OVER — PUNTO %s" % ("P2" if _p2_is_local else "CPU")
	_flash_sticky = false
	_apply_banner_layout(false)
	_banner_lbl.visible = true
	GameState.log_notification(_banner_lbl.text, "combat", "TournamentMatch")
	_update_name_labels()
	_phase = "round_end"
	_phase_timer = 1.8
	_awaiting_manual_round_advance = GameState.manual_round_advance_enabled
	if _awaiting_manual_round_advance:
		_banner_lbl.text += "\n[INVIO / SPAZIO: CONTINUA]"
	GameState.set_combat_active(false)
	GameState.flush_progress_if_dirty()

func _add_camera_shake(amount: float) -> void:
	if _arena_cam != null:
		_arena_cam.add_shake(amount)
		_shake_strength = _arena_cam.get_shake_strength()
	else:
		_shake_strength = maxf(_shake_strength, amount)

func ensure_camera_active() -> void:
	if _arena_cam != null:
		_arena_cam.ensure_camera_active()

func trigger_camera_cut(attacker: FighterActor, victim: FighterActor, cut_kind: String, duration: float = 0.55) -> void:
	if _arena_cam == null:
		return
	_cut_focus_attacker = attacker
	_cut_focus_victim = victim
	_cut_kind = cut_kind
	_cut_timer = maxf(0.15, duration)
	_cam_return_blend = 0.0
	if cut_kind == "ko":
		AudioManager.duck_bgm_temporarily(-14.0, 1.4)
		AudioManager.play_announcer("ko")
	elif cut_kind == "jankie_link":
		AudioManager.duck_bgm_temporarily(-12.0, duration + 0.35)
		AudioManager.play_announcer("jankie_link")
		if attacker != null and attacker.fighter_id == "manuelito" and _patto_overlay != null:
			_patto_overlay.visible = true
			(_patto_overlay.material as ShaderMaterial).set_shader_parameter("intensity", 0.92)
	_arena_cam.trigger_camera_cut(attacker, victim, cut_kind, duration)

func _end_camera_cut() -> void:
	_cut_timer = 0.0
	_cut_kind = ""
	if _patto_overlay != null:
		_patto_overlay.visible = false
	_cut_focus_attacker = null
	_cut_focus_victim = null
	if _arena_cam != null:
		_arena_cam.end_camera_cut()
		_cam_return_blend = _arena_cam.get_return_blend()

func _update_cut_camera() -> void:
	if _arena_cam != null:
		_arena_cam.update_cut_camera()

func _update_tournament_camera(delta: float) -> void:
	if _arena_cam == null:
		return
	var mode: int = GameState.tournament_cam_mode % CAM_MODE_NAMES.size()
	var cam_rot: float = Input.get_axis("cam_right", "cam_left")
	if absf(cam_rot) <= InputManager.STICK_DEADZONE:
		cam_rot = 0.0
	_arena_cam.update_camera(delta, mode, cam_rot)
	_shake_strength = _arena_cam.get_shake_strength()
	_cam_return_blend = _arena_cam.get_return_blend()

func _process(delta: float) -> void:
	if _match_paused_by_ui:
		return
	_update_pause_hold(delta)

	var p_low_guard := _p_guard_ratio < 0.25 or (_player_fighter != null and is_instance_valid(_player_fighter) and _player_fighter.sim.state == FighterSimulation.State.GUARD_BROKEN)
	var e_low_guard := _e_guard_ratio < 0.25 or (_enemy_fighter != null and is_instance_valid(_enemy_fighter) and _enemy_fighter.sim.state == FighterSimulation.State.GUARD_BROKEN)
	if p_low_guard or e_low_guard:
		_guard_pulse_time += delta
		if p_low_guard:
			_update_guard_bar(_p_guard_bar, _p_guard_ratio, _player_fighter != null and is_instance_valid(_player_fighter) and _player_fighter.sim.state == FighterSimulation.State.GUARD_BROKEN)
		if e_low_guard:
			_update_guard_bar(_e_guard_bar, _e_guard_ratio, _enemy_fighter != null and is_instance_valid(_enemy_fighter) and _enemy_fighter.sim.state == FighterSimulation.State.GUARD_BROKEN)
	elif _guard_pulse_time != 0.0:
		_guard_pulse_time = 0.0
	if _hitstop_timer > 0.0:
		_hitstop_timer -= delta
		return

	if _super_zoom_timer > 0.0:
		_super_zoom_timer -= delta

	if _p_deny_timer > 0.0:
		_p_deny_timer -= delta
		if _p_deny_timer <= 0.0 and _p_deny_lbl != null:
			_p_deny_lbl.visible = false
			_p_deny_lbl.text = ""

	if _e_deny_timer > 0.0:
		_e_deny_timer -= delta
		if _e_deny_timer <= 0.0 and _e_deny_lbl != null:
			_e_deny_lbl.visible = false
			_e_deny_lbl.text = ""

	_tick_status_pill_timers(_player_fighter, _p_status_pills)
	_tick_status_pill_timers(_enemy_fighter, _e_status_pills)

	if not _p_combo_sticky and _p_combo_display_timer > 0.0:
		_p_combo_display_timer -= delta
		if _p_combo_display_timer <= 0.0 and _combo_panel:
			_combo_panel.visible = false
			_p_combo_damage = 0.0
			_p_combo_hits = 0

	if not _e_combo_sticky and _e_combo_display_timer > 0.0:
		_e_combo_display_timer -= delta
		if _e_combo_display_timer <= 0.0 and _e_combo_panel:
			_e_combo_panel.visible = false
			_e_combo_damage = 0.0
			_e_combo_hits = 0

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
			var pop_max: float = maxf(0.05, float(pop.get("max_life", 0.85)))
			lbl.modulate.a = clampf(float(pop["life"]) / pop_max, 0.0, 1.0)
		if float(pop["life"]) <= 0.0:
			if is_instance_valid(lbl):
				lbl.queue_free()
			_popups.remove_at(i)

	for i in range(_vfx_list.size() - 1, -1, -1):
		var p: Dictionary = _vfx_list[i]
		var kind := str(p.get("kind", "spark"))
		var n: Node = p["node"]
		var is_pooled := bool(p.get("pooled", false))
		if is_pooled and (not is_instance_valid(n) or int(n.get_meta("pool_gen", -1)) != int(p.get("pool_gen", -2))):
			var stale_last := _vfx_list.size() - 1
			if i != stale_last:
				_vfx_list[i] = _vfx_list[stale_last]
			_vfx_list.pop_back()
			continue
		var expired := false
		if kind == "spark":
			p["life"] = float(p["life"]) - delta
			var vel: Vector3 = p["vel"]
			vel.y -= 16.0 * delta
			p["vel"] = vel
			if is_instance_valid(n):
				(n as Node3D).position += vel * delta
			expired = float(p["life"]) <= 0.0
		elif kind == "flash":
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n) and n is OmniLight3D:
				var base_e := float(p.get("base_energy", 1.8 if GameState.reduce_flash_enabled else 7.5))
				(n as OmniLight3D).light_energy = lerpf(base_e, 0.0, prog)
			expired = prog >= 1.0
		elif kind == "pillar":
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var sy := sin(prog * PI) * float(p.get("target", 1.35))
				(n as Node3D).scale = Vector3(1.0, maxf(0.08, sy), 1.0)
			expired = prog >= 1.0
		elif kind == "beam":
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var thin := lerpf(1.0, 0.08, prog)
				var br := float(p.get("base_r", 0.14)) * thin
				(n as Node3D).scale = Vector3(br, float(p.get("base_len", 1.0)), br)
			expired = prog >= 1.0
		else:
			p["t"] = float(p["t"]) + delta
			var prog := clampf(float(p["t"]) / float(p["dur"]), 0.0, 1.0)
			if is_instance_valid(n):
				var s := lerpf(0.35, float(p["target"]), prog)
				(n as Node3D).scale = Vector3(s, s if kind == "ring" else 0.25, s)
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

	_update_tournament_camera(delta)

	if _is_training and _training_telemetry != null and is_instance_valid(_training_telemetry):
		_update_drill_frame_data_ui()

	match _phase:
		"vs_intro":
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				var excess := -_phase_timer
				_phase = "intro"
				_phase_timer = maxf(0.0, 0.95 - excess)
				_banner_lbl.text = "ROUND %d" % _round_num
				_banner_lbl.visible = true
				if _phase_timer <= 0.0:
					_banner_lbl.visible = false
					_phase = "fight"
					GameState.set_combat_active(true)
					_player_fighter.match_active = true
					_enemy_fighter.match_active = true
		"intro":
			_phase_timer -= delta
			if _phase_timer <= 0.45 and not _banner_lbl.text.ends_with("FIGHT!"):
				_banner_lbl.text = "ROUND %d — FIGHT!" % _round_num
				AudioManager.play_sfx("relay_on")
			if _phase_timer <= 0.0:
				_banner_lbl.visible = false
				_phase = "fight"
				GameState.set_combat_active(true)
				_player_fighter.match_active = true
				_enemy_fighter.match_active = true
		"fight":
			if not _flash_sticky and _flash_timer > 0.0:
				_flash_timer -= delta
				if _flash_timer <= 0.0 and _banner_lbl.visible:
					_banner_lbl.visible = false
			if not _is_training:
				_match_elapsed += delta
				if _is_match_timer_disabled():
					if _timer_lbl != null and _timer_lbl.text != "∞":
						_timer_lbl.text = "∞"
				else:
					_round_timer = maxf(0.0, _round_timer - delta)
					var sec := int(ceilf(_round_timer))
					if sec != _last_round_sec:
						_last_round_sec = sec
						_timer_lbl.text = str(sec)
					if _round_timer <= 0.0:
						resolve_time_over()
		"ko_slowmo":
			var unscaled_delta := delta / maxf(0.05, Engine.time_scale)
			_ko_slowmo_timer -= unscaled_delta
			if _ko_slowmo_timer <= 0.0:
				_finalize_ko_slowmo()
		"round_end":
			if GameState.manual_round_advance_enabled:
				_awaiting_manual_round_advance = true
				if _banner_lbl != null and not _banner_lbl.text.contains("CONTINUA"):
					_banner_lbl.text += "\n[INVIO / SPAZIO: CONTINUA]"
			else:
				_phase_timer -= delta
				if _phase_timer <= 0.0:
					if _p_rounds >= _rounds_to_win or _e_rounds >= _rounds_to_win:
						_finish_match()
					else:
						_round_num += 1
						_start_round()

func _finish_match() -> void:
	_cancel_pause_hold()
	if _pause_overlay != null and is_instance_valid(_pause_overlay):
		_pause_overlay.close_immediate(true)
	_close_movelist(false)
	_reset_time_scale()
	_end_camera_cut()
	_phase = "match_end"
	_banner_lbl.visible = false
	_close_pause_modal(false)
	_end_panel.visible = true
	_end_focus_scope.open(_end_panel, _rematch_btn, _rematch_btn)
	if _rematch_btn != null and is_instance_valid(_rematch_btn):
		_rematch_btn.call_deferred("grab_focus")
	var p2_tag := "P2" if _p2_is_local else "CPU"
	var p1_won := _p_rounds >= _rounds_to_win
	if has_node("/root/EventBus"):
		var win_id: String = _player_fighter.fighter_id if p1_won else _enemy_fighter.fighter_id
		var lose_id: String = _enemy_fighter.fighter_id if p1_won else _player_fighter.fighter_id
		get_node("/root/EventBus").emit_match_finished(win_id, lose_id, _match_mode, p1_won, _p_rounds, _e_rounds)
	var extra_note := ""
	var recorded_bracket_win: bool = false
	if _match_mode == "tournament_bracket" and bool(GameState.active_tournament.get("active", false)):
		GameState.active_tournament = TournamentBracket.report_player_result(GameState.active_tournament, p1_won)
		if bool(GameState.active_tournament.get("completed", false)):
			var champ: String = str(GameState.active_tournament.get("champion", ""))
			extra_note = "\nCampione Torneo: %s" % champ.to_upper()
			if champ == _player_fighter.fighter_id:
				GameState.record_tournament_bracket_win(int(GameState.active_tournament.get("size", 4)), _player_fighter.fighter_id)
				recorded_bracket_win = true
			if _rematch_btn:
				_rematch_btn.text = "↩  NUOVO TABELLONE"
		else:
			var nxt: Dictionary = TournamentBracket.get_next_player_match(GameState.active_tournament)
			extra_note = "\nProssimo turno: %s vs %s" % [str(nxt.get("round_label", "")), str(nxt.get("opponent_id", "")).to_upper()]
			if _rematch_btn:
				_rematch_btn.text = "▶  PROSSIMO TURNO"
	elif _rematch_btn:
		_rematch_btn.text = "↺  RIVINCITA ISTANTANEA"

	if p1_won:
		_end_title.text = "VITTORIA! — CAMPIONE"
		_end_title.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
		if not recorded_bracket_win:
			GameState.record_tournament_win(_player_fighter.fighter_id)
	else:
		_end_title.text = ("VITTORIA P2!" if _p2_is_local else "SCONFITTA — RITENTA")
		_end_title.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	if _end_summary_lbl:
		var combo_line := ("Max Combo P1: %d HIT  |  Max Combo P2: %d HIT  •  Durata: %ds" % [_p_max_combo, _e_max_combo, int(roundf(_match_elapsed))]) if _p2_is_local else ("Max Combo P1: %d HIT  •  Durata: %ds" % [_p_max_combo, int(roundf(_match_elapsed))])
		_end_summary_lbl.text = "Formato: Best of %d  •  Punteggio: %d - %d\n%s\nDanni Inflitti — P1: %d HP  |  %s: %d HP%s" % [
			_best_of, _p_rounds, _e_rounds, combo_line,
			int(roundf(_p_total_dmg_dealt)), p2_tag, int(roundf(_e_total_dmg_dealt)), extra_note
		]

func _input(event: InputEvent) -> void:
	if _player_fighter != null and _player_fighter.control_scheme == "p1_default" and not _p2_is_local:
		if event is InputEventJoypadButton:
			var jb: InputEventJoypadButton = event as InputEventJoypadButton
			if jb.pressed:
				_p1_using_gamepad = true
				_slot_bound_device[1] = jb.device
				if has_node("/root/InputManager"):
					get_node("/root/InputManager").call("assign_player_device", 1, jb.device)
		elif event is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
			if absf(jm.axis_value) >= InputManager.stick_deadzone:
				_p1_using_gamepad = true
				_slot_bound_device[1] = jm.device
				if has_node("/root/InputManager"):
					get_node("/root/InputManager").call("assign_player_device", 1, jm.device)
		elif event is InputEventKey:
			var ke: InputEventKey = event as InputEventKey
			if ke.pressed and not ke.echo:
				_p1_using_gamepad = false
		elif event is InputEventMouseButton:
			if (event as InputEventMouseButton).pressed:
				_p1_using_gamepad = false
	if _vs_splash_rect != null and is_instance_valid(_vs_splash_rect):
		var dismiss_vs: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")
		if not dismiss_vs and event is InputEventKey:
			var vs_ke := event as InputEventKey
			if vs_ke.pressed and not vs_ke.echo and (vs_ke.physical_keycode == KEY_ENTER or vs_ke.physical_keycode == KEY_SPACE or vs_ke.physical_keycode == KEY_B):
				dismiss_vs = true
		if dismiss_vs:
			_dismiss_vs_splash()
	if _log_overlay != null and _log_overlay.visible:
		if _log_overlay.handle_overlay_input(event):
			get_viewport().set_input_as_handled()
			return
	if _end_panel != null and _end_panel.visible:
		if _end_focus_scope.handle_input(event):
			return
	if _is_training and not _movelist_paused and (_reconnect_modal == null or not _reconnect_modal.visible):
		if _handle_training_shortcut_event(event):
			get_viewport().set_input_as_handled()
			return

func _resolve_quick_reset_direction() -> String:
	var dir_x: float = 0.0
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		dir_x = Input.get_axis("move_left", "move_right")
	if absf(dir_x) < 0.35:
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			dir_x = -1.0
		elif Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			dir_x = 1.0
	if dir_x <= -0.35:
		return "left_corner"
	if dir_x >= 0.35:
		return "right_corner"
	return "center"

func _handle_training_shortcut_event(event: InputEvent) -> bool:
	if event.is_echo():
		return false
	# Chord gamepad L3 + R3 -> Playback immediato
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed:
			var l3_held: bool = Input.is_joy_button_pressed(jb.device, JOY_BUTTON_LEFT_STICK)
			var r3_held: bool = Input.is_joy_button_pressed(jb.device, JOY_BUTTON_RIGHT_STICK)
			if (jb.button_index == JOY_BUTTON_RIGHT_STICK and l3_held) or (jb.button_index == JOY_BUTTON_LEFT_STICK and r3_held):
				toggle_dummy_playback()
				return true
	if InputMap.has_action("training_dummy_playback") and event.is_action_pressed("training_dummy_playback"):
		toggle_dummy_playback()
		return true
	if InputMap.has_action("training_dummy_record") and event.is_action_pressed("training_dummy_record"):
		toggle_dummy_recording()
		return true
	if InputMap.has_action("training_quick_reset") and event.is_action_pressed("training_quick_reset"):
		var dir_preset: String = _resolve_quick_reset_direction()
		reset_training_state(dir_preset)
		return true
	if InputMap.has_action("training_toggle_panel") and event.is_action_pressed("training_toggle_panel"):
		if _training_panel != null and is_instance_valid(_training_panel):
			_training_panel.visible = not _training_panel.visible
		return true
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_BACKSPACE:
				reset_training_state(_resolve_quick_reset_direction())
				return true
			if ke.physical_keycode == KEY_F1 and _training_panel != null:
				_training_panel.visible = not _training_panel.visible
				return true
			if ke.physical_keycode == KEY_F2:
				toggle_dummy_recording()
				return true
			if ke.physical_keycode == KEY_F3:
				toggle_dummy_playback()
				return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if _log_overlay != null and _log_overlay.visible:
		if _log_overlay.handle_overlay_input(event):
			get_viewport().set_input_as_handled()
		return
	if _phase == "round_end" and GameState.manual_round_advance_enabled:
		var confirm_round: bool = event.is_action_pressed("ui_accept") or event.is_action_pressed("interact")
		if not confirm_round and event is InputEventKey:
			var r_ke := event as InputEventKey
			if r_ke.pressed and not r_ke.echo and (r_ke.physical_keycode == KEY_ENTER or r_ke.physical_keycode == KEY_SPACE):
				confirm_round = true
		if confirm_round:
			advance_round_manually()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_N and (_end_panel == null or not _end_panel.visible):
				toggle_notification_log()
				get_viewport().set_input_as_handled()
				return
			elif ke.physical_keycode == KEY_B and (_flash_sticky or _p_combo_sticky or _e_combo_sticky):
				dismiss_sticky_banners()
				get_viewport().set_input_as_handled()
				return
	if _is_training and _handle_training_shortcut_event(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cam_orbit_hold"):
		_cam_orbit_held = true
		if _arena_cam != null:
			_arena_cam.set_orbit_held(true)
	elif event.is_action_released("cam_orbit_hold"):
		_cam_orbit_held = false
		if _arena_cam != null:
			_arena_cam.set_orbit_held(false)
	elif event is InputEventMouseMotion and _cam_orbit_held:
		var mm := event as InputEventMouseMotion
		if _arena_cam != null:
			_arena_cam.add_manual_orbit(-mm.relative.x * 0.0052, mm.relative.y * 0.0038, 2.2)
	elif event.is_action_pressed("ui_cancel") and _movelist_overlay != null and _movelist_overlay.visible:
		_close_movelist()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		if event.is_echo() or _phase == "match_end" or (_end_panel != null and _end_panel.visible) or (_reconnect_modal != null and _reconnect_modal.visible):
			return
		get_viewport().set_input_as_handled()
		_open_pause_modal()
	elif event.is_action_released("pause"):
		_cancel_pause_hold()
	elif event.is_action_pressed("movelist"):
		if event.is_echo() or _phase == "match_end" or (_end_panel != null and _end_panel.visible) or (_reconnect_modal != null and _reconnect_modal.visible):
			return
		_cancel_pause_hold()
		if _movelist_overlay != null:
			if _movelist_overlay.visible:
				_close_movelist()
			else:
				var req_slot: int = 1
				if _p2_is_local and event is InputEventJoypadButton and _enemy_fighter != null and _enemy_fighter.input_channel != null:
					var jb := event as InputEventJoypadButton
					if _enemy_fighter.input_channel.profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT and jb.device == _enemy_fighter.input_channel.joy_device_id:
						req_slot = 2
				_open_movelist(req_slot, false)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_auto_cam"):
		GameState.tournament_cam_mode = (GameState.tournament_cam_mode + 1) % CAM_MODE_NAMES.size()
		_cam_mode_lbl.text = InputPromptManager.format_tokens("{AUTO_CAM} %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode])
		_flash_banner("CAMERA: %s" % CAM_MODE_NAMES[GameState.tournament_cam_mode], 0.8)

func _build_pause_context() -> Dictionary:
	return {
		"match_mode": _match_mode,
		"is_training": _is_training,
		"p2_is_local": _p2_is_local,
		"p1_fighter": _player_fighter,
		"p2_fighter": _enemy_fighter,
		"round_num": _round_num,
		"best_of": _best_of,
		"p1_rounds": _p_rounds,
		"p2_rounds": _e_rounds,
		"arena_name": _arena_name_cached,
	}

func _open_pause_overlay(initial_tab: int) -> void:
	if _pause_overlay == null or not is_instance_valid(_pause_overlay):
		return
	if _movelist_overlay != null and _movelist_overlay.visible:
		_movelist_overlay.close_overlay(false)
	_movelist_paused = false
	if _movelist_panel:
		_movelist_panel.visible = false
	_pause_overlay.open_overlay(initial_tab, _build_pause_context())

func _update_pause_hold(delta: float) -> void:
	if not _pause_hold_active:
		return
	if not _p2_is_local or _phase == "match_end" or not Input.is_action_pressed("pause"):
		_cancel_pause_hold()
		return
	var unscaled_dt: float = delta / maxf(0.05, Engine.time_scale)
	_pause_hold_elapsed += unscaled_dt
	var progress: float = clampf(_pause_hold_elapsed / PAUSE_HOLD_DURATION, 0.0, 1.0)
	if _pause_hold_bar:
		_pause_hold_bar.ratio = progress
	if _pause_hold_lbl:
		_pause_hold_lbl.text = "2P LOCALE · TIENI PREMUTO PAUSA (%.1fs)" % maxf(0.0, PAUSE_HOLD_DURATION - _pause_hold_elapsed)
	if _pause_hold_elapsed >= PAUSE_HOLD_DURATION:
		_cancel_pause_hold()
		_open_pause_overlay(MatchPauseOverlay.TAB_RESUME)

func _cancel_pause_hold() -> void:
	_pause_hold_active = false
	_pause_hold_elapsed = 0.0
	if _pause_hold_bar:
		_pause_hold_bar.ratio = 0.0
	if _pause_hold_panel:
		_pause_hold_panel.visible = false

func _on_pause_restart_requested() -> void:
	_cancel_pause_hold()
	if _is_training:
		_reset_time_scale()
		reset_training_state()
	else:
		instant_rematch()

func _on_pause_exit_requested() -> void:
	_cancel_pause_hold()
	_end_focus_scope.close(false)
	_close_movelist(false)
	_reset_time_scale()
	_return_to_hub_or_title()

func _return_to_hub_with_overlay(overlay_id: String) -> void:
	_cancel_pause_hold()
	if _pause_overlay != null and is_instance_valid(_pause_overlay):
		_pause_overlay.close_immediate(false)
	_end_focus_scope.close(false)
	_close_movelist(false)
	_reset_time_scale()
	GameState.set_combat_active(false)
	GameState.flush_progress_if_dirty()
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("return_to_hub", "tournament_arch", overlay_id)
	else:
		get_tree().change_scene_to_file(TITLE_SCENE_PATH)

func _return_to_hub_or_title() -> void:
	_close_movelist(false)
	GameState.set_combat_active(false)
	GameState.flush_progress_if_dirty()
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("return_to_hub")
	else:
		get_tree().change_scene_to_file(TITLE_SCENE_PATH)

func debug_refill_resources() -> void:
	for f: FighterActor in [_player_fighter, _enemy_fighter]:
		if f == null or not is_instance_valid(f):
			continue
		f.sim.hp = f.sim.max_hp
		f.hp = f.sim.hp
		f.hp_changed.emit(f.sim.hp, f.sim.max_hp)
		f.add_sp(f.sim.max_sp)
		f.add_jp(f.sim.max_jp)
		f.sim.sub_cd = 0.0
		f.sub_cd_changed.emit(1.0)

func debug_force_guard_break(target_p2: bool = true) -> void:
	var tgt: FighterActor = _enemy_fighter if target_p2 else _player_fighter
	if tgt != null and is_instance_valid(tgt):
		tgt.force_guard_break()

func debug_toggle_ai() -> void:
	if _enemy_fighter == null or not is_instance_valid(_enemy_fighter):
		return
	_enemy_fighter.is_ai = not _enemy_fighter.is_ai
	if _enemy_fighter.training_mode and _enemy_fighter.is_ai:
		var next_mode: String = "stand" if _enemy_fighter.training_dummy_mode == "cpu" else "cpu"
		_enemy_fighter.set_training_dummy_mode(next_mode)
	_flash_banner("CPU: %s" % ("ON" if _enemy_fighter.is_ai else "OFF"), 0.7)

func debug_reset_round() -> void:
	if _is_training:
		reset_training_state()
	else:
		_start_round()

func debug_get_fighters() -> Dictionary:
	return {
		"p1": _player_fighter,
		"p2": _enemy_fighter,
		"bounds_radius": _bounds_radius,
	}

func _init_slot_device_bindings(p1_scheme: String, p2_scheme: String) -> void:
	_slot_disconnected[1] = false
	_slot_disconnected[2] = false
	_slot_bound_device[1] = -1
	_slot_bound_device[2] = -1
	_p1_using_gamepad = false
	var im: Node = get_node_or_null("/root/InputManager")
	if im != null:
		im.call("clear_all_player_devices")

	if p1_scheme.begins_with("pad_"):
		var dev1: int = -1
		if _player_fighter != null and _player_fighter.input_channel != null:
			dev1 = _player_fighter.input_channel.joy_device_id
		if dev1 < 0:
			var slot_str1: String = p1_scheme.substr(4)
			var slot_idx1: int = int(slot_str1) if slot_str1.is_valid_int() else 0
			dev1 = int(im.call("get_joypad_device_for_slot", slot_idx1)) if im != null else -1
		_slot_bound_device[1] = dev1
		_p1_using_gamepad = true
		if im != null and dev1 >= 0:
			im.call("assign_player_device", 1, dev1)
	elif p1_scheme == "p1_default" and not _p2_is_local and im != null:
		var last_id: int = int(im.get("last_joy_id"))
		var cur_dev: String = str(im.get("current_device"))
		if last_id >= 0 and bool(im.call("is_joypad_connected", last_id)):
			_slot_bound_device[1] = last_id
			_p1_using_gamepad = (cur_dev != InputManager.DEVICE_KBM)
			im.call("assign_player_device", 1, last_id)

	if _p2_is_local and p2_scheme.begins_with("pad_"):
		var dev2: int = -1
		if _enemy_fighter != null and _enemy_fighter.input_channel != null:
			dev2 = _enemy_fighter.input_channel.joy_device_id
		if dev2 < 0:
			var slot_str2: String = p2_scheme.substr(4)
			var slot_idx2: int = int(slot_str2) if slot_str2.is_valid_int() else 1
			dev2 = int(im.call("get_joypad_device_for_slot", slot_idx2)) if im != null else -1
		_slot_bound_device[2] = dev2
		if im != null and dev2 >= 0:
			im.call("assign_player_device", 2, dev2)

func _build_reconnect_overlay() -> void:
	_reconnect_layer = CanvasLayer.new()
	_reconnect_layer.name = "GamepadReconnectLayer"
	_reconnect_layer.layer = 20
	_reconnect_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	add_child(_reconnect_layer)

	_reconnect_modal = GamepadReconnectModal.new()
	_reconnect_modal.pad_assigned.connect(_on_reconnect_pad_assigned)
	_reconnect_modal.keyboard_fallback_requested.connect(_on_reconnect_keyboard_fallback)
	_reconnect_modal.resume_requested.connect(_on_reconnect_resume_requested)
	_reconnect_modal.return_to_hub_requested.connect(_on_reconnect_return_to_hub)
	_reconnect_layer.add_child(_reconnect_modal)

func _is_hotplug_pause_phase() -> bool:
	return _is_training or _phase == "intro" or _phase == "fight" or _phase == "ko_slowmo"

func _build_slot_modal_info(slot: int) -> Dictionary:
	var fighter: FighterActor = _player_fighter if slot == 1 else _enemy_fighter
	if slot == 2 and not _p2_is_local:
		return {
			"active": true,
			"is_cpu": true,
			"connected": true,
			"mode": "cpu",
			"device_id": -1,
			"label": "CONTROLLATO DA CPU",
		}
	var is_disc: bool = bool(_slot_disconnected.get(slot, false))
	var dev_id: int = int(_slot_bound_device.get(slot, -1))
	var scheme: String = fighter.control_scheme if fighter != null else "p1_default"
	var im: Node = get_node_or_null("/root/InputManager")
	if is_disc:
		return {
			"active": true,
			"is_cpu": false,
			"connected": false,
			"mode": "pad",
			"device_id": -1,
			"label": "DISCONNESSO",
		}
	if dev_id >= 0 and (scheme.begins_with("pad_") or (slot == 1 and _p1_using_gamepad)):
		var pad_label: String = str(im.call("get_joypad_display_name", dev_id)) if im != null else ("GAMEPAD #%d" % (dev_id + 1))
		return {
			"active": true,
			"is_cpu": false,
			"connected": true,
			"mode": "pad",
			"device_id": dev_id,
			"label": pad_label,
		}
	var kb_label: String = "TASTIERA / MOUSE"
	if scheme == "kb_shared_p1":
		kb_label = "TASTIERA (P1)"
	elif scheme == "kb_shared_p2":
		kb_label = "TASTIERA (P2)"
	return {
		"active": true,
		"is_cpu": false,
		"connected": true,
		"mode": "kbm",
		"device_id": -1,
		"label": kb_label,
	}

func _on_gamepad_disconnected(device_id: int, player_slot: int) -> void:
	if not _is_hotplug_pause_phase():
		return
	var p1_affected: bool = false
	if _player_fighter != null:
		if _player_fighter.control_scheme.begins_with("pad_"):
			p1_affected = (int(_slot_bound_device.get(1, -1)) == device_id or player_slot == 1)
		elif _player_fighter.control_scheme == "p1_default" and not _p2_is_local:
			p1_affected = (player_slot == 1 or (_p1_using_gamepad and int(_slot_bound_device.get(1, -1)) == device_id))

	var p2_affected: bool = false
	if _p2_is_local and _enemy_fighter != null and _enemy_fighter.control_scheme.begins_with("pad_"):
		p2_affected = (int(_slot_bound_device.get(2, -1)) == device_id or player_slot == 2)

	if not p1_affected and not p2_affected:
		return

	if p1_affected:
		_slot_disconnected[1] = true
		_slot_bound_device[1] = -1
	if p2_affected:
		_slot_disconnected[2] = true
		_slot_bound_device[2] = -1

	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = true
	if has_node("/root/TimeScaleManager"):
		get_node("/root/TimeScaleManager").call("sync_pause_state")
	if _reconnect_modal != null:
		if _reconnect_modal.visible:
			_reconnect_modal.update_slots(_build_slot_modal_info(1), _build_slot_modal_info(2))
		else:
			_reconnect_modal.open_modal(_build_slot_modal_info(1), _build_slot_modal_info(2))

func _on_gamepad_reconnected(_device_id: int, _player_slot: int) -> void:
	if _reconnect_modal != null and _reconnect_modal.visible:
		_reconnect_modal.update_slots(_build_slot_modal_info(1), _build_slot_modal_info(2))

func _on_reconnect_pad_assigned(player_slot: int, device_id: int) -> void:
	var im: Node = get_node_or_null("/root/InputManager")
	if im != null:
		im.call("assign_player_device", player_slot, device_id)
	_slot_disconnected[player_slot] = false
	_slot_bound_device[player_slot] = device_id
	if player_slot == 1 and _player_fighter != null:
		_p1_using_gamepad = true
		if _p2_is_local:
			_player_fighter.configure_control(1, "pad_%d" % device_id)
		else:
			_player_fighter.configure_control(1, "p1_default")
	elif player_slot == 2 and _p2_is_local and _enemy_fighter != null:
		_enemy_fighter.configure_control(2, "pad_%d" % device_id)
	if im != null:
		var dev_type: String = str(im.call("get_joypad_type", device_id))
		im.call("set_device", dev_type)
	_refresh_controls_and_movelist()
	if _reconnect_modal != null:
		_reconnect_modal.update_slots(_build_slot_modal_info(1), _build_slot_modal_info(2))

func _on_reconnect_keyboard_fallback(player_slot: int) -> void:
	var im: Node = get_node_or_null("/root/InputManager")
	_slot_disconnected[player_slot] = false
	_slot_bound_device[player_slot] = -1
	if im != null:
		im.call("clear_player_device", player_slot)
	if player_slot == 1 and _player_fighter != null:
		_p1_using_gamepad = false
		if _p2_is_local and _enemy_fighter != null and _enemy_fighter.control_scheme == "kb_shared_p2":
			_player_fighter.configure_control(1, "kb_shared_p1")
		else:
			_player_fighter.configure_control(1, "p1_default")
		if im != null:
			im.call("set_device", InputManager.DEVICE_KBM)
	elif player_slot == 2 and _p2_is_local and _enemy_fighter != null:
		if _player_fighter != null and _player_fighter.control_scheme == "p1_default":
			_player_fighter.configure_control(1, "kb_shared_p1")
		_enemy_fighter.configure_control(2, "kb_shared_p2")
		if im != null and not _p1_using_gamepad:
			im.call("set_device", InputManager.DEVICE_KBM)
	_refresh_controls_and_movelist()
	if _reconnect_modal != null:
		_reconnect_modal.update_slots(_build_slot_modal_info(1), _build_slot_modal_info(2))

func _on_reconnect_resume_requested() -> void:
	if _reconnect_modal != null:
		_reconnect_modal.close_modal()
	var pause_overlay_open: bool = _pause_overlay != null and is_instance_valid(_pause_overlay) and _pause_overlay.is_overlay_open()
	var debug_paused: bool = has_node("/root/TimeScaleManager") and bool(get_node("/root/TimeScaleManager").call("is_debug_paused"))
	if not _is_pause_or_movelist_open() and not pause_overlay_open and not debug_paused:
		_set_match_paused(false)

func _on_reconnect_return_to_hub() -> void:
	if _reconnect_modal != null:
		_reconnect_modal.close_modal()
	_close_pause_modal(false)
	_reset_time_scale()
	_return_to_hub_or_title()

func get_reconnect_modal() -> GamepadReconnectModal:
	return _reconnect_modal

func get_pause_layer() -> CanvasLayer:
	return _pause_layer

func _build_pause_overlay() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "MatchPauseLayer"
	_pause_layer.layer = 15
	_pause_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_pause_layer.visible = false
	add_child(_pause_layer)

	_pause_root = _PauseInputBridge.new(self)
	_pause_root.theme = UiThemeFactory.create_terminal_theme()
	_pause_layer.add_child(_pause_root)

	var dim := ColorRect.new()
	dim.name = "PauseDimScrim"
	dim.color = Color(0.01, 0.02, 0.04, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_root.add_child(center)

	_pause_panel = PanelContainer.new()
	_pause_panel.name = "MatchPausePanel"
	_pause_panel.custom_minimum_size = Vector2(460, 0)
	_pause_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 1))
	center.add_child(_pause_panel)
	UiThemeFactory.add_corner_brackets(_pause_panel, UiThemeFactory.COL_ACCENT, 18.0, 1.4)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	_pause_panel.add_child(main_vb)

	# Header row: IMPOSTAZIONI tag + PAUSA: TERMINALE SLUG + CHIUDI
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	main_vb.add_child(hdr)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 4)
	hdr.add_child(title_vb)

	var tag_panel := UiThemeFactory.make_dossier_tag("IMPOSTAZIONI", UiThemeFactory.COL_ACCENT)
	tag_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var tag_lbl: Label = tag_panel.get_child(0) as Label
	if tag_lbl != null:
		tag_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	title_vb.add_child(tag_panel)

	var title_lbl := Label.new()
	title_lbl.name = "PauseTitleLabel"
	title_lbl.text = "PAUSA: TERMINALE SLUG"
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_heading(title_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	title_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	title_vb.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.name = "PauseCloseButton"
	close_btn.text = "CHIUDI"
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiThemeFactory.apply_label(close_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	close_btn.pressed.connect(func(): _close_pause_modal(true))
	hdr.add_child(close_btn)

	var top_sep := HSeparator.new()
	main_vb.add_child(top_sep)

	# Inline settings toggles (matching GameHud.show_pause pattern)
	var settings_vb := VBoxContainer.new()
	settings_vb.name = "PauseSettingsList"
	settings_vb.add_theme_constant_override("separation", 5)
	main_vb.add_child(settings_vb)

	_pause_setting_checks.clear()
	for t: Dictionary in [
		{"key": "auto_camera", "label": "Auto-Cam Fluida", "val": GameState.auto_camera},
		{"key": "bloom_enabled", "label": "HDR Glow / Bloom", "val": GameState.bloom_enabled},
		{"key": "outline_enabled", "label": "Contorni 3D Stilizzati", "val": GameState.outline_enabled},
		{"key": "gore_enabled", "label": "Gore / Fatality Splatter", "val": GameState.gore_enabled},
		{"key": "manual_round_advance_enabled", "label": "Avanzamento Round Manuale", "val": GameState.manual_round_advance_enabled},
		{"key": "disable_match_timer_enabled", "label": "Disattiva Timer Round (SP / Training)", "val": GameState.disable_match_timer_enabled},
	]:
		var key: String = str(t["key"])
		var chk := CheckButton.new()
		chk.name = "PauseToggle_%s" % key
		chk.text = str(t["label"])
		chk.button_pressed = bool(t["val"])
		chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiThemeFactory.apply_body(chk, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		chk.toggled.connect(func(v: bool): GameState.set_setting(key, v))
		settings_vb.add_child(chk)
		_pause_setting_checks[key] = chk

	var dur_row := HBoxContainer.new()
	dur_row.add_theme_constant_override("separation", 8)
	settings_vb.add_child(dur_row)
	var dur_lbl := Label.new()
	dur_lbl.text = "Durata Avvisi:"
	dur_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_body(dur_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	dur_row.add_child(dur_lbl)
	_pause_notif_dur_opt = OptionButton.new()
	_pause_notif_dur_opt.name = "TournamentPauseDurationOption"
	_pause_notif_dur_opt.custom_minimum_size = Vector2(210, 28)
	var dur_sel_idx: int = 0
	for i in range(GameState.NOTIFICATION_DURATION_OPTIONS.size()):
		var sc: float = GameState.NOTIFICATION_DURATION_OPTIONS[i]
		_pause_notif_dur_opt.add_item(GameState.get_notification_duration_label(sc), i)
		if is_equal_approx(GameState.notification_duration_scale, sc):
			dur_sel_idx = i
	_pause_notif_dur_opt.select(dur_sel_idx)
	_pause_notif_dur_opt.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < GameState.NOTIFICATION_DURATION_OPTIONS.size():
			GameState.set_setting("notification_duration_scale", GameState.NOTIFICATION_DURATION_OPTIONS[idx])
	)
	dur_row.add_child(_pause_notif_dur_opt)

	_pause_input_preset_chk = CheckButton.new()
	_pause_input_preset_chk.name = "PauseToggle_input_preset"
	_pause_input_preset_chk.text = "Preset Comandi: Solo Tastiera"
	_pause_input_preset_chk.button_pressed = GameState.input_preset == "keyboard_only"
	_pause_input_preset_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_body(_pause_input_preset_chk, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_pause_input_preset_chk.toggled.connect(func(v: bool):
		GameState.set_setting("input_preset", "keyboard_only" if v else "pc_primary")
	)
	settings_vb.add_child(_pause_input_preset_chk)

	var mid_sep := HSeparator.new()
	main_vb.add_child(mid_sep)

	# Stacked full-width action buttons
	var actions_vb := VBoxContainer.new()
	actions_vb.name = "PauseActionsStack"
	actions_vb.add_theme_constant_override("separation", 6)
	main_vb.add_child(actions_vb)

	_pause_resume_btn = Button.new()
	_pause_resume_btn.name = "PauseResumeButton"
	_pause_resume_btn.text = "RIPRENDI"
	_pause_resume_btn.custom_minimum_size = Vector2(0, 38)
	_pause_resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_subheading(_pause_resume_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_pause_resume_btn.pressed.connect(func(): _close_pause_modal(true))
	actions_vb.add_child(_pause_resume_btn)

	_pause_movelist_btn = Button.new()
	_pause_movelist_btn.name = "PauseMovelistButton"
	_pause_movelist_btn.text = "LISTA MOSSE"
	_pause_movelist_btn.custom_minimum_size = Vector2(0, 36)
	_pause_movelist_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_subheading(_pause_movelist_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_pause_movelist_btn.pressed.connect(func(): _open_movelist(-1, true))
	actions_vb.add_child(_pause_movelist_btn)

	var pause_log_btn := Button.new()
	pause_log_btn.name = "TournamentPauseLogBtn"
	pause_log_btn.text = "REGISTRO NOTIFICHE E COMBATTIMENTO [N]"
	pause_log_btn.custom_minimum_size = Vector2(0, 36)
	pause_log_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_subheading(pause_log_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	pause_log_btn.pressed.connect(func() -> void:
		_close_pause_modal(true)
		toggle_notification_log(true)
	)
	actions_vb.add_child(pause_log_btn)

	_pause_restart_btn = Button.new()
	_pause_restart_btn.name = "PauseRestartButton"
	_pause_restart_btn.text = "RICOMINCIA"
	_pause_restart_btn.custom_minimum_size = Vector2(0, 36)
	_pause_restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_subheading(_pause_restart_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_pause_restart_btn.pressed.connect(_restart_current_match)
	actions_vb.add_child(_pause_restart_btn)

	_pause_exit_btn = Button.new()
	_pause_exit_btn.name = "PauseExitButton"
	_pause_exit_btn.text = "ESCI AL TERMINALE"
	_pause_exit_btn.custom_minimum_size = Vector2(0, 36)
	_pause_exit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_subheading(_pause_exit_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_pause_exit_btn.pressed.connect(func(): _set_pause_exit_confirm(true))
	actions_vb.add_child(_pause_exit_btn)

	# Inline two-step exit confirmation row (hidden until ESCI AL TERMINALE is clicked)
	_pause_exit_confirm_box = VBoxContainer.new()
	_pause_exit_confirm_box.name = "PauseExitConfirmBox"
	_pause_exit_confirm_box.add_theme_constant_override("separation", 5)
	_pause_exit_confirm_box.visible = false
	actions_vb.add_child(_pause_exit_confirm_box)

	var confirm_prompt := Label.new()
	confirm_prompt.name = "PauseExitPromptLabel"
	confirm_prompt.text = "Sei sicuro di voler uscire?"
	confirm_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(confirm_prompt, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	confirm_prompt.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	_pause_exit_confirm_box.add_child(confirm_prompt)

	var confirm_row := HBoxContainer.new()
	confirm_row.add_theme_constant_override("separation", 8)
	_pause_exit_confirm_box.add_child(confirm_row)

	_pause_confirm_exit_btn = Button.new()
	_pause_confirm_exit_btn.name = "PauseConfirmExitButton"
	_pause_confirm_exit_btn.text = "CONFERMA USCITA"
	_pause_confirm_exit_btn.custom_minimum_size = Vector2(0, 36)
	_pause_confirm_exit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_label(_pause_confirm_exit_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_pause_confirm_exit_btn.pressed.connect(_confirm_exit_match)
	confirm_row.add_child(_pause_confirm_exit_btn)

	_pause_cancel_exit_btn = Button.new()
	_pause_cancel_exit_btn.name = "PauseCancelExitButton"
	_pause_cancel_exit_btn.text = "ANNULLA"
	_pause_cancel_exit_btn.custom_minimum_size = Vector2(0, 36)
	_pause_cancel_exit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_label(_pause_cancel_exit_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_pause_cancel_exit_btn.pressed.connect(func(): _set_pause_exit_confirm(false))
	confirm_row.add_child(_pause_cancel_exit_btn)

	_apply_pause_button_styles()

func _apply_pause_button_styles() -> void:
	if _pause_resume_btn != null and is_instance_valid(_pause_resume_btn):
		_pause_resume_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_ACCENT, 1))
		_pause_resume_btn.add_theme_stylebox_override("hover", UiThemeFactory.make_button_style(Color.WHITE, UiThemeFactory.COL_ACCENT.lightened(0.12), 1))
		_pause_resume_btn.add_theme_stylebox_override("pressed", UiThemeFactory.make_button_style(Color.WHITE, UiThemeFactory.COL_ACCENT.lightened(0.22), 2))
		_pause_resume_btn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(Color.WHITE, UiThemeFactory.COL_ACCENT, 2, 12))
		_pause_resume_btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT_DARK)
		_pause_resume_btn.add_theme_color_override("font_hover_color", UiThemeFactory.COL_TEXT_DARK)
		_pause_resume_btn.add_theme_color_override("font_focus_color", UiThemeFactory.COL_TEXT_DARK)
		_pause_resume_btn.add_theme_color_override("font_pressed_color", UiThemeFactory.COL_TEXT_DARK)
	if _pause_exit_btn != null and is_instance_valid(_pause_exit_btn):
		_pause_exit_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_DANGER, Color(0.16, 0.04, 0.07, 0.92), 1))
		_pause_exit_btn.add_theme_stylebox_override("hover", UiThemeFactory.make_button_style(UiThemeFactory.COL_DANGER, Color("#cc003c"), 1))
		_pause_exit_btn.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
		_pause_exit_btn.add_theme_color_override("font_hover_color", UiThemeFactory.COL_TEXT)
	if _pause_confirm_exit_btn != null and is_instance_valid(_pause_confirm_exit_btn):
		_pause_confirm_exit_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_DANGER, Color("#cc003c"), 1))
		_pause_confirm_exit_btn.add_theme_stylebox_override("hover", UiThemeFactory.make_button_style(Color.WHITE, Color("#e0144c"), 1))
		_pause_confirm_exit_btn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(Color.WHITE, Color("#cc003c"), 2, 12))
		_pause_confirm_exit_btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		_pause_confirm_exit_btn.add_theme_color_override("font_hover_color", UiThemeFactory.COL_TEXT)
		_pause_confirm_exit_btn.add_theme_color_override("font_focus_color", UiThemeFactory.COL_TEXT)

func _sync_pause_setting_controls() -> void:
	var values: Dictionary = {
		"auto_camera": GameState.auto_camera,
		"bloom_enabled": GameState.bloom_enabled,
		"outline_enabled": GameState.outline_enabled,
		"gore_enabled": GameState.gore_enabled,
		"manual_round_advance_enabled": GameState.manual_round_advance_enabled,
		"disable_match_timer_enabled": GameState.disable_match_timer_enabled,
	}
	for key: String in _pause_setting_checks.keys():
		var chk: CheckButton = _pause_setting_checks[key] as CheckButton
		if chk != null and is_instance_valid(chk):
			chk.set_pressed_no_signal(bool(values.get(key, false)))
	if _pause_notif_dur_opt != null and is_instance_valid(_pause_notif_dur_opt):
		for i in range(GameState.NOTIFICATION_DURATION_OPTIONS.size()):
			if is_equal_approx(GameState.notification_duration_scale, GameState.NOTIFICATION_DURATION_OPTIONS[i]):
				_pause_notif_dur_opt.select(i)
				break
	if _pause_input_preset_chk != null and is_instance_valid(_pause_input_preset_chk):
		_pause_input_preset_chk.set_pressed_no_signal(GameState.input_preset == "keyboard_only")

func _is_pause_or_movelist_open() -> bool:
	var pause_open: bool = _pause_root != null and is_instance_valid(_pause_root) and _pause_root.visible
	var movelist_open: bool = _movelist_paused or (_movelist_overlay != null and is_instance_valid(_movelist_overlay) and _movelist_overlay.visible)
	return pause_open or movelist_open

func _set_match_paused(paused: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = paused
	if has_node("/root/TimeScaleManager"):
		get_node("/root/TimeScaleManager").call("sync_pause_state")

func _open_pause_modal() -> void:
	if _pause_layer == null or _pause_root == null:
		return
	if _log_overlay != null and _log_overlay.visible:
		_log_overlay.close_log()
		_sync_ui_pause_state()
	if _movelist_overlay != null and _movelist_overlay.visible:
		_movelist_overlay.close_overlay(false)
	_movelist_paused = false
	_movelist_opened_from_pause = false
	_sync_pause_setting_controls()
	_set_pause_exit_confirm(false)
	_pause_layer.visible = true
	_pause_root.visible = true
	_set_match_paused(true)
	_pause_focus_scope.open(_pause_root, _pause_resume_btn, _pause_resume_btn)
	if _pause_resume_btn != null and is_instance_valid(_pause_resume_btn):
		_pause_resume_btn.grab_focus()
		_pause_resume_btn.call_deferred("grab_focus")

func _close_pause_modal(unpause_tree: bool = true) -> void:
	_set_pause_exit_confirm(false)
	_pause_focus_scope.close(false)
	if _pause_root != null and is_instance_valid(_pause_root):
		_pause_root.visible = false
	if _pause_layer != null and is_instance_valid(_pause_layer):
		_pause_layer.visible = false
	if unpause_tree and (_reconnect_modal == null or not _reconnect_modal.visible):
		var movelist_open: bool = _movelist_paused or (_movelist_overlay != null and is_instance_valid(_movelist_overlay) and _movelist_overlay.visible)
		var debug_paused: bool = has_node("/root/TimeScaleManager") and bool(get_node("/root/TimeScaleManager").call("is_debug_paused"))
		if not movelist_open and not debug_paused:
			_set_match_paused(false)

func _set_pause_exit_confirm(show_confirm: bool) -> void:
	if _pause_exit_btn != null and is_instance_valid(_pause_exit_btn):
		_pause_exit_btn.visible = not show_confirm
	if _pause_exit_confirm_box != null and is_instance_valid(_pause_exit_confirm_box):
		_pause_exit_confirm_box.visible = show_confirm
	if _pause_root != null and is_instance_valid(_pause_root) and _pause_root.visible:
		if show_confirm and _pause_cancel_exit_btn != null and is_instance_valid(_pause_cancel_exit_btn):
			_pause_cancel_exit_btn.call_deferred("grab_focus")
		elif not show_confirm and _pause_exit_btn != null and is_instance_valid(_pause_exit_btn):
			_pause_exit_btn.call_deferred("grab_focus")

func _restart_current_match() -> void:
	_close_movelist(false)
	_close_pause_modal(true)
	if _is_training:
		reset_training_state()
		return
	_p_rounds = 0
	_e_rounds = 0
	_round_num = 1
	_p_total_dmg_dealt = 0.0
	_e_total_dmg_dealt = 0.0
	_p_max_combo = 0
	_e_max_combo = 0
	_match_elapsed = 0.0
	if _end_panel:
		_end_panel.visible = false
	_end_focus_scope.close(false)
	_start_round()

func _confirm_exit_match() -> void:
	_close_movelist(false)
	_end_focus_scope.close(false)
	_close_pause_modal(false)
	_reset_time_scale()
	_return_to_hub_or_title()

func _handle_paused_input(event: InputEvent) -> void:
	if _reconnect_modal != null and _reconnect_modal.visible:
		return
	if _pause_root != null and _pause_root.visible:
		if _pause_focus_scope.handle_input(event):
			return

func _handle_paused_unhandled_input(event: InputEvent) -> void:
	if _reconnect_modal != null and _reconnect_modal.visible:
		return
	if _movelist_overlay != null and _movelist_overlay.visible:
		if event.is_action_pressed("movelist") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_close_movelist()
		return
	if _pause_root != null and _pause_root.visible:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_close_pause_modal(true)
		elif event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			if _pause_exit_confirm_box != null and _pause_exit_confirm_box.visible:
				_set_pause_exit_confirm(false)
			else:
				_close_pause_modal(true)
		elif event.is_action_pressed("movelist"):
			get_viewport().set_input_as_handled()
			_open_movelist(-1, true)
