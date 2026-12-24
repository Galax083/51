class_name GameHud
extends CanvasLayer


signal pause_toggled(is_paused: bool)
signal karma_selected(choice: Dictionary)
signal return_to_title_requested

var _root: Control
var _party_buttons: Dictionary = {}
var _active_label: Label
var _ability_label: Label
var _device_label: Label
var _objective_label: Label
var _points_label: Label
var _energy_bar: UiThemeFactory.SegmentedBar
var _relay_bar: UiThemeFactory.SegmentedBar
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _combo_label: Label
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
var _overlay_kind: String = ""
var _paused: bool = false
var _last_char_id: String = "nastysean"
var _last_relays_on: int = 0
var _last_relays_total: int = 3
var _last_dossiers_on: int = 0
var _last_dossiers_total: int = 5
var _last_prompt_raw: String = ""

func _ready() -> void:
	name = "GameHud"
	_build_ui()
	if has_node("/root/InputPromptManager"):
		InputPromptManager.input_device_changed.connect(_on_input_device_changed)
	GameState.combo_points_changed.connect(_on_combo_points_changed)
	_refresh_device_ui()
	set_process(true)

func _on_input_device_changed(_dev: String) -> void:
	_refresh_device_ui()

func _on_combo_points_changed(_pts: int) -> void:
	if _points_label:
		_points_label.text = "PT COMBO: %d" % GameState.combo_points

func _refresh_device_ui() -> void:
	if _device_label:
		_device_label.text = InputPromptManager.get_compact_device_hint()
	if _dialogue_next_btn:
		_dialogue_next_btn.text = InputPromptManager.format_tokens("AVANTI {INTERACT}")
	update_active_character(_last_char_id)
	update_objectives(_last_relays_on, _last_relays_total, _last_dossiers_on, _last_dossiers_total)
	if not _last_prompt_raw.is_empty():
		set_prompt(_last_prompt_raw)
	if _overlay_layer and _overlay_layer.visible:
		if _overlay_kind == "movelist":
			show_movelist(_last_char_id)
		elif _overlay_kind == "help":
			show_help()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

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

	# Top-left character terminal frame (inspired by Slug Bunker Terminal)
	var top_left := PanelContainer.new()
	top_left.position = Vector2(20, 18)
	top_left.custom_minimum_size = Vector2(390, 0)
	_root.add_child(top_left)
	UiThemeFactory.add_corner_brackets(top_left, UiThemeFactory.COL_ACCENT, 14.0, 2.5)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 5)
	top_left.add_child(tl_vb)

	var tl_hdr := HBoxContainer.new()
	tl_hdr.add_theme_constant_override("separation", 8)
	tl_vb.add_child(tl_hdr)

	_active_label = Label.new()
	_active_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_label.text = "• ATTIVO: Nastysean"
	_active_label.add_theme_font_size_override("font_size", 17)
	_active_label.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	tl_hdr.add_child(_active_label)

	_points_label = Label.new()
	_points_label.text = "PT COMBO: %d" % GameState.combo_points
	_points_label.add_theme_font_size_override("font_size", 12)
	_points_label.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	tl_hdr.add_child(_points_label)

	_energy_bar = UiThemeFactory.SegmentedBar.new(16, UiThemeFactory.COL_ACCENT, Vector2(340, 14))
	_energy_bar.ratio = 1.0
	tl_vb.add_child(_energy_bar)

	_ability_label = Label.new()
	_ability_label.text = ""
	_ability_label.add_theme_font_size_override("font_size", 12)
	_ability_label.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	tl_vb.add_child(_ability_label)

	var party_row := HBoxContainer.new()
	party_row.add_theme_constant_override("separation", 6)
	tl_vb.add_child(party_row)

	for i in range(GameDatabase.PLAYABLE_PROLOGUE_IDS.size()):
		var cid := GameDatabase.PLAYABLE_PROLOGUE_IDS[i]
		var ch := GameDatabase.get_character(cid)
		var btn := Button.new()
		btn.text = "%d:%s" % [i + 1, str(ch["name"]).split(" ")[0]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 12)
		party_row.add_child(btn)
		_party_buttons[cid] = btn

	# Top-right dossier protocol & segmented relay gauge
	var top_right := PanelContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -360
	top_right.offset_right = -20
	top_right.offset_top = 18
	top_right.offset_bottom = 132
	_root.add_child(top_right)
	UiThemeFactory.add_corner_brackets(top_right, UiThemeFactory.COL_ACCENT, 14.0, 2.5)

	var tr_vb := VBoxContainer.new()
	tr_vb.add_theme_constant_override("separation", 5)
	top_right.add_child(tr_vb)

	var tr_hdr := HBoxContainer.new()
	tr_vb.add_child(tr_hdr)
	var obj_hdr := Label.new()
	obj_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	obj_hdr.text = "FILE #00 // BUNKER PROTOCOL"
	obj_hdr.add_theme_font_size_override("font_size", 12)
	obj_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	tr_hdr.add_child(obj_hdr)

	var cls_tag := Label.new()
	cls_tag.text = "[CLASSIFIED]"
	cls_tag.add_theme_font_size_override("font_size", 10)
	cls_tag.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	tr_hdr.add_child(cls_tag)

	_relay_bar = UiThemeFactory.SegmentedBar.new(12, UiThemeFactory.COL_ACCENT, Vector2(300, 14))
	_relay_bar.ratio = 0.0
	tr_vb.add_child(_relay_bar)

	_objective_label = Label.new()
	_objective_label.text = ""
	_objective_label.add_theme_font_size_override("font_size", 12)
	tr_vb.add_child(_objective_label)

	_device_label = Label.new()
	_device_label.text = "INPUT: TASTIERA / MOUSE"
	_device_label.add_theme_font_size_override("font_size", 11)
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
	_combo_label.add_theme_font_size_override("font_size", 32)
	_combo_label.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	_combo_label.visible = false
	_root.add_child(_combo_label)

	# Toast
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -300
	_toast_label.offset_right = 300
	_toast_label.offset_top = 136
	_toast_label.offset_bottom = 176
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_toast_label.visible = false
	_root.add_child(_toast_label)

	# Context prompt
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -280
	_prompt_panel.offset_right = 280
	_prompt_panel.offset_top = -98
	_prompt_panel.offset_bottom = -44
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)
	UiThemeFactory.add_corner_brackets(_prompt_panel, UiThemeFactory.COL_ACCENT, 12.0, 2.0)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_prompt_panel.add_child(_prompt_label)

	# Dialogue box
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 110
	_dialogue_panel.offset_right = -110
	_dialogue_panel.offset_top = -176
	_dialogue_panel.offset_bottom = -28
	_dialogue_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2))
	_dialogue_panel.visible = false
	_root.add_child(_dialogue_panel)
	UiThemeFactory.add_corner_brackets(_dialogue_panel, UiThemeFactory.COL_ACCENT, 18.0, 3.0)

	var d_vb := VBoxContainer.new()
	d_vb.add_theme_constant_override("separation", 6)
	_dialogue_panel.add_child(d_vb)

	_dialogue_speaker = Label.new()
	_dialogue_speaker.add_theme_font_size_override("font_size", 16)
	_dialogue_speaker.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	d_vb.add_child(_dialogue_speaker)

	_dialogue_text = Label.new()
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.add_theme_font_size_override("font_size", 16)
	d_vb.add_child(_dialogue_text)

	_dialogue_next_btn = Button.new()
	_dialogue_next_btn.text = InputPromptManager.format_tokens("AVANTI {INTERACT}")
	_dialogue_next_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_dialogue_next_btn.pressed.connect(advance_dialogue)
	d_vb.add_child(_dialogue_next_btn)

	# Modal overlay (Dossier / Lista Mosse / Comandi / Pausa / Karma)
	_overlay_layer = Control.new()
	_overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.visible = false
	_root.add_child(_overlay_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.01, 0.76)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -460
	panel.offset_right = 460
	panel.offset_top = -270
	panel.offset_bottom = 270
	panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2))
	_overlay_layer.add_child(panel)
	UiThemeFactory.add_corner_brackets(panel, UiThemeFactory.COL_ACCENT, 20.0, 3.0)

	var ov_vb := VBoxContainer.new()
	ov_vb.add_theme_constant_override("separation", 10)
	panel.add_child(ov_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	ov_vb.add_child(hdr)

	var tag_panel := UiThemeFactory.make_dossier_tag("TOP SECRET // BUNKER FILE")
	_overlay_tag = tag_panel.get_child(0) as Label
	hdr.add_child(tag_panel)

	_overlay_title = Label.new()
	_overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_title.add_theme_font_size_override("font_size", 19)
	_overlay_title.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	hdr.add_child(_overlay_title)

	var close_btn := Button.new()
	close_btn.text = "CHIUDI"
	close_btn.pressed.connect(close_overlay)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ov_vb.add_child(scroll)

	_overlay_body = VBoxContainer.new()
	_overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_overlay_body)

func update_active_character(char_id: String) -> void:
	_last_char_id = char_id
	var ch := GameDatabase.get_character(char_id)
	if ch.is_empty():
		return
	_active_label.text = "• %s  (%s)" % [ch["name"], ch["role"]]
	_active_label.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_ability_label.text = InputPromptManager.format_tokens("%s  •  %s" % [str(ch["ability_name"]), str(ch["ability_hint"])])
	if _energy_bar:
		_energy_bar.fill_color = ch.get("accent_color", UiThemeFactory.COL_ACCENT)
		_energy_bar.queue_redraw()
	for cid in _party_buttons.keys():
		var b: Button = _party_buttons[cid]
		var is_sel: bool = str(cid) == char_id
		if is_sel:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_ACCENT, 2))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT_DARK)
		else:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT_DIM, Color(0.03, 0.08, 0.04, 0.8), 1))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)

func update_objectives(relays_on: int, relays_total: int, dossiers_on: int, dossiers_total: int) -> void:
	_last_relays_on = relays_on
	_last_relays_total = relays_total
	_last_dossiers_on = dossiers_on
	_last_dossiers_total = dossiers_total
	if _relay_bar:
		_relay_bar.ratio = float(relays_on) / maxf(1.0, float(relays_total))
	_objective_label.text = "RELAY: %d/%d   |   DOSSIER: %d/%d\n%s" % [
		relays_on, relays_total, dossiers_on, dossiers_total, InputPromptManager.get_hud_quick_bar()
	]

func set_prompt(text: String) -> void:
	_last_prompt_raw = text
	var formatted := InputPromptManager.format_tokens(text) if not text.is_empty() else ""
	_prompt_panel.visible = not formatted.is_empty() and not is_blocking_input()
	_prompt_label.text = formatted

func show_toast(text: String, duration: float = 2.6) -> void:
	_toast_label.text = InputPromptManager.format_tokens(text)
	_toast_label.visible = true
	_toast_timer = duration

func show_combo(count: int, finisher_text: String = "") -> void:
	if count <= 0 and finisher_text.is_empty():
		_combo_label.visible = false
		return
	_combo_label.visible = true
	_combo_label.text = ("%s\n%d HIT COMBO" % [finisher_text, count]) if not finisher_text.is_empty() else ("%d HIT COMBO" % count)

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

func close_overlay() -> void:
	if _overlay_kind == "karma":
		return
	_overlay_layer.visible = false
	_overlay_kind = ""
	if _paused:
		_paused = false
		pause_toggled.emit(false)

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
	_overlay_layer.visible = true

func show_movelist(active_char_id: String) -> void:
	_last_char_id = active_char_id
	_clear_overlay()
	_overlay_kind = "movelist"
	var ch := GameDatabase.get_character(active_char_id)
	if _overlay_tag: _overlay_tag.text = InputPromptManager.get_device_label()
	_overlay_title.text = "LISTA MOSSE & COMBO — %s" % str(ch.get("name", "")).to_upper()

	var hdr := Label.new()
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr.text = "Punti Combo disponibili: %d  |  Stili: %s\nSuggerimento: colpisci nemici/manichini, attiva Radio-Fari o trova Dossier per sbloccare nuove combo." % [
		GameState.combo_points, ", ".join(ch.get("fighting_styles", []))
	]
	hdr.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
	_overlay_body.add_child(hdr)

	var combos := CombatDatabase.get_combos_for_character(active_char_id)
	for combo in combos:
		var cid := str(combo["id"])
		var unlocked := GameState.is_combo_unlocked(cid)
		var cost := int(combo.get("cost", 0))
		var card := PanelContainer.new()
		var border_col := UiThemeFactory.COL_ACCENT if unlocked else UiThemeFactory.COL_DOSSIER_DARK
		card.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(border_col, Color(0.03, 0.085, 0.045, 0.92) if unlocked else Color(0.025, 0.045, 0.03, 0.88), 1))
		_overlay_body.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		row.add_child(vb)

		var eff_str := ("  [%s]" % str(combo["effect"])) if combo.has("effect") else ""
		var title := Label.new()
		title.text = "• %s%s   —   %s" % [str(combo["name"]), eff_str, "SBLOCCATA" if unlocked else ("BLOCCATA (%d PT)" % cost)]
		title.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if unlocked else UiThemeFactory.COL_WARN)
		title.add_theme_font_size_override("font_size", 15)
		vb.add_child(title)

		var seq := Label.new()
		seq.text = "COMANDO: %s   |   DMG: %.0f" % [InputPromptManager.format_steps(combo.get("steps", [])), float(combo.get("dmg", 0.0))]
		seq.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		seq.add_theme_font_size_override("font_size", 13)
		vb.add_child(seq)

		var desc := Label.new()
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.text = str(combo.get("desc", ""))
		desc.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		desc.add_theme_font_size_override("font_size", 12)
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

	_overlay_layer.visible = true

func show_help() -> void:
	_clear_overlay()
	_overlay_kind = "help"
	if _overlay_tag: _overlay_tag.text = InputPromptManager.get_device_label()
	_overlay_title.text = "COMANDI & OBIETTIVI"
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = InputPromptManager.format_tokens(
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
	_overlay_body.add_child(l)
	_overlay_layer.visible = true

func show_pause() -> void:
	_clear_overlay()
	_overlay_kind = "pause"
	_paused = true
	pause_toggled.emit(true)
	if _overlay_tag: _overlay_tag.text = "IMPOSTAZIONI"
	_overlay_title.text = "PAUSA — TERMINALE SLUG"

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

	var res_btn := Button.new()
	res_btn.text = "RIPRENDI"
	res_btn.pressed.connect(close_overlay)
	_overlay_body.add_child(res_btn)

	var title_btn := Button.new()
	title_btn.text = "TORNA AL TERMINALE INIZIALE"
	title_btn.pressed.connect(func(): return_to_title_requested.emit())
	_overlay_body.add_child(title_btn)

	_overlay_layer.visible = true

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
			_overlay_layer.visible = false
			_overlay_kind = ""
			karma_selected.emit(choice)
		)
		_overlay_body.add_child(btn)
	_overlay_layer.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if _dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		advance_dialogue()
		get_viewport().set_input_as_handled()
