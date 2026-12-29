class_name LocalSideSelectPanel
extends Control

## Visual three-column local versus side select panel (P1 | Unassigned | P2 / CPU).
## Uses UiThemeFactory styling and GamepadReconnectModal.DeviceIconBadge.

signal assignment_changed(config: Dictionary)
signal selection_confirmed(config: Dictionary)
signal cancel_requested

const ENTRY_ID_KBM := "kbm"
const SIDE_P1 := -1
const SIDE_CENTER := 0
const SIDE_P2 := 1
const STICK_ACTIVATE_THRESHOLD := 0.55
const STICK_RELEASE_THRESHOLD := 0.25

var input_active: bool = true
var show_action_footer: bool = true

var _p1_entry_id: String = ""
var _p2_entry_id: String = ""
var _shared_kb_active: bool = false
var _entries: Array[Dictionary] = []
var _stick_latches: Dictionary = {}
var _refreshing_hc: bool = false

var _root_panel: PanelContainer = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _p1_col_panel: PanelContainer = null
var _center_col_panel: PanelContainer = null
var _p2_col_panel: PanelContainer = null
var _p1_col_box: VBoxContainer = null
var _center_col_box: VBoxContainer = null
var _p2_col_box: VBoxContainer = null
var _p1_hdr_lbl: Label = null
var _center_hdr_lbl: Label = null
var _p2_hdr_lbl: Label = null
var _summary_lbl: Label = null
var _shared_kb_btn: Button = null
var _confirm_btn: Button = null
var _cancel_btn: Button = null
var _footer_row: HBoxContainer = null


func _init() -> void:
	name = "LocalSideSelectPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	UiThemeFactory.apply_shared_theme(self)
	_build_ui()
	_connect_signals()
	refresh_devices()


func _exit_tree() -> void:
	_disconnect_signals()


func _connect_signals() -> void:
	if has_node("/root/EventBus"):
		var eb: Node = get_node("/root/EventBus")
		var cb_disc := Callable(self, "_on_gamepad_hotplug")
		var cb_rec := Callable(self, "_on_gamepad_hotplug")
		if eb.has_signal("gamepad_disconnected") and not eb.is_connected("gamepad_disconnected", cb_disc):
			eb.connect("gamepad_disconnected", cb_disc)
		if eb.has_signal("gamepad_reconnected") and not eb.is_connected("gamepad_reconnected", cb_rec):
			eb.connect("gamepad_reconnected", cb_rec)
	var cb_joy := Callable(self, "_on_input_joy_connection_changed")
	if not Input.joy_connection_changed.is_connected(cb_joy):
		Input.joy_connection_changed.connect(cb_joy)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb_set):
			gs.connect("settings_changed", cb_set)


func _disconnect_signals() -> void:
	if has_node("/root/EventBus"):
		var eb: Node = get_node("/root/EventBus")
		var cb_disc := Callable(self, "_on_gamepad_hotplug")
		var cb_rec := Callable(self, "_on_gamepad_hotplug")
		if eb.has_signal("gamepad_disconnected") and eb.is_connected("gamepad_disconnected", cb_disc):
			eb.disconnect("gamepad_disconnected", cb_disc)
		if eb.has_signal("gamepad_reconnected") and eb.is_connected("gamepad_reconnected", cb_rec):
			eb.disconnect("gamepad_reconnected", cb_rec)
	var cb_joy := Callable(self, "_on_input_joy_connection_changed")
	if Input.joy_connection_changed.is_connected(cb_joy):
		Input.joy_connection_changed.disconnect(cb_joy)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_set):
			gs.disconnect("settings_changed", cb_set)


func _on_gamepad_hotplug(_device_id: int, _player_slot: int) -> void:
	refresh_devices()


func _on_input_joy_connection_changed(_device_id: int, _connected: bool) -> void:
	refresh_devices()


func _on_settings_changed() -> void:
	refresh_high_contrast()


func set_input_active(active: bool) -> void:
	input_active = active
	_stick_latches.clear()
	_refresh_footer_state()


func set_show_action_footer(enabled: bool) -> void:
	show_action_footer = enabled
	if _footer_row != null and is_instance_valid(_footer_row):
		_footer_row.visible = show_action_footer


func get_confirm_button() -> Button:
	return _confirm_btn


func refresh_high_contrast() -> void:
	if _refreshing_hc:
		return
	_refreshing_hc = true
	UiThemeFactory.apply_shared_theme(self)
	_apply_panel_styles()
	_rebuild_columns()
	UiThemeFactory.refresh_node_high_contrast(self)
	_refreshing_hc = false


func _build_ui() -> void:
	_root_panel = PanelContainer.new()
	_root_panel.name = "LocalSideSelectCard"
	_root_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_root_panel)

	var main_vb := UiThemeFactory.make_vbox(10)
	_root_panel.add_child(main_vb)

	var hdr_row := UiThemeFactory.make_hbox(12)
	main_vb.add_child(hdr_row)

	var hdr_vb := UiThemeFactory.make_vbox(2)
	hdr_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(hdr_vb)

	_title_lbl = UiThemeFactory.make_label("SELEZIONE LATI & CONTROLLER", "subheading", UiThemeFactory.COL_ACCENT)
	_title_lbl.name = "SideSelectTitle"
	hdr_vb.add_child(_title_lbl)

	_subtitle_lbl = UiThemeFactory.make_label(
		"Sposta ogni controller a sinistra (P1) o a destra (P2). Lascia P2 vuoto per giocare contro la CPU.",
		"caption",
		UiThemeFactory.COL_MUTED
	)
	_subtitle_lbl.name = "SideSelectSubtitle"
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr_vb.add_child(_subtitle_lbl)

	_shared_kb_btn = Button.new()
	_shared_kb_btn.name = "SharedKeyboardToggleBtn"
	_shared_kb_btn.text = "TASTIERA CONDIVISA (P1 + P2)"
	_shared_kb_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_shared_kb_btn.pressed.connect(_on_toggle_shared_keyboard)
	hdr_row.add_child(_shared_kb_btn)

	var cols := UiThemeFactory.make_hbox(12)
	cols.name = "SideSelectColumns"
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vb.add_child(cols)

	# Column 1: P1
	_p1_col_panel = PanelContainer.new()
	_p1_col_panel.name = "SideColumnP1"
	_p1_col_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p1_col_panel.custom_minimum_size = Vector2(210, 136)
	cols.add_child(_p1_col_panel)
	var p1_wrap := UiThemeFactory.make_vbox(8)
	_p1_col_panel.add_child(p1_wrap)
	_p1_hdr_lbl = UiThemeFactory.make_label("◀  GIOCATORE 1 (P1)", "label", UiThemeFactory.COL_ACCENT)
	_p1_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p1_wrap.add_child(_p1_hdr_lbl)
	_p1_col_box = UiThemeFactory.make_vbox(6)
	_p1_col_box.name = "P1DeviceList"
	p1_wrap.add_child(_p1_col_box)

	# Column 2: Unassigned Devices
	_center_col_panel = PanelContainer.new()
	_center_col_panel.name = "SideColumnUnassigned"
	_center_col_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center_col_panel.custom_minimum_size = Vector2(250, 136)
	cols.add_child(_center_col_panel)
	var center_wrap := UiThemeFactory.make_vbox(8)
	_center_col_panel.add_child(center_wrap)
	_center_hdr_lbl = UiThemeFactory.make_label("DISPOSITIVI DISPONIBILI", "label", UiThemeFactory.COL_DOSSIER)
	_center_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_wrap.add_child(_center_hdr_lbl)
	_center_col_box = UiThemeFactory.make_vbox(6)
	_center_col_box.name = "UnassignedDeviceList"
	center_wrap.add_child(_center_col_box)

	# Column 3: P2 / CPU
	_p2_col_panel = PanelContainer.new()
	_p2_col_panel.name = "SideColumnP2"
	_p2_col_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p2_col_panel.custom_minimum_size = Vector2(210, 136)
	cols.add_child(_p2_col_panel)
	var p2_wrap := UiThemeFactory.make_vbox(8)
	_p2_col_panel.add_child(p2_wrap)
	_p2_hdr_lbl = UiThemeFactory.make_label("GIOCATORE 2 / CPU  ▶", "label", UiThemeFactory.COL_CYAN)
	_p2_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p2_wrap.add_child(_p2_hdr_lbl)
	_p2_col_box = UiThemeFactory.make_vbox(6)
	_p2_col_box.name = "P2DeviceList"
	p2_wrap.add_child(_p2_col_box)

	_summary_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_DOSSIER)
	_summary_lbl.name = "SideSelectSummaryLabel"
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_vb.add_child(_summary_lbl)

	_footer_row = UiThemeFactory.make_hbox(10)
	_footer_row.name = "SideSelectFooter"
	_footer_row.visible = show_action_footer
	main_vb.add_child(_footer_row)

	var hint_lbl := UiThemeFactory.make_label(
		"Pad: D-Pad / Stick ◀ ▶   •   Tastiera: A/D (P1) · ◀/▶ (P2)   •   Conferma: A / Invio",
		"caption",
		UiThemeFactory.COL_MUTED
	)
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_row.add_child(hint_lbl)

	_cancel_btn = Button.new()
	_cancel_btn.name = "SideSelectCancelBtn"
	_cancel_btn.text = "ANNULLA"
	_cancel_btn.visible = false
	_cancel_btn.pressed.connect(func() -> void: cancel_requested.emit())
	_footer_row.add_child(_cancel_btn)

	_confirm_btn = Button.new()
	_confirm_btn.name = "SideSelectConfirmBtn"
	_confirm_btn.text = "CONFERMA LATI"
	UiThemeFactory.style_button_colors(
		_confirm_btn, UiThemeFactory.COL_ACCENT, Color(0.08, 0.28, 0.14, 0.96), Color(-1, -1, -1, -1), 2
	)
	_confirm_btn.pressed.connect(confirm_selection)
	_footer_row.add_child(_confirm_btn)

	_apply_panel_styles()


func set_cancel_button_visible(enabled: bool) -> void:
	if _cancel_btn != null and is_instance_valid(_cancel_btn):
		_cancel_btn.visible = enabled


func _apply_panel_styles() -> void:
	var hc: bool = UiThemeFactory.is_high_contrast()
	if _root_panel != null and is_instance_valid(_root_panel):
		UiThemeFactory.apply_panel_style(
			_root_panel,
			UiThemeFactory.make_dark_glass_panel_style(
				UiThemeFactory.COL_HC_BORDER if hc else UiThemeFactory.COL_ACCENT,
				UiThemeFactory.COL_HC_PANEL if hc else Color(0.040, 0.068, 0.056, 0.92),
				2,
				12,
				16,
				12
			)
		)
	if _p1_col_panel != null and is_instance_valid(_p1_col_panel):
		UiThemeFactory.apply_panel_style(
			_p1_col_panel,
			UiThemeFactory.make_panel_style(
				UiThemeFactory.COL_HC_BORDER if hc else UiThemeFactory.COL_ACCENT,
				Color(0.06, 0.14, 0.09, 0.72),
				2,
				10,
				10,
				10
			)
		)
	if _center_col_panel != null and is_instance_valid(_center_col_panel):
		UiThemeFactory.apply_panel_style(
			_center_col_panel,
			UiThemeFactory.make_panel_style(
				UiThemeFactory.COL_HC_BORDER if hc else Color(0.85, 0.77, 0.60, 0.45),
				Color(0.05, 0.07, 0.08, 0.68),
				1,
				10,
				10,
				10
			)
		)
	if _p2_col_panel != null and is_instance_valid(_p2_col_panel):
		UiThemeFactory.apply_panel_style(
			_p2_col_panel,
			UiThemeFactory.make_panel_style(
				UiThemeFactory.COL_HC_BORDER if hc else UiThemeFactory.COL_CYAN,
				Color(0.05, 0.12, 0.16, 0.72),
				2,
				10,
				10,
				10
			)
		)


func refresh_devices() -> void:
	var prev_cfg: Dictionary = get_match_control_config()
	_entries.clear()
	(
		_entries
		. append(
			{
				"id": ENTRY_ID_KBM,
				"kind": "kbm",
				"device_id": -1,
				"label": "TASTIERA / MOUSE",
			}
		)
	)
	var im: Node = get_node_or_null("/root/InputManager")
	var pad_ids: Array[int] = []
	if im != null and im.has_method("get_connected_joypad_ids"):
		var raw_ids: Variant = im.call("get_connected_joypad_ids")
		if raw_ids is Array:
			for id_v: Variant in raw_ids:
				pad_ids.append(int(id_v))
	else:
		for raw_id: int in Input.get_connected_joypads():
			pad_ids.append(raw_id)
	pad_ids.sort()
	for dev_id: int in pad_ids:
		var pad_label: String = (
			str(im.call("get_joypad_display_name", dev_id))
			if (im != null and im.has_method("get_joypad_display_name"))
			else ("GAMEPAD #%d" % (dev_id + 1))
		)
		(
			_entries
			. append(
				{
					"id": "pad_%d" % dev_id,
					"kind": "pad",
					"device_id": dev_id,
					"label": "%s (#%d)" % [pad_label, dev_id],
				}
			)
		)

	# Drop assignments for disconnected joypads
	if not _p1_entry_id.is_empty() and not _has_entry(_p1_entry_id):
		_p1_entry_id = ""
	if not _p2_entry_id.is_empty() and not _has_entry(_p2_entry_id):
		_p2_entry_id = ""
	if _shared_kb_active:
		_p1_entry_id = ENTRY_ID_KBM
		_p2_entry_id = ENTRY_ID_KBM

	_rebuild_columns()
	var next_cfg: Dictionary = get_match_control_config()
	if next_cfg != prev_cfg:
		assignment_changed.emit(next_cfg)


func apply_config(cfg: Dictionary) -> void:
	_shared_kb_active = false
	_p1_entry_id = ""
	_p2_entry_id = ""

	var p1_scheme: String = str(cfg.get("p1_control_scheme", "")).strip_edges()
	var p2_scheme: String = str(cfg.get("p2_control_scheme", "")).strip_edges()
	var p2_mode: String = str(cfg.get("p2_control_mode", "cpu")).strip_edges()
	var p1_dev: int = int(cfg.get("p1_device_id", -1))
	var p2_dev: int = int(cfg.get("p2_device_id", -1))

	if p1_scheme.is_empty() and p2_scheme.is_empty():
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

	if (
		(p1_scheme == "kb_shared_p1" and p2_scheme == "kb_shared_p2")
		or (p1_scheme == "kb_shared_p2" and p2_scheme == "kb_shared_p1")
		or p2_mode == "shared_kb"
	):
		_shared_kb_active = true
		_p1_entry_id = ENTRY_ID_KBM
		_p2_entry_id = ENTRY_ID_KBM
	else:
		_p1_entry_id = _resolve_entry_id_for_slot(p1_scheme, p1_dev, 0)
		_p2_entry_id = _resolve_entry_id_for_slot(p2_scheme, p2_dev, 1)
		if not _p1_entry_id.is_empty() and _p1_entry_id == _p2_entry_id:
			_p2_entry_id = ""

	refresh_devices()


func _resolve_entry_id_for_slot(scheme: String, explicit_dev: int, fallback_slot_idx: int) -> String:
	if scheme == "cpu" or scheme.is_empty():
		return ""
	if scheme == "kbm_only" or scheme == "p1_default":
		return ENTRY_ID_KBM if scheme == "kbm_only" else ""
	if scheme.begins_with("pad_"):
		if explicit_dev >= 0:
			return "pad_%d" % explicit_dev
		var suffix: String = scheme.substr(4)
		if suffix.is_valid_int():
			return "pad_%d" % int(suffix)
		var im: Node = get_node_or_null("/root/InputManager")
		if im != null and im.has_method("get_joypad_device_for_slot"):
			var mapped: int = int(im.call("get_joypad_device_for_slot", fallback_slot_idx))
			if mapped >= 0:
				return "pad_%d" % mapped
	return ""


func get_match_control_config() -> Dictionary:
	if _shared_kb_active:
		return {
			"p2_control_mode": "shared_kb",
			"p1_control_scheme": "kb_shared_p1",
			"p2_control_scheme": "kb_shared_p2",
			"p1_device_id": -1,
			"p2_device_id": -1,
			"p2_is_local": true,
		}

	var p1_entry: Dictionary = _find_entry(_p1_entry_id)
	var p2_entry: Dictionary = _find_entry(_p2_entry_id)

	var p1_scheme: String = "p1_default"
	var p1_dev: int = -1
	var p2_scheme: String = "cpu"
	var p2_dev: int = -1

	if not p1_entry.is_empty():
		if str(p1_entry.get("kind", "")) == "pad":
			p1_dev = int(p1_entry.get("device_id", -1))
			p1_scheme = "pad_%d" % p1_dev
		else:
			p1_scheme = "kbm_only" if not p2_entry.is_empty() else "p1_default"

	if not p2_entry.is_empty():
		if str(p2_entry.get("kind", "")) == "pad":
			p2_dev = int(p2_entry.get("device_id", -1))
			p2_scheme = "pad_%d" % p2_dev
			if p1_entry.is_empty():
				p1_scheme = "kbm_only"
		else:
			if p1_entry.is_empty():
				# Keyboard placed on P2 with P1 empty -> shared keyboard split
				return {
					"p2_control_mode": "shared_kb",
					"p1_control_scheme": "kb_shared_p1",
					"p2_control_scheme": "kb_shared_p2",
					"p1_device_id": -1,
					"p2_device_id": -1,
					"p2_is_local": true,
				}
			p2_scheme = "kbm_only"

	var p2_mode: String = "cpu"
	if p2_scheme != "cpu":
		if p1_scheme.begins_with("pad_") and p2_scheme.begins_with("pad_"):
			p2_mode = "pad_vs_pad"
		elif p1_scheme == "kbm_only" or p2_scheme == "kbm_only":
			p2_mode = "kbm_vs_pad"
		else:
			p2_mode = "shared_kb"

	return {
		"p2_control_mode": p2_mode,
		"p1_control_scheme": p1_scheme,
		"p2_control_scheme": p2_scheme,
		"p1_device_id": p1_dev,
		"p2_device_id": p2_dev,
		"p2_is_local": p2_scheme != "cpu",
	}


func get_entry_side(entry_id: String) -> int:
	if _shared_kb_active and entry_id == ENTRY_ID_KBM:
		return SIDE_CENTER
	if _p1_entry_id == entry_id:
		return SIDE_P1
	if _p2_entry_id == entry_id:
		return SIDE_P2
	return SIDE_CENTER


func move_entry(entry_id: String, direction: int) -> bool:
	if direction == 0 or not _has_entry(entry_id):
		return false
	if _shared_kb_active and entry_id != ENTRY_ID_KBM:
		_shared_kb_active = false
		_p1_entry_id = ""
		_p2_entry_id = ""
	var cur_side: int = get_entry_side(entry_id)
	var target_side: int = clampi(cur_side + direction, SIDE_P1, SIDE_P2)
	return assign_entry_to_side(entry_id, target_side)


func assign_entry_to_side(entry_id: String, side: int) -> bool:
	if not _has_entry(entry_id):
		return false
	var target_side: int = clampi(side, SIDE_P1, SIDE_P2)

	if _shared_kb_active:
		if entry_id == ENTRY_ID_KBM:
			_shared_kb_active = false
			if target_side == SIDE_P1:
				_p1_entry_id = ENTRY_ID_KBM
				_p2_entry_id = ""
			elif target_side == SIDE_P2:
				_p1_entry_id = ""
				_p2_entry_id = ENTRY_ID_KBM
			else:
				_p1_entry_id = ""
				_p2_entry_id = ""
			_after_assignment_mutated()
			return true
		_shared_kb_active = false
		_p1_entry_id = ""
		_p2_entry_id = ""

	if target_side == SIDE_P1:
		if not _p1_entry_id.is_empty() and _p1_entry_id != entry_id:
			return false
		if _p2_entry_id == entry_id:
			_p2_entry_id = ""
		_p1_entry_id = entry_id
	elif target_side == SIDE_P2:
		if not _p2_entry_id.is_empty() and _p2_entry_id != entry_id:
			return false
		if _p1_entry_id == entry_id:
			_p1_entry_id = ""
		_p2_entry_id = entry_id
	else:
		if _p1_entry_id == entry_id:
			_p1_entry_id = ""
		if _p2_entry_id == entry_id:
			_p2_entry_id = ""

	_after_assignment_mutated()
	return true


func set_shared_keyboard_split(enabled: bool) -> void:
	if _shared_kb_active == enabled:
		return
	_shared_kb_active = enabled
	if enabled:
		_p1_entry_id = ENTRY_ID_KBM
		_p2_entry_id = ENTRY_ID_KBM
	else:
		_p1_entry_id = ENTRY_ID_KBM
		_p2_entry_id = ""
	_after_assignment_mutated()


func confirm_selection() -> void:
	var cfg: Dictionary = get_match_control_config()
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").call("play_sfx", "ui_select")
	selection_confirmed.emit(cfg)


func handle_device_input(event: InputEvent) -> bool:
	if not input_active or not visible:
		return false

	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return false
		var entry_id: String = "pad_%d" % jb.device
		if not _has_entry(entry_id):
			refresh_devices()
		match jb.button_index:
			JOY_BUTTON_DPAD_LEFT:
				if move_entry(entry_id, -1):
					_play_move_sfx()
				return true
			JOY_BUTTON_DPAD_RIGHT:
				if move_entry(entry_id, 1):
					_play_move_sfx()
				return true
			JOY_BUTTON_A:
				confirm_selection()
				return true
			JOY_BUTTON_B:
				var side: int = get_entry_side(entry_id)
				if side != SIDE_CENTER:
					assign_entry_to_side(entry_id, SIDE_CENTER)
					_play_move_sfx()
					return true
				cancel_requested.emit()
				return true
		return false

	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis != JOY_AXIS_LEFT_X:
			return false
		var prev_dir: int = int(_stick_latches.get(jm.device, 0))
		var cur_dir: int = prev_dir
		if jm.axis_value <= -STICK_ACTIVATE_THRESHOLD:
			cur_dir = -1
		elif jm.axis_value >= STICK_ACTIVATE_THRESHOLD:
			cur_dir = 1
		elif absf(jm.axis_value) <= STICK_RELEASE_THRESHOLD:
			cur_dir = 0
		_stick_latches[jm.device] = cur_dir
		if cur_dir != 0 and cur_dir != prev_dir:
			var entry_id: String = "pad_%d" % jm.device
			if not _has_entry(entry_id):
				refresh_devices()
			if move_entry(entry_id, cur_dir):
				_play_move_sfx()
			return true
		return false

	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return false
		var code: Key = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		if code == KEY_A:
			return _handle_keyboard_dir(-1, false)
		if code == KEY_D:
			return _handle_keyboard_dir(1, false)
		if code == KEY_LEFT:
			return _handle_keyboard_dir(-1, true)
		if code == KEY_RIGHT:
			return _handle_keyboard_dir(1, true)
		if code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
			confirm_selection()
			return true
		if code == KEY_ESCAPE:
			cancel_requested.emit()
			return true
		return false

	return false


func _handle_keyboard_dir(dir: int, is_arrow_key: bool) -> bool:
	if _shared_kb_active:
		if not is_arrow_key and dir == 1:
			# P1 (A/D) leaves shared split -> P2 stays on keyboard
			_shared_kb_active = false
			_p1_entry_id = ""
			_p2_entry_id = ENTRY_ID_KBM
			_after_assignment_mutated()
			_play_move_sfx()
			return true
		if is_arrow_key and dir == -1:
			# P2 (Arrows) leaves shared split -> P1 stays on keyboard
			_shared_kb_active = false
			_p1_entry_id = ENTRY_ID_KBM
			_p2_entry_id = ""
			_after_assignment_mutated()
			_play_move_sfx()
			return true
		return true

	var kb_side: int = get_entry_side(ENTRY_ID_KBM)
	# Allow claiming the opposite empty side with the other keyboard half for shared split
	if kb_side == SIDE_P1 and is_arrow_key and dir == 1 and _p2_entry_id.is_empty():
		set_shared_keyboard_split(true)
		_play_move_sfx()
		return true
	if kb_side == SIDE_P2 and not is_arrow_key and dir == -1 and _p1_entry_id.is_empty():
		set_shared_keyboard_split(true)
		_play_move_sfx()
		return true

	if move_entry(ENTRY_ID_KBM, dir):
		_play_move_sfx()
	return true


func _on_toggle_shared_keyboard() -> void:
	set_shared_keyboard_split(not _shared_kb_active)
	_play_move_sfx()


func _after_assignment_mutated() -> void:
	_rebuild_columns()
	assignment_changed.emit(get_match_control_config())


func _play_move_sfx() -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").call("play_sfx", "ui_beep")


func _has_entry(entry_id: String) -> bool:
	return not _find_entry(entry_id).is_empty()


func _find_entry(entry_id: String) -> Dictionary:
	for entry: Dictionary in _entries:
		if str(entry.get("id", "")) == entry_id:
			return entry
	return {}


func _clear_box(box: VBoxContainer) -> void:
	if box == null or not is_instance_valid(box):
		return
	for ch: Node in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


func _rebuild_columns() -> void:
	if _p1_col_box == null or _center_col_box == null or _p2_col_box == null:
		return
	_clear_box(_p1_col_box)
	_clear_box(_center_col_box)
	_clear_box(_p2_col_box)

	if _shared_kb_active:
		(
			_p1_col_box
			. add_child(
				_make_device_card(
					{
						"id": ENTRY_ID_KBM,
						"kind": "kbm",
						"device_id": -1,
						"label": "TASTIERA P1 (WASD + F/G/E)",
					},
					SIDE_P1
				)
			)
		)
		(
			_p2_col_box
			. add_child(
				_make_device_card(
					{
						"id": ENTRY_ID_KBM,
						"kind": "kbm",
						"device_id": -1,
						"label": "TASTIERA P2 (FRECCE + J/K/L)",
					},
					SIDE_P2
				)
			)
		)
	else:
		var p1_entry: Dictionary = _find_entry(_p1_entry_id)
		if not p1_entry.is_empty():
			_p1_col_box.add_child(_make_device_card(p1_entry, SIDE_P1))
		else:
			_p1_col_box.add_child(
				_make_empty_slot_card(
					"P1 (PREDEFINITO)", GamepadReconnectModal.ICON_MODE_KEYBOARD, UiThemeFactory.COL_MUTED
				)
			)

		var p2_entry: Dictionary = _find_entry(_p2_entry_id)
		if not p2_entry.is_empty():
			_p2_col_box.add_child(_make_device_card(p2_entry, SIDE_P2))
		else:
			_p2_col_box.add_child(
				_make_empty_slot_card(
					"CPU (IA AUTOMATICA)", GamepadReconnectModal.ICON_MODE_CPU, UiThemeFactory.COL_CYAN
				)
			)

	var unassigned_count: int = 0
	for entry: Dictionary in _entries:
		var eid: String = str(entry.get("id", ""))
		if _shared_kb_active and eid == ENTRY_ID_KBM:
			continue
		if eid == _p1_entry_id or eid == _p2_entry_id:
			continue
		_center_col_box.add_child(_make_device_card(entry, SIDE_CENTER))
		unassigned_count += 1

	if unassigned_count == 0:
		var empty_lbl := UiThemeFactory.make_label(
			"Tutti i dispositivi sono assegnati.", "caption", UiThemeFactory.COL_MUTED
		)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_center_col_box.add_child(empty_lbl)

	_refresh_footer_state()


func _make_empty_slot_card(label_text: String, icon_mode: String, col: Color) -> PanelContainer:
	var card := PanelContainer.new()
	UiThemeFactory.apply_panel_style(
		card,
		UiThemeFactory.make_panel_style(Color(col.r, col.g, col.b, 0.35), Color(col.r, col.g, col.b, 0.08), 1, 8, 8, 8)
	)
	var hb := UiThemeFactory.make_hbox(8)
	card.add_child(hb)
	var badge := GamepadReconnectModal.DeviceIconBadge.new(icon_mode, col, Vector2(36, 36))
	hb.add_child(badge)
	var lbl := UiThemeFactory.make_label(label_text, "caption", col)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(lbl)
	return card


func _make_device_card(entry: Dictionary, side: int) -> PanelContainer:
	var eid: String = str(entry.get("id", ""))
	var is_pad: bool = str(entry.get("kind", "")) == "pad"
	var accent: Color = (
		UiThemeFactory.COL_ACCENT
		if side == SIDE_P1
		else (UiThemeFactory.COL_CYAN if side == SIDE_P2 else UiThemeFactory.COL_DOSSIER)
	)
	var card := PanelContainer.new()
	card.name = "DeviceCard_%s_%d" % [eid, side + 1]
	UiThemeFactory.apply_panel_style(
		card,
		UiThemeFactory.make_panel_style(
			Color(accent.r, accent.g, accent.b, 0.72), Color(accent.r, accent.g, accent.b, 0.14), 1, 8, 8, 8
		)
	)

	var vb := UiThemeFactory.make_vbox(6)
	card.add_child(vb)

	var top_row := UiThemeFactory.make_hbox(8)
	vb.add_child(top_row)

	var icon_mode: String = GamepadReconnectModal.ICON_MODE_PAD if is_pad else GamepadReconnectModal.ICON_MODE_KEYBOARD
	var badge := GamepadReconnectModal.DeviceIconBadge.new(icon_mode, accent, Vector2(36, 36))
	top_row.add_child(badge)

	var name_lbl := UiThemeFactory.make_label(str(entry.get("label", eid)), "caption", UiThemeFactory.COL_TEXT)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_row.add_child(name_lbl)

	var btn_row := UiThemeFactory.make_hbox(6)
	vb.add_child(btn_row)

	if side == SIDE_CENTER:
		var left_btn := Button.new()
		left_btn.name = "AssignP1_" + eid
		left_btn.text = "◀ P1"
		left_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_btn.disabled = (not _shared_kb_active and not _p1_entry_id.is_empty())
		left_btn.pressed.connect(
			func() -> void:
				if assign_entry_to_side(eid, SIDE_P1):
					_play_move_sfx()
		)
		btn_row.add_child(left_btn)

		var right_btn := Button.new()
		right_btn.name = "AssignP2_" + eid
		right_btn.text = "P2 ▶"
		right_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_btn.disabled = (not _shared_kb_active and not _p2_entry_id.is_empty())
		right_btn.pressed.connect(
			func() -> void:
				if assign_entry_to_side(eid, SIDE_P2):
					_play_move_sfx()
		)
		btn_row.add_child(right_btn)
	else:
		var unassign_btn := Button.new()
		unassign_btn.name = "Unassign_" + eid + "_" + str(side + 1)
		unassign_btn.text = "RIMUOVI ▶" if side == SIDE_P1 else "◀ RIMUOVI"
		unassign_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		unassign_btn.pressed.connect(
			func() -> void:
				if _shared_kb_active and eid == ENTRY_ID_KBM:
					var keep_side: int = SIDE_P2 if side == SIDE_P1 else SIDE_P1
					assign_entry_to_side(ENTRY_ID_KBM, keep_side)
				else:
					assign_entry_to_side(eid, SIDE_CENTER)
				_play_move_sfx()
		)
		btn_row.add_child(unassign_btn)

	return card


func _refresh_footer_state() -> void:
	if _shared_kb_btn != null and is_instance_valid(_shared_kb_btn):
		_shared_kb_btn.text = ("✓ TASTIERA CONDIVISA ATTIVA" if _shared_kb_active else "TASTIERA CONDIVISA (P1 + P2)")
		if _shared_kb_active:
			UiThemeFactory.style_button_colors(
				_shared_kb_btn, UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.94), Color(-1, -1, -1, -1), 2
			)
		else:
			UiThemeFactory.style_button_colors(
				_shared_kb_btn, UiThemeFactory.COL_DOSSIER, UiThemeFactory.COL_GLASS_BG, Color(-1, -1, -1, -1), 1
			)

	if _summary_lbl != null and is_instance_valid(_summary_lbl):
		var cfg: Dictionary = get_match_control_config()
		var mode_tag: String = "2P LOCALE" if bool(cfg.get("p2_is_local", false)) else "1P VS CPU"
		_summary_lbl.text = (
			"MODALITA': %s   |   P1: %s   |   P2: %s"
			% [
				mode_tag,
				_format_scheme_label(str(cfg.get("p1_control_scheme", "p1_default")), int(cfg.get("p1_device_id", -1))),
				_format_scheme_label(str(cfg.get("p2_control_scheme", "cpu")), int(cfg.get("p2_device_id", -1))),
			]
		)


func _format_scheme_label(scheme: String, dev_id: int) -> String:
	if scheme == "cpu":
		return "CPU"
	if scheme == "kb_shared_p1":
		return "TASTIERA (P1)"
	if scheme == "kb_shared_p2":
		return "TASTIERA (P2)"
	if scheme == "kbm_only":
		return "TASTIERA / MOUSE"
	if scheme == "p1_default":
		return "TASTIERA / PAD PREDEFINITO"
	if scheme.begins_with("pad_"):
		var resolved_id: int = dev_id
		if resolved_id < 0 and scheme.substr(4).is_valid_int():
			resolved_id = int(scheme.substr(4))
		var im: Node = get_node_or_null("/root/InputManager")
		if im != null and im.has_method("get_joypad_display_name") and resolved_id >= 0:
			return "%s (#%d)" % [str(im.call("get_joypad_display_name", resolved_id)), resolved_id]
		return "GAMEPAD #%d" % maxi(0, resolved_id)
	return scheme.to_upper()
