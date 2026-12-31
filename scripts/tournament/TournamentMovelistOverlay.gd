class_name TournamentMovelistOverlay
extends Control

## Overlay modulare della Lista Mosse in pausa per TournamentMatch:
## - Raggruppa le mosse in carte strutturate (Base & Combo, Speciali SP, Jankie Link JP)
## - Mostra input formattati, pillole costo risorse, badge proprietà/stato e descrizione
## - Include toggle opzionale S/A/R Frame Data e supporto tab P1/P2 in locale 2P
## - Gira con PROCESS_MODE_WHEN_PAUSED su CanvasLayer dedicato senza corrompere TimeScaleManager

signal close_requested
signal slot_selected(slot: int)
signal demo_requested(move_data: MoveData)
signal pin_toggled(move_data: MoveData)

var panel: PanelContainer = null
var scroll_container: ScrollContainer = null
var summary_label: Label = null
var tab_row: HBoxContainer = null
var tab_p1_btn: Button = null
var tab_p2_btn: Button = null
var frame_data_toggle: CheckButton = null
var close_btn: Button = null

var _backdrop: ColorRect = null
var _title_lbl: Label = null
var _pause_pill_host: HBoxContainer = null
var _pause_pill: PanelContainer = null
var _cards_vbox: VBoxContainer = null
var _footer_lbl: Label = null
var _frame_data_labels: Array[Label] = []
var _pin_buttons: Dictionary = {}
var _show_frame_data: bool = false
var _training_mode: bool = false
var _pinned_move_id: String = ""
var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _p2_is_local: bool = false
var _refreshing_hc: bool = false
var _last_target_fighter: FighterActor = null
var _last_active_slot: int = 1
var _last_p1_fighter: FighterActor = null
var _last_p2_fighter: FighterActor = null


func _init() -> void:
	name = "TournamentMovelistOverlay"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false


func _ready() -> void:
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()


func _connect_signals() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb_set):
			gs.connect("settings_changed", cb_set)


func _disconnect_signals() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_set):
			gs.disconnect("settings_changed", cb_set)


func _on_settings_changed() -> void:
	refresh_high_contrast()


func refresh_high_contrast() -> void:
	if _refreshing_hc:
		return
	_refreshing_hc = true
	var hc: bool = UiThemeFactory.is_high_contrast()
	UiThemeFactory.apply_shared_theme(self)
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.color = UiThemeFactory.COL_HC_BG if hc else Color(0.015, 0.022, 0.036, 0.76)
	if panel != null and is_instance_valid(panel):
		UiThemeFactory.style_panel(panel, "glass", UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2)
	if _title_lbl != null and is_instance_valid(_title_lbl):
		UiThemeFactory.set_text_color(_title_lbl, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT)
	if (
		_pause_pill != null
		and is_instance_valid(_pause_pill)
		and _pause_pill_host != null
		and is_instance_valid(_pause_pill_host)
	):
		var idx: int = _pause_pill.get_index()
		_pause_pill_host.remove_child(_pause_pill)
		_pause_pill.free()
		_pause_pill = _make_pill("COMBATTIMENTO IN PAUSA", UiThemeFactory.COL_WARN)
		_pause_pill.name = "MovelistPausePill"
		_pause_pill_host.add_child(_pause_pill)
		_pause_pill_host.move_child(_pause_pill, idx)
	if summary_label != null and is_instance_valid(summary_label):
		UiThemeFactory.set_text_color(summary_label, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_DOSSIER)
	if _footer_lbl != null and is_instance_valid(_footer_lbl):
		UiThemeFactory.set_text_color(_footer_lbl, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_MUTED)
	if _last_target_fighter != null and is_instance_valid(_last_target_fighter):
		refresh_for_fighter(_last_target_fighter, _last_active_slot, _last_p1_fighter, _last_p2_fighter)
	UiThemeFactory.refresh_node_high_contrast(self)
	_refreshing_hc = false


func setup(p2_is_local: bool, training_mode: bool = false) -> void:
	_p2_is_local = p2_is_local
	_training_mode = training_mode
	UiThemeFactory.apply_shared_theme(self)
	_build_ui()


func set_training_mode(enabled: bool) -> void:
	if _training_mode == enabled:
		return
	_training_mode = enabled
	if _last_target_fighter != null and is_instance_valid(_last_target_fighter):
		refresh_for_fighter(_last_target_fighter, _last_active_slot, _last_p1_fighter, _last_p2_fighter)


func is_training_mode() -> bool:
	return _training_mode


func set_pinned_move_id(move_id: String) -> void:
	_pinned_move_id = move_id
	_sync_pin_button_states()


func _sync_pin_button_states() -> void:
	for key_v: Variant in _pin_buttons.keys():
		var key: String = str(key_v)
		var btn: Button = _pin_buttons[key_v] as Button
		if btn == null or not is_instance_valid(btn):
			continue
		var is_pinned: bool = not _pinned_move_id.is_empty() and key == _pinned_move_id
		btn.set_pressed_no_signal(is_pinned)
		btn.text = "📌 Pinned" if is_pinned else "📌 Pin to HUD"


func _get_attack_height_color(height: MoveData.AttackHeight) -> Color:
	match height:
		MoveData.AttackHeight.LOW:
			return UiThemeFactory.COL_CYAN
		MoveData.AttackHeight.OVERHEAD:
			return UiThemeFactory.COL_WARN
		MoveData.AttackHeight.HIGH:
			return UiThemeFactory.COL_DOSSIER
		_:
			return UiThemeFactory.COL_ACCENT


func _get_advantage_color(adv: int) -> Color:
	if adv > 0:
		return UiThemeFactory.COL_ACCENT
	if adv < 0:
		return UiThemeFactory.COL_DANGER
	return UiThemeFactory.COL_DOSSIER


func _make_pill(text: String, color: Color) -> PanelContainer:
	var p: PanelContainer = UiThemeFactory.make_status_pill(text, color)
	if p.get_child_count() > 0 and p.get_child(0) is Label:
		(p.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
	return p


func _make_tag(text: String, accent: Color) -> PanelContainer:
	var p: PanelContainer = UiThemeFactory.make_dossier_tag(text, accent)
	if p.get_child_count() > 0 and p.get_child(0) is Label:
		(p.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
	return p


func _build_ui() -> void:
	var hc: bool = UiThemeFactory.is_high_contrast()
	_backdrop = ColorRect.new()
	_backdrop.name = "MovelistBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = UiThemeFactory.COL_HC_BG if hc else Color(0.015, 0.022, 0.036, 0.76)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var margin := UiThemeFactory.make_margin(64, 36, 64, 36)
	margin.name = "MovelistSafeMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(margin)

	panel = UiThemeFactory.make_panel("glass", UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2)
	panel.name = "MovelistCardPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(panel)

	var root_vb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_MD)
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(root_vb)

	# --- HEADER ROW ---
	_pause_pill_host = UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
	var header_row := _pause_pill_host
	root_vb.add_child(header_row)

	_title_lbl = UiThemeFactory.make_label(
		"LISTA MOSSE ARENA",
		"heading",
		UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT,
		UiThemeFactory.HUD_MAX_TEXT_SCALE,
		false
	)
	_title_lbl.name = "MovelistTitleLabel"
	header_row.add_child(_title_lbl)

	_pause_pill = _make_pill("COMBATTIMENTO IN PAUSA", UiThemeFactory.COL_WARN)
	_pause_pill.name = "MovelistPausePill"
	header_row.add_child(_pause_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)

	frame_data_toggle = CheckButton.new()
	frame_data_toggle.name = "FrameDataToggleButton"
	frame_data_toggle.text = "Frame Data S/A/R"
	frame_data_toggle.button_pressed = _show_frame_data
	UiThemeFactory.apply_caption(frame_data_toggle, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	frame_data_toggle.toggled.connect(_on_frame_data_toggled)
	header_row.add_child(frame_data_toggle)

	close_btn = Button.new()
	close_btn.name = "MovelistCloseButton"
	close_btn.text = InputPromptManager.format_tokens("Riprendi {PAUSE}")
	UiThemeFactory.apply_caption(close_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	header_row.add_child(close_btn)

	# --- OPTIONAL P1 / P2 TABS ---
	if _p2_is_local:
		tab_row = UiThemeFactory.make_hbox(8)
		tab_row.name = "MovelistTabRow"
		root_vb.add_child(tab_row)

		tab_p1_btn = Button.new()
		tab_p1_btn.name = "MovelistTabP1"
		tab_p1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiThemeFactory.apply_label(tab_p1_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		tab_p1_btn.pressed.connect(func() -> void: slot_selected.emit(1))
		tab_row.add_child(tab_p1_btn)

		tab_p2_btn = Button.new()
		tab_p2_btn.name = "MovelistTabP2"
		tab_p2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiThemeFactory.apply_label(tab_p2_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		tab_p2_btn.pressed.connect(func() -> void: slot_selected.emit(2))
		tab_row.add_child(tab_p2_btn)

	# --- FIGHTER SUMMARY LINE (also preserves _movelist_body compatibility) ---
	summary_label = UiThemeFactory.make_label(
		"", "label", UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_DOSSIER, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	summary_label.name = "MovelistSummaryLabel"
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.add_child(summary_label)

	# --- SCROLLABLE CARDS AREA ---
	scroll_container = ScrollContainer.new()
	scroll_container.name = "MovelistScroll"
	scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.focus_mode = Control.FOCUS_ALL
	root_vb.add_child(scroll_container)

	_cards_vbox = UiThemeFactory.make_vbox(UiThemeFactory.SPACE_MD)
	_cards_vbox.name = "MovelistCardsContainer"
	_cards_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_container.add_child(_cards_vbox)

	# --- FOOTER HINT ---
	_footer_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_MUTED, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	_footer_lbl.name = "MovelistFooterLabel"
	_footer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vb.add_child(_footer_lbl)


func set_frame_data_visible(enabled: bool) -> void:
	_show_frame_data = enabled
	if frame_data_toggle != null and frame_data_toggle.button_pressed != enabled:
		frame_data_toggle.set_pressed_no_signal(enabled)
	for lbl: Label in _frame_data_labels:
		if is_instance_valid(lbl):
			lbl.visible = enabled


func is_frame_data_visible() -> bool:
	return _show_frame_data


func _on_frame_data_toggled(toggled_on: bool) -> void:
	set_frame_data_visible(toggled_on)
	AudioManager.play_sfx("ui_beep")


func open_overlay() -> void:
	visible = true
	if scroll_container != null:
		scroll_container.scroll_vertical = 0
	_focus_scope.set_scroll_container(scroll_container)
	_focus_scope.open(panel, close_btn, close_btn, [], _cards_vbox)


func close_overlay(restore_focus: bool = true) -> void:
	visible = false
	_focus_scope.close(restore_focus)


func refresh_for_fighter(
	target_fighter: FighterActor, active_slot: int, p1_fighter: FighterActor, p2_fighter: FighterActor
) -> void:
	if target_fighter == null or summary_label == null or _cards_vbox == null:
		return
	_last_target_fighter = target_fighter
	_last_active_slot = active_slot
	_last_p1_fighter = p1_fighter
	_last_p2_fighter = p2_fighter

	if _p2_is_local and tab_p1_btn != null and tab_p2_btn != null and p1_fighter != null:
		var hc: bool = UiThemeFactory.is_high_contrast()
		var p1_label: String = "P1: %s" % p1_fighter.fighter_id.to_upper()
		var p2_label: String = "P2: %s" % (p2_fighter.fighter_id.to_upper() if p2_fighter != null else "P2")
		tab_p1_btn.text = ("▶ " + p1_label) if active_slot == 1 else p1_label
		tab_p2_btn.text = ("▶ " + p2_label) if active_slot == 2 else p2_label
		var p1_active_col: Color = UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_ACCENT
		var p2_active_col: Color = UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_DANGER
		var inactive_col: Color = UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_MUTED
		UiThemeFactory.set_text_color(tab_p1_btn, p1_active_col if active_slot == 1 else inactive_col)
		UiThemeFactory.set_text_color(tab_p2_btn, p2_active_col if active_slot == 2 else inactive_col)

	var ch: PlayerInputChannel = target_fighter.input_channel
	var dev_label: String = (
		InputManager.get_device_label_for_channel(ch) if _p2_is_local else InputPromptManager.get_device_label()
	)
	var ms: Dictionary = target_fighter.moveset
	var fd: FighterData = target_fighter.fighter_data
	var slot_prefix: String = ("P%d • " % active_slot) if _p2_is_local else ""
	var archetype: String = str(ms.get("archetype", ""))
	var summary_parts: Array[String] = [
		"%s%s [%s]" % [slot_prefix, target_fighter.fighter_id.to_upper(), target_fighter.get_form_label()],
		archetype,
		dev_label,
	]
	var eff_mod: StatModifier = target_fighter.get_effective_stat_modifier()
	if eff_mod != null and not eff_mod.label.is_empty():
		summary_parts.append("MOD: %s" % eff_mod.label)
	summary_label.text = "  •  ".join(summary_parts)

	if close_btn != null:
		close_btn.text = _format_input("Riprendi {PAUSE}", ch)

	var raw_footer: String = (
		"PRESA {GRAB}  •  PARATA {BLOCK}  •  DASH {DASH}  •  " + "FORMA {TRANSFORM}  •  Chiudi: {MOVELIST} / {PAUSE}"
	)
	if _footer_lbl != null:
		_footer_lbl.text = _format_input(raw_footer, ch)

	_rebuild_move_cards(fd, ms, ch)


func _format_input(raw: String, ch: PlayerInputChannel) -> String:
	return InputManager.format_tokens_for_channel(raw, ch) if _p2_is_local else InputPromptManager.format_tokens(raw)


func _clear_cards_sync() -> void:
	_frame_data_labels.clear()
	_pin_buttons.clear()
	if _cards_vbox == null:
		return
	var existing: Array[Node] = _cards_vbox.get_children()
	for child: Node in existing:
		_cards_vbox.remove_child(child)
		child.free()


func _rebuild_move_cards(fd: FighterData, ms: Dictionary, ch: PlayerInputChannel) -> void:
	_clear_cards_sync()

	var base_moves: Array[MoveData] = []
	var special_moves: Array[MoveData] = []
	var jankie_moves: Array[MoveData] = []

	if fd != null and not fd.moves.is_empty():
		for mv: MoveData in fd.moves:
			if mv == null:
				continue
			if mv.is_jankie_link or mv.jp_cost > 0.0 or mv.category == "jankie":
				jankie_moves.append(mv)
			elif mv.sp_cost > 0.0 or mv.category == "speciale":
				special_moves.append(mv)
			else:
				base_moves.append(mv)
	else:
		var btns: Dictionary = ms.get("buttons", {})
		for key_str: String in ["1", "2", "3", "4"]:
			var d: Dictionary = btns.get(key_str, {})
			if not d.is_empty():
				var fallback_mv: MoveData = MoveData.from_dict(d)
				fallback_mv.slot_index = int(key_str)
				if fallback_mv.input_notation.is_empty():
					match key_str:
						"1":
							fallback_mv.input_notation = "{LIGHT}"
						"2":
							fallback_mv.input_notation = "{HEAVY}"
						"3":
							fallback_mv.input_notation = "{SUBSTITUTION}"
						"4":
							fallback_mv.input_notation = "{SPECIAL}"
				base_moves.append(fallback_mv)

	_add_category_section(
		"MOSSE BASE & COMBO",
		"Movimenti base, combo, prese e difesa (generano SP e JP)",
		UiThemeFactory.COL_ACCENT,
		base_moves,
		ch,
		"BaseMovesSection"
	)
	_add_category_section(
		"MOSSE SPECIALI (SP)",
		"Tecniche direzionali potenziate da barra SP (soglie 25 / 30 / 35 SP)",
		UiThemeFactory.COL_CYAN,
		special_moves,
		ch,
		"SpecialMovesSection"
	)
	_add_category_section(
		"JANKIE LINK (100 JP)",
		"Tecnica suprema attivabile con barra JP al 100%",
		UiThemeFactory.COL_WARN,
		jankie_moves,
		ch,
		"JankieLinkSection"
	)


func _add_category_section(
	title: String, subtitle: String, accent: Color, moves: Array[MoveData], ch: PlayerInputChannel, section_name: String
) -> void:
	if moves.is_empty():
		return

	var sec_vb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_SM)
	sec_vb.name = section_name
	sec_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_vbox.add_child(sec_vb)

	var hdr_row := UiThemeFactory.make_hbox(8)
	sec_vb.add_child(hdr_row)

	var pill := _make_pill(title, accent)
	hdr_row.add_child(pill)

	var sub_lbl := UiThemeFactory.make_label(
		subtitle,
		"caption",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_MUTED,
		UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(sub_lbl)

	for mv: MoveData in moves:
		sec_vb.add_child(_build_move_card(mv, accent, ch))


func _build_move_card(mv: MoveData, section_accent: Color, ch: PlayerInputChannel) -> PanelContainer:
	var hc: bool = UiThemeFactory.is_high_contrast()
	var card := PanelContainer.new()
	card.name = "MoveCard_%s" % (mv.move_id if not mv.move_id.is_empty() else str(mv.slot_index))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border_col := Color(section_accent.r, section_accent.g, section_accent.b, 0.48)
	var fill_col := (
		Color(UiThemeFactory.COL_PANEL_ALT.r, UiThemeFactory.COL_PANEL_ALT.g, UiThemeFactory.COL_PANEL_ALT.b, 0.88)
		. lerp(Color(section_accent.r, section_accent.g, section_accent.b, 0.88), 0.06)
	)
	var sb: StyleBoxFlat = UiThemeFactory.make_panel_style(border_col, fill_col, 1, 12, 12, 8)
	UiThemeFactory.apply_panel_style(card, sb)

	var vb := UiThemeFactory.make_vbox(5)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(vb)

	# Row 1: Slot + Name | Input Prompt | Resource Cost Pill
	var top_row := UiThemeFactory.make_hbox(8)
	vb.add_child(top_row)

	var name_lbl := UiThemeFactory.make_label(
		"%02d. %s" % [mv.slot_index, mv.move_name],
		"body",
		UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT,
		UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(name_lbl)

	if not mv.input_notation.is_empty():
		var input_text: String = _format_input(mv.input_notation, ch)
		var input_tag := _make_tag(input_text, section_accent)
		input_tag.name = "InputPromptTag"
		top_row.add_child(input_tag)

	if mv.jp_cost > 0.0:
		var jp_pill := _make_pill("%d JP" % int(roundf(mv.jp_cost)), UiThemeFactory.COL_WARN)
		jp_pill.name = "CostPill"
		top_row.add_child(jp_pill)
	elif mv.sp_cost > 0.0:
		var sp_pill := _make_pill("%d SP" % int(roundf(mv.sp_cost)), UiThemeFactory.COL_CYAN)
		sp_pill.name = "CostPill"
		top_row.add_child(sp_pill)
	elif mv.cooldown > 0.0:
		var cd_pill := _make_pill("CD %.1fs" % mv.cooldown, UiThemeFactory.COL_ACCENT)
		cd_pill.name = "CostPill"
		top_row.add_child(cd_pill)

	# Row 2: Property badges (explicit AttackHeight + signed Frame Advantage + combat properties)
	var props_flow := UiThemeFactory.make_hflow(UiThemeFactory.SPACE_SM, UiThemeFactory.SPACE_XS)
	props_flow.name = "PropertyBadgesFlow"

	var height_enum: MoveData.AttackHeight = mv.get_attack_height()
	var height_pill := _make_pill(mv.get_attack_height_label(), _get_attack_height_color(height_enum))
	height_pill.name = "AttackHeightBadge"
	props_flow.add_child(height_pill)

	var adv_hit: int = mv.get_advantage_on_hit()
	var adv_blk: int = mv.get_advantage_on_block()
	var hit_adv_pill := _make_pill("On Hit %+d" % adv_hit, _get_advantage_color(adv_hit))
	hit_adv_pill.name = "OnHitAdvantageBadge"
	props_flow.add_child(hit_adv_pill)

	var blk_adv_pill := _make_pill("On Block %+d" % adv_blk, _get_advantage_color(adv_blk))
	blk_adv_pill.name = "OnBlockAdvantageBadge"
	props_flow.add_child(blk_adv_pill)

	if mv.damage > 0.0:
		props_flow.add_child(_make_pill("%d DMG" % int(roundf(mv.damage)), UiThemeFactory.COL_DOSSIER))
	if mv.breaks_guard:
		props_flow.add_child(_make_pill("SPEZZA GUARDIA", UiThemeFactory.COL_WARN))
	if mv.launch_velocity > 0.0:
		props_flow.add_child(_make_pill("LANCIO", UiThemeFactory.COL_ACCENT))
	if mv.super_armor:
		props_flow.add_child(_make_pill("SUPER ARMOR", Color("#ff9c42")))
	if mv.hard_knockdown:
		props_flow.add_child(_make_pill("ATTERRAMENTO", UiThemeFactory.COL_DANGER))
	if not mv.effect.is_empty() and CombatDatabase.STATUS_META.has(mv.effect):
		var meta: Dictionary = CombatDatabase.STATUS_META[mv.effect]
		var st_label: String = str(meta.get("label", mv.effect))
		var st_col: Color = meta.get("color", UiThemeFactory.COL_ACCENT)
		props_flow.add_child(_make_pill(st_label, st_col))

	vb.add_child(props_flow)

	# Row 3: Description
	if not mv.description.is_empty():
		var desc_lbl := UiThemeFactory.make_label(
			mv.description,
			"caption",
			UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_DOSSIER,
			UiThemeFactory.HUD_MAX_TEXT_SCALE
		)
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(desc_lbl)

	# Row 4: Optional Frame Data (S / A / R + computed On Hit / On Block advantage)
	var fd_text := (
		"Frame Data (60fps):  S:%df  •  A:%df  •  R:%df   |   On Hit: %+df   •   On Block: %+df"
		% [
			mv.startup_frames,
			mv.active_frames,
			mv.recovery_frames,
			adv_hit,
			adv_blk,
		]
	)
	var fd_lbl := UiThemeFactory.make_label(
		fd_text,
		"caption",
		UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_MUTED,
		UiThemeFactory.HUD_MAX_TEXT_SCALE,
		false
	)
	fd_lbl.name = "FrameDataLabel"
	fd_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fd_lbl.visible = _show_frame_data
	vb.add_child(fd_lbl)
	_frame_data_labels.append(fd_lbl)

	# Row 5: Training Mode live actions (Play Demo + Pin to HUD) — disabled outside Training Mode
	if _training_mode:
		var actions_row := UiThemeFactory.make_hbox(8)
		actions_row.name = "TrainingMoveActionsRow"
		vb.add_child(actions_row)

		var demo_btn := Button.new()
		demo_btn.name = "PlayDemoButton"
		demo_btn.text = "▶ Play Demo"
		demo_btn.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_caption(demo_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		UiThemeFactory.set_accessible_label(
			demo_btn, "Play Demo: %s" % mv.move_name, "", "Esegui dimostrazione live di %s" % mv.move_name
		)
		demo_btn.pressed.connect(_on_demo_button_pressed.bind(mv))
		actions_row.add_child(demo_btn)

		var move_key: String = mv.move_id if not mv.move_id.is_empty() else str(mv.slot_index)
		var is_pinned: bool = not _pinned_move_id.is_empty() and move_key == _pinned_move_id
		var pin_btn := Button.new()
		pin_btn.name = "PinHudButton"
		pin_btn.toggle_mode = true
		pin_btn.button_pressed = is_pinned
		pin_btn.text = "📌 Pinned" if is_pinned else "📌 Pin to HUD"
		pin_btn.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_caption(pin_btn, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		UiThemeFactory.set_accessible_label(
			pin_btn, "Pin to HUD: %s" % mv.move_name, "", "Fissa %s sull'HUD di allenamento" % mv.move_name
		)
		pin_btn.pressed.connect(_on_pin_button_pressed.bind(mv))
		actions_row.add_child(pin_btn)
		_pin_buttons[move_key] = pin_btn

	return card


func _on_demo_button_pressed(mv: MoveData) -> void:
	if not _training_mode or mv == null:
		return
	AudioManager.play_sfx("ui_select")
	demo_requested.emit(mv)


func _on_pin_button_pressed(mv: MoveData) -> void:
	if not _training_mode or mv == null:
		return
	AudioManager.play_sfx("ui_beep")
	var move_key: String = mv.move_id if not mv.move_id.is_empty() else str(mv.slot_index)
	_pinned_move_id = "" if _pinned_move_id == move_key else move_key
	_sync_pin_button_states()
	pin_toggled.emit(mv)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("movelist") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_requested.emit()
		return
	if _focus_scope.handle_input(event, scroll_container):
		return
