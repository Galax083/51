class_name GameHud
extends CanvasLayer


signal pause_toggled(is_paused: bool)
signal karma_selected(choice: Dictionary)
signal return_to_title_requested
signal overlay_visibility_changed(is_open: bool)
signal party_character_selected(char_id: String)

var _root: Control
var _party_buttons: Dictionary = {}
var _active_label: Label
var _ability_label: Label
var _device_label: Label
var _status_title_label: Label
var _status_pill_label: Label
var _objective_label: Label
var _compass_lbl: Label
var _points_label: Label
var _energy_bar: UiThemeFactory.SegmentedBar
var _relay_bar: UiThemeFactory.SegmentedBar
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _speed_pill: PanelContainer
var _speed_label: Label
var _combo_label: Label
var _combo_tween: Tween
var _rank_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0

var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_next_btn: Button
var _dialogue_queue: Array[Dictionary] = []
var _dialogue_callback: Callable = Callable()

var _overlay_layer: Control
var _overlay_title: Label
var _overlay_tag: Label
var _overlay_body: VBoxContainer
var _overlay_close_btn: Button
var _overlay_scroll: ScrollContainer
var _overlay_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _overlay_kind: String = ""
var _paused: bool = false
var _last_char_id: String = "nastysean"
var _last_relays_on: int = 0
var _last_relays_total: int = 3
var _last_dossiers_on: int = 0
var _last_dossiers_total: int = 5
var _use_custom_status: bool = false
var _last_status_ratio: float = 0.0
var _last_status_raw: String = ""
var _last_prompt_raw: String = ""
var _last_speedometer_raw: String = ""
var _pause_title_override: String = ""
var _movelist_hint_override: String = ""
var _help_title_override: String = ""
var _help_body_override: String = ""

func _ready() -> void:
	if str(name).is_empty() or str(name).begins_with("@"):
		name = "GameHud"
	_build_ui()
	if has_node("/root/InputPromptManager"):
		InputPromptManager.input_device_changed.connect(_on_input_device_changed)
	GameState.combo_points_changed.connect(_on_combo_points_changed)
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	_refresh_device_ui()
	set_process(false)

func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb):
			gs.disconnect("settings_changed", cb)

func _on_settings_changed() -> void:
	if _root and is_instance_valid(_root):
		_root.theme = UiThemeFactory.create_terminal_theme()
	UiThemeFactory.refresh_node_high_contrast(self)

func _on_input_device_changed(_dev: String) -> void:
	_refresh_device_ui()

func _on_combo_points_changed(_pts: int) -> void:
	if _points_label:
		_points_label.text = "PT COMBO: %d" % GameState.combo_points

func _refresh_rank_label() -> void:
	if _rank_label:
		_rank_label.text = "RANK: %s  •  KARMA: %s" % [GameState.rank, GameState.karma_label]

func _refresh_device_ui() -> void:
	if _device_label:
		_device_label.text = InputPromptManager.get_compact_device_hint()
	if _dialogue_next_btn:
		_dialogue_next_btn.text = InputPromptManager.format_tokens("AVANTI {INTERACT}")
	_refresh_rank_label()
	update_active_character(_last_char_id)
	if _use_custom_status:
		set_status_progress(_last_status_ratio, _last_status_raw)
	else:
		update_objectives(_last_relays_on, _last_relays_total, _last_dossiers_on, _last_dossiers_total)
	if not _last_prompt_raw.is_empty():
		set_prompt(_last_prompt_raw)
	if _speed_pill and _speed_pill.visible and not _last_speedometer_raw.is_empty():
		_speed_label.text = InputPromptManager.format_tokens(_last_speedometer_raw)
	if _overlay_layer and _overlay_layer.visible:
		if _overlay_kind == "movelist":
			show_movelist(_last_char_id)
		elif _overlay_kind == "help":
			show_help()

func _process(delta: float) -> void:
	if _toast_timer <= 0.0:
		set_process(false)
		return
	_toast_timer -= delta
	if _toast_timer <= 0.0:
		_toast_label.visible = false
		if _toast_label.has_meta("island_panel"):
			var ip: PanelContainer = _toast_label.get_meta("island_panel")
			if is_instance_valid(ip):
				ip.visible = false
		set_process(false)

func is_blocking_input() -> bool:
	return _dialogue_panel.visible or _overlay_layer.visible

func _build_ui() -> void:
	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://shaders/vignette_grade.gdshader")
	vig.material = vmat
	add_child(vig)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiThemeFactory.create_terminal_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Top-left iOS frosted glass fighter card
	var top_left := PanelContainer.new()
	top_left.position = Vector2(20, 18)
	top_left.custom_minimum_size = Vector2(390, 0)
	top_left.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1))
	_root.add_child(top_left)
	UiThemeFactory.add_corner_brackets(top_left, UiThemeFactory.COL_ACCENT, 18.0, 1.2)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 6)
	top_left.add_child(tl_vb)

	var tl_hdr := HBoxContainer.new()
	tl_hdr.add_theme_constant_override("separation", 8)
	tl_vb.add_child(tl_hdr)

	_active_label = Label.new()
	_active_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_active_label.text = "Nastysean"
	UiThemeFactory.apply_font_size(_active_label, 17, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_active_label.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	tl_hdr.add_child(_active_label)

	var pt_chip := PanelContainer.new()
	pt_chip.add_theme_stylebox_override("panel", UiThemeFactory.make_capsule_chip_style(Color(1.0, 1.0, 1.0, 0.12), Color(1.0, 1.0, 1.0, 0.22)))
	tl_hdr.add_child(pt_chip)
	_points_label = Label.new()
	_points_label.text = "PT COMBO: %d" % GameState.combo_points
	UiThemeFactory.apply_caption(_points_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_points_label.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	pt_chip.add_child(_points_label)

	_rank_label = Label.new()
	_rank_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rank_label.text = "RANK: %s  •  KARMA: %s" % [GameState.rank, GameState.karma_label]
	UiThemeFactory.apply_caption(_rank_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_rank_label.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	tl_vb.add_child(_rank_label)

	_energy_bar = UiThemeFactory.SegmentedBar.new(16, UiThemeFactory.COL_ACCENT, Vector2(340, 12))
	_energy_bar.ratio = 1.0
	tl_vb.add_child(_energy_bar)

	_ability_label = Label.new()
	_ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ability_label.text = ""
	UiThemeFactory.apply_label(_ability_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_ability_label.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	tl_vb.add_child(_ability_label)

	var seg_wrap := PanelContainer.new()
	var seg_sb := UiThemeFactory.make_capsule_chip_style(Color(0.02, 0.03, 0.05, 0.56), Color(1.0, 1.0, 1.0, 0.14))
	seg_sb.content_margin_left = 4
	seg_sb.content_margin_right = 4
	seg_sb.content_margin_top = 4
	seg_sb.content_margin_bottom = 4
	seg_wrap.add_theme_stylebox_override("panel", seg_sb)
	tl_vb.add_child(seg_wrap)
	var party_row := HBoxContainer.new()
	party_row.add_theme_constant_override("separation", 4)
	seg_wrap.add_child(party_row)

	for i in range(GameDatabase.PLAYABLE_PROLOGUE_IDS.size()):
		var cid := GameDatabase.PLAYABLE_PROLOGUE_IDS[i]
		var ch := GameDatabase.get_character(cid)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = "%d %s" % [i + 1, str(ch["name"]).split(" ")[0]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func():
			if not is_blocking_input():
				party_character_selected.emit(cid)
		)
		UiThemeFactory.apply_label(btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		party_row.add_child(btn)
		_party_buttons[cid] = btn

	# Top-right iOS frosted glass protocol card
	var top_right := PanelContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -360
	top_right.offset_right = -20
	top_right.offset_top = 18
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right.grow_vertical = Control.GROW_DIRECTION_END
	top_right.custom_minimum_size = Vector2(340, 0)
	top_right.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1))
	_root.add_child(top_right)
	UiThemeFactory.add_corner_brackets(top_right, UiThemeFactory.COL_CYAN, 18.0, 1.2)

	var tr_vb := VBoxContainer.new()
	tr_vb.add_theme_constant_override("separation", 6)
	top_right.add_child(tr_vb)

	var tr_hdr := HBoxContainer.new()
	tr_vb.add_child(tr_hdr)
	_status_title_label = Label.new()
	_status_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_title_label.text = "SLAUGHTER PROTOCOL"
	UiThemeFactory.apply_label(_status_title_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_status_title_label.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	tr_hdr.add_child(_status_title_label)
	var status_pill := UiThemeFactory.make_status_pill("FILE #00", UiThemeFactory.COL_CYAN)
	_status_pill_label = status_pill.get_child(0) as Label
	tr_hdr.add_child(status_pill)

	_relay_bar = UiThemeFactory.SegmentedBar.new(12, UiThemeFactory.COL_ACCENT, Vector2(300, 12))
	_relay_bar.ratio = 0.0
	tr_vb.add_child(_relay_bar)

	_objective_label = Label.new()
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.text = ""
	UiThemeFactory.apply_label(_objective_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_objective_label.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	tr_vb.add_child(_objective_label)

	_compass_lbl = Label.new()
	_compass_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compass_lbl.text = ""
	UiThemeFactory.apply_caption(_compass_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_compass_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	_compass_lbl.visible = false
	tr_vb.add_child(_compass_lbl)

	_device_label = Label.new()
	_device_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_device_label.text = "INPUT: TASTIERA / MOUSE"
	UiThemeFactory.apply_caption(_device_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_device_label.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	tr_vb.add_child(_device_label)

	# Combo readout
	_combo_label = Label.new()
	_combo_label.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_combo_label.offset_left = -380
	_combo_label.offset_right = -28
	_combo_label.offset_top = -44
	_combo_label.offset_bottom = 44
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiThemeFactory.style_combo_label(_combo_label, 34, UiThemeFactory.COL_DANGER)
	_combo_label.visible = false
	_root.add_child(_combo_label)

	# Dynamic Island toast (top-center)
	var island := PanelContainer.new()
	island.name = "DynamicIslandToast"
	island.set_anchors_preset(Control.PRESET_CENTER_TOP)
	island.offset_left = -220
	island.offset_right = 220
	island.offset_top = 18
	island.grow_horizontal = Control.GROW_DIRECTION_BOTH
	island.grow_vertical = Control.GROW_DIRECTION_END
	island.custom_minimum_size = Vector2(420, 0)
	island.add_theme_stylebox_override("panel", UiThemeFactory.make_dynamic_island_style(UiThemeFactory.COL_ACCENT))
	island.visible = false
	island.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(island)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_toast_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_toast_label.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_toast_label.visible = false
	island.add_child(_toast_label)
	_toast_label.set_meta("island_panel", island)

	# Optional bottom-right speedometer pill (hidden by default)
	_speed_pill = PanelContainer.new()
	_speed_pill.name = "SpeedometerPill"
	_speed_pill.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_speed_pill.offset_left = -330
	_speed_pill.offset_right = -22
	_speed_pill.offset_bottom = -20
	_speed_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_speed_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_speed_pill.custom_minimum_size = Vector2(280, 0)
	_speed_pill.add_theme_stylebox_override("panel", UiThemeFactory.make_dynamic_island_style(UiThemeFactory.COL_WARN))
	_speed_pill.visible = false
	_root.add_child(_speed_pill)
	_speed_label = Label.new()
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_subheading(_speed_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_speed_label.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	_speed_label.visible = false
	_speed_pill.add_child(_speed_label)

	# Context prompt pill
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -300
	_prompt_panel.offset_right = 300
	_prompt_panel.offset_bottom = -42
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.custom_minimum_size = Vector2(560, 0)
	_prompt_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_dynamic_island_style(UiThemeFactory.COL_ACCENT))
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_prompt_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_prompt_label.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_prompt_panel.add_child(_prompt_label)

	# Dialogue frosted glass sheet
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 110
	_dialogue_panel.offset_right = -110
	_dialogue_panel.offset_top = -176
	_dialogue_panel.offset_bottom = -28
	_dialogue_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dialogue_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1))
	_dialogue_panel.visible = false
	_root.add_child(_dialogue_panel)
	UiThemeFactory.add_corner_brackets(_dialogue_panel, UiThemeFactory.COL_ACCENT, 22.0, 1.2)

	var d_vb := VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 6)
	_dialogue_panel.add_child(d_vb)

	_dialogue_speaker = Label.new()
	_dialogue_speaker.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_body(_dialogue_speaker, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_dialogue_speaker.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	d_vb.add_child(_dialogue_speaker)

	_dialogue_text = Label.new()
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_subheading(_dialogue_text, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	d_vb.add_child(_dialogue_text)

	_dialogue_next_btn = Button.new()
	_dialogue_next_btn.text = InputPromptManager.format_tokens("AVANTI {INTERACT}")
	_dialogue_next_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_dialogue_next_btn.pressed.connect(advance_dialogue)
	d_vb.add_child(_dialogue_next_btn)

	# Modal overlay sheet (Dossier / Lista Mosse / Comandi / Pausa / Karma)
	_overlay_layer = Control.new()
	_overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.visible = false
	_root.add_child(_overlay_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -270
	panel.offset_bottom = 270
	panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1))
	_overlay_layer.add_child(panel)
	UiThemeFactory.add_corner_brackets(panel, UiThemeFactory.COL_ACCENT, 22.0, 1.2)

	var ov_vb := VBoxContainer.new()
	ov_vb.add_theme_constant_override("separation", 10)
	panel.add_child(ov_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	ov_vb.add_child(hdr)

	var tag_panel := UiThemeFactory.make_dossier_tag("BUNKER FILE")
	_overlay_tag = tag_panel.get_child(0) as Label
	hdr.add_child(tag_panel)

	_overlay_title = Label.new()
	_overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_heading(_overlay_title)
	_overlay_title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	hdr.add_child(_overlay_title)

	_overlay_close_btn = Button.new()
	_overlay_close_btn.text = "CHIUDI"
	_overlay_close_btn.pressed.connect(close_overlay)
	hdr.add_child(_overlay_close_btn)

	_overlay_scroll = ScrollContainer.new()
	_overlay_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ov_vb.add_child(_overlay_scroll)

	_overlay_body = VBoxContainer.new()
	_overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_body.add_theme_constant_override("separation", 8)
	_overlay_scroll.add_child(_overlay_body)

func update_active_character(char_id: String) -> void:
	_last_char_id = char_id
	var ch := GameDatabase.get_character(char_id)
	if ch.is_empty():
		return
	var acc: Color = ch.get("accent_color", UiThemeFactory.COL_ACCENT)
	_active_label.text = "%s  ·  %s" % [ch["name"], ch["role"]]
	_active_label.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_ability_label.text = InputPromptManager.format_tokens("%s  •  %s" % [str(ch["ability_name"]), str(ch["ability_hint"])])
	if _energy_bar:
		_energy_bar.fill_color = acc
		_energy_bar.queue_redraw()
	for cid in _party_buttons.keys():
		var b: Button = _party_buttons[cid]
		var is_sel: bool = str(cid) == char_id
		if is_sel:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(acc, acc, 1))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT_DARK)
		else:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 0.06), 1))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)

func update_objectives(relays_on: int, relays_total: int, dossiers_on: int, dossiers_total: int) -> void:
	_use_custom_status = false
	_last_relays_on = relays_on
	_last_relays_total = relays_total
	_last_dossiers_on = dossiers_on
	_last_dossiers_total = dossiers_total
	if _relay_bar:
		_relay_bar.ratio = float(relays_on) / maxf(1.0, float(relays_total))
	_objective_label.text = "RELAY: %d/%d   |   DOSSIER: %d/%d\n%s" % [
		relays_on, relays_total, dossiers_on, dossiers_total, InputPromptManager.get_hud_quick_bar()
	]

func set_status_header(title: String, pill_text: String = "") -> void:
	if _status_title_label and not title.is_empty():
		_status_title_label.text = title
	if _status_pill_label and not pill_text.is_empty():
		_status_pill_label.text = pill_text

func set_status_progress(ratio: float, status_text: String) -> void:
	_use_custom_status = true
	_last_status_ratio = clampf(ratio, 0.0, 1.0)
	_last_status_raw = status_text
	if _relay_bar:
		_relay_bar.ratio = _last_status_ratio
	if _objective_label:
		_objective_label.text = InputPromptManager.format_tokens(status_text)

func set_compass_text(text: String) -> void:
	if _compass_lbl:
		_compass_lbl.text = text
		_compass_lbl.visible = not text.is_empty()

func set_speedometer(is_visible: bool, text: String = "") -> void:
	if is_visible or not text.is_empty():
		_last_speedometer_raw = text
	if _speed_pill:
		_speed_pill.visible = is_visible
	if _speed_label:
		_speed_label.visible = is_visible
		if is_visible:
			_speed_label.text = InputPromptManager.format_tokens(text)

func configure_overlay_copy(pause_title: String = "", movelist_hint: String = "", help_title: String = "", help_body: String = "") -> void:
	if not pause_title.is_empty():
		_pause_title_override = pause_title
	if not movelist_hint.is_empty():
		_movelist_hint_override = movelist_hint
	if not help_title.is_empty():
		_help_title_override = help_title
	if not help_body.is_empty():
		_help_body_override = help_body

func get_active_overlay_kind() -> String:
	return _overlay_kind if (_overlay_layer and _overlay_layer.visible) else ""

func set_prompt(text: String) -> void:
	_last_prompt_raw = text
	var formatted := InputPromptManager.format_tokens(text) if not text.is_empty() else ""
	_prompt_panel.visible = not formatted.is_empty() and not is_blocking_input()
	_prompt_label.text = formatted

func show_toast(text: String, duration: float = 2.6) -> void:
	_toast_label.text = InputPromptManager.format_tokens(text)
	_toast_label.visible = true
	if _toast_label.has_meta("island_panel"):
		var ip: PanelContainer = _toast_label.get_meta("island_panel")
		if is_instance_valid(ip):
			ip.visible = true
			if is_inside_tree():
				ip.pivot_offset = ip.size * 0.5
				ip.scale = Vector2(0.88, 0.88)
				var tw := create_tween()
				tw.tween_property(ip, "scale", Vector2.ONE, 0.16)
	_toast_timer = duration
	set_process(true)

func show_combo(count: int, finisher_text: String = "") -> void:
	if count <= 0 and finisher_text.is_empty():
		_combo_label.visible = false
		return
	_combo_label.visible = true
	_combo_label.text = ("%s\n%d HIT COMBO" % [finisher_text, count]) if not finisher_text.is_empty() else ("%d HIT COMBO" % count)
	if is_inside_tree():
		if _combo_tween != null and _combo_tween.is_valid():
			_combo_tween.kill()
		_combo_label.pivot_offset = _combo_label.size * 0.5
		_combo_label.scale = Vector2(1.22, 1.22)
		_combo_tween = create_tween()
		_combo_tween.tween_property(_combo_label, "scale", Vector2.ONE, 0.14)

func start_dialogue(lines: Array[Dictionary], on_complete: Callable = Callable()) -> void:
	if lines.is_empty():
		return
	_dialogue_queue = lines.duplicate(true)
	_dialogue_callback = on_complete
	_dialogue_panel.visible = true
	_prompt_panel.visible = false
	_show_current_dialogue()

func _show_current_dialogue() -> void:
	if _dialogue_queue.is_empty():
		_dialogue_panel.visible = false
		if _dialogue_callback.is_valid():
			var cb := _dialogue_callback
			_dialogue_callback = Callable()
			cb.call()
		return
	var line: Dictionary = _dialogue_queue[0]
	_dialogue_speaker.text = str(line.get("speaker", "TERMINALE"))
	var tone: String = str(line.get("tone", "normal"))
	match tone:
		"dreamcore": _dialogue_speaker.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
		"alert": _dialogue_speaker.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
		_: _dialogue_speaker.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_dialogue_text.text = InputPromptManager.format_tokens(str(line.get("text", "")))

func advance_dialogue() -> void:
	if not _dialogue_panel.visible:
		return
	AudioManager.play_sfx("ui_beep")
	if not _dialogue_queue.is_empty():
		_dialogue_queue.pop_front()
	_show_current_dialogue()

func _clear_overlay() -> void:
	for c in _overlay_body.get_children():
		c.queue_free()

func _set_overlay_open(is_open: bool) -> void:
	var was_open := _overlay_layer.visible
	_overlay_layer.visible = is_open
	if _prompt_panel:
		_prompt_panel.visible = not _last_prompt_raw.is_empty() and not is_blocking_input()
	if was_open != is_open:
		overlay_visibility_changed.emit(is_open)

func close_overlay() -> void:
	if _overlay_kind == "karma":
		return
	_overlay_kind = ""
	_overlay_focus_scope.close(true)
	if _paused:
		_paused = false
		pause_toggled.emit(false)
	_set_overlay_open(false)

func _open_overlay_focus() -> void:
	_overlay_focus_scope.set_scroll_container(_overlay_scroll)
	_overlay_focus_scope.open(_overlay_layer, null, _overlay_close_btn, [], _overlay_body)

func show_dossier(dossier_id: String) -> void:
	var d := GameDatabase.get_dossier(dossier_id)
	if d.is_empty():
		return
	_clear_overlay()
	_overlay_kind = "dossier"
	if _overlay_tag: _overlay_tag.text = str(d["classification"])
	_overlay_title.text = "%s — %s" % [d["code"], d["title"]]
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = "Settore: %s\n\n%s" % [d["sector"], "\n\n".join(d["body"])]
	_overlay_body.add_child(lbl)
	_set_overlay_open(true)
	_open_overlay_focus()

func show_movelist(active_char_id: String) -> void:
	_last_char_id = active_char_id
	_clear_overlay()
	_overlay_kind = "movelist"
	var ch := GameDatabase.get_character(active_char_id)
	if _overlay_tag: _overlay_tag.text = InputPromptManager.get_device_label()
	_overlay_title.text = "LISTA MOSSE & COMBO — %s" % str(ch.get("name", "")).to_upper()

	var hdr := Label.new()
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var movelist_hint := _movelist_hint_override if not _movelist_hint_override.is_empty() else "Suggerimento: colpisci nemici/manichini, attiva Radio-Fari o trova Dossier per sbloccare nuove combo."
	hdr.text = "Punti Combo disponibili: %d  |  Stili: %s\n%s" % [
		GameState.combo_points, ", ".join(ch.get("fighting_styles", [])), movelist_hint
	]
	hdr.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	_overlay_body.add_child(hdr)

	var combos := CombatDatabase.get_combos_for_character(active_char_id)
	for combo in combos:
		var cid := str(combo["id"])
		var unlocked := GameState.is_combo_unlocked(cid)
		var cost := int(combo.get("cost", 0))
		var card := PanelContainer.new()
		var border_col := Color(0.20, 0.85, 0.48, 0.42) if unlocked else Color(1.0, 1.0, 1.0, 0.16)
		var fill_col := Color(0.08, 0.18, 0.16, 0.72) if unlocked else Color(0.075, 0.095, 0.135, 0.76)
		card.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(border_col, fill_col, 1))
		_overlay_body.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		row.add_child(vb)

		var hdr_row := HBoxContainer.new()
		hdr_row.add_theme_constant_override("separation", 8)
		vb.add_child(hdr_row)
		var tier_str := str(combo.get("tier", "BASE"))
		var tier_col := UiThemeFactory.COL_CYAN if tier_str.begins_with("T1") else (UiThemeFactory.COL_ACCENT if tier_str.begins_with("T2") else (UiThemeFactory.COL_WARN if tier_str.begins_with("T3") else UiThemeFactory.COL_DANGER))
		if tier_str == "BASE":
			tier_col = UiThemeFactory.COL_MUTED
		hdr_row.add_child(UiThemeFactory.make_status_pill(tier_str, tier_col))

		var eff_str := ("  [%s]" % str(combo["effect"])) if combo.has("effect") else ""
		var title := Label.new()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.text = "%s%s   —   %s" % [str(combo["name"]), eff_str, "SBLOCCATA" if unlocked else ("BLOCCATA (%d PT)" % cost)]
		title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT if unlocked else UiThemeFactory.COL_WARN)
		UiThemeFactory.apply_body(title)
		hdr_row.add_child(title)

		var seq := Label.new()
		seq.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		seq.text = "COMANDO: %s   |   DMG: %.0f" % [InputPromptManager.format_steps(combo.get("steps", [])), float(combo.get("dmg", 0.0))]
		seq.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
		UiThemeFactory.apply_label(seq)
		vb.add_child(seq)

		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.text = str(combo.get("desc", ""))
		desc.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		UiThemeFactory.apply_caption(desc)
		vb.add_child(desc)

		if not unlocked:
			var ubtn := Button.new()
			ubtn.text = "SBLOCCA (%d PT)" % cost
			ubtn.disabled = GameState.combo_points < cost
			ubtn.pressed.connect(func():
				if GameState.unlock_combo(cid, true):
					AudioManager.play_sfx("relay_on")
					show_toast("COMBO SBLOCCATA: %s!" % str(combo["name"]))
					show_movelist(active_char_id)
			)
			row.add_child(ubtn)

	_set_overlay_open(true)
	_open_overlay_focus()

func show_help() -> void:
	_clear_overlay()
	_overlay_kind = "help"
	if _overlay_tag: _overlay_tag.text = InputPromptManager.get_device_label()
	_overlay_title.text = _help_title_override if not _help_title_override.is_empty() else "COMANDI & OBIETTIVI"
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var help_body := _help_body_override if not _help_body_override.is_empty() else (
		"• {MOVE}: Movimento\n"
		+ "• {JUMP}: Salto\n"
		+ "• [1-4] / {SWITCH_NEXT}: Cambia Slaughter-boy (Tag-Switch)\n"
		+ "• {LIGHT}: Attacco Leggero / Abilità (catena combo 1-2-3)\n"
		+ "• {HEAVY}: Attacco Pesante / Finisher Combo\n"
		+ "• {DASH}: Scatto rapido\n"
		+ "• {INTERACT}: Interagisci (Dossier, Jukebox, Console, Buggy, Radio-Fari)\n"
		+ "• {CAM_HOLD} o {CAM_ROT}: Ruota telecamera (niente visuale libera da mouse!)\n"
		+ "• {AUTO_CAM}: Attiva / Disattiva Auto-Cam (attiva di default)\n"
		+ "• {MOVELIST}: Lista Mosse & Combo sbloccabili\n"
		+ "• {PAUSE}: Pausa e Impostazioni grafiche"
	)
	l.text = InputPromptManager.format_tokens(help_body)
	_overlay_body.add_child(l)
	_set_overlay_open(true)
	_open_overlay_focus()

func show_pause() -> void:
	_clear_overlay()
	_overlay_kind = "pause"
	_paused = true
	pause_toggled.emit(true)
	if _overlay_tag: _overlay_tag.text = "IMPOSTAZIONI"
	_overlay_title.text = _pause_title_override if not _pause_title_override.is_empty() else "PAUSA — TERMINALE SLUG"

	for t in [
		{"key": "auto_camera", "label": "Auto-Cam Fluida (Consigliata)", "val": GameState.auto_camera},
		{"key": "bloom_enabled", "label": "HDR Glow / Bloom", "val": GameState.bloom_enabled},
		{"key": "ssao_enabled", "label": "SSAO", "val": GameState.ssao_enabled},
		{"key": "volumetric_fog_enabled", "label": "Nebbia Volumetrica", "val": GameState.volumetric_fog_enabled},
		{"key": "outline_enabled", "label": "Contorni 3D Stilizzati", "val": GameState.outline_enabled},
		{"key": "gore_enabled", "label": "Gore / Fatality Splatter", "val": GameState.gore_enabled},
	]:
		var chk := CheckButton.new()
		chk.text = t["label"]
		chk.button_pressed = t["val"]
		chk.toggled.connect(func(v: bool): GameState.set_setting(t["key"], v))
		_overlay_body.add_child(chk)

	var preset_chk := CheckButton.new()
	preset_chk.text = "Preset Comandi: Solo Tastiera (WASD + J/K/L/U/I)"
	preset_chk.button_pressed = GameState.input_preset == "keyboard_only"
	preset_chk.toggled.connect(func(v: bool):
		GameState.set_setting("input_preset", "keyboard_only" if v else "pc_primary")
	)
	_overlay_body.add_child(preset_chk)

	var res_btn := Button.new()
	res_btn.text = "RIPRENDI"
	res_btn.pressed.connect(close_overlay)
	_overlay_body.add_child(res_btn)

	var title_btn := Button.new()
	title_btn.text = "TORNA AL TERMINALE INIZIALE"
	title_btn.pressed.connect(func(): return_to_title_requested.emit())
	_overlay_body.add_child(title_btn)

	_set_overlay_open(true)
	_open_overlay_focus()

func show_karma_choice() -> void:
	_clear_overlay()
	_overlay_kind = "karma"
	if _overlay_tag: _overlay_tag.text = "PROTOCOLLO FINALE"
	_overlay_title.text = "SCELTA KARMA — INVERNO POST-NUCLEARE"
	var intro := Label.new()
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.text = "Sei arrivato fuori dal Bunker Slug. Davanti a te la sagoma monumentale della SlaughterHouse. Come rispondi al segnale?"
	_overlay_body.add_child(intro)
	for choice in GameDatabase.KARMA_CHOICES:
		var btn := Button.new()
		btn.text = "%s\n%s" % [choice["label"], choice["subtitle"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func():
			_overlay_kind = ""
			_set_overlay_open(false)
			_overlay_focus_scope.close(true)
			karma_selected.emit(choice)
		)
		_overlay_body.add_child(btn)
	_set_overlay_open(true)
	_open_overlay_focus()

func _input(event: InputEvent) -> void:
	if _overlay_layer != null and _overlay_layer.visible:
		if _overlay_focus_scope.handle_input(event, _overlay_scroll):
			return

func _unhandled_input(event: InputEvent) -> void:
	if _overlay_layer != null and _overlay_layer.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		if _overlay_kind != "karma":
			get_viewport().set_input_as_handled()
			close_overlay()
			return
	if _dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		advance_dialogue()
		get_viewport().set_input_as_handled()
