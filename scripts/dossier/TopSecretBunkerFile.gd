class_name TopSecretBunkerFile
extends Control

## Stanza investigativa Top Secret Bunker File — Archivio 16 slot fighter,
## viewport 3D interattivo (yaw 360° + zoom), 3 tab dossier e lancio diretto
## della modalità Allenamento Combo Drill.

signal overlay_closed

const ARENA_SCENE_PATH: String = "res://scenes/tournament/tournament_arena.tscn"
const DOSSIER_SCENE_PATH: String = "res://scenes/dossier/TopSecretBunkerFile.tscn"
const DIEGETIC_MONITOR_SCENE_PATH: String = "res://scenes/props/DiegeticVideoMonitor.tscn"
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
	"Fascicolo & Lore",
	"Statistiche & Dinamiche",
	"Lista 15 Mosse",
]

var _overlay_mode: bool = false
var _current_fighter_id: String = "nastysean"
var _current_slot_is_classified: bool = false
var _current_tab: int = TAB_LORE
var _selected_move_index: int = 0
var _current_idle_style: String = "boxer"
var _current_accent: Color = Color("#34d97b")

# Viewport 3D state
var _cam_dist: float = CAM_DIST_DEFAULT
var _yaw_rad: float = PI
var _is_dragging_preview: bool = false
var _anim_time: float = 0.0
var _joy_axis_x: float = 0.0
var _joy_motion_axis_x: float = 0.0
var _joy_motion_device_id: int = -1

# UI references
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
var _launch_drill_btn: Button = null
var _move_row_buttons: Array[Button] = []
var _move_input_labels: Array[Label] = []
var _move_raw_notations: Array[String] = []
var _move_names: Array[String] = []
var _current_moves_cache: Array[Dictionary] = []

var _input_prompt_cb: Callable = Callable()
var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	if theme == null:
		theme = UiThemeFactory.create_terminal_theme()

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
	if has_node("/root/InputPromptManager"):
		var ipm: Node = get_node("/root/InputPromptManager")
		if _input_prompt_cb.is_valid() and ipm.is_connected("input_device_changed", _input_prompt_cb):
			ipm.disconnect("input_device_changed", _input_prompt_cb)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_settings := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_settings):
			gs.disconnect("settings_changed", cb_settings)
	if _preview_rig != null and is_instance_valid(_preview_rig):
		_preview_rig.queue_free()
		_preview_rig = null


func _connect_signals() -> void:
	if not visibility_changed.is_connected(_sync_sub_viewport_state):
		visibility_changed.connect(_sync_sub_viewport_state)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_settings := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb_settings):
			gs.connect("settings_changed", cb_settings)
	if has_node("/root/InputPromptManager"):
		var ipm: Node = get_node("/root/InputPromptManager")
		_input_prompt_cb = Callable(self, "_on_input_device_changed")
		if not ipm.is_connected("input_device_changed", _input_prompt_cb):
			ipm.connect("input_device_changed", _input_prompt_cb)


func _on_settings_changed() -> void:
	theme = UiThemeFactory.create_terminal_theme()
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
	var mon: DiegeticVideoMonitor = _sub_viewport.get_node_or_null("BunkerDreamcoreMonitor") as DiegeticVideoMonitor if _sub_viewport != null else null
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
		_current_accent = UiThemeFactory.COL_DANGER
		_clear_preview_rig()
		if _preview_badge_lbl != null:
			_preview_badge_lbl.text = "SLOT %s // CLASSIFIED" % str(slot_info.get("num", "??"))
			_preview_badge_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
		if _preview_status_lbl != null:
			_preview_status_lbl.text = "ACCESSO NEGATO // FILE SIGILLATO"
			_preview_status_lbl.visible = true
	else:
		var ch_info: Dictionary = GameDatabase.get_character(target_id)
		var accent_v: Variant = ch_info.get("accent_color", UiThemeFactory.COL_ACCENT)
		_current_accent = accent_v as Color if accent_v is Color else UiThemeFactory.COL_ACCENT

		var moveset: Dictionary = CombatDatabase.get_moveset(target_id)
		_current_idle_style = str(moveset.get("idle_style", "boxer"))
		_load_fighter_preview(target_id)

		if _preview_badge_lbl != null:
			_preview_badge_lbl.text = "%s  •  UID %s" % [
				str(slot_info.get("name", target_id.to_upper())),
				str(slot_info.get("uid", "N/D")),
			]
			_preview_badge_lbl.add_theme_color_override("font_color", _current_accent.lightened(0.22))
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
	var has_rig: bool = (_preview_rig != null and is_instance_valid(_preview_rig))
	return {
		"fighter_id": _current_fighter_id,
		"classified": _current_slot_is_classified,
		"tab": _current_tab,
		"yaw_rad": _yaw_rad,
		"cam_dist": _cam_dist,
		"has_rig": has_rig,
		"selected_move_index": _selected_move_index,
	}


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
			"combo_drill": {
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
				get_node("/root/EventBus").call("emit_scene_load_failed", ARENA_SCENE_PATH, reason, {
					"show_progress": true,
					"source": "TopSecretBunkerFile",
					"error_code": int(direct_err),
				})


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
	bg.color = Color(0.018, 0.025, 0.042, 0.90)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var margin := MarginContainer.new()
	margin.name = "RootMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.name = "RootVBox"
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	# Header compatto
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN)
	)
	root_vbox.add_child(header_panel)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	header_panel.add_child(header_row)

	var title_lbl := Label.new()
	title_lbl.name = "HeaderTitle"
	title_lbl.text = "TOP SECRET BUNKER FILE — ARCHIVIO FIGHTER"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(title_lbl, 19, UiThemeFactory.COL_CYAN, 4)
	header_row.add_child(title_lbl)

	var trials_pill := PanelContainer.new()
	trials_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trials_pill.add_theme_stylebox_override(
		"panel",
		UiThemeFactory.make_capsule_chip_style(
			Color(UiThemeFactory.COL_ACCENT.r, UiThemeFactory.COL_ACCENT.g, UiThemeFactory.COL_ACCENT.b, 0.16),
			Color(UiThemeFactory.COL_ACCENT.r, UiThemeFactory.COL_ACCENT.g, UiThemeFactory.COL_ACCENT.b, 0.55)
		)
	)
	header_row.add_child(trials_pill)

	_trials_total_lbl = Label.new()
	_trials_total_lbl.name = "TrialsTotalLabel"
	_trials_total_lbl.text = "PROVE COMBO: 0 / 105"
	_trials_total_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_trials_total_lbl)
	_trials_total_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT.lightened(0.25))
	trials_pill.add_child(_trials_total_lbl)

	_close_btn = Button.new()
	_close_btn.name = "CloseDossierBtn"
	_close_btn.text = "CHIUDI [ESC]"
	_close_btn.focus_mode = Control.FOCUS_ALL
	_close_btn.custom_minimum_size = Vector2(128, 34)
	_close_btn.pressed.connect(close_dossier)
	header_row.add_child(_close_btn)

	# Corpo principale
	var body := HBoxContainer.new()
	body.name = "MainBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_vbox.add_child(body)

	# Colonna Sinistra: Griglia 16 slot (2 x 8)
	var left_panel := PanelContainer.new()
	left_panel.name = "RosterGridPanel"
	left_panel.custom_minimum_size = Vector2(316, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_DOSSIER)
	)
	body.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vbox)

	var left_hdr := Label.new()
	left_hdr.text = "FASCICOLI [07 ATTIVI / 09 CLASSIFIED]"
	left_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(left_hdr)
	left_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	left_vbox.add_child(left_hdr)

	var slot_scroll := ScrollContainer.new()
	slot_scroll.name = "SlotScroll"
	slot_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vbox.add_child(slot_scroll)

	var slot_grid := GridContainer.new()
	slot_grid.name = "SlotGrid"
	slot_grid.columns = 2
	slot_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_grid.add_theme_constant_override("h_separation", 6)
	slot_grid.add_theme_constant_override("v_separation", 6)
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
			btn.add_theme_stylebox_override(
				"normal",
				UiThemeFactory.make_button_style(UiThemeFactory.COL_DANGER, Color(0.08, 0.045, 0.06, 0.96), 1)
			)
			btn.add_theme_stylebox_override(
				"disabled",
				UiThemeFactory.make_button_style(UiThemeFactory.COL_DANGER, Color(0.08, 0.045, 0.06, 0.96), 1)
			)
			btn.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
			btn.add_theme_color_override("font_disabled_color", UiThemeFactory.COL_DOSSIER)
		else:
			btn.text = "%s  %s" % [num, sname]
			btn.pressed.connect(_on_slot_pressed.bind(sid))
		slot_grid.add_child(btn)
		_slot_buttons[sid] = btn

	# Colonna Destra: Viewport 3D + Scheda 3 Tab
	var right_col := VBoxContainer.new()
	right_col.name = "RightColumn"
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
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
	var has_tabs: bool = (first_tab != null and is_instance_valid(first_tab))
	var has_close: bool = (_close_btn != null and is_instance_valid(_close_btn))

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
	var vp_card := PanelContainer.new()
	vp_card.name = "Preview3DCard"
	vp_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_card.size_flags_stretch_ratio = 0.86
	vp_card.custom_minimum_size = Vector2(0, 220)
	vp_card.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN)
	)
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
	_sub_viewport.msaa_3d = Viewport.MSAA_DISABLED if (preset_id == "low" or preset_id == "medium") else Viewport.MSAA_2X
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
	_preview_status_lbl.text = "ACCESSO NEGATO // FILE SIGILLATO"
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
	var cam_bar := HBoxContainer.new()
	cam_bar.name = "PreviewCamControls"
	cam_bar.anchor_left = 1.0
	cam_bar.anchor_right = 1.0
	cam_bar.anchor_top = 1.0
	cam_bar.anchor_bottom = 1.0
	cam_bar.offset_left = -166.0
	cam_bar.offset_right = -6.0
	cam_bar.offset_top = -36.0
	cam_bar.offset_bottom = -4.0
	cam_bar.add_theme_constant_override("separation", 4)
	vp_overlay_root.add_child(cam_bar)

	_cam_buttons.clear()
	for cam_btn: Button in [
		_make_cam_button("RotLeftBtn", "⟲", _on_rotate_left_pressed),
		_make_cam_button("RotRightBtn", "⟳", _on_rotate_right_pressed),
		_make_cam_button("ZoomOutBtn", "−", _on_zoom_out_pressed),
		_make_cam_button("ZoomInBtn", "+", _on_zoom_in_pressed),
	]:
		cam_bar.add_child(cam_btn)
		_cam_buttons.append(cam_btn)


func _make_cam_button(btn_name: String, label_txt: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = label_txt
	btn.custom_minimum_size = Vector2(36, 30)
	btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_label(btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	btn.pressed.connect(callback)
	return btn


func _build_dossier_card(parent: VBoxContainer) -> void:
	var card := PanelContainer.new()
	card.name = "DossierCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.25
	card.custom_minimum_size = Vector2(0, 260)
	card.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT)
	)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	# Tab Bar
	var tab_bar := HBoxContainer.new()
	tab_bar.name = "DossierTabBar"
	tab_bar.add_theme_constant_override("separation", 8)
	vbox.add_child(tab_bar)

	_tab_buttons.clear()
	for i: int in range(TAB_LABELS.size()):
		var btn := Button.new()
		btn.name = "DossierTab_%d" % i
		btn.text = TAB_LABELS[i]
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

	_tab_body = VBoxContainer.new()
	_tab_body.name = "DossierTabBody"
	_tab_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_body.add_theme_constant_override("separation", 8)
	_tab_scroll.add_child(_tab_body)

	# Footer per Tab 3 (Lista 15 Mosse)
	_moves_footer = HBoxContainer.new()
	_moves_footer.name = "MovesFooter"
	_moves_footer.visible = false
	_moves_footer.add_theme_constant_override("separation", 10)
	vbox.add_child(_moves_footer)

	_selected_move_lbl = Label.new()
	_selected_move_lbl.name = "SelectedMoveLabel"
	_selected_move_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_selected_move_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_selected_move_lbl)
	_selected_move_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	_moves_footer.add_child(_selected_move_lbl)

	_launch_drill_btn = Button.new()
	_launch_drill_btn.name = "LaunchComboDrillBtn"
	_launch_drill_btn.text = "Prova questa Combo in Allenamento"
	_launch_drill_btn.focus_mode = Control.FOCUS_ALL
	_launch_drill_btn.custom_minimum_size = Vector2(260, 36)
	_launch_drill_btn.add_theme_stylebox_override(
		"normal",
		UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.10, 0.34, 0.22, 0.92), 1)
	)
	_launch_drill_btn.pressed.connect(_on_launch_drill_pressed)
	_moves_footer.add_child(_launch_drill_btn)


func _mount_dreamcore_monitor() -> void:
	if _sub_viewport == null or not ResourceLoader.exists(DIEGETIC_MONITOR_SCENE_PATH):
		return
	var packed: PackedScene = load(DIEGETIC_MONITOR_SCENE_PATH) as PackedScene
	if packed == null:
		return
	var monitor_node: Node = packed.instantiate()
	var monitor: DiegeticVideoMonitor = monitor_node as DiegeticVideoMonitor
	if monitor == null:
		monitor_node.queue_free()
		return
	monitor.name = "BunkerDreamcoreMonitor"
	monitor.video_path = "res://assets/video/monitors/bunker_dreamcore_feed.ogv"
	monitor.monitor_title = "ARCHIVE // DREAMCORE FEED"
	monitor.screen_size = Vector2(2.4, 1.35)
	monitor.accent_color = UiThemeFactory.COL_CYAN
	# Sullo sfondo destro dietro il fighter, fuori dalla sagoma e dai controlli 2D.
	monitor.position = Vector3(2.25, 1.25, -2.35)
	monitor.rotation = Vector3(0.0, -0.35, 0.0)
	_sub_viewport.add_child(monitor)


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
		if _launch_drill_btn != null and is_instance_valid(_launch_drill_btn) and _launch_drill_btn.visible and not _launch_drill_btn.disabled:
			UiFocusManager.link_vertical([_move_row_buttons[_move_row_buttons.size() - 1]], [_launch_drill_btn])
			if selected_slot_btn != null:
				UiFocusManager.set_neighbor(_launch_drill_btn, SIDE_LEFT, selected_slot_btn)
	else:
		for tab_b: Button in _tab_buttons:
			UiFocusManager.set_neighbor(tab_b, SIDE_BOTTOM, null)


func _build_classified_panel(parent: VBoxContainer) -> void:
	var slot_info: Dictionary = _find_slot_by_id(_current_fighter_id)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_DANGER, UiThemeFactory.COL_PANEL_ALT, 1)
	)
	parent.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "CLASSIFIED // ACCESSO NEGATO"
	UiThemeFactory.style_outlined_label(title, 20, UiThemeFactory.COL_DANGER, 4)
	vb.add_child(title)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.text = "Fascicolo %s (%s) sigillato dall'archivio centrale ShadowSlug. Livello di autorizzazione insufficiente in questa build." % [
		str(slot_info.get("num", "??")),
		str(slot_info.get("uid", "REDACTED")),
	]
	UiThemeFactory.apply_label(desc)
	desc.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	vb.add_child(desc)


func _build_tab_lore(parent: VBoxContainer) -> void:
	var ch_info: Dictionary = GameDatabase.get_character(_current_fighter_id)
	var slot_info: Dictionary = _find_slot_by_id(_current_fighter_id)
	var uid_str: String = str(ch_info.get("character_uid", slot_info.get("uid", "N/D")))
	var name_str: String = str(ch_info.get("name", slot_info.get("name", _current_fighter_id)))
	var role_str: String = _normalize_style_text(str(ch_info.get("role", "Combattente")))
	var arch_str: String = _normalize_style_text(str(ch_info.get("archetype", "N/D")))
	var bio_str: String = _normalize_style_text(str(ch_info.get("bio", "Nessuna nota disponibile.")))
	var note_str: String = _normalize_style_text(str(ch_info.get("ability_name", "")))

	var info_grid := GridContainer.new()
	info_grid.columns = 2
	info_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_grid.add_theme_constant_override("h_separation", 8)
	info_grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(info_grid)

	info_grid.add_child(_make_kv_tile("NOME FIGHTER", name_str, _current_accent))
	info_grid.add_child(_make_kv_tile("UID ARCHIVIO", uid_str, UiThemeFactory.COL_CYAN))
	info_grid.add_child(_make_kv_tile("RUOLO", role_str, UiThemeFactory.COL_DOSSIER))
	info_grid.add_child(_make_kv_tile("ARCHETIPO", arch_str, UiThemeFactory.COL_WARN))

	var bio_panel := PanelContainer.new()
	bio_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bio_panel.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_panel_style(_current_accent, UiThemeFactory.COL_PANEL_ALT, 1)
	)
	parent.add_child(bio_panel)

	var bio_vb := VBoxContainer.new()
	bio_vb.add_theme_constant_override("separation", 4)
	bio_panel.add_child(bio_vb)

	var bio_hdr := Label.new()
	bio_hdr.text = "DOSSIER & NOTE INVESTIGATIVE"
	bio_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(bio_hdr)
	bio_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	bio_vb.add_child(bio_hdr)

	var bio_lbl := Label.new()
	bio_lbl.text = bio_str + (("\nNota tattica: %s" % note_str) if not note_str.is_empty() else "")
	bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(bio_lbl)
	bio_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	bio_vb.add_child(bio_lbl)

	# Stili di combattimento normalizzati
	var styles_raw: Variant = ch_info.get("fighting_styles", [])
	if styles_raw is Array and not (styles_raw as Array).is_empty():
		var styles_hdr := Label.new()
		styles_hdr.text = "STILI DI COMBATTIMENTO"
		styles_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_caption(styles_hdr)
		styles_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		parent.add_child(styles_hdr)

		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		parent.add_child(flow)

		for st_v: Variant in (styles_raw as Array):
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

	var bars_panel := PanelContainer.new()
	bars_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_panel.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_panel_style(_current_accent, UiThemeFactory.COL_PANEL_ALT, 1)
	)
	parent.add_child(bars_panel)

	var bars_vb := VBoxContainer.new()
	bars_vb.add_theme_constant_override("separation", 6)
	bars_panel.add_child(bars_vb)

	bars_vb.add_child(_make_stat_bar_row("ATK", atk_val, 5, UiThemeFactory.COL_DANGER))
	bars_vb.add_child(_make_stat_bar_row("DEF", def_val, 5, UiThemeFactory.COL_CYAN))
	bars_vb.add_child(_make_stat_bar_row("ST / VEL", st_val, 5, UiThemeFactory.COL_ACCENT))

	var res_grid := GridContainer.new()
	res_grid.columns = 2
	res_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_grid.add_theme_constant_override("h_separation", 8)
	res_grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(res_grid)

	res_grid.add_child(_make_kv_tile(
		"RISORSE COMBATTIMENTO",
		"%d HP / %d SP / %d JP" % [max_hp, max_sp, max_jp],
		UiThemeFactory.COL_ACCENT
	))
	res_grid.add_child(_make_kv_tile(
		"STATO PROVE COMBO",
		"%d / %d COMPLETATE" % [trials_done, MOVES_PER_FIGHTER],
		UiThemeFactory.COL_CYAN
	))
	res_grid.add_child(_make_kv_tile(
		"MOSSA FIRMA",
		_normalize_style_text(str(ch_info.get("signature_move", "N/D"))),
		UiThemeFactory.COL_WARN
	))

	var forms_raw: Variant = ch_info.get("alternate_forms", [])
	var forms_text: String = "Nessuna forma alternativa"
	if forms_raw is Array and not (forms_raw as Array).is_empty():
		var f_names: PackedStringArray = PackedStringArray()
		for fm_v: Variant in (forms_raw as Array):
			if fm_v is Dictionary:
				f_names.append(_normalize_style_text(str((fm_v as Dictionary).get("name", ""))))
		forms_text = ", ".join(f_names)
	res_grid.add_child(_make_kv_tile("FORME ALTERNATIVE", forms_text, UiThemeFactory.COL_DOSSIER))


func _build_tab_moves(parent: VBoxContainer) -> void:
	if _current_moves_cache.is_empty():
		_current_moves_cache = _extract_moves_list(_current_fighter_id)

	var count: int = _current_moves_cache.size()
	for i: int in range(count):
		var mv: Dictionary = _current_moves_cache[i]
		var mv_id: String = str(mv.get("move_id", ""))
		var mv_name: String = str(mv.get("name", "Mossa %02d" % (i + 1)))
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

		var row_hb := HBoxContainer.new()
		row_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row_hb.offset_left = 8.0
		row_hb.offset_right = -8.0
		row_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_theme_constant_override("separation", 8)
		row_btn.add_child(row_hb)

		var idx_lbl := Label.new()
		idx_lbl.text = "#%02d" % (i + 1)
		idx_lbl.custom_minimum_size = Vector2(36, 0)
		UiThemeFactory.apply_caption(idx_lbl)
		idx_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		idx_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(idx_lbl)

		var name_lbl := Label.new()
		name_lbl.text = mv_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.size_flags_stretch_ratio = 1.25
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_label(name_lbl)
		name_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(name_lbl)

		var input_lbl := Label.new()
		input_lbl.text = _format_input_tokens(raw_input)
		input_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		input_lbl.size_flags_stretch_ratio = 1.15
		input_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_caption(input_lbl)
		input_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
		input_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(input_lbl)

		var frame_lbl := Label.new()
		frame_lbl.text = "S%d/A%d/R%d" % [startup_f, active_f, recovery_f]
		frame_lbl.custom_minimum_size = Vector2(96, 0)
		frame_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiThemeFactory.apply_caption(frame_lbl)
		frame_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
		frame_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(frame_lbl)

		var cost_text: String = "-"
		if sp_cost > 0 and jp_cost > 0:
			cost_text = "%dSP/%dJP" % [sp_cost, jp_cost]
		elif sp_cost > 0:
			cost_text = "%dSP" % sp_cost
		elif jp_cost > 0:
			cost_text = "%dJP" % jp_cost
		var cost_lbl := Label.new()
		cost_lbl.text = cost_text
		cost_lbl.custom_minimum_size = Vector2(64, 0)
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiThemeFactory.apply_caption(cost_lbl)
		cost_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN if cost_text != "-" else UiThemeFactory.COL_MUTED)
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(cost_lbl)

		var badge_lbl := Label.new()
		badge_lbl.text = "✓" if is_done else "·"
		badge_lbl.custom_minimum_size = Vector2(24, 0)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiThemeFactory.apply_label(badge_lbl)
		badge_lbl.add_theme_color_override(
			"font_color", UiThemeFactory.COL_ACCENT if is_done else UiThemeFactory.COL_MUTED
		)
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(badge_lbl)

		parent.add_child(row_btn)
		_move_row_buttons.append(row_btn)
		_move_input_labels.append(input_lbl)
		_move_raw_notations.append(raw_input)
		_move_names.append(mv_name)

	_selected_move_index = clampi(_selected_move_index, 0, maxi(0, _move_row_buttons.size() - 1))
	_refresh_move_row_highlights()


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
			for mv_v: Variant in (fallback_moves as Array):
				if mv_v is MoveData:
					out.append((mv_v as MoveData).to_dict())
				elif mv_v is Dictionary:
					out.append((mv_v as Dictionary).duplicate())
	return out


func _make_kv_tile(title: String, value: String, accent: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_panel_style(accent, UiThemeFactory.COL_PANEL_ALT, 1)
	)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(t_lbl)
	t_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	vb.add_child(t_lbl)

	var v_lbl := Label.new()
	v_lbl.text = value
	v_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(v_lbl)
	v_lbl.add_theme_color_override("font_color", accent.lightened(0.22))
	vb.add_child(v_lbl)
	return panel


func _make_stat_bar_row(label_text: String, val: int, max_val: int, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(88, 0)
	UiThemeFactory.apply_label(lbl)
	lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	row.add_child(lbl)

	var bar := UiThemeFactory.SegmentedBar.new(max_val, color, Vector2(180, 12))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.ratio = clampf(float(val) / float(maxi(1, max_val)), 0.0, 1.0)
	row.add_child(bar)

	var num_lbl := Label.new()
	num_lbl.text = "%d / %d" % [val, max_val]
	num_lbl.custom_minimum_size = Vector2(54, 0)
	num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiThemeFactory.apply_label(num_lbl)
	num_lbl.add_theme_color_override("font_color", color.lightened(0.2))
	row.add_child(num_lbl)
	return row


func _refresh_slot_highlights() -> void:
	for sid_v: Variant in _slot_buttons.keys():
		var sid: String = str(sid_v)
		var btn: Button = _slot_buttons[sid] as Button
		if btn == null:
			continue
		var is_sel: bool = (sid == _current_fighter_id)
		var is_cls: bool = sid.begins_with("CLASSIFIED")
		var accent: Color = UiThemeFactory.COL_DANGER if is_cls else _current_accent
		if is_sel:
			btn.add_theme_stylebox_override(
				"normal",
				UiThemeFactory.make_button_style(accent, Color(accent.r, accent.g, accent.b, 0.28).lerp(Color(0.05, 0.07, 0.10, 0.96), 0.72), 2)
			)
			btn.add_theme_color_override("font_color", UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else accent.lightened(0.35))
		elif is_cls:
			btn.add_theme_stylebox_override(
				"normal",
				UiThemeFactory.make_button_style(UiThemeFactory.COL_DANGER, Color(0.08, 0.045, 0.06, 0.96), 1)
			)
			btn.add_theme_color_override("font_color", UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_DOSSIER)
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_color_override("font_color")


func _refresh_tab_highlights() -> void:
	for i: int in range(_tab_buttons.size()):
		var btn: Button = _tab_buttons[i]
		if btn == null:
			continue
		if i == _current_tab:
			btn.add_theme_stylebox_override(
				"normal",
				UiThemeFactory.make_button_style(_current_accent, Color(_current_accent.r, _current_accent.g, _current_accent.b, 0.28), 2)
			)
			btn.add_theme_color_override("font_color", _current_accent.lightened(0.35))
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_color_override("font_color")


func _refresh_move_row_highlights() -> void:
	for i: int in range(_move_row_buttons.size()):
		var btn: Button = _move_row_buttons[i]
		if btn == null:
			continue
		if i == _selected_move_index:
			btn.add_theme_stylebox_override(
				"normal",
				UiThemeFactory.make_button_style(_current_accent, Color(_current_accent.r, _current_accent.g, _current_accent.b, 0.24), 2)
			)
		else:
			btn.remove_theme_stylebox_override("normal")

	if _selected_move_lbl != null:
		if _selected_move_index >= 0 and _selected_move_index < _move_names.size():
			_selected_move_lbl.text = "Selezionata: #%02d %s" % [_selected_move_index + 1, _move_names[_selected_move_index]]
		else:
			_selected_move_lbl.text = "Nessuna mossa selezionata"

	if _launch_drill_btn != null:
		_launch_drill_btn.disabled = (_current_slot_is_classified or _move_row_buttons.is_empty())


func _refresh_total_trials_header() -> void:
	if _trials_total_lbl == null:
		return
	var done: int = 0
	if has_node("/root/GameState"):
		done = GameState.get_total_trials_completed_count()
	_trials_total_lbl.text = "PROVE COMBO: %d / %d" % [done, ACTIVE_FIGHTER_COUNT * MOVES_PER_FIGHTER]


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
	if has_node("/root/EventBus"):
		var bus: Node = get_node("/root/EventBus")
		if bus.has_signal("bunker_file_examined"):
			bus.emit_signal("bunker_file_examined", fighter_id)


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
		var lbl: Label = _move_input_labels[i]
		if lbl != null and is_instance_valid(lbl):
			lbl.text = _format_input_tokens(_move_raw_notations[i])
