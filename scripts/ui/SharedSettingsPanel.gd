class_name SharedSettingsPanel
extends VBoxContainer

## Reusable categorized settings panel shared by TitleScreen, MatchPauseOverlay, and GameHud.
## Exposes the language selector and 4 tabs (video, audio, controls, accessibility),
## wired to GameState.set_setting(), GameState.set_locale(), and InputManager.

signal tab_changed(tab_id: String)
signal setting_changed(key: String, value: Variant)
signal locale_changed_requested(new_locale: String)
signal remap_listening_changed(is_listening: bool)
signal focus_rebuilt

const TAB_IDS: Array[String] = ["video", "audio", "controls", "accessibility"]

const PRESET_OPTIONS: Array[Dictionary] = [
	{"id": "low", "label": "SETTINGS_PRESET_LOW"},
	{"id": "medium", "label": "SETTINGS_PRESET_MEDIUM"},
	{"id": "high", "label": "SETTINGS_PRESET_HIGH"},
	{"id": "ultra", "label": "SETTINGS_PRESET_ULTRA"},
]

const WINDOW_MODE_OPTIONS: Array[Dictionary] = [
	{"id": "windowed", "label": "SETTINGS_WIN_WINDOWED"},
	{"id": "borderless", "label": "SETTINGS_WIN_BORDERLESS"},
	{"id": "fullscreen", "label": "SETTINGS_WIN_FULLSCREEN"},
]

const SCALING_MODE_OPTIONS: Array[Dictionary] = [
	{"id": "bilinear", "label": "Bilinear"},
	{"id": "fsr", "label": "FSR 1.0"},
	{"id": "fsr2", "label": "FSR 2.2"},
]

var in_match_mode: bool = false
var use_internal_scroll: bool = false
var active_tab: String = "video"

# Remapping state (kept public for TitleScreen compatibility wrappers and automated checks)
var awaiting_remap_action: String = ""
var awaiting_remap_scope: String = ""
var awaiting_remap_slot: int = 0
var pending_modifier_key: InputEventKey = null
var last_remap_info: Dictionary = {}
var remap_status_message: String = ""
var remap_status_is_swap: bool = false
var remap_status_is_warning: bool = false

var _built: bool = false
var _lang_lbl: Label = null
var _lang_opt: OptionButton = null
var _tab_buttons: Dictionary = {}
var _feedback_lbl: Label = null
var _internal_scroll: ScrollContainer = null
var _tab_content: VBoxContainer = null
var _music_muted_chk: CheckButton = null
var _music_value_lbl: Label = null
var _top_focus_control: Control = null
var _left_focus_control: Control = null
var _bottom_focus_controls: Array[Control] = []
var _focus_scope_ref: UiFocusManager.UiFocusScope = null


func _init() -> void:
	name = "SharedSettingsPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_spacing(self, 10)


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if not _built:
		_build_shell()
		select_tab(active_tab)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_loc: Callable = Callable(self, "_on_game_locale_changed")
		if gs.has_signal("locale_changed") and not gs.is_connected("locale_changed", cb_loc):
			gs.connect("locale_changed", cb_loc)
	if has_node("/root/AudioManager"):
		var am: Node = get_node("/root/AudioManager")
		var cb_mute: Callable = Callable(self, "_on_music_mute_changed")
		if am.has_signal("music_mute_changed") and not am.is_connected("music_mute_changed", cb_mute):
			am.connect("music_mute_changed", cb_mute)


func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_loc: Callable = Callable(self, "_on_game_locale_changed")
		if gs.has_signal("locale_changed") and gs.is_connected("locale_changed", cb_loc):
			gs.disconnect("locale_changed", cb_loc)
	if has_node("/root/AudioManager"):
		var am: Node = get_node("/root/AudioManager")
		var cb_mute: Callable = Callable(self, "_on_music_mute_changed")
		if am.has_signal("music_mute_changed") and am.is_connected("music_mute_changed", cb_mute):
			am.disconnect("music_mute_changed", cb_mute)


func configure(
	p_in_match_mode: bool = false,
	p_use_internal_scroll: bool = false,
	p_initial_tab: String = "video",
	p_focus_scope: UiFocusManager.UiFocusScope = null
) -> void:
	in_match_mode = p_in_match_mode
	use_internal_scroll = p_use_internal_scroll
	active_tab = p_initial_tab if TAB_IDS.has(p_initial_tab) else "video"
	_focus_scope_ref = p_focus_scope
	if in_match_mode:
		process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	if _built:
		select_tab(active_tab)


func ensure_built(initial_tab: String = "") -> void:
	if not initial_tab.is_empty() and TAB_IDS.has(initial_tab):
		active_tab = initial_tab
	if not _built:
		_build_shell()
	select_tab(active_tab)


func set_external_focus_anchors(
	top_ctrl: Control = null, left_ctrl: Control = null, bottom_ctrls: Array[Control] = []
) -> void:
	_top_focus_control = top_ctrl
	_left_focus_control = left_ctrl
	_bottom_focus_controls = bottom_ctrls
	if _built:
		wire_focus_neighbors()


func is_listening_for_remap() -> bool:
	return not awaiting_remap_action.is_empty()


func get_active_tab() -> String:
	return active_tab


func get_tab_button(tab_id: String) -> Button:
	return _tab_buttons.get(tab_id, null) as Button


func get_tab_content_container() -> VBoxContainer:
	return _tab_content


func get_internal_scroll() -> ScrollContainer:
	return _internal_scroll


func get_language_select() -> OptionButton:
	return _lang_opt


func get_first_focusable() -> Control:
	var tab_btn: Button = get_tab_button(active_tab)
	if tab_btn != null and is_instance_valid(tab_btn):
		return tab_btn
	if _lang_opt != null and is_instance_valid(_lang_opt):
		return _lang_opt
	return UiFocusManager.find_first_focusable(self)


func cancel_remap_capture(refresh_ui: bool = true) -> void:
	var was_listening: bool = not awaiting_remap_action.is_empty()
	var cancelled_action: String = awaiting_remap_action
	var cancelled_scope: String = awaiting_remap_scope
	var cancelled_slot: int = awaiting_remap_slot
	awaiting_remap_action = ""
	awaiting_remap_scope = ""
	awaiting_remap_slot = 0
	pending_modifier_key = null
	if was_listening:
		remap_listening_changed.emit(false)
	if refresh_ui and not cancelled_action.is_empty():
		_play_sfx("ui_beep")
		select_tab("controls", _remap_button_name(cancelled_action, cancelled_scope, cancelled_slot))


func select_tab(tab_id: String, restore_focus_name: String = "") -> void:
	var target_tab: String = tab_id if TAB_IDS.has(tab_id) else "video"
	if not _built:
		active_tab = target_tab
		_build_shell()

	var target_key: String = restore_focus_name
	if target_key.is_empty() and active_tab == target_tab and _tab_content != null and is_instance_valid(_tab_content):
		if _focus_scope_ref != null:
			target_key = _focus_scope_ref.capture_focus_key(_tab_content)
		else:
			var vp: Viewport = get_viewport()
			if vp != null:
				var fo: Control = vp.gui_get_focus_owner()
				if fo != null and is_instance_valid(fo) and _tab_content.is_ancestor_of(fo):
					target_key = str(fo.name)

	var changed: bool = active_tab != target_tab
	active_tab = target_tab
	_refresh_language_row()
	_refresh_tab_styles()
	_clear_container_children(_tab_content)

	match active_tab:
		"video":
			_build_video_tab()
		"audio":
			_build_audio_tab()
		"controls":
			_build_controls_tab()
		"accessibility":
			_build_accessibility_tab()

	wire_focus_neighbors()
	if not target_key.is_empty() and _tab_content != null and is_instance_valid(_tab_content):
		var fallback_tab: Control = _tab_buttons.get(active_tab, null) as Control
		var restored: bool = false
		if _focus_scope_ref != null:
			restored = _focus_scope_ref.restore_focus_by_key(_tab_content, target_key, fallback_tab)
		if not restored:
			var target_ctrl: Control = UiFocusManager.find_control_by_name(_tab_content, target_key)
			if target_ctrl != null and is_instance_valid(target_ctrl):
				UiFocusManager.safe_grab_focus(target_ctrl)
				UiFocusManager.grab_focus_deferred(target_ctrl)
			elif fallback_tab != null and is_instance_valid(fallback_tab):
				UiFocusManager.safe_grab_focus(fallback_tab)
				UiFocusManager.grab_focus_deferred(fallback_tab)

	if changed:
		tab_changed.emit(active_tab)
	focus_rebuilt.emit()


func refresh_from_state() -> void:
	if not _built:
		return
	select_tab(active_tab)


func _on_game_locale_changed(_new_locale: String) -> void:
	if not _built or not is_inside_tree():
		return
	select_tab(active_tab)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if is_listening_for_remap():
		handle_remap_input(event)


func handle_remap_input(event: InputEvent) -> bool:
	if awaiting_remap_action.is_empty():
		return false

	var is_esc_key: bool = false
	if event is InputEventKey:
		var ke_chk: InputEventKey = event as InputEventKey
		if ke_chk.pressed and not ke_chk.echo:
			var chk_code: Key = ke_chk.physical_keycode if ke_chk.physical_keycode != 0 else ke_chk.keycode
			if chk_code == KEY_ESCAPE:
				is_esc_key = true
	var is_ui_cancel: bool = event.is_action_pressed("ui_cancel")
	var is_pad_cancel: bool = false
	if event is InputEventJoypadButton:
		var jb_chk: InputEventJoypadButton = event as InputEventJoypadButton
		if (
			jb_chk.pressed
			and (
				jb_chk.button_index == JOY_BUTTON_B
				or (
					awaiting_remap_scope != InputManager.BINDING_SCOPE_GAMEPAD
					and (jb_chk.button_index == JOY_BUTTON_BACK or jb_chk.button_index == JOY_BUTTON_START)
				)
			)
		):
			is_pad_cancel = true

	if is_esc_key or is_ui_cancel or is_pad_cancel:
		var vp_cancel: Viewport = get_viewport()
		if vp_cancel != null:
			vp_cancel.set_input_as_handled()
		cancel_remap_capture(true)
		return true

	if awaiting_remap_scope == InputManager.BINDING_SCOPE_GAMEPAD:
		if event is InputEventJoypadButton:
			var jb: InputEventJoypadButton = event as InputEventJoypadButton
			if not jb.pressed:
				return true
			_complete_remap_capture(jb)
			return true
		if event is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
			if absf(jm.axis_value) < InputManager.stick_deadzone:
				return true
			_complete_remap_capture(jm)
			return true
		if event is InputEventKey:
			var gke: InputEventKey = event as InputEventKey
			if gke.pressed and not gke.echo:
				var gcode: Key = gke.physical_keycode if gke.physical_keycode != 0 else gke.keycode
				var vp_gk: Viewport = get_viewport()
				if vp_gk != null:
					vp_gk.set_input_as_handled()
				if gcode == KEY_DELETE:
					var tgt_act: String = awaiting_remap_action
					var tgt_sc: String = awaiting_remap_scope
					var tgt_sl: int = awaiting_remap_slot
					_handle_unbind_action(tgt_act, tgt_sc, tgt_sl, _remap_button_name(tgt_act, tgt_sc, tgt_sl))
			return true
		if event is InputEventMouseButton:
			if (event as InputEventMouseButton).pressed:
				var vp_gm: Viewport = get_viewport()
				if vp_gm != null:
					vp_gm.set_input_as_handled()
			return true
		return true

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		var code: Key = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		if ke.pressed:
			if ke.echo:
				var vp_e: Viewport = get_viewport()
				if vp_e != null:
					vp_e.set_input_as_handled()
				return true
			if code == KEY_DELETE and not ke.ctrl_pressed and not ke.alt_pressed and not ke.shift_pressed:
				var tgt_act: String = awaiting_remap_action
				var tgt_sc: String = awaiting_remap_scope
				var tgt_sl: int = awaiting_remap_slot
				var vp_d: Viewport = get_viewport()
				if vp_d != null:
					vp_d.set_input_as_handled()
				_handle_unbind_action(tgt_act, tgt_sc, tgt_sl, _remap_button_name(tgt_act, tgt_sc, tgt_sl))
				return true
			if _is_modifier_keycode(code):
				pending_modifier_key = ke.duplicate() as InputEventKey
				var vp_m: Viewport = get_viewport()
				if vp_m != null:
					vp_m.set_input_as_handled()
				return true
			pending_modifier_key = null
			_complete_remap_capture(ke)
			return true
		if pending_modifier_key != null and _is_modifier_keycode(code):
			var pending_code: Key = (
				pending_modifier_key.physical_keycode
				if pending_modifier_key.physical_keycode != 0
				else pending_modifier_key.keycode
			)
			if pending_code == code:
				var standalone: InputEventKey = InputEventKey.new()
				standalone.physical_keycode = code
				standalone.keycode = code
				standalone.pressed = true
				_complete_remap_capture(standalone)
				return true
		return true
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return true
		pending_modifier_key = null
		_complete_remap_capture(mb)
		return true
	if event is InputEventJoypadButton:
		if (event as InputEventJoypadButton).pressed:
			var vp_jb: Viewport = get_viewport()
			if vp_jb != null:
				vp_jb.set_input_as_handled()
		return true
	return true


func wire_focus_neighbors() -> void:
	var tab_ctrls: Array[Control] = []
	for tid: String in TAB_IDS:
		var tb: Control = _tab_buttons.get(tid, null) as Control
		if tb != null and is_instance_valid(tb):
			tab_ctrls.append(tb)
	UiFocusManager.wire_horizontal_chain(tab_ctrls, false)

	var top_targets: Array[Control] = []
	if _top_focus_control != null and is_instance_valid(_top_focus_control):
		top_targets.append(_top_focus_control)

	if _lang_opt != null and is_instance_valid(_lang_opt):
		if not top_targets.is_empty():
			UiFocusManager.link_vertical(top_targets, [_lang_opt])
		if not tab_ctrls.is_empty():
			UiFocusManager.link_vertical([_lang_opt], tab_ctrls)
		if _left_focus_control != null and is_instance_valid(_left_focus_control):
			UiFocusManager.set_neighbor(_lang_opt, SIDE_LEFT, _left_focus_control)
	elif not top_targets.is_empty() and not tab_ctrls.is_empty():
		UiFocusManager.link_vertical(top_targets, tab_ctrls)

	if not tab_ctrls.is_empty() and _left_focus_control != null and is_instance_valid(_left_focus_control):
		UiFocusManager.set_neighbor(tab_ctrls[0], SIDE_LEFT, _left_focus_control)

	if _tab_content == null or not is_instance_valid(_tab_content):
		return

	var content_ctrls: Array[Control] = UiFocusManager.collect_focusables(_tab_content)
	if content_ctrls.is_empty():
		for tb: Control in tab_ctrls:
			UiFocusManager.set_neighbor(tb, SIDE_BOTTOM, null)
		return

	UiFocusManager.wire_vertical_chain(content_ctrls, false)
	if not tab_ctrls.is_empty():
		UiFocusManager.link_vertical(tab_ctrls, [content_ctrls[0]])

	if _left_focus_control != null and is_instance_valid(_left_focus_control):
		for ctrl: Control in content_ctrls:
			if ctrl is HSlider:
				continue
			if ctrl.focus_neighbor_left.is_empty():
				UiFocusManager.set_neighbor(ctrl, SIDE_LEFT, _left_focus_control)

	var valid_bottom: Array[Control] = []
	for bc: Control in _bottom_focus_controls:
		if bc != null and is_instance_valid(bc) and UiFocusManager.is_control_focusable(bc):
			valid_bottom.append(bc)
	if not valid_bottom.is_empty():
		UiFocusManager.wire_vertical_chain(valid_bottom, false)
		UiFocusManager.link_vertical([content_ctrls[content_ctrls.size() - 1]], [valid_bottom[0]])


func _build_shell() -> void:
	_built = true

	var lang_row: HBoxContainer = UiThemeFactory.make_hbox(12)
	lang_row.name = "SettingsLanguageRow"
	add_child(lang_row)

	_lang_lbl = Label.new()
	_lang_lbl.text = tr("SETTINGS_LANGUAGE")
	_lang_lbl.custom_minimum_size = Vector2(220 if in_match_mode else 260, 0)
	_lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL if in_match_mode else Control.SIZE_FILL
	lang_row.add_child(_lang_lbl)

	_lang_opt = OptionButton.new()
	_lang_opt.name = "LanguageSelect"
	_lang_opt.custom_minimum_size = Vector2(200 if in_match_mode else 240, 32)
	_lang_opt.focus_mode = Control.FOCUS_ALL
	_lang_opt.item_selected.connect(_on_language_selected)
	lang_row.add_child(_lang_opt)
	_refresh_language_row()

	var tabs: HBoxContainer = UiThemeFactory.make_hbox(8)
	tabs.name = "SettingsTabBar"
	add_child(tabs)

	_tab_buttons.clear()
	for tid: String in TAB_IDS:
		var b: Button = Button.new()
		b.name = "SettingsTab_" + tid
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_on_tab_button_pressed.bind(tid))
		tabs.add_child(b)
		_tab_buttons[tid] = b

	_feedback_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_CYAN)
	_feedback_lbl.name = "SettingsInlineFeedback"
	_feedback_lbl.visible = false
	add_child(_feedback_lbl)

	_tab_content = UiThemeFactory.make_vbox(10)
	_tab_content.name = "SettingsTabContent"
	_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if use_internal_scroll:
		_internal_scroll = ScrollContainer.new()
		_internal_scroll.name = "SettingsTabScroll"
		_internal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_internal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_internal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_internal_scroll.follow_focus = true
		add_child(_internal_scroll)
		_internal_scroll.add_child(_tab_content)
	else:
		add_child(_tab_content)


func _refresh_language_row() -> void:
	if _lang_lbl != null and is_instance_valid(_lang_lbl):
		_lang_lbl.text = tr("SETTINGS_LANGUAGE")
	if _lang_opt == null or not is_instance_valid(_lang_opt):
		return
	_lang_opt.clear()
	var lang_sel: int = 0
	for i: int in range(GameState.LOCALE_OPTIONS.size()):
		var opt: Dictionary = GameState.LOCALE_OPTIONS[i]
		_lang_opt.add_item(str(opt["label"]), i)
		if str(opt["id"]) == GameState.locale:
			lang_sel = i
	_lang_opt.selected = lang_sel


func _refresh_tab_styles() -> void:
	var tab_defs: Array[Dictionary] = [
		{"id": "video", "label": tr("SETTINGS_TAB_VIDEO")},
		{"id": "audio", "label": tr("SETTINGS_TAB_AUDIO")},
		{"id": "controls", "label": tr("SETTINGS_TAB_CONTROLS")},
		{"id": "accessibility", "label": tr("SETTINGS_TAB_ACCESSIBILITY")},
	]
	for tab_def: Dictionary in tab_defs:
		var tid: String = str(tab_def["id"])
		var b: Button = _tab_buttons.get(tid, null) as Button
		if b == null or not is_instance_valid(b):
			continue
		b.text = str(tab_def["label"]) + ("  ●" if active_tab == tid else "")
		UiThemeFactory.style_tab_button(b, active_tab == tid, UiThemeFactory.COL_ACCENT)


func _show_inline_feedback(msg: String) -> void:
	if _feedback_lbl == null or not is_instance_valid(_feedback_lbl):
		return
	_feedback_lbl.text = msg
	_feedback_lbl.visible = not msg.is_empty()


func _add_settings_row(label_text: String) -> HBoxContainer:
	var row: HBoxContainer = UiThemeFactory.make_hbox(12)
	_tab_content.add_child(row)
	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(210 if in_match_mode else 260, 0)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL if in_match_mode else Control.SIZE_FILL
	row.add_child(lbl)
	return row


func _build_video_tab() -> void:
	var opt_w: float = 200.0 if in_match_mode else 240.0
	var sl_w: float = 210.0 if in_match_mode else 260.0

	var preset_row: HBoxContainer = _add_settings_row(tr("SETTINGS_VIDEO_PRESET"))
	var preset_opt: OptionButton = OptionButton.new()
	preset_opt.name = "VideoPresetOption"
	preset_opt.custom_minimum_size = Vector2(opt_w, 32)
	var p_sel: int = 2
	for i: int in range(PRESET_OPTIONS.size()):
		preset_opt.add_item(tr(str(PRESET_OPTIONS[i]["label"])), i)
		if str(PRESET_OPTIONS[i]["id"]) == GameState.graphics_preset:
			p_sel = i
	preset_opt.selected = p_sel
	preset_opt.item_selected.connect(_on_video_preset_selected)
	preset_row.add_child(preset_opt)

	var res_row: HBoxContainer = _add_settings_row(tr("SETTINGS_VIDEO_RESOLUTION"))
	var res_opt: OptionButton = OptionButton.new()
	res_opt.name = "VideoResOption"
	res_opt.custom_minimum_size = Vector2(opt_w, 32)
	for i: int in range(GameState.VIDEO_RESOLUTIONS.size()):
		var rv: Vector2i = GameState.VIDEO_RESOLUTIONS[i]
		res_opt.add_item("%dx%d" % [rv.x, rv.y], i)
	res_opt.selected = clampi(GameState.resolution_index, 0, GameState.VIDEO_RESOLUTIONS.size() - 1)
	res_opt.item_selected.connect(_on_video_resolution_selected)
	res_row.add_child(res_opt)

	var wm_row: HBoxContainer = _add_settings_row(tr("SETTINGS_VIDEO_WINDOW_MODE"))
	var wm_opt: OptionButton = OptionButton.new()
	wm_opt.name = "VideoWindowModeOption"
	wm_opt.custom_minimum_size = Vector2(opt_w, 32)
	var wm_sel: int = 0
	for i: int in range(WINDOW_MODE_OPTIONS.size()):
		wm_opt.add_item(tr(str(WINDOW_MODE_OPTIONS[i]["label"])), i)
		if str(WINDOW_MODE_OPTIONS[i]["id"]) == GameState.window_mode:
			wm_sel = i
	wm_opt.selected = wm_sel
	wm_opt.item_selected.connect(_on_window_mode_selected)
	wm_row.add_child(wm_opt)

	var sc_row: HBoxContainer = _add_settings_row(tr("SETTINGS_VIDEO_UPSCALING"))
	var sc_opt: OptionButton = OptionButton.new()
	sc_opt.name = "VideoScalingOption"
	sc_opt.custom_minimum_size = Vector2(opt_w, 32)
	var sc_sel: int = 2
	for i: int in range(SCALING_MODE_OPTIONS.size()):
		sc_opt.add_item(str(SCALING_MODE_OPTIONS[i]["label"]), i)
		if str(SCALING_MODE_OPTIONS[i]["id"]) == GameState.scaling_3d_mode:
			sc_sel = i
	sc_opt.selected = sc_sel
	sc_opt.item_selected.connect(_on_scaling_mode_selected)
	sc_row.add_child(sc_opt)

	var scale_row: HBoxContainer = _add_settings_row(tr("SETTINGS_VIDEO_SCALE_3D"))
	var scale_sl: HSlider = HSlider.new()
	scale_sl.name = "VideoScaleSlider"
	scale_sl.min_value = 0.50
	scale_sl.max_value = 1.00
	scale_sl.step = 0.05
	scale_sl.value = GameState.scaling_3d_scale
	scale_sl.custom_minimum_size = Vector2(sl_w, 24)
	var scale_val: Label = Label.new()
	scale_val.text = "%d%%" % int(roundf(GameState.scaling_3d_scale * 100.0))
	scale_val.custom_minimum_size = Vector2(56, 0)
	scale_sl.value_changed.connect(_on_float_slider_changed.bind("scaling_3d_scale", scale_val))
	scale_row.add_child(scale_sl)
	scale_row.add_child(scale_val)

	var fps_row: HBoxContainer = _add_settings_row(tr("SETTINGS_VIDEO_FPS_CAP"))
	var fps_opt: OptionButton = OptionButton.new()
	fps_opt.name = "VideoFpsOption"
	fps_opt.custom_minimum_size = Vector2(opt_w, 32)
	var fps_sel: int = 0
	for i: int in range(GameState.FPS_CAP_OPTIONS.size()):
		var cap: int = int(GameState.FPS_CAP_OPTIONS[i])
		fps_opt.add_item(tr("SETTINGS_VIDEO_FPS_UNLIMITED") if cap == 0 else ("%d FPS" % cap), i)
		if cap == GameState.fps_cap:
			fps_sel = i
	fps_opt.selected = fps_sel
	fps_opt.item_selected.connect(_on_fps_cap_selected)
	fps_row.add_child(fps_opt)

	var toggles: Array[Dictionary] = [
		{"key": "vsync_enabled", "label": tr("SETTINGS_VIDEO_VSYNC"), "val": GameState.vsync_enabled},
		{"key": "auto_camera", "label": tr("SETTINGS_VIDEO_AUTO_CAMERA"), "val": GameState.auto_camera},
		{"key": "outline_enabled", "label": tr("SETTINGS_VIDEO_OUTLINE"), "val": GameState.outline_enabled},
		{"key": "gore_enabled", "label": tr("SETTINGS_VIDEO_GORE"), "val": GameState.gore_enabled},
		{"key": "bloom_enabled", "label": tr("SETTINGS_VIDEO_BLOOM"), "val": GameState.bloom_enabled},
		{"key": "ssao_enabled", "label": tr("SETTINGS_VIDEO_SSAO"), "val": GameState.ssao_enabled},
		{
			"key": "volumetric_fog_enabled",
			"label": tr("SETTINGS_VIDEO_VOL_FOG"),
			"val": GameState.volumetric_fog_enabled
		},
	]
	for t: Dictionary in toggles:
		var tkey: String = str(t["key"])
		var chk: CheckButton = CheckButton.new()
		chk.name = "VideoToggle_" + tkey
		chk.text = str(t["label"])
		chk.button_pressed = bool(t["val"])
		chk.toggled.connect(_on_bool_toggle_changed.bind(tkey))
		_tab_content.add_child(chk)


func _build_audio_tab() -> void:
	_music_muted_chk = null
	_music_value_lbl = null
	var sl_w: float = 220.0 if in_match_mode else 280.0
	var sliders: Array[Dictionary] = [
		{"key": "master_volume", "label": tr("SETTINGS_AUDIO_MASTER"), "val": GameState.master_volume},
		{"key": "music_volume", "label": tr("SETTINGS_AUDIO_MUSIC"), "val": GameState.music_volume},
		{"key": "voice_volume", "label": tr("SETTINGS_AUDIO_VOICE"), "val": GameState.voice_volume},
		{"key": "sfx_volume", "label": tr("SETTINGS_AUDIO_SFX"), "val": GameState.sfx_volume},
		{"key": "ambience_volume", "label": tr("SETTINGS_AUDIO_AMBIENCE"), "val": GameState.ambience_volume},
		{"key": "ui_volume", "label": tr("SETTINGS_AUDIO_UI"), "val": GameState.ui_volume},
	]
	for s: Dictionary in sliders:
		var skey: String = str(s["key"])
		var row: HBoxContainer = _add_settings_row(str(s["label"]))
		var sl: HSlider = HSlider.new()
		sl.name = "AudioSlider_" + skey
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(s["val"])
		sl.custom_minimum_size = Vector2(sl_w, 24)
		var pct: Label = Label.new()
		pct.name = "AudioValue_" + skey
		pct.autowrap_mode = TextServer.AUTOWRAP_OFF
		if skey == "music_volume":
			pct.text = _format_music_volume_label(float(s["val"]), GameState.music_muted)
			UiThemeFactory.set_text_color(
				pct, UiThemeFactory.COL_WARN if GameState.music_muted else UiThemeFactory.COL_TEXT
			)
			_music_value_lbl = pct
		else:
			pct.text = "%d%%" % int(roundf(float(s["val"]) * 100.0))
		pct.custom_minimum_size = Vector2(60, 0)
		sl.value_changed.connect(_on_float_slider_changed.bind(skey, pct))
		row.add_child(sl)
		row.add_child(pct)

	var music_muted_chk: CheckButton = CheckButton.new()
	music_muted_chk.name = "AudioMusicMutedCheck"
	music_muted_chk.text = "Silenzia musica (Muto) [M]"
	music_muted_chk.button_pressed = GameState.music_muted
	music_muted_chk.toggled.connect(_on_music_muted_toggled)
	_music_muted_chk = music_muted_chk
	_tab_content.add_child(music_muted_chk)

	var autoplay_chk: CheckButton = CheckButton.new()
	autoplay_chk.name = "AutoplayTitleMusicCheck"
	autoplay_chk.text = tr("SETTINGS_AUDIO_AUTOPLAY_TITLE")
	autoplay_chk.button_pressed = GameState.autoplay_title_music
	autoplay_chk.toggled.connect(_on_bool_toggle_changed.bind("autoplay_title_music"))
	_tab_content.add_child(autoplay_chk)


func _build_controls_tab() -> void:
	var tab_root: VBoxContainer = _tab_content
	var scope_col_w: float = 198.0 if in_match_mode else 256.0
	var primary_btn_w: float = 82.0 if in_match_mode else 110.0
	var alt_btn_w: float = 78.0 if in_match_mode else 106.0

	var strip_panel: PanelContainer = PanelContainer.new()
	var strip_sb: StyleBoxFlat = UiThemeFactory.make_panel_style(
		Color(1.0, 1.0, 1.0, 0.14), Color(0.055, 0.078, 0.105, 0.88), 1, 14, 12, 8
	)
	UiThemeFactory.apply_panel_style(strip_panel, strip_sb)
	tab_root.add_child(strip_panel)

	var strip_vb: VBoxContainer = UiThemeFactory.make_vbox(6)
	strip_panel.add_child(strip_vb)

	var toggles_row: HBoxContainer = UiThemeFactory.make_hbox(14)
	strip_vb.add_child(toggles_row)

	var preset_chk: CheckButton = CheckButton.new()
	preset_chk.name = "ControlsPresetCheck"
	preset_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_chk.text = tr("SETTINGS_CONTROLS_KB_ONLY")
	preset_chk.button_pressed = GameState.input_preset == "keyboard_only"
	preset_chk.toggled.connect(_on_controls_preset_toggled)
	toggles_row.add_child(preset_chk)

	var vib_chk: CheckButton = CheckButton.new()
	vib_chk.name = "ControlsVibrationCheck"
	vib_chk.text = tr("SETTINGS_CONTROLS_VIBRATION")
	vib_chk.button_pressed = GameState.vibration_enabled
	vib_chk.toggled.connect(_on_bool_toggle_changed.bind("vibration_enabled"))
	toggles_row.add_child(vib_chk)

	var dz_row: HBoxContainer = UiThemeFactory.make_hbox(12)
	strip_vb.add_child(dz_row)

	var dz_title: Label = UiThemeFactory.make_label(
		tr("SETTINGS_CONTROLS_DEADZONE"), "label", UiThemeFactory.COL_MUTED, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	dz_title.custom_minimum_size = Vector2(180 if in_match_mode else 220, 0)
	dz_row.add_child(dz_title)

	var dz_sl: HSlider = HSlider.new()
	dz_sl.name = "ControlsDeadzoneSlider"
	dz_sl.min_value = 0.10
	dz_sl.max_value = 0.50
	dz_sl.step = 0.05
	dz_sl.value = GameState.stick_deadzone
	dz_sl.custom_minimum_size = Vector2(200 if in_match_mode else 260, 22)
	var dz_lbl: Label = UiThemeFactory.make_label(
		"%d%%" % int(roundf(GameState.stick_deadzone * 100.0)),
		"label",
		UiThemeFactory.COL_ACCENT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	dz_lbl.name = "ControlsDeadzoneValueLabel"
	dz_lbl.custom_minimum_size = Vector2(56, 0)
	dz_sl.value_changed.connect(_on_float_slider_changed.bind("stick_deadzone", dz_lbl))
	dz_row.add_child(dz_sl)
	dz_row.add_child(dz_lbl)

	var hint_text: String = ""
	if not awaiting_remap_action.is_empty():
		var awaiting_scope_lbl: String = (
			tr("SETTINGS_REMAP_SCOPE_CONTROLLER")
			if awaiting_remap_scope == InputManager.BINDING_SCOPE_GAMEPAD
			else tr("SETTINGS_REMAP_SCOPE_PC")
		)
		var awaiting_action_lbl: String = awaiting_remap_action
		for e_it: Dictionary in InputManager.REMAPPABLE_ACTIONS:
			if str(e_it.get("action", "")) == awaiting_remap_action:
				awaiting_action_lbl = InputManager.get_action_label(e_it)
				break
		hint_text = tr("SETTINGS_REMAP_LISTENING_FMT") % [awaiting_action_lbl, awaiting_scope_lbl]
	else:
		hint_text = tr("SETTINGS_CONTROLS_REMAP_HINT")
	var hint: Label = UiThemeFactory.make_label(hint_text, "label", UiThemeFactory.COL_CYAN)
	hint.name = "ControlsRemapHintLabel"
	tab_root.add_child(hint)

	if not remap_status_message.is_empty():
		var status_panel: PanelContainer = PanelContainer.new()
		status_panel.name = "ControlsRemapStatusBanner"
		var border_col: Color = (
			UiThemeFactory.COL_DANGER
			if remap_status_is_warning
			else (UiThemeFactory.COL_ACCENT if remap_status_is_swap else UiThemeFactory.COL_CYAN)
		)
		var bg_col: Color = (
			Color(0.22, 0.05, 0.06, 0.90)
			if remap_status_is_warning
			else (Color(0.04, 0.16, 0.08, 0.90) if remap_status_is_swap else Color(0.04, 0.14, 0.20, 0.88))
		)
		var status_sb: StyleBoxFlat = UiThemeFactory.make_panel_style(border_col, bg_col, 1, 14, 12, 6)
		UiThemeFactory.apply_panel_style(status_panel, status_sb)
		tab_root.add_child(status_panel)

		var status_lbl: Label = UiThemeFactory.make_label(remap_status_message, "label", border_col)
		status_lbl.name = "ControlsRemapStatusLabel"
		status_panel.add_child(status_lbl)

	var header_panel: PanelContainer = PanelContainer.new()
	header_panel.name = "ControlsTableHeader"
	var header_sb: StyleBoxFlat = UiThemeFactory.make_panel_style(
		Color(1.0, 1.0, 1.0, 0.14), Color(0.04, 0.06, 0.085, 0.94), 1, 14, 12, 6
	)
	UiThemeFactory.apply_panel_style(header_panel, header_sb)
	tab_root.add_child(header_panel)

	var header_row: HBoxContainer = UiThemeFactory.make_hbox(10)
	header_panel.add_child(header_row)

	var h_action: Label = UiThemeFactory.make_label(
		tr("SETTINGS_REMAP_COL_ACTION"), "caption", UiThemeFactory.COL_MUTED, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	h_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(h_action)

	var h_pc: Label = UiThemeFactory.make_label(
		tr("SETTINGS_REMAP_COL_PC"), "caption", UiThemeFactory.COL_MUTED, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	h_pc.custom_minimum_size = Vector2(scope_col_w, 0)
	h_pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_row.add_child(h_pc)

	var h_gp: Label = UiThemeFactory.make_label(
		tr("SETTINGS_REMAP_COL_CONTROLLER"), "caption", UiThemeFactory.COL_MUTED, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	h_gp.custom_minimum_size = Vector2(scope_col_w, 0)
	h_gp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_row.add_child(h_gp)

	var table_scroll: ScrollContainer = ScrollContainer.new()
	table_scroll.name = "ControlsRemapScroll"
	table_scroll.custom_minimum_size = Vector2(
		0, 175 if in_match_mode else (215 if not remap_status_message.is_empty() else 252)
	)
	table_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table_scroll.follow_focus = true
	tab_root.add_child(table_scroll)

	var table_vb: VBoxContainer = UiThemeFactory.make_vbox(3)
	table_vb.name = "ControlsRemapTable"
	table_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_scroll.add_child(table_vb)

	var updated_action: String = str(last_remap_info.get("action", ""))
	var updated_scope: String = str(last_remap_info.get("scope", ""))
	var updated_slot: int = int(last_remap_info.get("slot", 0))
	var swapped_action: String = (
		str(last_remap_info.get("swapped_action", "")) if bool(last_remap_info.get("swapped", false)) else ""
	)
	var last_category: String = ""
	var cat_label_keys: Dictionary = {
		"combat": "SETTINGS_REMAP_CAT_COMBAT",
		"movement": "SETTINGS_REMAP_CAT_MOVEMENT",
		"camera": "SETTINGS_REMAP_CAT_CAMERA",
		"hub_world": "SETTINGS_REMAP_CAT_HUB_WORLD",
		"menus_training": "SETTINGS_REMAP_CAT_MENUS_TRAINING",
	}

	for i: int in range(InputManager.REMAPPABLE_ACTIONS.size()):
		var entry: Dictionary = InputManager.REMAPPABLE_ACTIONS[i]
		var action_id: String = str(entry["action"])
		var cat_id: String = str(entry.get("category", "combat"))
		if cat_id != last_category:
			last_category = cat_id
			var cat_hdr: Label = UiThemeFactory.make_label(
				tr(str(cat_label_keys.get(cat_id, "SETTINGS_REMAP_CAT_COMBAT"))),
				"caption",
				UiThemeFactory.COL_CYAN,
				UiThemeFactory.MAX_TEXT_SCALE,
				false
			)
			cat_hdr.name = "RemapCatHeader_" + cat_id
			table_vb.add_child(cat_hdr)

		var is_updated_row: bool = action_id == updated_action
		var row_bg: Color = Color(0.06, 0.088, 0.118, 0.72) if (i % 2 == 1) else Color(0.042, 0.062, 0.086, 0.52)
		var row_border: Color = UiThemeFactory.COL_CYAN if is_updated_row else Color(1.0, 1.0, 1.0, 0.08)

		var row_panel: PanelContainer = PanelContainer.new()
		row_panel.name = "RemapRow_" + action_id
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row_sb: StyleBoxFlat = UiThemeFactory.make_panel_style(row_border, row_bg, 1, 14, 10, 4)
		UiThemeFactory.apply_panel_style(row_panel, row_sb)
		table_vb.add_child(row_panel)

		var row: HBoxContainer = UiThemeFactory.make_hbox(10)
		row_panel.add_child(row)

		var label_box: HBoxContainer = UiThemeFactory.make_hbox(6)
		label_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label_box)

		var act_lbl: Label = UiThemeFactory.make_label(
			InputManager.get_action_label(entry), "body", UiThemeFactory.COL_TEXT, UiThemeFactory.MAX_TEXT_SCALE, false
		)
		label_box.add_child(act_lbl)

		if is_updated_row:
			var badge: Label = UiThemeFactory.make_label(
				tr("SETTINGS_REMAP_BADGE_UPDATED"),
				"caption",
				UiThemeFactory.COL_CYAN,
				UiThemeFactory.MAX_TEXT_SCALE,
				false
			)
			label_box.add_child(badge)
		elif not swapped_action.is_empty() and action_id == swapped_action:
			var swap_badge: Label = UiThemeFactory.make_label(
				tr("SETTINGS_REMAP_BADGE_SWAPPED"),
				"caption",
				UiThemeFactory.COL_ACCENT,
				UiThemeFactory.MAX_TEXT_SCALE,
				false
			)
			label_box.add_child(swap_badge)

		for scope_var: Variant in [InputManager.BINDING_SCOPE_PC, InputManager.BINDING_SCOPE_GAMEPAD]:
			var scope: String = str(scope_var)
			var scope_box: HBoxContainer = UiThemeFactory.make_hbox(4)
			scope_box.custom_minimum_size = Vector2(scope_col_w, 30)
			row.add_child(scope_box)

			for slot_idx: int in range(InputManager.BINDING_SLOT_COUNT):
				var rbtn: Button = Button.new()
				rbtn.name = _remap_button_name(action_id, scope, slot_idx)
				rbtn.custom_minimum_size = Vector2(primary_btn_w if slot_idx == 0 else alt_btn_w, 30)
				rbtn.clip_text = true
				var is_listening: bool = (
					awaiting_remap_action == action_id
					and awaiting_remap_scope == scope
					and awaiting_remap_slot == slot_idx
				)
				var is_updated_cell: bool = (
					action_id == updated_action
					and scope == updated_scope
					and (updated_slot == slot_idx or updated_slot < 0)
				)
				var is_swapped_cell: bool = (
					not swapped_action.is_empty() and action_id == swapped_action and scope == updated_scope
				)
				if is_listening:
					rbtn.text = "[ ... ]"
					UiThemeFactory.apply_button_states(
						rbtn,
						UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.24, 0.14, 0.92), 2),
						null,
						UiThemeFactory.make_focus_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.24, 0.14, 0.96), 2, 8)
					)
					UiThemeFactory.set_text_color(rbtn, UiThemeFactory.COL_ACCENT)
				elif is_updated_cell:
					rbtn.text = InputManager.get_action_slot_binding_label(action_id, scope, slot_idx)
					UiThemeFactory.apply_button_states(
						rbtn,
						UiThemeFactory.make_button_style(UiThemeFactory.COL_CYAN, Color(0.06, 0.22, 0.30, 0.90), 2),
						null,
						UiThemeFactory.make_focus_style(UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.96), 2, 8)
					)
					UiThemeFactory.set_text_color(rbtn, UiThemeFactory.COL_CYAN)
				elif is_swapped_cell:
					rbtn.text = InputManager.get_action_slot_binding_label(action_id, scope, slot_idx)
					UiThemeFactory.apply_button_states(
						rbtn,
						UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.20, 0.12, 0.88), 1),
						null,
						UiThemeFactory.make_focus_style(
							UiThemeFactory.COL_FOCUS_RING, UiThemeFactory.COL_FOCUS_BG, 2, 8
						)
					)
					UiThemeFactory.set_text_color(rbtn, UiThemeFactory.COL_ACCENT)
				else:
					rbtn.text = InputManager.get_action_slot_binding_label(action_id, scope, slot_idx)
					UiThemeFactory.apply_button_states(
						rbtn,
						UiThemeFactory.make_button_style(
							Color(1.0, 1.0, 1.0, 0.18), Color(0.032, 0.048, 0.068, 0.94), 1
						),
						null,
						UiThemeFactory.make_focus_style(
							UiThemeFactory.COL_FOCUS_RING, UiThemeFactory.COL_FOCUS_BG, 2, 8
						)
					)
					UiThemeFactory.set_text_color(rbtn, UiThemeFactory.COL_TEXT)
				rbtn.pressed.connect(_on_remap_button_pressed.bind(action_id, scope, slot_idx))
				scope_box.add_child(rbtn)

			var ubtn: Button = Button.new()
			ubtn.name = _unbind_button_name(action_id, scope)
			ubtn.text = "×"
			ubtn.tooltip_text = tr("SETTINGS_REMAP_UNBIND_TOOLTIP")
			ubtn.custom_minimum_size = Vector2(28 if in_match_mode else 32, 30)
			UiThemeFactory.apply_button_states(
				ubtn,
				UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.14), Color(0.05, 0.04, 0.05, 0.88), 1),
				null,
				UiThemeFactory.make_focus_style(UiThemeFactory.COL_DANGER, Color(0.18, 0.05, 0.06, 0.96), 2, 8)
			)
			UiThemeFactory.set_text_color(ubtn, UiThemeFactory.COL_MUTED)
			ubtn.pressed.connect(_on_unbind_button_pressed.bind(action_id, scope))
			scope_box.add_child(ubtn)

	var footer_row: HBoxContainer = UiThemeFactory.make_hbox(8)
	footer_row.name = "ControlsFooterBar"
	tab_root.add_child(footer_row)

	if not in_match_mode:
		var footer_tag: Label = UiThemeFactory.make_label(
			"THE SLAUGHTER~OUT!? // SYSTEM CONFIG",
			"caption",
			UiThemeFactory.COL_MUTED,
			UiThemeFactory.MAX_TEXT_SCALE,
			false
		)
		footer_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		footer_row.add_child(footer_tag)

	var reset_pc_btn: Button = Button.new()
	reset_pc_btn.name = "ResetPcBindingsBtn"
	reset_pc_btn.text = tr("SETTINGS_RESET_PC")
	reset_pc_btn.custom_minimum_size = Vector2(125 if in_match_mode else 150, 36)
	reset_pc_btn.pressed.connect(_on_reset_pc_bindings)
	footer_row.add_child(reset_pc_btn)

	var reset_gp_btn: Button = Button.new()
	reset_gp_btn.name = "ResetGamepadBindingsBtn"
	reset_gp_btn.text = tr("SETTINGS_RESET_CONTROLLER")
	reset_gp_btn.custom_minimum_size = Vector2(150 if in_match_mode else 185, 36)
	reset_gp_btn.pressed.connect(_on_reset_gamepad_bindings)
	footer_row.add_child(reset_gp_btn)

	var reset_all_btn: Button = Button.new()
	reset_all_btn.name = "ResetPredefinitiBtn"
	reset_all_btn.text = tr("SETTINGS_RESET_ALL")
	reset_all_btn.custom_minimum_size = Vector2(140 if in_match_mode else 165, 36)
	UiThemeFactory.apply_button_states(
		reset_all_btn,
		UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.22, 0.12, 0.90), 2),
		null,
		UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.08, 0.28, 0.16, 0.96), 2, 8)
	)
	UiThemeFactory.set_text_color(reset_all_btn, UiThemeFactory.COL_ACCENT)
	reset_all_btn.pressed.connect(_on_reset_all_bindings)
	footer_row.add_child(reset_all_btn)


func _build_accessibility_tab() -> void:
	var tab_root: VBoxContainer = _tab_content
	var sl_w: float = 220.0 if in_match_mode else 280.0

	var shake_row: HBoxContainer = _add_settings_row(tr("SETTINGS_ACCESS_SHAKE"))
	var shake_sl: HSlider = HSlider.new()
	shake_sl.name = "AccessShakeSlider"
	shake_sl.min_value = 0.0
	shake_sl.max_value = 1.0
	shake_sl.step = 0.05
	shake_sl.value = GameState.screen_shake_percent
	shake_sl.custom_minimum_size = Vector2(sl_w, 24)
	var shake_lbl: Label = Label.new()
	shake_lbl.text = "%d%%" % int(roundf(GameState.screen_shake_percent * 100.0))
	shake_lbl.custom_minimum_size = Vector2(56, 0)
	shake_sl.value_changed.connect(_on_float_slider_changed.bind("screen_shake_percent", shake_lbl))
	shake_row.add_child(shake_sl)
	shake_row.add_child(shake_lbl)

	var flash_chk: CheckButton = CheckButton.new()
	flash_chk.name = "AccessFlashCheck"
	flash_chk.text = tr("SETTINGS_ACCESS_REDUCE_FLASH")
	flash_chk.button_pressed = GameState.reduce_flash_enabled
	flash_chk.toggled.connect(_on_bool_toggle_changed.bind("reduce_flash_enabled"))
	tab_root.add_child(flash_chk)

	var hc_chk: CheckButton = CheckButton.new()
	hc_chk.name = "HighContrastChk"
	hc_chk.text = tr("SETTINGS_ACCESS_HIGH_CONTRAST")
	hc_chk.button_pressed = GameState.high_contrast_enabled
	hc_chk.toggled.connect(_on_bool_toggle_changed.bind("high_contrast_enabled"))
	tab_root.add_child(hc_chk)

	var notif_dur_chk: CheckButton = CheckButton.new()
	notif_dur_chk.name = "ExtendedNotificationDurationChk"
	notif_dur_chk.text = tr("SETTINGS_ACCESS_EXTENDED_NOTIFICATIONS")
	notif_dur_chk.button_pressed = GameState.extended_notification_duration_enabled
	notif_dur_chk.toggled.connect(_on_bool_toggle_changed.bind("extended_notification_duration_enabled"))
	tab_root.add_child(notif_dur_chk)

	var text_scale_row: HBoxContainer = _add_settings_row(tr("SETTINGS_ACCESS_UI_TEXT_SCALE"))
	var text_scale_sl: HSlider = HSlider.new()
	text_scale_sl.name = "UiTextScaleSlider"
	text_scale_sl.min_value = GameState.UI_TEXT_SCALE_MIN
	text_scale_sl.max_value = GameState.UI_TEXT_SCALE_MAX
	text_scale_sl.step = GameState.UI_TEXT_SCALE_STEP
	text_scale_sl.value = GameState.ui_text_scale
	text_scale_sl.custom_minimum_size = Vector2(sl_w, 28)
	var text_scale_lbl: Label = Label.new()
	text_scale_lbl.name = "UiTextScaleValueLabel"
	text_scale_lbl.text = "%d%%" % int(roundf(GameState.ui_text_scale * 100.0))
	text_scale_lbl.custom_minimum_size = Vector2(64, 0)
	text_scale_sl.value_changed.connect(_on_float_slider_changed.bind("ui_text_scale", text_scale_lbl))
	text_scale_row.add_child(text_scale_sl)
	text_scale_row.add_child(text_scale_lbl)

	var captions_chk: CheckButton = CheckButton.new()
	captions_chk.name = "CaptionsEnabledChk"
	captions_chk.text = tr("SETTINGS_ACCESS_CAPTIONS")
	captions_chk.button_pressed = GameState.captions_enabled
	captions_chk.toggled.connect(_on_bool_toggle_changed.bind("captions_enabled"))
	tab_root.add_child(captions_chk)

	var sfx_captions_chk: CheckButton = CheckButton.new()
	sfx_captions_chk.name = "SfxCaptionsEnabledChk"
	sfx_captions_chk.text = tr("SETTINGS_ACCESS_SFX_CAPTIONS")
	sfx_captions_chk.button_pressed = GameState.sfx_captions_enabled
	sfx_captions_chk.toggled.connect(_on_bool_toggle_changed.bind("sfx_captions_enabled"))
	tab_root.add_child(sfx_captions_chk)

	var cap_scale_row: HBoxContainer = _add_settings_row(tr("SETTINGS_ACCESS_CAPTION_SCALE"))
	var cap_scale_sl: HSlider = HSlider.new()
	cap_scale_sl.name = "CaptionScaleSlider"
	cap_scale_sl.min_value = GameState.CAPTION_SCALE_MIN
	cap_scale_sl.max_value = GameState.CAPTION_SCALE_MAX
	cap_scale_sl.step = GameState.CAPTION_SCALE_STEP
	cap_scale_sl.value = GameState.caption_scale
	cap_scale_sl.custom_minimum_size = Vector2(sl_w, 28)
	var cap_scale_lbl: Label = Label.new()
	cap_scale_lbl.name = "CaptionScaleValueLabel"
	cap_scale_lbl.text = "%d%%" % int(roundf(GameState.caption_scale * 100.0))
	cap_scale_lbl.custom_minimum_size = Vector2(64, 0)
	cap_scale_sl.value_changed.connect(_on_float_slider_changed.bind("caption_scale", cap_scale_lbl))
	cap_scale_row.add_child(cap_scale_sl)
	cap_scale_row.add_child(cap_scale_lbl)

	var note: Label = UiThemeFactory.make_label(tr("SETTINGS_ACCESS_NOTE"), "body", UiThemeFactory.COL_MUTED)
	tab_root.add_child(note)


func _on_language_selected(idx: int) -> void:
	if idx < 0 or idx >= GameState.LOCALE_OPTIONS.size():
		return
	var chosen: String = str(GameState.LOCALE_OPTIONS[idx]["id"])
	_play_sfx("ui_select")
	GameState.set_locale(chosen, true)
	locale_changed_requested.emit(chosen)


func _on_tab_button_pressed(tid: String) -> void:
	_play_sfx("ui_beep")
	if is_listening_for_remap():
		cancel_remap_capture(false)
	select_tab(tid)


func _on_video_preset_selected(idx: int) -> void:
	if idx < 0 or idx >= PRESET_OPTIONS.size():
		return
	var preset_id: String = str(PRESET_OPTIONS[idx]["id"])
	GameState.set_setting("graphics_preset", preset_id)
	_play_sfx("ui_select")
	if in_match_mode:
		_show_inline_feedback(tr("SETTINGS_VIDEO_APPLIED_LIVE"))
	setting_changed.emit("graphics_preset", preset_id)
	select_tab("video", "VideoPresetOption")


func _on_video_resolution_selected(idx: int) -> void:
	GameState.set_setting("resolution_index", idx)
	_play_sfx("ui_beep")
	if in_match_mode:
		_show_inline_feedback(tr("SETTINGS_VIDEO_APPLIED_LIVE"))
	setting_changed.emit("resolution_index", idx)


func _on_window_mode_selected(idx: int) -> void:
	if idx < 0 or idx >= WINDOW_MODE_OPTIONS.size():
		return
	var wm: String = str(WINDOW_MODE_OPTIONS[idx]["id"])
	GameState.set_setting("window_mode", wm)
	_play_sfx("ui_beep")
	if in_match_mode:
		_show_inline_feedback(tr("SETTINGS_VIDEO_APPLIED_LIVE"))
	setting_changed.emit("window_mode", wm)


func _on_scaling_mode_selected(idx: int) -> void:
	if idx < 0 or idx >= SCALING_MODE_OPTIONS.size():
		return
	var sm: String = str(SCALING_MODE_OPTIONS[idx]["id"])
	GameState.set_setting("scaling_3d_mode", sm)
	_play_sfx("ui_beep")
	setting_changed.emit("scaling_3d_mode", sm)


func _on_fps_cap_selected(idx: int) -> void:
	if idx < 0 or idx >= GameState.FPS_CAP_OPTIONS.size():
		return
	var cap: int = int(GameState.FPS_CAP_OPTIONS[idx])
	GameState.set_setting("fps_cap", cap)
	_play_sfx("ui_beep")
	setting_changed.emit("fps_cap", cap)


func _on_bool_toggle_changed(pressed: bool, key: String) -> void:
	GameState.set_setting(key, pressed)
	_play_sfx("ui_beep")
	setting_changed.emit(key, pressed)


func _format_music_volume_label(volume: float, muted: bool) -> String:
	var pct_text: String = "%d%%" % int(roundf(volume * 100.0))
	return "%s (MUTO)" % pct_text if muted else pct_text


func _on_music_mute_changed(_is_muted: bool) -> void:
	sync_audio_mute_ui()


func sync_audio_mute_ui() -> void:
	var muted: bool = AudioManager.is_music_muted()
	if _music_muted_chk != null and is_instance_valid(_music_muted_chk):
		_music_muted_chk.set_pressed_no_signal(muted)
	if _music_value_lbl != null and is_instance_valid(_music_value_lbl):
		_music_value_lbl.text = _format_music_volume_label(GameState.music_volume, muted)
		UiThemeFactory.set_text_color(_music_value_lbl, UiThemeFactory.COL_WARN if muted else UiThemeFactory.COL_TEXT)


func _on_music_muted_toggled(pressed: bool) -> void:
	AudioManager.set_music_muted(pressed)
	if not pressed and AudioManager.get_current_track().is_empty():
		AudioManager.play_music("slug_lofi")
	_play_sfx("ui_beep")
	setting_changed.emit("music_muted", pressed)


func _on_float_slider_changed(v: float, key: String, value_lbl: Label) -> void:
	if value_lbl != null and is_instance_valid(value_lbl):
		if key == "music_volume":
			value_lbl.text = _format_music_volume_label(v, GameState.music_muted)
		else:
			value_lbl.text = "%d%%" % int(roundf(v * 100.0))
	GameState.set_setting(key, v)
	setting_changed.emit(key, v)


func _on_controls_preset_toggled(pressed: bool) -> void:
	var preset_id: String = "keyboard_only" if pressed else "pc_primary"
	GameState.set_setting("input_preset", preset_id)
	last_remap_info.clear()
	remap_status_is_swap = false
	remap_status_is_warning = false
	remap_status_message = (
		tr("SETTINGS_REMAP_PRESET_UPDATED_FMT")
		% (tr("SETTINGS_PRESET_KB_ONLY_SHORT") if pressed else tr("SETTINGS_PRESET_KBM_SHORT"))
	)
	_play_sfx("ui_beep")
	setting_changed.emit("input_preset", preset_id)
	select_tab("controls", "ControlsPresetCheck")


func _on_remap_button_pressed(action_id: String, scope: String, slot_idx: int) -> void:
	awaiting_remap_action = action_id
	awaiting_remap_scope = scope
	awaiting_remap_slot = slot_idx
	pending_modifier_key = null
	remap_listening_changed.emit(true)
	_play_sfx("ui_beep")
	select_tab("controls", _remap_button_name(action_id, scope, slot_idx))


func _on_unbind_button_pressed(action_id: String, scope: String) -> void:
	_handle_unbind_action(action_id, scope, -1, _unbind_button_name(action_id, scope))


func _on_reset_pc_bindings() -> void:
	InputManager.reset_pc_bindings_to_default()
	last_remap_info.clear()
	remap_status_is_swap = false
	remap_status_is_warning = false
	remap_status_message = tr("SETTINGS_REMAP_RESET_PC_DONE")
	_play_sfx("ui_select")
	setting_changed.emit("custom_bindings", GameState.custom_bindings)
	select_tab("controls", "ResetPcBindingsBtn")


func _on_reset_gamepad_bindings() -> void:
	InputManager.reset_gamepad_bindings_to_default()
	last_remap_info.clear()
	remap_status_is_swap = false
	remap_status_is_warning = false
	remap_status_message = tr("SETTINGS_REMAP_RESET_CONTROLLER_DONE")
	_play_sfx("ui_select")
	setting_changed.emit("custom_bindings", GameState.custom_bindings)
	select_tab("controls", "ResetGamepadBindingsBtn")


func _on_reset_all_bindings() -> void:
	InputManager.reset_bindings_to_default()
	last_remap_info.clear()
	remap_status_is_swap = false
	remap_status_is_warning = false
	remap_status_message = tr("SETTINGS_REMAP_RESET_ALL_DONE")
	_play_sfx("ui_select")
	setting_changed.emit("custom_bindings", GameState.custom_bindings)
	select_tab("controls", "ResetPredefinitiBtn")


func _complete_remap_capture(captured_event: InputEvent) -> void:
	var target_action: String = awaiting_remap_action
	var target_scope: String = awaiting_remap_scope
	var target_slot: int = awaiting_remap_slot
	awaiting_remap_action = ""
	awaiting_remap_scope = ""
	awaiting_remap_slot = 0
	pending_modifier_key = null
	remap_listening_changed.emit(false)
	if InputManager.remap_action(target_action, captured_event, target_scope, target_slot):
		_play_sfx("ui_select")
		last_remap_info = InputManager.get_last_remap_result()
		remap_status_is_warning = false
		if bool(last_remap_info.get("swapped", false)):
			remap_status_is_swap = true
			remap_status_message = (
				tr("SETTINGS_REMAP_SWAPPED_FMT")
				% [
					str(last_remap_info.get("swapped_action_label", "")),
					str(last_remap_info.get("action_label", "")),
					str(last_remap_info.get("new_label", "")),
					str(last_remap_info.get("swapped_to_label", "")),
				]
			)
		else:
			remap_status_is_swap = false
			var scope_lbl: String = (
				tr("SETTINGS_REMAP_SCOPE_CONTROLLER")
				if target_scope == InputManager.BINDING_SCOPE_GAMEPAD
				else tr("SETTINGS_REMAP_SCOPE_PC")
			)
			remap_status_message = (
				tr("SETTINGS_REMAP_UPDATED_FMT")
				% [
					str(last_remap_info.get("action_label", target_action)),
					scope_lbl,
					str(last_remap_info.get("new_label", "")),
				]
			)
		setting_changed.emit("custom_bindings", GameState.custom_bindings)
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	select_tab("controls", _remap_button_name(target_action, target_scope, target_slot))


func _handle_unbind_action(action_id: String, scope: String, slot_index: int = -1, focus_target: String = "") -> void:
	var was_listening: bool = not awaiting_remap_action.is_empty()
	awaiting_remap_action = ""
	awaiting_remap_scope = ""
	awaiting_remap_slot = 0
	pending_modifier_key = null
	if was_listening:
		remap_listening_changed.emit(false)
	var ok: bool = InputManager.unbind_action(action_id, scope, slot_index)
	last_remap_info = InputManager.get_last_remap_result()
	remap_status_is_swap = false
	if ok:
		remap_status_is_warning = false
		var scope_lbl: String = (
			tr("SETTINGS_REMAP_SCOPE_CONTROLLER")
			if scope == InputManager.BINDING_SCOPE_GAMEPAD
			else tr("SETTINGS_REMAP_SCOPE_PC")
		)
		remap_status_message = (
			tr("SETTINGS_REMAP_UNBOUND_FMT")
			% [
				str(last_remap_info.get("action_label", action_id)),
				scope_lbl,
			]
		)
		_play_sfx("ui_select")
		setting_changed.emit("custom_bindings", GameState.custom_bindings)
	elif bool(last_remap_info.get("blocked", false)):
		remap_status_is_warning = true
		remap_status_message = tr("SETTINGS_REMAP_PAUSE_PROTECTED")
		_play_sfx("ui_beep")
	var next_focus: String = focus_target if not focus_target.is_empty() else _unbind_button_name(action_id, scope)
	select_tab("controls", next_focus)


static func _remap_button_name(action_id: String, scope: String, slot_index: int = 0) -> String:
	if slot_index > 0:
		return "RemapBtn_%s_%s_alt" % [scope, action_id]
	return "RemapBtn_%s_%s" % [scope, action_id]


static func _unbind_button_name(action_id: String, scope: String) -> String:
	return "UnbindBtn_%s_%s" % [scope, action_id]


static func _is_modifier_keycode(code: Key) -> bool:
	return code == KEY_CTRL or code == KEY_SHIFT or code == KEY_ALT or code == KEY_META


static func _clear_container_children(container: Node) -> void:
	if container == null or not is_instance_valid(container):
		return
	var children: Array[Node] = container.get_children()
	for child: Node in children:
		container.remove_child(child)
		child.queue_free()


func _play_sfx(sfx_id: String) -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").call("play_sfx", sfx_id)
