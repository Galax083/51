class_name NotificationLogOverlay
extends Control

## Pannello condiviso "Registro Notifiche e Combattimento" (WCAG 2.2 SC 2.2.1 / 2.2.2 / 4.1.3).
## Accessibile da GameHud, SlugBunkerHub, NuovoMondoHub e TournamentMatch via hotkey [N] o menu pausa.

signal closed

var _panel: PanelContainer
var _subtitle_lbl: Label
var _count_lbl: Label
var _scroll: ScrollContainer
var _entries_box: VBoxContainer
var _clear_btn: Button
var _close_btn: Button
var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()

func _ready() -> void:
	name = "NotificationLogOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	theme = UiThemeFactory.create_terminal_theme()
	_build_ui()
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_signal("message_log_updated") and not gs.is_connected("message_log_updated", Callable(self, "_on_log_updated")):
			gs.connect("message_log_updated", Callable(self, "_on_log_updated"))
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", Callable(self, "_on_settings_changed")):
			gs.connect("settings_changed", Callable(self, "_on_settings_changed"))

func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_log := Callable(self, "_on_log_updated")
		if gs.has_signal("message_log_updated") and gs.is_connected("message_log_updated", cb_log):
			gs.disconnect("message_log_updated", cb_log)
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_set):
			gs.disconnect("settings_changed", cb_set)

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.name = "NotificationLogPanel"
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -470
	_panel.offset_right = 470
	_panel.offset_top = -275
	_panel.offset_bottom = 275
	_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_CYAN, UiThemeFactory.COL_BG_SOLID, 2))
	add_child(_panel)
	UiThemeFactory.add_corner_brackets(_panel, UiThemeFactory.COL_CYAN, 22.0, 1.4)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vb.add_child(hdr)

	hdr.add_child(UiThemeFactory.make_dossier_tag("LOG NOTIFICHE"))

	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.text = "REGISTRO NOTIFICHE E COMBATTIMENTO"
	UiThemeFactory.apply_heading(title)
	title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	hdr.add_child(title)

	_count_lbl = Label.new()
	_count_lbl.text = "0 / 100"
	UiThemeFactory.apply_caption(_count_lbl)
	_count_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	hdr.add_child(_count_lbl)

	_clear_btn = Button.new()
	_clear_btn.name = "ClearLogBtn"
	_clear_btn.text = "SVUOTA"
	_clear_btn.pressed.connect(func() -> void:
		GameState.clear_message_log()
		if has_node("/root/AudioManager"):
			AudioManager.play_sfx("ui_beep")
	)
	hdr.add_child(_clear_btn)

	_close_btn = Button.new()
	_close_btn.name = "CloseLogBtn"
	_close_btn.text = "CHIUDI [Esc / N]"
	_close_btn.pressed.connect(close_log)
	hdr.add_child(_close_btn)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_subtitle_lbl)
	_subtitle_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	vb.add_child(_subtitle_lbl)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_scroll)

	_entries_box = VBoxContainer.new()
	_entries_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_entries_box.add_theme_constant_override("separation", 6)
	_scroll.add_child(_entries_box)

func open_log() -> void:
	visible = true
	refresh_entries()
	_focus_scope.set_scroll_container(_scroll)
	_focus_scope.open(self, _close_btn, _close_btn, [], _entries_box)

func close_log() -> void:
	if not visible:
		return
	visible = false
	_focus_scope.close(true)
	closed.emit()

func toggle_log() -> bool:
	if visible:
		close_log()
		return false
	open_log()
	return true

func handle_overlay_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close_log()
		return true
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.physical_keycode == KEY_N:
			close_log()
			return true
	return _focus_scope.handle_input(event, _scroll)

func _on_log_updated(_entry: Dictionary) -> void:
	if visible:
		refresh_entries()

func _on_settings_changed() -> void:
	theme = UiThemeFactory.create_terminal_theme()
	UiThemeFactory.refresh_node_high_contrast(self)
	if visible:
		refresh_entries()

func _category_color(cat: String) -> Color:
	match cat.to_lower():
		"combat": return UiThemeFactory.COL_DANGER
		"error": return UiThemeFactory.COL_DANGER
		"hub": return UiThemeFactory.COL_WARN
		"world": return UiThemeFactory.COL_ACCENT
		"prologue": return UiThemeFactory.COL_CYAN
		_: return UiThemeFactory.COL_DOSSIER

func refresh_entries() -> void:
	if _entries_box == null:
		return
	while _entries_box.get_child_count() > 0:
		var child: Node = _entries_box.get_child(0)
		_entries_box.remove_child(child)
		child.free()

	var entries: Array[Dictionary] = GameState.get_message_log(true)
	if _count_lbl != null:
		_count_lbl.text = "%d / %d" % [entries.size(), GameState.MESSAGE_LOG_MAX_ENTRIES]
	if _subtitle_lbl != null:
		_subtitle_lbl.text = "Durata avvisi: %s  •  [N] Apri/Chiudi registro  •  [B] Chiudi avviso fisso  •  Ordine: più recenti in alto" % GameState.get_notification_duration_label()

	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Nessuna notifica registrata in questa sessione."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_body(empty_lbl)
		empty_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		_entries_box.add_child(empty_lbl)
		return

	for entry: Dictionary in entries:
		var cat: String = str(entry.get("category", "system"))
		var src: String = str(entry.get("source", "Game"))
		var ts: String = str(entry.get("timestamp", "--:--:--"))
		var msg: String = str(entry.get("message", ""))
		var cat_col: Color = _category_color(cat)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(cat_col.r, cat_col.g, cat_col.b, 0.45), Color(0.06, 0.08, 0.12, 0.84), 1))
		_entries_box.add_child(card)

		var row_vb := VBoxContainer.new()
		row_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_vb.add_theme_constant_override("separation", 4)
		card.add_child(row_vb)

		var meta_row := HBoxContainer.new()
		meta_row.add_theme_constant_override("separation", 8)
		row_vb.add_child(meta_row)

		var ts_lbl := Label.new()
		ts_lbl.text = "[%s]" % ts
		UiThemeFactory.apply_caption(ts_lbl)
		ts_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		meta_row.add_child(ts_lbl)

		meta_row.add_child(UiThemeFactory.make_status_pill(cat.to_upper(), cat_col))

		var src_lbl := Label.new()
		src_lbl.text = src
		UiThemeFactory.apply_caption(src_lbl)
		src_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
		meta_row.add_child(src_lbl)

		var msg_lbl := Label.new()
		msg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg_lbl.text = msg
		UiThemeFactory.apply_body(msg_lbl)
		msg_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		row_vb.add_child(msg_lbl)
