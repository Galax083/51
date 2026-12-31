class_name ArenaPauseModal
extends Control

## Pause-safe Dark Glass Industrial arena pause modal.
## Runs with PROCESS_MODE_WHEN_PAUSED over a frozen TournamentMatch arena.

signal resume_requested
signal movelist_requested
signal mode_action_requested
signal training_panel_requested
signal tutorial_skip_requested
signal return_to_hub_requested

var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _scrim: ColorRect = null
var _modal_panel: PanelContainer = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _mode_badge_lbl: Label = null

var _main_content: HBoxContainer = null
var _actions_hdr: Label = null
var _resume_btn: Button = null
var _movelist_btn: Button = null
var _training_panel_btn: Button = null
var _tutorial_skip_btn: Button = null
var _mode_action_btn: Button = null
var _return_btn: Button = null

var _forfeit_panel: PanelContainer = null
var _forfeit_lbl: Label = null
var _forfeit_cancel_btn: Button = null
var _forfeit_confirm_btn: Button = null

var _settings_hdr: Label = null
var _settings_scroll: ScrollContainer = null
var _lang_lbl: Label = null
var _locale_opt: OptionButton = null
var _audio_hdr: Label = null
var _access_hdr: Label = null
var _video_hdr: Label = null

var _settings_checks: Dictionary = {}
var _settings_check_keys: Dictionary = {}
var _settings_sliders: Dictionary = {}
var _settings_slider_labels: Dictionary = {}
var _settings_slider_value_labels: Dictionary = {}
var _preset_chk: CheckButton = null

var _is_training: bool = false
var _is_tutorial: bool = false
var _requires_forfeit_confirm: bool = false
var _forfeit_open: bool = false
var _refreshing_theme: bool = false


func _init() -> void:
	name = "ArenaPauseModal"
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	UiThemeFactory.apply_shared_theme(self)
	_build_ui()
	_connect_signals()
	_refresh_localized_texts()
	_sync_settings_from_state()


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


func _on_settings_changed() -> void:
	refresh_theme_and_settings()


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_localized_texts()
	_sync_settings_from_state()


func _build_ui() -> void:
	var hc: bool = UiThemeFactory.is_high_contrast()
	_scrim = ColorRect.new()
	_scrim.name = "PauseDimScrim"
	_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim.color = UiThemeFactory.COL_HC_BG if hc else Color(0.02, 0.032, 0.045, 0.78)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)

	var outer_margin := UiThemeFactory.make_margin(56, 28, 56, 28)
	outer_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(outer_margin)

	_modal_panel = PanelContainer.new()
	_modal_panel.name = "ArenaPauseGlassPanel"
	_modal_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var modal_sb: StyleBoxFlat = UiThemeFactory.make_dark_glass_panel_style(
		UiThemeFactory.COL_ACCENT, Color(0.038, 0.055, 0.078, 0.95), 2, 14, 28, 22
	)
	UiThemeFactory.apply_panel_style(_modal_panel, modal_sb)
	UiThemeFactory.attach_glass_blur_backdrop(_modal_panel, Color(0.028, 0.044, 0.064, 0.86), 3.0)
	UiThemeFactory.add_corner_brackets(_modal_panel, UiThemeFactory.COL_ACCENT, 20.0, 1.4)
	outer_margin.add_child(_modal_panel)

	var root_vbox := UiThemeFactory.make_vbox(14)
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_panel.add_child(root_vbox)

	# --- HEADER ---
	var header_row := UiThemeFactory.make_hbox(12)
	root_vbox.add_child(header_row)

	var title_col := UiThemeFactory.make_vbox(2)
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title_col)

	_title_lbl = Label.new()
	_title_lbl.name = "PauseModalTitle"
	_title_lbl.text = tr("ARENA_PAUSE_TITLE")
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(_title_lbl, 24, UiThemeFactory.COL_TEXT, 3)
	title_col.add_child(_title_lbl)

	_subtitle_lbl = UiThemeFactory.make_label(
		tr("ARENA_PAUSE_SUBTITLE"), "caption", UiThemeFactory.COL_DOSSIER, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	_subtitle_lbl.name = "PauseModalSubtitle"
	title_col.add_child(_subtitle_lbl)

	var badge_panel := PanelContainer.new()
	badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiThemeFactory.apply_panel_style(
		badge_panel, UiThemeFactory.make_capsule_chip_style(Color(0.05, 0.14, 0.11, 0.92), UiThemeFactory.COL_ACCENT)
	)
	_mode_badge_lbl = UiThemeFactory.make_label(
		tr("ARENA_PAUSE_BADGE_MATCH"), "caption", UiThemeFactory.COL_ACCENT, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	badge_panel.add_child(_mode_badge_lbl)
	header_row.add_child(badge_panel)

	root_vbox.add_child(_make_divider())

	# --- MAIN TWO-COLUMN BODY ---
	_main_content = UiThemeFactory.make_hbox(20)
	_main_content.name = "PauseMainContent"
	_main_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_main_content)

	# Left column: Primary Actions inside ScrollContainer (safe up to 2.0x text scale)
	var actions_scroll := ScrollContainer.new()
	actions_scroll.name = "PauseActionsScroll"
	actions_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	actions_scroll.size_flags_stretch_ratio = 0.42
	actions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	actions_scroll.follow_focus = true
	_main_content.add_child(actions_scroll)

	var actions_col := UiThemeFactory.make_vbox(10)
	actions_col.name = "PauseActionsColumn"
	actions_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_scroll.add_child(actions_col)

	_actions_hdr = UiThemeFactory.make_label(
		tr("ARENA_PAUSE_ACTIONS_HEADER"), "label", UiThemeFactory.COL_ACCENT, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	actions_col.add_child(_actions_hdr)

	_resume_btn = Button.new()
	_resume_btn.name = "ResumeButton"
	_resume_btn.text = tr("ARENA_PAUSE_BTN_RESUME")
	_resume_btn.custom_minimum_size = Vector2(0, 44)
	_resume_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_resume_btn.pressed.connect(_on_resume_pressed)
	_style_primary_button(_resume_btn, UiThemeFactory.COL_ACCENT)
	actions_col.add_child(_resume_btn)

	_movelist_btn = Button.new()
	_movelist_btn.name = "MovelistButton"
	_movelist_btn.text = tr("ARENA_PAUSE_BTN_MOVELIST")
	_movelist_btn.custom_minimum_size = Vector2(0, 40)
	_movelist_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_movelist_btn.pressed.connect(_on_movelist_pressed)
	actions_col.add_child(_movelist_btn)

	_training_panel_btn = Button.new()
	_training_panel_btn.name = "TrainingPanelButton"
	_training_panel_btn.text = tr("ARENA_PAUSE_BTN_TRAINING_PANEL")
	_training_panel_btn.custom_minimum_size = Vector2(0, 40)
	_training_panel_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_training_panel_btn.visible = false
	_training_panel_btn.pressed.connect(_on_training_panel_pressed)
	actions_col.add_child(_training_panel_btn)

	_tutorial_skip_btn = Button.new()
	_tutorial_skip_btn.name = "TutorialSkipLessonButton"
	_tutorial_skip_btn.text = tr("ARENA_PAUSE_BTN_TUTORIAL_SKIP")
	_tutorial_skip_btn.custom_minimum_size = Vector2(0, 40)
	_tutorial_skip_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_skip_btn.visible = false
	_tutorial_skip_btn.pressed.connect(_on_tutorial_skip_pressed)
	actions_col.add_child(_tutorial_skip_btn)

	_mode_action_btn = Button.new()
	_mode_action_btn.name = "ModeActionButton"
	_mode_action_btn.text = tr("ARENA_PAUSE_BTN_RESTART_MATCH")
	_mode_action_btn.custom_minimum_size = Vector2(0, 40)
	_mode_action_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_action_btn.pressed.connect(_on_mode_action_pressed)
	actions_col.add_child(_mode_action_btn)

	_return_btn = Button.new()
	_return_btn.name = "ReturnToHubButton"
	_return_btn.text = tr("ARENA_PAUSE_BTN_RETURN_TERMINAL")
	_return_btn.custom_minimum_size = Vector2(0, 42)
	_return_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_return_btn.pressed.connect(_on_return_pressed)
	actions_col.add_child(_return_btn)

	# Inline Forfeit Confirmation Panel (shown for tournament_bracket exits)
	_forfeit_panel = PanelContainer.new()
	_forfeit_panel.name = "ForfeitConfirmPanel"
	_forfeit_panel.visible = false
	UiThemeFactory.apply_panel_style(
		_forfeit_panel, UiThemeFactory.make_panel_style(UiThemeFactory.COL_DANGER, Color(0.14, 0.045, 0.06, 0.95), 2)
	)
	actions_col.add_child(_forfeit_panel)

	var forfeit_vb := UiThemeFactory.make_vbox(8)
	_forfeit_panel.add_child(forfeit_vb)

	_forfeit_lbl = UiThemeFactory.make_label(
		tr("ARENA_PAUSE_FORFEIT_PROMPT"), "caption", UiThemeFactory.COL_WARN, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	_forfeit_lbl.name = "ForfeitConfirmLabel"
	forfeit_vb.add_child(_forfeit_lbl)

	var forfeit_btns := UiThemeFactory.make_hbox(10)
	forfeit_vb.add_child(forfeit_btns)

	_forfeit_cancel_btn = Button.new()
	_forfeit_cancel_btn.name = "ForfeitCancelButton"
	_forfeit_cancel_btn.text = tr("ARENA_PAUSE_FORFEIT_CANCEL")
	_forfeit_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forfeit_cancel_btn.custom_minimum_size = Vector2(0, 38)
	_forfeit_cancel_btn.pressed.connect(_cancel_forfeit_confirmation)
	forfeit_btns.add_child(_forfeit_cancel_btn)

	_forfeit_confirm_btn = Button.new()
	_forfeit_confirm_btn.name = "ForfeitConfirmButton"
	_forfeit_confirm_btn.text = tr("ARENA_PAUSE_FORFEIT_CONFIRM")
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

	# Right column: Scrollable Settings (Language, Audio, Accessibility, Video/Gameplay)
	var settings_wrap := UiThemeFactory.make_vbox(8)
	settings_wrap.name = "PauseSettingsColumn"
	settings_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_wrap.size_flags_stretch_ratio = 0.58
	_main_content.add_child(settings_wrap)

	_settings_hdr = UiThemeFactory.make_label(
		tr("ARENA_PAUSE_SETTINGS_HEADER"), "label", UiThemeFactory.COL_CYAN, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	settings_wrap.add_child(_settings_hdr)

	_settings_scroll = ScrollContainer.new()
	_settings_scroll.name = "PauseSettingsScroll"
	_settings_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_settings_scroll.follow_focus = true
	settings_wrap.add_child(_settings_scroll)

	var settings_col := UiThemeFactory.make_vbox(8)
	settings_col.name = "PauseSettingsList"
	settings_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_scroll.add_child(settings_col)

	_settings_checks.clear()
	_settings_check_keys.clear()
	_settings_sliders.clear()
	_settings_slider_labels.clear()
	_settings_slider_value_labels.clear()

	# Language selector
	var lang_row := UiThemeFactory.make_hbox(12)
	lang_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_col.add_child(lang_row)

	_lang_lbl = UiThemeFactory.make_label(
		tr("SETTINGS_LANGUAGE"), "label", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	_lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_row.add_child(_lang_lbl)

	_locale_opt = OptionButton.new()
	_locale_opt.name = "SettingOption_locale"
	_locale_opt.custom_minimum_size = Vector2(200, 34)
	for i: int in range(GameState.LOCALE_OPTIONS.size()):
		var opt_entry: Dictionary = GameState.LOCALE_OPTIONS[i]
		_locale_opt.add_item(str(opt_entry["label"]), i)
	_locale_opt.item_selected.connect(_on_locale_selected)
	lang_row.add_child(_locale_opt)

	# Audio sliders
	_audio_hdr = UiThemeFactory.make_label(
		tr("SETTINGS_TAB_AUDIO"), "caption", UiThemeFactory.COL_CYAN, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	settings_col.add_child(_audio_hdr)

	_add_slider_row(settings_col, "master_volume", "SETTINGS_AUDIO_MASTER", 0.0, 1.0, 0.05)
	_add_slider_row(settings_col, "music_volume", "SETTINGS_AUDIO_MUSIC", 0.0, 1.0, 0.05)
	_add_slider_row(settings_col, "sfx_volume", "SETTINGS_AUDIO_SFX", 0.0, 1.0, 0.05)

	# Accessibility controls
	_access_hdr = UiThemeFactory.make_label(
		tr("SETTINGS_TAB_ACCESSIBILITY"), "caption", UiThemeFactory.COL_CYAN, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	settings_col.add_child(_access_hdr)

	_add_toggle_row(settings_col, "reduce_flash_enabled", "SETTINGS_ACCESS_REDUCE_FLASH")
	_add_slider_row(settings_col, "screen_shake_percent", "SETTINGS_ACCESS_SHAKE", 0.0, 1.0, 0.05)
	_add_toggle_row(settings_col, "high_contrast_enabled", "SETTINGS_ACCESS_HIGH_CONTRAST")
	_add_slider_row(
		settings_col,
		"ui_text_scale",
		"SETTINGS_ACCESS_UI_TEXT_SCALE",
		GameState.UI_TEXT_SCALE_MIN,
		GameState.UI_TEXT_SCALE_MAX,
		GameState.UI_TEXT_SCALE_STEP
	)
	_add_toggle_row(settings_col, "captions_enabled", "SETTINGS_ACCESS_CAPTIONS")

	# Video / Gameplay toggles
	_video_hdr = UiThemeFactory.make_label(
		tr("SETTINGS_TAB_VIDEO"), "caption", UiThemeFactory.COL_CYAN, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	settings_col.add_child(_video_hdr)

	var toggle_defs: Array[Dictionary] = [
		{"key": "auto_camera", "tr_key": "SETTINGS_AUTO_CAM_RECOMMENDED"},
		{"key": "bloom_enabled", "tr_key": "SETTINGS_BLOOM"},
		{"key": "ssao_enabled", "tr_key": "SETTINGS_SSAO_SHORT"},
		{"key": "volumetric_fog_enabled", "tr_key": "SETTINGS_VOLUMETRIC_FOG"},
		{"key": "outline_enabled", "tr_key": "SETTINGS_OUTLINE"},
		{"key": "gore_enabled", "tr_key": "SETTINGS_GORE"},
	]
	for td: Dictionary in toggle_defs:
		_add_toggle_row(settings_col, str(td["key"]), str(td["tr_key"]))

	_preset_chk = CheckButton.new()
	_preset_chk.name = "SettingToggle_input_preset"
	_preset_chk.text = tr("SETTINGS_KB_ONLY_PRESET")
	_preset_chk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preset_chk.toggled.connect(_on_input_preset_toggled)
	settings_col.add_child(_preset_chk)

	_configure_focus_neighbors()


func _add_toggle_row(parent: VBoxContainer, setting_key: String, tr_key: String) -> void:
	var chk := CheckButton.new()
	chk.name = "SettingToggle_%s" % setting_key
	chk.text = tr(tr_key)
	chk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chk.toggled.connect(_on_setting_toggled.bind(setting_key))
	parent.add_child(chk)
	_settings_checks[setting_key] = chk
	_settings_check_keys[setting_key] = tr_key


func _add_slider_row(
	parent: VBoxContainer, setting_key: String, tr_key: String, min_v: float, max_v: float, step_v: float
) -> void:
	var row := UiThemeFactory.make_hbox(10)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)

	var lbl := UiThemeFactory.make_label(
		tr(tr_key), "label", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.name = "SettingSlider_%s" % setting_key
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.custom_minimum_size = Vector2(180, 26)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(_on_slider_changed.bind(setting_key))
	row.add_child(sl)

	var val_lbl := UiThemeFactory.make_label(
		"100%", "caption", UiThemeFactory.COL_ACCENT, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	val_lbl.name = "SettingValue_%s" % setting_key
	val_lbl.custom_minimum_size = Vector2(56, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_lbl)

	_settings_sliders[setting_key] = sl
	_settings_slider_labels[setting_key] = {"label": lbl, "tr_key": tr_key}
	_settings_slider_value_labels[setting_key] = val_lbl


func _make_divider() -> ColorRect:
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	div.color = Color(1.0, 1.0, 1.0, 0.12)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div


func _style_primary_button(btn: Button, col: Color) -> void:
	UiThemeFactory.style_primary_action_button(btn, col)


func _configure_focus_neighbors() -> void:
	if _forfeit_cancel_btn != null and _forfeit_confirm_btn != null:
		_forfeit_cancel_btn.focus_neighbor_right = _forfeit_confirm_btn.get_path()
		_forfeit_cancel_btn.focus_neighbor_left = _forfeit_confirm_btn.get_path()
		_forfeit_confirm_btn.focus_neighbor_left = _forfeit_cancel_btn.get_path()
		_forfeit_confirm_btn.focus_neighbor_right = _forfeit_cancel_btn.get_path()


func _refresh_localized_texts() -> void:
	if _title_lbl != null:
		if _is_tutorial:
			_title_lbl.text = tr("ARENA_PAUSE_TITLE_TUTORIAL")
		elif _is_training:
			_title_lbl.text = tr("ARENA_PAUSE_TITLE_TRAINING")
		else:
			_title_lbl.text = tr("ARENA_PAUSE_TITLE")
	if _subtitle_lbl != null:
		_subtitle_lbl.text = tr("ARENA_PAUSE_SUBTITLE")
	if _mode_badge_lbl != null:
		if _is_tutorial:
			_mode_badge_lbl.text = tr("ARENA_PAUSE_BADGE_TUTORIAL")
		elif _is_training:
			_mode_badge_lbl.text = tr("ARENA_PAUSE_BADGE_TRAINING")
		elif _requires_forfeit_confirm:
			_mode_badge_lbl.text = tr("ARENA_PAUSE_BADGE_TOURNAMENT")
		else:
			_mode_badge_lbl.text = tr("ARENA_PAUSE_BADGE_MATCH")
	if _actions_hdr != null:
		_actions_hdr.text = tr("ARENA_PAUSE_ACTIONS_HEADER")
	if _resume_btn != null:
		_resume_btn.text = tr("ARENA_PAUSE_BTN_RESUME")
	if _movelist_btn != null:
		_movelist_btn.text = tr("ARENA_PAUSE_BTN_MOVELIST")
	if _training_panel_btn != null:
		_training_panel_btn.text = tr("ARENA_PAUSE_BTN_TRAINING_PANEL")
	if _tutorial_skip_btn != null:
		_tutorial_skip_btn.text = tr("ARENA_PAUSE_BTN_TUTORIAL_SKIP")
	if _mode_action_btn != null:
		if _is_tutorial:
			_mode_action_btn.text = tr("ARENA_PAUSE_BTN_RESTART_LESSON")
		elif _is_training:
			_mode_action_btn.text = tr("ARENA_PAUSE_BTN_RESET_TRAINING")
		else:
			_mode_action_btn.text = tr("ARENA_PAUSE_BTN_RESTART_MATCH")
	if _return_btn != null:
		if _is_tutorial:
			_return_btn.text = tr("ARENA_PAUSE_BTN_EXIT_TUTORIAL")
		elif _requires_forfeit_confirm:
			_return_btn.text = tr("ARENA_PAUSE_BTN_FORFEIT_TOURNAMENT")
		else:
			_return_btn.text = tr("ARENA_PAUSE_BTN_RETURN_TERMINAL")
	if _forfeit_lbl != null:
		_forfeit_lbl.text = tr("ARENA_PAUSE_FORFEIT_PROMPT")
	if _forfeit_cancel_btn != null:
		_forfeit_cancel_btn.text = tr("ARENA_PAUSE_FORFEIT_CANCEL")
	if _forfeit_confirm_btn != null:
		_forfeit_confirm_btn.text = tr("ARENA_PAUSE_FORFEIT_CONFIRM")
	if _settings_hdr != null:
		_settings_hdr.text = tr("ARENA_PAUSE_SETTINGS_HEADER")
	if _lang_lbl != null:
		_lang_lbl.text = tr("SETTINGS_LANGUAGE")
	if _audio_hdr != null:
		_audio_hdr.text = tr("SETTINGS_TAB_AUDIO")
	if _access_hdr != null:
		_access_hdr.text = tr("SETTINGS_TAB_ACCESSIBILITY")
	if _video_hdr != null:
		_video_hdr.text = tr("SETTINGS_TAB_VIDEO")
	for key_var: Variant in _settings_checks:
		var setting_key: String = str(key_var)
		var chk: CheckButton = _settings_checks[setting_key] as CheckButton
		var tr_key: String = str(_settings_check_keys.get(setting_key, ""))
		if chk != null and is_instance_valid(chk) and not tr_key.is_empty():
			chk.text = tr(tr_key)
	for key_var: Variant in _settings_slider_labels:
		var entry: Dictionary = _settings_slider_labels[key_var] as Dictionary
		var lbl: Label = entry.get("label", null) as Label
		var tr_key: String = str(entry.get("tr_key", ""))
		if lbl != null and is_instance_valid(lbl) and not tr_key.is_empty():
			lbl.text = tr(tr_key)
	if _preset_chk != null and is_instance_valid(_preset_chk):
		_preset_chk.text = tr("SETTINGS_KB_ONLY_PRESET")


func open_modal(is_training: bool, requires_forfeit_confirm: bool, is_tutorial: bool = false) -> void:
	_is_training = is_training
	_is_tutorial = is_tutorial
	_requires_forfeit_confirm = requires_forfeit_confirm
	_forfeit_open = false

	if _training_panel_btn != null:
		_training_panel_btn.visible = _is_training and not _is_tutorial
	if _tutorial_skip_btn != null:
		_tutorial_skip_btn.visible = _is_tutorial
	if _forfeit_panel != null:
		_forfeit_panel.visible = false
	if _main_content != null:
		_main_content.visible = true
	if _settings_scroll != null:
		_settings_scroll.scroll_vertical = 0

	_refresh_localized_texts()
	_sync_settings_from_state()
	visible = true
	_focus_scope.set_scroll_container(_settings_scroll)
	_focus_scope.open(self, _resume_btn, _resume_btn)
	UiFocusManager.safe_grab_focus(_resume_btn)


func close_modal() -> void:
	_forfeit_open = false
	if _forfeit_panel != null:
		_forfeit_panel.visible = false
	if _main_content != null:
		_main_content.visible = true
	visible = false
	_focus_scope.close(false)


func refresh_theme_and_settings() -> void:
	if _refreshing_theme:
		return
	_refreshing_theme = true
	var hc: bool = UiThemeFactory.is_high_contrast()
	UiThemeFactory.apply_shared_theme(self)
	UiThemeFactory.refresh_node_typography(self)
	if _scrim != null and is_instance_valid(_scrim):
		_scrim.color = UiThemeFactory.COL_HC_BG if hc else Color(0.02, 0.032, 0.045, 0.78)
	if _modal_panel != null and is_instance_valid(_modal_panel):
		var modal_sb: StyleBoxFlat = UiThemeFactory.make_dark_glass_panel_style(
			UiThemeFactory.COL_ACCENT, Color(0.038, 0.055, 0.078, 0.95), 2, 14, 28, 22
		)
		UiThemeFactory.apply_panel_style(_modal_panel, modal_sb)
	UiThemeFactory.refresh_node_high_contrast(self)
	_sync_settings_from_state()
	_refreshing_theme = false


func _sync_settings_from_state() -> void:
	if not has_node("/root/GameState"):
		return
	var gs: Node = get_node("/root/GameState")
	for key_var: Variant in _settings_checks:
		var setting_key: String = str(key_var)
		var chk: CheckButton = _settings_checks[setting_key] as CheckButton
		if chk != null and is_instance_valid(chk) and setting_key in gs:
			chk.set_pressed_no_signal(bool(gs.get(setting_key)))
	for key_var: Variant in _settings_sliders:
		var setting_key: String = str(key_var)
		var sl: HSlider = _settings_sliders[setting_key] as HSlider
		if sl != null and is_instance_valid(sl) and setting_key in gs:
			var val: float = float(gs.get(setting_key))
			sl.set_value_no_signal(val)
			var val_lbl: Label = _settings_slider_value_labels.get(setting_key, null) as Label
			if val_lbl != null and is_instance_valid(val_lbl):
				val_lbl.text = "%d%%" % int(roundf(val * 100.0))
	if _preset_chk != null and is_instance_valid(_preset_chk) and "input_preset" in gs:
		_preset_chk.set_pressed_no_signal(str(gs.get("input_preset")) == "keyboard_only")
	if _locale_opt != null and is_instance_valid(_locale_opt) and "locale" in gs:
		var current_loc: String = str(gs.get("locale"))
		var sel_idx: int = 0
		for i: int in range(GameState.LOCALE_OPTIONS.size()):
			if str(GameState.LOCALE_OPTIONS[i]["id"]) == current_loc:
				sel_idx = i
				break
		if _locale_opt.selected != sel_idx:
			_locale_opt.select(sel_idx)


func _on_setting_toggled(enabled: bool, setting_key: String) -> void:
	if has_node("/root/GameState"):
		get_node("/root/GameState").call("set_setting", setting_key, enabled)


func _on_slider_changed(val: float, setting_key: String) -> void:
	var val_lbl: Label = _settings_slider_value_labels.get(setting_key, null) as Label
	if val_lbl != null and is_instance_valid(val_lbl):
		val_lbl.text = "%d%%" % int(roundf(val * 100.0))
	if has_node("/root/GameState"):
		get_node("/root/GameState").call("set_setting", setting_key, val)


func _on_locale_selected(idx: int) -> void:
	if idx < 0 or idx >= GameState.LOCALE_OPTIONS.size():
		return
	var chosen_loc: String = str(GameState.LOCALE_OPTIONS[idx]["id"])
	if has_node("/root/GameState"):
		get_node("/root/GameState").call("set_locale", chosen_loc, true)
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").call("play_sfx", "ui_beep")


func _on_input_preset_toggled(keyboard_only: bool) -> void:
	if has_node("/root/GameState"):
		get_node("/root/GameState").call(
			"set_setting", "input_preset", "keyboard_only" if keyboard_only else "pc_primary"
		)


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _on_movelist_pressed() -> void:
	movelist_requested.emit()


func _on_mode_action_pressed() -> void:
	mode_action_requested.emit()


func _on_training_panel_pressed() -> void:
	training_panel_requested.emit()


func _on_tutorial_skip_pressed() -> void:
	tutorial_skip_requested.emit()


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


func is_forfeit_confirm_visible() -> bool:
	return _forfeit_open and _forfeit_panel != null and _forfeit_panel.visible


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _locale_opt != null and is_instance_valid(_locale_opt) and _locale_opt.get_popup().visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _forfeit_open:
			_cancel_forfeit_confirmation()
		else:
			resume_requested.emit()
		return
	if _focus_scope.handle_input(event, _settings_scroll):
		return
