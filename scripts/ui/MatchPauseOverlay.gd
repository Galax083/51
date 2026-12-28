class_name MatchPauseOverlay
extends CanvasLayer

## Dedicated fighting-game pause overlay (Street Fighter 6 parity) for TournamentMatch.
## - Runs with PROCESS_MODE_WHEN_PAUSED so fighters, timers, traps, and projectiles stay frozen.
## - Hidden (visible = false) during live combat for zero draw calls on active frames.
## - Uses flat StyleBoxFlat surfaces (UiThemeFactory) and a single dimmed scrim (no blur shaders).
## - Supports full keyboard & gamepad navigation (ui_up, ui_down, ui_left, ui_right, ui_accept, ui_cancel).
## - Runs an unscaled 3-2-1 wall-clock countdown before unpausing so Engine.time_scale stays intact.

signal resumed
signal restart_requested
signal exit_requested

const TAB_RESUME: int = 0
const TAB_MOVELIST: int = 1
const TAB_SETTINGS: int = 2
const TAB_RESTART: int = 3
const TAB_EXIT: int = 4

const COUNTDOWN_STEP_SEC: float = 0.45
const COUNTDOWN_STEPS: int = 3

const COL_SCRIM := Color(0.03, 0.05, 0.04, 0.72)
const COL_PANEL_BG := Color(0.062, 0.090, 0.078, 0.94)
const COL_RAIL_BG := Color(0.078, 0.110, 0.096, 0.92)
const COL_STRIP_BG := Color(0.035, 0.058, 0.048, 0.94)
const COL_ROW_BG := Color(0.088, 0.122, 0.106, 0.88)
const COL_BORDER := Color(0.235, 0.294, 0.208, 0.85)
const COL_NEON := Color("#39ff14")
const COL_CRIMSON := Color("#cc003c")
const COL_CRIMSON_TEXT := Color("#ffb3b6")
const COL_SUBTEXT := Color("#baccb0")

var _scrim: ColorRect
var _main_center: CenterContainer
var _main_panel: PanelContainer
var _context_lbl: Label
var _p1_status_lbl: Label
var _footer_hint_lbl: Label
var _footer_right_badge: PanelContainer
var _footer_right_lbl: Label

var _nav_buttons: Array[Button] = []
var _tab_panes: Array[Control] = []
var _active_tab: int = TAB_RESUME

# Resume tab refs
var _resume_summary_lbl: Label
var _resume_mode_lbl: Label
var _resume_action_btn: Button

# Movelist tab refs
var _movelist_title_lbl: Label
var _movelist_subtitle_lbl: Label
var _movelist_count_lbl: Label
var _movelist_scroll: ScrollContainer
var _movelist_rows_box: VBoxContainer
var _movelist_footer_lbl: Label

# Settings tab refs
var _settings_controls_lbl: Label
var _settings_checks: Dictionary = {}
var _settings_preset_chk: CheckButton
var _settings_syncing: bool = false

# Restart tab refs
var _restart_desc_lbl: Label
var _restart_cancel_btn: Button
var _restart_confirm_btn: Button

# Exit tab refs
var _exit_warn_lbl: Label
var _exit_cancel_btn: Button
var _exit_confirm_btn: Button

# Countdown refs
var _countdown_center: CenterContainer
var _countdown_num_lbl: Label
var _countdown_bar: UiThemeFactory.SegmentedBar
var _countdown_sub_lbl: Label
var _counting_down: bool = false
var _countdown_remaining: float = 0.0
var _countdown_last_digit: int = -1
var _last_tick_usec: int = 0

# Context state
var _opened_frame: int = -1
var _match_mode: String = "match"
var _is_training: bool = false
var _p2_is_local: bool = false
var _p1_fighter: FighterActor = null
var _p2_fighter: FighterActor = null
var _round_num: int = 1
var _best_of: int = 3
var _p1_rounds: int = 0
var _p2_rounds: int = 0
var _arena_name: String = "ARENA"


func _init() -> void:
	name = "MatchPauseOverlay"
	layer = 20
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false


func _ready() -> void:
	_build_ui()
	_refresh_input_prompts()
	if (
		has_node("/root/InputPromptManager")
		and not InputPromptManager.input_device_changed.is_connected(_on_input_device_changed)
	):
		InputPromptManager.input_device_changed.connect(_on_input_device_changed)
	visible = false


func _exit_tree() -> void:
	if (
		has_node("/root/InputPromptManager")
		and InputPromptManager.input_device_changed.is_connected(_on_input_device_changed)
	):
		InputPromptManager.input_device_changed.disconnect(_on_input_device_changed)


func is_overlay_open() -> bool:
	return visible


func is_counting_down() -> bool:
	return _counting_down


func open_overlay(initial_tab: int = TAB_RESUME, context: Dictionary = {}) -> void:
	_apply_context(context)
	_counting_down = false
	_countdown_remaining = 0.0
	_countdown_last_digit = -1
	_opened_frame = Engine.get_process_frames()

	_refresh_all_views()

	visible = true
	if _main_center:
		_main_center.visible = true
	if _countdown_center:
		_countdown_center.visible = false
	if _scrim:
		_scrim.color = COL_SCRIM

	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = true

	var target_tab: int = clampi(initial_tab, TAB_RESUME, TAB_EXIT)
	_select_tab(target_tab, true)


func close_immediate(unpause_tree: bool = true) -> void:
	_counting_down = false
	_countdown_remaining = 0.0
	_countdown_last_digit = -1
	visible = false
	if _main_center:
		_main_center.visible = false
	if _countdown_center:
		_countdown_center.visible = false
	if unpause_tree:
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false


func refresh_live_data(context: Dictionary = {}) -> void:
	if not context.is_empty():
		_apply_context(context)
	if visible:
		_refresh_all_views()


func start_resume_countdown() -> void:
	if not visible or _counting_down:
		return
	_counting_down = true
	_countdown_remaining = float(COUNTDOWN_STEPS) * COUNTDOWN_STEP_SEC
	_countdown_last_digit = COUNTDOWN_STEPS + 1
	_last_tick_usec = Time.get_ticks_usec()
	if _main_center:
		_main_center.visible = false
	if _countdown_center:
		_countdown_center.visible = true
	if _scrim:
		_scrim.color = Color(0.03, 0.05, 0.04, 0.42)
	_update_countdown_display()


func _process(_delta: float) -> void:
	if not visible or not _counting_down:
		return
	var now_usec: int = Time.get_ticks_usec()
	var unscaled_dt: float = clampf(float(now_usec - _last_tick_usec) / 1000000.0, 0.0, 0.1)
	_last_tick_usec = now_usec
	_countdown_remaining = maxf(0.0, _countdown_remaining - unscaled_dt)
	_update_countdown_display()
	if _countdown_remaining <= 0.0:
		_finish_resume_countdown()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if Engine.get_process_frames() == _opened_frame:
		return
	if event.is_echo():
		return

	if _counting_down:
		if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			_cancel_resume_countdown()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("pause"):
		start_resume_countdown()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("movelist"):
		if _active_tab == TAB_MOVELIST:
			start_resume_countdown()
		else:
			_select_tab(TAB_MOVELIST, true)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		if _is_focus_in_detail_pane():
			_focus_nav_button(_active_tab)
		else:
			start_resume_countdown()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_right"):
		if _is_focus_in_nav_rail():
			if _focus_active_detail_pane():
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_left"):
		if _is_focus_in_detail_pane():
			_focus_nav_button(_active_tab)
			get_viewport().set_input_as_handled()
		return

	if _active_tab == TAB_MOVELIST and _movelist_scroll != null:
		if _is_focus_in_detail_pane():
			if event.is_action_pressed("ui_down"):
				_movelist_scroll.scroll_vertical += 56
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("ui_up"):
				_movelist_scroll.scroll_vertical = maxi(0, _movelist_scroll.scroll_vertical - 56)
				get_viewport().set_input_as_handled()


func _apply_context(context: Dictionary) -> void:
	if context.has("match_mode"):
		_match_mode = str(context["match_mode"])
	if context.has("is_training"):
		_is_training = bool(context["is_training"])
	if context.has("p2_is_local"):
		_p2_is_local = bool(context["p2_is_local"])
	if context.has("p1_fighter"):
		_p1_fighter = context["p1_fighter"] as FighterActor
	if context.has("p2_fighter"):
		_p2_fighter = context["p2_fighter"] as FighterActor
	if context.has("round_num"):
		_round_num = int(context["round_num"])
	if context.has("best_of"):
		_best_of = int(context["best_of"])
	if context.has("p1_rounds"):
		_p1_rounds = int(context["p1_rounds"])
	if context.has("p2_rounds"):
		_p2_rounds = int(context["p2_rounds"])
	if context.has("arena_name"):
		_arena_name = str(context["arena_name"])


func _build_ui() -> void:
	var root := Control.new()
	root.name = "PauseOverlayRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiThemeFactory.apply_shared_theme(root)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	# Single dimmed backdrop (no blur shader — preserves 60 FPS / <250 draw call budget)
	_scrim = ColorRect.new()
	_scrim.name = "PauseDimScrim"
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = COL_SCRIM
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_scrim)

	# Main centered two-column pause panel
	_main_center = CenterContainer.new()
	_main_center.name = "PauseCenterContainer"
	_main_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_main_center)

	var outer_margin := MarginContainer.new()
	outer_margin.add_theme_constant_override("margin_left", 24)
	outer_margin.add_theme_constant_override("margin_right", 24)
	outer_margin.add_theme_constant_override("margin_top", 20)
	outer_margin.add_theme_constant_override("margin_bottom", 20)
	_main_center.add_child(outer_margin)

	_main_panel = PanelContainer.new()
	_main_panel.name = "PauseGlassPanel"
	_main_panel.custom_minimum_size = Vector2(920, 560)
	var main_sb := (
		UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT, COL_PANEL_BG, 1).duplicate()
		as StyleBoxFlat
	)
	main_sb.border_color = COL_BORDER
	main_sb.corner_radius_top_left = 6
	main_sb.corner_radius_top_right = 6
	main_sb.corner_radius_bottom_left = 6
	main_sb.corner_radius_bottom_right = 6
	main_sb.content_margin_left = 0
	main_sb.content_margin_right = 0
	main_sb.content_margin_top = 0
	main_sb.content_margin_bottom = 0
	_main_panel.add_theme_stylebox_override("panel", main_sb)
	outer_margin.add_child(_main_panel)

	var frame_vbox := VBoxContainer.new()
	frame_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame_vbox.add_theme_constant_override("separation", 0)
	_main_panel.add_child(frame_vbox)

	# --- TOP CONTEXT STRIP ---
	var top_strip := PanelContainer.new()
	top_strip.add_theme_stylebox_override("panel", _make_flat_box(COL_STRIP_BG, COL_BORDER, 0, 0, 0, 1, 18, 10))
	frame_vbox.add_child(top_strip)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 10)
	top_strip.add_child(top_hbox)

	var status_dot := ColorRect.new()
	status_dot.custom_minimum_size = Vector2(8, 8)
	status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_dot.color = COL_NEON
	top_hbox.add_child(status_dot)

	_context_lbl = Label.new()
	_context_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_context_lbl.text = "TORNEO SHADOW SLUG · ROUND 1 · BO3"
	_context_lbl.add_theme_font_size_override("font_size", 12)
	_context_lbl.add_theme_color_override("font_color", COL_SUBTEXT)
	top_hbox.add_child(_context_lbl)

	var cd_badge := PanelContainer.new()
	cd_badge.add_theme_stylebox_override("panel", _make_flat_box(COL_RAIL_BG, COL_BORDER, 1, 1, 1, 1, 10, 4))
	top_hbox.add_child(cd_badge)

	var cd_badge_lbl := Label.new()
	cd_badge_lbl.text = "3-2-1 CONTO ALLA ROVESCIA AL RIPRISTINO"
	cd_badge_lbl.add_theme_font_size_override("font_size", 11)
	cd_badge_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	cd_badge.add_child(cd_badge_lbl)

	# --- MAIN TWO-COLUMN BODY ---
	var body_hbox := HBoxContainer.new()
	body_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hbox.add_theme_constant_override("separation", 0)
	frame_vbox.add_child(body_hbox)

	# Left Column: Navigation Rail
	var rail_panel := PanelContainer.new()
	rail_panel.custom_minimum_size = Vector2(290, 0)
	rail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_panel.add_theme_stylebox_override("panel", _make_flat_box(COL_RAIL_BG, COL_BORDER, 0, 1, 0, 0, 16, 16))
	body_hbox.add_child(rail_panel)

	var rail_vbox := VBoxContainer.new()
	rail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_vbox.add_theme_constant_override("separation", 10)
	rail_panel.add_child(rail_vbox)

	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 2)
	rail_vbox.add_child(header_box)

	var eyebrow := Label.new()
	eyebrow.text = "THE SLAUGHTER~OUT!?"
	eyebrow.add_theme_font_size_override("font_size", 11)
	eyebrow.add_theme_color_override("font_color", COL_SUBTEXT)
	header_box.add_child(eyebrow)

	var title_lbl := Label.new()
	title_lbl.text = "PAUSA MATCH"
	title_lbl.add_theme_font_size_override("font_size", 28)
	title_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	header_box.add_child(title_lbl)

	var header_sep := HSeparator.new()
	header_sep.modulate = Color(1.0, 1.0, 1.0, 0.22)
	rail_vbox.add_child(header_sep)

	var nav_box := VBoxContainer.new()
	nav_box.name = "PauseNavRail"
	nav_box.add_theme_constant_override("separation", 8)
	rail_vbox.add_child(nav_box)

	var nav_defs: Array[Dictionary] = [
		{"id": TAB_RESUME, "label": "RIPRENDI", "danger": false},
		{"id": TAB_MOVELIST, "label": "LISTA MOSSE", "danger": false},
		{"id": TAB_SETTINGS, "label": "IMPOSTAZIONI", "danger": false},
		{"id": TAB_RESTART, "label": "RICOMINCIA", "danger": false},
		{"id": TAB_EXIT, "label": "ESCI DAL MATCH", "danger": true},
	]
	_nav_buttons.clear()
	for def in nav_defs:
		var tab_id: int = int(def["id"])
		var btn := Button.new()
		btn.name = "PauseNavBtn_%d" % tab_id
		btn.text = str(def["label"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 44)
		btn.focus_mode = Control.FOCUS_ALL
		btn.add_theme_font_size_override("font_size", 16)
		btn.focus_entered.connect(func(): _select_tab(tab_id, false))
		btn.pressed.connect(func(): _on_nav_button_pressed(tab_id))
		nav_box.add_child(btn)
		_nav_buttons.append(btn)

	# Wire wrap-around vertical focus neighbors on nav rail
	for i in range(_nav_buttons.size()):
		var prev_idx: int = (i - 1 + _nav_buttons.size()) % _nav_buttons.size()
		var next_idx: int = (i + 1) % _nav_buttons.size()
		_nav_buttons[i].focus_neighbor_top = _nav_buttons[i].get_path_to(_nav_buttons[prev_idx])
		_nav_buttons[i].focus_neighbor_bottom = _nav_buttons[i].get_path_to(_nav_buttons[next_idx])

	var rail_spacer := Control.new()
	rail_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_vbox.add_child(rail_spacer)

	var status_sep := HSeparator.new()
	status_sep.modulate = Color(1.0, 1.0, 1.0, 0.18)
	rail_vbox.add_child(status_sep)

	var status_row := HBoxContainer.new()
	rail_vbox.add_child(status_row)

	_p1_status_lbl = Label.new()
	_p1_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p1_status_lbl.text = "P1: NASTYSEAN"
	_p1_status_lbl.add_theme_font_size_override("font_size", 11)
	_p1_status_lbl.add_theme_color_override("font_color", COL_SUBTEXT)
	status_row.add_child(_p1_status_lbl)

	var active_tag := Label.new()
	active_tag.text = "ACTIVE"
	active_tag.add_theme_font_size_override("font_size", 11)
	active_tag.add_theme_color_override("font_color", COL_NEON)
	status_row.add_child(active_tag)

	# Right Column: Active Detail Pane
	var detail_margin := MarginContainer.new()
	detail_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_margin.add_theme_constant_override("margin_left", 22)
	detail_margin.add_theme_constant_override("margin_right", 22)
	detail_margin.add_theme_constant_override("margin_top", 18)
	detail_margin.add_theme_constant_override("margin_bottom", 18)
	body_hbox.add_child(detail_margin)

	_tab_panes = [
		_build_resume_pane(),
		_build_movelist_pane(),
		_build_settings_pane(),
		_build_restart_pane(),
		_build_exit_pane(),
	]
	for pane in _tab_panes:
		pane.visible = false
		detail_margin.add_child(pane)

	_wire_cross_pane_focus()

	# --- BOTTOM FOOTER STRIP ---
	var footer_strip := PanelContainer.new()
	footer_strip.add_theme_stylebox_override("panel", _make_flat_box(COL_STRIP_BG, COL_BORDER, 0, 0, 1, 0, 18, 9))
	frame_vbox.add_child(footer_strip)

	var footer_hbox := HBoxContainer.new()
	footer_hbox.add_theme_constant_override("separation", 12)
	footer_strip.add_child(footer_hbox)

	_footer_hint_lbl = Label.new()
	_footer_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_hint_lbl.text = ""
	_footer_hint_lbl.add_theme_font_size_override("font_size", 11)
	_footer_hint_lbl.add_theme_color_override("font_color", COL_SUBTEXT)
	footer_hbox.add_child(_footer_hint_lbl)

	_footer_right_badge = PanelContainer.new()
	_footer_right_badge.add_theme_stylebox_override("panel", _make_flat_box(COL_RAIL_BG, COL_BORDER, 1, 1, 1, 1, 10, 4))
	footer_hbox.add_child(_footer_right_badge)

	var badge_hbox := HBoxContainer.new()
	badge_hbox.add_theme_constant_override("separation", 6)
	_footer_right_badge.add_child(badge_hbox)

	var badge_dot := ColorRect.new()
	badge_dot.custom_minimum_size = Vector2(6, 6)
	badge_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_dot.color = COL_NEON
	badge_hbox.add_child(badge_dot)

	_footer_right_lbl = Label.new()
	_footer_right_lbl.text = "2P LOCALE: TIENI PREMUTO PAUSA (0.6S)"
	_footer_right_lbl.add_theme_font_size_override("font_size", 11)
	_footer_right_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	badge_hbox.add_child(_footer_right_lbl)

	# --- UNSCALED 3-2-1 RESUME COUNTDOWN ---
	_countdown_center = CenterContainer.new()
	_countdown_center.name = "ResumeCountdownCenter"
	_countdown_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_countdown_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_center.visible = false
	root.add_child(_countdown_center)

	var cd_card := PanelContainer.new()
	cd_card.custom_minimum_size = Vector2(280, 180)
	var cd_sb := UiThemeFactory.make_dark_glass_panel_style(COL_NEON, COL_PANEL_BG, 2).duplicate() as StyleBoxFlat
	cd_sb.border_color = COL_NEON
	cd_sb.content_margin_left = 24
	cd_sb.content_margin_right = 24
	cd_sb.content_margin_top = 18
	cd_sb.content_margin_bottom = 18
	cd_card.add_theme_stylebox_override("panel", cd_sb)
	_countdown_center.add_child(cd_card)

	var cd_vbox := VBoxContainer.new()
	cd_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cd_vbox.add_theme_constant_override("separation", 8)
	cd_card.add_child(cd_vbox)

	var cd_title := Label.new()
	cd_title.text = "RIPRESA DEL MATCH"
	cd_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_title.add_theme_font_size_override("font_size", 12)
	cd_title.add_theme_color_override("font_color", COL_SUBTEXT)
	cd_vbox.add_child(cd_title)

	_countdown_num_lbl = Label.new()
	_countdown_num_lbl.text = "3"
	_countdown_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.style_outlined_label(_countdown_num_lbl, 64, COL_NEON, 6)
	cd_vbox.add_child(_countdown_num_lbl)

	_countdown_bar = UiThemeFactory.SegmentedBar.new(3, COL_NEON, Vector2(210, 10))
	_countdown_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cd_vbox.add_child(_countdown_bar)

	_countdown_sub_lbl = Label.new()
	_countdown_sub_lbl.text = ""
	_countdown_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_sub_lbl.add_theme_font_size_override("font_size", 10)
	_countdown_sub_lbl.add_theme_color_override("font_color", COL_SUBTEXT)
	cd_vbox.add_child(_countdown_sub_lbl)


func _build_resume_pane() -> Control:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 14)

	var hdr := _make_pane_header(
		"RIPRENDI MATCH", "Il combattimento è sospeso. Riprendi con conto alla rovescia 3-2-1."
	)
	vb.add_child(hdr)

	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", _make_flat_box(COL_ROW_BG, COL_BORDER, 1, 1, 1, 1, 16, 14))
	vb.add_child(info_card)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 6)
	info_card.add_child(ivb)

	_resume_mode_lbl = Label.new()
	_resume_mode_lbl.text = "MODALITÀ: SCONTRO 1V1"
	_resume_mode_lbl.add_theme_font_size_override("font_size", 12)
	_resume_mode_lbl.add_theme_color_override("font_color", COL_NEON)
	ivb.add_child(_resume_mode_lbl)

	_resume_summary_lbl = Label.new()
	_resume_summary_lbl.text = "NASTYSEAN vs SONNY SAWJER"
	_resume_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_resume_summary_lbl.add_theme_font_size_override("font_size", 15)
	_resume_summary_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	ivb.add_child(_resume_summary_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	_resume_action_btn = Button.new()
	_resume_action_btn.text = "▶  RIPRENDI IL MATCH (3-2-1)"
	_resume_action_btn.custom_minimum_size = Vector2(0, 46)
	_resume_action_btn.focus_mode = Control.FOCUS_ALL
	_resume_action_btn.pressed.connect(start_resume_countdown)
	vb.add_child(_resume_action_btn)

	return vb


func _build_movelist_pane() -> Control:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vb.add_child(top_row)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	top_row.add_child(title_col)

	_movelist_title_lbl = Label.new()
	_movelist_title_lbl.text = "LISTA MOSSE"
	_movelist_title_lbl.add_theme_font_size_override("font_size", 22)
	_movelist_title_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	title_col.add_child(_movelist_title_lbl)

	_movelist_subtitle_lbl = Label.new()
	_movelist_subtitle_lbl.text = "Comandi speciali, combo base e proprietà di guardia"
	_movelist_subtitle_lbl.add_theme_font_size_override("font_size", 12)
	_movelist_subtitle_lbl.add_theme_color_override("font_color", COL_SUBTEXT)
	title_col.add_child(_movelist_subtitle_lbl)

	var count_badge := PanelContainer.new()
	count_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_badge.add_theme_stylebox_override("panel", _make_flat_box(COL_RAIL_BG, COL_BORDER, 1, 1, 1, 1, 10, 4))
	top_row.add_child(count_badge)

	_movelist_count_lbl = Label.new()
	_movelist_count_lbl.text = "0 TECNICHE"
	_movelist_count_lbl.add_theme_font_size_override("font_size", 11)
	_movelist_count_lbl.add_theme_color_override("font_color", COL_NEON)
	count_badge.add_child(_movelist_count_lbl)

	var sep := HSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.22)
	vb.add_child(sep)

	_movelist_scroll = ScrollContainer.new()
	_movelist_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_movelist_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_movelist_scroll.focus_mode = Control.FOCUS_ALL
	vb.add_child(_movelist_scroll)

	_movelist_rows_box = VBoxContainer.new()
	_movelist_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_rows_box.add_theme_constant_override("separation", 8)
	_movelist_scroll.add_child(_movelist_rows_box)

	_movelist_footer_lbl = Label.new()
	_movelist_footer_lbl.text = ""
	_movelist_footer_lbl.add_theme_font_size_override("font_size", 11)
	_movelist_footer_lbl.add_theme_color_override("font_color", COL_SUBTEXT)
	vb.add_child(_movelist_footer_lbl)

	return vb


func _build_settings_pane() -> Control:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)

	vb.add_child(
		_make_pane_header(
			"COMANDI & IMPOSTAZIONI", "Modifica grafica e preset di controllo in tempo reale senza perdere il round."
		)
	)

	var ctrl_card := PanelContainer.new()
	ctrl_card.add_theme_stylebox_override("panel", _make_flat_box(COL_ROW_BG, COL_BORDER, 1, 1, 1, 1, 12, 8))
	vb.add_child(ctrl_card)

	_settings_controls_lbl = Label.new()
	_settings_controls_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_controls_lbl.add_theme_font_size_override("font_size", 12)
	_settings_controls_lbl.add_theme_color_override("font_color", COL_SUBTEXT)
	ctrl_card.add_child(_settings_controls_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 7)
	scroll.add_child(list_box)

	var toggle_defs: Array[Dictionary] = [
		{"key": "auto_camera", "label": "Auto-Cam Fluida (Consigliata)"},
		{"key": "bloom_enabled", "label": "HDR Glow / Bloom"},
		{"key": "ssao_enabled", "label": "SSAO"},
		{"key": "volumetric_fog_enabled", "label": "Nebbia Volumetrica"},
		{"key": "outline_enabled", "label": "Contorni 3D Stilizzati"},
		{"key": "gore_enabled", "label": "Gore / Fatality Splatter"},
	]
	_settings_checks.clear()
	for t in toggle_defs:
		var setting_key: String = str(t["key"])
		var chk := CheckButton.new()
		chk.name = "SettingToggle_%s" % setting_key
		chk.text = str(t["label"])
		chk.focus_mode = Control.FOCUS_ALL
		chk.custom_minimum_size = Vector2(0, 38)
		chk.toggled.connect(
			func(v: bool):
				if _settings_syncing:
					return
				GameState.set_setting(setting_key, v)
		)
		list_box.add_child(chk)
		_settings_checks[setting_key] = chk

	_settings_preset_chk = CheckButton.new()
	_settings_preset_chk.name = "SettingToggle_input_preset"
	_settings_preset_chk.text = "Preset Comandi: Solo Tastiera (WASD + J/K/L/U/I)"
	_settings_preset_chk.focus_mode = Control.FOCUS_ALL
	_settings_preset_chk.custom_minimum_size = Vector2(0, 38)
	_settings_preset_chk.toggled.connect(
		func(v: bool):
			if _settings_syncing:
				return
			GameState.set_setting("input_preset", "keyboard_only" if v else "pc_primary")
			_refresh_settings_controls_text()
			_refresh_movelist_rows()
	)
	list_box.add_child(_settings_preset_chk)

	return vb


func _build_restart_pane() -> Control:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 14)

	vb.add_child(_make_pane_header("RICOMINCIA", "Ripristina lo stato dello scontro in base alla modalità attiva."))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_flat_box(COL_ROW_BG, COL_BORDER, 1, 1, 1, 1, 16, 14))
	vb.add_child(card)

	_restart_desc_lbl = Label.new()
	_restart_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_restart_desc_lbl.add_theme_font_size_override("font_size", 14)
	_restart_desc_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	card.add_child(_restart_desc_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	_restart_cancel_btn = Button.new()
	_restart_cancel_btn.text = "ANNULLA"
	_restart_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart_cancel_btn.custom_minimum_size = Vector2(0, 44)
	_restart_cancel_btn.focus_mode = Control.FOCUS_ALL
	_restart_cancel_btn.pressed.connect(func(): _focus_nav_button(TAB_RESTART))
	btn_row.add_child(_restart_cancel_btn)

	_restart_confirm_btn = Button.new()
	_restart_confirm_btn.text = "↺  CONFERMA RIAVVIO"
	_restart_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart_confirm_btn.custom_minimum_size = Vector2(0, 44)
	_restart_confirm_btn.focus_mode = Control.FOCUS_ALL
	_restart_confirm_btn.pressed.connect(_on_restart_confirmed)
	btn_row.add_child(_restart_confirm_btn)

	return vb


func _build_exit_pane() -> Control:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 14)

	var hdr := _make_pane_header(
		"CONFERMA USCITA DAL MATCH", "Azione irreversibile: conferma prima di lasciare l'arena."
	)
	vb.add_child(hdr)

	var warn_card := PanelContainer.new()
	warn_card.add_theme_stylebox_override(
		"panel", _make_flat_box(Color(0.16, 0.04, 0.07, 0.82), COL_CRIMSON, 2, 1, 1, 1, 16, 14)
	)
	vb.add_child(warn_card)

	_exit_warn_lbl = Label.new()
	_exit_warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_exit_warn_lbl.add_theme_font_size_override("font_size", 14)
	_exit_warn_lbl.add_theme_color_override("font_color", COL_CRIMSON_TEXT)
	warn_card.add_child(_exit_warn_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	_exit_cancel_btn = Button.new()
	_exit_cancel_btn.name = "ExitCancelButton"
	_exit_cancel_btn.text = "ANNULLA"
	_exit_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exit_cancel_btn.custom_minimum_size = Vector2(0, 44)
	_exit_cancel_btn.focus_mode = Control.FOCUS_ALL
	_exit_cancel_btn.pressed.connect(func(): _focus_nav_button(TAB_EXIT))
	btn_row.add_child(_exit_cancel_btn)

	_exit_confirm_btn = Button.new()
	_exit_confirm_btn.name = "ExitConfirmButton"
	_exit_confirm_btn.text = "CONFERMA USCITA"
	_exit_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exit_confirm_btn.custom_minimum_size = Vector2(0, 44)
	_exit_confirm_btn.focus_mode = Control.FOCUS_ALL
	_apply_danger_button_style(_exit_confirm_btn)
	_exit_confirm_btn.pressed.connect(_on_exit_confirmed)
	btn_row.add_child(_exit_confirm_btn)

	return vb


func _wire_cross_pane_focus() -> void:
	if _nav_buttons.size() <= TAB_EXIT:
		return
	if _resume_action_btn != null:
		_nav_buttons[TAB_RESUME].focus_neighbor_right = _nav_buttons[TAB_RESUME].get_path_to(_resume_action_btn)
		_resume_action_btn.focus_neighbor_left = _resume_action_btn.get_path_to(_nav_buttons[TAB_RESUME])
	if _movelist_scroll != null:
		_nav_buttons[TAB_MOVELIST].focus_neighbor_right = _nav_buttons[TAB_MOVELIST].get_path_to(_movelist_scroll)
		_movelist_scroll.focus_neighbor_left = _movelist_scroll.get_path_to(_nav_buttons[TAB_MOVELIST])
	var first_chk: CheckButton = _settings_checks.get("auto_camera", null) as CheckButton
	if first_chk != null:
		_nav_buttons[TAB_SETTINGS].focus_neighbor_right = _nav_buttons[TAB_SETTINGS].get_path_to(first_chk)
	for chk_var in _settings_checks.values():
		var chk: CheckButton = chk_var as CheckButton
		if chk != null:
			chk.focus_neighbor_left = chk.get_path_to(_nav_buttons[TAB_SETTINGS])
	if _settings_preset_chk != null:
		_settings_preset_chk.focus_neighbor_left = _settings_preset_chk.get_path_to(_nav_buttons[TAB_SETTINGS])
	if _restart_cancel_btn != null and _restart_confirm_btn != null:
		_nav_buttons[TAB_RESTART].focus_neighbor_right = _nav_buttons[TAB_RESTART].get_path_to(_restart_cancel_btn)
		_restart_cancel_btn.focus_neighbor_left = _restart_cancel_btn.get_path_to(_nav_buttons[TAB_RESTART])
		_restart_cancel_btn.focus_neighbor_right = _restart_cancel_btn.get_path_to(_restart_confirm_btn)
		_restart_confirm_btn.focus_neighbor_left = _restart_confirm_btn.get_path_to(_restart_cancel_btn)
	if _exit_cancel_btn != null and _exit_confirm_btn != null:
		_nav_buttons[TAB_EXIT].focus_neighbor_right = _nav_buttons[TAB_EXIT].get_path_to(_exit_cancel_btn)
		_exit_cancel_btn.focus_neighbor_left = _exit_cancel_btn.get_path_to(_nav_buttons[TAB_EXIT])
		_exit_cancel_btn.focus_neighbor_right = _exit_cancel_btn.get_path_to(_exit_confirm_btn)
		_exit_confirm_btn.focus_neighbor_left = _exit_confirm_btn.get_path_to(_exit_cancel_btn)


func _make_pane_header(title_text: String, subtitle_text: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)

	var t := Label.new()
	t.text = title_text
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	box.add_child(t)

	var sub := Label.new()
	sub.text = subtitle_text
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", COL_SUBTEXT)
	box.add_child(sub)

	var sep := HSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.22)
	box.add_child(sep)

	return box


func _select_tab(tab_id: int, grab_nav_focus: bool) -> void:
	_active_tab = clampi(tab_id, TAB_RESUME, TAB_EXIT)
	for i in range(_tab_panes.size()):
		_tab_panes[i].visible = (i == _active_tab)
	_update_nav_button_styles()
	if grab_nav_focus:
		_focus_nav_button(_active_tab)


func _on_nav_button_pressed(tab_id: int) -> void:
	_select_tab(tab_id, false)
	match tab_id:
		TAB_RESUME:
			start_resume_countdown()
		TAB_MOVELIST:
			if _movelist_scroll:
				_movelist_scroll.grab_focus()
		TAB_SETTINGS:
			_focus_active_detail_pane()
		TAB_RESTART:
			if _is_training:
				_on_restart_confirmed()
			else:
				_focus_active_detail_pane()
		TAB_EXIT:
			_focus_active_detail_pane()


func _focus_nav_button(tab_id: int) -> void:
	var idx: int = clampi(tab_id, 0, _nav_buttons.size() - 1)
	if idx >= 0 and idx < _nav_buttons.size() and is_instance_valid(_nav_buttons[idx]):
		_nav_buttons[idx].grab_focus()


func _focus_active_detail_pane() -> bool:
	match _active_tab:
		TAB_RESUME:
			if _resume_action_btn:
				_resume_action_btn.grab_focus()
				return true
		TAB_MOVELIST:
			if _movelist_scroll:
				_movelist_scroll.grab_focus()
				return true
		TAB_SETTINGS:
			var first_chk: CheckButton = _settings_checks.get("auto_camera", null) as CheckButton
			if first_chk != null:
				first_chk.grab_focus()
				return true
		TAB_RESTART:
			if _match_mode == "tournament_bracket":
				if _restart_cancel_btn:
					_restart_cancel_btn.grab_focus()
					return true
			elif _restart_confirm_btn:
				_restart_confirm_btn.grab_focus()
				return true
		TAB_EXIT:
			if _exit_cancel_btn:
				_exit_cancel_btn.grab_focus()
				return true
	return false


func _is_focus_in_nav_rail() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var focus_owner: Control = vp.gui_get_focus_owner()
	return focus_owner != null and _nav_buttons.has(focus_owner)


func _is_focus_in_detail_pane() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var focus_owner: Control = vp.gui_get_focus_owner()
	if focus_owner == null or _nav_buttons.has(focus_owner):
		return false
	for pane in _tab_panes:
		if focus_owner == pane or pane.is_ancestor_of(focus_owner):
			return true
	return false


func _update_nav_button_styles() -> void:
	for i in range(_nav_buttons.size()):
		var btn: Button = _nav_buttons[i]
		var is_active: bool = i == _active_tab
		var is_exit: bool = i == TAB_EXIT
		if is_exit:
			if is_active:
				var sb_act := _make_flat_box(Color(0.80, 0.0, 0.24, 0.24), COL_CRIMSON, 4, 1, 1, 1, 14, 8)
				btn.add_theme_stylebox_override("normal", sb_act)
				btn.add_theme_stylebox_override("hover", sb_act)
				btn.add_theme_stylebox_override("focus", sb_act)
				btn.add_theme_color_override("font_color", Color("#ffdcdc"))
				btn.add_theme_color_override("font_hover_color", Color("#ffdcdc"))
				btn.add_theme_color_override("font_focus_color", Color("#ffdcdc"))
			else:
				var sb_idle := _make_flat_box(
					Color(0.06, 0.08, 0.07, 0.65), Color(0.80, 0.0, 0.24, 0.72), 1, 1, 1, 1, 14, 8
				)
				var sb_hov := _make_flat_box(Color(0.80, 0.0, 0.24, 0.18), COL_CRIMSON, 2, 1, 1, 1, 14, 8)
				btn.add_theme_stylebox_override("normal", sb_idle)
				btn.add_theme_stylebox_override("hover", sb_hov)
				btn.add_theme_stylebox_override("focus", sb_hov)
				btn.add_theme_color_override("font_color", COL_CRIMSON_TEXT)
				btn.add_theme_color_override("font_hover_color", Color("#ffdcdc"))
				btn.add_theme_color_override("font_focus_color", Color("#ffdcdc"))
		else:
			if is_active:
				var sb_act := _make_flat_box(Color(0.22, 1.0, 0.08, 0.16), COL_NEON, 4, 1, 1, 1, 14, 8)
				btn.add_theme_stylebox_override("normal", sb_act)
				btn.add_theme_stylebox_override("hover", sb_act)
				btn.add_theme_stylebox_override("focus", sb_act)
				btn.add_theme_color_override("font_color", COL_NEON)
				btn.add_theme_color_override("font_hover_color", COL_NEON)
				btn.add_theme_color_override("font_focus_color", COL_NEON)
			else:
				var sb_idle := _make_flat_box(Color(0.06, 0.08, 0.07, 0.65), COL_BORDER, 1, 1, 1, 1, 14, 8)
				var sb_hov := _make_flat_box(Color(0.22, 1.0, 0.08, 0.10), UiThemeFactory.COL_ACCENT, 2, 1, 1, 1, 14, 8)
				btn.add_theme_stylebox_override("normal", sb_idle)
				btn.add_theme_stylebox_override("hover", sb_hov)
				btn.add_theme_stylebox_override("focus", sb_hov)
				btn.add_theme_color_override("font_color", COL_SUBTEXT)
				btn.add_theme_color_override("font_hover_color", UiThemeFactory.COL_TEXT)
				btn.add_theme_color_override("font_focus_color", UiThemeFactory.COL_TEXT)


func _apply_danger_button_style(btn: Button) -> void:
	var sb_n := _make_flat_box(Color(0.60, 0.0, 0.18, 0.78), COL_CRIMSON, 1, 1, 1, 1, 14, 8)
	var sb_h := _make_flat_box(COL_CRIMSON, Color("#ff6b8a"), 2, 2, 2, 2, 14, 8)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("focus", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	btn.add_theme_color_override("font_hover_color", UiThemeFactory.COL_TEXT)
	btn.add_theme_color_override("font_focus_color", UiThemeFactory.COL_TEXT)


func _refresh_all_views() -> void:
	var p1_name: String = _get_fighter_display_name(_p1_fighter, "P1")
	var p2_name: String = _get_fighter_display_name(_p2_fighter, "CPU")

	if _p1_status_lbl:
		_p1_status_lbl.text = "P1: %s" % p1_name

	if _context_lbl:
		if _is_training:
			_context_lbl.text = "STANZA ALLENAMENTO · %s · FREE PRACTICE" % _arena_name.to_upper()
		elif _match_mode == "tournament_bracket":
			_context_lbl.text = "TORNEO SHADOW SLUG · ROUND %d · BO%d" % [_round_num, _best_of]
		elif _p2_is_local:
			_context_lbl.text = "1V1 LOCALE · ROUND %d · BO%d" % [_round_num, _best_of]
		else:
			_context_lbl.text = "SCONTRO 1V1 · ROUND %d · BO%d" % [_round_num, _best_of]

	if _footer_right_lbl:
		if _p2_is_local:
			_footer_right_lbl.text = "2P LOCALE: TIENI PREMUTO PAUSA (0.6S)"
		else:
			_footer_right_lbl.text = "INPUT: %s" % InputPromptManager.get_device_label()

	if _resume_mode_lbl:
		if _is_training:
			_resume_mode_lbl.text = "MODALITÀ: STANZA DELL'ALLENAMENTO"
		elif _match_mode == "tournament_bracket":
			_resume_mode_lbl.text = "MODALITÀ: TORNEO SHADOW SLUG (BO%d)" % _best_of
		elif _p2_is_local:
			_resume_mode_lbl.text = "MODALITÀ: 1V1 LOCALE (2P · HOLD-TO-PAUSE ATTIVO)"
		else:
			_resume_mode_lbl.text = "MODALITÀ: SCONTRO 1V1 (BO%d)" % _best_of

	if _resume_summary_lbl:
		if _is_training:
			_resume_summary_lbl.text = "%s vs %s (Dummy)\nArena: %s" % [p1_name, p2_name, _arena_name]
		else:
			_resume_summary_lbl.text = (
				"%s (%d)  vs  %s (%d)\nRound %d · Arena: %s"
				% [p1_name, _p1_rounds, p2_name, _p2_rounds, _round_num, _arena_name]
			)

	_refresh_input_prompts()
	_refresh_movelist_rows()
	_sync_settings_toggles()
	_refresh_settings_controls_text()
	_refresh_restart_and_exit_copy()


func _refresh_input_prompts() -> void:
	if _footer_hint_lbl != null:
		if has_node("/root/InputPromptManager"):
			_footer_hint_lbl.text = InputPromptManager.format_tokens(
				"{UI_NAV} Naviga · {UI_CONFIRM} Conferma · {PAUSE} Riprendi"
			)
		else:
			_footer_hint_lbl.text = "[Su/Giù] Naviga · [Invio] Conferma · [Esc] Riprendi"
	if _countdown_sub_lbl != null:
		if has_node("/root/InputPromptManager"):
			var pause_g: String = InputPromptManager.format_tokens("{PAUSE}")
			var cancel_g: String = InputPromptManager.format_tokens("{UI_CANCEL}")
			if pause_g == cancel_g:
				_countdown_sub_lbl.text = "PREPARA I COMANDI · %s PER ANNULLARE" % pause_g
			else:
				_countdown_sub_lbl.text = "PREPARA I COMANDI · %s / %s PER ANNULLARE" % [pause_g, cancel_g]
		else:
			_countdown_sub_lbl.text = "PREPARA I COMANDI · [Esc] PER ANNULLARE"
	if _footer_right_lbl != null and not _p2_is_local and has_node("/root/InputPromptManager"):
		_footer_right_lbl.text = "INPUT: %s" % InputPromptManager.get_device_label()


func _on_input_device_changed(_device_type: String) -> void:
	_refresh_input_prompts()
	if visible:
		_refresh_movelist_rows()
		_refresh_settings_controls_text()


func _refresh_movelist_rows() -> void:
	if _movelist_rows_box == null:
		return
	for child in _movelist_rows_box.get_children():
		child.queue_free()

	var p1_name: String = _get_fighter_display_name(_p1_fighter, "FIGHTER")
	if _movelist_title_lbl:
		_movelist_title_lbl.text = "LISTA MOSSE: %s" % p1_name

	if _p1_fighter == null or not is_instance_valid(_p1_fighter):
		if _movelist_count_lbl:
			_movelist_count_lbl.text = "0 TECNICHE"
		return

	var ms: Dictionary = _p1_fighter.moveset
	var fd: FighterData = _p1_fighter.fighter_data
	if _movelist_subtitle_lbl:
		var archetype: String = str(ms.get("archetype", "Comandi speciali, combo base e proprietà di guardia"))
		_movelist_subtitle_lbl.text = "%s · %s" % [archetype, InputPromptManager.get_device_label()]

	var row_count: int = 0
	if fd != null and not fd.moves.is_empty():
		for mv in fd.moves:
			if mv == null:
				continue
			row_count += 1
			var input_txt: String = InputPromptManager.format_tokens(mv.input_notation)
			var dmg_txt: String = "DMG %d" % int(roundf(mv.damage))
			var frame_txt: String = "%d/%d/%df" % [mv.startup_frames, mv.active_frames, mv.recovery_frames]
			var badges: Array[Dictionary] = [
				{"text": dmg_txt, "style": "danger" if mv.damage >= 180.0 else "neutral"},
				{"text": frame_txt, "style": "muted"},
			]
			if mv.breaks_guard:
				badges.append({"text": "IMPARABILE", "style": "danger"})
			elif mv.hits_low:
				badges.append({"text": "BASSO", "style": "muted"})
			elif mv.super_armor:
				badges.append({"text": "ARMOR", "style": "accent"})
			if mv.launch_velocity > 0.0:
				badges.append({"text": "LAUNCH", "style": "accent"})
			if mv.sp_cost > 0.0:
				badges.append({"text": "%d SP" % int(mv.sp_cost), "style": "accent"})
			elif mv.jp_cost > 0.0:
				badges.append({"text": "%d JP" % int(mv.jp_cost), "style": "danger"})
			_movelist_rows_box.add_child(_make_move_row("%02d. %s" % [mv.slot_index, mv.move_name], input_txt, badges))
	else:
		var btns: Dictionary = ms.get("buttons", {})
		var fallback_rows: Array[Dictionary] = [
			{"name": str(btns.get("1", {}).get("name", "Attacco Leggero")), "input": "{LIGHT}"},
			{"name": str(btns.get("2", {}).get("name", "Attacco Pesante")), "input": "{HEAVY}"},
			{"name": "Sostituzione L1", "input": "{SUBSTITUTION}"},
			{"name": str(btns.get("4", {}).get("name", "Tecnica Speciale")), "input": "{SPECIAL}"},
		]
		for fr in fallback_rows:
			row_count += 1
			_movelist_rows_box.add_child(
				_make_move_row(str(fr["name"]), InputPromptManager.format_tokens(str(fr["input"])), [])
			)

	if _movelist_count_lbl:
		_movelist_count_lbl.text = "%d TECNICHE" % row_count
	if _movelist_footer_lbl:
		_movelist_footer_lbl.text = InputPromptManager.format_tokens(
			"PRESA {GRAB}  ·  PARATA {BLOCK}  ·  DASH {DASH}  ·  SOSTITUZIONE {SUBSTITUTION}"
		)


func _make_move_row(move_name: String, input_str: String, badges: Array[Dictionary]) -> PanelContainer:
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_stylebox_override("panel", _make_flat_box(COL_ROW_BG, COL_BORDER, 1, 1, 1, 1, 12, 9))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	row.add_child(hbox)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 2)
	hbox.add_child(left_col)

	var name_lbl := Label.new()
	name_lbl.text = move_name
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	left_col.add_child(name_lbl)

	var input_lbl := Label.new()
	input_lbl.text = input_str
	input_lbl.add_theme_font_size_override("font_size", 12)
	input_lbl.add_theme_color_override("font_color", COL_NEON)
	left_col.add_child(input_lbl)

	var badge_box := HBoxContainer.new()
	badge_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_box.add_theme_constant_override("separation", 6)
	hbox.add_child(badge_box)

	for b in badges:
		var style_kind: String = str(b.get("style", "neutral"))
		var b_border: Color = COL_BORDER
		var b_text: Color = UiThemeFactory.COL_TEXT
		if style_kind == "danger":
			b_border = COL_CRIMSON
			b_text = COL_CRIMSON_TEXT
		elif style_kind == "accent":
			b_border = COL_NEON
			b_text = COL_NEON
		elif style_kind == "muted":
			b_text = COL_SUBTEXT

		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", _make_flat_box(COL_STRIP_BG, b_border, 1, 1, 1, 1, 7, 3))
		badge_box.add_child(pill)

		var plbl := Label.new()
		plbl.text = str(b.get("text", ""))
		plbl.add_theme_font_size_override("font_size", 11)
		plbl.add_theme_color_override("font_color", b_text)
		pill.add_child(plbl)

	return row


func _sync_settings_toggles() -> void:
	_settings_syncing = true
	var state_map: Dictionary = {
		"auto_camera": GameState.auto_camera,
		"bloom_enabled": GameState.bloom_enabled,
		"ssao_enabled": GameState.ssao_enabled,
		"volumetric_fog_enabled": GameState.volumetric_fog_enabled,
		"outline_enabled": GameState.outline_enabled,
		"gore_enabled": GameState.gore_enabled,
	}
	for key_var in _settings_checks.keys():
		var k: String = str(key_var)
		var chk: CheckButton = _settings_checks[k] as CheckButton
		if chk != null and state_map.has(k):
			chk.button_pressed = bool(state_map[k])
	if _settings_preset_chk != null:
		_settings_preset_chk.button_pressed = (GameState.input_preset == "keyboard_only")
	_settings_syncing = false


func _refresh_settings_controls_text() -> void:
	if _settings_controls_lbl == null:
		return
	var raw: String = (
		(
			"Dispositivo: %s\n{MOVE} Muovi  ·  {LIGHT} Leggero  ·  {HEAVY} Pesante  ·  "
			+ "{SPECIAL} Speciale  ·  {GRAB} Presa  ·  {BLOCK} Parata  ·  {DASH} Dash"
		)
		% InputPromptManager.get_device_label()
	)
	_settings_controls_lbl.text = InputPromptManager.format_tokens(raw)


func _refresh_restart_and_exit_copy() -> void:
	if _restart_desc_lbl and _restart_confirm_btn:
		if _is_training:
			_restart_desc_lbl.text = (
				"Stanza dell'Allenamento: ripristina immediatamente le posizioni dei fighter, "
				+ "HP, barre SP/JP e stato del dummy."
			)
			_restart_confirm_btn.text = "↺  RESET ALLENAMENTO"
		elif _match_mode == "tournament_bracket":
			_restart_desc_lbl.text = (
				"Torneo Shadow Slug: riavviare questo incontro azzererà i round del match "
				+ "di tabellone corrente e ripartirà dal Round 1. Confermi?"
			)
			_restart_confirm_btn.text = "↺  CONFERMA RIAVVIO TORNEO"
		else:
			_restart_desc_lbl.text = "Scontro 1v1: riavvia istantaneamente la partita dal Round 1 con punteggio 0 - 0."
			_restart_confirm_btn.text = "↺  RIVINCITA ISTANTANEA"

	if _exit_warn_lbl:
		if _is_training:
			_exit_warn_lbl.text = "Stai per uscire dalla Stanza dell'Allenamento e tornare al terminale / hub. Vuoi continuare?"
		elif _match_mode == "tournament_bracket":
			_exit_warn_lbl.text = (
				"ATTENZIONE: uscire ora interromperà il match di torneo in corso "
				+ "(forfait del round attivo) e tornerai al terminale. Confermi l'uscita?"
			)
		else:
			_exit_warn_lbl.text = (
				"ATTENZIONE: uscire ora terminerà lo scontro in corso senza registrare il risultato. "
				+ "Confermi l'uscita?"
			)


func _on_restart_confirmed() -> void:
	close_immediate(true)
	restart_requested.emit()


func _on_exit_confirmed() -> void:
	close_immediate(true)
	exit_requested.emit()


func _cancel_resume_countdown() -> void:
	_counting_down = false
	_countdown_remaining = 0.0
	_countdown_last_digit = -1
	if _countdown_center:
		_countdown_center.visible = false
	if _main_center:
		_main_center.visible = true
	if _scrim:
		_scrim.color = COL_SCRIM
	_focus_nav_button(_active_tab)


func _update_countdown_display() -> void:
	var total_sec: float = float(COUNTDOWN_STEPS) * COUNTDOWN_STEP_SEC
	var digit: int = clampi(int(ceilf(_countdown_remaining / COUNTDOWN_STEP_SEC)), 1, COUNTDOWN_STEPS)
	if _countdown_num_lbl:
		_countdown_num_lbl.text = str(digit)
	if _countdown_bar:
		_countdown_bar.ratio = clampf(_countdown_remaining / maxf(0.01, total_sec), 0.0, 1.0)
	if digit != _countdown_last_digit:
		_countdown_last_digit = digit
		if has_node("/root/AudioManager"):
			get_node("/root/AudioManager").call("play_sfx", "ui_click")


func _finish_resume_countdown() -> void:
	_counting_down = false
	_countdown_remaining = 0.0
	_countdown_last_digit = -1
	visible = false
	if _countdown_center:
		_countdown_center.visible = false
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").call("play_sfx", "relay_on")
	resumed.emit()


func _get_fighter_display_name(actor: FighterActor, fallback: String) -> String:
	if actor == null or not is_instance_valid(actor):
		return fallback
	return actor.fighter_id.replace("_", " ").to_upper()


func _make_flat_box(
	bg: Color, border: Color, bw_left: int, bw_right: int, bw_top: int, bw_bottom: int, pad_x: int, pad_y: int
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw_left
	sb.border_width_right = bw_right
	sb.border_width_top = bw_top
	sb.border_width_bottom = bw_bottom
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.anti_aliasing = true
	return sb
