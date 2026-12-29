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

var _root: Control
var _scrim: ColorRect
var _main_center: CenterContainer
var _main_panel: PanelContainer
var _context_lbl: Label
var _cd_badge_lbl: Label
var _title_lbl: Label
var _p1_status_lbl: Label
var _active_tag_lbl: Label
var _footer_hint_lbl: Label
var _footer_right_badge: PanelContainer
var _footer_right_lbl: Label
var _cd_title_lbl: Label
var _cd_sub_lbl: Label
var _pane_headers: Array[Dictionary] = []

var _flat_panels: Array[Dictionary] = []
var _subtext_labels: Array[Label] = []
var _accent_labels: Array[Label] = []
var _text_labels: Array[Label] = []
var _danger_labels: Array[Label] = []
var _accent_dots: Array[ColorRect] = []
var _refreshing_hc: bool = false

var _nav_buttons: Array[Button] = []
var _nav_label_keys: Array[String] = []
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
var _settings_toggle_keys: Dictionary = {}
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
	_refresh_static_ui_texts()
	_connect_signals()
	visible = false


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


func _on_locale_changed(_loc: String) -> void:
	_refresh_static_ui_texts()
	_refresh_all_views()


func _refresh_static_ui_texts() -> void:
	if _cd_badge_lbl:
		_cd_badge_lbl.text = tr("PAUSE_COUNTDOWN_BADGE")
	if _title_lbl:
		_title_lbl.text = tr("PAUSE_MATCH_TITLE")
	for i in range(mini(_nav_buttons.size(), _nav_label_keys.size())):
		if is_instance_valid(_nav_buttons[i]):
			_nav_buttons[i].text = tr(_nav_label_keys[i])
	if _active_tag_lbl:
		_active_tag_lbl.text = tr("PAUSE_STATUS_ACTIVE")
	if _footer_hint_lbl:
		_footer_hint_lbl.text = tr("PAUSE_FOOTER_HINT")
	if _cd_title_lbl:
		_cd_title_lbl.text = tr("PAUSE_CD_TITLE")
	if _cd_sub_lbl:
		_cd_sub_lbl.text = tr("PAUSE_CD_SUB")
	for hdr in _pane_headers:
		var t_lbl: Label = hdr.get("title") as Label
		var s_lbl: Label = hdr.get("sub") as Label
		if t_lbl != null and is_instance_valid(t_lbl):
			t_lbl.text = tr(str(hdr.get("title_key", "")))
		if s_lbl != null and is_instance_valid(s_lbl):
			s_lbl.text = tr(str(hdr.get("sub_key", "")))
	if _resume_action_btn:
		_resume_action_btn.text = tr("PAUSE_RESUME_ACTION_BTN")
	for k_var in _settings_checks.keys():
		var k: String = str(k_var)
		var chk: CheckButton = _settings_checks[k] as CheckButton
		if chk != null and is_instance_valid(chk) and _settings_toggle_keys.has(k):
			chk.text = tr(str(_settings_toggle_keys[k]))
	if _settings_preset_chk:
		_settings_preset_chk.text = tr("PAUSE_TOGGLE_KBM_PRESET")
	if _restart_cancel_btn:
		_restart_cancel_btn.text = tr("COMMON_CANCEL")
	if _exit_cancel_btn:
		_exit_cancel_btn.text = tr("COMMON_CANCEL")
	if _exit_confirm_btn:
		_exit_confirm_btn.text = tr("PAUSE_EXIT_CONFIRM_BTN")


func _on_settings_changed() -> void:
	refresh_high_contrast()


func refresh_high_contrast() -> void:
	if _refreshing_hc:
		return
	_refreshing_hc = true
	var hc: bool = UiThemeFactory.is_high_contrast()
	if _root != null and is_instance_valid(_root):
		UiThemeFactory.apply_shared_theme(_root)
	if _scrim != null and is_instance_valid(_scrim):
		_scrim.color = UiThemeFactory.get_scrim_color(_counting_down)
	for entry: Dictionary in _flat_panels:
		var pnl: PanelContainer = entry.get("panel", null) as PanelContainer
		if pnl != null and is_instance_valid(pnl):
			UiThemeFactory.apply_flat_panel(
				pnl,
				str(entry.get("variant", "row")),
				entry.get("accent", UiThemeFactory.COL_FLAT_BORDER) as Color,
				int(entry.get("pad_x", -1)),
				int(entry.get("pad_y", -1))
			)
	var sub_col: Color = UiThemeFactory.get_subtext_color()
	var acc_col: Color = UiThemeFactory.get_accent_color()
	var txt_col: Color = UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT
	var dng_col: Color = UiThemeFactory.get_danger_text_color()
	for lbl: Label in _subtext_labels:
		if lbl != null and is_instance_valid(lbl):
			UiThemeFactory.set_text_color(lbl, sub_col)
	for lbl: Label in _accent_labels:
		if lbl != null and is_instance_valid(lbl):
			UiThemeFactory.set_text_color(lbl, acc_col)
	for lbl: Label in _text_labels:
		if lbl != null and is_instance_valid(lbl):
			UiThemeFactory.set_text_color(lbl, txt_col)
	for lbl: Label in _danger_labels:
		if lbl != null and is_instance_valid(lbl):
			UiThemeFactory.set_text_color(lbl, dng_col)
	for dot: ColorRect in _accent_dots:
		if dot != null and is_instance_valid(dot):
			dot.color = acc_col
	if _countdown_num_lbl != null and is_instance_valid(_countdown_num_lbl):
		UiThemeFactory.style_outlined_label(_countdown_num_lbl, 64, acc_col, 6)
	if _countdown_bar != null and is_instance_valid(_countdown_bar):
		_countdown_bar.fill_color = acc_col
		_countdown_bar.queue_redraw()
	_update_nav_button_styles()
	if _exit_confirm_btn != null and is_instance_valid(_exit_confirm_btn):
		UiThemeFactory.style_flat_danger_button(_exit_confirm_btn)
	_refresh_movelist_rows()
	if _root != null and is_instance_valid(_root):
		UiThemeFactory.refresh_node_high_contrast(_root)
	_refreshing_hc = false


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
		_scrim.color = UiThemeFactory.get_scrim_color(false)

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
		_scrim.color = UiThemeFactory.get_scrim_color(true)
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


func _register_flat_panel(
	panel: PanelContainer,
	variant: String = "row",
	accent: Color = UiThemeFactory.COL_FLAT_BORDER,
	pad_x: int = -1,
	pad_y: int = -1
) -> PanelContainer:
	UiThemeFactory.apply_flat_panel(panel, variant, accent, pad_x, pad_y)
	_flat_panels.append({"panel": panel, "variant": variant, "accent": accent, "pad_x": pad_x, "pad_y": pad_y})
	return panel


func _build_ui() -> void:
	_flat_panels.clear()
	_subtext_labels.clear()
	_accent_labels.clear()
	_text_labels.clear()
	_danger_labels.clear()
	_accent_dots.clear()

	_root = Control.new()
	_root.name = "PauseOverlayRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiThemeFactory.apply_shared_theme(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Single dimmed backdrop (no blur shader — preserves 60 FPS / <250 draw call budget)
	_scrim = ColorRect.new()
	_scrim.name = "PauseDimScrim"
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = UiThemeFactory.get_scrim_color(false)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_scrim)

	# Main centered two-column pause panel
	_main_center = CenterContainer.new()
	_main_center.name = "PauseCenterContainer"
	_main_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_main_center)

	var outer_margin := UiThemeFactory.make_margin(24, 20, 24, 20)
	_main_center.add_child(outer_margin)

	_main_panel = PanelContainer.new()
	_main_panel.name = "PauseGlassPanel"
	_main_panel.custom_minimum_size = Vector2(920, 560)
	_register_flat_panel(_main_panel, "main")
	outer_margin.add_child(_main_panel)

	var frame_vbox := UiThemeFactory.make_vbox(0)
	frame_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_panel.add_child(frame_vbox)

	# --- TOP CONTEXT STRIP ---
	var top_strip := PanelContainer.new()
	_register_flat_panel(top_strip, "strip_top")
	frame_vbox.add_child(top_strip)

	var top_hbox := UiThemeFactory.make_hbox(10)
	top_strip.add_child(top_hbox)

	var status_dot := ColorRect.new()
	status_dot.custom_minimum_size = Vector2(8, 8)
	status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_dot.color = UiThemeFactory.get_accent_color()
	_accent_dots.append(status_dot)
	top_hbox.add_child(status_dot)

	_context_lbl = UiThemeFactory.make_label(
		tr("PAUSE_CTX_TOURNAMENT_FMT") % [1, 3],
		"caption",
		UiThemeFactory.get_subtext_color(),
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_context_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtext_labels.append(_context_lbl)
	top_hbox.add_child(_context_lbl)

	var cd_badge := PanelContainer.new()
	_register_flat_panel(cd_badge, "badge")
	top_hbox.add_child(cd_badge)

	_cd_badge_lbl = UiThemeFactory.make_label(
		tr("PAUSE_COUNTDOWN_BADGE"),
		"caption",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_text_labels.append(_cd_badge_lbl)
	cd_badge.add_child(_cd_badge_lbl)

	# --- MAIN TWO-COLUMN BODY ---
	var body_hbox := UiThemeFactory.make_hbox(0)
	body_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame_vbox.add_child(body_hbox)

	# Left Column: Navigation Rail
	var rail_panel := PanelContainer.new()
	rail_panel.custom_minimum_size = Vector2(290, 0)
	rail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_register_flat_panel(rail_panel, "rail")
	body_hbox.add_child(rail_panel)

	var rail_vbox := UiThemeFactory.make_vbox(10)
	rail_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_panel.add_child(rail_vbox)

	var header_box := UiThemeFactory.make_vbox(2)
	rail_vbox.add_child(header_box)

	var eyebrow := UiThemeFactory.make_label(
		"THE SLAUGHTER~OUT!?", "caption", UiThemeFactory.get_subtext_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_subtext_labels.append(eyebrow)
	header_box.add_child(eyebrow)

	_title_lbl = UiThemeFactory.make_label(
		tr("PAUSE_MATCH_TITLE"),
		"28",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_text_labels.append(_title_lbl)
	header_box.add_child(_title_lbl)

	var header_sep := HSeparator.new()
	header_sep.modulate = Color(1.0, 1.0, 1.0, 0.22)
	rail_vbox.add_child(header_sep)

	var nav_box := UiThemeFactory.make_vbox(8)
	nav_box.name = "PauseNavRail"
	rail_vbox.add_child(nav_box)

	var nav_defs: Array[Dictionary] = [
		{"id": TAB_RESUME, "key": "PAUSE_BTN_RESUME", "danger": false},
		{"id": TAB_MOVELIST, "key": "PAUSE_BTN_MOVELIST", "danger": false},
		{"id": TAB_SETTINGS, "key": "PAUSE_BTN_SETTINGS", "danger": false},
		{"id": TAB_RESTART, "key": "PAUSE_BTN_RESTART", "danger": false},
		{"id": TAB_EXIT, "key": "PAUSE_BTN_EXIT_MATCH", "danger": true},
	]
	_nav_buttons.clear()
	_nav_label_keys.clear()
	for def in nav_defs:
		var tab_id: int = int(def["id"])
		var label_key: String = str(def["key"])
		var btn := Button.new()
		btn.name = "PauseNavBtn_%d" % tab_id
		btn.text = tr(label_key)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 44)
		btn.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_subheading(btn)
		btn.focus_entered.connect(func(): _select_tab(tab_id, false))
		btn.pressed.connect(func(): _on_nav_button_pressed(tab_id))
		nav_box.add_child(btn)
		_nav_buttons.append(btn)
		_nav_label_keys.append(label_key)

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

	_p1_status_lbl = UiThemeFactory.make_label(
		"P1: NASTYSEAN", "caption", UiThemeFactory.get_subtext_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_p1_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtext_labels.append(_p1_status_lbl)
	status_row.add_child(_p1_status_lbl)

	_active_tag_lbl = UiThemeFactory.make_label(
		tr("PAUSE_STATUS_ACTIVE"), "caption", UiThemeFactory.get_accent_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_accent_labels.append(_active_tag_lbl)
	status_row.add_child(_active_tag_lbl)

	# Right Column: Active Detail Pane
	var detail_margin := UiThemeFactory.make_margin(22, 18, 22, 18)
	detail_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	_register_flat_panel(footer_strip, "strip_bottom")
	frame_vbox.add_child(footer_strip)

	var footer_hbox := UiThemeFactory.make_hbox(12)
	footer_strip.add_child(footer_hbox)

	_footer_hint_lbl = UiThemeFactory.make_label(
		tr("PAUSE_FOOTER_HINT"),
		"caption",
		UiThemeFactory.get_subtext_color(),
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_footer_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtext_labels.append(_footer_hint_lbl)
	footer_hbox.add_child(_footer_hint_lbl)

	_footer_right_badge = PanelContainer.new()
	_register_flat_panel(_footer_right_badge, "badge")
	footer_hbox.add_child(_footer_right_badge)

	var badge_hbox := UiThemeFactory.make_hbox(6)
	_footer_right_badge.add_child(badge_hbox)

	var badge_dot := ColorRect.new()
	badge_dot.custom_minimum_size = Vector2(6, 6)
	badge_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_dot.color = UiThemeFactory.get_accent_color()
	_accent_dots.append(badge_dot)
	badge_hbox.add_child(badge_dot)

	_footer_right_lbl = UiThemeFactory.make_label(
		tr("PAUSE_FOOTER_2P_HOLD"),
		"caption",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_text_labels.append(_footer_right_lbl)
	badge_hbox.add_child(_footer_right_lbl)

	# --- UNSCALED 3-2-1 RESUME COUNTDOWN ---
	_countdown_center = CenterContainer.new()
	_countdown_center.name = "ResumeCountdownCenter"
	_countdown_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_countdown_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_center.visible = false
	_root.add_child(_countdown_center)

	var cd_card := PanelContainer.new()
	cd_card.custom_minimum_size = Vector2(280, 180)
	_register_flat_panel(cd_card, "countdown")
	_countdown_center.add_child(cd_card)

	var cd_vbox := UiThemeFactory.make_vbox(8)
	cd_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cd_card.add_child(cd_vbox)

	_cd_title_lbl = UiThemeFactory.make_label(
		tr("PAUSE_CD_TITLE"), "caption", UiThemeFactory.get_subtext_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_cd_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtext_labels.append(_cd_title_lbl)
	cd_vbox.add_child(_cd_title_lbl)

	_countdown_num_lbl = Label.new()
	_countdown_num_lbl.text = "3"
	_countdown_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.style_outlined_label(_countdown_num_lbl, 64, UiThemeFactory.get_accent_color(), 6)
	cd_vbox.add_child(_countdown_num_lbl)

	_countdown_bar = UiThemeFactory.SegmentedBar.new(3, UiThemeFactory.get_accent_color(), Vector2(210, 10))
	_countdown_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cd_vbox.add_child(_countdown_bar)

	_cd_sub_lbl = UiThemeFactory.make_label(
		tr("PAUSE_CD_SUB"),
		"caption",
		UiThemeFactory.get_subtext_color(),
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_cd_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtext_labels.append(_cd_sub_lbl)
	cd_vbox.add_child(_cd_sub_lbl)


func _build_resume_pane() -> Control:
	var vb := UiThemeFactory.make_vbox(14)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var hdr := _make_pane_header("PAUSE_RESUME_TITLE", "PAUSE_RESUME_SUB")
	vb.add_child(hdr)

	var info_card := PanelContainer.new()
	_register_flat_panel(info_card, "row", UiThemeFactory.COL_FLAT_BORDER, 16, 14)
	vb.add_child(info_card)

	var ivb := UiThemeFactory.make_vbox(6)
	info_card.add_child(ivb)

	_resume_mode_lbl = UiThemeFactory.make_label(
		tr("PAUSE_MODE_1V1_FMT") % 3, "caption", UiThemeFactory.get_accent_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_accent_labels.append(_resume_mode_lbl)
	ivb.add_child(_resume_mode_lbl)

	_resume_summary_lbl = UiThemeFactory.make_label(
		"NASTYSEAN vs SONNY SAWJER",
		"body",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT
	)
	_text_labels.append(_resume_summary_lbl)
	ivb.add_child(_resume_summary_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	_resume_action_btn = Button.new()
	_resume_action_btn.text = tr("PAUSE_RESUME_ACTION_BTN")
	_resume_action_btn.custom_minimum_size = Vector2(0, 46)
	_resume_action_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_resume_action_btn)
	_resume_action_btn.pressed.connect(start_resume_countdown)
	vb.add_child(_resume_action_btn)

	return vb


func _build_movelist_pane() -> Control:
	var vb := UiThemeFactory.make_vbox(10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var top_row := UiThemeFactory.make_hbox(10)
	vb.add_child(top_row)

	var title_col := UiThemeFactory.make_vbox(2)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title_col)

	_movelist_title_lbl = UiThemeFactory.make_label(
		tr("PAUSE_BTN_MOVELIST"),
		"title",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_text_labels.append(_movelist_title_lbl)
	title_col.add_child(_movelist_title_lbl)

	_movelist_subtitle_lbl = UiThemeFactory.make_label(
		tr("PAUSE_MOVELIST_SUB_DEFAULT"),
		"caption",
		UiThemeFactory.get_subtext_color(),
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_subtext_labels.append(_movelist_subtitle_lbl)
	title_col.add_child(_movelist_subtitle_lbl)

	var count_badge := PanelContainer.new()
	count_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_register_flat_panel(count_badge, "badge")
	top_row.add_child(count_badge)

	_movelist_count_lbl = UiThemeFactory.make_label(
		tr("PAUSE_MOVELIST_COUNT_FMT") % 0,
		"caption",
		UiThemeFactory.get_accent_color(),
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_accent_labels.append(_movelist_count_lbl)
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

	_movelist_rows_box = UiThemeFactory.make_vbox(8)
	_movelist_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_scroll.add_child(_movelist_rows_box)

	_movelist_footer_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.get_subtext_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_subtext_labels.append(_movelist_footer_lbl)
	vb.add_child(_movelist_footer_lbl)

	return vb


func _build_settings_pane() -> Control:
	var vb := UiThemeFactory.make_vbox(10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	vb.add_child(_make_pane_header("PAUSE_SETTINGS_PANE_TITLE", "PAUSE_SETTINGS_PANE_SUB"))

	var ctrl_card := PanelContainer.new()
	_register_flat_panel(ctrl_card, "row", UiThemeFactory.COL_FLAT_BORDER, 12, 8)
	vb.add_child(ctrl_card)

	_settings_controls_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.get_subtext_color())
	_subtext_labels.append(_settings_controls_lbl)
	ctrl_card.add_child(_settings_controls_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var list_box := UiThemeFactory.make_vbox(7)
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_box)

	var toggle_defs: Array[Dictionary] = [
		{"key": "auto_camera", "label_key": "PAUSE_TOGGLE_AUTO_CAM"},
		{"key": "bloom_enabled", "label_key": "PAUSE_TOGGLE_BLOOM"},
		{"key": "ssao_enabled", "label_key": "PAUSE_TOGGLE_SSAO"},
		{"key": "volumetric_fog_enabled", "label_key": "PAUSE_TOGGLE_VOL_FOG"},
		{"key": "outline_enabled", "label_key": "PAUSE_TOGGLE_OUTLINE"},
		{"key": "gore_enabled", "label_key": "PAUSE_TOGGLE_GORE"},
	]
	_settings_checks.clear()
	_settings_toggle_keys.clear()
	for t in toggle_defs:
		var setting_key: String = str(t["key"])
		var label_key: String = str(t["label_key"])
		var chk := CheckButton.new()
		chk.name = "SettingToggle_%s" % setting_key
		chk.text = tr(label_key)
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
		_settings_toggle_keys[setting_key] = label_key

	_settings_preset_chk = CheckButton.new()
	_settings_preset_chk.name = "SettingToggle_input_preset"
	_settings_preset_chk.text = tr("PAUSE_TOGGLE_KBM_PRESET")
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
	var vb := UiThemeFactory.make_vbox(14)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	vb.add_child(_make_pane_header("PAUSE_BTN_RESTART", "PAUSE_RESTART_SUB"))

	var card := PanelContainer.new()
	_register_flat_panel(card, "row", UiThemeFactory.COL_FLAT_BORDER, 16, 14)
	vb.add_child(card)

	_restart_desc_lbl = UiThemeFactory.make_label(
		"", "label", UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT
	)
	_text_labels.append(_restart_desc_lbl)
	card.add_child(_restart_desc_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var btn_row := UiThemeFactory.make_hbox(12)
	vb.add_child(btn_row)

	_restart_cancel_btn = Button.new()
	_restart_cancel_btn.text = tr("COMMON_CANCEL")
	_restart_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart_cancel_btn.custom_minimum_size = Vector2(0, 44)
	_restart_cancel_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_restart_cancel_btn)
	_restart_cancel_btn.pressed.connect(func(): _focus_nav_button(TAB_RESTART))
	btn_row.add_child(_restart_cancel_btn)

	_restart_confirm_btn = Button.new()
	_restart_confirm_btn.text = tr("PAUSE_RESTART_BTN_1V1")
	_restart_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart_confirm_btn.custom_minimum_size = Vector2(0, 44)
	_restart_confirm_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_restart_confirm_btn)
	_restart_confirm_btn.pressed.connect(_on_restart_confirmed)
	btn_row.add_child(_restart_confirm_btn)

	return vb


func _build_exit_pane() -> Control:
	var vb := UiThemeFactory.make_vbox(14)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var hdr := _make_pane_header("PAUSE_EXIT_TITLE", "PAUSE_EXIT_SUB")
	vb.add_child(hdr)

	var warn_card := PanelContainer.new()
	_register_flat_panel(warn_card, "warn")
	vb.add_child(warn_card)

	_exit_warn_lbl = UiThemeFactory.make_label("", "label", UiThemeFactory.get_danger_text_color())
	_danger_labels.append(_exit_warn_lbl)
	warn_card.add_child(_exit_warn_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var btn_row := UiThemeFactory.make_hbox(12)
	vb.add_child(btn_row)

	_exit_cancel_btn = Button.new()
	_exit_cancel_btn.name = "ExitCancelButton"
	_exit_cancel_btn.text = tr("COMMON_CANCEL")
	_exit_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exit_cancel_btn.custom_minimum_size = Vector2(0, 44)
	_exit_cancel_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_exit_cancel_btn)
	_exit_cancel_btn.pressed.connect(func(): _focus_nav_button(TAB_EXIT))
	btn_row.add_child(_exit_cancel_btn)

	_exit_confirm_btn = Button.new()
	_exit_confirm_btn.name = "ExitConfirmButton"
	_exit_confirm_btn.text = tr("PAUSE_EXIT_CONFIRM_BTN")
	_exit_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exit_confirm_btn.custom_minimum_size = Vector2(0, 44)
	_exit_confirm_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_exit_confirm_btn)
	UiThemeFactory.style_flat_danger_button(_exit_confirm_btn)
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


func _make_pane_header(title_key: String, subtitle_key: String) -> Control:
	var box := UiThemeFactory.make_vbox(4)

	var t := UiThemeFactory.make_label(
		tr(title_key),
		"title",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_text_labels.append(t)
	box.add_child(t)

	var sub := UiThemeFactory.make_label(tr(subtitle_key), "caption", UiThemeFactory.get_subtext_color())
	_subtext_labels.append(sub)
	box.add_child(sub)

	var sep := HSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.22)
	box.add_child(sep)

	_pane_headers.append({"title": t, "sub": sub, "title_key": title_key, "sub_key": subtitle_key})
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
		UiThemeFactory.style_nav_rail_button(btn, i == _active_tab, i == TAB_EXIT)


func _refresh_all_views() -> void:
	var p1_name: String = _get_fighter_display_name(_p1_fighter, "P1")
	var p2_name: String = _get_fighter_display_name(_p2_fighter, "CPU")

	if _p1_status_lbl:
		_p1_status_lbl.text = "P1: %s" % p1_name

	if _context_lbl:
		if _is_training:
			_context_lbl.text = tr("PAUSE_CTX_TRAINING_FMT") % _arena_name.to_upper()
		elif _match_mode == "tournament_bracket":
			_context_lbl.text = tr("PAUSE_CTX_TOURNAMENT_FMT") % [_round_num, _best_of]
		elif _p2_is_local:
			_context_lbl.text = tr("PAUSE_CTX_LOCAL_FMT") % [_round_num, _best_of]
		else:
			_context_lbl.text = tr("PAUSE_CTX_1V1_FMT") % [_round_num, _best_of]

	if _footer_right_lbl:
		if _p2_is_local:
			_footer_right_lbl.text = tr("PAUSE_FOOTER_2P_HOLD")
		else:
			_footer_right_lbl.text = tr("PAUSE_FOOTER_INPUT_FMT") % InputPromptManager.get_device_label()

	if _resume_mode_lbl:
		if _is_training:
			_resume_mode_lbl.text = tr("PAUSE_MODE_TRAINING")
		elif _match_mode == "tournament_bracket":
			_resume_mode_lbl.text = tr("PAUSE_MODE_TOURNAMENT_FMT") % _best_of
		elif _p2_is_local:
			_resume_mode_lbl.text = tr("PAUSE_MODE_LOCAL_2P")
		else:
			_resume_mode_lbl.text = tr("PAUSE_MODE_1V1_FMT") % _best_of

	if _resume_summary_lbl:
		if _is_training:
			_resume_summary_lbl.text = tr("PAUSE_SUMMARY_TRAINING_FMT") % [p1_name, p2_name, _arena_name]
		else:
			_resume_summary_lbl.text = (
				tr("PAUSE_SUMMARY_MATCH_FMT")
				% [p1_name, _p1_rounds, p2_name, _p2_rounds, _round_num, _arena_name]
			)

	_refresh_movelist_rows()
	_sync_settings_toggles()
	_refresh_settings_controls_text()
	_refresh_restart_and_exit_copy()


func _refresh_movelist_rows() -> void:
	if _movelist_rows_box == null:
		return
	for child in _movelist_rows_box.get_children():
		child.queue_free()

	var p1_name: String = _get_fighter_display_name(_p1_fighter, "FIGHTER")
	if _movelist_title_lbl:
		_movelist_title_lbl.text = tr("PAUSE_MOVELIST_TITLE_FMT") % p1_name

	if _p1_fighter == null or not is_instance_valid(_p1_fighter):
		if _movelist_count_lbl:
			_movelist_count_lbl.text = tr("PAUSE_MOVELIST_COUNT_FMT") % 0
		return

	var ms: Dictionary = _p1_fighter.moveset
	var fd: FighterData = _p1_fighter.fighter_data
	if _movelist_subtitle_lbl:
		var archetype: String = str(ms.get("archetype", tr("PAUSE_MOVELIST_SUB_DEFAULT")))
		_movelist_subtitle_lbl.text = "%s · %s" % [archetype, InputPromptManager.get_device_label()]

	var row_count: int = 0
	if fd != null and not fd.moves.is_empty():
		for mv in fd.moves:
			if mv == null:
				continue
			row_count += 1
			var input_txt: String = InputPromptManager.format_tokens(mv.input_notation)
			var dmg_txt: String = tr("PAUSE_MOVELIST_DMG_FMT") % int(roundf(mv.damage))
			var frame_txt: String = "%d/%d/%df" % [mv.startup_frames, mv.active_frames, mv.recovery_frames]
			var badges: Array[Dictionary] = [
				{"text": dmg_txt, "style": "danger" if mv.damage >= 180.0 else "neutral"},
				{"text": frame_txt, "style": "muted"},
			]
			if mv.breaks_guard:
				badges.append({"text": tr("MOVELIST_BADGE_UNBLOCKABLE"), "style": "danger"})
			elif mv.hits_low:
				badges.append({"text": tr("MOVELIST_BADGE_LOW"), "style": "muted"})
			elif mv.super_armor:
				badges.append({"text": tr("MOVELIST_BADGE_ARMOR"), "style": "accent"})
			if mv.launch_velocity > 0.0:
				badges.append({"text": tr("MOVELIST_BADGE_LAUNCH"), "style": "accent"})
			if mv.sp_cost > 0.0:
				badges.append({"text": "%d SP" % int(mv.sp_cost), "style": "accent"})
			elif mv.jp_cost > 0.0:
				badges.append({"text": "%d JP" % int(mv.jp_cost), "style": "danger"})
			_movelist_rows_box.add_child(
				_make_move_row("%02d. %s" % [mv.slot_index, mv.get_localized_name()], input_txt, badges)
			)
	else:
		var btns: Dictionary = ms.get("buttons", {})
		var fallback_rows: Array[Dictionary] = [
			{"name": str(btns.get("1", {}).get("name", tr("PAUSE_MOVE_FALLBACK_LIGHT"))), "input": "{LIGHT}"},
			{"name": str(btns.get("2", {}).get("name", tr("PAUSE_MOVE_FALLBACK_HEAVY"))), "input": "{HEAVY}"},
			{"name": tr("PAUSE_MOVE_FALLBACK_SUB"), "input": "{SUBSTITUTION}"},
			{"name": str(btns.get("4", {}).get("name", tr("PAUSE_MOVE_FALLBACK_SPECIAL"))), "input": "{SPECIAL}"},
		]
		for fr in fallback_rows:
			row_count += 1
			_movelist_rows_box.add_child(
				_make_move_row(str(fr["name"]), InputPromptManager.format_tokens(str(fr["input"])), [])
			)

	if _movelist_count_lbl:
		_movelist_count_lbl.text = tr("PAUSE_MOVELIST_COUNT_FMT") % row_count
	if _movelist_footer_lbl:
		_movelist_footer_lbl.text = InputPromptManager.format_tokens(tr("PAUSE_MOVELIST_FOOTER"))


func _make_move_row(move_name: String, input_str: String, badges: Array[Dictionary]) -> PanelContainer:
	var hc: bool = UiThemeFactory.is_high_contrast()
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_flat_panel(row, "row", UiThemeFactory.COL_FLAT_BORDER, 12, 9)

	var hbox := UiThemeFactory.make_hbox(10)
	row.add_child(hbox)

	var left_col := UiThemeFactory.make_vbox(2)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(left_col)

	var name_lbl := UiThemeFactory.make_label(
		move_name, "label", UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	left_col.add_child(name_lbl)

	var input_lbl := UiThemeFactory.make_label(
		input_str, "caption", UiThemeFactory.get_accent_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	left_col.add_child(input_lbl)

	var badge_box := UiThemeFactory.make_hbox(6)
	badge_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(badge_box)

	for b in badges:
		var style_kind: String = str(b.get("style", "neutral"))
		var b_border: Color = UiThemeFactory.COL_FLAT_BORDER
		var b_text: Color = UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT
		if style_kind == "danger":
			b_border = UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_CRIMSON
			b_text = UiThemeFactory.get_danger_text_color()
		elif style_kind == "accent":
			b_border = UiThemeFactory.get_accent_color()
			b_text = UiThemeFactory.get_accent_color()
		elif style_kind == "muted":
			b_text = UiThemeFactory.get_subtext_color()

		var pill := PanelContainer.new()
		UiThemeFactory.apply_flat_panel(pill, "pill", b_border)
		badge_box.add_child(pill)

		var plbl := UiThemeFactory.make_label(
			str(b.get("text", "")), "caption", b_text, UiThemeFactory.MAX_TEXT_SCALE, false
		)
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
	var raw: String = tr("PAUSE_SETTINGS_CONTROLS_FMT") % InputPromptManager.get_device_label()
	_settings_controls_lbl.text = InputPromptManager.format_tokens(raw)


func _refresh_restart_and_exit_copy() -> void:
	if _restart_desc_lbl and _restart_confirm_btn:
		if _is_training:
			_restart_desc_lbl.text = tr("PAUSE_RESTART_DESC_TRAINING")
			_restart_confirm_btn.text = tr("PAUSE_RESTART_BTN_TRAINING")
		elif _match_mode == "tournament_bracket":
			_restart_desc_lbl.text = tr("PAUSE_RESTART_DESC_TOURNAMENT")
			_restart_confirm_btn.text = tr("PAUSE_RESTART_BTN_TOURNAMENT")
		else:
			_restart_desc_lbl.text = tr("PAUSE_RESTART_DESC_1V1")
			_restart_confirm_btn.text = tr("PAUSE_RESTART_BTN_1V1")

	if _exit_warn_lbl:
		if _is_training:
			_exit_warn_lbl.text = tr("PAUSE_EXIT_WARN_TRAINING")
		elif _match_mode == "tournament_bracket":
			_exit_warn_lbl.text = tr("PAUSE_EXIT_WARN_TOURNAMENT")
		else:
			_exit_warn_lbl.text = tr("PAUSE_EXIT_WARN_1V1")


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
		_scrim.color = UiThemeFactory.get_scrim_color(false)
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
