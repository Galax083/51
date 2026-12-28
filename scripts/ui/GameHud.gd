class_name GameHud
extends CanvasLayer

signal pause_toggled(is_paused: bool)
signal karma_selected(choice: Dictionary)
signal return_to_title_requested
signal overlay_visibility_changed(is_open: bool)
signal party_character_selected(char_id: String)

var _root: Control
var _party_grid: GridContainer
var _party_buttons: Dictionary = {}
var _active_portrait_slot: Control
var _active_label: Label
var _ability_label: Label
var _device_label: Label
var _status_title_label: Label
var _status_pill_label: Label
var _objective_label: Label
var _compass_lbl: Label
var _points_label: Label
var _energy_title_label: Label
var _energy_bar: UiThemeFactory.SegmentedBar
var _energy_value_label: Label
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
var _dialogue_scroll: ScrollContainer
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
var _last_dossier_id: String = ""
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
	if GameState.has_signal("locale_changed") and not GameState.is_connected("locale_changed", _on_locale_changed):
		GameState.locale_changed.connect(_on_locale_changed)
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	var vp: Viewport = get_viewport()
	if vp != null and vp.has_signal("size_changed") and not vp.is_connected("size_changed", _on_viewport_size_changed):
		vp.connect("size_changed", _on_viewport_size_changed)
	_refresh_device_ui()
	set_process(false)


func _exit_tree() -> void:
	_overlay_focus_scope.close(false)
	if has_node("/root/CaptionOverlay"):
		var cap: Node = get_node("/root/CaptionOverlay")
		if _prompt_panel != null and is_instance_valid(_prompt_panel):
			cap.call("unregister_bottom_blocker", _prompt_panel)
		if _dialogue_panel != null and is_instance_valid(_dialogue_panel):
			cap.call("unregister_bottom_blocker", _dialogue_panel)
	var vp: Viewport = get_viewport()
	if vp != null and vp.has_signal("size_changed") and vp.is_connected("size_changed", _on_viewport_size_changed):
		vp.disconnect("size_changed", _on_viewport_size_changed)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb):
			gs.disconnect("settings_changed", cb)
		var cb_loc := Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and gs.is_connected("locale_changed", cb_loc):
			gs.disconnect("locale_changed", cb_loc)


func _on_viewport_size_changed() -> void:
	_update_dialogue_panel_height()


func _on_settings_changed() -> void:
	if _root and is_instance_valid(_root):
		UiThemeFactory.apply_shared_theme(_root)
	UiThemeFactory.refresh_node_high_contrast(self)
	_update_party_grid_columns()
	_update_dialogue_panel_height()
	call_deferred("_update_dialogue_panel_height")


func _update_party_grid_columns() -> void:
	if _party_grid == null or not is_instance_valid(_party_grid):
		return
	var text_scale: float = UiThemeFactory.get_text_scale(UiThemeFactory.HUD_MAX_TEXT_SCALE)
	var full_cols: int = maxi(1, GameDatabase.PLAYABLE_PROLOGUE_IDS.size())
	_party_grid.columns = 2 if text_scale > 1.2 else full_cols


func _update_dialogue_panel_height() -> void:
	if _dialogue_panel == null or not is_instance_valid(_dialogue_panel):
		return
	if _dialogue_scroll == null or not is_instance_valid(_dialogue_scroll):
		return
	var vp: Viewport = get_viewport()
	var vp_h: float = vp.get_visible_rect().size.y if (vp != null and vp.get_visible_rect().size.y > 0.0) else 720.0
	var max_panel_h: float = clampf(vp_h * 0.36, 150.0, 280.0)
	var speaker_h: float = (
		_dialogue_speaker.get_combined_minimum_size().y
		if (_dialogue_speaker != null and is_instance_valid(_dialogue_speaker))
		else 22.0
	)
	var btn_h: float = (
		_dialogue_next_btn.get_combined_minimum_size().y
		if (_dialogue_next_btn != null and is_instance_valid(_dialogue_next_btn))
		else 34.0
	)
	var chrome_h: float = speaker_h + btn_h + float(UiThemeFactory.SPACE_SM) * 2.0 + 36.0
	var max_scroll_h: float = maxf(48.0, max_panel_h - chrome_h)
	var desired_text_h: float = 48.0
	if _dialogue_text != null and is_instance_valid(_dialogue_text):
		var text_min_h: float = _dialogue_text.get_combined_minimum_size().y
		var line_count: int = maxi(1, _dialogue_text.get_line_count())
		var font_px: float = float(
			UiThemeFactory.scaled_font_size(UiThemeFactory.FONT_SUBHEADING, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		)
		var line_h: float = font_px * 1.38
		desired_text_h = maxf(text_min_h, float(line_count) * line_h + 8.0)
	var scroll_h: float = clampf(desired_text_h, 48.0, max_scroll_h)
	_dialogue_scroll.custom_minimum_size = Vector2(0.0, scroll_h)
	var target_panel_h: float = clampf(chrome_h + scroll_h, 132.0, max_panel_h)
	_dialogue_panel.offset_top = _dialogue_panel.offset_bottom - target_panel_h


func _on_locale_changed(_new_locale: String) -> void:
	if _overlay_close_btn:
		_overlay_close_btn.text = tr("UI_CLOSE")
	_on_combo_points_changed(GameState.combo_points)
	_refresh_device_ui()
	if _dialogue_panel and _dialogue_panel.visible:
		_show_current_dialogue()
	if _overlay_layer and _overlay_layer.visible:
		match _overlay_kind:
			"pause":
				show_pause()
			"karma":
				show_karma_choice()
			"dossier":
				if not _last_dossier_id.is_empty():
					show_dossier(_last_dossier_id)


func _on_input_device_changed(_dev: String) -> void:
	_refresh_device_ui()


func _on_combo_points_changed(_pts: int) -> void:
	if _points_label:
		_points_label.text = tr("HUD_COMBO_POINTS_FMT") % GameState.combo_points


func _refresh_rank_label() -> void:
	if _rank_label:
		_rank_label.text = tr("HUD_RANK_KARMA_FMT") % [GameState.rank, GameState.karma_label]


func _refresh_device_ui() -> void:
	if _device_label:
		_device_label.text = InputPromptManager.get_compact_device_hint()
	if _dialogue_next_btn:
		_dialogue_next_btn.text = InputPromptManager.format_tokens(tr("HUD_DIALOGUE_NEXT"))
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
	UiThemeFactory.apply_shared_theme(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Width-aware top layout band (Top-left fighter card | DynamicIslandToast | Top-right protocol card)
	var top_margin := UiThemeFactory.make_margin(20, 18, 20, 0)
	top_margin.name = "TopHudSafeMargin"
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.grow_vertical = Control.GROW_DIRECTION_END
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top_margin)

	var top_band := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
	top_band.name = "TopHudBand"
	top_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_band)

	# Top-left CRT fighter card
	var top_left := UiThemeFactory.make_panel("default", Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1)
	top_left.name = "TopLeftHudCard"
	top_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_left.size_flags_stretch_ratio = 1.15
	top_left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_left.custom_minimum_size = Vector2(300, 0)
	top_band.add_child(top_left)
	UiThemeFactory.add_corner_brackets(top_left, UiThemeFactory.COL_ACCENT, 18.0, 1.2)

	var tl_vb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_SM)
	top_left.add_child(tl_vb)

	var tl_hdr := UiThemeFactory.make_hbox(8)
	tl_vb.add_child(tl_hdr)

	_active_portrait_slot = Control.new()
	_active_portrait_slot.name = "ActivePortraitSlot"
	_active_portrait_slot.custom_minimum_size = Vector2(44, 44)
	_active_portrait_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_active_portrait_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_hdr.add_child(_active_portrait_slot)

	_active_label = UiThemeFactory.make_label(
		"Nastysean", "17", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	_active_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl_hdr.add_child(_active_label)

	var pt_chip := UiThemeFactory.make_panel("chip", Color(1.0, 1.0, 1.0, 0.22), Color(1.0, 1.0, 1.0, 0.12))
	tl_hdr.add_child(pt_chip)
	_points_label = UiThemeFactory.make_label(
		tr("HUD_COMBO_POINTS_FMT") % GameState.combo_points,
		"caption",
		UiThemeFactory.COL_WARN,
		UiThemeFactory.HUD_MAX_TEXT_SCALE,
		false
	)
	pt_chip.add_child(_points_label)

	_rank_label = UiThemeFactory.make_label(
		tr("HUD_RANK_KARMA_FMT") % [GameState.rank, GameState.karma_label],
		"caption",
		UiThemeFactory.COL_MUTED,
		UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	tl_vb.add_child(_rank_label)

	var energy_row := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_SM)
	energy_row.name = "EnergyRow"
	tl_vb.add_child(energy_row)

	_energy_title_label = UiThemeFactory.make_label(
		"ENERGIA", "caption", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	_energy_title_label.name = "EnergyTitleLabel"
	energy_row.add_child(_energy_title_label)

	_energy_bar = UiThemeFactory.SegmentedBar.new(
		16, UiThemeFactory.COL_ACCENT, Vector2(120, 12), "Energia combattente"
	)
	_energy_bar.name = "EnergyBar"
	_energy_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_energy_bar.ratio = 1.0
	energy_row.add_child(_energy_bar)

	_energy_value_label = UiThemeFactory.make_label(
		"100%", "caption", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	_energy_value_label.name = "EnergyValueLabel"
	_energy_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_energy_value_label.custom_minimum_size = Vector2(46, 0)
	energy_row.add_child(_energy_value_label)

	UiThemeFactory.link_labeled_by(_energy_bar, [_energy_title_label, _energy_value_label])
	_sync_energy_display()

	_ability_label = UiThemeFactory.make_label(
		"", "label", UiThemeFactory.COL_DOSSIER, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	tl_vb.add_child(_ability_label)

	var seg_wrap := PanelContainer.new()
	var seg_sb := UiThemeFactory.make_capsule_chip_style(
		Color(0.02, 0.03, 0.05, 0.56), Color(1.0, 1.0, 1.0, 0.14), 16, 4, 4
	)
	UiThemeFactory.apply_panel_style(seg_wrap, seg_sb)
	tl_vb.add_child(seg_wrap)
	_party_grid = GridContainer.new()
	_party_grid.name = "PartyRowGrid"
	_party_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_grid.add_theme_constant_override("h_separation", UiThemeFactory.SPACE_XS)
	_party_grid.add_theme_constant_override("v_separation", UiThemeFactory.SPACE_XS)
	seg_wrap.add_child(_party_grid)
	_update_party_grid_columns()

	for i in range(GameDatabase.PLAYABLE_PROLOGUE_IDS.size()):
		var cid := GameDatabase.PLAYABLE_PROLOGUE_IDS[i]
		var ch := GameDatabase.get_character(cid)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.text = "%d %s" % [i + 1, str(ch["name"]).split(" ")[0]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.toggle_mode = true
		UiThemeFactory.apply_label(btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		UiThemeFactory.apply_button_portrait_icon(btn, cid, 22)
		var party_a11y: String = "Personaggio %d: %s" % [i + 1, str(ch["name"])]
		UiThemeFactory.set_accessible_label(btn, party_a11y, "", party_a11y)
		btn.pressed.connect(
			func() -> void:
				if is_blocking_input():
					btn.set_pressed_no_signal(cid == _last_char_id)
					return
				party_character_selected.emit(cid)
				btn.set_pressed_no_signal(cid == _last_char_id)
		)
		_party_grid.add_child(btn)
		_party_buttons[cid] = btn

	# Dynamic Island toast (top-center slot inside width-aware top band)
	var top_center := VBoxContainer.new()
	top_center.name = "TopCenterSlot"
	top_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_center.size_flags_stretch_ratio = 1.0
	top_center.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_band.add_child(top_center)

	var island := UiThemeFactory.make_panel("island", UiThemeFactory.COL_ACCENT)
	island.name = "DynamicIslandToast"
	island.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	island.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	island.custom_minimum_size = Vector2(0, 0)
	island.visible = false
	island.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_center.add_child(island)
	_toast_label = UiThemeFactory.make_label("", "label", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.set_accessible_label(_toast_label, "Notifica HUD")
	UiThemeFactory.set_accessibility_live(_toast_label, AccessibilityServer.LIVE_POLITE)
	_toast_label.visible = false
	island.add_child(_toast_label)
	_toast_label.set_meta("island_panel", island)

	# Top-right protocol card
	var top_right := UiThemeFactory.make_panel("default", Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1)
	top_right.name = "TopRightHudCard"
	top_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_right.size_flags_stretch_ratio = 1.0
	top_right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_right.custom_minimum_size = Vector2(280, 0)
	top_band.add_child(top_right)
	UiThemeFactory.add_corner_brackets(top_right, UiThemeFactory.COL_CYAN, 18.0, 1.2)

	var tr_vb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_SM)
	top_right.add_child(tr_vb)

	var tr_hdr := HBoxContainer.new()
	tr_vb.add_child(tr_hdr)
	_status_title_label = UiThemeFactory.make_label(
		"SLAUGHTER PROTOCOL", "label", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	_status_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr_hdr.add_child(_status_title_label)
	var status_pill := UiThemeFactory.make_status_pill("FILE #00", UiThemeFactory.COL_CYAN)
	_status_pill_label = status_pill.get_child(0) as Label
	tr_hdr.add_child(status_pill)

	_relay_bar = UiThemeFactory.SegmentedBar.new(12, UiThemeFactory.COL_ACCENT, Vector2(180, 12), "Progresso Radio-Fari")
	_relay_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_relay_bar.ratio = 0.0
	_relay_bar.set_accessible_value("Progresso Radio-Fari", "0 su %d" % _last_relays_total)
	tr_vb.add_child(_relay_bar)

	_objective_label = UiThemeFactory.make_label(
		"", "label", UiThemeFactory.COL_DOSSIER, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	tr_vb.add_child(_objective_label)

	_compass_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_CYAN, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_compass_lbl.visible = false
	tr_vb.add_child(_compass_lbl)

	_device_label = UiThemeFactory.make_label(
		InputPromptManager.get_compact_device_hint(),
		"caption",
		UiThemeFactory.COL_MUTED,
		UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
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
	_speed_pill.theme_type_variation = &"WarnPanel"
	_speed_pill.visible = false
	_root.add_child(_speed_pill)
	_speed_label = Label.new()
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speed_label.theme_type_variation = &"WarnLabel"
	UiThemeFactory.apply_subheading(_speed_label, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_speed_label.visible = false
	_speed_pill.add_child(_speed_label)

	# Context prompt pill
	_prompt_panel = UiThemeFactory.make_panel("island", UiThemeFactory.COL_ACCENT)
	_prompt_panel.name = "InteractionPromptPanel"
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -300
	_prompt_panel.offset_right = 300
	_prompt_panel.offset_bottom = -42
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.custom_minimum_size = Vector2(560, 0)
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)

	_prompt_label = UiThemeFactory.make_label("", "label", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.set_accessible_label(_prompt_label, "Suggerimento interazione")
	UiThemeFactory.set_accessibility_live(_prompt_label, AccessibilityServer.LIVE_POLITE)
	_prompt_panel.add_child(_prompt_label)

	# Dialogue sheet
	_dialogue_panel = UiThemeFactory.make_panel("default", Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1)
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 110
	_dialogue_panel.offset_right = -110
	_dialogue_panel.offset_top = -176
	_dialogue_panel.offset_bottom = -28
	_dialogue_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dialogue_panel.visible = false
	_root.add_child(_dialogue_panel)
	UiThemeFactory.add_corner_brackets(_dialogue_panel, UiThemeFactory.COL_ACCENT, 22.0, 1.2)

	var d_vb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_SM)
	_dialogue_panel.add_child(d_vb)

	_dialogue_speaker = UiThemeFactory.make_label(
		"", "body", UiThemeFactory.COL_ACCENT, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	d_vb.add_child(_dialogue_speaker)

	_dialogue_scroll = ScrollContainer.new()
	_dialogue_scroll.name = "DialogueTextScroll"
	_dialogue_scroll.follow_focus = true
	_dialogue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dialogue_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialogue_scroll.custom_minimum_size = Vector2(0, 48)
	d_vb.add_child(_dialogue_scroll)

	_dialogue_text = Label.new()
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_subheading(_dialogue_text, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_dialogue_scroll.add_child(_dialogue_text)

	_dialogue_next_btn = Button.new()
	_dialogue_next_btn.text = InputPromptManager.format_tokens(tr("HUD_DIALOGUE_NEXT"))
	_dialogue_next_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_dialogue_next_btn.pressed.connect(advance_dialogue)
	d_vb.add_child(_dialogue_next_btn)

	if has_node("/root/CaptionOverlay"):
		var cap: Node = get_node("/root/CaptionOverlay")
		cap.call("register_bottom_blocker", _prompt_panel)
		cap.call("register_bottom_blocker", _dialogue_panel)

	# Modal overlay sheet (Dossier / Lista Mosse / Comandi / Pausa / Karma)
	_overlay_layer = Control.new()
	_overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.visible = false
	_root.add_child(_overlay_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.add_child(dim)

	var panel := UiThemeFactory.make_panel("default", Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -270
	panel.offset_bottom = 270
	_overlay_layer.add_child(panel)
	UiThemeFactory.add_corner_brackets(panel, UiThemeFactory.COL_ACCENT, 22.0, 1.2)

	var ov_vb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_MD)
	panel.add_child(ov_vb)

	var hdr := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
	ov_vb.add_child(hdr)

	var tag_panel := UiThemeFactory.make_dossier_tag("BUNKER FILE")
	_overlay_tag = tag_panel.get_child(0) as Label
	hdr.add_child(tag_panel)

	_overlay_title = UiThemeFactory.make_label("", "heading", UiThemeFactory.COL_TEXT)
	_overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_overlay_title)

	_overlay_close_btn = Button.new()
	_overlay_close_btn.text = tr("UI_CLOSE")
	_overlay_close_btn.pressed.connect(close_overlay)
	hdr.add_child(_overlay_close_btn)

	_overlay_scroll = ScrollContainer.new()
	_overlay_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ov_vb.add_child(_overlay_scroll)

	_overlay_body = UiThemeFactory.make_vbox(8)
	_overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_scroll.add_child(_overlay_body)


func update_active_character(char_id: String) -> void:
	_last_char_id = char_id
	var ch := GameDatabase.get_character(char_id)
	if ch.is_empty():
		return
	var acc: Color = ch.get("accent_color", UiThemeFactory.COL_ACCENT)
	if _active_portrait_slot != null:
		for c in _active_portrait_slot.get_children():
			c.queue_free()
		_active_portrait_slot.add_child(UiThemeFactory.make_portrait_badge(char_id, acc, Vector2(44, 44)))
	_active_label.text = "%s  ·  %s" % [ch["name"], ch["role"]]
	UiThemeFactory.set_text_color(_active_label, UiThemeFactory.COL_TEXT)
	_ability_label.text = InputPromptManager.format_tokens(
		"%s  •  %s" % [str(ch["ability_name"]), str(ch["ability_hint"])]
	)
	if _energy_bar:
		_energy_bar.fill_color = acc
		_energy_bar.queue_redraw()
	_sync_energy_display()
	for cid in _party_buttons.keys():
		var b: Button = _party_buttons[cid]
		var is_sel: bool = str(cid) == char_id
		if is_sel:
			UiThemeFactory.style_button(b, "custom", acc, 1, acc)
			UiThemeFactory.set_text_color(b, UiThemeFactory.COL_TEXT_DARK)
			UiThemeFactory.apply_toggle_button_state(
				b,
				true,
				b.get_theme_stylebox("normal") if b.has_theme_stylebox_override("normal") else null,
				UiThemeFactory.COL_TEXT_DARK
			)
		else:
			UiThemeFactory.style_button(b, "custom", Color(1.0, 1.0, 1.0, 0.0), 1, Color(1.0, 1.0, 1.0, 0.06))
			UiThemeFactory.set_text_color(b, UiThemeFactory.COL_MUTED)
			UiThemeFactory.apply_toggle_button_state(
				b,
				false,
				null,
				null,
				b.get_theme_stylebox("normal") if b.has_theme_stylebox_override("normal") else null,
				UiThemeFactory.COL_MUTED
			)


func set_energy_ratio(ratio: float) -> void:
	if _energy_bar:
		_energy_bar.ratio = clampf(ratio, 0.0, 1.0)
	_sync_energy_display()


func _sync_energy_display() -> void:
	var ratio_val: float = _energy_bar.ratio if _energy_bar else 1.0
	var pct: int = int(roundf(clampf(ratio_val, 0.0, 1.0) * 100.0))
	var pct_str := "%d%%" % pct
	if _energy_value_label:
		_energy_value_label.text = pct_str
	if _energy_bar:
		_energy_bar.set_accessible_value("Energia combattente", pct_str)


func update_objectives(relays_on: int, relays_total: int, dossiers_on: int, dossiers_total: int) -> void:
	_use_custom_status = false
	_last_relays_on = relays_on
	_last_relays_total = relays_total
	_last_dossiers_on = dossiers_on
	_last_dossiers_total = dossiers_total
	if _relay_bar:
		_relay_bar.ratio = float(relays_on) / maxf(1.0, float(relays_total))
		_relay_bar.set_accessible_value("Progresso Radio-Fari", "%d su %d" % [relays_on, relays_total])
	_objective_label.text = (
		"RELAY: %d/%d   |   DOSSIER: %d/%d\n%s"
		% [relays_on, relays_total, dossiers_on, dossiers_total, InputPromptManager.get_hud_quick_bar()]
	)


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


func configure_overlay_copy(
	pause_title: String = "", movelist_hint: String = "", help_title: String = "", help_body: String = ""
) -> void:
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
	_toast_timer = GameState.get_toast_duration(duration)
	set_process(true)


func show_combo(count: int, finisher_text: String = "") -> void:
	if count <= 0 and finisher_text.is_empty():
		_combo_label.visible = false
		return
	_combo_label.visible = true
	_combo_label.text = (
		("%s\n%d HIT COMBO" % [finisher_text, count]) if not finisher_text.is_empty() else ("%d HIT COMBO" % count)
	)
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


static func format_dialogue_speaker(speaker: String, tone: String) -> String:
	match tone:
		"dreamcore":
			return "◆ [DREAMCORE] %s" % speaker
		"alert":
			return "▲ [ALERT] %s" % speaker
		_:
			return "● [INFO] %s" % speaker


func _show_current_dialogue() -> void:
	if _dialogue_queue.is_empty():
		_dialogue_panel.visible = false
		if _dialogue_callback.is_valid():
			var cb := _dialogue_callback
			_dialogue_callback = Callable()
			cb.call()
		return
	var line: Dictionary = _dialogue_queue[0]
	var speaker_raw: String = tr(str(line.get("speaker", "HUD_SPEAKER_TERMINAL")))
	var tone: String = str(line.get("tone", "normal"))
	_dialogue_speaker.text = format_dialogue_speaker(speaker_raw, tone)
	match tone:
		"dreamcore":
			UiThemeFactory.set_text_color(_dialogue_speaker, Color("#FF6B6B"))
		"alert":
			UiThemeFactory.set_text_color(_dialogue_speaker, UiThemeFactory.COL_WARN)
		_:
			UiThemeFactory.set_text_color(_dialogue_speaker, UiThemeFactory.COL_ACCENT)
	_dialogue_text.text = InputPromptManager.format_tokens(tr(str(line.get("text", ""))))
	if _dialogue_scroll != null and is_instance_valid(_dialogue_scroll):
		_dialogue_scroll.scroll_vertical = 0
	_update_dialogue_panel_height()
	call_deferred("_update_dialogue_panel_height")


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


func _wire_overlay_focus_neighbors() -> void:
	var body_controls: Array[Control] = UiFocusManager.collect_focusables(_overlay_body)
	UiFocusManager.wire_vertical_chain(body_controls, false)
	if (
		_overlay_close_btn != null
		and is_instance_valid(_overlay_close_btn)
		and _overlay_close_btn.visible
		and not body_controls.is_empty()
	):
		UiFocusManager.link_vertical([_overlay_close_btn], [body_controls[0]])


func _open_overlay_focus(initial_focus: Control = null) -> void:
	var dismissible: bool = _overlay_kind != "karma"
	if _overlay_close_btn != null and is_instance_valid(_overlay_close_btn):
		_overlay_close_btn.visible = dismissible
	_wire_overlay_focus_neighbors()
	_overlay_focus_scope.set_scroll_container(_overlay_scroll)
	_overlay_focus_scope.open(
		_overlay_layer, initial_focus, _overlay_close_btn if dismissible else null, [], _overlay_body
	)


func show_dossier(dossier_id: String) -> void:
	var d := GameDatabase.get_dossier(dossier_id)
	if d.is_empty():
		return
	_last_dossier_id = dossier_id
	_clear_overlay()
	_overlay_kind = "dossier"
	if _overlay_tag:
		_overlay_tag.text = str(d["classification"])
	_overlay_title.text = "%s — %s" % [d["code"], d["title"]]
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = tr("HUD_DOSSIER_BODY_FMT") % [d["sector"], "\n\n".join(d["body"])]
	_overlay_body.add_child(lbl)
	_set_overlay_open(true)
	_open_overlay_focus()


func show_movelist(active_char_id: String) -> void:
	_last_char_id = active_char_id
	_clear_overlay()
	_overlay_kind = "movelist"
	var ch := GameDatabase.get_character(active_char_id)
	if _overlay_tag:
		_overlay_tag.text = InputPromptManager.get_device_label()
	_overlay_title.text = tr("HUD_MOVELIST_TITLE_FMT") % str(ch.get("name", "")).to_upper()

	var movelist_hint := _movelist_hint_override if not _movelist_hint_override.is_empty() else tr("HUD_MOVELIST_HINT")
	var hdr := (
		UiThemeFactory
		. make_label(
			(
				"%s\n%s"
				% [
					tr("HUD_MOVELIST_HEADER_FMT") % [GameState.combo_points, ", ".join(ch.get("fighting_styles", []))],
					movelist_hint,
				]
			),
			"body",
			UiThemeFactory.COL_DOSSIER
		)
	)
	_overlay_body.add_child(hdr)

	var combos := CombatDatabase.get_combos_for_character(active_char_id)
	for combo in combos:
		var cid := str(combo["id"])
		var unlocked := GameState.is_combo_unlocked(cid)
		var cost := int(combo.get("cost", 0))
		var border_col := Color(0.20, 0.85, 0.48, 0.42) if unlocked else Color(1.0, 1.0, 1.0, 0.16)
		var fill_col := Color(0.08, 0.18, 0.16, 0.72) if unlocked else Color(0.075, 0.095, 0.135, 0.76)
		var card := UiThemeFactory.make_panel("default", border_col, fill_col, 1)
		_overlay_body.add_child(card)

		var row := UiThemeFactory.make_hbox(12)
		card.add_child(row)

		var vb := UiThemeFactory.make_vbox(3)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(vb)

		var hdr_row := UiThemeFactory.make_hbox(8)
		vb.add_child(hdr_row)
		var tier_str := str(combo.get("tier", "BASE"))
		var tier_col := (
			UiThemeFactory.COL_CYAN
			if tier_str.begins_with("T1")
			else (
				UiThemeFactory.COL_ACCENT
				if tier_str.begins_with("T2")
				else (UiThemeFactory.COL_WARN if tier_str.begins_with("T3") else UiThemeFactory.COL_DANGER)
			)
		)
		if tier_str == "BASE":
			tier_col = UiThemeFactory.COL_MUTED
		hdr_row.add_child(UiThemeFactory.make_status_pill(tier_str, tier_col))

		var eff_str := ("  [%s]" % str(combo["effect"])) if combo.has("effect") else ""
		var title := UiThemeFactory.make_label(
			(
				"%s%s   —   %s"
				% [
					str(combo["name"]),
					eff_str,
					tr("HUD_COMBO_UNLOCKED") if unlocked else (tr("HUD_COMBO_LOCKED_FMT") % cost)
				]
			),
			"body",
			UiThemeFactory.COL_TEXT if unlocked else UiThemeFactory.COL_WARN
		)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_row.add_child(title)

		var seq := UiThemeFactory.make_label(
			(
				tr("HUD_COMBO_CMD_FMT")
				% [InputPromptManager.format_steps(combo.get("steps", [])), float(combo.get("dmg", 0.0))]
			),
			"label",
			UiThemeFactory.COL_DOSSIER
		)
		vb.add_child(seq)

		var desc := UiThemeFactory.make_label(tr(str(combo.get("desc", ""))), "caption", UiThemeFactory.COL_MUTED)
		vb.add_child(desc)

		if not unlocked:
			var ubtn := Button.new()
			ubtn.text = tr("HUD_BTN_UNLOCK_FMT") % cost
			ubtn.disabled = GameState.combo_points < cost
			ubtn.pressed.connect(
				func():
					if GameState.unlock_combo(cid, true):
						AudioManager.play_sfx("relay_on")
						show_toast(tr("HUD_TOAST_COMBO_UNLOCKED_FMT") % str(combo["name"]))
						show_movelist(active_char_id)
			)
			row.add_child(ubtn)

	_set_overlay_open(true)
	_open_overlay_focus()


func show_help() -> void:
	_clear_overlay()
	_overlay_kind = "help"
	if _overlay_tag:
		_overlay_tag.text = InputPromptManager.get_device_label()
	_overlay_title.text = _help_title_override if not _help_title_override.is_empty() else tr("HUD_HELP_TITLE")
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var help_body := _help_body_override if not _help_body_override.is_empty() else tr("HUD_HELP_BODY")
	l.text = InputPromptManager.format_tokens(help_body)
	_overlay_body.add_child(l)
	_set_overlay_open(true)
	_open_overlay_focus()


func show_pause() -> void:
	_clear_overlay()
	_overlay_kind = "pause"
	if not _paused:
		_paused = true
		pause_toggled.emit(true)
	if _overlay_tag:
		_overlay_tag.text = tr("HUD_PAUSE_TAG")
	_overlay_title.text = _pause_title_override if not _pause_title_override.is_empty() else tr("HUD_PAUSE_TITLE")

	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 12)
	_overlay_body.add_child(lang_row)

	var lang_lbl := Label.new()
	lang_lbl.text = tr("SETTINGS_LANGUAGE")
	lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_row.add_child(lang_lbl)

	var lang_opt := OptionButton.new()
	lang_opt.name = "LanguageSelect"
	lang_opt.custom_minimum_size = Vector2(220, 32)
	var lang_sel := 0
	for i in range(GameState.LOCALE_OPTIONS.size()):
		var opt_entry: Dictionary = GameState.LOCALE_OPTIONS[i]
		lang_opt.add_item(str(opt_entry["label"]), i)
		if str(opt_entry["id"]) == GameState.locale:
			lang_sel = i
	lang_opt.selected = lang_sel
	lang_opt.item_selected.connect(
		func(idx: int):
			var chosen_loc := str(GameState.LOCALE_OPTIONS[idx]["id"])
			GameState.set_locale(chosen_loc, true)
			AudioManager.play_sfx("ui_beep")
	)
	lang_row.add_child(lang_opt)

	var first_toggle: Control = null
	for t in [
		{"key": "auto_camera", "label": tr("SETTINGS_AUTO_CAM_RECOMMENDED"), "val": GameState.auto_camera},
		{"key": "bloom_enabled", "label": tr("SETTINGS_BLOOM"), "val": GameState.bloom_enabled},
		{"key": "ssao_enabled", "label": tr("SETTINGS_SSAO_SHORT"), "val": GameState.ssao_enabled},
		{
			"key": "volumetric_fog_enabled",
			"label": tr("SETTINGS_VOLUMETRIC_FOG"),
			"val": GameState.volumetric_fog_enabled
		},
		{"key": "outline_enabled", "label": tr("SETTINGS_OUTLINE"), "val": GameState.outline_enabled},
		{"key": "gore_enabled", "label": tr("SETTINGS_GORE"), "val": GameState.gore_enabled},
		{"key": "reduce_flash_enabled", "label": tr("SETTINGS_ACCESS_REDUCE_FLASH"), "val": GameState.reduce_flash_enabled},
	]:
		var chk := CheckButton.new()
		chk.name = "PauseToggle_" + str(t["key"])
		chk.text = t["label"]
		chk.button_pressed = t["val"]
		chk.toggled.connect(func(v: bool): GameState.set_setting(t["key"], v))
		_overlay_body.add_child(chk)
		if first_toggle == null:
			first_toggle = chk

	var preset_chk := CheckButton.new()
	preset_chk.name = "PausePresetCheck"
	preset_chk.text = tr("SETTINGS_KB_ONLY_PRESET")
	preset_chk.button_pressed = GameState.input_preset == "keyboard_only"
	preset_chk.toggled.connect(
		func(v: bool): GameState.set_setting("input_preset", "keyboard_only" if v else "pc_primary")
	)
	_overlay_body.add_child(preset_chk)

	var notif_dur_chk := CheckButton.new()
	notif_dur_chk.name = "ExtendedNotificationDurationChk"
	notif_dur_chk.text = tr("SETTINGS_ACCESS_EXTENDED_NOTIFICATIONS")
	notif_dur_chk.button_pressed = GameState.extended_notification_duration_enabled
	notif_dur_chk.toggled.connect(func(v: bool): GameState.set_setting("extended_notification_duration_enabled", v))
	_overlay_body.add_child(notif_dur_chk)

	var res_btn := Button.new()
	res_btn.name = "PauseResumeBtn"
	res_btn.text = tr("HUD_BTN_RESUME")
	res_btn.pressed.connect(close_overlay)
	_overlay_body.add_child(res_btn)

	var title_btn := Button.new()
	title_btn.name = "PauseTitleBtn"
	title_btn.text = tr("HUD_BTN_RETURN_TITLE")
	title_btn.pressed.connect(func(): return_to_title_requested.emit())
	_overlay_body.add_child(title_btn)

	_set_overlay_open(true)
	_open_overlay_focus(first_toggle)


func show_karma_choice() -> void:
	_clear_overlay()
	_overlay_kind = "karma"
	if _overlay_tag:
		_overlay_tag.text = tr("HUD_KARMA_TAG")
	_overlay_title.text = tr("HUD_KARMA_TITLE")
	var intro := Label.new()
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.text = tr("HUD_KARMA_INTRO")
	_overlay_body.add_child(intro)
	var first_choice_btn: Control = null
	var choice_idx: int = 0
	for choice in GameDatabase.KARMA_CHOICES:
		var loc_choice: Dictionary = choice.duplicate(true)
		loc_choice["label"] = tr(str(choice["label"]))
		loc_choice["subtitle"] = tr(str(choice["subtitle"]))
		loc_choice["outcome"] = tr(str(choice["outcome"]))
		var btn := Button.new()
		btn.name = "KarmaChoiceBtn_%d" % choice_idx
		choice_idx += 1
		btn.text = "%s\n%s" % [loc_choice["label"], loc_choice["subtitle"]]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(
			func():
				_overlay_kind = ""
				_set_overlay_open(false)
				_overlay_focus_scope.close(true)
				karma_selected.emit(loc_choice)
		)
		_overlay_body.add_child(btn)
		if first_choice_btn == null:
			first_choice_btn = btn
	_set_overlay_open(true)
	_open_overlay_focus(first_choice_btn)


func _input(event: InputEvent) -> void:
	if _overlay_layer != null and _overlay_layer.visible:
		if _overlay_focus_scope.handle_input(event, _overlay_scroll):
			return


func _unhandled_input(event: InputEvent) -> void:
	if (
		_overlay_layer != null
		and _overlay_layer.visible
		and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"))
	):
		if _overlay_kind != "karma":
			get_viewport().set_input_as_handled()
			close_overlay()
			return
	if _dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		advance_dialogue()
		get_viewport().set_input_as_handled()
