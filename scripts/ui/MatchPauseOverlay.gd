class_name MatchPauseOverlay
extends CanvasLayer

## Dedicated fighting-game pause overlay (Street Fighter 6 parity) for TournamentMatch.
## - Runs with PROCESS_MODE_WHEN_PAUSED so fighters, timers, traps, and projectiles stay frozen.
## - Hidden (visible = false) during live combat for zero draw calls on active frames.
## - Uses flat StyleBoxFlat surfaces (UiThemeFactory) and a single dimmed scrim (no blur shaders).
## - Supports full keyboard & gamepad navigation (ui_up, ui_down, ui_left, ui_right, ui_accept, ui_cancel)
##   with UiFocusManager.UiFocusScope focus trapping.
## - Mounts SharedSettingsPanel in the Settings tab for full Video, Audio, Controls & Accessibility parity.
## - Runs an unscaled 3-2-1 wall-clock countdown before unpausing so Engine.time_scale / TimeScaleManager stays intact.

signal resumed
signal restart_requested
signal exit_requested
signal training_panel_requested
signal tutorial_skip_requested

const TAB_RESUME: int = 0
const TAB_MOVELIST: int = 1
const TAB_SETTINGS: int = 2
const TAB_RESTART: int = 3
const TAB_EXIT: int = 4

const COUNTDOWN_STEP_SEC: float = 0.45
const COUNTDOWN_STEPS: int = 3

var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _root: Control = null
var _scrim: ColorRect = null
var _main_center: CenterContainer = null
var _main_panel: PanelContainer = null
var _context_lbl: Label = null
var _cd_badge_lbl: Label = null
var _title_lbl: Label = null
var _p1_status_lbl: Label = null
var _active_tag_lbl: Label = null
var _footer_hint_lbl: Label = null
var _footer_right_badge: PanelContainer = null
var _footer_right_lbl: Label = null

var _flat_panels: Array[Dictionary] = []
var _subtext_labels: Array[Label] = []
var _accent_labels: Array[Label] = []
var _text_labels: Array[Label] = []
var _danger_labels: Array[Label] = []
var _accent_dots: Array[ColorRect] = []
var _refreshing_hc: bool = false

var _nav_buttons: Array[Button] = []
var _tab_panes: Array[Control] = []
var _active_tab: int = TAB_RESUME

# Resume tab refs
var _resume_hdr_title: Label = null
var _resume_hdr_sub: Label = null
var _resume_summary_lbl: Label = null
var _resume_mode_lbl: Label = null
var _training_panel_btn: Button = null
var _tutorial_skip_btn: Button = null
var _resume_action_btn: Button = null

# Movelist tab refs
var _movelist_title_lbl: Label = null
var _movelist_subtitle_lbl: Label = null
var _movelist_count_lbl: Label = null
var _movelist_switcher_row: HBoxContainer = null
var _movelist_p1_btn: Button = null
var _movelist_p2_btn: Button = null
var _movelist_scroll: ScrollContainer = null
var _movelist_rows_box: VBoxContainer = null
var _movelist_footer_lbl: Label = null
var _movelist_slot: int = 1

# Settings tab refs
var _settings_hdr_title: Label = null
var _settings_hdr_sub: Label = null
var _settings_panel: SharedSettingsPanel = null

# Restart tab refs
var _restart_hdr_title: Label = null
var _restart_hdr_sub: Label = null
var _restart_desc_lbl: Label = null
var _restart_cancel_btn: Button = null
var _restart_confirm_btn: Button = null

# Exit tab refs
var _exit_hdr_title: Label = null
var _exit_hdr_sub: Label = null
var _exit_warn_lbl: Label = null
var _exit_cancel_btn: Button = null
var _exit_confirm_btn: Button = null

# Countdown refs
var _countdown_center: CenterContainer = null
var _cd_title_lbl: Label = null
var _cd_sub_lbl: Label = null
var _countdown_num_lbl: Label = null
var _countdown_bar: UiThemeFactory.SegmentedBar = null
var _counting_down: bool = false
var _countdown_remaining: float = 0.0
var _countdown_last_digit: int = -1
var _last_tick_usec: int = 0

# Context state
var _opened_frame: int = -1
var _match_mode: String = "match"
var _is_training: bool = false
var _is_tutorial: bool = false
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
	_connect_signals()
	visible = false


func _exit_tree() -> void:
	_focus_scope.close(false)
	_disconnect_signals()


func _connect_signals() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_loc: Callable = Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and not gs.is_connected("locale_changed", cb_loc):
			gs.connect("locale_changed", cb_loc)
		var cb_set: Callable = Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb_set):
			gs.connect("settings_changed", cb_set)


func _disconnect_signals() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_loc: Callable = Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and gs.is_connected("locale_changed", cb_loc):
			gs.disconnect("locale_changed", cb_loc)
		var cb_set: Callable = Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_set):
			gs.disconnect("settings_changed", cb_set)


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


func is_forfeit_confirm_visible() -> bool:
	return visible and not _counting_down and _active_tab == TAB_EXIT and _match_mode == "tournament_bracket"


func get_active_tab() -> int:
	return _active_tab


func get_settings_panel() -> SharedSettingsPanel:
	return _settings_panel


func get_movelist_slot() -> int:
	return _movelist_slot


func get_movelist_rows_container() -> VBoxContainer:
	return _movelist_rows_box


func get_movelist_rows_count() -> int:
	if _movelist_rows_box == null or not is_instance_valid(_movelist_rows_box):
		return 0
	return _movelist_rows_box.get_child_count()


func set_movelist_slot(slot: int) -> void:
	_movelist_slot = 2 if (slot == 2 and _p2_is_local and _p2_fighter != null and is_instance_valid(_p2_fighter)) else 1
	_refresh_movelist_rows()


func select_tab(tab_id: int, grab_nav_focus: bool = true) -> void:
	_select_tab(tab_id, grab_nav_focus)


func open_overlay(initial_tab: int = TAB_RESUME, context: Dictionary = {}) -> void:
	_apply_context(context)
	_counting_down = false
	_countdown_remaining = 0.0
	_countdown_last_digit = -1
	_opened_frame = Engine.get_process_frames()
	if not _p2_is_local:
		_movelist_slot = 1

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
	_sync_timescale_pause_state()

	var target_tab: int = clampi(initial_tab, TAB_RESUME, TAB_EXIT)
	_select_tab(target_tab, false)
	var nav_btn: Control = _nav_buttons[target_tab] if target_tab < _nav_buttons.size() else null
	if _root != null and is_instance_valid(_root):
		_focus_scope.set_scroll_container(_get_active_scroll_container())
		_focus_scope.open(_root, nav_btn, nav_btn)
	UiFocusManager.safe_grab_focus(nav_btn)


func close_immediate(unpause_tree: bool = true) -> void:
	if _settings_panel != null and is_instance_valid(_settings_panel) and _settings_panel.is_listening_for_remap():
		_settings_panel.cancel_remap_capture(false)
	_counting_down = false
	_countdown_remaining = 0.0
	_countdown_last_digit = -1
	visible = false
	if _main_center:
		_main_center.visible = false
	if _countdown_center:
		_countdown_center.visible = false
	_focus_scope.close(false)
	if unpause_tree:
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.paused = false
		_sync_timescale_pause_state()


func refresh_live_data(context: Dictionary = {}) -> void:
	if not context.is_empty():
		_apply_context(context)
	if visible:
		_refresh_all_views()


func refresh_theme_and_settings() -> void:
	if _root != null and is_instance_valid(_root):
		UiThemeFactory.apply_shared_theme(_root)
	UiThemeFactory.refresh_node_typography(self)
	refresh_high_contrast()


func start_resume_countdown() -> void:
	if not visible or _counting_down:
		return
	if _settings_panel != null and is_instance_valid(_settings_panel) and _settings_panel.is_listening_for_remap():
		_settings_panel.cancel_remap_capture(false)
	_counting_down = true
	_countdown_remaining = float(COUNTDOWN_STEPS) * COUNTDOWN_STEP_SEC
	_countdown_last_digit = COUNTDOWN_STEPS + 1
	_last_tick_usec = Time.get_ticks_usec()
	_focus_scope.close(false)
	if _main_center:
		_main_center.visible = false
	if _countdown_center:
		_countdown_center.visible = true
	if _scrim:
		_scrim.color = UiThemeFactory.get_scrim_color(true)
	_update_countdown_display()


func advance_countdown_for_test(delta_sec: float) -> void:
	if not visible or not _counting_down:
		return
	_countdown_remaining = maxf(0.0, _countdown_remaining - maxf(0.0, delta_sec))
	_update_countdown_display()
	if _countdown_remaining <= 0.0:
		_finish_resume_countdown()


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


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _settings_panel != null and is_instance_valid(_settings_panel) and _settings_panel.is_listening_for_remap():
		_settings_panel.handle_remap_input(event)
		return
	if not _counting_down:
		if _focus_scope.handle_input(event, _get_active_scroll_container()):
			return


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _settings_panel != null and is_instance_valid(_settings_panel) and _settings_panel.is_listening_for_remap():
		_settings_panel.handle_remap_input(event)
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
			var vp: Viewport = get_viewport()
			var fo: Control = vp.gui_get_focus_owner() if vp != null else null
			if fo is HSlider:
				return
			if fo != null and not fo.focus_neighbor_left.is_empty():
				var left_node: Node = fo.get_node_or_null(fo.focus_neighbor_left)
				if left_node is Control and not _nav_buttons.has(left_node):
					return
			_focus_nav_button(_active_tab)
			get_viewport().set_input_as_handled()
		return

	if _active_tab == TAB_MOVELIST and _movelist_scroll != null:
		if _is_focus_in_detail_pane():
			var vp_mv: Viewport = get_viewport()
			var fo_mv: Control = vp_mv.gui_get_focus_owner() if vp_mv != null else null
			if fo_mv == _movelist_scroll:
				if event.is_action_pressed("ui_down"):
					_movelist_scroll.scroll_vertical += 56
					get_viewport().set_input_as_handled()
				elif event.is_action_pressed("ui_up"):
					_movelist_scroll.scroll_vertical = maxi(0, _movelist_scroll.scroll_vertical - 56)
					get_viewport().set_input_as_handled()


func _on_locale_changed(_new_locale: String) -> void:
	if not is_inside_tree():
		return
	_refresh_all_views()


func _on_settings_changed() -> void:
	if not is_inside_tree():
		return
	refresh_theme_and_settings()


func _sync_timescale_pause_state() -> void:
	if has_node("/root/TimeScaleManager"):
		get_node("/root/TimeScaleManager").call("sync_pause_state")


func _get_active_scroll_container() -> ScrollContainer:
	if _active_tab == TAB_MOVELIST:
		return _movelist_scroll
	if _active_tab == TAB_SETTINGS and _settings_panel != null and is_instance_valid(_settings_panel):
		return _settings_panel.get_internal_scroll()
	return null


func _apply_context(context: Dictionary) -> void:
	if context.has("match_mode"):
		_match_mode = str(context["match_mode"])
	if context.has("is_training"):
		_is_training = bool(context["is_training"])
	if context.has("is_tutorial"):
		_is_tutorial = bool(context["is_tutorial"])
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
	if context.has("movelist_slot"):
		var req_slot: int = int(context["movelist_slot"])
		_movelist_slot = 2 if (req_slot == 2 and _p2_is_local and _p2_fighter != null) else 1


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
	_main_panel.custom_minimum_size = Vector2(980, 580)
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

	var status_dot: ColorRect = ColorRect.new()
	status_dot.custom_minimum_size = Vector2(8, 8)
	status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_dot.color = UiThemeFactory.get_accent_color()
	_accent_dots.append(status_dot)
	top_hbox.add_child(status_dot)

	_context_lbl = UiThemeFactory.make_label(
		"TORNEO SHADOW SLUG · ROUND 1 · BO3",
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
		tr("MATCH_PAUSE_COUNTDOWN_BADGE"),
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
	var rail_panel: PanelContainer = PanelContainer.new()
	rail_panel.custom_minimum_size = Vector2(260, 0)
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
		tr("MATCH_PAUSE_TITLE"),
		"26",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_title_lbl.name = "PauseOverlayTitle"
	_text_labels.append(_title_lbl)
	header_box.add_child(_title_lbl)

	var header_sep: HSeparator = HSeparator.new()
	header_sep.modulate = Color(1.0, 1.0, 1.0, 0.22)
	rail_vbox.add_child(header_sep)

	var nav_box := UiThemeFactory.make_vbox(8)
	nav_box.name = "PauseNavRail"
	rail_vbox.add_child(nav_box)

	var nav_keys: Array[Dictionary] = [
		{"id": TAB_RESUME, "key": "MATCH_PAUSE_NAV_RESUME"},
		{"id": TAB_MOVELIST, "key": "MATCH_PAUSE_NAV_MOVELIST"},
		{"id": TAB_SETTINGS, "key": "MATCH_PAUSE_NAV_SETTINGS"},
		{"id": TAB_RESTART, "key": "MATCH_PAUSE_NAV_RESTART"},
		{"id": TAB_EXIT, "key": "MATCH_PAUSE_NAV_EXIT"},
	]
	_nav_buttons.clear()
	for def: Dictionary in nav_keys:
		var tab_id: int = int(def["id"])
		var btn: Button = Button.new()
		btn.name = "PauseNavBtn_%d" % tab_id
		btn.text = tr(str(def["key"]))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 44)
		btn.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_subheading(btn)
		btn.focus_entered.connect(_on_nav_button_focus_entered.bind(tab_id))
		btn.pressed.connect(_on_nav_button_pressed.bind(tab_id))
		nav_box.add_child(btn)
		_nav_buttons.append(btn)

	for i: int in range(_nav_buttons.size()):
		var prev_idx: int = (i - 1 + _nav_buttons.size()) % _nav_buttons.size()
		var next_idx: int = (i + 1) % _nav_buttons.size()
		_nav_buttons[i].focus_neighbor_top = _nav_buttons[i].get_path_to(_nav_buttons[prev_idx])
		_nav_buttons[i].focus_neighbor_bottom = _nav_buttons[i].get_path_to(_nav_buttons[next_idx])

	var rail_spacer: Control = Control.new()
	rail_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_vbox.add_child(rail_spacer)

	var status_sep: HSeparator = HSeparator.new()
	status_sep.modulate = Color(1.0, 1.0, 1.0, 0.18)
	rail_vbox.add_child(status_sep)

	var status_row: HBoxContainer = HBoxContainer.new()
	rail_vbox.add_child(status_row)

	_p1_status_lbl = UiThemeFactory.make_label(
		"P1: NASTYSEAN", "caption", UiThemeFactory.get_subtext_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_p1_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtext_labels.append(_p1_status_lbl)
	status_row.add_child(_p1_status_lbl)

	_active_tag_lbl = UiThemeFactory.make_label(
		tr("MATCH_PAUSE_ACTIVE_TAG"), "caption", UiThemeFactory.get_accent_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_accent_labels.append(_active_tag_lbl)
	status_row.add_child(_active_tag_lbl)

	# Right Column: Active Detail Pane
	var detail_margin := UiThemeFactory.make_margin(20, 16, 20, 16)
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
	for pane: Control in _tab_panes:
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
		tr("MATCH_PAUSE_FOOTER_HINT"),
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

	var badge_dot: ColorRect = ColorRect.new()
	badge_dot.custom_minimum_size = Vector2(6, 6)
	badge_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge_dot.color = UiThemeFactory.get_accent_color()
	_accent_dots.append(badge_dot)
	badge_hbox.add_child(badge_dot)

	_footer_right_lbl = UiThemeFactory.make_label(
		tr("MATCH_PAUSE_FOOTER_2P_HOLD"),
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

	var cd_card: PanelContainer = PanelContainer.new()
	cd_card.custom_minimum_size = Vector2(280, 180)
	_register_flat_panel(cd_card, "countdown")
	_countdown_center.add_child(cd_card)

	var cd_vbox := UiThemeFactory.make_vbox(8)
	cd_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	cd_card.add_child(cd_vbox)

	_cd_title_lbl = UiThemeFactory.make_label(
		tr("MATCH_PAUSE_COUNTDOWN_TITLE"),
		"caption",
		UiThemeFactory.get_subtext_color(),
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_cd_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtext_labels.append(_cd_title_lbl)
	cd_vbox.add_child(_cd_title_lbl)

	_countdown_num_lbl = Label.new()
	_countdown_num_lbl.name = "ResumeCountdownDigit"
	_countdown_num_lbl.text = "3"
	_countdown_num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiThemeFactory.style_outlined_label(_countdown_num_lbl, 64, UiThemeFactory.get_accent_color(), 6)
	cd_vbox.add_child(_countdown_num_lbl)

	_countdown_bar = UiThemeFactory.SegmentedBar.new(3, UiThemeFactory.get_accent_color(), Vector2(210, 10))
	_countdown_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cd_vbox.add_child(_countdown_bar)

	_cd_sub_lbl = UiThemeFactory.make_label(
		tr("MATCH_PAUSE_COUNTDOWN_SUB"),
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
	vb.name = "PauseResumePane"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var hdr_info: Dictionary = _make_pane_header(tr("MATCH_PAUSE_RESUME_HEADER"), tr("MATCH_PAUSE_RESUME_SUB"))
	_resume_hdr_title = hdr_info["title"] as Label
	_resume_hdr_sub = hdr_info["sub"] as Label
	vb.add_child(hdr_info["box"] as Control)

	var info_card := PanelContainer.new()
	_register_flat_panel(info_card, "row", UiThemeFactory.COL_FLAT_BORDER, 16, 14)
	vb.add_child(info_card)

	var ivb := UiThemeFactory.make_vbox(6)
	info_card.add_child(ivb)

	_resume_mode_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.get_accent_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_accent_labels.append(_resume_mode_lbl)
	ivb.add_child(_resume_mode_lbl)

	_resume_summary_lbl = UiThemeFactory.make_label(
		"", "body", UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT
	)
	_text_labels.append(_resume_summary_lbl)
	ivb.add_child(_resume_summary_lbl)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	_training_panel_btn = Button.new()
	_training_panel_btn.name = "TrainingPanelButton"
	_training_panel_btn.text = tr("MATCH_PAUSE_TRAINING_PANEL")
	_training_panel_btn.custom_minimum_size = Vector2(0, 42)
	_training_panel_btn.focus_mode = Control.FOCUS_ALL
	_training_panel_btn.visible = false
	_training_panel_btn.pressed.connect(_on_training_panel_pressed)
	vb.add_child(_training_panel_btn)

	_tutorial_skip_btn = Button.new()
	_tutorial_skip_btn.name = "TutorialSkipLessonButton"
	_tutorial_skip_btn.text = tr("MATCH_PAUSE_TUTORIAL_SKIP")
	_tutorial_skip_btn.custom_minimum_size = Vector2(0, 42)
	_tutorial_skip_btn.focus_mode = Control.FOCUS_ALL
	_tutorial_skip_btn.visible = false
	_tutorial_skip_btn.pressed.connect(_on_tutorial_skip_pressed)
	vb.add_child(_tutorial_skip_btn)

	_resume_action_btn = Button.new()
	_resume_action_btn.name = "ResumeButton"
	_resume_action_btn.text = tr("MATCH_PAUSE_RESUME_ACTION")
	_resume_action_btn.custom_minimum_size = Vector2(0, 46)
	_resume_action_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_resume_action_btn)
	_resume_action_btn.pressed.connect(start_resume_countdown)
	vb.add_child(_resume_action_btn)

	return vb


func _build_movelist_pane() -> Control:
	var vb := UiThemeFactory.make_vbox(10)
	vb.name = "PauseMovelistPane"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var top_row := UiThemeFactory.make_hbox(10)
	vb.add_child(top_row)

	var title_col := UiThemeFactory.make_vbox(2)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title_col)

	_movelist_title_lbl = UiThemeFactory.make_label(
		tr("MATCH_PAUSE_NAV_MOVELIST"),
		"title",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_movelist_title_lbl.name = "PauseMovelistTitle"
	_text_labels.append(_movelist_title_lbl)
	title_col.add_child(_movelist_title_lbl)

	_movelist_subtitle_lbl = UiThemeFactory.make_label(
		tr("MATCH_PAUSE_MOVELIST_SUB_DEFAULT"),
		"caption",
		UiThemeFactory.get_subtext_color(),
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_movelist_subtitle_lbl.name = "PauseMovelistSubtitle"
	_subtext_labels.append(_movelist_subtitle_lbl)
	title_col.add_child(_movelist_subtitle_lbl)

	var count_badge: PanelContainer = PanelContainer.new()
	count_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_register_flat_panel(count_badge, "badge")
	top_row.add_child(count_badge)

	_movelist_count_lbl = UiThemeFactory.make_label(
		tr("MATCH_PAUSE_MOVES_COUNT_FMT") % 0,
		"caption",
		UiThemeFactory.get_accent_color(),
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_movelist_count_lbl.name = "PauseMovelistCount"
	_accent_labels.append(_movelist_count_lbl)
	count_badge.add_child(_movelist_count_lbl)

	# Local 2P Fighter Switcher Row
	_movelist_switcher_row = UiThemeFactory.make_hbox(8)
	_movelist_switcher_row.name = "MovelistFighterSwitcher"
	_movelist_switcher_row.visible = false
	vb.add_child(_movelist_switcher_row)

	_movelist_p1_btn = Button.new()
	_movelist_p1_btn.name = "MovelistP1Btn"
	_movelist_p1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_p1_btn.custom_minimum_size = Vector2(0, 34)
	_movelist_p1_btn.focus_mode = Control.FOCUS_ALL
	_movelist_p1_btn.pressed.connect(set_movelist_slot.bind(1))
	_movelist_switcher_row.add_child(_movelist_p1_btn)

	_movelist_p2_btn = Button.new()
	_movelist_p2_btn.name = "MovelistP2Btn"
	_movelist_p2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_p2_btn.custom_minimum_size = Vector2(0, 34)
	_movelist_p2_btn.focus_mode = Control.FOCUS_ALL
	_movelist_p2_btn.pressed.connect(set_movelist_slot.bind(2))
	_movelist_switcher_row.add_child(_movelist_p2_btn)

	var sep: HSeparator = HSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.22)
	vb.add_child(sep)

	_movelist_scroll = ScrollContainer.new()
	_movelist_scroll.name = "PauseMovelistScroll"
	_movelist_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_movelist_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_movelist_scroll.focus_mode = Control.FOCUS_ALL
	vb.add_child(_movelist_scroll)

	_movelist_rows_box = UiThemeFactory.make_vbox(8)
	_movelist_rows_box.name = "PauseMovelistRows"
	_movelist_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_movelist_scroll.add_child(_movelist_rows_box)

	_movelist_footer_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.get_subtext_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	_movelist_footer_lbl.name = "PauseMovelistFooter"
	_subtext_labels.append(_movelist_footer_lbl)
	vb.add_child(_movelist_footer_lbl)

	return vb


func _build_settings_pane() -> Control:
	var vb := UiThemeFactory.make_vbox(10)
	vb.name = "PauseSettingsPane"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var hdr_info: Dictionary = _make_pane_header(tr("MATCH_PAUSE_SETTINGS_HEADER"), tr("MATCH_PAUSE_SETTINGS_SUB"))
	_settings_hdr_title = hdr_info["title"] as Label
	_settings_hdr_sub = hdr_info["sub"] as Label
	vb.add_child(hdr_info["box"] as Control)

	_settings_panel = SharedSettingsPanel.new()
	_settings_panel.configure(true, true, "video", _focus_scope)
	_settings_panel.setting_changed.connect(_on_shared_setting_changed)
	_settings_panel.focus_rebuilt.connect(_wire_cross_pane_focus)
	vb.add_child(_settings_panel)

	return vb


func _build_restart_pane() -> Control:
	var vb := UiThemeFactory.make_vbox(14)
	vb.name = "PauseRestartPane"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var hdr_info: Dictionary = _make_pane_header(tr("MATCH_PAUSE_RESTART_HEADER"), tr("MATCH_PAUSE_RESTART_SUB"))
	_restart_hdr_title = hdr_info["title"] as Label
	_restart_hdr_sub = hdr_info["sub"] as Label
	vb.add_child(hdr_info["box"] as Control)

	var card := PanelContainer.new()
	_register_flat_panel(card, "row", UiThemeFactory.COL_FLAT_BORDER, 16, 14)
	vb.add_child(card)

	_restart_desc_lbl = UiThemeFactory.make_label(
		"", "label", UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT
	)
	_text_labels.append(_restart_desc_lbl)
	card.add_child(_restart_desc_lbl)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var btn_row := UiThemeFactory.make_hbox(12)
	vb.add_child(btn_row)

	_restart_cancel_btn = Button.new()
	_restart_cancel_btn.name = "RestartCancelButton"
	_restart_cancel_btn.text = tr("MATCH_PAUSE_CANCEL")
	_restart_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart_cancel_btn.custom_minimum_size = Vector2(0, 44)
	_restart_cancel_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_restart_cancel_btn)
	_restart_cancel_btn.pressed.connect(_focus_nav_button.bind(TAB_RESTART))
	btn_row.add_child(_restart_cancel_btn)

	_restart_confirm_btn = Button.new()
	_restart_confirm_btn.name = "RestartConfirmButton"
	_restart_confirm_btn.text = tr("MATCH_PAUSE_RESTART_CONFIRM_1V1")
	_restart_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart_confirm_btn.custom_minimum_size = Vector2(0, 44)
	_restart_confirm_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_restart_confirm_btn)
	_restart_confirm_btn.pressed.connect(_on_restart_confirmed)
	btn_row.add_child(_restart_confirm_btn)

	return vb


func _build_exit_pane() -> Control:
	var vb := UiThemeFactory.make_vbox(14)
	vb.name = "PauseExitPane"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var hdr_info: Dictionary = _make_pane_header(tr("MATCH_PAUSE_EXIT_HEADER"), tr("MATCH_PAUSE_EXIT_SUB"))
	_exit_hdr_title = hdr_info["title"] as Label
	_exit_hdr_sub = hdr_info["sub"] as Label
	vb.add_child(hdr_info["box"] as Control)

	var warn_card := PanelContainer.new()
	warn_card.name = "ExitForfeitCard"
	_register_flat_panel(warn_card, "warn")
	vb.add_child(warn_card)

	_exit_warn_lbl = UiThemeFactory.make_label("", "label", UiThemeFactory.get_danger_text_color())
	_exit_warn_lbl.name = "ExitWarnLabel"
	_danger_labels.append(_exit_warn_lbl)
	warn_card.add_child(_exit_warn_lbl)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var btn_row := UiThemeFactory.make_hbox(12)
	vb.add_child(btn_row)

	_exit_cancel_btn = Button.new()
	_exit_cancel_btn.name = "ExitCancelButton"
	_exit_cancel_btn.text = tr("MATCH_PAUSE_CANCEL")
	_exit_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exit_cancel_btn.custom_minimum_size = Vector2(0, 44)
	_exit_cancel_btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_body(_exit_cancel_btn)
	_exit_cancel_btn.pressed.connect(_focus_nav_button.bind(TAB_EXIT))
	btn_row.add_child(_exit_cancel_btn)

	_exit_confirm_btn = Button.new()
	_exit_confirm_btn.name = "ExitConfirmButton"
	_exit_confirm_btn.text = tr("MATCH_PAUSE_EXIT_CONFIRM")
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
		var top_resume_btn: Control = null
		if _tutorial_skip_btn != null and _tutorial_skip_btn.visible:
			top_resume_btn = _tutorial_skip_btn
		elif _training_panel_btn != null and _training_panel_btn.visible:
			top_resume_btn = _training_panel_btn
		var resume_target: Control = top_resume_btn if top_resume_btn != null else _resume_action_btn
		_nav_buttons[TAB_RESUME].focus_neighbor_right = _nav_buttons[TAB_RESUME].get_path_to(resume_target)
		_resume_action_btn.focus_neighbor_left = _resume_action_btn.get_path_to(_nav_buttons[TAB_RESUME])
		if _training_panel_btn != null:
			_training_panel_btn.focus_neighbor_left = _training_panel_btn.get_path_to(_nav_buttons[TAB_RESUME])
		if _tutorial_skip_btn != null:
			_tutorial_skip_btn.focus_neighbor_left = _tutorial_skip_btn.get_path_to(_nav_buttons[TAB_RESUME])
		if top_resume_btn != null:
			UiFocusManager.link_vertical([top_resume_btn], [_resume_action_btn])
		else:
			UiFocusManager.set_neighbor(_resume_action_btn, SIDE_TOP, null)

	if _movelist_scroll != null:
		var mv_first: Control = (
			_movelist_p1_btn
			if (_movelist_switcher_row != null and _movelist_switcher_row.visible and _movelist_p1_btn != null)
			else _movelist_scroll
		)
		_nav_buttons[TAB_MOVELIST].focus_neighbor_right = _nav_buttons[TAB_MOVELIST].get_path_to(mv_first)
		_movelist_scroll.focus_neighbor_left = _movelist_scroll.get_path_to(_nav_buttons[TAB_MOVELIST])
		if _movelist_p1_btn != null and _movelist_p2_btn != null:
			_movelist_p1_btn.focus_neighbor_left = _movelist_p1_btn.get_path_to(_nav_buttons[TAB_MOVELIST])
			_movelist_p1_btn.focus_neighbor_right = _movelist_p1_btn.get_path_to(_movelist_p2_btn)
			_movelist_p2_btn.focus_neighbor_left = _movelist_p2_btn.get_path_to(_movelist_p1_btn)
			UiFocusManager.link_vertical([_movelist_p1_btn, _movelist_p2_btn], [_movelist_scroll])

	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.set_external_focus_anchors(null, _nav_buttons[TAB_SETTINGS])
		var first_settings_ctrl: Control = _settings_panel.get_first_focusable()
		if first_settings_ctrl != null and is_instance_valid(first_settings_ctrl):
			_nav_buttons[TAB_SETTINGS].focus_neighbor_right = _nav_buttons[TAB_SETTINGS].get_path_to(
				first_settings_ctrl
			)

	if _restart_cancel_btn != null and _restart_confirm_btn != null and _restart_cancel_btn.is_inside_tree():
		_nav_buttons[TAB_RESTART].focus_neighbor_right = _nav_buttons[TAB_RESTART].get_path_to(_restart_cancel_btn)
		_restart_cancel_btn.focus_neighbor_left = _restart_cancel_btn.get_path_to(_nav_buttons[TAB_RESTART])
		_restart_cancel_btn.focus_neighbor_right = _restart_cancel_btn.get_path_to(_restart_confirm_btn)
		_restart_confirm_btn.focus_neighbor_left = _restart_confirm_btn.get_path_to(_restart_cancel_btn)

	if _exit_cancel_btn != null and _exit_confirm_btn != null and _exit_cancel_btn.is_inside_tree():
		_nav_buttons[TAB_EXIT].focus_neighbor_right = _nav_buttons[TAB_EXIT].get_path_to(_exit_cancel_btn)
		_exit_cancel_btn.focus_neighbor_left = _exit_cancel_btn.get_path_to(_nav_buttons[TAB_EXIT])
		_exit_cancel_btn.focus_neighbor_right = _exit_cancel_btn.get_path_to(_exit_confirm_btn)
		_exit_confirm_btn.focus_neighbor_left = _exit_confirm_btn.get_path_to(_exit_cancel_btn)


func _make_pane_header(title_text: String, subtitle_text: String) -> Dictionary:
	var box := UiThemeFactory.make_vbox(4)

	var t := UiThemeFactory.make_label(
		title_text,
		"title",
		UiThemeFactory.COL_HC_TEXT if UiThemeFactory.is_high_contrast() else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	_text_labels.append(t)
	box.add_child(t)

	var sub := UiThemeFactory.make_label(subtitle_text, "caption", UiThemeFactory.get_subtext_color())
	_subtext_labels.append(sub)
	box.add_child(sub)

	var sep: HSeparator = HSeparator.new()
	sep.modulate = Color(1.0, 1.0, 1.0, 0.22)
	box.add_child(sep)

	return {"box": box, "title": t, "sub": sub}


func _select_tab(tab_id: int, grab_nav_focus: bool) -> void:
	var next_tab: int = clampi(tab_id, TAB_RESUME, TAB_EXIT)
	if (
		_active_tab == TAB_SETTINGS
		and next_tab != TAB_SETTINGS
		and _settings_panel != null
		and is_instance_valid(_settings_panel)
		and _settings_panel.is_listening_for_remap()
	):
		_settings_panel.cancel_remap_capture(false)
	_active_tab = next_tab
	for i: int in range(_tab_panes.size()):
		_tab_panes[i].visible = (i == _active_tab)
	_focus_scope.set_scroll_container(_get_active_scroll_container())
	_update_nav_button_styles()
	if grab_nav_focus:
		_focus_nav_button(_active_tab)


func _on_nav_button_focus_entered(tab_id: int) -> void:
	_select_tab(tab_id, false)


func _on_nav_button_pressed(tab_id: int) -> void:
	_select_tab(tab_id, false)
	match tab_id:
		TAB_RESUME:
			start_resume_countdown()
		TAB_MOVELIST:
			_focus_active_detail_pane()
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
			if _tutorial_skip_btn != null and _tutorial_skip_btn.visible:
				_tutorial_skip_btn.grab_focus()
				return true
			if _training_panel_btn != null and _training_panel_btn.visible:
				_training_panel_btn.grab_focus()
				return true
			if _resume_action_btn != null:
				_resume_action_btn.grab_focus()
				return true
		TAB_MOVELIST:
			if _movelist_switcher_row != null and _movelist_switcher_row.visible and _movelist_p1_btn != null:
				var slot_btn: Button = _movelist_p2_btn if _movelist_slot == 2 else _movelist_p1_btn
				if slot_btn != null:
					slot_btn.grab_focus()
					return true
			if _movelist_scroll != null:
				_movelist_scroll.grab_focus()
				return true
		TAB_SETTINGS:
			if _settings_panel != null and is_instance_valid(_settings_panel):
				var first_ctrl: Control = _settings_panel.get_first_focusable()
				if first_ctrl != null and is_instance_valid(first_ctrl):
					first_ctrl.grab_focus()
					return true
		TAB_RESTART:
			if _match_mode == "tournament_bracket":
				if _restart_cancel_btn != null:
					_restart_cancel_btn.grab_focus()
					return true
			elif _restart_confirm_btn != null:
				_restart_confirm_btn.grab_focus()
				return true
		TAB_EXIT:
			if _exit_cancel_btn != null:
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
	for pane: Control in _tab_panes:
		if focus_owner == pane or pane.is_ancestor_of(focus_owner):
			return true
	return false


func _update_nav_button_styles() -> void:
	for i: int in range(_nav_buttons.size()):
		var btn: Button = _nav_buttons[i]
		UiThemeFactory.style_nav_rail_button(btn, i == _active_tab, i == TAB_EXIT)


func _refresh_localized_labels() -> void:
	if _title_lbl != null:
		if _is_tutorial:
			_title_lbl.text = tr("MATCH_PAUSE_TITLE_TUTORIAL")
		elif _is_training:
			_title_lbl.text = tr("MATCH_PAUSE_TITLE_TRAINING")
		else:
			_title_lbl.text = tr("MATCH_PAUSE_TITLE")
	if _cd_badge_lbl != null:
		_cd_badge_lbl.text = tr("MATCH_PAUSE_COUNTDOWN_BADGE")
	if _active_tag_lbl != null:
		_active_tag_lbl.text = tr("MATCH_PAUSE_ACTIVE_TAG")
	if _footer_hint_lbl != null:
		_footer_hint_lbl.text = tr("MATCH_PAUSE_FOOTER_HINT")
	if _cd_title_lbl != null:
		_cd_title_lbl.text = tr("MATCH_PAUSE_COUNTDOWN_TITLE")
	if _cd_sub_lbl != null:
		_cd_sub_lbl.text = tr("MATCH_PAUSE_COUNTDOWN_SUB")

	var nav_keys: Array[String] = [
		"MATCH_PAUSE_NAV_RESUME",
		"MATCH_PAUSE_NAV_MOVELIST",
		"MATCH_PAUSE_NAV_SETTINGS",
		"MATCH_PAUSE_NAV_RESTART",
		"MATCH_PAUSE_NAV_EXIT",
	]
	for i: int in range(mini(_nav_buttons.size(), nav_keys.size())):
		if _nav_buttons[i] != null and is_instance_valid(_nav_buttons[i]):
			_nav_buttons[i].text = tr(nav_keys[i])

	if _resume_hdr_title != null:
		_resume_hdr_title.text = tr("MATCH_PAUSE_RESUME_HEADER")
	if _resume_hdr_sub != null:
		_resume_hdr_sub.text = tr("MATCH_PAUSE_RESUME_SUB")
	if _training_panel_btn != null:
		_training_panel_btn.text = tr("MATCH_PAUSE_TRAINING_PANEL")
		_training_panel_btn.visible = _is_training and not _is_tutorial
	if _tutorial_skip_btn != null:
		_tutorial_skip_btn.text = tr("MATCH_PAUSE_TUTORIAL_SKIP")
		_tutorial_skip_btn.visible = _is_tutorial
	if _resume_action_btn != null:
		_resume_action_btn.text = tr("MATCH_PAUSE_RESUME_ACTION")
	if _settings_hdr_title != null:
		_settings_hdr_title.text = tr("MATCH_PAUSE_SETTINGS_HEADER")
	if _settings_hdr_sub != null:
		_settings_hdr_sub.text = tr("MATCH_PAUSE_SETTINGS_SUB")
	if _restart_hdr_title != null:
		_restart_hdr_title.text = tr("MATCH_PAUSE_RESTART_HEADER")
	if _restart_hdr_sub != null:
		_restart_hdr_sub.text = tr("MATCH_PAUSE_RESTART_SUB")
	if _restart_cancel_btn != null:
		_restart_cancel_btn.text = tr("MATCH_PAUSE_CANCEL")
	if _exit_hdr_title != null:
		_exit_hdr_title.text = tr("MATCH_PAUSE_EXIT_HEADER")
	if _exit_hdr_sub != null:
		_exit_hdr_sub.text = tr("MATCH_PAUSE_EXIT_SUB")
	if _exit_cancel_btn != null:
		_exit_cancel_btn.text = tr("MATCH_PAUSE_CANCEL")
	if _exit_confirm_btn != null:
		_exit_confirm_btn.text = tr("MATCH_PAUSE_EXIT_CONFIRM")


func _refresh_all_views() -> void:
	_refresh_localized_labels()

	var p1_name: String = _get_fighter_display_name(_p1_fighter, "P1")
	var p2_name: String = _get_fighter_display_name(_p2_fighter, "CPU")

	if _p1_status_lbl != null:
		_p1_status_lbl.text = "P1: %s" % p1_name

	if _context_lbl != null:
		if _is_tutorial:
			_context_lbl.text = tr("MATCH_PAUSE_CTX_TUTORIAL_FMT") % _arena_name.to_upper()
		elif _is_training:
			_context_lbl.text = tr("MATCH_PAUSE_CTX_TRAINING_FMT") % _arena_name.to_upper()
		elif _match_mode == "tournament_bracket":
			_context_lbl.text = tr("MATCH_PAUSE_CTX_TOURNAMENT_FMT") % [_round_num, _best_of]
		elif _p2_is_local:
			_context_lbl.text = tr("MATCH_PAUSE_CTX_LOCAL_2P_FMT") % [_round_num, _best_of]
		else:
			_context_lbl.text = tr("MATCH_PAUSE_CTX_1V1_FMT") % [_round_num, _best_of]

	if _footer_right_lbl != null:
		if _p2_is_local:
			_footer_right_lbl.text = tr("MATCH_PAUSE_FOOTER_2P_HOLD")
		else:
			_footer_right_lbl.text = tr("MATCH_PAUSE_FOOTER_INPUT_FMT") % InputPromptManager.get_device_label()

	if _resume_mode_lbl != null:
		if _is_tutorial:
			_resume_mode_lbl.text = tr("MATCH_PAUSE_MODE_TUTORIAL")
		elif _is_training:
			_resume_mode_lbl.text = tr("MATCH_PAUSE_MODE_TRAINING")
		elif _match_mode == "tournament_bracket":
			_resume_mode_lbl.text = tr("MATCH_PAUSE_MODE_TOURNAMENT_FMT") % _best_of
		elif _p2_is_local:
			_resume_mode_lbl.text = tr("MATCH_PAUSE_MODE_LOCAL_2P")
		else:
			_resume_mode_lbl.text = tr("MATCH_PAUSE_MODE_1V1_FMT") % _best_of

	if _resume_summary_lbl != null:
		if _is_training:
			_resume_summary_lbl.text = tr("MATCH_PAUSE_SUMMARY_TRAINING_FMT") % [p1_name, p2_name, _arena_name]
		else:
			_resume_summary_lbl.text = (
				tr("MATCH_PAUSE_SUMMARY_MATCH_FMT")
				% [p1_name, _p1_rounds, p2_name, _p2_rounds, _round_num, _arena_name]
			)

	_refresh_movelist_rows()
	if _settings_panel != null and is_instance_valid(_settings_panel):
		_settings_panel.refresh_from_state()
	_refresh_restart_and_exit_copy()
	_wire_cross_pane_focus()


func _refresh_movelist_rows() -> void:
	if _movelist_rows_box == null:
		return
	var old_rows: Array[Node] = _movelist_rows_box.get_children()
	for child: Node in old_rows:
		_movelist_rows_box.remove_child(child)
		child.free()

	var show_switcher: bool = _p2_is_local and _p2_fighter != null and is_instance_valid(_p2_fighter)
	if _movelist_switcher_row != null:
		_movelist_switcher_row.visible = show_switcher
	if not show_switcher:
		_movelist_slot = 1

	var p1_name: String = _get_fighter_display_name(_p1_fighter, "P1")
	var p2_name: String = _get_fighter_display_name(_p2_fighter, "P2")
	if show_switcher and _movelist_p1_btn != null and _movelist_p2_btn != null:
		var p1_label: String = "P1: %s" % p1_name
		var p2_label: String = "P2: %s" % p2_name
		_movelist_p1_btn.text = ("▶ " + p1_label) if _movelist_slot == 1 else p1_label
		_movelist_p2_btn.text = ("▶ " + p2_label) if _movelist_slot == 2 else p2_label
		UiThemeFactory.set_text_color(
			_movelist_p1_btn, UiThemeFactory.COL_ACCENT if _movelist_slot == 1 else UiThemeFactory.COL_MUTED
		)
		UiThemeFactory.set_text_color(
			_movelist_p2_btn, UiThemeFactory.COL_DANGER if _movelist_slot == 2 else UiThemeFactory.COL_MUTED
		)

	var target_fighter: FighterActor = _p2_fighter if (show_switcher and _movelist_slot == 2) else _p1_fighter
	var target_name: String = _get_fighter_display_name(target_fighter, "FIGHTER")
	var slot_prefix: String = ("P%d · " % _movelist_slot) if show_switcher else ""
	if _movelist_title_lbl != null:
		_movelist_title_lbl.text = tr("MATCH_PAUSE_MOVELIST_TITLE_FMT") % (slot_prefix + target_name)

	if target_fighter == null or not is_instance_valid(target_fighter):
		if _movelist_count_lbl != null:
			_movelist_count_lbl.text = tr("MATCH_PAUSE_MOVES_COUNT_FMT") % 0
		return

	var ch: PlayerInputChannel = target_fighter.input_channel
	var dev_label: String = (
		InputManager.get_device_label_for_channel(ch) if _p2_is_local else InputPromptManager.get_device_label()
	)
	var ms: Dictionary = target_fighter.moveset
	var fd: FighterData = target_fighter.fighter_data
	if _movelist_subtitle_lbl != null:
		var archetype: String = str(ms.get("archetype", tr("MATCH_PAUSE_MOVELIST_SUB_DEFAULT")))
		_movelist_subtitle_lbl.text = "%s · %s" % [archetype, dev_label]

	var row_count: int = 0
	if fd != null and not fd.moves.is_empty():
		for mv: MoveData in fd.moves:
			if mv == null:
				continue
			row_count += 1
			var input_txt: String = _format_movelist_input(mv.input_notation, ch)
			var dmg_txt: String = "DMG %d" % int(roundf(mv.damage))
			var frame_txt: String = "%d/%d/%df" % [mv.startup_frames, mv.active_frames, mv.recovery_frames]
			var badges: Array[Dictionary] = [
				{"text": dmg_txt, "style": "danger" if mv.damage >= 180.0 else "neutral"},
				{"text": frame_txt, "style": "muted"},
			]
			if mv.breaks_guard:
				badges.append({"text": tr("MATCH_PAUSE_BADGE_UNBLOCKABLE"), "style": "danger"})
			elif mv.hits_low:
				badges.append({"text": tr("MATCH_PAUSE_BADGE_LOW"), "style": "muted"})
			elif mv.super_armor:
				badges.append({"text": "ARMOR", "style": "accent"})
			if mv.launch_velocity > 0.0:
				badges.append({"text": "LAUNCH", "style": "accent"})
			if mv.sp_cost > 0.0:
				badges.append({"text": "%d SP" % int(mv.sp_cost), "style": "accent"})
			elif mv.jp_cost > 0.0:
				badges.append({"text": "%d JP" % int(mv.jp_cost), "style": "danger"})
			var loc_move_name: String = (
				str(mv.call("get_localized_name")) if mv.has_method("get_localized_name") else mv.move_name
			)
			_movelist_rows_box.add_child(_make_move_row("%02d. %s" % [mv.slot_index, loc_move_name], input_txt, badges))
	else:
		var btns: Dictionary = ms.get("buttons", {})
		var fallback_rows: Array[Dictionary] = [
			{"name": str(btns.get("1", {}).get("name", tr("MATCH_PAUSE_MOVE_LIGHT"))), "input": "{LIGHT}"},
			{"name": str(btns.get("2", {}).get("name", tr("MATCH_PAUSE_MOVE_HEAVY"))), "input": "{HEAVY}"},
			{"name": tr("MATCH_PAUSE_MOVE_SUB"), "input": "{SUBSTITUTION}"},
			{"name": str(btns.get("4", {}).get("name", tr("MATCH_PAUSE_MOVE_SPECIAL"))), "input": "{SPECIAL}"},
		]
		for fr: Dictionary in fallback_rows:
			row_count += 1
			_movelist_rows_box.add_child(
				_make_move_row(str(fr["name"]), _format_movelist_input(str(fr["input"]), ch), [])
			)

	if _movelist_count_lbl != null:
		_movelist_count_lbl.text = tr("MATCH_PAUSE_MOVES_COUNT_FMT") % row_count
	if _movelist_footer_lbl != null:
		_movelist_footer_lbl.text = _format_movelist_input(tr("MATCH_PAUSE_MOVELIST_FOOTER"), ch)


func _format_movelist_input(raw: String, ch: PlayerInputChannel) -> String:
	return InputManager.format_tokens_for_channel(raw, ch) if _p2_is_local else InputPromptManager.format_tokens(raw)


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
		move_name,
		"label",
		UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	left_col.add_child(name_lbl)

	var input_lbl := UiThemeFactory.make_label(
		input_str, "caption", UiThemeFactory.get_accent_color(), UiThemeFactory.MAX_TEXT_SCALE, false
	)
	left_col.add_child(input_lbl)

	var badge_box := UiThemeFactory.make_hbox(6)
	badge_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(badge_box)

	for b: Dictionary in badges:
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


func _refresh_restart_and_exit_copy() -> void:
	if _restart_desc_lbl != null and _restart_confirm_btn != null:
		if _is_tutorial:
			_restart_desc_lbl.text = tr("MATCH_PAUSE_RESTART_DESC_TUTORIAL")
			_restart_confirm_btn.text = tr("MATCH_PAUSE_RESTART_CONFIRM_TUTORIAL")
		elif _is_training:
			_restart_desc_lbl.text = tr("MATCH_PAUSE_RESTART_DESC_TRAINING")
			_restart_confirm_btn.text = tr("MATCH_PAUSE_RESTART_CONFIRM_TRAINING")
		elif _match_mode == "tournament_bracket":
			_restart_desc_lbl.text = tr("MATCH_PAUSE_RESTART_DESC_TOURNAMENT")
			_restart_confirm_btn.text = tr("MATCH_PAUSE_RESTART_CONFIRM_TOURNAMENT")
		else:
			_restart_desc_lbl.text = tr("MATCH_PAUSE_RESTART_DESC_1V1")
			_restart_confirm_btn.text = tr("MATCH_PAUSE_RESTART_CONFIRM_1V1")

	if _exit_warn_lbl != null:
		if _is_tutorial:
			_exit_warn_lbl.text = tr("MATCH_PAUSE_EXIT_WARN_TUTORIAL")
		elif _is_training:
			_exit_warn_lbl.text = tr("MATCH_PAUSE_EXIT_WARN_TRAINING")
		elif _match_mode == "tournament_bracket":
			_exit_warn_lbl.text = tr("MATCH_PAUSE_EXIT_WARN_TOURNAMENT")
		else:
			_exit_warn_lbl.text = tr("MATCH_PAUSE_EXIT_WARN_1V1")

	if _exit_confirm_btn != null:
		_exit_confirm_btn.text = (
			tr("MATCH_PAUSE_EXIT_CONFIRM_TUTORIAL") if _is_tutorial else tr("MATCH_PAUSE_EXIT_CONFIRM")
		)


func _on_shared_setting_changed(key: String, _value: Variant) -> void:
	if key == "input_preset" or key == "custom_bindings":
		_refresh_movelist_rows()


func _on_training_panel_pressed() -> void:
	close_immediate(true)
	training_panel_requested.emit()


func _on_tutorial_skip_pressed() -> void:
	close_immediate(true)
	tutorial_skip_requested.emit()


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
	var nav_btn: Control = _nav_buttons[_active_tab] if _active_tab < _nav_buttons.size() else null
	if _root != null and is_instance_valid(_root):
		_focus_scope.set_scroll_container(_get_active_scroll_container())
		_focus_scope.open(_root, nav_btn, nav_btn)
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
	_focus_scope.close(false)
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
	_sync_timescale_pause_state()
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").call("play_sfx", "relay_on")
	resumed.emit()


func _get_fighter_display_name(actor: FighterActor, fallback: String) -> String:
	if actor == null or not is_instance_valid(actor):
		return fallback
	return actor.fighter_id.replace("_", " ").to_upper()
