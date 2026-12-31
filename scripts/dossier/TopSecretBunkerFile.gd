class_name TopSecretBunkerFile
extends Control

## Stanza investigativa Top Secret Bunker File — Archivio 16 slot fighter,
## viewport 3D interattivo (yaw 360° + zoom), 3 tab dossier e lancio diretto
## della modalità Allenamento Combo Drill.

signal overlay_closed

const ARENA_SCENE_PATH: String = "res://scenes/tournament/tournament_arena.tscn"
const DOSSIER_SCENE_PATH: String = "res://scenes/dossier/TopSecretBunkerFile.tscn"
const DEFAULT_ARENA_ID: String = "monastero_shadowslug"
const TOTAL_FIGHTER_SLOTS: int = 16
const MOVES_PER_FIGHTER: int = 15
const ACTIVE_FIGHTER_COUNT: int = 7

const CAM_DIST_MIN: float = 2.1
const CAM_DIST_MAX: float = 4.6
const CAM_DIST_DEFAULT: float = 3.25
const CAM_TARGET: Vector3 = Vector3(0.0, 0.96, 0.0)
const CAM_HEIGHT_OFFSET: float = 0.34
const YAW_DRAG_SENSITIVITY: float = 0.011
const YAW_BUTTON_STEP: float = 0.52
const YAW_KEY_SPEED: float = 2.1
const ZOOM_STEP: float = 0.32
const STICK_DEADZONE: float = 0.20

const TAB_LORE: int = 0
const TAB_STATS: int = 1
const TAB_MOVES: int = 2

const ROSTER_SLOTS: Array[Dictionary] = [
	{"num": "01", "id": "nastysean", "name": "Nastysean", "uid": "15120031570", "classified": false},
	{"num": "02", "id": "sonny_sawjer", "name": "Sonny Sawjer", "uid": "17120031570", "classified": false},
	{"num": "03", "id": "sansqlv", "name": "SansQlv", "uid": "29040073754", "classified": false},
	{"num": "04", "id": "sansqlv_awakened", "name": "SansQlv (Risvegliato)", "uid": "29040073757", "classified": false},
	{"num": "05", "id": "aledez", "name": "Aledez", "uid": "16070030333", "classified": false},
	{"num": "06", "id": "dazz", "name": "DazZ", "uid": "16070060666", "classified": false},
	{"num": "07", "id": "manuelito", "name": "Manuelito El Cabron", "uid": "08050097132", "classified": false},
	{"num": "08", "id": "CLASSIFIED_08", "name": "CLASSIFIED", "uid": "REDACTED-08", "classified": true},
	{"num": "09", "id": "CLASSIFIED_09", "name": "CLASSIFIED", "uid": "REDACTED-09", "classified": true},
	{"num": "10", "id": "CLASSIFIED_10", "name": "CLASSIFIED", "uid": "REDACTED-10", "classified": true},
	{"num": "11", "id": "CLASSIFIED_11", "name": "CLASSIFIED", "uid": "REDACTED-11", "classified": true},
	{"num": "12", "id": "CLASSIFIED_12", "name": "CLASSIFIED", "uid": "REDACTED-12", "classified": true},
	{"num": "13", "id": "CLASSIFIED_13", "name": "CLASSIFIED", "uid": "REDACTED-13", "classified": true},
	{"num": "14", "id": "CLASSIFIED_14", "name": "CLASSIFIED", "uid": "REDACTED-14", "classified": true},
	{"num": "15", "id": "CLASSIFIED_15", "name": "CLASSIFIED", "uid": "REDACTED-15", "classified": true},
	{"num": "16", "id": "CLASSIFIED_16", "name": "CLASSIFIED", "uid": "REDACTED-16", "classified": true},
]

const TAB_LABELS: Array[String] = [
	"DOSSIER_TAB_LORE",
	"DOSSIER_TAB_STATS",
	"DOSSIER_TAB_MOVES",
]

var _overlay_mode: bool = false
var _current_fighter_id: String = "nastysean"
var _current_slot_is_classified: bool = false
var _current_tab: int = TAB_LORE
var _selected_move_index: int = 0
var _current_idle_style: String = "boxer"
var _current_accent: Color = UiThemeFactory.COL_ACCENT

# Viewport 3D state
var _cam_dist: float = CAM_DIST_DEFAULT
var _yaw_rad: float = PI
var _is_dragging_preview: bool = false
var _anim_time: float = 0.0
var _joy_axis_x: float = 0.0
var _joy_motion_axis_x: float = 0.0
var _joy_motion_device_id: int = -1

# UI references
var _header_title_lbl: Label = null
var _left_hdr_lbl: Label = null
var _trials_total_lbl: Label = null
var _close_btn: Button = null
var _slot_buttons: Dictionary = {}
var _tab_buttons: Array[Button] = []
var _cam_buttons: Array[Button] = []
var _viewport_container: SubViewportContainer = null
var _sub_viewport: SubViewport = null
var _preview_cam: Camera3D = null
var _rig_pivot: Node3D = null
var _preview_rig: Node3D = null
var _preview_badge_lbl: Label = null
var _preview_status_lbl: Label = null
var _tab_body: VBoxContainer = null
var _tab_scroll: ScrollContainer = null
var _moves_footer: HBoxContainer = null
var _selected_move_lbl: Label = null
var _launch_fundamentals_btn: Button = null
var _launch_drill_btn: Button = null
var _move_row_buttons: Array[Button] = []
var _move_input_labels: Array[Label] = []
var _move_raw_notations: Array[String] = []
var _move_names: Array[String] = []
var _current_moves_cache: Array[Dictionary] = []

var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiThemeFactory.apply_shared_theme(self)

	_build_ui()
	_connect_signals()

	var initial_fighter: String = "nastysean"
	var initial_tab: int = TAB_LORE
	if has_node("/root/GameState") and not GameState.pending_dossier_state.is_empty():
		var saved_fid: String = str(GameState.pending_dossier_state.get("fighter_id", "nastysean")).strip_edges()
		if not saved_fid.is_empty():
			initial_fighter = saved_fid
		initial_tab = clampi(int(GameState.pending_dossier_state.get("tab", TAB_LORE)), TAB_LORE, TAB_MOVES)
		GameState.pending_dossier_state.clear()

	select_fighter(initial_fighter)
	select_tab(initial_tab)
	_refresh_total_trials_header()
	_sync_sub_viewport_state()
	if is_visible_in_tree():
		_open_dossier_focus()


func _open_dossier_focus() -> void:
	var initial_ctrl: Control = _slot_buttons.get(_current_fighter_id, null) as Control
	_focus_scope.set_scroll_container(_tab_scroll)
	_focus_scope.open(self, initial_ctrl, _close_btn)


func _exit_tree() -> void:
	_focus_scope.close(false)
	if (
		has_node("/root/InputPromptManager")
		and InputPromptManager.input_device_changed.is_connected(_on_input_device_changed)
	):
		InputPromptManager.input_device_changed.disconnect(_on_input_device_changed)
	if has_node("/root/GameState"):
		if GameState.locale_changed.is_connected(_on_locale_changed):
			GameState.locale_changed.disconnect(_on_locale_changed)
		if GameState.settings_changed.is_connected(_on_settings_changed):
			GameState.settings_changed.disconnect(_on_settings_changed)
	if _preview_rig != null and is_instance_valid(_preview_rig):
		_preview_rig.queue_free()
		_preview_rig = null


func _connect_signals() -> void:
	if not visibility_changed.is_connected(_sync_sub_viewport_state):
		visibility_changed.connect(_sync_sub_viewport_state)
	if has_node("/root/GameState"):
		if not GameState.settings_changed.is_connected(_on_settings_changed):
			GameState.settings_changed.connect(_on_settings_changed)
		if not GameState.locale_changed.is_connected(_on_locale_changed):
			GameState.locale_changed.connect(_on_locale_changed)
	if (
		has_node("/root/InputPromptManager")
		and not InputPromptManager.input_device_changed.is_connected(_on_input_device_changed)
	):
		InputPromptManager.input_device_changed.connect(_on_input_device_changed)


func _on_locale_changed(_new_locale: String) -> void:
	if _header_title_lbl != null:
		_header_title_lbl.text = tr("DOSSIER_HEADER_TITLE")
	if _left_hdr_lbl != null:
		_left_hdr_lbl.text = tr("DOSSIER_FILES_COUNTER")
	if _close_btn != null:
		_close_btn.text = tr("UI_CLOSE_ESC")
	if _launch_drill_btn != null:
		_launch_drill_btn.text = tr("DOSSIER_TRY_COMBO_DRILL")
	_refresh_fundamentals_button_state()
	for i: int in range(mini(_tab_buttons.size(), TAB_LABELS.size())):
		if _tab_buttons[i] != null:
			_tab_buttons[i].text = tr(TAB_LABELS[i])
	select_fighter(_current_fighter_id)


func _on_settings_changed() -> void:
	UiThemeFactory.apply_shared_theme(self)
	_refresh_slot_highlights()
	_refresh_tab_highlights()
	var row_min_h: float = maxf(38.0, float(UiThemeFactory.scaled_font_size(UiThemeFactory.FONT_LABEL)) * 2.75)
	for rb: Button in _move_row_buttons:
		if rb != null and is_instance_valid(rb):
			rb.custom_minimum_size = Vector2(0, row_min_h)
	UiThemeFactory.refresh_node_high_contrast(self)


func _sync_sub_viewport_state() -> void:
	var active: bool = is_visible_in_tree()
	set_process(active and not _current_slot_is_classified)
	if _sub_viewport != null and is_instance_valid(_sub_viewport):
		if not active:
			_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		elif _current_slot_is_classified:
			_sub_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		else:
			_sub_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var mon: DiegeticVideoMonitor = (
		_sub_viewport.get_node_or_null("BunkerDreamcoreMonitor") as DiegeticVideoMonitor
		if _sub_viewport != null
		else null
	)
	if mon != null:
		mon.set_monitor_active(active)
	if active:
		if not _focus_scope.is_open():
			_open_dossier_focus()
	elif _focus_scope.is_open():
		_focus_scope.close(true)


func _get_active_joy_id() -> int:
	if has_node("/root/InputManager"):
		var joy_id: int = int(get_node("/root/InputManager").get("last_joy_id"))
		if joy_id >= 0:
			return joy_id
	var pads: PackedInt32Array = Input.get_connected_joypads()
	if not pads.is_empty():
		return int(pads[0])
	return -1


func _get_active_joypad_id() -> int:
	return _get_active_joy_id()


func _process(delta: float) -> void:
	if not visible:
		return
	var yaw_delta: float = 0.0
	if Input.is_action_pressed("ui_page_up"):
		yaw_delta -= YAW_KEY_SPEED * delta
	if Input.is_action_pressed("ui_page_down"):
		yaw_delta += YAW_KEY_SPEED * delta
	var active_joy_id: int = _get_active_joy_id()
	var deadzone: float = STICK_DEADZONE
	if has_node("/root/InputManager"):
		deadzone = float(get_node("/root/InputManager").get("stick_deadzone"))
	var polled_x: float = Input.get_joy_axis(active_joy_id, JOY_AXIS_RIGHT_X) if active_joy_id >= 0 else 0.0
	if not is_zero_approx(polled_x):
		_joy_axis_x = polled_x
	elif active_joy_id >= 0 and _joy_motion_device_id == active_joy_id:
		_joy_axis_x = _joy_motion_axis_x
	else:
		_joy_axis_x = 0.0
	if absf(_joy_axis_x) > deadzone:
		yaw_delta += _joy_axis_x * YAW_KEY_SPEED * delta
	if not is_zero_approx(yaw_delta):
		rotate_preview_yaw(yaw_delta)
	if _preview_rig != null and is_instance_valid(_preview_rig):
		_anim_time += delta
		CharacterModelBuilder.animate_rig(_preview_rig, "idle", _anim_time, _current_idle_style, 0.5, delta)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_RIGHT_X:
			var active_joy_id: int = _get_active_joy_id()
			if active_joy_id >= 0 and jm.device == active_joy_id:
				_joy_motion_device_id = jm.device
				_joy_motion_axis_x = jm.axis_value
	if _focus_scope.handle_input(event, _tab_scroll):
		return


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_dossier()


func set_overlay_mode(is_overlay: bool) -> void:
	_overlay_mode = is_overlay


func select_fighter(fighter_id: String) -> void:
	var slot_info: Dictionary = _find_slot_by_id(fighter_id)
	if slot_info.is_empty():
		slot_info = ROSTER_SLOTS[0]

	var target_id: String = str(slot_info.get("id", "nastysean"))
	var is_classified: bool = bool(slot_info.get("classified", false))
	_current_fighter_id = target_id
	_current_slot_is_classified = is_classified
	_selected_move_index = 0

	if is_classified:
		_current_accent = UiThemeFactory.COL_DOSSIER_STAMP_RED
		_clear_preview_rig()
		if _preview_badge_lbl != null:
			_preview_badge_lbl.text = tr("DOSSIER_SLOT_CLASSIFIED_BADGE") % str(slot_info.get("num", "??"))
			UiThemeFactory.set_text_color(_preview_badge_lbl, UiThemeFactory.COL_DOSSIER_STAMP_RED)
		if _preview_status_lbl != null:
			_preview_status_lbl.text = tr("DOSSIER_ACCESS_DENIED_SEALED")
			_preview_status_lbl.visible = true
	else:
		var ch_info: Dictionary = GameDatabase.get_character(target_id)
		var accent_v: Variant = ch_info.get("accent_color", UiThemeFactory.COL_ACCENT)
		_current_accent = accent_v as Color if accent_v is Color else UiThemeFactory.COL_ACCENT

		var moveset: Dictionary = CombatDatabase.get_moveset(target_id)
		_current_idle_style = str(moveset.get("idle_style", "boxer"))
		_load_fighter_preview(target_id)

		if _preview_badge_lbl != null:
			_preview_badge_lbl.text = (
				"%s  •  UID %s"
				% [
					str(ch_info.get("name", slot_info.get("name", target_id.to_upper()))),
					str(slot_info.get("uid", tr("COMMON_NA"))),
				]
			)
			UiThemeFactory.set_text_color(_preview_badge_lbl, _current_accent.lightened(0.22))
		if _preview_status_lbl != null:
			_preview_status_lbl.visible = false

		_record_fighter_examined(target_id)
		_current_moves_cache = _extract_moves_list(target_id)

	_refresh_slot_highlights()
	_refresh_tab_highlights()
	_populate_active_tab()
	_refresh_total_trials_header()
	_sync_sub_viewport_state()
	_update_tab_return_neighbor()


func select_tab(tab_idx: int) -> void:
	_current_tab = clampi(tab_idx, TAB_LORE, TAB_MOVES)
	_refresh_tab_highlights()
	_populate_active_tab()


func rotate_preview_yaw(delta_rad: float) -> void:
	_yaw_rad = wrapf(_yaw_rad + delta_rad, -PI, PI)
	if _rig_pivot != null and is_instance_valid(_rig_pivot):
		_rig_pivot.rotation.y = _yaw_rad


func zoom_preview(delta_dist: float) -> void:
	_cam_dist = clampf(_cam_dist + delta_dist, CAM_DIST_MIN, CAM_DIST_MAX)
	_apply_preview_camera_transform()


func get_preview_state() -> Dictionary:
	var has_rig: bool = _preview_rig != null and is_instance_valid(_preview_rig)
	return {
		"fighter_id": _current_fighter_id,
		"classified": _current_slot_is_classified,
		"tab": _current_tab,
		"yaw_rad": _yaw_rad,
		"cam_dist": _cam_dist,
		"has_rig": has_rig,
		"selected_move_index": _selected_move_index,
	}


func build_fundamentals_playlist(fighter_id: String) -> Array[Dictionary]:
	var clean_id: String = fighter_id.strip_edges().to_lower()
	var fd: FighterData = CombatDatabase.get_fighter_data(clean_id)
	var guard_break_idx: int = 3
	var sp_idx: int = 10
	var jl_idx: int = 13
	var sub_idx: int = 14
	var gb_move: MoveData = null
	var sp_move: MoveData = null
	var jl_move: MoveData = null
	var sub_move: MoveData = null

	if fd != null and not fd.moves.is_empty():
		for i: int in range(fd.moves.size()):
			var mv: MoveData = fd.moves[i]
			if mv == null:
				continue
			var kind_l: String = mv.kind.to_lower()
			if (
				gb_move == null
				and mv.breaks_guard
				and not mv.is_jankie_link
				and mv.jp_cost < 100.0
				and kind_l != "grab"
			):
				gb_move = mv
				guard_break_idx = i
			if sp_move == null and mv.sp_cost > 0.0 and mv.jp_cost <= 0.0:
				sp_move = mv
				sp_idx = i
			if jl_move == null and (mv.is_jankie_link or mv.jp_cost >= 100.0 or mv.slot_index == 14):
				jl_move = mv
				jl_idx = i
			if sub_move == null and (kind_l == "substitution" or kind_l == "sub" or mv.slot_index == 15):
				sub_move = mv
				sub_idx = i

	return [
		{
			"drill_type": TrainingComboDrill.DRILL_GUARD_DEFENSE,
			"target_move_index": 0,
			"move_id": "fundamentals_guard_defense",
			"title_en": "Guard Defense (L2)",
			"title_it": "Parata Difensiva (L2)",
			"input_notation": "{HOLD} {BLOCK}",
			"objective_en": "Hold {BLOCK} to guard Mokujin-X's strike.",
			"objective_it": "Tieni premuto {BLOCK} per parare il colpo di Mokujin-X.",
			"dummy_mode": "counter",
			"optimal_distance": 1.55,
			"is_synthetic": true,
		},
		{
			"drill_type": TrainingComboDrill.DRILL_GUARD_BREAK,
			"target_move_index": guard_break_idx,
			"move_id": gb_move.move_id if gb_move != null else "m04_guard_breaker",
			"title_en": "Guard Break • %s" % (gb_move.move_name if gb_move != null else "Guard Breaker"),
			"title_it": "Guard Break • %s" % (gb_move.move_name if gb_move != null else "Guard Breaker"),
			"input_notation": gb_move.input_notation if gb_move != null else "{HOLD} {HEAVY}",
			"objective_en": "Shatter Mokujin-X's guard with a Guard Break strike.",
			"objective_it": "Spezza la parata di Mokujin-X con un colpo Guard Break.",
			"dummy_mode": "block",
			"optimal_distance": TrainingComboDrill.DIST_CLOSE,
		},
		{
			"drill_type": TrainingComboDrill.DRILL_GRAB,
			"target_move_index": 0,
			"move_id": "grab_base",
			"title_en": "Close-Range Grab",
			"title_it": "Presa Ravvicinata",
			"input_notation": "{GRAB}",
			"objective_en": "Throw a guarding opponent with {GRAB}.",
			"objective_it": "Supera la parata avversaria con una Presa {GRAB}.",
			"dummy_mode": "block",
			"optimal_distance": TrainingComboDrill.DIST_CLOSE,
			"is_synthetic": true,
		},
		{
			"drill_type": TrainingComboDrill.DRILL_SUBSTITUTION_L1,
			"target_move_index": sub_idx,
			"move_id": sub_move.move_id if sub_move != null else "m15_substitution",
			"title_en": "L1 Substitution",
			"title_it": "Sostituzione L1",
			"input_notation": sub_move.input_notation if sub_move != null else "{SUBSTITUTION}",
			"objective_en": "Press {SUBSTITUTION} during enemy pressure to vanish behind Mokujin-X.",
			"objective_it": "Premi {SUBSTITUTION} sotto pressione per apparire dietro Mokujin-X.",
			"dummy_mode": "counter",
			"dummy_auto_probe": true,
			"optimal_distance": TrainingComboDrill.DIST_SUB,
		},
		{
			"drill_type": TrainingComboDrill.DRILL_SPECIAL_SP,
			"target_move_index": sp_idx,
			"move_id": sp_move.move_id if sp_move != null else "m11_special_neutral",
			"title_en": "SP Special • %s" % (sp_move.move_name if sp_move != null else "SP Special"),
			"title_it": "Speciale SP • %s" % (sp_move.move_name if sp_move != null else "Speciale SP"),
			"input_notation": sp_move.input_notation if sp_move != null else "{SPECIAL}",
			"objective_en": "Spend SP meter to land a special move.",
			"objective_it": "Spendi barra SP per mandare a segno una mossa speciale.",
			"dummy_mode": "stand",
			"optimal_distance": TrainingComboDrill.DIST_RANGED,
		},
		{
			"drill_type": TrainingComboDrill.DRILL_JANKIE_LINK,
			"target_move_index": jl_idx,
			"move_id": jl_move.move_id if jl_move != null else "m14_jankie_link",
			"title_en": "100 JP Jankie Link • %s" % (jl_move.move_name if jl_move != null else "Jankie Link"),
			"title_it": "Jankie Link 100 JP • %s" % (jl_move.move_name if jl_move != null else "Jankie Link"),
			"input_notation": jl_move.input_notation if jl_move != null else "{JANKIE_LINK}",
			"objective_en": "Unleash your 100 JP Jankie Link ultimate.",
			"objective_it": "Scatena la tecnica finale Jankie Link a 100 JP.",
			"dummy_mode": "stand",
			"optimal_distance": TrainingComboDrill.DIST_RANGED,
		},
	]


func launch_fundamentals_playlist(fighter_id: String) -> void:
	var clean_id: String = fighter_id.strip_edges().to_lower()
	if clean_id.is_empty() or clean_id.begins_with("classified"):
		return
	var playlist: Array[Dictionary] = build_fundamentals_playlist(clean_id)
	if playlist.is_empty():
		return
	if has_node("/root/GameState"):
		GameState.pending_dossier_state = {
			"fighter_id": clean_id,
			"tab": TAB_MOVES,
		}
		GameState.pending_match = {
			"mode": "training",
			"player_id": clean_id,
			"form_id": "",
			"opponent_id": "mokujin",
			"arena_id": DEFAULT_ARENA_ID,
			"cage_enabled": false,
			"combo_drill":
			{
				"fighter_id": clean_id,
				"target_move_index": int(playlist[0].get("target_move_index", 0)),
				"playlist_id": TrainingComboDrill.DEFAULT_PLAYLIST_ID,
				"playlist": playlist,
				"return_to": DOSSIER_SCENE_PATH,
				"return_fighter_id": clean_id,
				"return_tab": TAB_MOVES,
			},
		}
	_play_sfx("ui_select")
	if has_node("/root/HubSceneRouter"):
		var router: Node = get_node("/root/HubSceneRouter")
		var router_err: Error = router.call("go_to_scene_async", ARENA_SCENE_PATH, true) as Error
		if router_err != OK:
			printerr("[TopSecretBunkerFile] Avvio playlist Combat Fundamentals fallito (%d)" % int(router_err))
	elif get_tree() != null:
		var direct_err: Error = get_tree().change_scene_to_file(ARENA_SCENE_PATH)
		if direct_err != OK:
			printerr("[TopSecretBunkerFile] Cambio scena playlist fallito (%d)" % int(direct_err))
			if has_node("/root/EventBus"):
				var reason: String = "not_found" if direct_err == ERR_FILE_NOT_FOUND else "load_failed"
				(
					get_node("/root/EventBus")
					. call(
						"emit_scene_load_failed",
						ARENA_SCENE_PATH,
						reason,
						{
							"show_progress": true,
							"source": "TopSecretBunkerFile",
							"error_code": int(direct_err),
						}
					)
				)


func launch_combo_drill(fighter_id: String, target_move_index: int) -> void:
	var clean_id: String = fighter_id.strip_edges().to_lower()
	if clean_id.is_empty() or clean_id.begins_with("classified"):
		return
	var clamped_idx: int = clampi(target_move_index, 0, MOVES_PER_FIGHTER - 1)
	if has_node("/root/GameState"):
		GameState.pending_dossier_state = {
			"fighter_id": clean_id,
			"tab": TAB_MOVES,
		}
		GameState.pending_match = {
			"mode": "training",
			"player_id": clean_id,
			"form_id": "",
			"opponent_id": "mokujin",
			"arena_id": DEFAULT_ARENA_ID,
			"cage_enabled": false,
			"combo_drill":
			{
				"fighter_id": clean_id,
				"target_move_index": clamped_idx,
				"return_to": DOSSIER_SCENE_PATH,
				"return_fighter_id": clean_id,
				"return_tab": TAB_MOVES,
			},
		}
	_play_sfx("ui_select")
	if has_node("/root/HubSceneRouter"):
		var router: Node = get_node("/root/HubSceneRouter")
		var router_err: Error = router.call("go_to_scene_async", ARENA_SCENE_PATH, true) as Error
		if router_err != OK:
			printerr("[TopSecretBunkerFile] Avvio combo drill fallito (%d)" % int(router_err))
	elif get_tree() != null:
		var direct_err: Error = get_tree().change_scene_to_file(ARENA_SCENE_PATH)
		if direct_err != OK:
			printerr("[TopSecretBunkerFile] Cambio scena combo drill fallito (%d)" % int(direct_err))
			if has_node("/root/EventBus"):
				var reason: String = "not_found" if direct_err == ERR_FILE_NOT_FOUND else "load_failed"
				(
					get_node("/root/EventBus")
					. call(
						"emit_scene_load_failed",
						ARENA_SCENE_PATH,
						reason,
						{
							"show_progress": true,
							"source": "TopSecretBunkerFile",
							"error_code": int(direct_err),
						}
					)
				)


func close_dossier() -> void:
	_play_sfx("switch")
	_focus_scope.close(true)
	if _overlay_mode:
		visible = false
		overlay_closed.emit()
	elif has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("return_to_hub", "bunker_files")
	elif get_tree() != null:
		get_tree().change_scene_to_file("res://scenes/hub/SlugBunkerHub.tscn")


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.name = "Backdrop"
	bg.color = Color(UiThemeFactory.COL_CRT_BG.r, UiThemeFactory.COL_CRT_BG.g, UiThemeFactory.COL_CRT_BG.b, 0.94)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var margin := UiThemeFactory.make_margin(16, 14, 16, 14)
	margin.name = "RootMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)

	var root_vbox := UiThemeFactory.make_vbox(10)
	root_vbox.name = "RootVBox"
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(root_vbox)

	# Header compatto
	var header_panel := UiThemeFactory.make_dossier_panel(UiThemeFactory.COL_DOSSIER_MANILA)
	root_vbox.add_child(header_panel)

	var header_row := UiThemeFactory.make_hbox(12)
	header_panel.add_child(header_row)

	_header_title_lbl = Label.new()
	_header_title_lbl.name = "HeaderTitle"
	_header_title_lbl.text = tr("DOSSIER_HEADER_TITLE")
	_header_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(_header_title_lbl, 19, UiThemeFactory.COL_DOSSIER_PAPER, 4)
	header_row.add_child(_header_title_lbl)

	var trials_pill := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_capsule_chip_style(
			Color(UiThemeFactory.COL_ACCENT.r, UiThemeFactory.COL_ACCENT.g, UiThemeFactory.COL_ACCENT.b, 0.16),
			Color(UiThemeFactory.COL_ACCENT.r, UiThemeFactory.COL_ACCENT.g, UiThemeFactory.COL_ACCENT.b, 0.55)
		)
	)
	trials_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(trials_pill)

	_trials_total_lbl = UiThemeFactory.make_label(
		tr("DOSSIER_COMBO_TRIALS_HEADER") % [0, ACTIVE_FIGHTER_COUNT * MOVES_PER_FIGHTER],
		"caption",
		UiThemeFactory.COL_ACCENT.lightened(0.25)
	)
	_trials_total_lbl.name = "TrialsTotalLabel"
	trials_pill.add_child(_trials_total_lbl)

	_close_btn = Button.new()
	_close_btn.name = "CloseDossierBtn"
	_close_btn.text = tr("UI_CLOSE_ESC")
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.custom_minimum_size = Vector2(128, 34)
	_close_btn.pressed.connect(close_dossier)
	header_row.add_child(_close_btn)

	# Corpo principale
	var body := UiThemeFactory.make_hbox(12)
	body.name = "MainBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(body)

	# Colonna Sinistra: Griglia 16 slot (2 x 8)
	var left_panel := UiThemeFactory.make_dossier_panel(UiThemeFactory.COL_DOSSIER_MANILA)
	left_panel.name = "RosterGridPanel"
	left_panel.custom_minimum_size = Vector2(316, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left_panel)

	var left_vbox := UiThemeFactory.make_vbox(8)
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(left_vbox)

	_left_hdr_lbl = UiThemeFactory.make_label(tr("DOSSIER_FILES_COUNTER"), "caption", UiThemeFactory.COL_DOSSIER_MANILA)
	left_vbox.add_child(_left_hdr_lbl)

	var slot_scroll := ScrollContainer.new()
	slot_scroll.name = "SlotScroll"
	slot_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vbox.add_child(slot_scroll)

	var slot_grid := UiThemeFactory.make_grid(2, 6, 6)
	slot_grid.name = "SlotGrid"
	slot_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_scroll.add_child(slot_grid)

	_slot_buttons.clear()
	for slot: Dictionary in ROSTER_SLOTS:
		var sid: String = str(slot.get("id", ""))
		var num: String = str(slot.get("num", "00"))
		var sname: String = str(slot.get("name", sid))
		var is_cls: bool = bool(slot.get("classified", false))
		var btn := Button.new()
		btn.name = "SlotBtn_" + num + "_" + sid
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(128, 56)
		btn.focus_mode = Control.FOCUS_NONE if is_cls else Control.FOCUS_ALL
		btn.disabled = is_cls
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiThemeFactory.apply_label(btn)
		if is_cls:
			btn.text = "[LOCK] %s\nCLASSIFIED" % num
			btn.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
			UiThemeFactory.style_button_colors(
				btn,
				UiThemeFactory.COL_DOSSIER_STAMP_RED,
				Color(0.14, 0.04, 0.04, 0.96),
				UiThemeFactory.COL_DOSSIER_PAPER,
				1
			)
		else:
			btn.text = "%s  %s" % [num, sname]
			UiThemeFactory.apply_button_portrait_icon(btn, sid, 36)
			btn.pressed.connect(_on_slot_pressed.bind(sid))
		slot_grid.add_child(btn)
		_slot_buttons[sid] = btn

	# Colonna Destra: Viewport 3D + Scheda 3 Tab
	var right_col := UiThemeFactory.make_vbox(10)
	right_col.name = "RightColumn"
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right_col)

	_build_preview_viewport(right_col)
	_build_dossier_card(right_col)
	_wire_dossier_focus_neighbors()


func _wire_dossier_focus_neighbors() -> void:
	var active_btns: Array[Button] = []
	for slot: Dictionary in ROSTER_SLOTS:
		if bool(slot.get("classified", false)):
			continue
		var sid: String = str(slot.get("id", ""))
		var btn: Button = _slot_buttons.get(sid, null) as Button
		if btn != null and is_instance_valid(btn):
			active_btns.append(btn)

	var first_tab: Button = _tab_buttons[0] if not _tab_buttons.is_empty() else null
	var has_tabs: bool = first_tab != null and is_instance_valid(first_tab)
	var has_close: bool = _close_btn != null and is_instance_valid(_close_btn)

	for i: int in range(active_btns.size()):
		var btn: Button = active_btns[i]
		var col: int = i % 2
		if col == 0:
			if i + 1 < active_btns.size():
				btn.focus_neighbor_right = btn.get_path_to(active_btns[i + 1])
			elif has_tabs:
				btn.focus_neighbor_right = btn.get_path_to(first_tab)
		else:
			btn.focus_neighbor_left = btn.get_path_to(active_btns[i - 1])
			if has_tabs:
				btn.focus_neighbor_right = btn.get_path_to(first_tab)

		if i - 2 >= 0:
			btn.focus_neighbor_top = btn.get_path_to(active_btns[i - 2])
		elif has_close:
			btn.focus_neighbor_top = btn.get_path_to(_close_btn)

		if i + 2 < active_btns.size():
			btn.focus_neighbor_bottom = btn.get_path_to(active_btns[i + 2])
		elif col == 1 and i + 1 < active_btns.size():
			btn.focus_neighbor_bottom = btn.get_path_to(active_btns[i + 1])
		elif has_tabs:
			btn.focus_neighbor_bottom = btn.get_path_to(first_tab)

	for ti: int in range(_tab_buttons.size()):
		var tbtn: Button = _tab_buttons[ti]
		if tbtn == null or not is_instance_valid(tbtn):
			continue
		if ti > 0 and is_instance_valid(_tab_buttons[ti - 1]):
			tbtn.focus_neighbor_left = tbtn.get_path_to(_tab_buttons[ti - 1])
		if ti + 1 < _tab_buttons.size() and is_instance_valid(_tab_buttons[ti + 1]):
			tbtn.focus_neighbor_right = tbtn.get_path_to(_tab_buttons[ti + 1])
		if has_close:
			tbtn.focus_neighbor_top = tbtn.get_path_to(_close_btn)

	_update_tab_return_neighbor()


func _update_tab_return_neighbor() -> void:
	if _tab_buttons.is_empty():
		return
	var first_tab: Button = _tab_buttons[0]
	if first_tab == null or not is_instance_valid(first_tab):
		return
	var target_slot: Button = _slot_buttons.get(_current_fighter_id, null) as Button
	if target_slot == null or not is_instance_valid(target_slot) or target_slot.focus_mode == Control.FOCUS_NONE:
		target_slot = _slot_buttons.get("nastysean", null) as Button
	if target_slot != null and is_instance_valid(target_slot) and target_slot.focus_mode != Control.FOCUS_NONE:
		first_tab.focus_neighbor_left = first_tab.get_path_to(target_slot)


func _build_preview_viewport(parent: VBoxContainer) -> void:
	var vp_card := UiThemeFactory.make_styled_panel(UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN))
	vp_card.name = "Preview3DCard"
	vp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_card.size_flags_stretch_ratio = 0.86
	vp_card.custom_minimum_size = Vector2(0, 220)
	parent.add_child(vp_card)

	var vp_overlay_root := Control.new()
	vp_overlay_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_overlay_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp_card.add_child(vp_overlay_root)

	_viewport_container = SubViewportContainer.new()
	_viewport_container.name = "PreviewSubViewportContainer"
	_viewport_container.stretch = true
	_viewport_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewport_container.gui_input.connect(_on_preview_gui_input)
	vp_overlay_root.add_child(_viewport_container)

	_sub_viewport = SubViewport.new()
	_sub_viewport.name = "PreviewSubViewport"
	_sub_viewport.own_world_3d = true
	_sub_viewport.transparent_bg = false
	_sub_viewport.handle_input_locally = false
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var preset_id: String = str(GameState.graphics_preset).to_lower() if has_node("/root/GameState") else "medium"
	_sub_viewport.msaa_3d = (
		Viewport.MSAA_DISABLED if (preset_id == "low" or preset_id == "medium") else Viewport.MSAA_2X
	)
	_viewport_container.add_child(_sub_viewport)

	# World Environment scuro
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#09101a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#7ea2bd")
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.25
	var world_env := WorldEnvironment.new()
	world_env.name = "PreviewWorldEnv"
	world_env.environment = env
	_sub_viewport.add_child(world_env)

	# Luci (Key + Rim + Fill)
	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.rotation_degrees = Vector3(-28.0, 26.0, 0.0)
	key_light.light_color = Color("#eef6ff")
	key_light.light_energy = 1.65
	key_light.shadow_enabled = true
	_sub_viewport.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.name = "RimLight"
	rim_light.rotation_degrees = Vector3(-18.0, -148.0, 0.0)
	rim_light.light_color = Color("#38d9ff")
	rim_light.light_energy = 1.25
	rim_light.shadow_enabled = false
	_sub_viewport.add_child(rim_light)

	var fill_light := OmniLight3D.new()
	fill_light.name = "FillLight"
	fill_light.position = Vector3(-1.8, 1.5, 2.2)
	fill_light.light_color = Color("#ffcf9e")
	fill_light.light_energy = 0.75
	fill_light.omni_range = 8.0
	fill_light.shadow_enabled = false
	_sub_viewport.add_child(fill_light)

	# Pedestal
	var ped := MeshInstance3D.new()
	ped.name = "PreviewPedestal"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.92
	cyl.bottom_radius = 1.06
	cyl.height = 0.12
	cyl.radial_segments = 32
	ped.mesh = cyl
	ped.position = Vector3(0.0, -0.06, 0.0)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color("#131d2b")
	ped_mat.metallic = 0.55
	ped_mat.roughness = 0.36
	ped.material_override = ped_mat
	_sub_viewport.add_child(ped)

	_rig_pivot = Node3D.new()
	_rig_pivot.name = "RigPivot"
	_rig_pivot.rotation.y = _yaw_rad
	_sub_viewport.add_child(_rig_pivot)

	_mount_dreamcore_monitor()

	_preview_cam = Camera3D.new()
	_preview_cam.name = "PreviewCamera"
	_preview_cam.fov = 38.0
	_sub_viewport.add_child(_preview_cam)
	_apply_preview_camera_transform()

	# Stato centrale se classified
	_preview_status_lbl = Label.new()
	_preview_status_lbl.name = "PreviewClassifiedLabel"
	_preview_status_lbl.text = tr("DOSSIER_ACCESS_DENIED_SEALED")
	_preview_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_preview_status_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_status_lbl.visible = false
	UiThemeFactory.style_outlined_label(_preview_status_lbl, 18, UiThemeFactory.COL_DANGER, 4)
	vp_overlay_root.add_child(_preview_status_lbl)

	# Badge inferiore sinistro
	_preview_badge_lbl = Label.new()
	_preview_badge_lbl.name = "PreviewFighterBadge"
	_preview_badge_lbl.anchor_left = 0.0
	_preview_badge_lbl.anchor_right = 0.65
	_preview_badge_lbl.anchor_top = 1.0
	_preview_badge_lbl.anchor_bottom = 1.0
	_preview_badge_lbl.offset_left = 10.0
	_preview_badge_lbl.offset_bottom = -6.0
	_preview_badge_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_preview_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.style_outlined_label(_preview_badge_lbl, 14, UiThemeFactory.COL_CYAN, 3)
	vp_overlay_root.add_child(_preview_badge_lbl)

	# Controlli camera inferiore destro
	var cam_bar := UiThemeFactory.make_hbox(4)
	cam_bar.name = "PreviewCamControls"
	cam_bar.anchor_left = 1.0
	cam_bar.anchor_right = 1.0
	cam_bar.anchor_top = 1.0
	cam_bar.anchor_bottom = 1.0
	cam_bar.offset_left = -166.0
	cam_bar.offset_right = -6.0
	cam_bar.offset_top = -36.0
	cam_bar.offset_bottom = -4.0
	vp_overlay_root.add_child(cam_bar)

	_cam_buttons.clear()
	for cam_btn: Button in [
		_make_cam_button(
			"RotLeftBtn", "⟲", _on_rotate_left_pressed, "Ruota anteprima 3D a sinistra", "Ruota modello a sinistra"
		),
		_make_cam_button(
			"RotRightBtn", "⟳", _on_rotate_right_pressed, "Ruota anteprima 3D a destra", "Ruota modello a destra"
		),
		_make_cam_button("ZoomOutBtn", "−", _on_zoom_out_pressed, "Riduci zoom anteprima 3D", "Allontana telecamera"),
		_make_cam_button("ZoomInBtn", "+", _on_zoom_in_pressed, "Aumenta zoom anteprima 3D", "Avvicina telecamera"),
	]:
		cam_bar.add_child(cam_btn)
		_cam_buttons.append(cam_btn)


func _make_cam_button(
	btn_name: String, label_txt: String, callback: Callable, a11y_name: String = "", tooltip_txt: String = ""
) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = label_txt
	btn.custom_minimum_size = Vector2(36, 30)
	btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_label(btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	UiThemeFactory.set_accessible_label(
		btn,
		a11y_name if not a11y_name.is_empty() else label_txt,
		"",
		tooltip_txt if not tooltip_txt.is_empty() else a11y_name
	)
	btn.pressed.connect(callback)
	return btn


func _build_dossier_card(parent: VBoxContainer) -> void:
	var card := UiThemeFactory.make_dossier_panel(UiThemeFactory.COL_DOSSIER_PAPER)
	card.name = "DossierCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.25
	card.custom_minimum_size = Vector2(0, 260)
	parent.add_child(card)

	var vbox := UiThemeFactory.make_vbox(8)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(vbox)

	# Tab Bar
	var tab_bar := UiThemeFactory.make_hbox(8)
	tab_bar.name = "DossierTabBar"
	vbox.add_child(tab_bar)

	_tab_buttons.clear()
	for i: int in range(TAB_LABELS.size()):
		var btn := Button.new()
		btn.name = "DossierTab_%d" % i
		btn.text = tr(TAB_LABELS[i])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_ALL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size = Vector2(0, 34)
		UiThemeFactory.apply_label(btn)
		btn.pressed.connect(_on_tab_pressed.bind(i))
		tab_bar.add_child(btn)
		_tab_buttons.append(btn)

	# Scroll area per contenuto tab
	_tab_scroll = ScrollContainer.new()
	_tab_scroll.name = "DossierTabScroll"
	_tab_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_tab_scroll)

	_tab_body = UiThemeFactory.make_vbox(8)
	_tab_body.name = "DossierTabBody"
	_tab_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_scroll.add_child(_tab_body)

	# Footer per Tab 3 (Lista 15 Mosse)
	_moves_footer = UiThemeFactory.make_hbox(10)
	_moves_footer.name = "MovesFooter"
	_moves_footer.visible = false
	vbox.add_child(_moves_footer)

	_selected_move_lbl = UiThemeFactory.make_label("", "label", UiThemeFactory.COL_CYAN)
	_selected_move_lbl.name = "SelectedMoveLabel"
	_selected_move_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_moves_footer.add_child(_selected_move_lbl)

	_launch_fundamentals_btn = Button.new()
	_launch_fundamentals_btn.name = "LaunchCombatFundamentalsBtn"
	_launch_fundamentals_btn.text = tr("DOSSIER_COMBAT_FUNDAMENTALS")
	_launch_fundamentals_btn.focus_mode = Control.FOCUS_ALL
	_launch_fundamentals_btn.custom_minimum_size = Vector2(228, 36)
	UiThemeFactory.style_button_colors(
		_launch_fundamentals_btn,
		UiThemeFactory.COL_CYAN,
		Color(0.06, 0.16, 0.24, 0.94),
		UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY,
		1
	)
	_launch_fundamentals_btn.pressed.connect(_on_launch_fundamentals_pressed)
	_moves_footer.add_child(_launch_fundamentals_btn)

	_launch_drill_btn = Button.new()
	_launch_drill_btn.name = "LaunchComboDrillBtn"
	_launch_drill_btn.text = tr("DOSSIER_TRY_COMBO_DRILL")
	_launch_drill_btn.focus_mode = Control.FOCUS_ALL
	_launch_drill_btn.custom_minimum_size = Vector2(260, 36)
	UiThemeFactory.style_button_colors(
		_launch_drill_btn,
		UiThemeFactory.COL_ACCENT,
		Color(0.08, 0.24, 0.14, 0.94),
		UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY,
		1
	)
	_launch_drill_btn.pressed.connect(_on_launch_drill_pressed)
	_moves_footer.add_child(_launch_drill_btn)


func _mount_dreamcore_monitor() -> void:
	# Sullo sfondo destro dietro il fighter, fuori dalla sagoma e dai controlli 2D.
	DiegeticVideoMonitor.mount(
		_sub_viewport,
		"BunkerDreamcoreMonitor",
		"res://assets/video/monitors/bunker_dreamcore_feed.ogv",
		"ARCHIVE // DREAMCORE FEED",
		Vector2(2.4, 1.35),
		UiThemeFactory.COL_CYAN,
		Vector3(2.25, 1.25, -2.35),
		Vector3(0.0, -0.35, 0.0)
	)


func _load_fighter_preview(fighter_id: String) -> void:
	_clear_preview_rig()
	if _rig_pivot == null:
		return
	var rig: Node3D = CharacterModelBuilder.build_character(fighter_id, "")
	if rig == null:
		return
	_preview_rig = rig
	_anim_time = 0.0
	_rig_pivot.add_child(_preview_rig)
	_rig_pivot.rotation.y = _yaw_rad
	CharacterModelBuilder.animate_rig(_preview_rig, "idle", 0.0, _current_idle_style, 0.5, 0.016)


func _clear_preview_rig() -> void:
	if _preview_rig != null and is_instance_valid(_preview_rig):
		if _preview_rig.get_parent() != null:
			_preview_rig.get_parent().remove_child(_preview_rig)
		_preview_rig.queue_free()
	_preview_rig = null


func _apply_preview_camera_transform() -> void:
	if _preview_cam == null:
		return
	_preview_cam.position = Vector3(0.0, CAM_TARGET.y + CAM_HEIGHT_OFFSET, _cam_dist)
	_preview_cam.look_at(CAM_TARGET, Vector3.UP)


func _populate_active_tab() -> void:
	if _tab_body == null:
		return
	_move_row_buttons.clear()
	_move_input_labels.clear()
	_move_raw_notations.clear()
	_move_names.clear()
	_clear_children(_tab_body)

	if _current_slot_is_classified:
		if _moves_footer != null:
			_moves_footer.visible = false
		if _launch_drill_btn != null:
			_launch_drill_btn.disabled = true
		_refresh_fundamentals_button_state()
		_build_classified_panel(_tab_body)
		return

	if _moves_footer != null:
		_moves_footer.visible = (_current_tab == TAB_MOVES)

	match _current_tab:
		TAB_LORE:
			_build_tab_lore(_tab_body)
		TAB_STATS:
			_build_tab_stats(_tab_body)
		TAB_MOVES:
			_build_tab_moves(_tab_body)
		_:
			_build_tab_lore(_tab_body)
	_wire_focus_neighbors()


func _wire_focus_neighbors() -> void:
	var active_slots: Array[Control] = []
	for slot: Dictionary in ROSTER_SLOTS:
		if bool(slot.get("classified", false)):
			continue
		var sid: String = str(slot.get("id", ""))
		var btn: Button = _slot_buttons.get(sid, null) as Button
		if btn != null and is_instance_valid(btn):
			active_slots.append(btn)

	UiFocusManager.wire_grid_neighbors(active_slots, 2, false, false)
	UiFocusManager.wire_horizontal_chain(_cam_buttons, false)
	UiFocusManager.wire_horizontal_chain(_tab_buttons, false)

	var active_tab_btn: Control = null
	if not _tab_buttons.is_empty():
		active_tab_btn = _tab_buttons[clampi(_current_tab, 0, _tab_buttons.size() - 1)]

	var selected_slot_btn: Control = _slot_buttons.get(_current_fighter_id, null) as Control
	if selected_slot_btn == null or not active_slots.has(selected_slot_btn):
		selected_slot_btn = active_slots[0] if not active_slots.is_empty() else null

	# Top row of active roster links up to Close button; right edge links to active tab
	for i: int in range(active_slots.size()):
		var slot_ctrl: Control = active_slots[i]
		if i < 2 and _close_btn != null and is_instance_valid(_close_btn):
			UiFocusManager.set_neighbor(slot_ctrl, SIDE_TOP, _close_btn)
		var is_right_edge: bool = (i % 2 == 1) or (i == active_slots.size() - 1)
		if is_right_edge and active_tab_btn != null:
			UiFocusManager.set_neighbor(slot_ctrl, SIDE_RIGHT, active_tab_btn)

	if _close_btn != null and is_instance_valid(_close_btn):
		if not active_slots.is_empty():
			UiFocusManager.set_neighbor(_close_btn, SIDE_LEFT, active_slots[0])
		if not _cam_buttons.is_empty():
			UiFocusManager.link_vertical([_close_btn], _cam_buttons)
			UiFocusManager.link_vertical(_cam_buttons, _tab_buttons)
		elif not _tab_buttons.is_empty():
			UiFocusManager.link_vertical([_close_btn], _tab_buttons)

	if selected_slot_btn != null:
		if not _cam_buttons.is_empty():
			UiFocusManager.set_neighbor(_cam_buttons[0], SIDE_LEFT, selected_slot_btn)
		if not _tab_buttons.is_empty():
			UiFocusManager.set_neighbor(_tab_buttons[0], SIDE_LEFT, selected_slot_btn)

	if _current_tab == TAB_MOVES and not _move_row_buttons.is_empty():
		UiFocusManager.wire_vertical_chain(_move_row_buttons, false)
		for tab_b: Button in _tab_buttons:
			UiFocusManager.set_neighbor(tab_b, SIDE_BOTTOM, _move_row_buttons[0])
		if active_tab_btn != null:
			UiFocusManager.set_neighbor(_move_row_buttons[0], SIDE_TOP, active_tab_btn)
		if selected_slot_btn != null:
			for mv_b: Button in _move_row_buttons:
				UiFocusManager.set_neighbor(mv_b, SIDE_LEFT, selected_slot_btn)
		var footer_btns: Array[Control] = []
		if (
			_launch_fundamentals_btn != null
			and is_instance_valid(_launch_fundamentals_btn)
			and _launch_fundamentals_btn.visible
			and not _launch_fundamentals_btn.disabled
		):
			footer_btns.append(_launch_fundamentals_btn)
		if (
			_launch_drill_btn != null
			and is_instance_valid(_launch_drill_btn)
			and _launch_drill_btn.visible
			and not _launch_drill_btn.disabled
		):
			footer_btns.append(_launch_drill_btn)
		if not footer_btns.is_empty():
			UiFocusManager.wire_horizontal_chain(footer_btns, false)
			UiFocusManager.link_vertical([_move_row_buttons[_move_row_buttons.size() - 1]], footer_btns)
			if selected_slot_btn != null:
				UiFocusManager.set_neighbor(footer_btns[0], SIDE_LEFT, selected_slot_btn)
	else:
		for tab_b: Button in _tab_buttons:
			UiFocusManager.set_neighbor(tab_b, SIDE_BOTTOM, null)


func _build_classified_panel(parent: VBoxContainer) -> void:
	var slot_info: Dictionary = _find_slot_by_id(_current_fighter_id)
	var panel := UiThemeFactory.make_dossier_panel(UiThemeFactory.COL_DOSSIER_STAMP_RED)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)

	var vb := UiThemeFactory.make_vbox(8)
	panel.add_child(vb)

	var stamp := UiThemeFactory.make_dossier_stamp_badge(
		tr("DOSSIER_CLASSIFIED_TITLE"), UiThemeFactory.COL_DOSSIER_STAMP_RED
	)
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(stamp)

	var desc := (
		UiThemeFactory
		. make_label(
			(
				tr("DOSSIER_CLASSIFIED_DESC")
				% [
					str(slot_info.get("num", "??")),
					str(slot_info.get("uid", "REDACTED")),
				]
			),
			"label",
			UiThemeFactory.COL_DOSSIER_PAPER
		)
	)
	vb.add_child(desc)


func _build_tab_lore(parent: VBoxContainer) -> void:
	var ch_info: Dictionary = GameDatabase.get_character(_current_fighter_id)
	var slot_info: Dictionary = _find_slot_by_id(_current_fighter_id)
	var uid_str: String = str(ch_info.get("character_uid", slot_info.get("uid", tr("COMMON_NA"))))
	var name_str: String = str(ch_info.get("name", slot_info.get("name", _current_fighter_id)))
	var role_str: String = _normalize_style_text(str(ch_info.get("role", tr("DOSSIER_DEFAULT_ROLE"))))
	var arch_str: String = _normalize_style_text(str(ch_info.get("archetype", tr("COMMON_NA"))))
	var bio_str: String = _normalize_style_text(str(ch_info.get("bio", tr("DOSSIER_NO_NOTES"))))
	var note_str: String = _normalize_style_text(str(ch_info.get("ability_name", "")))

	var info_grid := UiThemeFactory.make_grid(2, 8, 6)
	info_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(info_grid)

	info_grid.add_child(_make_kv_tile(tr("DOSSIER_FIELD_FIGHTER_NAME"), name_str, _current_accent))
	info_grid.add_child(_make_kv_tile(tr("DOSSIER_FIELD_ARCHIVE_UID"), uid_str, UiThemeFactory.COL_CYAN))
	info_grid.add_child(_make_kv_tile(tr("DOSSIER_FIELD_ROLE"), role_str, UiThemeFactory.COL_DOSSIER_MANILA))
	info_grid.add_child(_make_kv_tile(tr("DOSSIER_FIELD_ARCHETYPE"), arch_str, UiThemeFactory.COL_DOSSIER_POST_IT))

	var bio_panel := UiThemeFactory.make_dossier_panel(_current_accent)
	bio_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(bio_panel)

	var bio_vb := UiThemeFactory.make_vbox(4)
	bio_panel.add_child(bio_vb)

	var bio_hdr := UiThemeFactory.make_label(tr("DOSSIER_SECTION_NOTES"), "caption", UiThemeFactory.COL_DOSSIER_MANILA)
	bio_vb.add_child(bio_hdr)

	var bio_lbl := UiThemeFactory.make_label(
		bio_str + (("\n" + (tr("DOSSIER_TACTICAL_NOTE") % note_str)) if not note_str.is_empty() else ""),
		"label",
		UiThemeFactory.COL_DOSSIER_PAPER
	)
	bio_vb.add_child(bio_lbl)

	# Stili di combattimento normalizzati
	var styles_raw: Variant = ch_info.get("fighting_styles", [])
	if styles_raw is Array and not (styles_raw as Array).is_empty():
		var styles_hdr := UiThemeFactory.make_label(
			tr("DOSSIER_SECTION_STYLES"), "caption", UiThemeFactory.COL_DOSSIER_MANILA
		)
		parent.add_child(styles_hdr)

		var flow := UiThemeFactory.make_hflow(6, 6)
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(flow)

		for st_v: Variant in styles_raw as Array:
			var clean_style: String = _normalize_style_text(str(st_v))
			flow.add_child(UiThemeFactory.make_dossier_tag(clean_style, _current_accent))


func _build_tab_stats(parent: VBoxContainer) -> void:
	var ch_info: Dictionary = GameDatabase.get_character(_current_fighter_id)
	var fd: FighterData = CombatDatabase.get_fighter_data(_current_fighter_id)
	var stats_dict: Dictionary = ch_info.get("stats", {}) if ch_info.get("stats", {}) is Dictionary else {}
	var atk_val: int = int(fd.atk_stat) if fd != null else int(stats_dict.get("atk", 3))
	var def_val: int = int(fd.def_stat) if fd != null else int(stats_dict.get("def", 3))
	var st_val: int = int(stats_dict.get("st", fd.vel_stat if fd != null else 3))

	var max_hp: int = int(fd.max_hp) if fd != null else 1000
	var max_sp: int = int(fd.max_sp) if fd != null else 100
	var max_jp: int = int(fd.max_jp) if fd != null else 100

	var trials_done: int = 0
	if has_node("/root/GameState"):
		trials_done = GameState.get_fighter_trials_completed_count(_current_fighter_id)

	var bars_panel := UiThemeFactory.make_dossier_panel(_current_accent)
	bars_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(bars_panel)

	var bars_vb := UiThemeFactory.make_vbox(6)
	bars_panel.add_child(bars_vb)

	bars_vb.add_child(_make_stat_bar_row("ATK", atk_val, 5, UiThemeFactory.COL_DOSSIER_STAMP_RED))
	bars_vb.add_child(_make_stat_bar_row("DEF", def_val, 5, UiThemeFactory.COL_CYAN))
	bars_vb.add_child(_make_stat_bar_row("ST / VEL", st_val, 5, UiThemeFactory.COL_ACCENT))

	var res_grid := UiThemeFactory.make_grid(2, 8, 6)
	res_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(res_grid)

	res_grid.add_child(
		_make_kv_tile(
			tr("DOSSIER_FIELD_COMBAT_RESOURCES"),
			"%d HP / %d SP / %d JP" % [max_hp, max_sp, max_jp],
			UiThemeFactory.COL_ACCENT
		)
	)
	res_grid.add_child(
		_make_kv_tile(
			tr("DOSSIER_FIELD_TRIALS_STATUS"),
			tr("DOSSIER_TRIALS_COMPLETED_FMT") % [trials_done, MOVES_PER_FIGHTER],
			UiThemeFactory.COL_CYAN
		)
	)
	res_grid.add_child(
		_make_kv_tile(
			tr("DOSSIER_FIELD_SIGNATURE_MOVE"),
			_normalize_style_text(str(ch_info.get("signature_move", tr("COMMON_NA")))),
			UiThemeFactory.COL_DOSSIER_POST_IT
		)
	)

	var forms_raw: Variant = ch_info.get("alternate_forms", [])
	var forms_text: String = tr("DOSSIER_NO_ALT_FORMS")
	if forms_raw is Array and not (forms_raw as Array).is_empty():
		var f_names: PackedStringArray = PackedStringArray()
		for fm_v: Variant in forms_raw as Array:
			if fm_v is Dictionary:
				f_names.append(_normalize_style_text(str((fm_v as Dictionary).get("name", ""))))
		forms_text = ", ".join(f_names)
	res_grid.add_child(_make_kv_tile(tr("DOSSIER_FIELD_ALT_FORMS"), forms_text, UiThemeFactory.COL_DOSSIER_MANILA))


func _build_tab_moves(parent: VBoxContainer) -> void:
	if _current_moves_cache.is_empty():
		_current_moves_cache = _extract_moves_list(_current_fighter_id)

	var count: int = _current_moves_cache.size()
	for i: int in range(count):
		var mv: Dictionary = _current_moves_cache[i]
		var mv_id: String = str(mv.get("move_id", ""))
		var mv_name: String = tr(str(mv.get("name", tr("DOSSIER_DEFAULT_MOVE_FMT") % (i + 1))))
		var raw_input: String = str(mv.get("input_notation", ""))
		var startup_f: int = int(mv.get("startup_frames", 0))
		var active_f: int = int(mv.get("active_frames", 0))
		var recovery_f: int = int(mv.get("recovery_frames", 0))
		var sp_cost: int = int(roundf(float(mv.get("sp_cost", 0.0))))
		var jp_cost: int = int(roundf(float(mv.get("jp_cost", 0.0))))
		var is_done: bool = false
		if has_node("/root/GameState"):
			is_done = GameState.is_combo_trial_completed(_current_fighter_id, i, mv_id)

		var row_btn := Button.new()
		row_btn.name = "MoveRow_%02d" % (i + 1)
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row_min_h: float = maxf(38.0, float(UiThemeFactory.scaled_font_size(UiThemeFactory.FONT_LABEL)) * 2.75)
		row_btn.custom_minimum_size = Vector2(0, row_min_h)
		row_btn.focus_mode = Control.FOCUS_ALL
		row_btn.pressed.connect(_on_move_row_selected.bind(i))

		var row_hb := UiThemeFactory.make_hbox(8)
		row_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row_hb.offset_left = 8.0
		row_hb.offset_right = -8.0
		row_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_btn.add_child(row_hb)

		var idx_lbl := UiThemeFactory.make_label("#%02d" % (i + 1), "caption", UiThemeFactory.COL_MUTED)
		idx_lbl.custom_minimum_size = Vector2(36, 0)
		idx_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(idx_lbl)

		var name_lbl := UiThemeFactory.make_label(mv_name, "label", UiThemeFactory.COL_TEXT)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.size_flags_stretch_ratio = 1.25
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(name_lbl)

		var formatted_input: String = _format_input_tokens(raw_input)
		var input_lbl := UiThemeFactory.make_label(formatted_input, "caption", UiThemeFactory.COL_CYAN)
		input_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input_lbl.size_flags_stretch_ratio = 1.15
		input_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(input_lbl)

		var frame_lbl := UiThemeFactory.make_label(
			"S%d/A%d/R%d" % [startup_f, active_f, recovery_f], "caption", UiThemeFactory.COL_DOSSIER_MANILA
		)
		frame_lbl.custom_minimum_size = Vector2(96, 0)
		frame_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		frame_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(frame_lbl)

		var cost_text: String = "-"
		if sp_cost > 0 and jp_cost > 0:
			cost_text = "%dSP/%dJP" % [sp_cost, jp_cost]
		elif sp_cost > 0:
			cost_text = "%dSP" % sp_cost
		elif jp_cost > 0:
			cost_text = "%dJP" % jp_cost
		var cost_lbl := UiThemeFactory.make_label(
			cost_text, "caption", UiThemeFactory.COL_DOSSIER_POST_IT if cost_text != "-" else UiThemeFactory.COL_MUTED
		)
		cost_lbl.custom_minimum_size = Vector2(64, 0)
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(cost_lbl)

		var badge_lbl := UiThemeFactory.make_label(
			"✓" if is_done else "·", "label", UiThemeFactory.COL_ACCENT if is_done else UiThemeFactory.COL_MUTED
		)
		badge_lbl.custom_minimum_size = Vector2(24, 0)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(badge_lbl)

		var move_a11y: String = _format_move_row_accessible_name(
			i + 1, mv_name, formatted_input, startup_f, active_f, recovery_f, cost_text, is_done
		)
		UiThemeFactory.set_accessible_label(row_btn, move_a11y, "", move_a11y)

		parent.add_child(row_btn)
		_move_row_buttons.append(row_btn)
		_move_input_labels.append(input_lbl)
		_move_raw_notations.append(raw_input)
		_move_names.append(mv_name)

	_selected_move_index = clampi(_selected_move_index, 0, maxi(0, _move_row_buttons.size() - 1))
	_refresh_move_row_highlights()


func _format_move_row_accessible_name(
	index_one_based: int,
	mv_name: String,
	formatted_input: String,
	startup_f: int,
	active_f: int,
	recovery_f: int,
	cost_text: String,
	is_done: bool
) -> String:
	var cost_desc: String = "nessun costo" if cost_text == "-" else cost_text
	var status_desc: String = "completata" if is_done else "non completata"
	return (
		"Mossa %02d: %s, comando %s, frame avvio %d attivi %d recupero %d, costo %s, stato %s"
		% [
			index_one_based,
			mv_name,
			formatted_input,
			startup_f,
			active_f,
			recovery_f,
			cost_desc,
			status_desc,
		]
	)


func _extract_moves_list(fighter_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var fd: FighterData = CombatDatabase.get_fighter_data(fighter_id)
	if fd != null and not fd.moves.is_empty():
		for mv: MoveData in fd.moves:
			if mv != null:
				out.append(mv.to_dict())
	else:
		var ms: Dictionary = CombatDatabase.get_moveset(fighter_id)
		var fallback_moves: Variant = ms.get("moves_15", [])
		if fallback_moves is Array:
			for mv_v: Variant in fallback_moves as Array:
				if mv_v is MoveData:
					out.append((mv_v as MoveData).to_dict())
				elif mv_v is Dictionary:
					out.append((mv_v as Dictionary).duplicate())
	return out


func _make_kv_tile(title: String, value: String, accent: Color) -> PanelContainer:
	var panel := UiThemeFactory.make_dossier_panel(accent)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := UiThemeFactory.make_vbox(2)
	panel.add_child(vb)

	var t_lbl := UiThemeFactory.make_label(title, "caption", UiThemeFactory.COL_DOSSIER_MANILA)
	vb.add_child(t_lbl)

	var v_lbl := UiThemeFactory.make_label(value, "label", accent.lightened(0.22))
	vb.add_child(v_lbl)
	return panel


func _make_stat_bar_row(label_text: String, val: int, max_val: int, color: Color) -> HBoxContainer:
	var row := UiThemeFactory.make_hbox(10)

	var lbl := UiThemeFactory.make_label(label_text, "label", UiThemeFactory.COL_DOSSIER_MANILA)
	lbl.custom_minimum_size = Vector2(88, 0)
	row.add_child(lbl)

	var bar := UiThemeFactory.SegmentedBar.new(max_val, color, Vector2(180, 12))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.ratio = clampf(float(val) / float(maxi(1, max_val)), 0.0, 1.0)
	bar.set_accessible_value(label_text, "%d su %d" % [val, max_val])
	row.add_child(bar)

	var num_lbl := UiThemeFactory.make_label("%d / %d" % [val, max_val], "label", color.lightened(0.2))
	num_lbl.custom_minimum_size = Vector2(54, 0)
	num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(num_lbl)
	UiThemeFactory.link_labeled_by(bar, [lbl])
	UiThemeFactory.link_described_by(bar, [num_lbl])
	return row


func _refresh_slot_highlights() -> void:
	for sid_v: Variant in _slot_buttons.keys():
		var sid: String = str(sid_v)
		var btn: Button = _slot_buttons[sid] as Button
		if btn == null:
			continue
		var is_sel: bool = sid == _current_fighter_id
		var is_cls: bool = sid.begins_with("CLASSIFIED")
		var accent: Color = UiThemeFactory.COL_DOSSIER_STAMP_RED if is_cls else _current_accent
		if is_sel:
			UiThemeFactory.style_button_colors(
				btn,
				accent,
				Color(accent.r, accent.g, accent.b, 0.28).lerp(UiThemeFactory.COL_CRT_BG, 0.72),
				UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else accent.lightened(0.35),
				2
			)
			UiThemeFactory.apply_toggle_button_state(
				btn,
				true,
				btn.get_theme_stylebox("normal") if btn.has_theme_stylebox_override("normal") else null,
				btn.get_theme_color("font_color") if btn.has_theme_color_override("font_color") else null
			)
		elif is_cls:
			UiThemeFactory.style_button_colors(
				btn,
				UiThemeFactory.COL_DOSSIER_STAMP_RED,
				Color(0.14, 0.04, 0.04, 0.96),
				UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_DOSSIER_PAPER,
				1
			)
			UiThemeFactory.apply_toggle_button_state(
				btn,
				false,
				null,
				null,
				btn.get_theme_stylebox("normal") if btn.has_theme_stylebox_override("normal") else null,
				btn.get_theme_color("font_color") if btn.has_theme_color_override("font_color") else null
			)
		else:
			UiThemeFactory.apply_toggle_button_state(btn, false)


func _refresh_tab_highlights() -> void:
	for i: int in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		if btn == null:
			continue
		var is_sel: bool = i == _current_tab
		UiThemeFactory.style_tab_button(btn, is_sel, _current_accent)
		var sb: StyleBox = btn.get_theme_stylebox("normal") if btn.has_theme_stylebox_override("normal") else null
		var fc: Variant = btn.get_theme_color("font_color") if btn.has_theme_color_override("font_color") else null
		if is_sel:
			UiThemeFactory.apply_toggle_button_state(btn, true, sb, fc)
		else:
			UiThemeFactory.apply_toggle_button_state(btn, false, null, null, sb, fc)


func _refresh_move_row_highlights() -> void:
	for i: int in range(_move_row_buttons.size()):
		var btn: Button = _move_row_buttons[i]
		if btn == null:
			continue
		var is_sel: bool = i == _selected_move_index
		if is_sel:
			UiThemeFactory.style_button_colors(
				btn,
				_current_accent,
				Color(_current_accent.r, _current_accent.g, _current_accent.b, 0.24),
				Color(-1, -1, -1, -1),
				2
			)
			UiThemeFactory.apply_toggle_button_state(
				btn, true, btn.get_theme_stylebox("normal") if btn.has_theme_stylebox_override("normal") else null
			)
		else:
			UiThemeFactory.apply_toggle_button_state(btn, false)

	if _selected_move_lbl != null:
		if _selected_move_index >= 0 and _selected_move_index < _move_names.size():
			_selected_move_lbl.text = (
				tr("DOSSIER_SELECTED_MOVE_FMT") % [_selected_move_index + 1, _move_names[_selected_move_index]]
			)
		else:
			_selected_move_lbl.text = tr("DOSSIER_NO_MOVE_SELECTED")

	if _launch_drill_btn != null:
		_launch_drill_btn.disabled = (_current_slot_is_classified or _move_row_buttons.is_empty())
	_refresh_fundamentals_button_state()


func _refresh_fundamentals_button_state() -> void:
	if _launch_fundamentals_btn == null:
		return
	_launch_fundamentals_btn.disabled = (_current_slot_is_classified or _move_row_buttons.is_empty())
	var certified: bool = false
	if (
		not _current_slot_is_classified
		and has_node("/root/GameState")
		and GameState.has_method("is_training_playlist_certified")
	):
		certified = bool(
			GameState.call(
				"is_training_playlist_certified", _current_fighter_id, TrainingComboDrill.DEFAULT_PLAYLIST_ID
			)
		)
	var base_lbl: String = tr("DOSSIER_COMBAT_FUNDAMENTALS")
	_launch_fundamentals_btn.text = ("✓ " + base_lbl) if certified else base_lbl


func _refresh_total_trials_header() -> void:
	if _trials_total_lbl == null:
		return
	var done: int = 0
	if has_node("/root/GameState"):
		done = GameState.get_total_trials_completed_count()
	_trials_total_lbl.text = tr("DOSSIER_COMBO_TRIALS_HEADER") % [done, ACTIVE_FIGHTER_COUNT * MOVES_PER_FIGHTER]


func _normalize_style_text(raw: String) -> String:
	var s: String = raw
	s = s.replace("Booshido", "Bushido")
	s = s.replace("booshido", "bushido")
	s = s.replace("Boshido", "Bushido")
	s = s.replace("boshido", "bushido")
	s = s.replace("Aglie", "Agile")
	s = s.replace("aglie", "agile")
	return s


func _format_input_tokens(raw_notation: String) -> String:
	if raw_notation.is_empty():
		return "-"
	if has_node("/root/InputPromptManager"):
		return str(get_node("/root/InputPromptManager").call("format_tokens", raw_notation))
	return raw_notation


func _record_fighter_examined(fighter_id: String) -> void:
	if has_node("/root/GameState"):
		GameState.mark_bunker_file_examined(fighter_id)


func _find_slot_by_id(fighter_id: String) -> Dictionary:
	var clean: String = fighter_id.strip_edges()
	var lower: String = clean.to_lower()
	for slot: Dictionary in ROSTER_SLOTS:
		var sid: String = str(slot.get("id", ""))
		if sid == clean or sid.to_lower() == lower:
			return slot
	return {}


func _clear_children(container: Node) -> void:
	if container == null:
		return
	var children: Array[Node] = container.get_children()
	for ch: Node in children:
		container.remove_child(ch)
		ch.queue_free()


func _play_sfx(sfx_name: String) -> void:
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx(sfx_name)


# --- Callbacks ---


func _on_slot_pressed(slot_id: String) -> void:
	_play_sfx("ui_beep")
	select_fighter(slot_id)


func _on_tab_pressed(tab_idx: int) -> void:
	_play_sfx("ui_beep")
	select_tab(tab_idx)


func _on_move_row_selected(move_idx: int) -> void:
	_selected_move_index = clampi(move_idx, 0, maxi(0, _move_row_buttons.size() - 1))
	_play_sfx("ui_beep")
	_refresh_move_row_highlights()


func _on_launch_fundamentals_pressed() -> void:
	if _current_slot_is_classified:
		return
	launch_fundamentals_playlist(_current_fighter_id)


func _on_launch_drill_pressed() -> void:
	if _current_slot_is_classified:
		return
	launch_combo_drill(_current_fighter_id, _selected_move_index)


func _on_rotate_left_pressed() -> void:
	rotate_preview_yaw(-YAW_BUTTON_STEP)


func _on_rotate_right_pressed() -> void:
	rotate_preview_yaw(YAW_BUTTON_STEP)


func _on_zoom_in_pressed() -> void:
	zoom_preview(-ZOOM_STEP)


func _on_zoom_out_pressed() -> void:
	zoom_preview(ZOOM_STEP)


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging_preview = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_preview(-ZOOM_STEP)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_preview(ZOOM_STEP)
	elif event is InputEventMouseMotion and _is_dragging_preview:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		rotate_preview_yaw(mm.relative.x * YAW_DRAG_SENSITIVITY)


func _on_input_device_changed(_device_name: String) -> void:
	var count: int = mini(_move_input_labels.size(), _move_raw_notations.size())
	for i: int in range(count):
		var formatted_input: String = _format_input_tokens(_move_raw_notations[i])
		var lbl: Label = _move_input_labels[i]
		if lbl != null and is_instance_valid(lbl):
			lbl.text = formatted_input
		if i < _move_row_buttons.size() and i < _current_moves_cache.size():
			var row_btn: Button = _move_row_buttons[i]
			if row_btn != null and is_instance_valid(row_btn):
				var mv: Dictionary = _current_moves_cache[i]
				var mv_id: String = str(mv.get("move_id", ""))
				var mv_name: String = str(mv.get("name", "Mossa %02d" % (i + 1)))
				var startup_f: int = int(mv.get("startup_frames", 0))
				var active_f: int = int(mv.get("active_frames", 0))
				var recovery_f: int = int(mv.get("recovery_frames", 0))
				var sp_cost: int = int(roundf(float(mv.get("sp_cost", 0.0))))
				var jp_cost: int = int(roundf(float(mv.get("jp_cost", 0.0))))
				var cost_text: String = "-"
				if sp_cost > 0 and jp_cost > 0:
					cost_text = "%dSP/%dJP" % [sp_cost, jp_cost]
				elif sp_cost > 0:
					cost_text = "%dSP" % sp_cost
				elif jp_cost > 0:
					cost_text = "%dJP" % jp_cost
				var is_done: bool = false
				if has_node("/root/GameState"):
					is_done = GameState.is_combo_trial_completed(_current_fighter_id, i, mv_id)
				var move_a11y: String = _format_move_row_accessible_name(
					i + 1, mv_name, formatted_input, startup_f, active_f, recovery_f, cost_text, is_done
				)
				UiThemeFactory.set_accessible_label(row_btn, move_a11y, "", move_a11y)
