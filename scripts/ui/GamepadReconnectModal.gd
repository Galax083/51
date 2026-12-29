class_name GamepadReconnectModal
extends Control

## Pause-safe Dark Glass Industrial per-player controller reconnect modal (`Alpha 0.7`).
## Runs with PROCESS_MODE_WHEN_PAUSED over a frozen TournamentMatch arena.

signal pad_assigned(player_slot: int, device_id: int)
signal keyboard_fallback_requested(player_slot: int)
signal resume_requested
signal return_to_hub_requested

const ICON_MODE_PAD := "pad"
const ICON_MODE_DISCONNECTED := "disconnected"
const ICON_MODE_KEYBOARD := "keyboard"
const ICON_MODE_CPU := "cpu"


class DeviceIconBadge:
	extends PanelContainer
	var icon_mode: String = ICON_MODE_PAD:
		set(v):
			icon_mode = v
			if _canvas != null:
				_canvas.queue_redraw()
	var icon_color: Color = UiThemeFactory.COL_ACCENT:
		set(v):
			icon_color = v
			_apply_box_style()
			if _canvas != null:
				_canvas.queue_redraw()

	var _canvas: Control = null

	func _init(
		mode: String = ICON_MODE_PAD, col: Color = UiThemeFactory.COL_ACCENT, sz: Vector2 = Vector2(48, 48)
	) -> void:
		icon_mode = mode
		icon_color = col
		custom_minimum_size = sz
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_apply_box_style()
		_canvas = _IconDrawCanvas.new(self)
		add_child(_canvas)

	func _apply_box_style() -> void:
		UiThemeFactory.apply_panel_style(
			self,
			UiThemeFactory.make_panel_style(
				Color(icon_color.r, icon_color.g, icon_color.b, 0.45),
				Color(icon_color.r, icon_color.g, icon_color.b, 0.14),
				1,
				8,
				0,
				0
			)
		)


class _IconDrawCanvas:
	extends Control
	var _owner_badge: DeviceIconBadge = null

	func _init(owner_badge: DeviceIconBadge) -> void:
		_owner_badge = owner_badge
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if _owner_badge == null:
			return
		var col: Color = _owner_badge.icon_color
		var mode: String = _owner_badge.icon_mode
		var c: Vector2 = size * 0.5
		if mode == ICON_MODE_KEYBOARD:
			var r := Rect2(c - Vector2(12.0, 7.5), Vector2(24.0, 15.0))
			draw_rect(r, col, false, 1.8)
			for i: int in range(4):
				var kx: float = r.position.x + 3.5 + float(i) * 5.0
				draw_line(Vector2(kx, r.position.y + 4.5), Vector2(kx + 2.5, r.position.y + 4.5), col, 1.6)
			draw_line(
				Vector2(r.position.x + 5.0, r.position.y + 10.5),
				Vector2(r.position.x + 19.0, r.position.y + 10.5),
				col,
				1.8
			)
		elif mode == ICON_MODE_CPU:
			var r := Rect2(c - Vector2(9.0, 9.0), Vector2(18.0, 18.0))
			draw_rect(r, col, false, 1.8)
			draw_rect(Rect2(c - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color(col.r, col.g, col.b, 0.45), true)
			for offset: float in [-4.5, 0.0, 4.5]:
				draw_line(
					Vector2(r.position.x + 9.0 + offset, r.position.y - 3.5),
					Vector2(r.position.x + 9.0 + offset, r.position.y),
					col,
					1.5
				)
				draw_line(
					Vector2(r.position.x + 9.0 + offset, r.end.y),
					Vector2(r.position.x + 9.0 + offset, r.end.y + 3.5),
					col,
					1.5
				)
				draw_line(
					Vector2(r.position.x - 3.5, r.position.y + 9.0 + offset),
					Vector2(r.position.x, r.position.y + 9.0 + offset),
					col,
					1.5
				)
				draw_line(
					Vector2(r.end.x, r.position.y + 9.0 + offset),
					Vector2(r.end.x + 3.5, r.position.y + 9.0 + offset),
					col,
					1.5
				)
		else:
			# Stylized gamepad body
			var body_pts := PackedVector2Array(
				[
					c + Vector2(-9.0, -7.0),
					c + Vector2(9.0, -7.0),
					c + Vector2(13.0, -2.0),
					c + Vector2(11.5, 7.5),
					c + Vector2(7.0, 7.5),
					c + Vector2(4.0, 3.0),
					c + Vector2(-4.0, 3.0),
					c + Vector2(-7.0, 7.5),
					c + Vector2(-11.5, 7.5),
					c + Vector2(-13.0, -2.0),
					c + Vector2(-9.0, -7.0),
				]
			)
			draw_polyline(body_pts, col, 1.8, true)
			# D-pad
			draw_line(c + Vector2(-8.0, -2.0), c + Vector2(-4.0, -2.0), col, 1.6)
			draw_line(c + Vector2(-6.0, -4.0), c + Vector2(-6.0, 0.0), col, 1.6)
			# Face buttons
			draw_circle(c + Vector2(5.5, -3.0), 1.3, col)
			draw_circle(c + Vector2(8.0, -0.8), 1.3, col)
			if mode == ICON_MODE_DISCONNECTED:
				draw_line(c + Vector2(-12.0, -11.0), c + Vector2(12.0, 11.0), col, 2.2, true)


var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _scrim: ColorRect = null
var _modal_panel: PanelContainer = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _return_btn: Button = null
var _resume_btn: Button = null
var _dividers: Array[ColorRect] = []
var _refreshing_hc: bool = false

var _slot_state: Dictionary = {
	1: {"active": true, "is_cpu": false, "connected": true, "mode": "kbm", "device_id": -1, "label": ""},
	2: {"active": false, "is_cpu": true, "connected": true, "mode": "cpu", "device_id": -1, "label": "CPU"},
}
var _slot_ui: Dictionary = {}


func _init() -> void:
	name = "GamepadReconnectModal"
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	UiThemeFactory.apply_shared_theme(self)
	_build_ui()
	_refresh_all_slots()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()


func _connect_signals() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb_set):
			gs.connect("settings_changed", cb_set)
		var cb_loc := Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and not gs.is_connected("locale_changed", cb_loc):
			gs.connect("locale_changed", cb_loc)


func _disconnect_signals() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_set):
			gs.disconnect("settings_changed", cb_set)
		var cb_loc := Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and gs.is_connected("locale_changed", cb_loc):
			gs.disconnect("locale_changed", cb_loc)


func _on_settings_changed() -> void:
	refresh_high_contrast()


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_localized_texts()


func _refresh_localized_texts() -> void:
	if _title_lbl != null and is_instance_valid(_title_lbl):
		_title_lbl.text = tr("RECONNECT_MODAL_TITLE")
	if _subtitle_lbl != null and is_instance_valid(_subtitle_lbl):
		_subtitle_lbl.text = tr("RECONNECT_MODAL_SUBTITLE")
	if _return_btn != null and is_instance_valid(_return_btn):
		_return_btn.text = tr("RECONNECT_BTN_RETURN_BUNKER")
	if _resume_btn != null and is_instance_valid(_resume_btn):
		_resume_btn.text = tr("RECONNECT_BTN_RESUME_MATCH")
	for slot: int in [1, 2]:
		var ui: Dictionary = _slot_ui.get(slot, {})
		var kbm_btn: Button = ui.get("kbm_btn") as Button
		if kbm_btn != null and is_instance_valid(kbm_btn):
			kbm_btn.text = tr("RECONNECT_BTN_SWITCH_KBM")
	_refresh_all_slots()


func refresh_high_contrast() -> void:
	if _refreshing_hc:
		return
	_refreshing_hc = true
	var hc: bool = UiThemeFactory.is_high_contrast()
	UiThemeFactory.apply_shared_theme(self)
	if _scrim != null and is_instance_valid(_scrim):
		_scrim.color = UiThemeFactory.COL_HC_BG if hc else Color(0.02, 0.038, 0.028, 0.76)
	if _modal_panel != null and is_instance_valid(_modal_panel):
		var modal_sb: StyleBoxFlat = UiThemeFactory.make_dark_glass_panel_style(
			UiThemeFactory.COL_ACCENT, Color(0.044, 0.070, 0.056, 0.94), 2, 14, 34, 29
		)
		UiThemeFactory.apply_panel_style(_modal_panel, modal_sb)
	if _title_lbl != null and is_instance_valid(_title_lbl):
		UiThemeFactory.style_outlined_label(
			_title_lbl, 30, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT, 3
		)
	if _subtitle_lbl != null and is_instance_valid(_subtitle_lbl):
		UiThemeFactory.set_text_color(_subtitle_lbl, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_DOSSIER)
	for div: ColorRect in _dividers:
		if div != null and is_instance_valid(div):
			div.color = UiThemeFactory.COL_HC_BORDER if hc else Color(1.0, 1.0, 1.0, 0.12)
	_refresh_all_slots()
	UiThemeFactory.refresh_node_high_contrast(self)
	_refreshing_hc = false


func _build_ui() -> void:
	_dividers.clear()
	var hc: bool = UiThemeFactory.is_high_contrast()
	_scrim = ColorRect.new()
	_scrim.name = "ModalDimScrim"
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = UiThemeFactory.COL_HC_BG if hc else Color(0.02, 0.038, 0.028, 0.76)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var outer_margin := UiThemeFactory.make_margin(28, 24, 28, 24)
	center.add_child(outer_margin)

	_modal_panel = PanelContainer.new()
	_modal_panel.name = "ReconnectGlassPanel"
	_modal_panel.custom_minimum_size = Vector2(880, 0)
	var modal_sb: StyleBoxFlat = UiThemeFactory.make_dark_glass_panel_style(
		UiThemeFactory.COL_ACCENT, Color(0.044, 0.070, 0.056, 0.94), 2, 14, 34, 29
	)
	UiThemeFactory.apply_panel_style(_modal_panel, modal_sb)
	UiThemeFactory.attach_glass_blur_backdrop(_modal_panel, Color(0.032, 0.054, 0.042, 0.80), 3.0)
	UiThemeFactory.add_corner_brackets(_modal_panel, UiThemeFactory.COL_ACCENT, 22.0, 1.4)
	outer_margin.add_child(_modal_panel)

	var root_vbox := UiThemeFactory.make_vbox(22)
	_modal_panel.add_child(root_vbox)

	# --- HEADER ---
	var header_row := UiThemeFactory.make_hbox(16)
	root_vbox.add_child(header_row)

	var alert_icon := DeviceIconBadge.new(ICON_MODE_PAD, UiThemeFactory.COL_DANGER, Vector2(48, 48))
	header_row.add_child(alert_icon)

	var title_col := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_XS)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title_col)

	_title_lbl = Label.new()
	_title_lbl.name = "ReconnectModalTitle"
	_title_lbl.text = tr("RECONNECT_MODAL_TITLE")
	UiThemeFactory.style_outlined_label(
		_title_lbl, 30, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT, 3
	)
	title_col.add_child(_title_lbl)

	_subtitle_lbl = UiThemeFactory.make_label(
		tr("RECONNECT_MODAL_SUBTITLE"),
		"label",
		UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_DOSSIER,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_subtitle_lbl.name = "ReconnectModalSubtitle"
	title_col.add_child(_subtitle_lbl)

	root_vbox.add_child(_make_divider())

	# --- BODY: TWO SIDE-BY-SIDE PLAYER SLOT CARDS ---
	var slots_row := UiThemeFactory.make_hbox(22)
	slots_row.name = "PlayerSlotsGrid"
	root_vbox.add_child(slots_row)

	_slot_ui[1] = _build_slot_card(1, slots_row)
	_slot_ui[2] = _build_slot_card(2, slots_row)

	root_vbox.add_child(_make_divider())

	# --- FOOTER ACTION BAR ---
	var footer_row := UiThemeFactory.make_hbox(16)
	footer_row.name = "ReconnectFooterBar"
	root_vbox.add_child(footer_row)

	_return_btn = Button.new()
	_return_btn.name = "ReturnToBunkerButton"
	_return_btn.text = tr("RECONNECT_BTN_RETURN_BUNKER")
	_return_btn.custom_minimum_size = Vector2(180, 44)
	_return_btn.pressed.connect(_on_return_pressed)
	footer_row.add_child(_return_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_row.add_child(spacer)

	_resume_btn = Button.new()
	_resume_btn.name = "ResumeMatchButton"
	_resume_btn.text = tr("RECONNECT_BTN_RESUME_MATCH")
	_resume_btn.custom_minimum_size = Vector2(210, 44)
	_resume_btn.disabled = true
	_resume_btn.pressed.connect(_on_resume_pressed)
	_style_resume_button(false)
	footer_row.add_child(_resume_btn)


func _make_divider() -> ColorRect:
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	div.color = UiThemeFactory.COL_HC_BORDER if UiThemeFactory.is_high_contrast() else Color(1.0, 1.0, 1.0, 0.12)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dividers.append(div)
	return div


func _build_slot_card(slot: int, parent: Control) -> Dictionary:
	var card := PanelContainer.new()
	card.name = "PlayerSlotCardP%d" % slot
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(360, 224)
	parent.add_child(card)

	var vbox := UiThemeFactory.make_vbox(18)
	card.add_child(vbox)

	# Top row: Slot Title + Status Pill
	var head := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
	vbox.add_child(head)

	var title_lbl := UiThemeFactory.make_label(
		tr("RECONNECT_PLAYER_SLOT_FMT") % [slot, slot],
		"19",
		UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lbl)

	var badge_panel := PanelContainer.new()
	badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_lbl := UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	badge_panel.add_child(badge_lbl)
	head.add_child(badge_panel)

	# Middle row: Icon + Device/Prompt text
	var mid := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_LG)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(mid)

	var icon_badge := DeviceIconBadge.new(ICON_MODE_PAD, UiThemeFactory.COL_ACCENT, Vector2(48, 48))
	mid.add_child(icon_badge)

	var status_lbl := UiThemeFactory.make_label("", "body", UiThemeFactory.COL_TEXT)
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_child(status_lbl)

	# Bottom action: Passa a Tastiera / Mouse (+ height-matched spacer when hidden)
	var kbm_btn := Button.new()
	kbm_btn.name = "FallbackKeyboardButtonP%d" % slot
	kbm_btn.text = tr("RECONNECT_BTN_SWITCH_KBM")
	kbm_btn.custom_minimum_size = Vector2(0, 42)
	kbm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kbm_btn.pressed.connect(_on_kbm_fallback_pressed.bind(slot))
	vbox.add_child(kbm_btn)

	var kbm_spacer := Control.new()
	kbm_spacer.custom_minimum_size = Vector2(0, 42)
	kbm_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kbm_spacer.visible = false
	vbox.add_child(kbm_spacer)

	return {
		"card": card,
		"title_lbl": title_lbl,
		"badge_panel": badge_panel,
		"badge_lbl": badge_lbl,
		"icon_badge": icon_badge,
		"status_lbl": status_lbl,
		"kbm_btn": kbm_btn,
		"kbm_spacer": kbm_spacer,
	}


func open_modal(p1_info: Dictionary, p2_info: Dictionary) -> void:
	_slot_state[1] = p1_info.duplicate(true)
	_slot_state[2] = p2_info.duplicate(true)
	visible = true
	_refresh_localized_texts()
	var initial_focus: Control = _get_preferred_focus_control()
	_focus_scope.open(self, initial_focus, _return_btn)


func update_slots(p1_info: Dictionary, p2_info: Dictionary) -> void:
	_slot_state[1] = p1_info.duplicate(true)
	_slot_state[2] = p2_info.duplicate(true)
	_refresh_all_slots()
	if visible and is_all_ready():
		call_deferred("_focus_resume_button_if_ready")


func _focus_resume_button_if_ready() -> void:
	if not visible or not is_all_ready():
		return
	if _resume_btn != null and is_instance_valid(_resume_btn):
		UiFocusManager.safe_grab_focus(_resume_btn)


func close_modal() -> void:
	visible = false
	_focus_scope.close(false)


func is_all_ready() -> bool:
	for slot: int in [1, 2]:
		var info: Dictionary = _slot_state[slot]
		if bool(info.get("is_cpu", false)):
			continue
		if not bool(info.get("connected", false)):
			return false
	return true


func get_first_disconnected_slot() -> int:
	for slot: int in [1, 2]:
		var info: Dictionary = _slot_state[slot]
		if bool(info.get("is_cpu", false)):
			continue
		if not bool(info.get("connected", false)):
			return slot
	return 0


func is_device_bound_to_connected_slot(device_id: int) -> bool:
	if device_id < 0:
		return false
	for slot: int in [1, 2]:
		var info: Dictionary = _slot_state[slot]
		if bool(info.get("is_cpu", false)):
			continue
		if bool(info.get("connected", false)) and int(info.get("device_id", -1)) == device_id:
			return true
	return false


func _get_preferred_focus_control() -> Control:
	if is_all_ready() and _resume_btn != null:
		return _resume_btn
	for slot: int in [1, 2]:
		var info: Dictionary = _slot_state[slot]
		if not bool(info.get("is_cpu", false)) and not bool(info.get("connected", false)):
			var ui: Dictionary = _slot_ui.get(slot, {})
			var btn: Button = ui.get("kbm_btn") as Button
			if btn != null and btn.visible and not btn.disabled:
				return btn
	return _return_btn


func _refresh_all_slots() -> void:
	if _slot_ui.is_empty():
		return
	for slot: int in [1, 2]:
		_refresh_slot_card(slot)
	var ready_to_resume: bool = is_all_ready()
	if _resume_btn != null:
		_resume_btn.disabled = not ready_to_resume
		_style_resume_button(ready_to_resume)


func _refresh_slot_card(slot: int) -> void:
	var ui: Dictionary = _slot_ui.get(slot, {})
	if ui.is_empty():
		return
	var info: Dictionary = _slot_state[slot]
	var is_cpu: bool = bool(info.get("is_cpu", false))
	var connected: bool = bool(info.get("connected", false))
	var mode: String = str(info.get("mode", "kbm"))
	var label_txt: String = str(info.get("label", ""))

	var card: PanelContainer = ui["card"] as PanelContainer
	var title_lbl: Label = ui["title_lbl"] as Label
	var badge_panel: PanelContainer = ui["badge_panel"] as PanelContainer
	var badge_lbl: Label = ui["badge_lbl"] as Label
	var icon_badge: DeviceIconBadge = ui["icon_badge"] as DeviceIconBadge
	var status_lbl: Label = ui["status_lbl"] as Label
	var kbm_btn: Button = ui["kbm_btn"] as Button
	var kbm_spacer: Control = ui["kbm_spacer"] as Control

	title_lbl.text = (
		tr("RECONNECT_PLAYER_CPU_FMT") % slot if is_cpu else tr("RECONNECT_PLAYER_SLOT_FMT") % [slot, slot]
	)

	var border_col: Color = UiThemeFactory.COL_ACCENT
	var bg_col: Color = Color(0.050, 0.102, 0.068, 0.86)
	var badge_text: String = tr("RECONNECT_STATUS_CONNECTED")
	var badge_col: Color = UiThemeFactory.COL_ACCENT

	if is_cpu:
		border_col = UiThemeFactory.COL_DOSSIER
		bg_col = Color(0.062, 0.082, 0.105, 0.78)
		badge_text = "CPU"
		badge_col = UiThemeFactory.COL_CYAN
		icon_badge.icon_mode = ICON_MODE_CPU
		icon_badge.icon_color = UiThemeFactory.COL_CYAN
		status_lbl.text = label_txt if not label_txt.is_empty() else tr("RECONNECT_STATUS_CPU_CONTROLLED")
		UiThemeFactory.apply_heading(status_lbl)
		kbm_btn.visible = false
		kbm_spacer.visible = true
	elif not connected:
		border_col = UiThemeFactory.COL_DANGER
		bg_col = Color(0.118, 0.052, 0.062, 0.86)
		badge_text = tr("RECONNECT_STATUS_DISCONNECTED")
		badge_col = UiThemeFactory.COL_DANGER
		icon_badge.icon_mode = ICON_MODE_DISCONNECTED
		icon_badge.icon_color = UiThemeFactory.COL_DANGER
		status_lbl.text = tr("RECONNECT_PROMPT_PRESS_PAD")
		UiThemeFactory.apply_label(status_lbl)
		kbm_btn.visible = true
		kbm_btn.disabled = false
		kbm_spacer.visible = false
	else:
		border_col = UiThemeFactory.COL_ACCENT
		bg_col = Color(0.050, 0.102, 0.068, 0.86)
		if mode == "kbm":
			badge_text = tr("RECONNECT_STATUS_KEYBOARD")
			badge_col = UiThemeFactory.COL_ACCENT
			icon_badge.icon_mode = ICON_MODE_KEYBOARD
			icon_badge.icon_color = UiThemeFactory.COL_ACCENT
			status_lbl.text = label_txt if not label_txt.is_empty() else tr("INPUT_DEVICE_KBM")
		else:
			badge_text = tr("RECONNECT_STATUS_CONNECTED")
			badge_col = UiThemeFactory.COL_ACCENT
			icon_badge.icon_mode = ICON_MODE_PAD
			icon_badge.icon_color = UiThemeFactory.COL_ACCENT
			status_lbl.text = label_txt if not label_txt.is_empty() else tr("RECONNECT_DEVICE_GAMEPAD")
		UiThemeFactory.apply_font_size(status_lbl, 20)
		kbm_btn.visible = false
		kbm_spacer.visible = true

	var hc: bool = UiThemeFactory.is_high_contrast()
	icon_badge._apply_box_style()
	var card_sb: StyleBoxFlat = UiThemeFactory.make_panel_style(
		Color(border_col.r, border_col.g, border_col.b, 0.68), bg_col, 2, 10, 22, 20
	)
	UiThemeFactory.apply_panel_style(card, card_sb)

	var pill_sb: StyleBoxFlat = UiThemeFactory.make_capsule_chip_style(
		Color(badge_col.r, badge_col.g, badge_col.b, 0.18), Color(badge_col.r, badge_col.g, badge_col.b, 0.52), 6, 10, 3
	)
	UiThemeFactory.apply_panel_style(badge_panel, pill_sb)
	badge_lbl.text = badge_text
	UiThemeFactory.set_text_color(badge_lbl, UiThemeFactory.COL_HC_TEXT if hc else badge_col.lightened(0.18))
	UiThemeFactory.set_text_color(title_lbl, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT)
	UiThemeFactory.set_text_color(status_lbl, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT)


func _style_resume_button(enabled: bool) -> void:
	if _resume_btn == null:
		return
	var hc: bool = UiThemeFactory.is_high_contrast()
	var col: Color = UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_ACCENT
	if enabled:
		var normal_sb: StyleBoxFlat = UiThemeFactory.make_button_style(
			UiThemeFactory.COL_HC_BORDER if hc else col,
			UiThemeFactory.COL_HC_PANEL if hc else Color(col.r, col.g, col.b, 0.24),
			2
		)
		var hover_sb: StyleBoxFlat = UiThemeFactory.make_button_style(
			UiThemeFactory.COL_HC_FOCUS if hc else col,
			UiThemeFactory.COL_HC_FOCUS if hc else Color(col.r, col.g, col.b, 0.88),
			2
		)
		UiThemeFactory.apply_button_states(_resume_btn, normal_sb, hover_sb)
		UiThemeFactory.set_text_color(_resume_btn, UiThemeFactory.COL_HC_TEXT if hc else col.lightened(0.25))
		UiThemeFactory.set_text_color(_resume_btn, UiThemeFactory.COL_TEXT_DARK, "font_hover_color")
	else:
		var dis_sb: StyleBoxFlat = UiThemeFactory.make_button_style(
			Color(0.68, 0.74, 0.82, 1.0) if hc else Color(col.r, col.g, col.b, 0.28),
			UiThemeFactory.COL_HC_BG if hc else Color(col.r, col.g, col.b, 0.10),
			2 if hc else 1
		)
		UiThemeFactory.apply_button_states(_resume_btn, null, null, null, null, dis_sb)
		UiThemeFactory.set_text_color(
			_resume_btn,
			Color(0.76, 0.82, 0.90, 0.92) if hc else Color(col.r, col.g, col.b, 0.45),
			"font_disabled_color"
		)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed:
			var target_slot: int = get_first_disconnected_slot()
			if target_slot > 0 and not is_device_bound_to_connected_slot(jb.device):
				pad_assigned.emit(target_slot, jb.device)
				get_viewport().set_input_as_handled()
				return
	if _focus_scope.handle_input(event):
		return


func _on_kbm_fallback_pressed(slot: int) -> void:
	keyboard_fallback_requested.emit(slot)


func _on_resume_pressed() -> void:
	if is_all_ready():
		resume_requested.emit()


func _on_return_pressed() -> void:
	return_to_hub_requested.emit()
