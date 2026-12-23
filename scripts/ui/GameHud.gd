class_name GameHud
extends CanvasLayer

## HUD moderno ad alta leggibilità per il Prologo Story Mode.
## Gestisce barra party (1-4), obiettivi, prompt contestuale [E], dialoghi,
## lettore Dossier FBI, Movelist [V], Guida [H], Pausa [Esc] e scelta Karma.

signal pause_toggled(is_paused: bool)
signal karma_selected(choice: Dictionary)
signal return_to_title_requested

var _root: Control
var _party_buttons: Dictionary = {}
var _active_label: Label
var _ability_label: Label
var _objective_label: Label
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _combo_label: Label
var _toast_label: Label
var _toast_timer: float = 0.0

var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_queue: Array[Dictionary] = []
var _dialogue_callback: Callable = Callable()

var _overlay_layer: Control
var _overlay_title: Label
var _overlay_body: VBoxContainer
var _overlay_kind: String = ""
var _paused: bool = false

func _ready() -> void:
	name = "GameHud"
	_build_ui()
	set_process(true)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

func is_blocking_input() -> bool:
	return _dialogue_panel.visible or _overlay_layer.visible

func _build_ui() -> void:
	# Sottile vignetta cinematografica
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

	# Pannello personaggio attivo + barra party in alto a sinistra
	var top_left := PanelContainer.new()
	top_left.position = Vector2(20, 18)
	top_left.custom_minimum_size = Vector2(360, 0)
	_root.add_child(top_left)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 6)
	top_left.add_child(tl_vb)

	_active_label = Label.new()
	_active_label.text = "ATTIVO: Nastysean"
	_active_label.add_theme_font_size_override("font_size", 18)
	_active_label.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	tl_vb.add_child(_active_label)

	_ability_label = Label.new()
	_ability_label.text = "[F] Scatto & Salto Acrobatico"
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
		btn.text = "[%d] %s" % [i + 1, ch["name"].split(" ")[0]]
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 12)
		party_row.add_child(btn)
		_party_buttons[cid] = btn

	# Pannello obiettivi in alto a destra
	var top_right := PanelContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -330
	top_right.offset_right = -20
	top_right.offset_top = 18
	top_right.offset_bottom = 116
	_root.add_child(top_right)

	var tr_vb := VBoxContainer.new()
	tr_vb.add_theme_constant_override("separation", 4)
	top_right.add_child(tr_vb)

	var obj_hdr := Label.new()
	obj_hdr.text = "FILE #00: WINTER PROTOCOL"
	obj_hdr.add_theme_font_size_override("font_size", 12)
	obj_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	tr_vb.add_child(obj_hdr)

	_objective_label = Label.new()
	_objective_label.text = "RELAY: 0/3   |   DOSSIER: 0/5\n[V] Movelist  [H] Comandi  [Esc] Pausa"
	_objective_label.add_theme_font_size_override("font_size", 13)
	tr_vb.add_child(_objective_label)

	# Contatore Combo / FATALITY al centro-destra
	_combo_label = Label.new()
	_combo_label.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_combo_label.offset_left = -360
	_combo_label.offset_right = -28
	_combo_label.offset_top = -40
	_combo_label.offset_bottom = 40
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label.add_theme_font_size_override("font_size", 32)
	_combo_label.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	_combo_label.visible = false
	_root.add_child(_combo_label)

	# Toast notifiche
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -280
	_toast_label.offset_right = 280
	_toast_label.offset_top = 126
	_toast_label.offset_bottom = 166
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 16)
	_toast_label.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_toast_label.visible = false
	_root.add_child(_toast_label)

	# Prompt contestuale [E] in basso al centro
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -240
	_prompt_panel.offset_right = 240
	_prompt_panel.offset_top = -96
	_prompt_panel.offset_bottom = -46
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_prompt_panel.add_child(_prompt_label)

	# Box Dialogo in basso
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_dialogue_panel.offset_left = 120
	_dialogue_panel.offset_right = -120
	_dialogue_panel.offset_top = -170
	_dialogue_panel.offset_bottom = -28
	_dialogue_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2))
	_dialogue_panel.visible = false
	_root.add_child(_dialogue_panel)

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

	var next_btn := Button.new()
	next_btn.text = "AVANTI [E / INVIO]"
	next_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	next_btn.pressed.connect(advance_dialogue)
	d_vb.add_child(next_btn)

	# Layer Modale per Dossier / Movelist / Guida / Pausa / Karma
	_overlay_layer = Control.new()
	_overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.visible = false
	_root.add_child(_overlay_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -420
	panel.offset_right = 420
	panel.offset_top = -250
	panel.offset_bottom = 250
	panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 2))
	_overlay_layer.add_child(panel)

	var ov_vb := VBoxContainer.new()
	ov_vb.add_theme_constant_override("separation", 10)
	panel.add_child(ov_vb)

	var hdr := HBoxContainer.new()
	ov_vb.add_child(hdr)

	_overlay_title = Label.new()
	_overlay_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_title.add_theme_font_size_override("font_size", 20)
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
	var ch := GameDatabase.get_character(char_id)
	if ch.is_empty():
		return
	_active_label.text = "ATTIVO: %s  (%s)" % [ch["name"], ch["role"]]
	_active_label.add_theme_color_override("font_color", ch["accent_color"])
	_ability_label.text = "[F] %s  •  %s" % [ch["ability_name"], ch["ability_hint"]]
	for cid in _party_buttons.keys():
		var b: Button = _party_buttons[cid]
		var is_sel: bool = str(cid) == char_id
		b.add_theme_stylebox_override(
			"normal",
			UiThemeFactory.make_button_style(ch["accent_color"] if is_sel else Color(0.25, 0.4, 0.3, 0.45), Color(0.10, 0.22, 0.14, 0.92) if is_sel else Color(0.03, 0.06, 0.04, 0.72), 2 if is_sel else 1)
		)

func update_objectives(relays_on: int, relays_total: int, dossiers_on: int, dossiers_total: int) -> void:
	_objective_label.text = "RELAY: %d/%d   |   DOSSIER: %d/%d\n[V] Movelist  [H] Comandi  [Esc] Pausa" % [
		relays_on, relays_total, dossiers_on, dossiers_total
	]

func set_prompt(text: String) -> void:
	_prompt_panel.visible = not text.is_empty() and not is_blocking_input()
	_prompt_label.text = text

func show_toast(text: String, duration: float = 2.6) -> void:
	_toast_label.text = text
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
	_dialogue_speaker.text = line.get("speaker", "TERMINALE")
	var tone: String = line.get("tone", "normal")
	match tone:
		"dreamcore": _dialogue_speaker.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
		"alert": _dialogue_speaker.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
		_: _dialogue_speaker.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_dialogue_text.text = line.get("text", "")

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
		return # Obbliga la scelta Karma per chiudere il Prologo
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
	_overlay_title.text = "%s — %s [%s]" % [d["code"], d["title"], d["classification"]]
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = "Settore: %s\n\n%s" % [d["sector"], "\n\n".join(d["body"])]
	_overlay_body.add_child(lbl)
	_overlay_layer.visible = true

func show_movelist(active_char_id: String) -> void:
	_clear_overlay()
	_overlay_kind = "movelist"
	var ch := GameDatabase.get_character(active_char_id)
	_overlay_title.text = "MOVELIST & STILI — %s" % ch.get("name", "")
	var hdr := Label.new()
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr.text = "Stili: %s\nCombo base: %s" % [", ".join(ch.get("fighting_styles", [])), ch.get("combo_notation", "")]
	hdr.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	_overlay_body.add_child(hdr)
	for m in ch.get("movelist", []):
		var card := PanelContainer.new()
		_overlay_body.add_child(card)
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.text = "%s\n%s\n%s" % [m["title"], m["notation"], m["note"]]
		card.add_child(l)
	_overlay_layer.visible = true

func show_help() -> void:
	_clear_overlay()
	_overlay_kind = "help"
	_overlay_title.text = "COMANDI & OBIETTIVI"
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = "• WASD / Frecce: Movimento (anche stick sinistro gamepad)\n• Spazio: Salto\n• 1-4 / Q: Cambia Slaughter-boy (Tag-Switch)\n• F / Click sinistro: Abilità personaggio (Nastysean Scatto/Salto, SansQlv Sfondamento, Aledez Colpo Plasma, Manuelito Sigillo Occulto)\n• E: Interagisci (Dossier, Jukebox, Console, Porta)\n• J / L o Click destro trascinato: Ruota camera\n• V: Movelist del personaggio attivo\n• Esc: Pausa e Impostazioni grafiche"
	_overlay_body.add_child(l)
	_overlay_layer.visible = true

func show_pause() -> void:
	_clear_overlay()
	_overlay_kind = "pause"
	_paused = true
	pause_toggled.emit(true)
	_overlay_title.text = "PAUSA — IMPOSTAZIONI & MENU"

	for t in [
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
