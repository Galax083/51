class_name IdMeTerminalOverlay
extends Control

## Alpha 0.4 — Onboarding ID|Me (Account Slug) & Terminale Dossier Personale dell'Agente.
## Overlay modale Dark Glass Industrial costruito su UiThemeFactory.

signal onboarding_completed(slug_uid: String)
signal guest_quick_play_selected
signal overlay_closed

enum Mode { ONBOARDING, DOSSIER }

const BACKDROP_COLOR := Color(0.015, 0.02, 0.035, 0.88)
const RANDOM_TAG_POOL: Array[String] = [
	"FOX-07",
	"OWL-51",
	"SLUG-99",
	"RED-13",
	"HAWK-24",
	"TWIN-08",
	"GHOST-42",
	"PINE-19",
]
const DOSSIER_TABS: Array[Dictionary] = [
	{"id": "identity", "label": "IDME_TAB_IDENTITY"},
	{"id": "telemetry", "label": "IDME_TAB_TELEMETRY"},
	{"id": "archive", "label": "IDME_TAB_ARCHIVE"},
	{"id": "account", "label": "IDME_TAB_ACCOUNT"},
]
const BRACKET_KEYS: Array[int] = [4, 8, 12, 16]
const TELEMETRY_FILTERS: Array[Dictionary] = [
	{"id": "all", "label": "IDME_FILTER_ALL"},
	{"id": "versus", "label": "IDME_FILTER_VERSUS"},
	{"id": "tournament", "label": "IDME_FILTER_TOURNAMENT"},
]
const TAG_FORMAT_HINT: String = "Formato: 3–16 caratteri (lettere A-Z, numeri 0-9, -, _ o spazi)."
const TAG_RECOVERY_HINT: String = (
	"Inserisci da 3 a 16 caratteri usando solo lettere A-Z, numeri 0-9, "
	+ "trattino (-), underscore (_) o spazi, poi riprova."
)

var current_mode: Mode = Mode.DOSSIER

var _allow_cancel: bool = false
var _active_tab: String = "identity"
var _selected_avatar: String = ""
var _selected_fighter: String = ""
var _random_idx: int = 0
var _candidate_slug_uid: String = ""
var _pending_confirm_action: String = ""
var _pending_confirm_target: String = ""
var _pending_confirm_label: String = ""
var _show_backup_picker: bool = false

var _backdrop: ColorRect = null
var _center: CenterContainer = null
var _card: PanelContainer = null

# Riferimenti Onboarding
var _tag_input: LineEdit = null
var _onboarding_random_btn: Button = null
var _onboarding_cancel_btn: Button = null
var _tag_validation_lbl: Label = null
var _slug_preview_lbl: Label = null
var _onboarding_error_lbl: Label = null
var _onboarding_confirm_btn: Button = null
var _onboarding_guest_btn: Button = null
var _onboarding_avatar_btns: Dictionary = {}
var _onboarding_fighter_btns: Dictionary = {}

# Riferimenti Dossier
var _tab_buttons: Dictionary = {}
var _dossier_scroll: ScrollContainer = null
var _dossier_body: VBoxContainer = null
var _close_btn: Button = null
var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()

# Riferimenti Tab Telemetria
var _telemetry_filter: String = "all"
var _telemetry_fighter_filter: String = "all"
var _telemetry_filter_btns: Dictionary = {}
var _telemetry_fighter_filter_btns: Array[Button] = []
var _telemetry_focus_rows: Array[Control] = []
var _telemetry_row_action_groups: Array = []

# Riferimenti Tab Account
var _account_tag_input: LineEdit = null
var _account_apply_btn: Button = null
var _account_new_prof_btn: Button = null
var _account_switch_btns: Array[Button] = []
var _account_export_btn: Button = null
var _account_import_btn: Button = null
var _account_feedback_lbl: Label = null
var _account_avatar_btns: Dictionary = {}
var _account_fighter_btns: Dictionary = {}


func _ready() -> void:
	name = "IdMeTerminalOverlay"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiThemeFactory.apply_shared_theme(self)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb):
			gs.connect("settings_changed", cb)
	if has_node("/root/InputPromptManager"):
		var ipm: Node = get_node("/root/InputPromptManager")
		var cb_dev := Callable(self, "_on_input_device_changed")
		if ipm.has_signal("input_device_changed") and not ipm.is_connected("input_device_changed", cb_dev):
			ipm.connect("input_device_changed", cb_dev)
	visible = false
	set_process(false)
	set_physics_process(false)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_signal("locale_changed") and not gs.is_connected("locale_changed", _on_locale_changed):
			gs.connect("locale_changed", _on_locale_changed)


func _on_locale_changed(_new_locale: String) -> void:
	if not visible:
		return
	if current_mode == Mode.ONBOARDING:
		var saved_tag: String = _tag_input.text if _tag_input != null else "AGENT-01"
		_rebuild_onboarding_ui()
		if _tag_input != null:
			_tag_input.text = saved_tag
			_refresh_onboarding_tag_feedback(saved_tag)
	else:
		var saved_acc_tag: String = _account_tag_input.text if _account_tag_input != null else ""
		_rebuild_dossier_ui()
		if _active_tab == "account" and _account_tag_input != null and not saved_acc_tag.is_empty():
			_account_tag_input.text = saved_acc_tag


func _exit_tree() -> void:
	_focus_scope.close(false)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb):
			gs.disconnect("settings_changed", cb)
	if has_node("/root/InputPromptManager"):
		var ipm: Node = get_node("/root/InputPromptManager")
		var cb_dev := Callable(self, "_on_input_device_changed")
		if ipm.has_signal("input_device_changed") and ipm.is_connected("input_device_changed", cb_dev):
			ipm.disconnect("input_device_changed", cb_dev)


func _format_prompt(template: String) -> String:
	if has_node("/root/InputPromptManager"):
		return str(get_node("/root/InputPromptManager").call("format_tokens", template))
	return template


func _on_input_device_changed(_device_type: String) -> void:
	if _close_btn != null and is_instance_valid(_close_btn):
		_close_btn.text = _format_prompt(tr("UI_CLOSE_PAUSE"))
	if visible and current_mode == Mode.DOSSIER and _active_tab == "telemetry":
		_populate_dossier_tab()


func _on_settings_changed() -> void:
	UiThemeFactory.apply_shared_theme(self)
	UiThemeFactory.refresh_node_high_contrast(self)
	if visible:
		if current_mode == Mode.ONBOARDING:
			_rebuild_onboarding_ui()
		elif current_mode == Mode.DOSSIER:
			_rebuild_dossier_ui()


func get_candidate_slug_uid() -> String:
	return _candidate_slug_uid


func open_onboarding(allow_cancel: bool = false) -> void:
	current_mode = Mode.ONBOARDING
	_allow_cancel = allow_cancel
	_pending_confirm_action = ""
	_pending_confirm_target = ""
	_pending_confirm_label = ""
	_show_backup_picker = false
	_candidate_slug_uid = (
		GameState.generate_unique_slug_uid("AGENT") if has_node("/root/GameState") else "SLG-0000-0000"
	)
	_init_default_selections(false)
	_rebuild_onboarding_ui()
	visible = true
	_play_sfx("ui_select")
	_focus_scope.set_scroll_container(null)
	_focus_scope.open(
		self, _tag_input, _onboarding_confirm_btn, [], null, 0, Callable(self, "_handle_focus_scope_cancel")
	)


func open_dossier(initial_tab: String = "identity") -> void:
	current_mode = Mode.DOSSIER
	_allow_cancel = false
	_pending_confirm_action = ""
	_pending_confirm_target = ""
	_pending_confirm_label = ""
	_show_backup_picker = false
	_active_tab = _normalize_tab_id(initial_tab)
	_init_default_selections(true)
	_rebuild_dossier_ui()
	visible = true
	_play_sfx("ui_select")
	var tab_btn: Button = _tab_buttons.get(_active_tab, null) as Button
	_focus_scope.set_scroll_container(_dossier_scroll)
	_focus_scope.open(self, tab_btn, _close_btn, [], null, 0, Callable(self, "_handle_focus_scope_cancel"))


func close_terminal() -> void:
	if not visible:
		return
	visible = false
	_candidate_slug_uid = ""
	_pending_confirm_action = ""
	_pending_confirm_target = ""
	_pending_confirm_label = ""
	_show_backup_picker = false
	_clear_root_children()
	_focus_scope.close(true)
	_play_sfx("switch")
	overlay_closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _focus_scope.handle_input(event, _dossier_scroll):
		return


func _handle_focus_scope_cancel() -> void:
	if current_mode == Mode.DOSSIER:
		if not _pending_confirm_action.is_empty() or _show_backup_picker:
			_pending_confirm_action = ""
			_pending_confirm_target = ""
			_pending_confirm_label = ""
			_show_backup_picker = false
			_play_sfx("switch")
			_populate_dossier_tab()
		else:
			close_terminal()
	elif current_mode == Mode.ONBOARDING:
		if _allow_cancel:
			_on_onboarding_cancel_pressed()


func _init_default_selections(from_profile: bool) -> void:
	var avatars: Array = GameState.AGENT_AVATARS
	var default_av: String = str(avatars[0].get("id", "owl")) if not avatars.is_empty() else "owl"
	var fighters: Array = GameState.OFFICIAL_HUB_FIGHTERS
	var default_f: String = str(fighters[0]) if not fighters.is_empty() else "nastysean"
	if from_profile:
		var prof_av: String = str(GameState.agent_avatar)
		_selected_avatar = prof_av if not prof_av.is_empty() else default_av
		var prof_f: String = str(GameState.hub_fighter_id)
		_selected_fighter = prof_f if not prof_f.is_empty() else default_f
	else:
		_selected_avatar = default_av
		_selected_fighter = default_f


func _normalize_tab_id(tab_id: String) -> String:
	for tab_def: Dictionary in DOSSIER_TABS:
		if str(tab_def.get("id", "")) == tab_id:
			return tab_id
	return "identity"


func _clear_container_children(container: Node) -> void:
	if container == null:
		return
	var children: Array[Node] = container.get_children()
	for child: Node in children:
		container.remove_child(child)
		child.queue_free()


func _clear_root_children() -> void:
	_tag_input = null
	_onboarding_random_btn = null
	_onboarding_cancel_btn = null
	_tag_validation_lbl = null
	_slug_preview_lbl = null
	_onboarding_error_lbl = null
	_onboarding_confirm_btn = null
	_onboarding_guest_btn = null
	_onboarding_avatar_btns.clear()
	_onboarding_fighter_btns.clear()
	_tab_buttons.clear()
	_dossier_scroll = null
	_dossier_body = null
	_close_btn = null
	_account_tag_input = null
	_account_apply_btn = null
	_account_new_prof_btn = null
	_account_switch_btns.clear()
	_account_export_btn = null
	_account_feedback_lbl = null
	_account_avatar_btns.clear()
	_account_fighter_btns.clear()
	_backdrop = null
	_center = null
	_card = null
	_clear_container_children(self)


func _build_shell(card_min_size: Vector2) -> VBoxContainer:
	_clear_root_children()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.color = BACKDROP_COLOR
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_center = CenterContainer.new()
	_center.name = "CenterContainer"
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center)

	_card = UiThemeFactory.make_panel("glass", UiThemeFactory.COL_ACCENT)
	_card.name = "TerminalCard"
	_card.custom_minimum_size = card_min_size
	_center.add_child(_card)
	UiThemeFactory.attach_glass_blur_backdrop(_card)
	UiThemeFactory.add_corner_brackets(_card, UiThemeFactory.COL_ACCENT)

	var margin := UiThemeFactory.make_margin(14, 12, 14, 12)
	_card.add_child(margin)

	var root_vbox := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_MD)
	margin.add_child(root_vbox)
	return root_vbox


func _rebuild_onboarding_ui() -> void:
	var root_vbox: VBoxContainer = _build_shell(Vector2(700, 0))

	var title_lbl := Label.new()
	title_lbl.text = tr("IDME_ONBOARDING_TITLE")
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(title_lbl, 20, UiThemeFactory.COL_ACCENT, 4)
	root_vbox.add_child(title_lbl)

	var sub_lbl := UiThemeFactory.make_label(tr("IDME_ONBOARDING_SUBTITLE"), "label", UiThemeFactory.COL_MUTED)
	root_vbox.add_child(sub_lbl)

	root_vbox.add_child(_make_section_divider())

	# Tag Investigatore
	var tag_header := UiThemeFactory.make_label(
		tr("IDME_FIELD_INVESTIGATOR_TAG"), "caption", UiThemeFactory.COL_DOSSIER
	)
	root_vbox.add_child(tag_header)

	var tag_hint_lbl := UiThemeFactory.make_label(TAG_FORMAT_HINT, "caption", UiThemeFactory.COL_MUTED)
	tag_hint_lbl.name = "OnboardingTagFormatHint"
	root_vbox.add_child(tag_hint_lbl)

	var tag_row := UiThemeFactory.make_hbox(8)
	root_vbox.add_child(tag_row)

	_tag_input = LineEdit.new()
	_tag_input.name = "OnboardingTagInput"
	_tag_input.placeholder_text = tr("IDME_TAG_PLACEHOLDER")
	_tag_input.max_length = 16
	_tag_input.text = "AGENT-01"
	_tag_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tag_input.text_changed.connect(_on_onboarding_tag_changed)
	_tag_input.text_submitted.connect(_on_onboarding_tag_submitted)
	UiThemeFactory.set_accessible_label(_tag_input, "Tag investigatore", TAG_FORMAT_HINT)
	tag_row.add_child(_tag_input)

	_onboarding_random_btn = Button.new()
	_onboarding_random_btn.name = "OnboardingRandomBtn"
	_onboarding_random_btn.text = tr("IDME_BTN_RANDOM")
	_onboarding_random_btn.pressed.connect(_on_random_tag_pressed)
	UiThemeFactory.set_accessible_label(
		_onboarding_random_btn,
		"Genera tag investigatore casuale",
		"Compila il campo tag con un identificativo predefinito casuale",
		"Genera un tag investigatore casuale"
	)
	tag_row.add_child(_onboarding_random_btn)

	_tag_validation_lbl = Label.new()
	_tag_validation_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_tag_validation_lbl)
	UiThemeFactory.set_accessibility_live(_tag_validation_lbl, AccessibilityServer.LIVE_POLITE)
	root_vbox.add_child(_tag_validation_lbl)

	# Badge / Avatar Investigativo
	var av_header := UiThemeFactory.make_label(tr("IDME_FIELD_AVATAR_BADGE"), "caption", UiThemeFactory.COL_DOSSIER)
	root_vbox.add_child(av_header)

	_onboarding_avatar_btns = _build_avatar_selector(
		root_vbox, _selected_avatar, "AvatarBtn_", _on_onboarding_avatar_selected, av_header
	)

	# Fighter Preferito in Hub
	var f_header := UiThemeFactory.make_label(tr("IDME_FIELD_HUB_FIGHTER"), "caption", UiThemeFactory.COL_DOSSIER)
	root_vbox.add_child(f_header)

	_onboarding_fighter_btns = _build_fighter_selector(
		root_vbox, _selected_fighter, "HubFighterBtn_", _on_onboarding_fighter_selected, f_header
	)

	# Anteprima Codice Univoco
	var preview_panel := UiThemeFactory.make_panel("card", UiThemeFactory.COL_CYAN)
	root_vbox.add_child(preview_panel)

	_slug_preview_lbl = Label.new()
	_slug_preview_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slug_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(_slug_preview_lbl, 15, UiThemeFactory.COL_CYAN, 3)
	preview_panel.add_child(_slug_preview_lbl)

	_onboarding_error_lbl = UiThemeFactory.make_label("", "label", UiThemeFactory.COL_DANGER)
	_onboarding_error_lbl.visible = false
	_onboarding_error_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.set_accessibility_live(_onboarding_error_lbl, AccessibilityServer.LIVE_ASSERTIVE)
	root_vbox.add_child(_onboarding_error_lbl)

	UiThemeFactory.link_labeled_by(_tag_input, [tag_header])
	UiThemeFactory.link_described_by(_tag_input, [tag_hint_lbl, _tag_validation_lbl, _onboarding_error_lbl])

	# Bottoni Azione
	var action_row := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
	root_vbox.add_child(action_row)

	var is_registered: bool = has_node("/root/GameState") and GameState.profile_registered
	if _allow_cancel and is_registered:
		_onboarding_guest_btn = null
		_onboarding_cancel_btn = Button.new()
		_onboarding_cancel_btn.name = "OnboardingCancelBtn"
		_onboarding_cancel_btn.text = tr("UI_CANCEL")
		_onboarding_cancel_btn.pressed.connect(_on_onboarding_cancel_pressed)
		action_row.add_child(_onboarding_cancel_btn)
	else:
		_onboarding_cancel_btn = null
		_onboarding_guest_btn = UiThemeFactory.make_button(
			tr("IDME_BTN_CONTINUE_GUEST") if _allow_cancel else tr("IDME_BTN_GUEST_QUICK_PLAY"), "cyan"
		)
		_onboarding_guest_btn.name = "OnboardingGuestBtn"
		_onboarding_guest_btn.pressed.connect(_on_onboarding_guest_pressed)
		action_row.add_child(_onboarding_guest_btn)

	_onboarding_confirm_btn = UiThemeFactory.make_button(tr("IDME_BTN_CREATE_ACCOUNT"), "primary")
	_onboarding_confirm_btn.name = "OnboardingConfirmBtn"
	_onboarding_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_onboarding_confirm_btn.pressed.connect(_on_onboarding_confirm_pressed)
	action_row.add_child(_onboarding_confirm_btn)

	_refresh_onboarding_tag_feedback(_tag_input.text)
	_wire_onboarding_focus_neighbors()


func _rebuild_dossier_ui() -> void:
	var root_vbox: VBoxContainer = _build_shell(Vector2(880, 560))

	# Header
	var header_row := UiThemeFactory.make_hbox(12)
	root_vbox.add_child(header_row)

	var title_lbl := Label.new()
	title_lbl.text = tr("IDME_DOSSIER_TITLE")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	UiThemeFactory.style_outlined_label(title_lbl, 20, UiThemeFactory.COL_ACCENT, 4)
	header_row.add_child(title_lbl)

	_close_btn = Button.new()
	_close_btn.name = "IdMeCloseBtn"
	_close_btn.text = _format_prompt(tr("UI_CLOSE_PAUSE"))
	_close_btn.pressed.connect(close_terminal)
	header_row.add_child(_close_btn)

	# Tab Bar
	var tab_bar := UiThemeFactory.make_hbox(8)
	root_vbox.add_child(tab_bar)

	_tab_buttons.clear()
	for tab_def: Dictionary in DOSSIER_TABS:
		var tab_id: String = str(tab_def.get("id", ""))
		var tab_btn := Button.new()
		tab_btn.name = "IdMeTab_" + tab_id
		tab_btn.text = tr(str(tab_def.get("label", tab_id.to_upper())))
		tab_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_btn.clip_text = true
		tab_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tab_btn.pressed.connect(_on_dossier_tab_pressed.bind(tab_id))
		tab_bar.add_child(tab_btn)
		_tab_buttons[tab_id] = tab_btn

	root_vbox.add_child(_make_section_divider())

	# Scrollable Body
	_dossier_scroll = ScrollContainer.new()
	_dossier_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dossier_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dossier_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dossier_scroll.follow_focus = true
	root_vbox.add_child(_dossier_scroll)

	_dossier_body = UiThemeFactory.make_vbox(UiThemeFactory.SPACE_MD)
	_dossier_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dossier_scroll.add_child(_dossier_body)

	_refresh_dossier_tabs_highlight()
	_populate_dossier_tab()


func _refresh_dossier_tabs_highlight() -> void:
	for tab_id_v: Variant in _tab_buttons.keys():
		var tab_id: String = str(tab_id_v)
		var btn: Button = _tab_buttons[tab_id] as Button
		if btn == null:
			continue
		var is_active: bool = tab_id == _active_tab
		_apply_selection_button_style(btn, is_active, UiThemeFactory.COL_ACCENT)


func _populate_dossier_tab() -> void:
	if _dossier_body == null:
		return
	_account_tag_input = null
	_account_apply_btn = null
	_account_new_prof_btn = null
	_account_switch_btns.clear()
	_account_export_btn = null
	_account_feedback_lbl = null
	_account_avatar_btns.clear()
	_account_fighter_btns.clear()
	_telemetry_filter_btns.clear()
	_telemetry_fighter_filter_btns.clear()
	_telemetry_focus_rows.clear()
	_telemetry_row_action_groups.clear()
	_clear_container_children(_dossier_body)

	match _active_tab:
		"identity":
			_build_tab_identity(_dossier_body)
		"telemetry":
			_build_tab_telemetry(_dossier_body)
		"archive":
			_build_tab_archive(_dossier_body)
		"account":
			_build_tab_account(_dossier_body)
		_:
			_build_tab_identity(_dossier_body)
	_wire_dossier_focus_neighbors()


func _build_tab_identity(parent: VBoxContainer) -> void:
	var av_info: Dictionary = _find_avatar_info(str(GameState.agent_avatar))
	var av_glyph: String = str(av_info.get("glyph", "[ID]"))
	var av_label: String = str(av_info.get("label", str(GameState.agent_avatar)))
	var hub_fid: String = str(GameState.hub_fighter_id)
	var hub_f_name: String = _get_fighter_display_name(hub_fid)
	var rank_str: String = str(GameState.compute_investigator_rank())
	var reg_utc: String = str(GameState.registered_at_utc)
	if reg_utc.is_empty():
		reg_utc = tr("COMMON_NA")

	# Card intestazione agente
	var hero := UiThemeFactory.make_panel("card", UiThemeFactory.COL_ACCENT)
	parent.add_child(hero)

	var hero_row := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_LG)
	hero.add_child(hero_row)

	hero_row.add_child(UiThemeFactory.make_portrait_badge(hub_fid, UiThemeFactory.COL_ACCENT, Vector2(64, 64)))

	var hero_info := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_XS)
	hero_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_row.add_child(hero_info)

	var tag_lbl := Label.new()
	tag_lbl.text = "%s  %s" % [av_glyph, str(GameState.agent_tag)]
	UiThemeFactory.style_outlined_label(tag_lbl, 22, UiThemeFactory.COL_TEXT, 4)
	hero_info.add_child(tag_lbl)

	var uid_lbl := UiThemeFactory.make_label("SLUG UID: %s" % str(GameState.slug_uid), "label", UiThemeFactory.COL_CYAN)
	hero_info.add_child(uid_lbl)

	hero_row.add_child(UiThemeFactory.make_status_pill(rank_str, UiThemeFactory.COL_WARN))

	# Griglia dettagli identità
	var grid := UiThemeFactory.make_grid(2, UiThemeFactory.SPACE_MD, 8)
	parent.add_child(grid)

	grid.add_child(
		_make_stat_tile(tr("IDME_FIELD_INVESTIGATOR_TAG"), str(GameState.agent_tag), UiThemeFactory.COL_ACCENT)
	)
	grid.add_child(
		_make_stat_tile(tr("IDME_FIELD_SLUG_ACCOUNT_CODE"), str(GameState.slug_uid), UiThemeFactory.COL_CYAN)
	)
	grid.add_child(
		_make_stat_tile(
			tr("IDME_FIELD_AVATAR_BADGE_SHORT"), "%s  %s" % [av_glyph, av_label], UiThemeFactory.COL_DOSSIER
		)
	)
	grid.add_child(_make_stat_tile(tr("IDME_FIELD_INVESTIGATOR_RANK"), rank_str, UiThemeFactory.COL_WARN))
	grid.add_child(_make_stat_tile(tr("IDME_FIELD_REGISTERED_UTC"), reg_utc, UiThemeFactory.COL_MUTED))
	grid.add_child(_make_stat_tile(tr("IDME_FIELD_ACTIVE_HUB_FIGHTER"), hub_f_name, UiThemeFactory.COL_ACCENT))

	parent.add_child(UiThemeFactory.make_status_pill(tr("IDME_LOCAL_MODE_PILL"), UiThemeFactory.COL_CYAN))


func _build_tab_telemetry(parent: VBoxContainer) -> void:
	var played: int = int(GameState.matches_played)
	var won: int = int(GameState.matches_won)
	var winrate: float = (float(won) / float(played) * 100.0) if played > 0 else 0.0
	var primary_fid: String = str(GameState.get_primary_fighter())
	var primary_name: String = _get_fighter_display_name(primary_fid) if not primary_fid.is_empty() else tr("COMMON_NA")

	var grid := UiThemeFactory.make_grid(2, 10, 8)
	parent.add_child(grid)

	grid.add_child(
		_make_stat_tile(
			tr("IDME_STAT_VERSUS_MATCHES"),
			tr("IDME_STAT_VERSUS_VALUE") % [won, played, winrate],
			UiThemeFactory.COL_ACCENT
		)
	)
	grid.add_child(_make_stat_tile(tr("IDME_STAT_PRIMARY_FIGHTER"), primary_name, UiThemeFactory.COL_CYAN))
	grid.add_child(
		_make_stat_tile(
			tr("IDME_STAT_MAX_COMBO"),
			tr("IDME_STAT_MAX_COMBO_VALUE") % [int(GameState.max_combo), int(GameState.max_combo_damage)],
			UiThemeFactory.COL_WARN
		)
	)
	grid.add_child(
		_make_stat_tile(
			_format_prompt("%s {SUBSTITUTION}" % tr("IDME_STAT_JANKIE_SUB")),
			tr("IDME_STAT_JANKIE_SUB_VALUE") % [int(GameState.jankie_links_total), int(GameState.substitutions_total)],
			UiThemeFactory.COL_DANGER
		)
	)

	var trials_done: int = GameState.get_total_trials_completed_count()
	parent.add_child(
		_make_stat_tile(
			tr("IDME_STAT_COMBO_TRIALS"), tr("IDME_STAT_COMBO_TRIALS_VALUE") % trials_done, UiThemeFactory.COL_CYAN
		)
	)

	# Bracket Tornei
	var bracket_panel := UiThemeFactory.make_panel("card", UiThemeFactory.COL_WARN)
	parent.add_child(bracket_panel)

	var b_vbox := UiThemeFactory.make_vbox(8)
	bracket_panel.add_child(b_vbox)

	var b_title := UiThemeFactory.make_label(
		tr("IDME_BRACKET_WINS_TITLE") % int(GameState.tournament_wins), "label", UiThemeFactory.COL_WARN
	)
	b_vbox.add_child(b_title)

	var b_grid := UiThemeFactory.make_grid(4, 8, 8)
	b_vbox.add_child(b_grid)

	var wins_dict: Dictionary = GameState.tournament_wins_by_bracket
	for b_size: int in BRACKET_KEYS:
		var count: int = int(wins_dict.get(str(b_size), wins_dict.get(b_size, 0)))
		b_grid.add_child(
			_make_stat_tile(tr("IDME_BRACKET_FMT") % b_size, tr("IDME_WINS_FMT") % count, UiThemeFactory.COL_WARN)
		)

	_build_fighter_records_section(parent)
	_build_match_history_section(parent)


func _make_compact_pill(text: String, color: Color) -> PanelContainer:
	var pill: PanelContainer = UiThemeFactory.make_status_pill(text, color)
	if pill.get_child_count() > 0:
		var lbl: Label = pill.get_child(0) as Label
		if lbl != null:
			lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	return pill


func _build_fighter_records_section(parent: VBoxContainer) -> void:
	var panel: PanelContainer = UiThemeFactory.make_panel("card", UiThemeFactory.COL_CYAN)
	panel.name = "IdMeFighterRecordsPanel"
	parent.add_child(panel)

	var vbox: VBoxContainer = UiThemeFactory.make_vbox(8)
	panel.add_child(vbox)

	var title_lbl: Label = UiThemeFactory.make_label(tr("IDME_FIGHTER_RECORDS_TITLE"), "label", UiThemeFactory.COL_CYAN)
	title_lbl.name = "IdMeFighterRecordsTitle"
	vbox.add_child(title_lbl)

	var records: Array[Dictionary] = GameState.get_sorted_fighter_records()
	if records.is_empty():
		var empty_lbl: Label = UiThemeFactory.make_label(
			tr("IDME_FIGHTER_RECORDS_EMPTY"), "caption", UiThemeFactory.COL_MUTED
		)
		empty_lbl.name = "IdMeFighterRecordsEmpty"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(empty_lbl)
		return

	# Intestazione colonne
	var hdr_row: HBoxContainer = UiThemeFactory.make_hbox(8)
	vbox.add_child(hdr_row)
	hdr_row.add_child(_make_table_cell(tr("IDME_COL_FIGHTER"), "caption", UiThemeFactory.COL_MUTED, 0, true))
	hdr_row.add_child(_make_table_cell(tr("IDME_COL_WL"), "caption", UiThemeFactory.COL_MUTED, 130, false))
	hdr_row.add_child(_make_table_cell(tr("IDME_COL_WINRATE"), "caption", UiThemeFactory.COL_MUTED, 84, false))
	hdr_row.add_child(_make_table_cell(tr("IDME_COL_MAX_COMBO"), "caption", UiThemeFactory.COL_MUTED, 96, false))
	hdr_row.add_child(_make_table_cell(tr("IDME_COL_MAX_DMG"), "caption", UiThemeFactory.COL_MUTED, 96, false))
	vbox.add_child(_make_section_divider())

	for idx: int in range(records.size()):
		var rec: Dictionary = records[idx]
		var fid: String = str(rec.get("fighter_id", ""))
		var f_name: String = _get_fighter_display_name(fid)
		var f_played: int = int(rec.get("played", 0))
		var f_won: int = int(rec.get("won", 0))
		var f_lost: int = int(rec.get("lost", 0))
		var f_wr: int = int(roundf(float(rec.get("win_rate", 0.0))))
		var f_combo: int = int(rec.get("max_combo", 0))
		var f_dmg: int = int(rec.get("max_damage_dealt", 0))
		var wr_col: Color = UiThemeFactory.COL_ACCENT if f_wr >= 50 else UiThemeFactory.COL_DANGER

		var row: HBoxContainer = UiThemeFactory.make_hbox(8)
		row.name = "FighterRecordRow_%d" % idx
		vbox.add_child(row)

		row.add_child(_make_table_cell(f_name, "label", UiThemeFactory.COL_TEXT, 0, true))
		row.add_child(
			_make_table_cell(
				tr("IDME_FIGHTER_WL_FMT") % [f_won, f_lost, f_played], "caption", UiThemeFactory.COL_DOSSIER, 130, false
			)
		)
		row.add_child(_make_table_cell(tr("IDME_FIGHTER_WINRATE_FMT") % f_wr, "label", wr_col, 84, false))
		row.add_child(
			_make_table_cell(tr("IDME_COMBO_HIT_FMT") % f_combo, "caption", UiThemeFactory.COL_WARN, 96, false)
		)
		row.add_child(_make_table_cell(tr("IDME_DMG_HP_FMT") % f_dmg, "caption", UiThemeFactory.COL_CYAN, 96, false))


func _make_table_cell(text: String, role: String, color: Color, min_width: int, expand_horizontal: bool) -> Label:
	var lbl: Label = UiThemeFactory.make_label(text, role, color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if expand_horizontal:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		lbl.custom_minimum_size = Vector2(float(min_width), 0.0)
	return lbl


func _format_match_mode_label(mode_str: String, p2_is_local: bool) -> String:
	var clean: String = mode_str.strip_edges().to_lower()
	if clean == "tournament_bracket" or clean == "tournament":
		return tr("IDME_MODE_TOURNAMENT")
	if p2_is_local:
		return tr("IDME_MODE_VERSUS_P2")
	return tr("IDME_MODE_VERSUS_CPU")


func _build_match_history_section(parent: VBoxContainer) -> void:
	var panel: PanelContainer = UiThemeFactory.make_panel("card", UiThemeFactory.COL_ACCENT)
	panel.name = "IdMeMatchHistoryPanel"
	parent.add_child(panel)

	var vbox: VBoxContainer = UiThemeFactory.make_vbox(8)
	panel.add_child(vbox)

	var all_count: int = GameState.match_history.size()
	var fighters_in_history: Array[String] = MatchReplayLibrary.get_match_history_fighters(GameState)
	if _telemetry_fighter_filter != "all" and not fighters_in_history.has(_telemetry_fighter_filter):
		_telemetry_fighter_filter = "all"
	var filtered: Array[Dictionary] = GameState.get_recent_match_history(_telemetry_filter, _telemetry_fighter_filter)

	var hdr_row: HBoxContainer = UiThemeFactory.make_hbox(8)
	vbox.add_child(hdr_row)

	var title_lbl: Label = UiThemeFactory.make_label(tr("IDME_MATCH_HISTORY_TITLE"), "label", UiThemeFactory.COL_ACCENT)
	title_lbl.name = "IdMeMatchHistoryTitle"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(title_lbl)

	var count_pill: PanelContainer = _make_compact_pill(
		tr("IDME_MATCH_HISTORY_COUNT_FMT") % [filtered.size(), all_count], UiThemeFactory.COL_CYAN
	)
	count_pill.name = "IdMeMatchHistoryCountPill"
	hdr_row.add_child(count_pill)

	# Barra filtri modalità (All / Versus / Tournament)
	var filter_row: HBoxContainer = UiThemeFactory.make_hbox(8)
	filter_row.name = "IdMeTelemetryFilterRow"
	vbox.add_child(filter_row)

	_telemetry_filter_btns.clear()
	for f_def: Dictionary in TELEMETRY_FILTERS:
		var fid: String = str(f_def.get("id", "all"))
		var f_btn := Button.new()
		f_btn.name = "IdMeTelemetryFilter_" + fid
		f_btn.text = tr(str(f_def.get("label", fid.to_upper())))
		f_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f_btn.clip_text = true
		f_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		f_btn.pressed.connect(_on_telemetry_filter_pressed.bind(fid))
		UiThemeFactory.set_accessible_label(f_btn, "%s: %s" % [tr("IDME_MATCH_HISTORY_TITLE"), f_btn.text])
		_apply_selection_button_style(f_btn, fid == _telemetry_filter, UiThemeFactory.COL_CYAN)
		filter_row.add_child(f_btn)
		_telemetry_filter_btns[fid] = f_btn

	# Barra filtri fighter (All Fighters + fighter presenti nella cronologia)
	_telemetry_fighter_filter_btns.clear()
	if not fighters_in_history.is_empty():
		var fighter_filter_row: GridContainer = UiThemeFactory.make_grid(4, 6, 6)
		fighter_filter_row.name = "IdMeTelemetryFighterFilterRow"
		vbox.add_child(fighter_filter_row)

		var all_f_btn := Button.new()
		all_f_btn.name = "IdMeTelemetryFighterFilter_all"
		all_f_btn.text = tr("IDME_FILTER_FIGHTER_ALL")
		all_f_btn.pressed.connect(_on_telemetry_fighter_filter_pressed.bind("all"))
		UiThemeFactory.set_accessible_label(all_f_btn, "%s: %s" % [tr("IDME_COL_FIGHTER"), all_f_btn.text])
		_apply_selection_button_style(all_f_btn, _telemetry_fighter_filter == "all", UiThemeFactory.COL_DOSSIER)
		fighter_filter_row.add_child(all_f_btn)
		_telemetry_fighter_filter_btns.append(all_f_btn)

		for hist_fid: String in fighters_in_history:
			var ff_btn := Button.new()
			ff_btn.name = "IdMeTelemetryFighterFilter_" + hist_fid
			ff_btn.text = _get_fighter_display_name(hist_fid)
			ff_btn.pressed.connect(_on_telemetry_fighter_filter_pressed.bind(hist_fid))
			UiThemeFactory.set_accessible_label(ff_btn, "%s: %s" % [tr("IDME_COL_FIGHTER"), ff_btn.text])
			_apply_selection_button_style(ff_btn, _telemetry_fighter_filter == hist_fid, UiThemeFactory.COL_DOSSIER)
			fighter_filter_row.add_child(ff_btn)
			_telemetry_fighter_filter_btns.append(ff_btn)

	if filtered.is_empty():
		var empty_key: String = "IDME_MATCH_HISTORY_EMPTY" if all_count == 0 else "IDME_MATCH_HISTORY_FILTER_EMPTY"
		var empty_lbl: Label = UiThemeFactory.make_label(tr(empty_key), "caption", UiThemeFactory.COL_MUTED)
		empty_lbl.name = "IdMeMatchHistoryEmpty"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(empty_lbl)
		return

	var list_box: VBoxContainer = UiThemeFactory.make_vbox(6)
	list_box.name = "IdMeMatchHistoryList"
	vbox.add_child(list_box)

	for idx: int in range(filtered.size()):
		var entry: Dictionary = filtered[idx]
		var match_id: String = str(entry.get("match_id", "")).strip_edges()
		var is_fav: bool = bool(entry.get("is_favorite", false))
		var replay_status: String = MatchReplayLibrary.get_replay_status(GameState, entry)
		var entry_ver: String = str(entry.get("build_version", "")).strip_edges()
		var p1_won: bool = bool(entry.get("p1_won", false))
		var outcome_col: Color = UiThemeFactory.COL_ACCENT if p1_won else UiThemeFactory.COL_DANGER
		var outcome_txt: String = tr("IDME_OUTCOME_WIN") if p1_won else tr("IDME_OUTCOME_LOSS")
		var p1_name: String = _get_fighter_display_name(str(entry.get("player_id", "")))
		var p2_name: String = _get_fighter_display_name(str(entry.get("opponent_id", "")))
		var mode_txt: String = _format_match_mode_label(
			str(entry.get("mode", "match")), bool(entry.get("p2_is_local", false))
		)
		var score_txt: String = (
			tr("IDME_MATCH_SCORE_FMT") % [int(entry.get("p1_rounds", 0)), int(entry.get("p2_rounds", 0))]
		)
		var meta_txt: String = (
			tr("IDME_MATCH_META_FMT")
			% [
				int(entry.get("best_of", 3)),
				int(entry.get("p1_max_combo", 0)),
				int(entry.get("p1_damage_dealt", 0)),
				int(entry.get("duration_sec", 0)),
			]
		)

		var row_card: PanelContainer = UiThemeFactory.make_panel("card", outcome_col)
		row_card.name = "MatchHistoryRow_%d" % idx
		row_card.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.set_accessible_label(
			row_card,
			(
				"%s %s %s %s %s"
				% [outcome_txt, tr("IDME_MATCH_VS_FMT") % [p1_name, p2_name], mode_txt, score_txt, meta_txt]
			)
		)
		list_box.add_child(row_card)
		_telemetry_focus_rows.append(row_card)

		var row_vbox: VBoxContainer = UiThemeFactory.make_vbox(4)
		row_card.add_child(row_vbox)

		var top_line: HBoxContainer = UiThemeFactory.make_hbox(8)
		row_vbox.add_child(top_line)

		top_line.add_child(_make_compact_pill(outcome_txt, outcome_col))

		var matchup_lbl: Label = UiThemeFactory.make_label(
			tr("IDME_MATCH_VS_FMT") % [p1_name, p2_name], "label", UiThemeFactory.COL_TEXT
		)
		matchup_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		matchup_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		matchup_lbl.clip_text = true
		matchup_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		top_line.add_child(matchup_lbl)

		top_line.add_child(_make_compact_pill(mode_txt, UiThemeFactory.COL_CYAN))

		var score_lbl: Label = UiThemeFactory.make_label(score_txt, "label", outcome_col.lightened(0.2))
		score_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		top_line.add_child(score_lbl)

		var meta_lbl: Label = UiThemeFactory.make_label(meta_txt, "caption", UiThemeFactory.COL_MUTED)
		meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row_vbox.add_child(meta_lbl)

		var actions_row: HBoxContainer = UiThemeFactory.make_hbox(8)
		actions_row.name = "MatchHistoryActions_%d" % idx
		row_vbox.add_child(actions_row)

		var row_focus_group: Array[Control] = []
		if not match_id.is_empty():
			var fav_btn := Button.new()
			fav_btn.name = "MatchFavoriteBtn_%d" % idx
			fav_btn.text = (("★ %s" % tr("IDME_REPLAY_FAVORITED")) if is_fav else ("☆ %s" % tr("IDME_REPLAY_FAVORITE")))
			fav_btn.pressed.connect(_on_match_favorite_toggled.bind(match_id))
			UiThemeFactory.set_accessible_label(fav_btn, fav_btn.text)
			_apply_selection_button_style(fav_btn, is_fav, UiThemeFactory.COL_WARN)
			actions_row.add_child(fav_btn)
			row_focus_group.append(fav_btn)

		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions_row.add_child(spacer)

		if replay_status == "ready":
			var watch_btn: Button = UiThemeFactory.make_button("▶ %s" % tr("IDME_REPLAY_WATCH"), "cyan")
			watch_btn.name = "MatchWatchReplayBtn_%d" % idx
			watch_btn.pressed.connect(_on_watch_replay_pressed.bind(entry))
			UiThemeFactory.set_accessible_label(watch_btn, tr("IDME_REPLAY_WATCH"))
			actions_row.add_child(watch_btn)
			row_focus_group.append(watch_btn)
		elif replay_status == "incompatible":
			var ver_display: String = entry_ver if not entry_ver.is_empty() else tr("COMMON_NA")
			var incompat_pill: PanelContainer = _make_compact_pill(
				tr("IDME_REPLAY_INCOMPATIBLE_FMT") % ver_display, UiThemeFactory.COL_DANGER
			)
			incompat_pill.name = "MatchIncompatibleBadge_%d" % idx
			actions_row.add_child(incompat_pill)

			var watch_disabled_btn := Button.new()
			watch_disabled_btn.name = "MatchWatchReplayBtn_%d" % idx
			watch_disabled_btn.text = "▶ %s" % tr("IDME_REPLAY_WATCH")
			watch_disabled_btn.disabled = true
			watch_disabled_btn.tooltip_text = tr("IDME_REPLAY_INCOMPATIBLE_TOOLTIP")
			UiThemeFactory.set_accessible_label(
				watch_disabled_btn, "%s (%s)" % [tr("IDME_REPLAY_WATCH"), tr("IDME_REPLAY_INCOMPATIBLE_TOOLTIP")]
			)
			actions_row.add_child(watch_disabled_btn)
		else:
			var missing_pill: PanelContainer = _make_compact_pill(
				tr("IDME_REPLAY_UNAVAILABLE"), UiThemeFactory.COL_MUTED
			)
			missing_pill.name = "MatchReplayMissingBadge_%d" % idx
			actions_row.add_child(missing_pill)

		if row_focus_group.is_empty():
			row_focus_group.append(row_card)
		_telemetry_row_action_groups.append(row_focus_group)


func _on_telemetry_filter_pressed(filter_id: String) -> void:
	if _telemetry_filter == filter_id:
		return
	_telemetry_filter = filter_id
	_play_sfx("ui_beep")
	_populate_dossier_tab()
	var target_btn: Control = _telemetry_filter_btns.get(filter_id, null) as Control
	if target_btn != null and is_instance_valid(target_btn):
		UiFocusManager.grab_focus_deferred(target_btn)


func _on_telemetry_fighter_filter_pressed(fighter_id: String) -> void:
	if _telemetry_fighter_filter == fighter_id:
		return
	_telemetry_fighter_filter = fighter_id
	_play_sfx("ui_beep")
	_populate_dossier_tab()
	var target_name: String = "IdMeTelemetryFighterFilter_" + fighter_id
	var target_btn: Control = find_child(target_name, true, false) as Control
	if target_btn != null and is_instance_valid(target_btn):
		UiFocusManager.grab_focus_deferred(target_btn)


func _on_match_favorite_toggled(match_id: String) -> void:
	MatchReplayLibrary.toggle_match_favorite(GameState, match_id)
	_play_sfx("ui_select")
	_populate_dossier_tab()


func _on_watch_replay_pressed(entry: Dictionary) -> void:
	launch_match_replay(entry)


func launch_match_replay(entry: Dictionary) -> bool:
	if MatchReplayLibrary.get_replay_status(GameState, entry) != "ready":
		_play_sfx("glitch")
		return false
	var rf: String = str(entry.get("replay_file", "")).strip_edges()
	var replay_path: String = MatchReplayLibrary.get_replay_file_path(GameState, rf)
	if replay_path.is_empty() or not FileAccess.file_exists(replay_path):
		_play_sfx("glitch")
		return false
	GameState.pending_match = {
		"mode": "replay",
		"replay_path": replay_path,
		"return_overlay": "id_me_telemetry",
		"player_id": str(entry.get("player_id", GameState.hub_fighter_id)),
		"form_id": str(entry.get("form_id", "")),
		"opponent_id": str(entry.get("opponent_id", "sonny_sawjer")),
		"opponent_form_id": str(entry.get("opponent_form_id", "")),
		"arena_id": str(entry.get("arena_id", "owl_cave_arena")),
		"best_of": int(entry.get("best_of", 3)),
	}
	close_terminal()
	var arena_scene: String = "res://scenes/tournament/tournament_arena.tscn"
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("go_to_scene_async", arena_scene, true)
	elif get_tree() != null:
		get_tree().change_scene_to_file(arena_scene)
	return true


func _build_tab_archive(parent: VBoxContainer) -> void:
	var bunker_cnt: int = GameState.bunker_files_examined.size()
	var cert_cnt: int = GameState.training_combos_certified.size()
	var unlocked_cnt: int = GameState.unlocked_combos.size()
	var dossiers_cnt: int = GameState.dossiers_found.size()
	var dossiers_total: int = GameDatabase.DOSSIERS.size()
	var evidence_cnt: int = GameState.evidence_collected.size()
	var trophies_cnt: int = GameState.trophies_unlocked.size()
	var trophies_total: int = GameDatabase.TROPHIES.size()

	var grid := UiThemeFactory.make_grid(2, UiThemeFactory.SPACE_MD, UiThemeFactory.SPACE_MD)
	parent.add_child(grid)

	grid.add_child(
		_make_progress_tile(
			tr("IDME_ARCHIVE_BUNKER_FILES"),
			tr("IDME_ARCHIVE_EXAMINED_FMT") % bunker_cnt,
			float(bunker_cnt) / 7.0,
			UiThemeFactory.COL_CYAN
		)
	)
	grid.add_child(
		_make_progress_tile(
			tr("IDME_ARCHIVE_FBI_DOSSIERS"),
			tr("IDME_ARCHIVE_FOUND_FMT") % [dossiers_cnt, dossiers_total],
			float(dossiers_cnt) / maxf(1.0, float(dossiers_total)),
			UiThemeFactory.COL_ACCENT
		)
	)
	grid.add_child(
		_make_progress_tile(
			tr("IDME_ARCHIVE_TROPHIES"),
			tr("IDME_ARCHIVE_UNLOCKED_FMT") % [trophies_cnt, trophies_total],
			float(trophies_cnt) / maxf(1.0, float(trophies_total)),
			UiThemeFactory.COL_WARN
		)
	)
	grid.add_child(
		_make_stat_tile(
			tr("IDME_ARCHIVE_EVIDENCE"), tr("IDME_ARCHIVE_EVIDENCE_FMT") % evidence_cnt, UiThemeFactory.COL_DOSSIER
		)
	)

	parent.add_child(
		_make_stat_tile(
			tr("IDME_ARCHIVE_TRAINING_ARSENAL"),
			tr("IDME_ARCHIVE_TRAINING_FMT") % [cert_cnt, unlocked_cnt],
			UiThemeFactory.COL_ACCENT
		)
	)


func _build_tab_account(parent: VBoxContainer) -> void:
	# Modifica live identità
	var edit_panel := UiThemeFactory.make_panel("card", UiThemeFactory.COL_ACCENT)
	parent.add_child(edit_panel)

	var edit_vbox := UiThemeFactory.make_vbox(8)
	edit_panel.add_child(edit_vbox)

	var sec1 := UiThemeFactory.make_label(tr("IDME_ACCOUNT_EDIT_TITLE"), "label", UiThemeFactory.COL_ACCENT)
	edit_vbox.add_child(sec1)

	var acc_tag_lbl := UiThemeFactory.make_label("TAG INVESTIGATORE", "caption", UiThemeFactory.COL_DOSSIER)
	acc_tag_lbl.name = "AccountTagLabel"
	edit_vbox.add_child(acc_tag_lbl)

	var acc_tag_hint_lbl := UiThemeFactory.make_label(TAG_FORMAT_HINT, "caption", UiThemeFactory.COL_MUTED)
	acc_tag_hint_lbl.name = "AccountTagFormatHint"
	edit_vbox.add_child(acc_tag_hint_lbl)

	var tag_row := UiThemeFactory.make_hbox(8)
	edit_vbox.add_child(tag_row)

	_account_tag_input = LineEdit.new()
	_account_tag_input.name = "AccountTagInput"
	_account_tag_input.placeholder_text = "ES. AGENT-47"
	_account_tag_input.max_length = 16
	_account_tag_input.text = str(GameState.agent_tag)
	_account_tag_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.set_accessible_label(_account_tag_input, "Tag investigatore", TAG_FORMAT_HINT)
	tag_row.add_child(_account_tag_input)

	_account_apply_btn = Button.new()
	_account_apply_btn.name = "AccountApplyBtn"
	_account_apply_btn.text = tr("IDME_BTN_APPLY_CHANGES")
	_account_apply_btn.pressed.connect(_on_account_apply_pressed)
	tag_row.add_child(_account_apply_btn)

	var acc_av_lbl := UiThemeFactory.make_label("BADGE / AVATAR INVESTIGATIVO", "caption", UiThemeFactory.COL_DOSSIER)
	acc_av_lbl.name = "AccountAvatarLabel"
	edit_vbox.add_child(acc_av_lbl)

	_account_avatar_btns = _build_avatar_selector(
		edit_vbox, _selected_avatar, "AccountAvatarBtn_", _on_account_avatar_selected, acc_av_lbl
	)

	var acc_f_lbl := UiThemeFactory.make_label("FIGHTER PREFERITO IN HUB", "caption", UiThemeFactory.COL_DOSSIER)
	acc_f_lbl.name = "AccountFighterLabel"
	edit_vbox.add_child(acc_f_lbl)

	_account_fighter_btns = _build_fighter_selector(
		edit_vbox, _selected_fighter, "AccountHubFighterBtn_", _on_account_fighter_selected, acc_f_lbl
	)

	_account_feedback_lbl = Label.new()
	_account_feedback_lbl.visible = false
	_account_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_account_feedback_lbl)
	UiThemeFactory.set_accessibility_live(_account_feedback_lbl, AccessibilityServer.LIVE_POLITE)
	edit_vbox.add_child(_account_feedback_lbl)

	UiThemeFactory.link_labeled_by(_account_tag_input, [acc_tag_lbl])
	UiThemeFactory.link_described_by(_account_tag_input, [acc_tag_hint_lbl, _account_feedback_lbl])

	# Profili Locali Multipli
	var prof_panel := UiThemeFactory.make_panel("card", UiThemeFactory.COL_DOSSIER)
	parent.add_child(prof_panel)

	var prof_vbox := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_SM)
	prof_panel.add_child(prof_vbox)

	var prof_header := HBoxContainer.new()
	prof_vbox.add_child(prof_header)

	var prof_lbl := UiThemeFactory.make_label(tr("IDME_ACCOUNT_PROFILES_TITLE"), "label", UiThemeFactory.COL_DOSSIER)
	prof_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prof_header.add_child(prof_lbl)

	_account_new_prof_btn = Button.new()
	_account_new_prof_btn.name = "AccountNewProfileBtn"
	_account_new_prof_btn.text = tr("IDME_BTN_NEW_PROFILE")
	_account_new_prof_btn.pressed.connect(_on_new_profile_pressed)
	prof_header.add_child(_account_new_prof_btn)

	var active_uid: String = str(GameState.slug_uid)
	var profiles: Array = GameState.list_profiles()
	for prof_v: Variant in profiles:
		if not (prof_v is Dictionary):
			continue
		var p: Dictionary = prof_v
		var uid: String = str(p.get("slug_uid", ""))
		var p_tag: String = str(p.get("agent_tag", "AGENT"))
		var p_av: Dictionary = _find_avatar_info(str(p.get("agent_avatar", p.get("avatar_id", ""))))
		var is_cur: bool = uid == active_uid

		var row := UiThemeFactory.make_hbox(8)
		prof_vbox.add_child(row)

		var info_lbl := UiThemeFactory.make_label(
			"%s  %s  •  %s" % [str(p_av.get("glyph", "[ID]")), p_tag, uid],
			"label",
			UiThemeFactory.COL_ACCENT if is_cur else UiThemeFactory.COL_TEXT
		)
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info_lbl)

		if is_cur:
			row.add_child(UiThemeFactory.make_status_pill(tr("IDME_STATUS_ACTIVE"), UiThemeFactory.COL_ACCENT))
		else:
			var switch_btn := Button.new()
			switch_btn.name = "SwitchProfileBtn_" + uid
			switch_btn.text = tr("IDME_BTN_ACTIVATE")
			switch_btn.pressed.connect(_on_request_switch_profile.bind(uid, p_tag))
			row.add_child(switch_btn)
			_account_switch_btns.append(switch_btn)

			var delete_btn := UiThemeFactory.make_button(tr("IDME_BTN_DELETE"), "danger")
			delete_btn.name = "DeleteProfileBtn_" + uid
			delete_btn.pressed.connect(_on_request_delete_profile.bind(uid, p_tag))
			row.add_child(delete_btn)

	# Conferma Azione Profilo (Cambio / Eliminazione / Ripristino)
	if not _pending_confirm_action.is_empty():
		var confirm_col: Color = (
			UiThemeFactory.COL_DANGER if _pending_confirm_action == "delete" else UiThemeFactory.COL_WARN
		)
		var confirm_panel := UiThemeFactory.make_styled_panel(
			UiThemeFactory.make_panel_style(confirm_col, Color(0.08, 0.06, 0.08, 0.94), 2)
		)
		confirm_panel.name = "AccountConfirmPanel"
		parent.add_child(confirm_panel)

		var c_vbox := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_SM)
		confirm_panel.add_child(c_vbox)

		var confirm_msg: String = ""
		if _pending_confirm_action == "switch":
			confirm_msg = tr("IDME_CONFIRM_SWITCH_FMT") % _pending_confirm_label
		elif _pending_confirm_action == "delete":
			confirm_msg = tr("IDME_CONFIRM_DELETE_FMT") % _pending_confirm_label
		else:
			confirm_msg = tr("IDME_CONFIRM_IMPORT_FMT") % _pending_confirm_label
		var c_lbl := UiThemeFactory.make_label(confirm_msg, "label", UiThemeFactory.COL_TEXT, 0.0, true)
		c_vbox.add_child(c_lbl)

		var c_row := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
		c_vbox.add_child(c_row)

		var ok_text: String = tr("IDME_BTN_CONFIRM_IMPORT")
		if _pending_confirm_action == "switch":
			ok_text = tr("IDME_BTN_CONFIRM_SWITCH")
		elif _pending_confirm_action == "delete":
			ok_text = tr("IDME_BTN_CONFIRM_DELETE")
		var ok_btn := UiThemeFactory.make_button(ok_text, "danger" if _pending_confirm_action == "delete" else "warn")
		ok_btn.name = "AccountConfirmActionBtn"
		ok_btn.pressed.connect(_on_confirm_account_action_pressed)
		c_row.add_child(ok_btn)

		var cancel_btn := Button.new()
		cancel_btn.name = "AccountCancelActionBtn"
		cancel_btn.text = tr("UI_CANCEL")
		cancel_btn.pressed.connect(_on_cancel_account_action_pressed)
		c_row.add_child(cancel_btn)

	# Backup & Ripristino
	var diag_row := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
	parent.add_child(diag_row)

	_account_export_btn = Button.new()
	_account_export_btn.name = "ExportBackupBtn"
	_account_export_btn.text = tr("IDME_BTN_EXPORT_BACKUP")
	_account_export_btn.pressed.connect(_on_export_backup_pressed)
	diag_row.add_child(_account_export_btn)

	_account_import_btn = Button.new()
	_account_import_btn.name = "ImportBackupBtn"
	_account_import_btn.text = tr("IDME_BTN_IMPORT_BACKUP")
	_account_import_btn.pressed.connect(_on_toggle_backup_picker_pressed)
	diag_row.add_child(_account_import_btn)

	var diag_text: String = tr("IDME_DIAG_LOCAL_PROTECTED")
	var diag_pill := UiThemeFactory.make_status_pill(diag_text, UiThemeFactory.COL_CYAN)
	diag_pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diag_row.add_child(diag_pill)

	if _show_backup_picker:
		var bkp_panel := PanelContainer.new()
		bkp_panel.name = "AccountBackupPickerPanel"
		UiThemeFactory.apply_panel_style(
			bkp_panel, UiThemeFactory.make_panel_style(UiThemeFactory.COL_CYAN, UiThemeFactory.COL_PANEL_ALT, 1)
		)
		parent.add_child(bkp_panel)

		var b_vbox := UiThemeFactory.make_vbox(6)
		bkp_panel.add_child(b_vbox)

		var b_hdr := UiThemeFactory.make_label(
			tr("IDME_BACKUPS_HEADER"), "caption", UiThemeFactory.COL_CYAN, UiThemeFactory.MAX_TEXT_SCALE, false
		)
		b_vbox.add_child(b_hdr)

		var backups: Array[Dictionary] = GameState.list_profile_backups()
		if backups.is_empty():
			var empty_lbl := UiThemeFactory.make_label(tr("IDME_BACKUPS_EMPTY"), "caption", UiThemeFactory.COL_MUTED)
			b_vbox.add_child(empty_lbl)
		else:
			for b_idx: int in range(backups.size()):
				var b_entry: Dictionary = backups[b_idx]
				var b_row := UiThemeFactory.make_hbox(8)
				b_vbox.add_child(b_row)

				var b_lbl := Label.new()
				b_lbl.text = str(b_entry.get("display_label", tr("IDME_BACKUP_LOCAL_FALLBACK")))
				b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				UiThemeFactory.apply_label(b_lbl)
				b_row.add_child(b_lbl)

				var restore_btn := Button.new()
				restore_btn.name = "RestoreBackupBtn_%d" % b_idx
				restore_btn.text = tr("IDME_BTN_RESTORE")
				restore_btn.pressed.connect(
					_on_request_import_backup.bind(
						str(b_entry.get("path", "")),
						str(b_entry.get("display_label", tr("IDME_BACKUP_LOCAL_FALLBACK")))
					)
				)
				b_row.add_child(restore_btn)


func _build_avatar_selector(
	parent: Control, selected_id: String, name_prefix: String, on_select: Callable, section_label: Label = null
) -> Dictionary:
	var grid := UiThemeFactory.make_grid(6, UiThemeFactory.SPACE_SM, UiThemeFactory.SPACE_SM)
	parent.add_child(grid)

	var btn_map: Dictionary = {}
	var avatars: Array = GameState.AGENT_AVATARS
	for av_v: Variant in avatars:
		if not (av_v is Dictionary):
			continue
		var av: Dictionary = av_v
		var av_id: String = str(av.get("id", ""))
		var glyph: String = str(av.get("glyph", "[ID]"))
		var lbl_text: String = str(av.get("label", av_id.to_upper()))
		var btn := Button.new()
		btn.name = name_prefix + av_id
		btn.text = "%s\n%s" % [glyph, lbl_text]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 48)
		btn.pressed.connect(on_select.bind(av_id))
		UiThemeFactory.set_accessible_label(btn, "Badge avatar %s" % lbl_text)
		grid.add_child(btn)
		if section_label != null:
			UiThemeFactory.link_labeled_by(btn, [section_label])
		btn_map[av_id] = btn

	_refresh_selector_highlight(btn_map, selected_id, UiThemeFactory.COL_ACCENT)
	return btn_map


func _build_fighter_selector(
	parent: Control, selected_id: String, name_prefix: String, on_select: Callable, section_label: Label = null
) -> Dictionary:
	var grid := UiThemeFactory.make_grid(4, UiThemeFactory.SPACE_SM, UiThemeFactory.SPACE_SM)
	parent.add_child(grid)

	var btn_map: Dictionary = {}
	var fighters: Array = GameState.OFFICIAL_HUB_FIGHTERS
	for fid_v: Variant in fighters:
		var fid: String = str(fid_v)
		var btn := Button.new()
		btn.name = name_prefix + fid
		btn.text = _get_fighter_display_name(fid)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 38)
		btn.pressed.connect(on_select.bind(fid))
		UiThemeFactory.set_accessible_label(btn, "Fighter preferito in Hub: %s" % btn.text)
		grid.add_child(btn)
		if section_label != null:
			UiThemeFactory.link_labeled_by(btn, [section_label])
		btn_map[fid] = btn

	_refresh_selector_highlight(btn_map, selected_id, UiThemeFactory.COL_CYAN)
	return btn_map


func _refresh_selector_highlight(btn_map: Dictionary, selected_id: String, accent: Color) -> void:
	for key_v: Variant in btn_map.keys():
		var key: String = str(key_v)
		var btn: Button = btn_map[key] as Button
		if btn == null:
			continue
		_apply_selection_button_style(btn, key == selected_id, accent)


func _apply_selection_button_style(btn: Button, is_selected: bool, accent: Color) -> void:
	if is_selected:
		UiThemeFactory.style_button(btn, "custom", accent, 2, Color(accent.r, accent.g, accent.b, 0.30))
		var active_col: Color = accent.lightened(0.35)
		UiThemeFactory.set_text_color(btn, active_col)
		UiThemeFactory.apply_toggle_button_state(
			btn,
			true,
			btn.get_theme_stylebox("normal") if btn.has_theme_stylebox_override("normal") else null,
			active_col
		)
	else:
		UiThemeFactory.apply_toggle_button_state(btn, false)


func _make_section_divider() -> ColorRect:
	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = Color(1.0, 1.0, 1.0, 0.14)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div


func _make_stat_tile(title: String, value: String, accent: Color) -> PanelContainer:
	var panel := UiThemeFactory.make_panel("card", accent)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vbox := UiThemeFactory.make_vbox(3)
	panel.add_child(vbox)

	var t_lbl := UiThemeFactory.make_label(title, "caption", UiThemeFactory.COL_MUTED)
	vbox.add_child(t_lbl)

	var v_lbl := Label.new()
	v_lbl.text = value
	v_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(v_lbl, 15, accent.lightened(0.18), 3)
	vbox.add_child(v_lbl)
	return panel


func _make_progress_tile(title: String, subtitle: String, ratio: float, accent: Color) -> PanelContainer:
	var panel := UiThemeFactory.make_panel("card", accent)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vbox := UiThemeFactory.make_vbox(5)
	panel.add_child(vbox)

	var t_lbl := UiThemeFactory.make_label(title, "caption", UiThemeFactory.COL_MUTED)
	vbox.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = subtitle
	s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(s_lbl, 15, accent.lightened(0.18), 3)
	vbox.add_child(s_lbl)

	var bar := UiThemeFactory.SegmentedBar.new(12, accent, Vector2(160, 12))
	bar.ratio = ratio
	bar.set_accessible_value(title, subtitle)
	vbox.add_child(bar)
	return panel


func _get_fighter_display_name(fid: String) -> String:
	var data: Dictionary = GameDatabase.get_character(fid)
	return str(data.get("name", fid))


func _find_avatar_info(av_id: String) -> Dictionary:
	for av_v: Variant in GameState.AGENT_AVATARS:
		if av_v is Dictionary:
			var av: Dictionary = av_v
			if str(av.get("id", "")) == av_id:
				return av
	return {"id": av_id, "glyph": "[ID]", "label": av_id.to_upper()}


func _validate_tag_dict(raw_tag: String) -> Dictionary:
	var res: Variant = GameState.validate_agent_tag(raw_tag)
	if res is Dictionary:
		return res
	if res is bool:
		var ok_b: bool = bool(res)
		return {"ok": ok_b, "error": "" if ok_b else ("%s %s" % [tr("IDME_ERR_INVALID_TAG"), TAG_RECOVERY_HINT])}
	if res is String:
		var err_s: String = str(res)
		return {"ok": err_s.is_empty(), "error": err_s}
	return {"ok": false, "error": "%s %s" % [tr("IDME_ERR_INVALID_TAG"), TAG_RECOVERY_HINT]}


func _format_error_with_recovery(raw_error: String, fallback_msg: String) -> String:
	var clean: String = raw_error.strip_edges()
	if (
		clean.is_empty()
		or clean == "Errore"
		or clean == tr("COMMON_ERROR")
		or clean == "Errore aggiornamento identità"
		or clean == tr("IDME_ERR_UPDATE_IDENTITY")
	):
		return fallback_msg
	var lower: String = clean.to_lower()
	if lower.contains("riprova") or lower.contains("inserisci") or lower.contains("verifica"):
		return clean
	return "%s %s" % [clean, TAG_RECOVERY_HINT]


func _refresh_onboarding_tag_feedback(raw_tag: String) -> void:
	var val_res: Dictionary = _validate_tag_dict(raw_tag)
	var is_ok: bool = bool(val_res.get("ok", false))
	if _tag_validation_lbl != null:
		if is_ok:
			_tag_validation_lbl.text = tr("IDME_TAG_VALID_READY")
			UiThemeFactory.set_text_color(_tag_validation_lbl, UiThemeFactory.COL_ACCENT)
		else:
			var raw_err: String = str(val_res.get("error", ""))
			_tag_validation_lbl.text = _format_error_with_recovery(
				raw_err, "%s %s" % [tr("IDME_ERR_INVALID_TAG"), TAG_RECOVERY_HINT]
			)
			UiThemeFactory.set_text_color(_tag_validation_lbl, UiThemeFactory.COL_DANGER)
	if _slug_preview_lbl != null:
		if _candidate_slug_uid.is_empty() and has_node("/root/GameState"):
			_candidate_slug_uid = GameState.generate_unique_slug_uid("AGENT")
		_slug_preview_lbl.text = tr("IDME_SLUG_PREVIEW_FMT") % _candidate_slug_uid


func _set_account_feedback(text: String, color: Color, is_error: bool = false) -> void:
	if _account_feedback_lbl == null:
		return
	UiThemeFactory.set_accessibility_live(
		_account_feedback_lbl, AccessibilityServer.LIVE_ASSERTIVE if is_error else AccessibilityServer.LIVE_POLITE
	)
	_account_feedback_lbl.text = text
	UiThemeFactory.set_text_color(_account_feedback_lbl, color)
	_account_feedback_lbl.visible = true


func _play_sfx(sfx_name: String) -> void:
	if has_node("/root/AudioManager"):
		AudioManager.play_sfx(sfx_name)


# --- Callbacks Onboarding ---


func _on_onboarding_tag_changed(new_text: String) -> void:
	_refresh_onboarding_tag_feedback(new_text)


func _on_onboarding_tag_submitted(_text: String) -> void:
	_on_onboarding_confirm_pressed()


func _on_random_tag_pressed() -> void:
	_random_idx = (_random_idx + 1) % RANDOM_TAG_POOL.size()
	var tag: String = RANDOM_TAG_POOL[_random_idx]
	if _tag_input != null:
		_tag_input.text = tag
		_refresh_onboarding_tag_feedback(tag)
	_play_sfx("ui_beep")


func _on_onboarding_avatar_selected(av_id: String) -> void:
	_selected_avatar = av_id
	_refresh_selector_highlight(_onboarding_avatar_btns, _selected_avatar, UiThemeFactory.COL_ACCENT)
	_play_sfx("ui_beep")


func _on_onboarding_fighter_selected(fid: String) -> void:
	_selected_fighter = fid
	_refresh_selector_highlight(_onboarding_fighter_btns, _selected_fighter, UiThemeFactory.COL_CYAN)
	_play_sfx("ui_beep")


func _on_onboarding_cancel_pressed() -> void:
	_play_sfx("switch")
	if has_node("/root/GameState") and GameState.profile_registered:
		open_dossier("account")
	else:
		close_terminal()


func _on_onboarding_guest_pressed() -> void:
	if has_node("/root/GameState"):
		GameState.start_guest_session(_selected_fighter)
	visible = false
	_clear_root_children()
	_focus_scope.close(true)
	_play_sfx("switch")
	guest_quick_play_selected.emit()
	overlay_closed.emit()


func _on_onboarding_confirm_pressed() -> void:
	var tag: String = _tag_input.text if _tag_input != null else ""
	var res: Variant = GameState.create_profile(tag, _selected_avatar, _selected_fighter, _candidate_slug_uid)
	if res is Dictionary and bool(res.get("ok", false)):
		var uid: String = str(res.get("slug_uid", ""))
		_candidate_slug_uid = ""
		visible = false
		_clear_root_children()
		_focus_scope.close(true)
		_play_sfx("relay_on")
		onboarding_completed.emit(uid)
	else:
		var raw_err: String = str(res.get("error", "")) if res is Dictionary else ""
		var err_msg: String = _format_error_with_recovery(
			raw_err, "Impossibile creare il profilo. " + TAG_RECOVERY_HINT
		)
		if _onboarding_error_lbl != null:
			_onboarding_error_lbl.text = err_msg
			_onboarding_error_lbl.visible = true
		_play_sfx("glitch")


# --- Callbacks Dossier ---


func _on_dossier_tab_pressed(tab_id: String) -> void:
	var normalized: String = _normalize_tab_id(tab_id)
	if normalized == _active_tab:
		_refresh_dossier_tabs_highlight()
		return
	_active_tab = normalized
	_play_sfx("ui_beep")
	_refresh_dossier_tabs_highlight()
	_populate_dossier_tab()


func _on_account_avatar_selected(av_id: String) -> void:
	_selected_avatar = av_id
	_refresh_selector_highlight(_account_avatar_btns, _selected_avatar, UiThemeFactory.COL_ACCENT)
	_play_sfx("ui_beep")


func _on_account_fighter_selected(fid: String) -> void:
	_selected_fighter = fid
	_refresh_selector_highlight(_account_fighter_btns, _selected_fighter, UiThemeFactory.COL_CYAN)
	_play_sfx("ui_beep")


func _on_account_apply_pressed() -> void:
	var new_tag: String = _account_tag_input.text if _account_tag_input != null else str(GameState.agent_tag)
	var res: Variant = GameState.update_profile_identity(new_tag, _selected_avatar, _selected_fighter)
	var ok: bool = false
	var raw_err: String = ""
	if res is Dictionary:
		ok = bool(res.get("ok", false))
		raw_err = str(res.get("error", ""))
	elif res is bool:
		ok = bool(res)
	if ok:
		_play_sfx("dossier")
		_populate_dossier_tab()
		_set_account_feedback(tr("IDME_IDENTITY_UPDATED"), UiThemeFactory.COL_ACCENT, false)
		var fallback_ctrl: Control = (
			_account_tag_input if _account_tag_input != null else (_tab_buttons.get(_active_tab, null) as Control)
		)
		UiFocusManager.grab_focus_deferred(fallback_ctrl)
	else:
		_play_sfx("glitch")
		var err_msg: String = _format_error_with_recovery(
			raw_err, "Impossibile aggiornare l'identità. " + TAG_RECOVERY_HINT
		)
		_set_account_feedback(err_msg, UiThemeFactory.COL_DANGER, true)


func _on_request_switch_profile(uid: String, profile_tag: String) -> void:
	_pending_confirm_action = "switch"
	_pending_confirm_target = uid
	_pending_confirm_label = profile_tag
	_play_sfx("ui_beep")
	_populate_dossier_tab()
	var confirm_btn: Control = find_child("AccountConfirmActionBtn", true, false) as Control
	if confirm_btn != null:
		UiFocusManager.grab_focus_deferred(confirm_btn)


func _on_request_delete_profile(uid: String, profile_tag: String) -> void:
	_pending_confirm_action = "delete"
	_pending_confirm_target = uid
	_pending_confirm_label = profile_tag
	_play_sfx("ui_beep")
	_populate_dossier_tab()
	var confirm_btn: Control = find_child("AccountConfirmActionBtn", true, false) as Control
	if confirm_btn != null:
		UiFocusManager.grab_focus_deferred(confirm_btn)


func _on_request_import_backup(backup_path: String, display_label: String) -> void:
	_pending_confirm_action = "import"
	_pending_confirm_target = backup_path
	_pending_confirm_label = display_label
	_play_sfx("ui_beep")
	_populate_dossier_tab()
	var confirm_btn: Control = find_child("AccountConfirmActionBtn", true, false) as Control
	if confirm_btn != null:
		UiFocusManager.grab_focus_deferred(confirm_btn)


func _on_cancel_account_action_pressed() -> void:
	_pending_confirm_action = ""
	_pending_confirm_target = ""
	_pending_confirm_label = ""
	_play_sfx("switch")
	_populate_dossier_tab()


func _on_confirm_account_action_pressed() -> void:
	var action: String = _pending_confirm_action
	var target: String = _pending_confirm_target
	var label_txt: String = _pending_confirm_label
	_pending_confirm_action = ""
	_pending_confirm_target = ""
	_pending_confirm_label = ""

	if action == "switch":
		_on_switch_profile_pressed(target)
	elif action == "delete":
		var del_res: Dictionary = GameState.delete_profile(target, false)
		if bool(del_res.get("ok", false)):
			_init_default_selections(true)
			_play_sfx("switch")
			_populate_dossier_tab()
			_set_account_feedback(tr("IDME_PROFILE_DELETED_FMT") % label_txt, UiThemeFactory.COL_ACCENT, false)
		else:
			_play_sfx("glitch")
			_populate_dossier_tab()
			_set_account_feedback(
				str(del_res.get("error", tr("IDME_ERR_DELETE_PROFILE"))), UiThemeFactory.COL_DANGER, true
			)
	elif action == "import":
		import_backup_from_path(target)


func _on_toggle_backup_picker_pressed() -> void:
	_show_backup_picker = not _show_backup_picker
	_pending_confirm_action = ""
	_pending_confirm_target = ""
	_pending_confirm_label = ""
	_play_sfx("ui_beep")
	_populate_dossier_tab()


func import_backup_from_path(backup_path: String) -> Dictionary:
	var res: Dictionary = GameState.import_profile_backup(backup_path)
	if bool(res.get("ok", false)):
		_show_backup_picker = false
		_init_default_selections(true)
		_play_sfx("dossier")
		_populate_dossier_tab()
		_set_account_feedback(
			tr("IDME_BACKUP_RESTORED_FMT") % str(res.get("agent_tag", GameState.agent_tag)),
			UiThemeFactory.COL_ACCENT,
			false
		)
	else:
		_play_sfx("glitch")
		_populate_dossier_tab()
		_set_account_feedback(str(res.get("error", tr("IDME_ERR_RESTORE_BACKUP"))), UiThemeFactory.COL_DANGER, true)
	return res


func _on_switch_profile_pressed(uid: String) -> void:
	if not GameState.switch_profile(uid):
		_play_sfx("glitch")
		_populate_dossier_tab()
		_set_account_feedback(
			"%s Verifica che il salvataggio locale sia disponibile e riprova." % tr("IDME_ERR_SWITCH_PROFILE"),
			UiThemeFactory.COL_DANGER,
			true
		)
		return
	_init_default_selections(true)
	_play_sfx("ui_select")
	_populate_dossier_tab()
	_set_account_feedback(tr("IDME_PROFILE_ACTIVATED_FMT") % str(GameState.agent_tag), UiThemeFactory.COL_ACCENT, false)
	var fallback_ctrl: Control = (
		_account_tag_input if _account_tag_input != null else (_tab_buttons.get(_active_tab, null) as Control)
	)
	UiFocusManager.grab_focus_deferred(fallback_ctrl)


func _on_new_profile_pressed() -> void:
	open_onboarding(true)


func _on_export_backup_pressed() -> void:
	var res: Variant = GameState.export_profile_backup()
	var backup_fallback: String = (
		"%s Verifica lo spazio su disco e i permessi della cartella salvataggi, poi riprova."
		% tr("IDME_ERR_EXPORT_BACKUP")
	)
	if res is Dictionary:
		if bool(res.get("ok", false)):
			_play_sfx("dossier")
			_set_account_feedback(tr("IDME_BACKUP_EXPORTED"), UiThemeFactory.COL_ACCENT, false)
		else:
			_play_sfx("glitch")
			var err_msg: String = _format_error_with_recovery(str(res.get("error", "")), backup_fallback)
			_set_account_feedback(err_msg, UiThemeFactory.COL_DANGER, true)
	else:
		var path_str: String = str(res)
		if not path_str.is_empty():
			_play_sfx("dossier")
			_set_account_feedback(tr("IDME_BACKUP_EXPORTED"), UiThemeFactory.COL_ACCENT, false)
		else:
			_play_sfx("glitch")
			_set_account_feedback(backup_fallback, UiThemeFactory.COL_DANGER, true)


func _ordered_avatar_controls(btn_map: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	for av_v: Variant in GameState.AGENT_AVATARS:
		if av_v is Dictionary:
			var av_id: String = str((av_v as Dictionary).get("id", ""))
			var b: Control = btn_map.get(av_id, null) as Control
			if b != null and is_instance_valid(b):
				out.append(b)
	return out


func _ordered_fighter_controls(btn_map: Dictionary) -> Array[Control]:
	var out: Array[Control] = []
	for fid_v: Variant in GameState.OFFICIAL_HUB_FIGHTERS:
		var fid: String = str(fid_v)
		var b: Control = btn_map.get(fid, null) as Control
		if b != null and is_instance_valid(b):
			out.append(b)
	return out


func _wire_onboarding_focus_neighbors() -> void:
	var tag_row: Array[Control] = [_tag_input, _onboarding_random_btn]
	UiFocusManager.wire_horizontal_chain(tag_row, false)

	var av_ctrls: Array[Control] = _ordered_avatar_controls(_onboarding_avatar_btns)
	UiFocusManager.wire_grid_neighbors(av_ctrls, 6, false, false)

	var fighter_ctrls: Array[Control] = _ordered_fighter_controls(_onboarding_fighter_btns)
	UiFocusManager.wire_grid_neighbors(fighter_ctrls, 4, false, false)

	var action_ctrls: Array[Control] = []
	if _onboarding_cancel_btn != null and is_instance_valid(_onboarding_cancel_btn):
		action_ctrls.append(_onboarding_cancel_btn)
	if _onboarding_guest_btn != null and is_instance_valid(_onboarding_guest_btn):
		action_ctrls.append(_onboarding_guest_btn)
	if _onboarding_confirm_btn != null and is_instance_valid(_onboarding_confirm_btn):
		action_ctrls.append(_onboarding_confirm_btn)
	UiFocusManager.wire_horizontal_chain(action_ctrls, false)

	if not av_ctrls.is_empty():
		var av_top: Array[Control] = av_ctrls.slice(0, mini(6, av_ctrls.size()))
		UiFocusManager.link_vertical(tag_row, av_top)
		var av_last_start: int = maxi(0, ((av_ctrls.size() - 1) / 6) * 6)
		var av_bot: Array[Control] = av_ctrls.slice(av_last_start)
		if not fighter_ctrls.is_empty():
			var f_top: Array[Control] = fighter_ctrls.slice(0, mini(4, fighter_ctrls.size()))
			UiFocusManager.link_vertical(av_bot, f_top)
	if not fighter_ctrls.is_empty() and not action_ctrls.is_empty():
		var f_last_start: int = maxi(0, ((fighter_ctrls.size() - 1) / 4) * 4)
		var f_bot: Array[Control] = fighter_ctrls.slice(f_last_start)
		UiFocusManager.link_vertical(f_bot, action_ctrls)


func _wire_dossier_focus_neighbors() -> void:
	var tab_ctrls: Array[Control] = []
	for tab_def: Dictionary in DOSSIER_TABS:
		var tid: String = str(tab_def.get("id", ""))
		var b: Control = _tab_buttons.get(tid, null) as Control
		if b != null and is_instance_valid(b):
			tab_ctrls.append(b)
	UiFocusManager.wire_horizontal_chain(tab_ctrls, false)
	if _close_btn != null and is_instance_valid(_close_btn) and not tab_ctrls.is_empty():
		UiFocusManager.link_vertical([_close_btn], tab_ctrls)

	if _active_tab == "telemetry":
		var filter_ctrls: Array[Control] = []
		for f_def: Dictionary in TELEMETRY_FILTERS:
			var fid: String = str(f_def.get("id", "all"))
			var fb: Control = _telemetry_filter_btns.get(fid, null) as Control
			if fb != null and is_instance_valid(fb):
				filter_ctrls.append(fb)
		if not filter_ctrls.is_empty():
			UiFocusManager.wire_horizontal_chain(filter_ctrls, false)
			UiFocusManager.link_vertical(tab_ctrls, filter_ctrls)
			var prev_row_ctrls: Array[Control] = filter_ctrls

			var fighter_ctrls: Array[Control] = []
			for ffb: Button in _telemetry_fighter_filter_btns:
				if ffb != null and is_instance_valid(ffb):
					fighter_ctrls.append(ffb)
			if not fighter_ctrls.is_empty():
				UiFocusManager.wire_horizontal_chain(fighter_ctrls, false)
				UiFocusManager.link_vertical(prev_row_ctrls, fighter_ctrls)
				prev_row_ctrls = fighter_ctrls

			for grp_v: Variant in _telemetry_row_action_groups:
				if not (grp_v is Array):
					continue
				var row_ctrls: Array[Control] = []
				for c_v: Variant in grp_v as Array:
					var c: Control = c_v as Control
					if c != null and is_instance_valid(c):
						row_ctrls.append(c)
				if not row_ctrls.is_empty():
					UiFocusManager.wire_horizontal_chain(row_ctrls, false)
					UiFocusManager.link_vertical(prev_row_ctrls, row_ctrls)
					prev_row_ctrls = row_ctrls
		else:
			for tb: Control in tab_ctrls:
				UiFocusManager.set_neighbor(tb, SIDE_BOTTOM, null)
		return

	if _active_tab != "account":
		for tb: Control in tab_ctrls:
			UiFocusManager.set_neighbor(tb, SIDE_BOTTOM, null)
		return

	var tag_row: Array[Control] = [_account_tag_input, _account_apply_btn]
	UiFocusManager.wire_horizontal_chain(tag_row, false)
	UiFocusManager.link_vertical(tab_ctrls, tag_row)

	var av_ctrls: Array[Control] = _ordered_avatar_controls(_account_avatar_btns)
	UiFocusManager.wire_grid_neighbors(av_ctrls, 6, false, false)

	var fighter_ctrls: Array[Control] = _ordered_fighter_controls(_account_fighter_btns)
	UiFocusManager.wire_grid_neighbors(fighter_ctrls, 4, false, false)

	var prev_row: Array[Control] = tag_row
	if not av_ctrls.is_empty():
		UiFocusManager.link_vertical(prev_row, av_ctrls.slice(0, mini(6, av_ctrls.size())))
		var av_last_start: int = maxi(0, ((av_ctrls.size() - 1) / 6) * 6)
		prev_row = av_ctrls.slice(av_last_start)
	if not fighter_ctrls.is_empty():
		UiFocusManager.link_vertical(prev_row, fighter_ctrls.slice(0, mini(4, fighter_ctrls.size())))
		var f_last_start: int = maxi(0, ((fighter_ctrls.size() - 1) / 4) * 4)
		prev_row = fighter_ctrls.slice(f_last_start)

	var tail_chain: Array[Control] = []
	if _account_new_prof_btn != null and is_instance_valid(_account_new_prof_btn):
		tail_chain.append(_account_new_prof_btn)
	for sb: Button in _account_switch_btns:
		if sb != null and is_instance_valid(sb):
			tail_chain.append(sb)
	UiFocusManager.wire_vertical_chain(tail_chain, false)
	if not tail_chain.is_empty():
		UiFocusManager.link_vertical(prev_row, [tail_chain[0]])
		prev_row = [tail_chain[tail_chain.size() - 1]]

	var backup_row: Array[Control] = []
	if _account_export_btn != null and is_instance_valid(_account_export_btn):
		backup_row.append(_account_export_btn)
	if _account_import_btn != null and is_instance_valid(_account_import_btn):
		backup_row.append(_account_import_btn)
	if not backup_row.is_empty():
		UiFocusManager.wire_horizontal_chain(backup_row, false)
		UiFocusManager.link_vertical(prev_row, backup_row)
