class_name ArenaPauseModal
extends Control

## Pause-safe Dark Glass Industrial arena pause modal.
## Runs with PROCESS_MODE_WHEN_PAUSED over a frozen TournamentMatch arena.

signal resume_requested()
signal mode_action_requested()
signal training_panel_requested()
signal return_to_hub_requested()
signal notification_log_requested()

var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _modal_panel: PanelContainer = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _mode_badge_lbl: Label = null

var _main_content: HBoxContainer = null
var _resume_btn: Button = null
var _movelist_btn: Button = null
var _notif_log_btn: Button = null
var _training_panel_btn: Button = null
var _mode_action_btn: Button = null
var _return_btn: Button = null

var _forfeit_panel: PanelContainer = null
var _forfeit_lbl: Label = null
var _forfeit_cancel_btn: Button = null
var _forfeit_confirm_btn: Button = null

var _settings_checks: Dictionary = {}
var _preset_chk: CheckButton = null
var _notif_dur_opt: OptionButton = null

var _movelist_view: VBoxContainer = null
var _movelist_scroll: ScrollContainer = null
var _movelist_body: Label = null
var _movelist_back_btn: Button = null

var _is_training: bool = false
var _requires_forfeit_confirm: bool = false
var _movelist_open: bool = false
var _forfeit_open: bool = false


func _init() -> void:
	name = "ArenaPauseModal"
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	_build_ui()
	_sync_settings_from_state()


func _build_ui() -> void:
	var scrim := ColorRect.new()
	scrim.name = "PauseDimScrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.02, 0.032, 0.045, 0.78)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var outer_margin := MarginContainer.new()
	outer_margin.add_theme_constant_override("margin_left", 28)
	outer_margin.add_theme_constant_override("margin_right", 28)
	outer_margin.add_theme_constant_override("margin_top", 24)
	outer_margin.add_theme_constant_override("margin_bottom", 24)
	center.add_child(outer_margin)

	_modal_panel = PanelContainer.new()
	_modal_panel.name = "ArenaPauseGlassPanel"
	_modal_panel.custom_minimum_size = Vector2(880, 0)
	var modal_sb: StyleBoxFlat = UiThemeFactory.make_dark_glass_panel_style(
		UiThemeFactory.COL_ACCENT,
		Color(0.038, 0.055, 0.078, 0.95),
		2
	)
	modal_sb.content_margin_left = 30
	modal_sb.content_margin_right = 30
	modal_sb.content_margin_top = 24
	modal_sb.content_margin_bottom = 24
	_modal_panel.add_theme_stylebox_override("panel", modal_sb)
	UiThemeFactory.attach_glass_blur_backdrop(_modal_panel, Color(0.028, 0.044, 0.064, 0.86), 3.0)
	UiThemeFactory.add_corner_brackets(_modal_panel, UiThemeFactory.COL_ACCENT, 20.0, 1.4)
	outer_margin.add_child(_modal_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 16)
	_modal_panel.add_child(root_vbox)

	# --- HEADER ---
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header_row)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header_row.add_child(title_col)

	_title_lbl = Label.new()
	_title_lbl.name = "PauseModalTitle"
	_title_lbl.text = "PAUSA — ARENA SHADOW SLUG"
	UiThemeFactory.style_outlined_label(_title_lbl, 26, UiThemeFactory.COL_TEXT, 3)
	title_col.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.name = "PauseModalSubtitle"
	_subtitle_lbl.text = "Simulazione in pausa · Seleziona un'azione o modifica le impostazioni"
	UiThemeFactory.apply_caption(_subtitle_lbl)
	_subtitle_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	title_col.add_child(_subtitle_lbl)

	var badge_panel := PanelContainer.new()
	badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_panel.add_theme_stylebox_override(
		"panel",
		UiThemeFactory.make_capsule_chip_style(Color(0.05, 0.14, 0.11, 0.92), UiThemeFactory.COL_ACCENT)
	)
	_mode_badge_lbl = Label.new()
	_mode_badge_lbl.text = "MATCH 1v1"
	UiThemeFactory.apply_caption(_mode_badge_lbl)
	_mode_badge_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	badge_panel.add_child(_mode_badge_lbl)
	header_row.add_child(badge_panel)

	root_vbox.add_child(_make_divider())

	# --- MAIN TWO-COLUMN BODY ---
	_main_content = HBoxContainer.new()
	_main_content.name = "PauseMainContent"
	_main_content.add_theme_constant_override("separation", 24)
	root_vbox.add_child(_main_content)

	# Left column: Primary Actions
	var actions_col := VBoxContainer.new()
	actions_col.name = "PauseActionsColumn"
	actions_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_col.custom_minimum_size = Vector2(360, 0)
	actions_col.add_theme_constant_override("separation", 10)
	_main_content.add_child(actions_col)

	var actions_hdr := Label.new()
	actions_hdr.text = "AZIONI MATCH"
	UiThemeFactory.apply_label(actions_hdr)
	actions_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	actions_col.add_child(actions_hdr)

	_resume_btn = Button.new()
	_resume_btn.name = "ResumeButton"
	_resume_btn.text = "▶  RIPRENDI"
	_resume_btn.custom_minimum_size = Vector2(0, 44)
	_resume_btn.pressed.connect(_on_resume_pressed)
	_style_primary_button(_resume_btn, UiThemeFactory.COL_ACCENT)
	actions_col.add_child(_resume_btn)

	_movelist_btn = Button.new()
	_movelist_btn.name = "MovelistButton"
	_movelist_btn.text = "LISTA MOSSE"
	_movelist_btn.custom_minimum_size = Vector2(0, 40)
	_movelist_btn.pressed.connect(_open_movelist_view)
	actions_col.add_child(_movelist_btn)

	_notif_log_btn = Button.new()
	_notif_log_btn.name = "TournamentPauseLogBtn"
	_notif_log_btn.text = "REGISTRO NOTIFICHE E COMBATTIMENTO [N]"
	_notif_log_btn.custom_minimum_size = Vector2(0, 40)
	_notif_log_btn.pressed.connect(_on_notification_log_pressed)
	actions_col.add_child(_notif_log_btn)

	_training_panel_btn = Button.new()
	_training_panel_btn.name = "TrainingPanelButton"
	_training_panel_btn.text = "PANNELLO ALLENAMENTO"
	_training_panel_btn.custom_minimum_size = Vector2(0, 40)
	_training_panel_btn.visible = false
	_training_panel_btn.pressed.connect(_on_training_panel_pressed)
	actions_col.add_child(_training_panel_btn)

	_mode_action_btn = Button.new()
	_mode_action_btn.name = "ModeActionButton"
	_mode_action_btn.text = "↺  RIAVVIA MATCH"
	_mode_action_btn.custom_minimum_size = Vector2(0, 40)
	_mode_action_btn.pressed.connect(_on_mode_action_pressed)
	actions_col.add_child(_mode_action_btn)

	_return_btn = Button.new()
	_return_btn.name = "ReturnToHubButton"
	_return_btn.text = "TORNA AL TERMINALE"
	_return_btn.custom_minimum_size = Vector2(0, 42)
	_return_btn.pressed.connect(_on_return_pressed)
	actions_col.add_child(_return_btn)

	# Inline Forfeit Confirmation Panel (shown for tournament_bracket exits)
	_forfeit_panel = PanelContainer.new()
	_forfeit_panel.name = "ForfeitConfirmPanel"
	_forfeit_panel.visible = false
	_forfeit_panel.add_theme_stylebox_override(
		"panel",
		UiThemeFactory.make_panel_style(UiThemeFactory.COL_DANGER, Color(0.14, 0.045, 0.06, 0.95), 2)
	)
	actions_col.add_child(_forfeit_panel)

	var forfeit_vb := VBoxContainer.new()
	forfeit_vb.add_theme_constant_override("separation", 8)
	_forfeit_panel.add_child(forfeit_vb)

	_forfeit_lbl = Label.new()
	_forfeit_lbl.name = "ForfeitConfirmLabel"
	_forfeit_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_forfeit_lbl.text = "Abbandonare il match di torneo? Il progresso del turno corrente andrà perso."
	UiThemeFactory.apply_caption(_forfeit_lbl)
	_forfeit_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	forfeit_vb.add_child(_forfeit_lbl)

	var forfeit_btns := HBoxContainer.new()
	forfeit_btns.add_theme_constant_override("separation", 10)
	forfeit_vb.add_child(forfeit_btns)

	_forfeit_cancel_btn = Button.new()
	_forfeit_cancel_btn.name = "ForfeitCancelButton"
	_forfeit_cancel_btn.text = "ANNULLA"
	_forfeit_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forfeit_cancel_btn.custom_minimum_size = Vector2(0, 38)
	_forfeit_cancel_btn.pressed.connect(_cancel_forfeit_confirmation)
	forfeit_btns.add_child(_forfeit_cancel_btn)

	_forfeit_confirm_btn = Button.new()
	_forfeit_confirm_btn.name = "ForfeitConfirmButton"
	_forfeit_confirm_btn.text = "CONFERMA USCITA"
	_forfeit_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forfeit_confirm_btn.custom_minimum_size = Vector2(0, 38)
	_forfeit_confirm_btn.pressed.connect(_confirm_forfeit_exit)
	_style_primary_button(_forfeit_confirm_btn, UiThemeFactory.COL_DANGER)
	forfeit_btns.add_child(_forfeit_confirm_btn)

	# Vertical divider between columns
	var vdiv := ColorRect.new()
	vdiv.custom_minimum_size = Vector2(1, 0)
	vdiv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vdiv.color = Color(1.0, 1.0, 1.0, 0.12)
	vdiv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_content.add_child(vdiv)

	# Right column: Settings matching GameHud.gd
	var settings_col := VBoxContainer.new()
	settings_col.name = "PauseSettingsColumn"
	settings_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_col.custom_minimum_size = Vector2(400, 0)
	settings_col.add_theme_constant_override("separation", 8)
	_main_content.add_child(settings_col)

	var settings_hdr := Label.new()
	settings_hdr.text = "IMPOSTAZIONI"
	UiThemeFactory.apply_label(settings_hdr)
	settings_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	settings_col.add_child(settings_hdr)

	var toggle_defs: Array[Dictionary] = [
		{"key": "auto_camera", "label": "Auto-Cam Fluida (Consigliata)"},
		{"key": "bloom_enabled", "label": "HDR Glow / Bloom"},
		{"key": "ssao_enabled", "label": "SSAO"},
		{"key": "volumetric_fog_enabled", "label": "Nebbia Volumetrica"},
		{"key": "outline_enabled", "label": "Contorni 3D Stilizzati"},
		{"key": "gore_enabled", "label": "Gore / Fatality Splatter"},
		{"key": "manual_round_advance_enabled", "label": "Avanzamento Round Manuale"},
		{"key": "disable_match_timer_enabled", "label": "Disattiva Timer Round (SP / Training)"},
	]
	_settings_checks.clear()
	for td: Dictionary in toggle_defs:
		var setting_key: String = str(td["key"])
		var chk := CheckButton.new()
		chk.name = "SettingToggle_%s" % setting_key
		chk.text = str(td["label"])
		chk.toggled.connect(_on_setting_toggled.bind(setting_key))
		settings_col.add_child(chk)
		_settings_checks[setting_key] = chk

	var dur_row := HBoxContainer.new()
	dur_row.add_theme_constant_override("separation", 8)
	settings_col.add_child(dur_row)
	var dur_lbl := Label.new()
	dur_lbl.text = "Durata Avvisi:"
	dur_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_body(dur_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	dur_row.add_child(dur_lbl)
	_notif_dur_opt = OptionButton.new()
	_notif_dur_opt.name = "TournamentPauseDurationOption"
	_notif_dur_opt.custom_minimum_size = Vector2(210, 28)
	for i in range(GameState.NOTIFICATION_DURATION_OPTIONS.size()):
		var sc: float = GameState.NOTIFICATION_DURATION_OPTIONS[i]
		_notif_dur_opt.add_item(GameState.get_notification_duration_label(sc), i)
	_notif_dur_opt.item_selected.connect(_on_notification_duration_selected)
	dur_row.add_child(_notif_dur_opt)

	_preset_chk = CheckButton.new()
	_preset_chk.name = "SettingToggle_input_preset"
	_preset_chk.text = "Preset Comandi: Solo Tastiera (WASD + J/K/L/U/I)"
	_preset_chk.toggled.connect(_on_input_preset_toggled)
	settings_col.add_child(_preset_chk)

	# --- MOVELIST SUB-VIEW (hidden until MovelistButton is clicked) ---
	_movelist_view = VBoxContainer.new()
	_movelist_view.name = "PauseMovelistView"
	_movelist_view.visible = false
	_movelist_view.add_theme_constant_override("separation", 12)
	root_vbox.add_child(_movelist_view)

	_movelist_scroll = ScrollContainer.new()
	_movelist_scroll.name = "PauseMovelistScroll"
	_movelist_scroll.custom_minimum_size = Vector2(0, 380)
	_movelist_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_movelist_scroll.focus_mode = Control.FOCUS_ALL
	_movelist_view.add_child(_movelist_scroll)

	_movelist_body = Label.new()
	_movelist_body.name = "PauseMovelistBody"
	_movelist_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_movelist_body)
	_movelist_body.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_movelist_scroll.add_child(_movelist_body)

	_movelist_back_btn = Button.new()
	_movelist_back_btn.name = "PauseMovelistBackButton"
	_movelist_back_btn.text = "←  TORNA AL MENU PAUSA"
	_movelist_back_btn.custom_minimum_size = Vector2(240, 42)
	_movelist_back_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_movelist_back_btn.pressed.connect(_close_movelist_view)
	_movelist_view.add_child(_movelist_back_btn)

	_configure_focus_neighbors()


func _make_divider() -> ColorRect:
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	div.color = Color(1.0, 1.0, 1.0, 0.12)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div


func _style_primary_button(btn: Button, col: Color) -> void:
	if btn == null:
		return
	var normal_sb: StyleBoxFlat = UiThemeFactory.make_button_style(col, Color(col.r, col.g, col.b, 0.22), 2)
	var hover_sb: StyleBoxFlat = UiThemeFactory.make_button_style(col, Color(col.r, col.g, col.b, 0.88), 2)
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_color_override("font_color", col.lightened(0.24))
	btn.add_theme_color_override("font_hover_color", UiThemeFactory.COL_TEXT_DARK)


func _configure_focus_neighbors() -> void:
	if _forfeit_cancel_btn != null and _forfeit_confirm_btn != null:
		_forfeit_cancel_btn.focus_neighbor_right = _forfeit_confirm_btn.get_path()
		_forfeit_cancel_btn.focus_neighbor_left = _forfeit_confirm_btn.get_path()
		_forfeit_confirm_btn.focus_neighbor_left = _forfeit_cancel_btn.get_path()
		_forfeit_confirm_btn.focus_neighbor_right = _forfeit_cancel_btn.get_path()


func open_modal(is_training: bool, requires_forfeit_confirm: bool, movelist_text: String = "") -> void:
	_is_training = is_training
	_requires_forfeit_confirm = requires_forfeit_confirm
	_movelist_open = false
	_forfeit_open = false

	if _title_lbl != null:
		_title_lbl.text = "PAUSA — STANZA ALLENAMENTO" if _is_training else "PAUSA — ARENA SHADOW SLUG"
	if _mode_badge_lbl != null:
		if _is_training:
			_mode_badge_lbl.text = "TRAINING 04"
		elif _requires_forfeit_confirm:
			_mode_badge_lbl.text = "TORNEO"
		else:
			_mode_badge_lbl.text = "MATCH 1v1"
	if _training_panel_btn != null:
		_training_panel_btn.visible = _is_training
	if _mode_action_btn != null:
		_mode_action_btn.text = "↺  RESET ALLENAMENTO" if _is_training else "↺  RIAVVIA MATCH"
	if _return_btn != null:
		_return_btn.text = "ABBANDONA TORNEO" if _requires_forfeit_confirm else "TORNA AL TERMINALE"
	if _forfeit_panel != null:
		_forfeit_panel.visible = false
	if _main_content != null:
		_main_content.visible = true
	if _movelist_view != null:
		_movelist_view.visible = false
	if _movelist_body != null and not movelist_text.is_empty():
		_movelist_body.text = movelist_text

	_sync_settings_from_state()
	visible = true
	_focus_scope.set_scroll_container(null)
	_focus_scope.open(self, _resume_btn, _resume_btn)
	UiFocusManager.safe_grab_focus(_resume_btn)


func close_modal() -> void:
	_movelist_open = false
	_forfeit_open = false
	if _forfeit_panel != null:
		_forfeit_panel.visible = false
	if _movelist_view != null:
		_movelist_view.visible = false
	if _main_content != null:
		_main_content.visible = true
	visible = false
	_focus_scope.close(false)


func set_movelist_text(txt: String) -> void:
	if _movelist_body != null:
		_movelist_body.text = txt


func refresh_theme_and_settings() -> void:
	UiThemeFactory.refresh_node_typography(self)
	if _modal_panel != null and is_instance_valid(_modal_panel):
		var modal_sb: StyleBoxFlat = UiThemeFactory.make_dark_glass_panel_style(
			UiThemeFactory.COL_ACCENT,
			Color(0.038, 0.055, 0.078, 0.95),
			2
		)
		modal_sb.content_margin_left = 30
		modal_sb.content_margin_right = 30
		modal_sb.content_margin_top = 24
		modal_sb.content_margin_bottom = 24
		_modal_panel.add_theme_stylebox_override("panel", modal_sb)
	UiThemeFactory.refresh_node_high_contrast(self)
	_sync_settings_from_state()


func _sync_settings_from_state() -> void:
	if not has_node("/root/GameState"):
		return
	var gs: Node = get_node("/root/GameState")
	for key_var: Variant in _settings_checks:
		var setting_key: String = str(key_var)
		var chk: CheckButton = _settings_checks[setting_key] as CheckButton
		if chk != null and is_instance_valid(chk) and setting_key in gs:
			chk.set_pressed_no_signal(bool(gs.get(setting_key)))
	if _preset_chk != null and is_instance_valid(_preset_chk) and "input_preset" in gs:
		_preset_chk.set_pressed_no_signal(str(gs.get("input_preset")) == "keyboard_only")
	if _notif_dur_opt != null and is_instance_valid(_notif_dur_opt) and "notification_duration_scale" in gs:
		var cur_scale: float = float(gs.get("notification_duration_scale"))
		for i in range(GameState.NOTIFICATION_DURATION_OPTIONS.size()):
			if is_equal_approx(cur_scale, GameState.NOTIFICATION_DURATION_OPTIONS[i]):
				_notif_dur_opt.select(i)
				break


func _on_setting_toggled(enabled: bool, setting_key: String) -> void:
	if has_node("/root/GameState"):
		get_node("/root/GameState").call("set_setting", setting_key, enabled)


func _on_notification_duration_selected(idx: int) -> void:
	if has_node("/root/GameState") and idx >= 0 and idx < GameState.NOTIFICATION_DURATION_OPTIONS.size():
		get_node("/root/GameState").call("set_setting", "notification_duration_scale", GameState.NOTIFICATION_DURATION_OPTIONS[idx])


func _on_input_preset_toggled(keyboard_only: bool) -> void:
	if has_node("/root/GameState"):
		get_node("/root/GameState").call("set_setting", "input_preset", "keyboard_only" if keyboard_only else "pc_primary")


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _on_notification_log_pressed() -> void:
	notification_log_requested.emit()


func _on_mode_action_pressed() -> void:
	mode_action_requested.emit()


func _on_training_panel_pressed() -> void:
	training_panel_requested.emit()


func _on_return_pressed() -> void:
	if _requires_forfeit_confirm:
		_forfeit_open = true
		if _forfeit_panel != null:
			_forfeit_panel.visible = true
		UiFocusManager.safe_grab_focus(_forfeit_cancel_btn)
	else:
		return_to_hub_requested.emit()


func _cancel_forfeit_confirmation() -> void:
	_forfeit_open = false
	if _forfeit_panel != null:
		_forfeit_panel.visible = false
	UiFocusManager.safe_grab_focus(_return_btn)


func _confirm_forfeit_exit() -> void:
	_forfeit_open = false
	if _forfeit_panel != null:
		_forfeit_panel.visible = false
	return_to_hub_requested.emit()


func _open_movelist_view() -> void:
	_movelist_open = true
	if _main_content != null:
		_main_content.visible = false
	if _movelist_view != null:
		_movelist_view.visible = true
	_focus_scope.set_scroll_container(_movelist_scroll)
	UiFocusManager.safe_grab_focus(_movelist_back_btn)


func _close_movelist_view() -> void:
	_movelist_open = false
	if _movelist_view != null:
		_movelist_view.visible = false
	if _main_content != null:
		_main_content.visible = true
	_focus_scope.set_scroll_container(null)
	UiFocusManager.safe_grab_focus(_movelist_btn)


func is_forfeit_confirm_visible() -> bool:
	return _forfeit_open and _forfeit_panel != null and _forfeit_panel.visible


func is_movelist_view_visible() -> bool:
	return _movelist_open and _movelist_view != null and _movelist_view.visible


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _movelist_open:
			_close_movelist_view()
		elif _forfeit_open:
			_cancel_forfeit_confirmation()
		else:
			resume_requested.emit()
		return
	var active_scroll: ScrollContainer = _movelist_scroll if _movelist_open else null
	if _focus_scope.handle_input(event, active_scroll):
		return
