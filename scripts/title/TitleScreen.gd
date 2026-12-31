extends Control

## Schermata iniziale v1.4 BETA: pure Control UI (zero Node3D nella scena iniziale o negli autoload).
## Il turntable 3D è isolato esclusivamente dentro un SubViewport nella modale Roster dell'Antico Torneo.
## Include perimetro Beta bloccato, caricamento asincrono arena (load_threaded_request),
## roster ufficiale a 7 slot e Impostazioni complete a 4 schede (Video, Audio, Controlli, Accessibilità).

signal overlay_closed

const TOURNAMENT_SCENE_PATH := "res://scenes/tournament/tournament_arena.tscn"

const PRESET_OPTIONS: Array[Dictionary] = [
	{"id": "low", "label": "SETTINGS_PRESET_LOW"},
	{"id": "medium", "label": "SETTINGS_PRESET_MEDIUM"},
	{"id": "high", "label": "SETTINGS_PRESET_HIGH"},
	{"id": "ultra", "label": "SETTINGS_PRESET_ULTRA"},
]

const WINDOW_MODE_OPTIONS: Array[Dictionary] = [
	{"id": "windowed", "label": "SETTINGS_WIN_WINDOWED"},
	{"id": "borderless", "label": "SETTINGS_WIN_BORDERLESS"},
	{"id": "fullscreen", "label": "SETTINGS_WIN_FULLSCREEN"},
]

const SCALING_MODE_OPTIONS: Array[Dictionary] = [
	{"id": "bilinear", "label": "Bilinear"},
	{"id": "fsr", "label": "FSR 1.0"},
	{"id": "fsr2", "label": "FSR 2.2"},
]

var _time_acc: float = 0.0
var _terminal_theme: Theme = null
var _ui_root: Control
var _first_menu_btn: Button = null
var _bg_fill: ColorRect = null
var _title_keyart: TextureRect = null
var _overlay_mode: bool = false
var _modal_layer: Control
var _modal_backdrop: TextureRect
var _modal_title: Label
var _modal_scroll: ScrollContainer = null
var _modal_body: VBoxContainer
var _modal_container: PanelContainer
var _modal_close_btn: Button = null
var _modal_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _active_modal_kind: String = ""
var _modal_tab_buttons: Dictionary = {}
var _modal_tab_content: VBoxContainer = null
var _active_settings_tab: String = "video"
var _active_album_tab: String = "dossiers"
var _active_tournament_tab: String = "roster"
var _id_badge_btn: Button
var _id_me_terminal: IdMeTerminalOverlay = null
var _music_mute_btn: Button = null
var _settings_music_muted_chk: CheckButton = null
var _settings_music_value_lbl: Label = null
var _vignette_rect: ColorRect
var _badge_lbl: Label = null
var _subtitle_lbl: Label = null
var _status_pill_holder: HBoxContainer = null
var _steam_lbl: Label = null
var _menu_buttons: Dictionary = {}
var _loading_head_lbl: Label = null
var _active_modal_tab: String = ""
var _active_modal_args: Array = []

var _preview_rig: Node3D
var _preview_mount: Node3D
var _preview_idle_style: String = "boxer"
var _selected_roster_id: String = "nastysean"
var _selected_form_id: String = ""
var _selected_opponent_id: String = "sonny_sawjer"
var _selected_arena_id: String = "owl_cave_arena"
var _selected_best_of: int = 3
var _selected_p2_mode: String = "cpu"
var _p1_control_scheme: String = "p1_default"
var _p2_control_scheme: String = "cpu"
var _p1_device_id: int = -1
var _p2_device_id: int = -1
var _p1_cursor_idx: int = 0
var _p2_cursor_idx: int = 1
var _p1_locked_in: bool = false
var _p2_locked_in: bool = false
var _side_select_active: bool = false
var _side_select_panel: LocalSideSelectPanel = null
var _roster_slot_buttons: Array[Button] = []
var _roster_dual_status_lbl: Label = null
var _roster_pick_p1_btn: Button = null
var _roster_pick_p2_btn: Button = null
var _roster_side_toggle_btn: Button = null
var _roster_joy_axis_latches: Dictionary = {}
var _selected_pick_target: String = "p1"
var _selected_bracket_size: int = 8
var _selected_dummy_mode: String = "stand"
var _card_tex_cache: Dictionary = {}

# Overlay di caricamento asincrono arena
var _loading_layer: Control
var _loading_bar: ProgressBar
var _loading_lbl: Label
var _loading_cancel_btn: Button = null
var _loading_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _loading_active: bool = false
var _loading_path: String = ""
var _loading_progress: Array = []

# Stato rimappatura controlli
var _awaiting_remap_action: String = ""
var _awaiting_remap_scope: String = ""
var _awaiting_remap_slot: int = 0
var _pending_modifier_key: InputEventKey = null
var _last_remap_info: Dictionary = {}
var _remap_status_message: String = ""
var _remap_status_is_swap: bool = false
var _remap_status_is_warning: bool = false


func _get_card_texture(card_key: String, form_id: String = "") -> Texture2D:
	var cache_key := "%s|%s" % [card_key, form_id]
	if _card_tex_cache.has(cache_key):
		return _card_tex_cache[cache_key]
	var tex: Texture2D = null
	var fd: FighterData = CombatDatabase.get_fighter_data(card_key)
	if fd != null:
		tex = fd.get_card_for_form(form_id)
	if tex == null:
		tex = GameDatabase.get_card_texture(card_key, form_id)
	if tex != null:
		_card_tex_cache[cache_key] = tex
	return tex


func _get_build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "Alpha 0.6.9")).strip_edges()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	RenderPipeline2026.configure_viewport(get_viewport())
	SteamManager.set_rich_presence(SteamManager.TOKEN_TERMINAL)
	if GameState.autoplay_title_music and not GameState.music_muted:
		AudioManager.play_music("slug_lofi")
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	if not GameState.profile_changed.is_connected(_update_id_badge):
		GameState.profile_changed.connect(_update_id_badge)
	if not GameState.locale_changed.is_connected(_on_locale_changed):
		GameState.locale_changed.connect(_on_locale_changed)
	if not AudioManager.music_track_changed.is_connected(_on_music_track_changed):
		AudioManager.music_track_changed.connect(_on_music_track_changed)
	if not AudioManager.music_mute_changed.is_connected(_on_music_mute_changed):
		AudioManager.music_mute_changed.connect(_on_music_mute_changed)
	if has_node("/root/InputPromptManager"):
		var ipm: Node = get_node("/root/InputPromptManager")
		if not ipm.input_device_changed.is_connected(_on_input_device_changed):
			ipm.input_device_changed.connect(_on_input_device_changed)

	_build_ui()
	_build_loading_overlay()
	_update_id_badge()
	_update_music_mute_button()
	_sync_process_state()
	if not _overlay_mode and _first_menu_btn != null:
		if not UiFocusManager.safe_grab_focus(_first_menu_btn):
			UiFocusManager.grab_focus_deferred(_first_menu_btn)


func _exit_tree() -> void:
	_loading_focus_scope.close(false)
	_modal_focus_scope.close(false)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.settings_changed.is_connected(_on_settings_changed):
			gs.settings_changed.disconnect(_on_settings_changed)
		if gs.profile_changed.is_connected(_update_id_badge):
			gs.profile_changed.disconnect(_update_id_badge)
		if gs.locale_changed.is_connected(_on_locale_changed):
			gs.locale_changed.disconnect(_on_locale_changed)
	if has_node("/root/AudioManager"):
		var am: Node = get_node("/root/AudioManager")
		if am.music_track_changed.is_connected(_on_music_track_changed):
			am.music_track_changed.disconnect(_on_music_track_changed)
		if am.music_mute_changed.is_connected(_on_music_mute_changed):
			am.music_mute_changed.disconnect(_on_music_mute_changed)
	if has_node("/root/InputPromptManager"):
		var ipm: Node = get_node("/root/InputPromptManager")
		if ipm.input_device_changed.is_connected(_on_input_device_changed):
			ipm.input_device_changed.disconnect(_on_input_device_changed)
	if _id_me_terminal != null and is_instance_valid(_id_me_terminal):
		if _id_me_terminal.overlay_closed.is_connected(_on_id_me_terminal_closed):
			_id_me_terminal.overlay_closed.disconnect(_on_id_me_terminal_closed)
		if _id_me_terminal.onboarding_completed.is_connected(_on_id_me_onboarding_completed):
			_id_me_terminal.onboarding_completed.disconnect(_on_id_me_onboarding_completed)
	_id_me_terminal = null


func _on_input_device_changed(_dev: String) -> void:
	if (
		_modal_layer != null
		and _modal_layer.visible
		and _active_modal_kind == "settings"
		and _active_settings_tab == "controls"
		and _awaiting_remap_action.is_empty()
	):
		_refresh_settings_tab("controls")


func _sync_process_state() -> void:
	var has_preview := _preview_rig != null and is_instance_valid(_preview_rig)
	set_process(_loading_active or has_preview)


func _process(delta: float) -> void:
	if _loading_active:
		_poll_async_loading()
	if _preview_rig and is_instance_valid(_preview_rig):
		_time_acc += delta
		_preview_rig.rotation.y += delta * 0.55
		CharacterModelBuilder.animate_rig(_preview_rig, "idle", _time_acc, _preview_idle_style, 0.5, delta)


func _poll_async_loading() -> void:
	var status := ResourceLoader.load_threaded_get_status(_loading_path, _loading_progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var pct := 0.0
			if not _loading_progress.is_empty():
				pct = clampf(float(_loading_progress[0]), 0.0, 1.0)
			if _loading_bar:
				_loading_bar.value = pct * 100.0
			if _loading_lbl:
				_loading_lbl.text = tr("TITLE_LOADING_PROGRESS") % int(roundf(pct * 100.0))
		ResourceLoader.THREAD_LOAD_LOADED:
			var done_path := _loading_path
			_loading_active = false
			_loading_path = ""
			if _loading_bar:
				_loading_bar.value = 100.0
			if _loading_layer:
				_loading_layer.visible = false
			_loading_focus_scope.close(false)
			_sync_process_state()
			var packed := ResourceLoader.load_threaded_get(done_path) as PackedScene
			if packed != null:
				get_tree().change_scene_to_packed(packed)
			else:
				printerr("[TitleScreen] Risorsa arena non valida: ", done_path)
				if has_node("/root/RuntimeRecoveryOverlay"):
					_emit_scene_load_failure(done_path, "invalid_scene")
				else:
					_open_load_error_modal(
						"ERRORE CARICAMENTO SCENA",
						"Impossibile caricare la scena dell'arena selezionata. Puoi riprovare oppure tornare all'Hub.",
						done_path
					)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var failed_path := _loading_path
			cancel_async_scene_load()
			printerr("[TitleScreen] Errore caricamento asincrono arena: ", failed_path)
			if has_node("/root/RuntimeRecoveryOverlay"):
				_emit_scene_load_failure(failed_path, "load_failed")
			else:
				_open_load_error_modal(
					"ERRORE CARICAMENTO SCENA",
					"Il caricamento asincrono dell'arena è stato interrotto. Puoi riprovare oppure tornare all'Hub.",
					failed_path
				)


func _emit_scene_load_failure(scene_path: String, reason: String, err_code: int = OK) -> void:
	var details: Dictionary = {
		"show_progress": true,
		"source": "TitleScreen",
	}
	if err_code != OK:
		details["error_code"] = err_code
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").call("emit_scene_load_failed", scene_path, reason, details)


func request_async_scene_load(scene_path: String) -> Error:
	if _overlay_mode and has_node("/root/HubSceneRouter"):
		var router: Node = get_node("/root/HubSceneRouter")
		var r_err: Error = router.call("go_to_scene_async", scene_path, true) as Error
		return r_err
	if _loading_active:
		return ERR_BUSY
	if not ResourceLoader.exists(scene_path):
		return ERR_FILE_NOT_FOUND
	var err := ResourceLoader.load_threaded_request(scene_path)
	if err != OK:
		return err
	_loading_path = scene_path
	_loading_active = true
	_loading_progress = []
	if _loading_bar:
		_loading_bar.value = 0.0
	if _loading_lbl:
		_loading_lbl.text = tr("TITLE_LOADING_PREPARE")
	if _loading_layer:
		_loading_layer.visible = true
		_loading_focus_scope.open(_loading_layer, _loading_cancel_btn, _loading_cancel_btn, [_ui_root, _modal_layer])
	_sync_process_state()
	return OK


func cancel_async_scene_load() -> void:
	_loading_active = false
	_loading_path = ""
	_loading_progress = []
	if _loading_layer:
		_loading_layer.visible = false
	_loading_focus_scope.close(true)
	_sync_process_state()


func _on_settings_changed() -> void:
	RenderPipeline2026.configure_viewport(get_viewport())
	if _preview_rig and is_instance_valid(_preview_rig):
		CharacterModelBuilder.apply_outline_setting(_preview_rig, GameState.outline_enabled)
	_terminal_theme = UiThemeFactory.get_shared_theme()
	if _ui_root and is_instance_valid(_ui_root):
		_ui_root.theme = _terminal_theme
	if _modal_layer and is_instance_valid(_modal_layer):
		_modal_layer.theme = _terminal_theme
	if _loading_layer and is_instance_valid(_loading_layer):
		_loading_layer.theme = _terminal_theme
	UiThemeFactory.refresh_node_high_contrast(self)
	if _active_modal_kind == "settings" and _modal_tab_content != null and is_instance_valid(_modal_tab_content):
		_refresh_settings_tab_styles()
		if _active_settings_tab == "controls":
			_refresh_settings_tab("controls")


func _build_ui() -> void:
	_bg_fill = ColorRect.new()
	_bg_fill.name = "BackgroundFill"
	_bg_fill.color = Color("#050908")
	_bg_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_fill)

	if ResourceLoader.exists("res://assets/ui/title_keyart.png"):
		var keyart_tex := UiThemeFactory.get_cached_texture("res://assets/ui/title_keyart.png")
		if keyart_tex != null:
			_title_keyart = TextureRect.new()
			_title_keyart.name = "TitleKeyArt"
			var bg_atlas := AtlasTexture.new()
			bg_atlas.atlas = keyart_tex
			var ksz := keyart_tex.get_size()
			var crop_y := roundf(ksz.y * 0.307)
			bg_atlas.region = Rect2(0.0, crop_y, ksz.x, maxf(1.0, ksz.y - crop_y))
			bg_atlas.filter_clip = true
			_title_keyart.texture = bg_atlas
			_title_keyart.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_title_keyart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_title_keyart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_title_keyart.set_anchors_preset(Control.PRESET_FULL_RECT)
			_title_keyart.modulate = Color(1, 1, 1, 0.36)
			_title_keyart.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_title_keyart)

	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "VignetteOverlay"
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://shaders/vignette_grade.gdshader"):
		var vmat := ShaderMaterial.new()
		vmat.shader = load("res://shaders/vignette_grade.gdshader")
		_vignette_rect.material = vmat
	else:
		_vignette_rect.color = Color(0.02, 0.04, 0.03, 0.25)
	add_child(_vignette_rect)

	_terminal_theme = UiThemeFactory.get_shared_theme()
	_ui_root = Control.new()
	_ui_root.name = "UiRoot"
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.theme = _terminal_theme
	add_child(_ui_root)

	var margin := UiThemeFactory.make_margin(48, 38, 48, 34)
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.add_child(margin)

	var layout := Control.new()
	margin.add_child(layout)

	var left_col := UiThemeFactory.make_vbox(12)
	left_col.position = Vector2(0, 0)
	left_col.custom_minimum_size = Vector2(510, 0)
	layout.add_child(left_col)

	var ver_str: String = _get_build_version()
	var ver_upper: String = ver_str.to_upper()

	_badge_lbl = UiThemeFactory.make_label(
		tr("TITLE_BADGE") % ver_upper, "caption", UiThemeFactory.COL_ACCENT, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	_badge_lbl.name = "TitleVersionBadge"
	left_col.add_child(_badge_lbl)

	var title := UiThemeFactory.make_label("The Slaughter~out!?", "title", Color.WHITE)
	title.name = "TitleLogo"
	UiThemeFactory.style_outlined_label(title, 46, UiThemeFactory.COL_ACCENT, 5, 1.35)
	left_col.add_child(title)

	_subtitle_lbl = UiThemeFactory.make_label(
		tr("TITLE_SUBTITLE") % ver_upper,
		"subheading",
		UiThemeFactory.COL_MUTED,
		UiThemeFactory.HUD_MAX_TEXT_SCALE,
		true
	)
	_subtitle_lbl.name = "TitleSubtitle"
	left_col.add_child(_subtitle_lbl)

	var sep := ColorRect.new()
	sep.color = Color(1.0, 1.0, 1.0, 0.16)
	sep.custom_minimum_size = Vector2(440, 1)
	left_col.add_child(sep)

	var top_right_hud := UiThemeFactory.make_vbox(6)
	top_right_hud.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right_hud.offset_left = -330
	top_right_hud.offset_right = 0
	top_right_hud.offset_top = 0
	top_right_hud.offset_bottom = 148
	top_right_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(top_right_hud)

	var bar_a := UiThemeFactory.SegmentedBar.new(16, UiThemeFactory.COL_ACCENT, Vector2(290, 12))
	bar_a.ratio = 0.68
	top_right_hud.add_child(bar_a)

	var bar_b := UiThemeFactory.SegmentedBar.new(16, UiThemeFactory.COL_CYAN, Vector2(290, 12))
	bar_b.ratio = 0.52
	top_right_hud.add_child(bar_b)

	var tr_tag_row := HBoxContainer.new()
	tr_tag_row.alignment = BoxContainer.ALIGNMENT_END
	tr_tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_hud.add_child(tr_tag_row)
	tr_tag_row.add_child(UiThemeFactory.make_dossier_tag("CLASSIFIED // %s" % ver_upper))

	_status_pill_holder = HBoxContainer.new()
	_status_pill_holder.alignment = BoxContainer.ALIGNMENT_END
	_status_pill_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_hud.add_child(_status_pill_holder)
	_status_pill_holder.add_child(
		UiThemeFactory.make_status_pill(tr("TITLE_STATUS_PILL") % ver_upper, UiThemeFactory.COL_ACCENT)
	)

	var mute_row := HBoxContainer.new()
	mute_row.alignment = BoxContainer.ALIGNMENT_END
	mute_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_hud.add_child(mute_row)
	_music_mute_btn = Button.new()
	_music_mute_btn.name = "BtnTitleMusicMute"
	_music_mute_btn.focus_mode = Control.FOCUS_ALL
	_music_mute_btn.custom_minimum_size = Vector2(260, 36)
	_music_mute_btn.tooltip_text = tr("TITLE_MUSIC_MUTE_TOOLTIP")
	_music_mute_btn.pressed.connect(_toggle_title_music_mute)
	mute_row.add_child(_music_mute_btn)

	var menu_frame := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1)
	)
	left_col.add_child(menu_frame)
	UiThemeFactory.add_corner_brackets(menu_frame, UiThemeFactory.COL_ACCENT, 20.0, 1.2)

	var menu_box := UiThemeFactory.make_vbox(7)
	menu_box.name = "MainMenuButtons"
	menu_frame.add_child(menu_box)

	var items := [
		{
			"name": "BtnTournament",
			"label_key": "TITLE_MENU_TOURNAMENT",
			"cb": Callable(self, "_open_tournament_modal").bind("roster"),
			"style": "accent",
		},
		{
			"name": "BtnSettings",
			"label_key": "TITLE_MENU_SETTINGS",
			"cb": Callable(self, "_open_settings_modal").bind("video"),
			"style": "normal",
		},
		{
			"name": "BtnAlbum",
			"label_key": "TITLE_MENU_ALBUM",
			"cb": Callable(self, "_open_album_modal").bind("dossiers"),
			"style": "normal",
		},
	]
	_menu_buttons.clear()
	var menu_buttons: Array[Control] = []
	for item in items:
		var btn := Button.new()
		btn.name = str(item["name"])
		btn.text = tr(str(item["label_key"]))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(470, 42)
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_menu_buttons[str(item["name"])] = {"btn": btn, "key": str(item["label_key"])}
		var st := str(item["style"])
		if st == "accent":
			UiThemeFactory.style_button_colors(
				btn, Color(0.20, 0.85, 0.48, 0.55), Color(0.14, 0.42, 0.28, 0.42), UiThemeFactory.COL_TEXT, 1
			)
		elif st == "danger":
			UiThemeFactory.style_button_colors(
				btn, Color(1.0, 0.23, 0.36, 0.42), Color(0.32, 0.06, 0.11, 0.34), Color("#ffb0bc"), 1
			)
		elif st == "locked":
			UiThemeFactory.style_button_colors(
				btn, Color(0.65, 0.65, 0.65, 0.20), Color(0.08, 0.09, 0.10, 0.45), Color(0.68, 0.72, 0.70, 0.85), 1
			)
		else:
			UiThemeFactory.style_button_colors(
				btn, Color(1.0, 1.0, 1.0, 0.16), Color(1.0, 1.0, 1.0, 0.08), UiThemeFactory.COL_TEXT, 1
			)
		var cb: Callable = item["cb"]
		btn.pressed.connect(
			func():
				AudioManager.play_sfx("ui_select")
				cb.call()
		)
		menu_box.add_child(btn)
		menu_buttons.append(btn)
		if _first_menu_btn == null:
			_first_menu_btn = btn

	_id_badge_btn = Button.new()
	_id_badge_btn.name = "IdMeButton"
	_id_badge_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_id_badge_btn.offset_left = -290
	_id_badge_btn.offset_top = -68
	_id_badge_btn.offset_right = 0
	_id_badge_btn.offset_bottom = 0
	UiThemeFactory.style_button_colors(
		_id_badge_btn, Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, UiThemeFactory.COL_TEXT, 1
	)
	_id_badge_btn.pressed.connect(
		func():
			AudioManager.play_sfx("ui_beep")
			_open_id_me_terminal()
	)
	layout.add_child(_id_badge_btn)
	UiThemeFactory.add_corner_brackets(_id_badge_btn, UiThemeFactory.COL_ACCENT, 14.0, 1.2)
	UiFocusManager.wire_vertical_chain(menu_buttons, false)
	if not menu_buttons.is_empty():
		for mb: Control in menu_buttons:
			UiFocusManager.set_neighbor(mb, SIDE_RIGHT, _id_badge_btn)
		UiFocusManager.set_neighbor(_id_badge_btn, SIDE_LEFT, menu_buttons[menu_buttons.size() - 1])
		if _music_mute_btn != null and is_instance_valid(_music_mute_btn):
			UiFocusManager.set_neighbor(_id_badge_btn, SIDE_TOP, _music_mute_btn)
			UiFocusManager.set_neighbor(_music_mute_btn, SIDE_BOTTOM, _id_badge_btn)
			UiFocusManager.set_neighbor(_music_mute_btn, SIDE_LEFT, menu_buttons[0])
		else:
			UiFocusManager.set_neighbor(_id_badge_btn, SIDE_TOP, menu_buttons[0])

	_steam_lbl = UiThemeFactory.make_label(
		(
			tr("TITLE_STEAM_FOOTER")
			% [tr("TITLE_STEAM_ONLINE") if SteamManager.is_online() else tr("TITLE_STEAM_OFFLINE"), ver_upper]
		),
		"caption",
		UiThemeFactory.COL_MUTED,
		UiThemeFactory.HUD_MAX_TEXT_SCALE,
		true
	)
	_steam_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_steam_lbl.offset_top = -32
	_steam_lbl.offset_right = 680
	layout.add_child(_steam_lbl)

	_modal_layer = Control.new()
	_modal_layer.name = "ModalLayer"
	_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.theme = _terminal_theme
	_modal_layer.visible = false
	add_child(_modal_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.68)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(dim)

	_modal_backdrop = TextureRect.new()
	_modal_backdrop.name = "RosterBackdrop"
	_modal_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_modal_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.modulate = Color(1, 1, 1, 0.22)
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_backdrop.visible = false
	_modal_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists("res://assets/ui/roster_backdrop.png"):
		_modal_backdrop.texture = load("res://assets/ui/roster_backdrop.png")
	_modal_layer.add_child(_modal_backdrop)

	_modal_container = UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1)
	)
	_modal_container.set_anchors_preset(Control.PRESET_CENTER)
	_modal_container.offset_left = -540
	_modal_container.offset_right = 540
	_modal_container.offset_top = -310
	_modal_container.offset_bottom = 310
	_modal_layer.add_child(_modal_container)
	UiThemeFactory.add_corner_brackets(_modal_container, UiThemeFactory.COL_ACCENT, 22.0, 1.2)

	var m_vbox := UiThemeFactory.make_vbox(12)
	_modal_container.add_child(m_vbox)

	var m_header := HBoxContainer.new()
	m_vbox.add_child(m_header)

	_modal_title = UiThemeFactory.make_label("", "title", UiThemeFactory.COL_TEXT)
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_header.add_child(_modal_title)

	_modal_close_btn = Button.new()
	_modal_close_btn.text = tr("COMMON_CLOSE_ESC")
	_modal_close_btn.pressed.connect(_close_modal)
	m_header.add_child(_modal_close_btn)

	_modal_scroll = ScrollContainer.new()
	_modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_vbox.add_child(_modal_scroll)

	_modal_body = UiThemeFactory.make_vbox(10)
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_scroll.add_child(_modal_body)


func _build_loading_overlay() -> void:
	_loading_layer = Control.new()
	_loading_layer.name = "AsyncLoadingOverlay"
	_loading_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_layer.theme = _terminal_theme
	_loading_layer.visible = false
	add_child(_loading_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.03, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_layer.add_child(dim)

	var card := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 1)
	)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -260
	card.offset_right = 260
	card.offset_top = -95
	card.offset_bottom = 95
	_loading_layer.add_child(card)
	UiThemeFactory.add_corner_brackets(card, UiThemeFactory.COL_ACCENT, 18.0, 1.4)

	var vb := UiThemeFactory.make_vbox(12)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	_loading_head_lbl = UiThemeFactory.make_label(tr("TITLE_LOADING_HEADER"), "heading", UiThemeFactory.COL_ACCENT)
	_loading_head_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_loading_head_lbl)

	_loading_bar = ProgressBar.new()
	_loading_bar.min_value = 0.0
	_loading_bar.max_value = 100.0
	_loading_bar.value = 0.0
	_loading_bar.custom_minimum_size = Vector2(440, 24)
	vb.add_child(_loading_bar)

	_loading_lbl = UiThemeFactory.make_label(tr("TITLE_LOADING_PREPARE"), "body", UiThemeFactory.COL_TEXT)
	_loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_loading_lbl)

	_loading_cancel_btn = Button.new()
	_loading_cancel_btn.text = tr("COMMON_CANCEL")
	_loading_cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_loading_cancel_btn.pressed.connect(
		func():
			AudioManager.play_sfx("ui_beep")
			cancel_async_scene_load()
	)
	vb.add_child(_loading_cancel_btn)


func _remap_button_name(action_id: String, scope: String, slot_index: int = 0) -> String:
	if slot_index > 0:
		return "RemapBtn_%s_%s_alt" % [scope, action_id]
	return "RemapBtn_%s_%s" % [scope, action_id]


func _unbind_button_name(action_id: String, scope: String) -> String:
	return "UnbindBtn_%s_%s" % [scope, action_id]


func _is_modifier_keycode(code: Key) -> bool:
	return code == KEY_CTRL or code == KEY_SHIFT or code == KEY_ALT or code == KEY_META


func _cancel_remap_capture() -> void:
	var cancelled_action: String = _awaiting_remap_action
	var cancelled_scope: String = _awaiting_remap_scope
	var cancelled_slot: int = _awaiting_remap_slot
	_awaiting_remap_action = ""
	_awaiting_remap_scope = ""
	_awaiting_remap_slot = 0
	_pending_modifier_key = null
	get_viewport().set_input_as_handled()
	AudioManager.play_sfx("ui_beep")
	_refresh_settings_tab("controls", _remap_button_name(cancelled_action, cancelled_scope, cancelled_slot))


func _complete_remap_capture(captured_event: InputEvent) -> void:
	var target_action: String = _awaiting_remap_action
	var target_scope: String = _awaiting_remap_scope
	var target_slot: int = _awaiting_remap_slot
	_awaiting_remap_action = ""
	_awaiting_remap_scope = ""
	_awaiting_remap_slot = 0
	_pending_modifier_key = null
	if InputManager.remap_action(target_action, captured_event, target_scope, target_slot):
		AudioManager.play_sfx("ui_select")
		_last_remap_info = InputManager.get_last_remap_result()
		_remap_status_is_warning = false
		if bool(_last_remap_info.get("swapped", false)):
			_remap_status_is_swap = true
			_remap_status_message = (
				tr("SETTINGS_REMAP_SWAPPED_FMT")
				% [
					str(_last_remap_info.get("swapped_action_label", "")),
					str(_last_remap_info.get("action_label", "")),
					str(_last_remap_info.get("new_label", "")),
					str(_last_remap_info.get("swapped_to_label", "")),
				]
			)
		else:
			_remap_status_is_swap = false
			var scope_lbl: String = (
				tr("SETTINGS_REMAP_SCOPE_CONTROLLER")
				if target_scope == InputManager.BINDING_SCOPE_GAMEPAD
				else tr("SETTINGS_REMAP_SCOPE_PC")
			)
			_remap_status_message = (
				tr("SETTINGS_REMAP_UPDATED_FMT")
				% [
					str(_last_remap_info.get("action_label", target_action)),
					scope_lbl,
					str(_last_remap_info.get("new_label", "")),
				]
			)
	get_viewport().set_input_as_handled()
	_refresh_settings_tab("controls", _remap_button_name(target_action, target_scope, target_slot))


func _handle_unbind_action(action_id: String, scope: String, slot_index: int = -1, focus_target: String = "") -> void:
	_awaiting_remap_action = ""
	_awaiting_remap_scope = ""
	_awaiting_remap_slot = 0
	_pending_modifier_key = null
	var ok: bool = InputManager.unbind_action(action_id, scope, slot_index)
	_last_remap_info = InputManager.get_last_remap_result()
	_remap_status_is_swap = false
	if ok:
		_remap_status_is_warning = false
		var scope_lbl: String = (
			tr("SETTINGS_REMAP_SCOPE_CONTROLLER")
			if scope == InputManager.BINDING_SCOPE_GAMEPAD
			else tr("SETTINGS_REMAP_SCOPE_PC")
		)
		_remap_status_message = (
			tr("SETTINGS_REMAP_UNBOUND_FMT")
			% [
				str(_last_remap_info.get("action_label", action_id)),
				scope_lbl,
			]
		)
		AudioManager.play_sfx("ui_select")
	elif bool(_last_remap_info.get("blocked", false)):
		_remap_status_is_warning = true
		_remap_status_message = tr("SETTINGS_REMAP_PAUSE_PROTECTED")
		AudioManager.play_sfx("ui_beep")
	var next_focus: String = focus_target if not focus_target.is_empty() else _unbind_button_name(action_id, scope)
	_refresh_settings_tab("controls", next_focus)


func _input(event: InputEvent) -> void:
	if not _awaiting_remap_action.is_empty():
		var is_esc_key: bool = false
		if event is InputEventKey:
			var ke_chk := event as InputEventKey
			if ke_chk.pressed and not ke_chk.echo:
				var chk_code: Key = ke_chk.physical_keycode if ke_chk.physical_keycode != 0 else ke_chk.keycode
				if chk_code == KEY_ESCAPE:
					is_esc_key = true
		var is_ui_cancel: bool = event.is_action_pressed("ui_cancel")
		var is_pad_cancel: bool = false
		if event is InputEventJoypadButton:
			var jb_chk := event as InputEventJoypadButton
			if (
				jb_chk.pressed
				and (
					jb_chk.button_index == JOY_BUTTON_B
					or (
						_awaiting_remap_scope != InputManager.BINDING_SCOPE_GAMEPAD
						and (jb_chk.button_index == JOY_BUTTON_BACK or jb_chk.button_index == JOY_BUTTON_START)
					)
				)
			):
				is_pad_cancel = true
		if is_esc_key or is_ui_cancel or is_pad_cancel:
			_cancel_remap_capture()
			return

		if _awaiting_remap_scope == InputManager.BINDING_SCOPE_GAMEPAD:
			if event is InputEventJoypadButton:
				var jb := event as InputEventJoypadButton
				if not jb.pressed:
					return
				_complete_remap_capture(jb)
				return
			if event is InputEventJoypadMotion:
				var jm := event as InputEventJoypadMotion
				if absf(jm.axis_value) < InputManager.stick_deadzone:
					return
				_complete_remap_capture(jm)
				return
			if event is InputEventKey:
				var gke := event as InputEventKey
				if gke.pressed and not gke.echo:
					var gcode: Key = gke.physical_keycode if gke.physical_keycode != 0 else gke.keycode
					if gcode == KEY_DELETE:
						var tgt_act := _awaiting_remap_action
						var tgt_sc := _awaiting_remap_scope
						var tgt_sl := _awaiting_remap_slot
						get_viewport().set_input_as_handled()
						_handle_unbind_action(tgt_act, tgt_sc, tgt_sl, _remap_button_name(tgt_act, tgt_sc, tgt_sl))
						return
					get_viewport().set_input_as_handled()
				return
			if event is InputEventMouseButton:
				if (event as InputEventMouseButton).pressed:
					get_viewport().set_input_as_handled()
				return
			return
		if event is InputEventKey:
			var ke := event as InputEventKey
			var code: Key = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
			if ke.pressed:
				if ke.echo:
					get_viewport().set_input_as_handled()
					return
				if code == KEY_DELETE and not ke.ctrl_pressed and not ke.alt_pressed and not ke.shift_pressed:
					var tgt_act := _awaiting_remap_action
					var tgt_sc := _awaiting_remap_scope
					var tgt_sl := _awaiting_remap_slot
					get_viewport().set_input_as_handled()
					_handle_unbind_action(tgt_act, tgt_sc, tgt_sl, _remap_button_name(tgt_act, tgt_sc, tgt_sl))
					return
				if _is_modifier_keycode(code):
					_pending_modifier_key = ke.duplicate() as InputEventKey
					get_viewport().set_input_as_handled()
					return
				_pending_modifier_key = null
				_complete_remap_capture(ke)
				return
			if _pending_modifier_key != null and _is_modifier_keycode(code):
				var pending_code: Key = (
					_pending_modifier_key.physical_keycode
					if _pending_modifier_key.physical_keycode != 0
					else _pending_modifier_key.keycode
				)
				if pending_code == code:
					var standalone := InputEventKey.new()
					standalone.physical_keycode = code
					standalone.keycode = code
					standalone.pressed = true
					_complete_remap_capture(standalone)
					return
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if not mb.pressed:
				return
			_pending_modifier_key = null
			_complete_remap_capture(mb)
			return
		if event is InputEventJoypadButton:
			if (event as InputEventJoypadButton).pressed:
				get_viewport().set_input_as_handled()
			return
		return
	if _loading_layer != null and _loading_layer.visible:
		if _loading_focus_scope.handle_input(event):
			return
	elif _modal_layer != null and _modal_layer.visible:
		if _active_modal_kind == "tournament" and _active_tournament_tab == "roster":
			if _side_select_active and _side_select_panel != null and is_instance_valid(_side_select_panel):
				if _side_select_panel.handle_device_input(event):
					get_viewport().set_input_as_handled()
					return
			elif _is_local_2p_active():
				if _handle_dual_cursor_roster_input(event):
					get_viewport().set_input_as_handled()
					return
		if _modal_focus_scope.handle_input(event, _modal_scroll):
			return


func _unhandled_input(event: InputEvent) -> void:
	if not _awaiting_remap_action.is_empty():
		return
	if _id_me_terminal != null and is_instance_valid(_id_me_terminal) and _id_me_terminal.visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.physical_keycode == KEY_M or ke.keycode == KEY_M):
			var focus_owner: Control = get_viewport().gui_get_focus_owner()
			var typing_text: bool = (focus_owner is LineEdit) or (focus_owner is TextEdit)
			var allow_modal_mute: bool = (
				_modal_layer == null
				or not _modal_layer.visible
				or (_active_modal_kind == "settings" and _active_settings_tab == "audio")
			)
			if not typing_text and (_loading_layer == null or not _loading_layer.visible) and allow_modal_mute:
				get_viewport().set_input_as_handled()
				_toggle_title_music_mute()
				return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if _loading_layer != null and _loading_layer.visible:
			get_viewport().set_input_as_handled()
			cancel_async_scene_load()
		elif _modal_layer != null and _modal_layer.visible:
			get_viewport().set_input_as_handled()
			_close_modal()


func _toggle_title_music_mute() -> void:
	var now_muted: bool = AudioManager.toggle_music_mute()
	if not now_muted and AudioManager.get_current_track().is_empty():
		AudioManager.play_music("slug_lofi")
	_update_music_mute_button()


func _on_music_track_changed(_track_id: String, _is_playing: bool) -> void:
	_update_music_mute_button()
	if _active_modal_kind == "album" and _active_album_tab == "jukebox":
		_refresh_album_tab("jukebox")


func _on_music_mute_changed(_is_muted: bool) -> void:
	_update_music_mute_button()
	_sync_settings_audio_mute_ui()
	if _active_modal_kind == "album" and _active_album_tab == "jukebox":
		_refresh_album_tab("jukebox")


func _format_music_volume_label(volume: float, muted: bool) -> String:
	var pct_text: String = "%d%%" % int(roundf(volume * 100.0))
	return "%s (MUTO)" % pct_text if muted else pct_text


func _sync_settings_audio_mute_ui() -> void:
	var muted: bool = AudioManager.is_music_muted()
	if _settings_music_muted_chk != null and is_instance_valid(_settings_music_muted_chk):
		_settings_music_muted_chk.set_pressed_no_signal(muted)
	if _settings_music_value_lbl != null and is_instance_valid(_settings_music_value_lbl):
		_settings_music_value_lbl.text = _format_music_volume_label(GameState.music_volume, muted)
		UiThemeFactory.set_text_color(
			_settings_music_value_lbl, UiThemeFactory.COL_WARN if muted else UiThemeFactory.COL_TEXT
		)


func _update_music_mute_button() -> void:
	if _music_mute_btn == null or not is_instance_valid(_music_mute_btn):
		return
	var playing: bool = AudioManager.is_music_playing()
	var muted: bool = AudioManager.is_music_muted()
	var focus_sb := UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, UiThemeFactory.COL_FOCUS_BG, 2, 10)
	if muted or not playing:
		_music_mute_btn.text = "🔇  MUSICA: MUTO [M]  •  RIATTIVA" if muted else "🔇  MUSICA: FERMA [M]  •  AVVIA"
		UiThemeFactory.apply_button_states(
			_music_mute_btn,
			UiThemeFactory.make_button_style(UiThemeFactory.COL_WARN, Color(0.16, 0.12, 0.04, 0.88), 1),
			null,
			focus_sb
		)
		UiThemeFactory.set_text_color(_music_mute_btn, UiThemeFactory.COL_WARN)
	else:
		_music_mute_btn.text = "🔊  MUSICA: ON [M]  •  SILENZIA"
		UiThemeFactory.apply_button_states(
			_music_mute_btn,
			UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.18, 0.12, 0.88), 1),
			null,
			focus_sb
		)
		UiThemeFactory.set_text_color(_music_mute_btn, UiThemeFactory.COL_TEXT)


func _update_id_badge() -> void:
	if _id_badge_btn:
		_id_badge_btn.text = (
			tr("TITLE_ID_BADGE") % [GameState.agent_tag, GameState.compute_investigator_rank(), GameState.karma_label]
		)


func _refresh_static_ui_texts() -> void:
	var ver_upper: String = _get_build_version().to_upper()
	if _badge_lbl != null:
		_badge_lbl.text = tr("TITLE_BADGE") % ver_upper
	if _subtitle_lbl != null:
		_subtitle_lbl.text = tr("TITLE_SUBTITLE") % ver_upper
	if _status_pill_holder != null:
		for ch in _status_pill_holder.get_children():
			ch.queue_free()
		_status_pill_holder.add_child(
			UiThemeFactory.make_status_pill(tr("TITLE_STATUS_PILL") % ver_upper, UiThemeFactory.COL_ACCENT)
		)
	if _music_mute_btn != null:
		_music_mute_btn.tooltip_text = tr("TITLE_MUSIC_MUTE_TOOLTIP")
	for entry in _menu_buttons.values():
		var b: Button = entry.get("btn") as Button
		if b != null and is_instance_valid(b):
			b.text = tr(str(entry.get("key", "")))
	if _steam_lbl != null:
		_steam_lbl.text = (
			tr("TITLE_STEAM_FOOTER")
			% [tr("TITLE_STEAM_ONLINE") if SteamManager.is_online() else tr("TITLE_STEAM_OFFLINE"), ver_upper]
		)
	if _modal_close_btn != null:
		_modal_close_btn.text = tr("COMMON_CLOSE_ESC")
	if _loading_head_lbl != null:
		_loading_head_lbl.text = tr("TITLE_LOADING_HEADER")
	if _loading_cancel_btn != null:
		_loading_cancel_btn.text = tr("COMMON_CANCEL")
	if _loading_lbl != null and not _loading_active:
		_loading_lbl.text = tr("TITLE_LOADING_PREPARE")


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_static_ui_texts()
	_update_id_badge()
	if _modal_layer == null or not _modal_layer.visible:
		return
	match _active_modal_kind:
		"settings":
			var stab := _active_settings_tab
			_active_modal_kind = ""
			_open_settings_modal(stab if not stab.is_empty() else "video")
		"album":
			var atab := _active_album_tab
			_active_modal_kind = ""
			_open_album_modal(atab if not atab.is_empty() else "dossiers")
		"tournament":
			var ttab := _active_tournament_tab
			_active_modal_kind = ""
			_open_tournament_modal(ttab if not ttab.is_empty() else "roster")
		"bunker_files":
			_open_bunker_files_modal()
		"research":
			_open_research_modal()


func _clear_container_children(container: Node) -> void:
	if container == null or not is_instance_valid(container):
		return
	var children: Array[Node] = container.get_children()
	for c: Node in children:
		container.remove_child(c)
		c.queue_free()


func _clear_modal_body() -> void:
	_preview_rig = null
	_preview_mount = null
	_awaiting_remap_action = ""
	_awaiting_remap_scope = ""
	_awaiting_remap_slot = 0
	_pending_modifier_key = null
	_last_remap_info.clear()
	_remap_status_message = ""
	_remap_status_is_swap = false
	_remap_status_is_warning = false
	_active_modal_kind = ""
	_modal_tab_buttons.clear()
	_modal_tab_content = null
	_side_select_panel = null
	_side_select_active = false
	_roster_slot_buttons.clear()
	_roster_dual_status_lbl = null
	_roster_pick_p1_btn = null
	_roster_pick_p2_btn = null
	_roster_side_toggle_btn = null
	_roster_joy_axis_latches.clear()
	_clear_container_children(_modal_body)
	_sync_process_state()


func _show_modal(title_text: String, show_roster_bg: bool = false, initial_focus: Control = null) -> void:
	_modal_title.text = title_text
	if _modal_backdrop:
		_modal_backdrop.visible = show_roster_bg and _modal_backdrop.texture != null
	if _modal_scroll != null:
		_modal_scroll.scroll_vertical = 0
	_modal_layer.visible = true
	_modal_focus_scope.set_scroll_container(_modal_scroll)
	_modal_focus_scope.open(_modal_layer, initial_focus, _modal_close_btn, [_ui_root], _modal_body)


func _close_modal() -> void:
	AudioManager.play_sfx("ui_beep")
	_clear_modal_body()
	_active_modal_kind = ""
	_active_modal_tab = ""
	_active_modal_args = []
	if _modal_backdrop:
		_modal_backdrop.visible = false
	_modal_layer.visible = false
	_modal_focus_scope.close(true)
	overlay_closed.emit()


func _start_tournament_match(mode: String = "match") -> void:
	var p_id := _selected_roster_id
	if not GameDatabase.TOURNAMENT_PLAYABLE_IDS.has(p_id):
		p_id = "nastysean"
	var opp_id := _selected_opponent_id
	var valid_opp := false
	for op in GameDatabase.TOURNAMENT_OPPONENTS:
		if str(op.get("id", "")) == opp_id:
			valid_opp = true
			break
	if not valid_opp:
		opp_id = "sonny_sawjer"
	var launch_p2_mode: String = _selected_p2_mode if mode == "match" else "cpu"
	var launch_p1_scheme: String = _p1_control_scheme
	var launch_p2_scheme: String = _p2_control_scheme if mode == "match" else "cpu"
	var launch_p1_dev: int = _p1_device_id
	var launch_p2_dev: int = _p2_device_id if mode == "match" else -1
	if mode != "match":
		if launch_p1_scheme == "kb_shared_p1" or launch_p1_scheme == "kb_shared_p2" or launch_p1_scheme == "kbm_only":
			launch_p1_scheme = "p1_default"
			launch_p1_dev = -1
	GameState.pending_match = {
		"player_id": p_id,
		"form_id": _selected_form_id,
		"opponent_id": opp_id,
		"arena_id": _selected_arena_id,
		"mode": mode,
		"best_of": _selected_best_of,
		"dummy_mode": _selected_dummy_mode,
		"cage_enabled": GameState.owl_cave_cage_enabled,
		"p2_control_mode": launch_p2_mode,
		"p1_control_scheme": launch_p1_scheme,
		"p2_control_scheme": launch_p2_scheme,
		"p1_device_id": launch_p1_dev,
		"p2_device_id": launch_p2_dev,
		"ai_difficulty": GameState.ai_difficulty,
	}
	var err := request_async_scene_load(TOURNAMENT_SCENE_PATH)
	if err != OK:
		var delegated_to_router: bool = _overlay_mode and has_node("/root/HubSceneRouter")
		if not delegated_to_router:
			var reason: String = (
				"busy" if err == ERR_BUSY else ("not_found" if err == ERR_FILE_NOT_FOUND else "request_failed")
			)
			printerr("[TitleScreen] Errore avvio match (%d): %s" % [int(err), TOURNAMENT_SCENE_PATH])
			if has_node("/root/RuntimeRecoveryOverlay"):
				_emit_scene_load_failure(TOURNAMENT_SCENE_PATH, reason, err)
			else:
				_open_load_error_modal(
					"ERRORE CARICAMENTO SCENA",
					"Impossibile avviare il caricamento dell'arena. Puoi riprovare oppure tornare all'Hub.",
					TOURNAMENT_SCENE_PATH
				)


func _start_training_room() -> void:
	_start_tournament_match("training")


func _start_combat_tutorial(start_index: int = 0, single_lesson: bool = false) -> void:
	var p_id: String = _selected_roster_id
	if not GameDatabase.TOURNAMENT_PLAYABLE_IDS.has(p_id):
		p_id = "nastysean"
	GameState.pending_match = {
		"player_id": p_id,
		"form_id": _selected_form_id,
		"opponent_id": "mokujin",
		"arena_id": _selected_arena_id,
		"mode": "tutorial",
		"best_of": 3,
		"dummy_mode": "stand",
		"cage_enabled": GameState.owl_cave_cage_enabled,
		"p2_control_mode": "cpu",
		"ai_difficulty": GameState.ai_difficulty,
		"tutorial_lesson_index": maxi(0, start_index),
		"tutorial_single_lesson": single_lesson,
		"return_overlay": "tutorial",
	}
	var err: Error = request_async_scene_load(TOURNAMENT_SCENE_PATH)
	if err != OK:
		var delegated_to_router: bool = _overlay_mode and has_node("/root/HubSceneRouter")
		if not delegated_to_router:
			var reason: String = (
				"busy" if err == ERR_BUSY else ("not_found" if err == ERR_FILE_NOT_FOUND else "request_failed")
			)
			printerr("[TitleScreen] Errore avvio tutorial (%d): %s" % [int(err), TOURNAMENT_SCENE_PATH])
			if has_node("/root/RuntimeRecoveryOverlay"):
				_emit_scene_load_failure(TOURNAMENT_SCENE_PATH, reason, err)
			else:
				_open_load_error_modal(
					"ERRORE CARICAMENTO SCENA",
					"Impossibile avviare il Combat Tutorial. Puoi riprovare oppure tornare all'Hub.",
					TOURNAMENT_SCENE_PATH
				)


func _open_load_error_modal(
	title_text: String, desc_text: String, retry_scene_path: String = TOURNAMENT_SCENE_PATH
) -> void:
	_clear_modal_body()
	_active_modal_kind = "load_error"
	var pill := UiThemeFactory.make_status_pill("ERRORE CARICAMENTO", UiThemeFactory.COL_DANGER)
	_modal_body.add_child(pill)

	var lbl := UiThemeFactory.make_label(desc_text, "body", UiThemeFactory.COL_TEXT)
	_modal_body.add_child(lbl)

	var actions := UiThemeFactory.make_hbox(12)
	_modal_body.add_child(actions)

	var retry_btn := Button.new()
	retry_btn.name = "LoadErrorRetryBtn"
	retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry_btn.text = "RIPROVA"
	retry_btn.pressed.connect(
		func() -> void:
			_close_modal()
			if not retry_scene_path.is_empty():
				request_async_scene_load(retry_scene_path)
	)
	actions.add_child(retry_btn)

	var hub_btn := Button.new()
	hub_btn.name = "LoadErrorHubBtn"
	hub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub_btn.text = "TORNA ALL'HUB"
	hub_btn.pressed.connect(
		func() -> void:
			_close_modal()
			if not _overlay_mode and has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("return_to_hub")
	)
	actions.add_child(hub_btn)

	_show_modal(title_text, false, retry_btn)


func _ensure_id_me_terminal() -> void:
	if _id_me_terminal == null or not is_instance_valid(_id_me_terminal):
		_id_me_terminal = IdMeTerminalOverlay.new()
		_id_me_terminal.z_index = 20
		add_child(_id_me_terminal)
	if not _id_me_terminal.overlay_closed.is_connected(_on_id_me_terminal_closed):
		_id_me_terminal.overlay_closed.connect(_on_id_me_terminal_closed)
	if not _id_me_terminal.onboarding_completed.is_connected(_on_id_me_onboarding_completed):
		_id_me_terminal.onboarding_completed.connect(_on_id_me_onboarding_completed)


func _open_id_me_terminal(initial_tab: String = "identity") -> void:
	_ensure_id_me_terminal()
	if _modal_layer != null and _modal_layer.visible:
		_clear_modal_body()
		_modal_layer.visible = false
		_modal_focus_scope.close(false)
	if has_node("/root/GameState") and not GameState.profile_registered:
		_id_me_terminal.open_onboarding(true)
	else:
		_id_me_terminal.open_dossier(initial_tab)


func _on_id_me_onboarding_completed(_uid: String) -> void:
	_update_id_badge()
	overlay_closed.emit()


func _on_id_me_terminal_closed() -> void:
	_update_id_badge()
	overlay_closed.emit()


func get_id_me_terminal() -> IdMeTerminalOverlay:
	return _id_me_terminal


func _tab_content_root() -> VBoxContainer:
	if _modal_tab_content != null and is_instance_valid(_modal_tab_content):
		return _modal_tab_content
	return _modal_body


func _add_settings_row(label_text: String) -> HBoxContainer:
	var row := UiThemeFactory.make_hbox(12)
	_tab_content_root().add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(260, 0)
	row.add_child(lbl)
	return row


func _refresh_settings_tab_styles() -> void:
	for tab_def: Dictionary in [
		{"id": "video", "label": tr("SETTINGS_TAB_VIDEO")},
		{"id": "audio", "label": tr("SETTINGS_TAB_AUDIO")},
		{"id": "controls", "label": tr("SETTINGS_TAB_CONTROLS")},
		{"id": "accessibility", "label": tr("SETTINGS_TAB_ACCESSIBILITY")},
	]:
		var tid: String = str(tab_def["id"])
		var b: Button = _modal_tab_buttons.get(tid, null) as Button
		if b == null or not is_instance_valid(b):
			continue
		b.text = str(tab_def["label"]) + ("  ●" if _active_settings_tab == tid else "")
		UiThemeFactory.style_tab_button(b, _active_settings_tab == tid, UiThemeFactory.COL_ACCENT)


func _wire_modal_focus_neighbors(ordered_tab_ids: Array[String], grid_columns: int = 1) -> void:
	var tab_ctrls: Array[Control] = []
	for tid: String in ordered_tab_ids:
		var tb: Control = _modal_tab_buttons.get(tid, null) as Control
		if tb != null and is_instance_valid(tb):
			tab_ctrls.append(tb)
	UiFocusManager.wire_horizontal_chain(tab_ctrls, false)
	if _modal_close_btn != null and is_instance_valid(_modal_close_btn) and not tab_ctrls.is_empty():
		UiFocusManager.link_vertical([_modal_close_btn], tab_ctrls)

	if _modal_tab_content == null or not is_instance_valid(_modal_tab_content):
		return
	var content_ctrls: Array[Control] = UiFocusManager.collect_focusables(_modal_tab_content)
	if content_ctrls.is_empty():
		for tb: Control in tab_ctrls:
			UiFocusManager.set_neighbor(tb, SIDE_BOTTOM, null)
		return
	if grid_columns > 1:
		UiFocusManager.wire_grid_neighbors(content_ctrls, grid_columns, false, false)
		UiFocusManager.link_vertical(tab_ctrls, content_ctrls.slice(0, mini(grid_columns, content_ctrls.size())))
	else:
		UiFocusManager.wire_vertical_chain(content_ctrls, false)
		if not tab_ctrls.is_empty():
			UiFocusManager.link_vertical(tab_ctrls, [content_ctrls[0]])


func _refresh_settings_tab(active_tab: String, restore_focus_name: String = "") -> void:
	if _active_modal_kind != "settings" or _modal_tab_content == null or not is_instance_valid(_modal_tab_content):
		_open_settings_modal(active_tab)
		return
	var target_key: String = restore_focus_name
	if target_key.is_empty() and _active_settings_tab == active_tab:
		target_key = _modal_focus_scope.capture_focus_key(_modal_tab_content)
	_active_settings_tab = active_tab
	_refresh_settings_tab_styles()
	_clear_container_children(_modal_tab_content)
	match _active_settings_tab:
		"video":
			_build_settings_video_tab()
		"audio":
			_build_settings_audio_tab()
		"controls":
			_build_settings_controls_tab()
		"accessibility":
			_build_settings_accessibility_tab()
	_wire_modal_focus_neighbors(["video", "audio", "controls", "accessibility"], 1)
	if not target_key.is_empty():
		var fallback_tab: Control = _modal_tab_buttons.get(_active_settings_tab, null) as Control
		if not _modal_focus_scope.restore_focus_by_key(_modal_tab_content, target_key, fallback_tab):
			var target_ctrl: Control = UiFocusManager.find_control_by_name(_modal_tab_content, target_key)
			if target_ctrl != null:
				UiFocusManager.grab_focus_deferred(target_ctrl)
			elif fallback_tab != null:
				UiFocusManager.grab_focus_deferred(fallback_tab)


func _open_settings_modal(active_tab: String = "video") -> void:
	if _active_modal_kind == "settings" and _modal_tab_content != null and is_instance_valid(_modal_tab_content):
		_refresh_settings_tab(active_tab)
		return
	_clear_modal_body()
	_active_modal_kind = "settings"
	_active_settings_tab = active_tab

	var lang_row := UiThemeFactory.make_hbox(12)
	_modal_body.add_child(lang_row)
	var lang_lbl := Label.new()
	lang_lbl.text = tr("SETTINGS_LANGUAGE")
	lang_lbl.custom_minimum_size = Vector2(260, 0)
	lang_row.add_child(lang_lbl)
	var lang_opt := OptionButton.new()
	lang_opt.name = "LanguageSelect"
	lang_opt.custom_minimum_size = Vector2(240, 32)
	var lang_sel := 0
	for i in range(GameState.LOCALE_OPTIONS.size()):
		var opt: Dictionary = GameState.LOCALE_OPTIONS[i]
		lang_opt.add_item(str(opt["label"]), i)
		if str(opt["id"]) == GameState.locale:
			lang_sel = i
	lang_opt.selected = lang_sel
	lang_opt.item_selected.connect(
		func(idx: int):
			var chosen := str(GameState.LOCALE_OPTIONS[idx]["id"])
			AudioManager.play_sfx("ui_select")
			GameState.set_locale(chosen, true)
	)
	lang_row.add_child(lang_opt)

	var tabs := UiThemeFactory.make_hbox(8)
	_modal_body.add_child(tabs)

	for t: Dictionary in [
		{"id": "video", "label": tr("SETTINGS_TAB_VIDEO")},
		{"id": "audio", "label": tr("SETTINGS_TAB_AUDIO")},
		{"id": "controls", "label": tr("SETTINGS_TAB_CONTROLS")},
		{"id": "accessibility", "label": tr("SETTINGS_TAB_ACCESSIBILITY")},
	]:
		var tid: String = str(t["id"])
		var b := Button.new()
		b.name = "SettingsTab_" + tid
		b.pressed.connect(
			func() -> void:
				AudioManager.play_sfx("ui_beep")
				_refresh_settings_tab(tid)
		)
		tabs.add_child(b)
		_modal_tab_buttons[tid] = b

	_modal_tab_content = UiThemeFactory.make_vbox(10)
	_modal_tab_content.name = "SettingsTabContent"
	_modal_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_child(_modal_tab_content)

	_refresh_settings_tab(active_tab)
	var initial_tab_btn: Control = _modal_tab_buttons.get(_active_settings_tab, null) as Control
	_show_modal(tr("SETTINGS_MODAL_TITLE"), false, initial_tab_btn)


func _build_settings_video_tab() -> void:
	var preset_row := _add_settings_row(tr("SETTINGS_VIDEO_PRESET"))
	var preset_opt := OptionButton.new()
	preset_opt.name = "VideoPresetOption"
	preset_opt.custom_minimum_size = Vector2(240, 32)
	var p_sel := 2
	for i in range(PRESET_OPTIONS.size()):
		preset_opt.add_item(tr(str(PRESET_OPTIONS[i]["label"])), i)
		if str(PRESET_OPTIONS[i]["id"]) == GameState.graphics_preset:
			p_sel = i
	preset_opt.selected = p_sel
	preset_opt.item_selected.connect(
		func(idx: int):
			GameState.set_setting("graphics_preset", str(PRESET_OPTIONS[idx]["id"]))
			AudioManager.play_sfx("ui_select")
			_refresh_settings_tab("video", "VideoPresetOption")
	)
	preset_row.add_child(preset_opt)

	var res_row := _add_settings_row(tr("SETTINGS_VIDEO_RESOLUTION"))
	var res_opt := OptionButton.new()
	res_opt.name = "VideoResOption"
	res_opt.custom_minimum_size = Vector2(240, 32)
	for i in range(GameState.VIDEO_RESOLUTIONS.size()):
		var rv: Vector2i = GameState.VIDEO_RESOLUTIONS[i]
		res_opt.add_item("%dx%d" % [rv.x, rv.y], i)
	res_opt.selected = clampi(GameState.resolution_index, 0, GameState.VIDEO_RESOLUTIONS.size() - 1)
	res_opt.item_selected.connect(
		func(idx: int):
			GameState.set_setting("resolution_index", idx)
			AudioManager.play_sfx("ui_beep")
	)
	res_row.add_child(res_opt)

	var wm_row := _add_settings_row(tr("SETTINGS_VIDEO_WINDOW_MODE"))
	var wm_opt := OptionButton.new()
	wm_opt.name = "VideoWindowModeOption"
	wm_opt.custom_minimum_size = Vector2(240, 32)
	var wm_sel := 0
	for i in range(WINDOW_MODE_OPTIONS.size()):
		wm_opt.add_item(tr(str(WINDOW_MODE_OPTIONS[i]["label"])), i)
		if str(WINDOW_MODE_OPTIONS[i]["id"]) == GameState.window_mode:
			wm_sel = i
	wm_opt.selected = wm_sel
	wm_opt.item_selected.connect(
		func(idx: int):
			GameState.set_setting("window_mode", str(WINDOW_MODE_OPTIONS[idx]["id"]))
			AudioManager.play_sfx("ui_beep")
	)
	wm_row.add_child(wm_opt)

	var sc_row := _add_settings_row(tr("SETTINGS_VIDEO_UPSCALING"))
	var sc_opt := OptionButton.new()
	sc_opt.name = "VideoScalingOption"
	sc_opt.custom_minimum_size = Vector2(240, 32)
	var sc_sel := 2
	for i in range(SCALING_MODE_OPTIONS.size()):
		sc_opt.add_item(str(SCALING_MODE_OPTIONS[i]["label"]), i)
		if str(SCALING_MODE_OPTIONS[i]["id"]) == GameState.scaling_3d_mode:
			sc_sel = i
	sc_opt.selected = sc_sel
	sc_opt.item_selected.connect(
		func(idx: int):
			GameState.set_setting("scaling_3d_mode", str(SCALING_MODE_OPTIONS[idx]["id"]))
			AudioManager.play_sfx("ui_beep")
	)
	sc_row.add_child(sc_opt)

	var scale_row := _add_settings_row(tr("SETTINGS_VIDEO_SCALE_3D"))
	var scale_sl := HSlider.new()
	scale_sl.name = "VideoScaleSlider"
	scale_sl.min_value = 0.50
	scale_sl.max_value = 1.00
	scale_sl.step = 0.05
	scale_sl.value = GameState.scaling_3d_scale
	scale_sl.custom_minimum_size = Vector2(260, 24)
	var scale_val := Label.new()
	scale_val.text = "%d%%" % int(roundf(GameState.scaling_3d_scale * 100.0))
	scale_val.custom_minimum_size = Vector2(60, 0)
	scale_sl.value_changed.connect(
		func(v: float):
			scale_val.text = "%d%%" % int(roundf(v * 100.0))
			GameState.set_setting("scaling_3d_scale", v)
	)
	scale_row.add_child(scale_sl)
	scale_row.add_child(scale_val)

	var fps_row := _add_settings_row(tr("SETTINGS_VIDEO_FPS_CAP"))
	var fps_opt := OptionButton.new()
	fps_opt.name = "VideoFpsOption"
	fps_opt.custom_minimum_size = Vector2(240, 32)
	var fps_sel := 0
	for i in range(GameState.FPS_CAP_OPTIONS.size()):
		var cap: int = int(GameState.FPS_CAP_OPTIONS[i])
		fps_opt.add_item(tr("SETTINGS_VIDEO_FPS_UNLIMITED") if cap == 0 else ("%d FPS" % cap), i)
		if cap == GameState.fps_cap:
			fps_sel = i
	fps_opt.selected = fps_sel
	fps_opt.item_selected.connect(
		func(idx: int):
			GameState.set_setting("fps_cap", int(GameState.FPS_CAP_OPTIONS[idx]))
			AudioManager.play_sfx("ui_beep")
	)
	fps_row.add_child(fps_opt)

	var toggles := [
		{"key": "vsync_enabled", "label": tr("SETTINGS_VIDEO_VSYNC"), "val": GameState.vsync_enabled},
		{"key": "auto_camera", "label": tr("SETTINGS_VIDEO_AUTO_CAMERA"), "val": GameState.auto_camera},
		{"key": "outline_enabled", "label": tr("SETTINGS_VIDEO_OUTLINE"), "val": GameState.outline_enabled},
		{"key": "gore_enabled", "label": tr("SETTINGS_VIDEO_GORE"), "val": GameState.gore_enabled},
		{"key": "bloom_enabled", "label": tr("SETTINGS_VIDEO_BLOOM"), "val": GameState.bloom_enabled},
		{"key": "ssao_enabled", "label": tr("SETTINGS_VIDEO_SSAO"), "val": GameState.ssao_enabled},
		{
			"key": "volumetric_fog_enabled",
			"label": tr("SETTINGS_VIDEO_VOL_FOG"),
			"val": GameState.volumetric_fog_enabled
		},
	]
	for t in toggles:
		var chk := CheckButton.new()
		chk.name = "VideoToggle_" + str(t["key"])
		chk.text = str(t["label"])
		chk.button_pressed = bool(t["val"])
		var tkey := str(t["key"])
		chk.toggled.connect(
			func(pressed: bool):
				GameState.set_setting(tkey, pressed)
				AudioManager.play_sfx("ui_beep")
		)
		_tab_content_root().add_child(chk)


func _build_settings_audio_tab() -> void:
	_settings_music_muted_chk = null
	_settings_music_value_lbl = null
	var sliders := [
		{"key": "master_volume", "label": tr("SETTINGS_AUDIO_MASTER"), "val": GameState.master_volume},
		{"key": "music_volume", "label": tr("SETTINGS_AUDIO_MUSIC"), "val": GameState.music_volume},
		{"key": "voice_volume", "label": tr("SETTINGS_AUDIO_VOICE"), "val": GameState.voice_volume},
		{"key": "sfx_volume", "label": tr("SETTINGS_AUDIO_SFX"), "val": GameState.sfx_volume},
		{"key": "ambience_volume", "label": tr("SETTINGS_AUDIO_AMBIENCE"), "val": GameState.ambience_volume},
		{"key": "ui_volume", "label": tr("SETTINGS_AUDIO_UI"), "val": GameState.ui_volume},
	]
	for s in sliders:
		var skey := str(s["key"])
		var row := _add_settings_row(str(s["label"]))
		var sl := HSlider.new()
		sl.name = "AudioSlider_" + skey
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(s["val"])
		sl.custom_minimum_size = Vector2(280, 24)
		var pct := Label.new()
		pct.name = "AudioValue_" + skey
		if skey == "music_volume":
			pct.text = _format_music_volume_label(float(s["val"]), GameState.music_muted)
			UiThemeFactory.set_text_color(
				pct, UiThemeFactory.COL_WARN if GameState.music_muted else UiThemeFactory.COL_TEXT
			)
			_settings_music_value_lbl = pct
		else:
			pct.text = "%d%%" % int(roundf(float(s["val"]) * 100.0))
		pct.custom_minimum_size = Vector2(60, 0)
		sl.value_changed.connect(
			func(v: float):
				if skey == "music_volume":
					pct.text = _format_music_volume_label(v, GameState.music_muted)
				else:
					pct.text = "%d%%" % int(roundf(v * 100.0))
				GameState.set_setting(skey, v)
		)
		row.add_child(sl)
		row.add_child(pct)

	var music_muted_chk := CheckButton.new()
	music_muted_chk.name = "AudioMusicMutedCheck"
	music_muted_chk.text = "Silenzia musica (Muto) [M]"
	music_muted_chk.button_pressed = GameState.music_muted
	music_muted_chk.toggled.connect(
		func(pressed: bool):
			AudioManager.set_music_muted(pressed)
			if not pressed and AudioManager.get_current_track().is_empty():
				AudioManager.play_music("slug_lofi")
			AudioManager.play_sfx("ui_beep")
	)
	_settings_music_muted_chk = music_muted_chk
	_tab_content_root().add_child(music_muted_chk)

	var autoplay_chk := CheckButton.new()
	autoplay_chk.name = "AutoplayTitleMusicCheck"
	autoplay_chk.text = "Avvia musica automaticamente nella schermata iniziale"
	autoplay_chk.button_pressed = GameState.autoplay_title_music
	autoplay_chk.toggled.connect(
		func(pressed: bool):
			GameState.set_setting("autoplay_title_music", pressed)
			AudioManager.play_sfx("ui_beep")
	)
	_tab_content_root().add_child(autoplay_chk)


func _build_settings_controls_tab() -> void:
	var tab_root: VBoxContainer = _tab_content_root()

	# 1. Fascia controlli compatta superiore (Preset PC, Deadzone, Vibrazione)
	var strip_panel := PanelContainer.new()
	var strip_sb := UiThemeFactory.make_panel_style(
		Color(1.0, 1.0, 1.0, 0.14), Color(0.055, 0.078, 0.105, 0.88), 1, 14, 12, 8
	)
	UiThemeFactory.apply_panel_style(strip_panel, strip_sb)
	tab_root.add_child(strip_panel)

	var strip_vb := UiThemeFactory.make_vbox(6)
	strip_panel.add_child(strip_vb)

	var toggles_row := UiThemeFactory.make_hbox(18)
	strip_vb.add_child(toggles_row)

	var preset_chk := CheckButton.new()
	preset_chk.name = "ControlsPresetCheck"
	preset_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_chk.text = tr("SETTINGS_CONTROLS_KB_ONLY")
	preset_chk.button_pressed = GameState.input_preset == "keyboard_only"
	preset_chk.toggled.connect(
		func(pressed: bool):
			var preset_id := "keyboard_only" if pressed else "pc_primary"
			GameState.set_setting("input_preset", preset_id)
			_last_remap_info.clear()
			_remap_status_is_swap = false
			_remap_status_is_warning = false
			_remap_status_message = (
				tr("SETTINGS_REMAP_PRESET_UPDATED_FMT")
				% (tr("SETTINGS_PRESET_KB_ONLY_SHORT") if pressed else tr("SETTINGS_PRESET_KBM_SHORT"))
			)
			AudioManager.play_sfx("ui_beep")
			_refresh_settings_tab("controls", "ControlsPresetCheck")
	)
	toggles_row.add_child(preset_chk)

	var vib_chk := CheckButton.new()
	vib_chk.name = "ControlsVibrationCheck"
	vib_chk.text = tr("SETTINGS_CONTROLS_VIBRATION")
	vib_chk.button_pressed = GameState.vibration_enabled
	vib_chk.toggled.connect(
		func(pressed: bool):
			GameState.set_setting("vibration_enabled", pressed)
			AudioManager.play_sfx("ui_beep")
	)
	toggles_row.add_child(vib_chk)

	var hc: bool = UiThemeFactory.is_high_contrast()
	var dz_row := UiThemeFactory.make_hbox(12)
	strip_vb.add_child(dz_row)

	var dz_title := UiThemeFactory.make_label(
		tr("SETTINGS_CONTROLS_DEADZONE"),
		"label",
		UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_MUTED,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	dz_title.custom_minimum_size = Vector2(220, 0)
	dz_row.add_child(dz_title)

	var dz_sl := HSlider.new()
	dz_sl.name = "ControlsDeadzoneSlider"
	dz_sl.min_value = 0.10
	dz_sl.max_value = 0.50
	dz_sl.step = 0.05
	dz_sl.value = GameState.stick_deadzone
	dz_sl.custom_minimum_size = Vector2(260, 22)
	var dz_lbl := UiThemeFactory.make_label(
		"%d%%" % int(roundf(GameState.stick_deadzone * 100.0)),
		"label",
		UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_ACCENT,
		UiThemeFactory.MAX_TEXT_SCALE,
		false
	)
	dz_lbl.name = "ControlsDeadzoneValueLabel"
	dz_lbl.custom_minimum_size = Vector2(56, 0)
	dz_sl.value_changed.connect(
		func(v: float):
			dz_lbl.text = "%d%%" % int(roundf(v * 100.0))
			GameState.set_setting("stick_deadzone", v)
	)
	dz_row.add_child(dz_sl)
	dz_row.add_child(dz_lbl)

	# 2. Banner istruzioni (ciano) + conferma scambio conflitti (verde fosforo)
	var hint_text := ""
	if not _awaiting_remap_action.is_empty():
		var awaiting_scope_lbl := (
			tr("SETTINGS_REMAP_SCOPE_CONTROLLER")
			if _awaiting_remap_scope == InputManager.BINDING_SCOPE_GAMEPAD
			else tr("SETTINGS_REMAP_SCOPE_PC")
		)
		var awaiting_action_lbl := _awaiting_remap_action
		for e_it in InputManager.REMAPPABLE_ACTIONS:
			if str(e_it.get("action", "")) == _awaiting_remap_action:
				awaiting_action_lbl = InputManager.get_action_label(e_it)
				break
		hint_text = tr("SETTINGS_REMAP_LISTENING_FMT") % [awaiting_action_lbl, awaiting_scope_lbl]
	else:
		hint_text = tr("SETTINGS_CONTROLS_REMAP_HINT")
	var hint := UiThemeFactory.make_label(hint_text, "label", UiThemeFactory.COL_CYAN)
	hint.name = "ControlsRemapHintLabel"
	tab_root.add_child(hint)

	if not _remap_status_message.is_empty():
		var status_panel := PanelContainer.new()
		status_panel.name = "ControlsRemapStatusBanner"
		var border_col: Color = (
			UiThemeFactory.COL_DANGER
			if _remap_status_is_warning
			else (UiThemeFactory.COL_ACCENT if _remap_status_is_swap else UiThemeFactory.COL_CYAN)
		)
		var bg_col: Color = (
			Color(0.22, 0.05, 0.06, 0.90)
			if _remap_status_is_warning
			else (Color(0.04, 0.16, 0.08, 0.90) if _remap_status_is_swap else Color(0.04, 0.14, 0.20, 0.88))
		)
		var status_sb := UiThemeFactory.make_panel_style(border_col, bg_col, 1, 14, 12, 6)
		UiThemeFactory.apply_panel_style(status_panel, status_sb)
		tab_root.add_child(status_panel)

		var status_lbl := UiThemeFactory.make_label(_remap_status_message, "label", border_col)
		status_lbl.name = "ControlsRemapStatusLabel"
		status_panel.add_child(status_lbl)

	# 3. Tabella rimappatura a doppia colonna con slot Primario/Secondario e Unbind
	var header_panel := PanelContainer.new()
	header_panel.name = "ControlsTableHeader"
	var header_sb := UiThemeFactory.make_panel_style(
		Color(1.0, 1.0, 1.0, 0.14), Color(0.04, 0.06, 0.085, 0.94), 1, 14, 12, 6
	)
	UiThemeFactory.apply_panel_style(header_panel, header_sb)
	tab_root.add_child(header_panel)

	var header_row := UiThemeFactory.make_hbox(12)
	header_panel.add_child(header_row)

	var muted_col: Color = UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_MUTED
	var h_action := UiThemeFactory.make_label(
		tr("SETTINGS_REMAP_COL_ACTION"), "caption", muted_col, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	h_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(h_action)

	var h_pc := UiThemeFactory.make_label(
		tr("SETTINGS_REMAP_COL_PC"), "caption", muted_col, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	h_pc.custom_minimum_size = Vector2(256, 0)
	h_pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_row.add_child(h_pc)

	var h_gp := UiThemeFactory.make_label(
		tr("SETTINGS_REMAP_COL_CONTROLLER"), "caption", muted_col, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	h_gp.custom_minimum_size = Vector2(256, 0)
	h_gp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_row.add_child(h_gp)

	var table_scroll := ScrollContainer.new()
	table_scroll.name = "ControlsRemapScroll"
	table_scroll.custom_minimum_size = Vector2(0, 215 if not _remap_status_message.is_empty() else 252)
	table_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table_scroll.follow_focus = true
	tab_root.add_child(table_scroll)

	var table_vb := UiThemeFactory.make_vbox(3)
	table_vb.name = "ControlsRemapTable"
	table_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_scroll.add_child(table_vb)

	var updated_action: String = str(_last_remap_info.get("action", ""))
	var updated_scope: String = str(_last_remap_info.get("scope", ""))
	var updated_slot: int = int(_last_remap_info.get("slot", 0))
	var swapped_action: String = (
		str(_last_remap_info.get("swapped_action", "")) if bool(_last_remap_info.get("swapped", false)) else ""
	)
	var last_category: String = ""
	var cat_label_keys: Dictionary = {
		"combat": "SETTINGS_REMAP_CAT_COMBAT",
		"movement": "SETTINGS_REMAP_CAT_MOVEMENT",
		"camera": "SETTINGS_REMAP_CAT_CAMERA",
		"hub_world": "SETTINGS_REMAP_CAT_HUB_WORLD",
		"menus_training": "SETTINGS_REMAP_CAT_MENUS_TRAINING",
	}

	for i in range(InputManager.REMAPPABLE_ACTIONS.size()):
		var entry: Dictionary = InputManager.REMAPPABLE_ACTIONS[i]
		var action_id := str(entry["action"])
		var cat_id := str(entry.get("category", "combat"))
		if cat_id != last_category:
			last_category = cat_id
			var cat_hdr := UiThemeFactory.make_label(
				tr(str(cat_label_keys.get(cat_id, "SETTINGS_REMAP_CAT_COMBAT"))),
				"caption",
				UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_CYAN,
				UiThemeFactory.MAX_TEXT_SCALE,
				false
			)
			cat_hdr.name = "RemapCatHeader_" + cat_id
			table_vb.add_child(cat_hdr)

		var is_updated_row: bool = action_id == updated_action
		var row_bg: Color = Color(0.06, 0.088, 0.118, 0.72) if (i % 2 == 1) else Color(0.042, 0.062, 0.086, 0.52)
		var row_border: Color = UiThemeFactory.COL_CYAN if is_updated_row else Color(1.0, 1.0, 1.0, 0.08)

		var row_panel := PanelContainer.new()
		row_panel.name = "RemapRow_" + action_id
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row_sb := UiThemeFactory.make_panel_style(row_border, row_bg, 1, 14, 12, 4)
		UiThemeFactory.apply_panel_style(row_panel, row_sb)
		table_vb.add_child(row_panel)

		var row := UiThemeFactory.make_hbox(12)
		row_panel.add_child(row)

		var label_box := UiThemeFactory.make_hbox(8)
		label_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label_box)

		var act_lbl := UiThemeFactory.make_label(
			InputManager.get_action_label(entry),
			"body",
			UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT,
			UiThemeFactory.MAX_TEXT_SCALE,
			false
		)
		label_box.add_child(act_lbl)

		if is_updated_row:
			var badge := UiThemeFactory.make_label(
				tr("SETTINGS_REMAP_BADGE_UPDATED"),
				"caption",
				UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_CYAN,
				UiThemeFactory.MAX_TEXT_SCALE,
				false
			)
			label_box.add_child(badge)
		elif not swapped_action.is_empty() and action_id == swapped_action:
			var swap_badge := UiThemeFactory.make_label(
				tr("SETTINGS_REMAP_BADGE_SWAPPED"),
				"caption",
				UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_ACCENT,
				UiThemeFactory.MAX_TEXT_SCALE,
				false
			)
			label_box.add_child(swap_badge)

		for scope in [InputManager.BINDING_SCOPE_PC, InputManager.BINDING_SCOPE_GAMEPAD]:
			var scope_box := UiThemeFactory.make_hbox(4)
			scope_box.custom_minimum_size = Vector2(256, 30)
			row.add_child(scope_box)

			for slot_idx in range(InputManager.BINDING_SLOT_COUNT):
				var rbtn := Button.new()
				rbtn.name = _remap_button_name(action_id, scope, slot_idx)
				rbtn.custom_minimum_size = Vector2(110 if slot_idx == 0 else 106, 30)
				rbtn.clip_text = true
				var is_listening: bool = (
					_awaiting_remap_action == action_id
					and _awaiting_remap_scope == scope
					and _awaiting_remap_slot == slot_idx
				)
				var is_updated_cell: bool = (
					action_id == updated_action
					and scope == updated_scope
					and (updated_slot == slot_idx or updated_slot < 0)
				)
				var is_swapped_cell: bool = (
					not swapped_action.is_empty() and action_id == swapped_action and scope == updated_scope
				)
				if is_listening:
					rbtn.text = "[ ... ]"
					UiThemeFactory.style_remap_slot_button(rbtn, "listening")
				elif is_updated_cell:
					rbtn.text = InputManager.get_action_slot_binding_label(action_id, scope, slot_idx)
					UiThemeFactory.style_remap_slot_button(rbtn, "updated")
				elif is_swapped_cell:
					rbtn.text = InputManager.get_action_slot_binding_label(action_id, scope, slot_idx)
					UiThemeFactory.style_remap_slot_button(rbtn, "swapped")
				else:
					rbtn.text = InputManager.get_action_slot_binding_label(action_id, scope, slot_idx)
					UiThemeFactory.style_remap_slot_button(rbtn, "normal")
				rbtn.pressed.connect(
					func():
						_awaiting_remap_action = action_id
						_awaiting_remap_scope = scope
						_awaiting_remap_slot = slot_idx
						_pending_modifier_key = null
						AudioManager.play_sfx("ui_beep")
						_refresh_settings_tab("controls", _remap_button_name(action_id, scope, slot_idx))
				)
				scope_box.add_child(rbtn)

			var ubtn := Button.new()
			ubtn.name = _unbind_button_name(action_id, scope)
			ubtn.text = "×"
			ubtn.tooltip_text = tr("SETTINGS_REMAP_UNBIND_TOOLTIP")
			ubtn.custom_minimum_size = Vector2(32, 30)
			UiThemeFactory.style_remap_slot_button(ubtn, "unbind")
			ubtn.pressed.connect(
				func(): _handle_unbind_action(action_id, scope, -1, _unbind_button_name(action_id, scope))
			)
			scope_box.add_child(ubtn)

	# 4. Barra azioni footer con reset separati per PC, Controller e Tutto
	var footer_row := UiThemeFactory.make_hbox(10)
	footer_row.name = "ControlsFooterBar"
	tab_root.add_child(footer_row)

	var footer_tag := UiThemeFactory.make_label(
		"THE SLAUGHTER~OUT!? // SYSTEM CONFIG", "caption", muted_col, UiThemeFactory.MAX_TEXT_SCALE, false
	)
	footer_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(footer_tag)

	var reset_pc_btn := Button.new()
	reset_pc_btn.name = "ResetPcBindingsBtn"
	reset_pc_btn.text = tr("SETTINGS_RESET_PC")
	reset_pc_btn.custom_minimum_size = Vector2(150, 36)
	reset_pc_btn.pressed.connect(
		func():
			InputManager.reset_pc_bindings_to_default()
			_last_remap_info.clear()
			_remap_status_is_swap = false
			_remap_status_is_warning = false
			_remap_status_message = tr("SETTINGS_REMAP_RESET_PC_DONE")
			AudioManager.play_sfx("ui_select")
			_refresh_settings_tab("controls", "ResetPcBindingsBtn")
	)
	footer_row.add_child(reset_pc_btn)

	var reset_gp_btn := Button.new()
	reset_gp_btn.name = "ResetGamepadBindingsBtn"
	reset_gp_btn.text = tr("SETTINGS_RESET_CONTROLLER")
	reset_gp_btn.custom_minimum_size = Vector2(185, 36)
	reset_gp_btn.pressed.connect(
		func():
			InputManager.reset_gamepad_bindings_to_default()
			_last_remap_info.clear()
			_remap_status_is_swap = false
			_remap_status_is_warning = false
			_remap_status_message = tr("SETTINGS_REMAP_RESET_CONTROLLER_DONE")
			AudioManager.play_sfx("ui_select")
			_refresh_settings_tab("controls", "ResetGamepadBindingsBtn")
	)
	footer_row.add_child(reset_gp_btn)

	var reset_all_btn := Button.new()
	reset_all_btn.name = "ResetPredefinitiBtn"
	reset_all_btn.text = tr("SETTINGS_RESET_ALL")
	reset_all_btn.custom_minimum_size = Vector2(165, 36)
	UiThemeFactory.style_remap_slot_button(reset_all_btn, "reset_all")
	reset_all_btn.pressed.connect(
		func():
			InputManager.reset_bindings_to_default()
			_last_remap_info.clear()
			_remap_status_is_swap = false
			_remap_status_is_warning = false
			_remap_status_message = tr("SETTINGS_REMAP_RESET_ALL_DONE")
			AudioManager.play_sfx("ui_select")
			_refresh_settings_tab("controls", "ResetPredefinitiBtn")
	)
	footer_row.add_child(reset_all_btn)


func _build_settings_accessibility_tab() -> void:
	var tab_root: VBoxContainer = _tab_content_root()
	var shake_row := _add_settings_row(tr("SETTINGS_ACCESS_SHAKE"))
	var shake_sl := HSlider.new()
	shake_sl.name = "AccessShakeSlider"
	shake_sl.min_value = 0.0
	shake_sl.max_value = 1.0
	shake_sl.step = 0.05
	shake_sl.value = GameState.screen_shake_percent
	shake_sl.custom_minimum_size = Vector2(280, 24)
	var shake_lbl := Label.new()
	shake_lbl.text = "%d%%" % int(roundf(GameState.screen_shake_percent * 100.0))
	shake_lbl.custom_minimum_size = Vector2(60, 0)
	shake_sl.value_changed.connect(
		func(v: float):
			shake_lbl.text = "%d%%" % int(roundf(v * 100.0))
			GameState.set_setting("screen_shake_percent", v)
	)
	shake_row.add_child(shake_sl)
	shake_row.add_child(shake_lbl)

	var flash_chk := CheckButton.new()
	flash_chk.name = "AccessFlashCheck"
	flash_chk.text = tr("SETTINGS_ACCESS_REDUCE_FLASH")
	flash_chk.button_pressed = GameState.reduce_flash_enabled
	flash_chk.toggled.connect(
		func(pressed: bool):
			GameState.set_setting("reduce_flash_enabled", pressed)
			AudioManager.play_sfx("ui_beep")
	)
	tab_root.add_child(flash_chk)

	var hc_chk := CheckButton.new()
	hc_chk.name = "HighContrastChk"
	hc_chk.text = tr("SETTINGS_ACCESS_HIGH_CONTRAST")
	hc_chk.button_pressed = GameState.high_contrast_enabled
	hc_chk.toggled.connect(
		func(pressed: bool):
			GameState.set_setting("high_contrast_enabled", pressed)
			AudioManager.play_sfx("ui_beep")
	)
	tab_root.add_child(hc_chk)

	var notif_dur_chk := CheckButton.new()
	notif_dur_chk.name = "ExtendedNotificationDurationChk"
	notif_dur_chk.text = tr("SETTINGS_ACCESS_EXTENDED_NOTIFICATIONS")
	notif_dur_chk.button_pressed = GameState.extended_notification_duration_enabled
	notif_dur_chk.toggled.connect(
		func(pressed: bool):
			GameState.set_setting("extended_notification_duration_enabled", pressed)
			AudioManager.play_sfx("ui_beep")
	)
	tab_root.add_child(notif_dur_chk)

	var text_scale_row: HBoxContainer = _add_settings_row("Scala Testo Interfaccia (100% - 200%)")
	var text_scale_sl: HSlider = HSlider.new()
	text_scale_sl.name = "UiTextScaleSlider"
	text_scale_sl.min_value = GameState.UI_TEXT_SCALE_MIN
	text_scale_sl.max_value = GameState.UI_TEXT_SCALE_MAX
	text_scale_sl.step = GameState.UI_TEXT_SCALE_STEP
	text_scale_sl.value = GameState.ui_text_scale
	text_scale_sl.custom_minimum_size = Vector2(280, 28)
	var text_scale_lbl: Label = Label.new()
	text_scale_lbl.name = "UiTextScaleValueLabel"
	text_scale_lbl.text = "%d%%" % int(roundf(GameState.ui_text_scale * 100.0))
	text_scale_lbl.custom_minimum_size = Vector2(72, 0)
	text_scale_sl.value_changed.connect(
		func(v: float) -> void:
			text_scale_lbl.text = "%d%%" % int(roundf(v * 100.0))
			GameState.set_setting("ui_text_scale", v)
	)
	text_scale_row.add_child(text_scale_sl)
	text_scale_row.add_child(text_scale_lbl)

	var captions_chk := CheckButton.new()
	captions_chk.name = "CaptionsEnabledChk"
	captions_chk.text = "Sottotitoli (Closed Captions — Annunciatore e Monitor Video)"
	captions_chk.button_pressed = GameState.captions_enabled
	captions_chk.toggled.connect(
		func(pressed: bool):
			GameState.set_setting("captions_enabled", pressed)
			AudioManager.play_sfx("ui_beep")
	)
	tab_root.add_child(captions_chk)

	var sfx_captions_chk := CheckButton.new()
	sfx_captions_chk.name = "SfxCaptionsEnabledChk"
	sfx_captions_chk.text = "Indicatori Sonori SFX e Ambiente (con direzione 3D)"
	sfx_captions_chk.button_pressed = GameState.sfx_captions_enabled
	sfx_captions_chk.toggled.connect(
		func(pressed: bool):
			GameState.set_setting("sfx_captions_enabled", pressed)
			AudioManager.play_sfx("ui_beep")
	)
	tab_root.add_child(sfx_captions_chk)

	var cap_scale_row: HBoxContainer = _add_settings_row("Scala Sottotitoli (75% - 200%)")
	var cap_scale_sl: HSlider = HSlider.new()
	cap_scale_sl.name = "CaptionScaleSlider"
	cap_scale_sl.min_value = GameState.CAPTION_SCALE_MIN
	cap_scale_sl.max_value = GameState.CAPTION_SCALE_MAX
	cap_scale_sl.step = GameState.CAPTION_SCALE_STEP
	cap_scale_sl.value = GameState.caption_scale
	cap_scale_sl.custom_minimum_size = Vector2(280, 28)
	var cap_scale_lbl: Label = Label.new()
	cap_scale_lbl.name = "CaptionScaleValueLabel"
	cap_scale_lbl.text = "%d%%" % int(roundf(GameState.caption_scale * 100.0))
	cap_scale_lbl.custom_minimum_size = Vector2(72, 0)
	cap_scale_sl.value_changed.connect(
		func(v: float) -> void:
			cap_scale_lbl.text = "%d%%" % int(roundf(v * 100.0))
			GameState.set_setting("caption_scale", v)
	)
	cap_scale_row.add_child(cap_scale_sl)
	cap_scale_row.add_child(cap_scale_lbl)

	var note := UiThemeFactory.make_label(tr("SETTINGS_ACCESS_NOTE"), "body", UiThemeFactory.COL_MUTED)
	tab_root.add_child(note)


func _refresh_album_tab_styles() -> void:
	for tab_def: Dictionary in [
		{"id": "dossiers", "label": tr("ALBUM_TAB_DOSSIERS")},
		{"id": "trophies", "label": tr("ALBUM_TAB_TROPHIES")},
		{"id": "jukebox", "label": tr("ALBUM_TAB_JUKEBOX")},
		{"id": "arenas", "label": tr("ALBUM_TAB_ARENAS")},
	]:
		var tid: String = str(tab_def["id"])
		var b: Button = _modal_tab_buttons.get(tid, null) as Button
		if b == null or not is_instance_valid(b):
			continue
		b.text = str(tab_def["label"]) + ("  ●" if _active_album_tab == tid else "")
		UiThemeFactory.style_tab_button(b, _active_album_tab == tid, UiThemeFactory.COL_ACCENT)


func _refresh_album_tab(active_tab: String, restore_focus_name: String = "") -> void:
	if _active_modal_kind != "album" or _modal_tab_content == null or not is_instance_valid(_modal_tab_content):
		_open_album_modal(active_tab)
		return
	var target_focus_name: String = restore_focus_name
	var same_tab: bool = active_tab == _active_album_tab
	if target_focus_name.is_empty() and same_tab:
		var vp: Viewport = get_viewport()
		var focused: Control = vp.gui_get_focus_owner() if vp != null else null
		if focused != null and is_instance_valid(focused) and _modal_tab_content.is_ancestor_of(focused):
			target_focus_name = str(focused.name)
	_active_album_tab = active_tab
	_refresh_album_tab_styles()
	_clear_container_children(_modal_tab_content)
	if _modal_scroll != null and not same_tab:
		_modal_scroll.scroll_vertical = 0

	var tab_root: VBoxContainer = _modal_tab_content
	match _active_album_tab:
		"dossiers":
			for raw_d in GameDatabase.DOSSIERS:
				var d: Dictionary = GameDatabase.localize_entry(raw_d)
				var unlocked := GameState.dossiers_found.has(d["id"])
				var card := PanelContainer.new()
				tab_root.add_child(card)
				var vb := VBoxContainer.new()
				card.add_child(vb)
				var h := UiThemeFactory.make_label(
					(
						"%s — %s  [%s]"
						% [
							d["code"],
							d["title"],
							tr("ALBUM_DOSSIER_FOUND") if unlocked else tr("ALBUM_DOSSIER_MISSING")
						]
					),
					"body",
					UiThemeFactory.COL_ACCENT if unlocked else UiThemeFactory.COL_MUTED
				)
				vb.add_child(h)
				var body_lbl := Label.new()
				body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body_lbl.text = "\n".join(d["body"]) if unlocked else (tr("ALBUM_DOSSIER_LOCKED_HINT") % d["sector"])
				vb.add_child(body_lbl)
		"trophies":
			for raw_tr in GameDatabase.TROPHIES:
				var tr_item: Dictionary = GameDatabase.localize_entry(raw_tr)
				var got := GameState.trophies_unlocked.has(tr_item["id"])
				var card := PanelContainer.new()
				tab_root.add_child(card)
				var l := UiThemeFactory.make_label(
					"[%s] %s — %s" % ["✓" if got else " ", tr_item["name"], tr_item["desc"]],
					"body",
					UiThemeFactory.COL_ACCENT if got else UiThemeFactory.COL_MUTED
				)
				card.add_child(l)
		"jukebox":
			var jukebox_vis := JukeboxVisualizer.new()
			jukebox_vis.name = "JukeboxTerminalBanner"
			tab_root.add_child(jukebox_vis)
			var cur_track: String = AudioManager.get_current_track()
			var is_playing: bool = AudioManager.is_music_playing()
			var is_muted: bool = AudioManager.is_music_muted()
			var status_card := UiThemeFactory.make_styled_panel(
				UiThemeFactory.make_panel_style(
					UiThemeFactory.COL_ACCENT if is_playing else UiThemeFactory.COL_MUTED,
					UiThemeFactory.COL_GLASS_BG,
					1
				)
			)
			tab_root.add_child(status_card)
			var status_lbl := UiThemeFactory.make_label("", "body", UiThemeFactory.COL_MUTED)
			status_lbl.name = "JukeboxStatusLabel"
			if is_playing and not cur_track.is_empty():
				status_lbl.text = "STATO: IN RIPRODUZIONE  •  %s" % AudioManager.get_track_title(cur_track)
				UiThemeFactory.set_text_color(status_lbl, UiThemeFactory.COL_ACCENT)
			elif is_muted and not cur_track.is_empty():
				status_lbl.text = "STATO: FERMO (MUTO)  •  %s" % AudioManager.get_track_title(cur_track)
				UiThemeFactory.set_text_color(status_lbl, UiThemeFactory.COL_WARN)
			else:
				status_lbl.text = "STATO: FERMO  •  Nessuna traccia attiva"
				UiThemeFactory.set_text_color(status_lbl, UiThemeFactory.COL_MUTED)
			status_card.add_child(status_lbl)
			for track in AudioManager.get_track_list():
				var tr_id := str(track["id"])
				var is_active: bool = tr_id == cur_track and is_playing
				var row := UiThemeFactory.make_hbox(10)
				row.name = "JukeboxTrackRow_" + tr_id
				tab_root.add_child(row)
				var l := Label.new()
				l.name = "JukeboxTrackLabel_" + tr_id
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.text = "%s  (%s)%s" % [track["title"], track["bpm"], "  [IN RIPRODUZIONE]" if is_active else ""]
				if is_active:
					UiThemeFactory.set_text_color(l, UiThemeFactory.COL_ACCENT)
				row.add_child(l)
				var play_b := Button.new()
				play_b.name = "JukeboxPlayBtn_" + tr_id
				play_b.text = tr("ALBUM_JUKEBOX_PLAYING") if is_active else tr("ALBUM_JUKEBOX_PLAY")
				if is_active:
					UiThemeFactory.style_button_colors(
						play_b, UiThemeFactory.COL_ACCENT, Color(0.10, 0.30, 0.18, 0.88), UiThemeFactory.COL_TEXT, 2
					)
				play_b.pressed.connect(
					func():
						if AudioManager.is_music_muted():
							AudioManager.set_music_muted(false)
						AudioManager.play_music(tr_id)
				)
				row.add_child(play_b)
			var stop_b := Button.new()
			stop_b.name = "JukeboxStopBtn"
			stop_b.text = tr("ALBUM_JUKEBOX_STOP")
			stop_b.pressed.connect(func(): AudioManager.stop_music())
			tab_root.add_child(stop_b)
		"arenas":
			for raw_a in GameDatabase.ARENAS:
				var a: Dictionary = GameDatabase.localize_entry(raw_a)
				var card := PanelContainer.new()
				tab_root.add_child(card)
				var vb := VBoxContainer.new()
				card.add_child(vb)
				var h := UiThemeFactory.make_label("%s — %s" % [a["name"], a["subtitle"]], "body", a["accent"] as Color)
				vb.add_child(h)
				var l := Label.new()
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.text = tr("ALBUM_ARENA_FEATURE_FMT") % [a["lore"], a["stage_feature"]]
				vb.add_child(l)
	_wire_modal_focus_neighbors(["dossiers", "trophies", "jukebox", "arenas"], 1)
	if not target_focus_name.is_empty():
		var target_ctrl: Control = UiFocusManager.find_control_by_name(_modal_tab_content, target_focus_name)
		if target_ctrl != null and is_instance_valid(target_ctrl):
			UiFocusManager.grab_focus_deferred(target_ctrl)


func _open_album_modal(active_tab: String = "dossiers") -> void:
	if _active_modal_kind == "album" and _modal_tab_content != null and is_instance_valid(_modal_tab_content):
		_refresh_album_tab(active_tab)
		return
	_clear_modal_body()
	_active_modal_kind = "album"
	_active_album_tab = active_tab

	var tabs := UiThemeFactory.make_hbox(8)
	_modal_body.add_child(tabs)

	for t: Dictionary in [
		{"id": "dossiers", "label": tr("ALBUM_TAB_DOSSIERS")},
		{"id": "trophies", "label": tr("ALBUM_TAB_TROPHIES")},
		{"id": "jukebox", "label": tr("ALBUM_TAB_JUKEBOX")},
		{"id": "arenas", "label": tr("ALBUM_TAB_ARENAS")},
	]:
		var tid: String = str(t["id"])
		var b := Button.new()
		b.name = "AlbumTab_" + tid
		b.pressed.connect(
			func() -> void:
				AudioManager.play_sfx("ui_beep")
				_refresh_album_tab(tid)
		)
		tabs.add_child(b)
		_modal_tab_buttons[tid] = b

	_modal_tab_content = UiThemeFactory.make_vbox(10)
	_modal_tab_content.name = "AlbumTabContent"
	_modal_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_child(_modal_tab_content)

	_refresh_album_tab(active_tab)
	var initial_tab_btn: Control = _modal_tab_buttons.get(_active_album_tab, null) as Control
	_show_modal(tr("ALBUM_MODAL_TITLE"), false, initial_tab_btn)


func _refresh_tournament_tab_styles() -> void:
	for t: Dictionary in [
		{"id": "roster", "label": tr("TOURNAMENT_TAB_ROSTER")},
		{"id": "bracket", "label": tr("TOURNAMENT_TAB_BRACKET")},
		{"id": "wardrobe", "label": tr("TOURNAMENT_TAB_WARDROBE")},
		{"id": "training", "label": tr("TOURNAMENT_TAB_TRAINING")},
		{"id": "arenas", "label": tr("TOURNAMENT_TAB_ARENAS")},
		{"id": "tutorial", "label": tr("TOURNAMENT_TAB_TUTORIAL")},
	]:
		var tid: String = str(t["id"])
		var b: Button = _modal_tab_buttons.get(tid, null) as Button
		if b == null or not is_instance_valid(b):
			continue
		b.text = str(t["label"])
		var tab_col: Color = (
			UiThemeFactory.COL_CYAN if (tid == "training" or tid == "tutorial") else UiThemeFactory.COL_ACCENT
		)
		UiThemeFactory.style_tab_button(b, _active_tournament_tab == tid, tab_col)


func _open_tournament_modal(active_tab: String = "roster") -> void:
	_hydrate_roster_from_pending_match()
	if _active_modal_kind == "tournament" and _modal_tab_content != null and is_instance_valid(_modal_tab_content):
		_refresh_tournament_tab(active_tab)
		return
	_clear_modal_body()
	_active_modal_kind = "tournament"
	_active_tournament_tab = active_tab

	var tabs := UiThemeFactory.make_hflow(8, 6)
	_modal_body.add_child(tabs)
	for t: Dictionary in [
		{"id": "roster", "label": tr("TOURNAMENT_TAB_ROSTER")},
		{"id": "bracket", "label": tr("TOURNAMENT_TAB_BRACKET")},
		{"id": "wardrobe", "label": tr("TOURNAMENT_TAB_WARDROBE")},
		{"id": "training", "label": tr("TOURNAMENT_TAB_TRAINING")},
		{"id": "arenas", "label": tr("TOURNAMENT_TAB_ARENAS")},
		{"id": "tutorial", "label": tr("TOURNAMENT_TAB_TUTORIAL")},
	]:
		var tid: String = str(t["id"])
		var b := Button.new()
		b.name = "TournamentTab_" + tid
		b.pressed.connect(
			func() -> void:
				AudioManager.play_sfx("ui_beep")
				_refresh_tournament_tab(tid)
		)
		tabs.add_child(b)
		_modal_tab_buttons[tid] = b

	_modal_tab_content = UiThemeFactory.make_vbox(10)
	_modal_tab_content.name = "TournamentTabContent"
	_modal_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_child(_modal_tab_content)

	_refresh_tournament_tab(active_tab)
	var initial_tab_btn: Control = _modal_tab_buttons.get(_active_tournament_tab, null) as Control
	_show_modal(tr("TOURNAMENT_MODAL_TITLE") % _get_build_version().to_upper(), true, initial_tab_btn)


func _refresh_tournament_tab(active_tab: String, restore_focus_name: String = "") -> void:
	if _active_modal_kind != "tournament" or _modal_tab_content == null or not is_instance_valid(_modal_tab_content):
		_open_tournament_modal(active_tab)
		return
	_active_tournament_tab = active_tab
	_refresh_tournament_tab_styles()
	_preview_rig = null
	_preview_mount = null
	_side_select_panel = null
	_roster_slot_buttons.clear()
	_roster_dual_status_lbl = null
	_roster_pick_p1_btn = null
	_roster_pick_p2_btn = null
	_roster_side_toggle_btn = null
	_roster_joy_axis_latches.clear()
	_clear_container_children(_modal_tab_content)
	_sync_process_state()

	if not GameDatabase.ROSTER_ORDER.has(_selected_roster_id):
		_selected_roster_id = "nastysean"
		_selected_form_id = ""
	var opp_ok := false
	for op in GameDatabase.TOURNAMENT_OPPONENTS:
		if str(op.get("id", "")) == _selected_opponent_id:
			opp_ok = true
			break
	if not opp_ok:
		_selected_opponent_id = "sonny_sawjer"

	var tab_root: VBoxContainer = _modal_tab_content

	if active_tab == "arenas":
		var ahdr := UiThemeFactory.make_label(tr("TOURNAMENT_ARENAS_HEADER"), "body", UiThemeFactory.COL_CYAN)
		tab_root.add_child(ahdr)
		for raw_a in GameDatabase.ARENAS:
			var a: Dictionary = GameDatabase.localize_entry(raw_a)
			var aid_str := str(a.get("id", ""))
			var card := PanelContainer.new()
			tab_root.add_child(card)
			var hb := UiThemeFactory.make_hbox(10)
			card.add_child(hb)
			var l := Label.new()
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.text = "%s — %s\n%s\n[%s]" % [a["name"], a["subtitle"], a["lore"], a.get("stage_feature", "")]
			hb.add_child(l)
			var sel_b := Button.new()
			sel_b.name = "ArenaSelectBtn_" + aid_str
			sel_b.text = (
				tr("TOURNAMENT_ARENA_SELECTED") if _selected_arena_id == aid_str else tr("TOURNAMENT_ARENA_USE")
			)
			sel_b.pressed.connect(
				func():
					_selected_arena_id = aid_str
					AudioManager.play_sfx("ui_select")
					_refresh_tournament_tab("arenas", "ArenaSelectBtn_" + aid_str)
			)
			hb.add_child(sel_b)
		_restore_tab_focus(restore_focus_name)
		return

	if active_tab == "bracket":
		_build_tournament_bracket_tab()
		_restore_tab_focus(restore_focus_name)
		return

	if active_tab == "wardrobe":
		_build_wardrobe_tab()
		_restore_tab_focus(restore_focus_name)
		return

	if active_tab == "tutorial":
		_build_tutorial_tab(tab_root)
		_restore_tab_focus(restore_focus_name)
		return

	if active_tab == "training":
		var tr_card := UiThemeFactory.make_styled_panel(
			UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN)
		)
		tr_card.name = "TrainingSetupCard"
		tab_root.add_child(tr_card)
		var tr_vb := UiThemeFactory.make_vbox(10)
		tr_card.add_child(tr_vb)

		var tr_hdr := UiThemeFactory.make_label(tr("TOURNAMENT_TRAINING_HEADER"), "subheading", UiThemeFactory.COL_CYAN)
		tr_vb.add_child(tr_hdr)

		var tr_desc := Label.new()
		tr_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tr_desc.text = InputPromptManager.format_tokens(tr("TOURNAMENT_TRAINING_DESC"))
		tr_vb.add_child(tr_desc)

		var tr_row := UiThemeFactory.make_hflow(12, 8)
		tr_vb.add_child(tr_row)

		var tp_opt := OptionButton.new()
		var tp_idx := 0
		for i in range(GameDatabase.ROSTER_ORDER.size()):
			var cid := GameDatabase.ROSTER_ORDER[i]
			tp_opt.add_item("P1: %s" % str(GameDatabase.get_fighter_profile(cid).get("name", cid)), i)
			if cid == _selected_roster_id:
				tp_idx = i
		tp_opt.selected = tp_idx
		tp_opt.item_selected.connect(
			func(idx: int):
				_selected_roster_id = GameDatabase.ROSTER_ORDER[idx]
				_selected_form_id = ""
		)
		tr_row.add_child(tp_opt)

		var td_opt := OptionButton.new()
		var td_idx := 0
		for i in range(GameDatabase.TOURNAMENT_OPPONENTS.size()):
			var op: Dictionary = GameDatabase.localize_entry(GameDatabase.TOURNAMENT_OPPONENTS[i])
			td_opt.add_item(tr("TOURNAMENT_TRAINING_DUMMY_FMT") % str(op["name"]), i)
			if str(op["id"]) == _selected_opponent_id:
				td_idx = i
		td_opt.selected = td_idx
		td_opt.item_selected.connect(
			func(idx: int): _selected_opponent_id = str(GameDatabase.TOURNAMENT_OPPONENTS[idx]["id"])
		)
		tr_row.add_child(td_opt)

		var dm_defs := [
			{"id": "stand", "label": tr("TOURNAMENT_DUMMY_STAND")},
			{"id": "block", "label": tr("TOURNAMENT_DUMMY_BLOCK")},
			{"id": "counter", "label": tr("TOURNAMENT_DUMMY_COUNTER")},
			{"id": "cpu", "label": tr("TOURNAMENT_DUMMY_CPU")},
		]
		var dm_opt := OptionButton.new()
		var dm_idx := 0
		for i in range(dm_defs.size()):
			dm_opt.add_item(tr("TOURNAMENT_DUMMY_BEHAVIOR_FMT") % str(dm_defs[i]["label"]), i)
			if str(dm_defs[i]["id"]) == _selected_dummy_mode:
				dm_idx = i
		dm_opt.selected = dm_idx
		dm_opt.item_selected.connect(func(idx: int): _selected_dummy_mode = str(dm_defs[idx]["id"]))
		tr_row.add_child(dm_opt)

		var ta_cage_chk := CheckButton.new()
		ta_cage_chk.name = "OwlCageToggle"
		ta_cage_chk.text = tr("TOURNAMENT_OWL_CAGE")
		ta_cage_chk.button_pressed = GameState.owl_cave_cage_enabled
		ta_cage_chk.visible = (_selected_arena_id == "owl_cave_arena")
		ta_cage_chk.toggled.connect(func(on: bool): GameState.owl_cave_cage_enabled = on)

		var ta_opt := OptionButton.new()
		var ta_idx := 0
		for i in range(GameDatabase.ARENAS.size()):
			var ar: Dictionary = GameDatabase.localize_entry(GameDatabase.ARENAS[i])
			ta_opt.add_item(tr("TOURNAMENT_ARENA_FMT") % str(ar["name"]), i)
			if str(ar["id"]) == _selected_arena_id:
				ta_idx = i
		ta_opt.selected = ta_idx
		ta_opt.item_selected.connect(
			func(idx: int):
				_selected_arena_id = str(GameDatabase.ARENAS[idx]["id"])
				ta_cage_chk.visible = (_selected_arena_id == "owl_cave_arena")
		)
		tr_row.add_child(ta_opt)
		tr_row.add_child(ta_cage_chk)

		var go_tr := Button.new()
		go_tr.name = "StartTrainingModalButton"
		go_tr.text = tr("TOURNAMENT_START_TRAINING_BTN")
		go_tr.custom_minimum_size = Vector2(0, 44)
		UiThemeFactory.style_button_colors(
			go_tr, UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.96), Color(-1, -1, -1, -1), 2
		)
		go_tr.pressed.connect(
			func():
				AudioManager.play_sfx("ui_select")
				_start_training_room()
		)
		tr_vb.add_child(go_tr)
		_restore_tab_focus(restore_focus_name)
		return

	_side_select_panel = LocalSideSelectPanel.new()
	_side_select_panel.name = "LocalSideSelectPanel"
	_side_select_panel.set_input_active(_side_select_active)
	_side_select_panel.assignment_changed.connect(_on_side_select_assignment_changed)
	_side_select_panel.selection_confirmed.connect(_on_side_select_confirmed)
	_side_select_panel.cancel_requested.connect(_on_side_select_cancelled)
	tab_root.add_child(_side_select_panel)
	_side_select_panel.apply_config(_get_current_side_config())

	var pick_bar := UiThemeFactory.make_hflow(10, 6)
	tab_root.add_child(pick_bar)
	var side_toggle_btn := Button.new()
	side_toggle_btn.name = "SideSelectModeToggleBtn"
	side_toggle_btn.pressed.connect(_on_toggle_side_select_input)
	pick_bar.add_child(side_toggle_btn)
	_roster_side_toggle_btn = side_toggle_btn

	var p1_pick := Button.new()
	p1_pick.name = "PickTargetP1Btn"
	p1_pick.pressed.connect(
		func() -> void:
			_selected_pick_target = "p1"
			if _is_local_2p_active():
				_p1_locked_in = not _p1_locked_in
				_update_roster_grid_visuals()
			else:
				_refresh_tournament_tab("roster", "PickTargetP1Btn")
	)
	pick_bar.add_child(p1_pick)
	_roster_pick_p1_btn = p1_pick

	var p2_pick := Button.new()
	p2_pick.name = "PickTargetP2Btn"
	p2_pick.pressed.connect(
		func() -> void:
			_selected_pick_target = "p2"
			if _is_local_2p_active():
				_p2_locked_in = not _p2_locked_in
				_update_roster_grid_visuals()
			else:
				_refresh_tournament_tab("roster", "PickTargetP2Btn")
	)
	pick_bar.add_child(p2_pick)
	_roster_pick_p2_btn = p2_pick

	var diff_opt := OptionButton.new()
	diff_opt.name = "AiDifficultySelect"
	var diffs := [
		{"id": "easy", "label": tr("TOURNAMENT_AI_EASY")},
		{"id": "normal", "label": tr("TOURNAMENT_AI_NORMAL")},
		{"id": "hard", "label": tr("TOURNAMENT_AI_HARD")},
		{"id": "master", "label": tr("TOURNAMENT_AI_MASTER")},
	]
	var d_sel := 1
	for i in range(diffs.size()):
		diff_opt.add_item(str(diffs[i]["label"]), i)
		if str(diffs[i]["id"]) == GameState.ai_difficulty:
			d_sel = i
	diff_opt.selected = d_sel
	diff_opt.item_selected.connect(
		func(idx: int):
			GameState.ai_difficulty = str(diffs[idx]["id"])
			GameState.save_progress()
	)
	pick_bar.add_child(diff_opt)

	var grid_hdr := UiThemeFactory.make_label(tr("TOURNAMENT_GRID_HEADER"), "label", UiThemeFactory.COL_MUTED)
	grid_hdr.name = "RosterDualStatusLabel"
	grid_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tab_root.add_child(grid_hdr)
	_roster_dual_status_lbl = grid_hdr

	var slot_grid := UiThemeFactory.make_grid(4, 8, 6)
	slot_grid.name = "CharacterSelectGrid"
	tab_root.add_child(slot_grid)

	_roster_slot_buttons.clear()
	for i in range(16):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 46)
		if i < GameDatabase.ROSTER_ORDER.size():
			var cid := GameDatabase.ROSTER_ORDER[i]
			var slot_idx: int = i
			btn.name = "RosterSlotBtn_" + cid
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			UiThemeFactory.apply_button_portrait_icon(btn, cid, 34)
			btn.pressed.connect(func() -> void: _on_roster_slot_button_pressed(slot_idx, cid))
			_roster_slot_buttons.append(btn)
		else:
			btn.text = "🔒 SLOT #%02d" % (i + 1)
			btn.disabled = true
			UiThemeFactory.apply_button_states(
				btn,
				null,
				null,
				null,
				null,
				UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.10), Color(0.04, 0.05, 0.07, 0.48), 1)
			)
			UiThemeFactory.set_text_color(btn, UiThemeFactory.COL_MUTED, "font_disabled_color")
		slot_grid.add_child(btn)

	_update_roster_grid_visuals()

	var sel := GameDatabase.get_character(_selected_roster_id)
	var match_box := UiThemeFactory.make_hflow(10, 6)
	match_box.name = "TournamentLaunchBar"
	tab_root.add_child(match_box)

	var opp_lbl := Label.new()
	opp_lbl.text = tr("TOURNAMENT_OPPONENT_LABEL")
	match_box.add_child(opp_lbl)
	var opp_opt := OptionButton.new()
	opp_opt.name = "OpponentSelect"
	var opp_sel_idx := 0
	for i in range(GameDatabase.TOURNAMENT_OPPONENTS.size()):
		var op: Dictionary = GameDatabase.localize_entry(GameDatabase.TOURNAMENT_OPPONENTS[i])
		opp_opt.add_item(str(op["name"]), i)
		if str(op["id"]) == _selected_opponent_id:
			opp_sel_idx = i
	opp_opt.selected = opp_sel_idx
	opp_opt.item_selected.connect(
		func(idx: int): _selected_opponent_id = str(GameDatabase.TOURNAMENT_OPPONENTS[idx]["id"])
	)
	match_box.add_child(opp_opt)

	var ar_lbl := Label.new()
	ar_lbl.text = tr("TOURNAMENT_ARENA_LABEL")
	match_box.add_child(ar_lbl)
	var ar_cage_chk := CheckButton.new()
	ar_cage_chk.name = "OwlCageToggle"
	ar_cage_chk.text = tr("TOURNAMENT_OWL_CAGE")
	ar_cage_chk.button_pressed = GameState.owl_cave_cage_enabled
	ar_cage_chk.visible = (_selected_arena_id == "owl_cave_arena")
	ar_cage_chk.toggled.connect(func(on: bool): GameState.owl_cave_cage_enabled = on)

	var ar_opt := OptionButton.new()
	ar_opt.name = "ArenaSelect"
	var ar_sel_idx := 0
	for i in range(GameDatabase.ARENAS.size()):
		var ar: Dictionary = GameDatabase.localize_entry(GameDatabase.ARENAS[i])
		ar_opt.add_item(str(ar["name"]), i)
		if str(ar["id"]) == _selected_arena_id:
			ar_sel_idx = i
	ar_opt.selected = ar_sel_idx
	ar_opt.item_selected.connect(
		func(idx: int):
			_selected_arena_id = str(GameDatabase.ARENAS[idx]["id"])
			ar_cage_chk.visible = (_selected_arena_id == "owl_cave_arena")
	)
	match_box.add_child(ar_opt)
	match_box.add_child(ar_cage_chk)

	var bo_opt := OptionButton.new()
	bo_opt.name = "BestOfSelect"
	bo_opt.add_item(tr("TOURNAMENT_BEST_OF_3"), 0)
	bo_opt.add_item(tr("TOURNAMENT_BEST_OF_5"), 1)
	bo_opt.selected = 1 if _selected_best_of == 5 else 0
	bo_opt.item_selected.connect(func(idx: int): _selected_best_of = 5 if idx == 1 else 3)
	match_box.add_child(bo_opt)

	var fight_btn := Button.new()
	fight_btn.name = "StartTournamentButton"
	fight_btn.text = tr("TOURNAMENT_START_MATCH_BTN")
	UiThemeFactory.style_button_colors(
		fight_btn, UiThemeFactory.COL_ACCENT, Color(0.08, 0.28, 0.14, 0.96), Color(-1, -1, -1, -1), 2
	)
	fight_btn.pressed.connect(
		func():
			AudioManager.play_sfx("ui_select")
			_start_tournament_match("match")
	)
	match_box.add_child(fight_btn)

	var train_btn := Button.new()
	train_btn.name = "StartTrainingButton"
	train_btn.text = tr("TOURNAMENT_TRAINING_SHORT_BTN")
	UiThemeFactory.style_button_colors(
		train_btn, UiThemeFactory.COL_CYAN, Color(0.06, 0.22, 0.30, 0.94), Color(-1, -1, -1, -1), 1
	)
	train_btn.pressed.connect(
		func():
			AudioManager.play_sfx("ui_select")
			_start_training_room()
	)
	match_box.add_child(train_btn)

	var split := UiThemeFactory.make_hbox(18)
	tab_root.add_child(split)

	var vp_frame := PanelContainer.new()
	vp_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	vp_frame.custom_minimum_size = Vector2(268, 250)
	split.add_child(vp_frame)

	var svc := SubViewportContainer.new()
	svc.stretch = false
	svc.custom_minimum_size = Vector2(252, 236)
	vp_frame.add_child(svc)

	var svp := SubViewport.new()
	svp.own_world_3d = true
	svp.size = Vector2i(252, 236)
	svp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	svp.scaling_3d_scale = 1.0
	svp.use_hdr_2d = false
	svp.msaa_3d = Viewport.MSAA_DISABLED
	svp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(svp)

	var wenv := WorldEnvironment.new()
	var prev_env := CharacterModelBuilder.create_modern_environment(
		Color("#090f16"), Color("#1b2634"), 0.72, Color("#12202d"), 0.0
	)
	prev_env.ssao_enabled = false
	prev_env.sdfgi_enabled = false
	prev_env.ssil_enabled = false
	prev_env.ssr_enabled = false
	prev_env.glow_enabled = false
	prev_env.volumetric_fog_enabled = false
	wenv.environment = prev_env
	svp.add_child(wenv)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.35, 3.35)
	svp.add_child(cam)
	cam.look_at(Vector3(0.0, 0.95, 0.0), Vector3.UP)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 35, 0)
	key.light_energy = 1.6
	svp.add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.8, 2.2, -1.6)
	rim.light_color = sel.get("accent_color", UiThemeFactory.COL_ACCENT)
	rim.light_energy = 3.2
	rim.shadow_enabled = false
	svp.add_child(rim)

	var ped := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.85
	pm.bottom_radius = 0.92
	pm.height = 0.14
	ped.mesh = pm
	ped.position = Vector3(0, -0.07, 0)
	ped.material_override = CharacterModelBuilder.make_pbr_mat(Color("#1b2430"), 0.3, 0.7, false)
	svp.add_child(ped)

	_preview_mount = Node3D.new()
	svp.add_child(_preview_mount)
	var sel_mv := CombatDatabase.get_moveset(_selected_roster_id, _selected_form_id)
	_preview_idle_style = str(sel_mv.get("idle_style", "boxer"))
	_preview_rig = CharacterModelBuilder.build_character(_selected_roster_id, _selected_form_id)
	_preview_rig.rotation.y = PI
	_preview_mount.add_child(_preview_rig)
	CharacterModelBuilder.animate_rig(_preview_rig, "idle", _time_acc, _preview_idle_style, 0.5, 0.0)
	_sync_process_state()

	var card_tex: Texture2D = _get_card_texture(_selected_roster_id, _selected_form_id)
	if card_tex != null:
		var cframe := PanelContainer.new()
		cframe.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cframe.custom_minimum_size = Vector2(180, 250)
		split.add_child(cframe)
		UiThemeFactory.add_corner_brackets(cframe, sel.get("accent_color", UiThemeFactory.COL_ACCENT), 10.0, 2.0)
		var crect := TextureRect.new()
		crect.name = "FighterCardPortrait"
		crect.texture = card_tex
		crect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		crect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		crect.custom_minimum_size = Vector2(164, 236)
		cframe.add_child(crect)

	var info := UiThemeFactory.make_vbox(8)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(info)

	var head := UiThemeFactory.make_label(
		"%s  —  %s" % [sel["name"], sel["role"]], "heading", sel.get("accent_color", UiThemeFactory.COL_ACCENT) as Color
	)
	UiThemeFactory.apply_font_size(head, 20)
	info.add_child(head)

	if not sel_mv.is_empty():
		var arch_pill := UiThemeFactory.make_status_pill(
			"%s  •  %s" % [str(sel_mv.get("archetype", "")), str(sel_mv.get("passive_label", ""))],
			sel.get("accent_color", UiThemeFactory.COL_CYAN)
		)
		info.add_child(arch_pill)

	var bio := Label.new()
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.text = str(sel.get("bio", ""))
	info.add_child(bio)

	var st: Dictionary = sel.get("stats", {})
	if not st.is_empty():
		var st_lbl := UiThemeFactory.make_label(
			InputPromptManager.format_tokens(
				tr("TOURNAMENT_COMBO_ABILITY_FMT") % [sel["combo_notation"], sel["ability_name"]]
			),
			"body",
			UiThemeFactory.COL_ACCENT
		)
		info.add_child(st_lbl)

		var bar_grid := UiThemeFactory.make_vbox(3)
		info.add_child(bar_grid)
		for stat_def in [
			{"label": "ATK", "val": int(st["atk"]), "col": UiThemeFactory.COL_DANGER},
			{"label": "DEF", "val": int(st["def"]), "col": UiThemeFactory.COL_ACCENT},
			{"label": "ST ", "val": int(st["st"]), "col": UiThemeFactory.COL_CYAN},
		]:
			var srow := UiThemeFactory.make_hbox(8)
			bar_grid.add_child(srow)
			var slbl := UiThemeFactory.make_label(
				"%s %d/5" % [str(stat_def["label"]), int(stat_def["val"])], "label", UiThemeFactory.COL_DOSSIER
			)
			slbl.custom_minimum_size = Vector2(72, 0)
			srow.add_child(slbl)
			var sbar := UiThemeFactory.SegmentedBar.new(5, stat_def["col"], Vector2(140, 12))
			sbar.ratio = float(stat_def["val"]) / 5.0
			srow.add_child(sbar)

	var forms: Array = sel.get("alternate_forms", [])
	if not forms.is_empty():
		var f_row := UiThemeFactory.make_hflow(6, 4)
		info.add_child(f_row)
		var base_b := Button.new()
		base_b.name = "FormBaseBtn"
		base_b.text = tr("TOURNAMENT_BASE_FORM") + (" ✓" if _selected_form_id.is_empty() else "")
		base_b.pressed.connect(
			func():
				_selected_form_id = ""
				AudioManager.play_sfx("ui_beep")
				_refresh_tournament_tab("roster", "FormBaseBtn")
		)
		f_row.add_child(base_b)
		for f in forms:
			var fid := str(f["id"])
			var fb := Button.new()
			fb.name = "FormBtn_" + fid
			fb.text = str(f["tag"]) + (" ✓" if _selected_form_id == fid else "")
			fb.pressed.connect(
				func():
					_selected_form_id = fid
					AudioManager.play_sfx("occult")
					_refresh_tournament_tab("roster", "FormBtn_" + fid)
			)
			f_row.add_child(fb)

	var styles: Array = sel.get("fighting_styles", [])
	if not styles.is_empty():
		var sl := Label.new()
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.text = tr("TOURNAMENT_FIGHTING_STYLES") % ", ".join(styles)
		info.add_child(sl)

	if not sel_mv.is_empty():
		var fd: FighterData = sel_mv.get("fighter_data") as FighterData
		var mv_lbl := UiThemeFactory.make_label("", "label", UiThemeFactory.COL_CYAN.lightened(0.35))
		if fd != null:
			var lines: Array[String] = []
			var mod := fd.get_effective_modifier()
			var mod_label := mod.get_localized_label()
			var mod_txt := ("  •  " + mod_label) if not mod_label.is_empty() else ""
			lines.append(tr("TOURNAMENT_RESOURCES_FMT") % [int(fd.max_hp), mod_txt])
			for mv in fd.moves:
				if mv == null:
					continue
				var cost_s := ""
				if mv.sp_cost > 0.0:
					cost_s = " [%d SP]" % int(mv.sp_cost)
				elif mv.jp_cost > 0.0:
					cost_s = " [%d JP]" % int(mv.jp_cost)
				lines.append(
					(
						"%02d. %s — %s%s  (%d/%d/%df)"
						% [
							mv.slot_index,
							mv.input_notation,
							mv.get_localized_name(),
							cost_s,
							mv.startup_frames,
							mv.active_frames,
							mv.recovery_frames
						]
					)
				)
			mv_lbl.text = InputPromptManager.format_tokens("\n".join(lines))
		else:
			var btns: Dictionary = sel_mv.get("buttons", {})
			var gr: Dictionary = sel_mv.get("grab", {})
			var sp_mv: Dictionary = sel_mv.get("super", {})
			mv_lbl.text = (
				InputPromptManager
				. format_tokens(
					(
						tr("TOURNAMENT_LEGACY_MOVES_FMT")
						% [
							str(btns.get("1", {}).get("name", "-")),
							str(btns.get("2", {}).get("name", "-")),
							str(btns.get("3", {}).get("name", "-")),
							str(btns.get("4", {}).get("name", "-")),
							str(gr.get("name", "-")),
							str(sp_mv.get("name", "-")),
						]
					)
				)
			)
		info.add_child(mv_lbl)
	_restore_tab_focus(restore_focus_name)


func _restore_tab_focus(restore_focus_name: String) -> void:
	var grid_cols: int = 3 if _active_tournament_tab == "wardrobe" else 1
	_wire_modal_focus_neighbors(["roster", "bracket", "wardrobe", "training", "arenas"], grid_cols)
	var target_key: String = restore_focus_name
	if target_key.is_empty():
		return
	var fallback_tab: Control = _modal_tab_buttons.get(_active_tournament_tab, null) as Control
	if not _modal_focus_scope.restore_focus_by_key(_modal_tab_content, target_key, fallback_tab):
		var target_ctrl: Control = UiFocusManager.find_control_by_name(_modal_tab_content, target_key)
		if target_ctrl != null:
			UiFocusManager.grab_focus_deferred(target_ctrl)
		elif fallback_tab != null:
			UiFocusManager.grab_focus_deferred(fallback_tab)


func _build_tournament_bracket_tab() -> void:
	var card := UiThemeFactory.make_styled_panel(UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT))
	card.name = "TournamentBracketCard"
	_tab_content_root().add_child(card)
	var vb := UiThemeFactory.make_vbox(10)
	card.add_child(vb)

	var hdr := UiThemeFactory.make_label(tr("TOURNAMENT_BRACKET_HEADER"), "subheading", UiThemeFactory.COL_ACCENT)
	vb.add_child(hdr)

	var size_row := UiThemeFactory.make_hbox(8)
	vb.add_child(size_row)
	for sz in TournamentBracket.SUPPORTED_SIZES:
		var sb := Button.new()
		sb.name = "BracketSizeBtn_" + str(sz)
		sb.text = (tr("TOURNAMENT_BRACKET_PARTICIPANTS") % sz) + (" ✓" if _selected_bracket_size == sz else "")
		sb.pressed.connect(
			func():
				_selected_bracket_size = sz
				AudioManager.play_sfx("ui_beep")
				_refresh_tournament_tab("bracket", "BracketSizeBtn_" + str(sz))
		)
		size_row.add_child(sb)

	var start_b := Button.new()
	start_b.name = "StartBracketButton"
	start_b.text = tr("TOURNAMENT_BRACKET_START_BTN") % _selected_bracket_size
	start_b.custom_minimum_size = Vector2(0, 42)
	UiThemeFactory.style_button_colors(
		start_b, UiThemeFactory.COL_ACCENT, Color(0.08, 0.28, 0.14, 0.96), Color(-1, -1, -1, -1), 2
	)
	start_b.pressed.connect(
		func():
			GameState.active_tournament = TournamentBracket.create_bracket(
				_selected_bracket_size, _selected_roster_id, _selected_form_id, GameState.ai_difficulty
			)
			var nxt: Dictionary = TournamentBracket.get_next_player_match(GameState.active_tournament)
			if nxt.is_empty():
				return
			GameState.pending_match = {
				"player_id": str(nxt["player_id"]),
				"form_id": _selected_form_id,
				"opponent_id": str(nxt["opponent_id"]),
				"arena_id": str(nxt["arena_id"]),
				"mode": "tournament_bracket",
				"best_of": _selected_best_of,
				"dummy_mode": "stand",
				"cage_enabled": GameState.owl_cave_cage_enabled,
				"p2_control_mode": "cpu",
				"p1_control_scheme": "p1_default",
				"p2_control_scheme": "cpu",
				"p1_device_id": -1,
				"p2_device_id": -1,
				"ai_difficulty": GameState.ai_difficulty,
			}
			AudioManager.play_sfx("ui_select")
			request_async_scene_load(TOURNAMENT_SCENE_PATH)
	)
	vb.add_child(start_b)

	if not GameState.active_tournament.is_empty():
		var br: Dictionary = GameState.active_tournament
		var st_lbl := Label.new()
		st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if bool(br.get("completed", false)):
			st_lbl.text = (
				tr("TOURNAMENT_BRACKET_COMPLETED") % [int(br.get("size", 8)), str(br.get("champion", "")).to_upper()]
			)
			UiThemeFactory.set_text_color(st_lbl, UiThemeFactory.COL_ACCENT)
		else:
			var nxt_m: Dictionary = TournamentBracket.get_next_player_match(br)
			st_lbl.text = (
				tr("TOURNAMENT_BRACKET_IN_PROGRESS")
				% [
					int(br.get("size", 8)),
					str(nxt_m.get("round_label", "")),
					str(nxt_m.get("player_id", "")).to_upper(),
					str(nxt_m.get("opponent_id", "")).to_upper(),
				]
			)
		vb.add_child(st_lbl)


func _format_mult_delta(mult: float) -> String:
	var pct: int = int(roundf((mult - 1.0) * 100.0))
	if pct > 0:
		return "+%d%%" % pct
	return "%d%%" % pct


func _on_tutorial_full_btn_pressed() -> void:
	AudioManager.play_sfx("ui_select")
	_start_combat_tutorial(0, false)


func _on_tutorial_lesson_btn_pressed(lesson_idx: int) -> void:
	AudioManager.play_sfx("ui_select")
	_start_combat_tutorial(lesson_idx, true)


func _build_tutorial_tab(tab_root: VBoxContainer) -> void:
	var header_card := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN)
	)
	header_card.name = "CombatTutorialHeaderCard"
	tab_root.add_child(header_card)
	var h_vb := UiThemeFactory.make_vbox(8)
	header_card.add_child(h_vb)

	var total_lessons: int = CombatTutorialCatalog.get_lesson_count()
	var completed_count: int = GameState.get_tutorial_completed_count()
	var locale_code: String = str(GameState.locale)

	var top_row := UiThemeFactory.make_hbox(12)
	h_vb.add_child(top_row)

	var hdr := UiThemeFactory.make_label(tr("TOURNAMENT_TUTORIAL_HEADER"), "subheading", UiThemeFactory.COL_CYAN)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(hdr)

	var prog_pill := UiThemeFactory.make_status_pill(
		tr("TOURNAMENT_TUTORIAL_PROGRESS_FMT") % [completed_count, total_lessons],
		UiThemeFactory.COL_ACCENT if completed_count >= total_lessons else UiThemeFactory.COL_WARN
	)
	prog_pill.name = "TutorialProgressPill"
	for ch: Node in prog_pill.get_children():
		if ch is Label:
			(ch as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
	top_row.add_child(prog_pill)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.text = tr("TOURNAMENT_TUTORIAL_DESC")
	h_vb.add_child(desc)

	var start_all_btn := Button.new()
	start_all_btn.name = "StartFullTutorialButton"
	start_all_btn.text = tr("TOURNAMENT_TUTORIAL_START_FULL_BTN")
	start_all_btn.custom_minimum_size = Vector2(0, 44)
	UiThemeFactory.style_button_colors(
		start_all_btn, UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.96), Color(-1, -1, -1, -1), 2
	)
	start_all_btn.pressed.connect(_on_tutorial_full_btn_pressed)
	h_vb.add_child(start_all_btn)

	var lessons_list := UiThemeFactory.make_vbox(6)
	lessons_list.name = "TutorialLessonsList"
	tab_root.add_child(lessons_list)

	for lesson: Dictionary in CombatTutorialCatalog.get_all_lessons():
		var lid: String = str(lesson.get("id", ""))
		var lidx: int = int(lesson.get("index", 0))
		var is_done: bool = GameState.is_tutorial_lesson_completed(lid)
		var l_title: String = CombatTutorialCatalog.get_localized_title(lesson, locale_code)
		var l_obj: String = InputPromptManager.format_tokens(
			CombatTutorialCatalog.get_localized_objective(lesson, locale_code)
		)
		var l_glyphs: String = InputPromptManager.format_tokens(str(lesson.get("prompt_tokens", "")))

		var row_card := UiThemeFactory.make_styled_panel(
			UiThemeFactory.make_dark_glass_panel_style(
				UiThemeFactory.COL_ACCENT if is_done else UiThemeFactory.COL_MUTED, Color(0.032, 0.052, 0.064, 0.88), 1
			)
		)
		row_card.name = "TutorialLessonRow_%s" % lid
		lessons_list.add_child(row_card)

		var row_hb := UiThemeFactory.make_hbox(12)
		row_card.add_child(row_hb)

		var info_vb := UiThemeFactory.make_vbox(3)
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_hb.add_child(info_vb)

		var title_line := UiThemeFactory.make_hbox(8)
		info_vb.add_child(title_line)

		var step_lbl := UiThemeFactory.make_label(
			"%02d." % (lidx + 1), "label", UiThemeFactory.COL_CYAN, UiThemeFactory.MAX_TEXT_SCALE, false
		)
		title_line.add_child(step_lbl)

		var name_lbl := UiThemeFactory.make_label(
			l_title, "label", UiThemeFactory.COL_TEXT, UiThemeFactory.MAX_TEXT_SCALE, true
		)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_line.add_child(name_lbl)

		var badge_lbl := UiThemeFactory.make_label(
			tr("TOURNAMENT_TUTORIAL_BADGE_DONE") if is_done else tr("TOURNAMENT_TUTORIAL_BADGE_PENDING"),
			"caption",
			UiThemeFactory.COL_ACCENT if is_done else UiThemeFactory.COL_MUTED,
			UiThemeFactory.MAX_TEXT_SCALE,
			false
		)
		badge_lbl.name = "TutorialBadge_%s" % lid
		badge_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		title_line.add_child(badge_lbl)

		var obj_lbl := UiThemeFactory.make_label(
			"%s  •  %s" % [l_obj, l_glyphs], "caption", UiThemeFactory.COL_DOSSIER, UiThemeFactory.MAX_TEXT_SCALE, true
		)
		obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_vb.add_child(obj_lbl)

		var go_btn := Button.new()
		go_btn.name = "TutorialLessonBtn_%s" % lid
		go_btn.text = tr("TOURNAMENT_TUTORIAL_REPLAY_BTN") if is_done else tr("TOURNAMENT_TUTORIAL_PRACTICE_BTN")
		go_btn.custom_minimum_size = Vector2(128, 38)
		go_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		go_btn.pressed.connect(_on_tutorial_lesson_btn_pressed.bind(lidx))
		row_hb.add_child(go_btn)


func _build_wardrobe_tab() -> void:
	var card := UiThemeFactory.make_styled_panel(UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN))
	card.name = "WardrobeCard"
	_tab_content_root().add_child(card)
	var vb := UiThemeFactory.make_vbox(10)
	card.add_child(vb)

	var total_acc: int = GameDatabase.WARDROBE_ACCESSORIES.size()
	var top := UiThemeFactory.make_hbox(12)
	vb.add_child(top)
	var hdr := UiThemeFactory.make_label(
		tr("TOURNAMENT_WARDROBE_HEADER") % [total_acc, total_acc], "body", UiThemeFactory.COL_CYAN
	)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hdr)

	var active_badge := UiThemeFactory.make_label(tr("TOURNAMENT_WARDROBE_BADGE"), "label", UiThemeFactory.COL_ACCENT)
	active_badge.name = "WardrobeAlwaysActiveBadge"
	top.add_child(active_badge)

	var composed: StatModifier = GameState.get_composed_wardrobe_modifier()
	var summary_panel := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, Color(0.05, 0.14, 0.10, 0.90), 1)
	)
	summary_panel.name = "WardrobeSummaryPanel"
	vb.add_child(summary_panel)

	var sum_vb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_XS)
	summary_panel.add_child(sum_vb)

	var sum_title := UiThemeFactory.make_label(
		tr("TOURNAMENT_WARDROBE_SUMMARY_TITLE"), "caption", UiThemeFactory.COL_ACCENT, 0.0, false
	)
	sum_vb.add_child(sum_title)

	var sum_lbl := (
		UiThemeFactory
		. make_label(
			(
				tr("TOURNAMENT_WARDROBE_SUMMARY_FMT")
				% [
					_format_mult_delta(composed.atk_mult),
					_format_mult_delta(composed.def_mult),
					_format_mult_delta(composed.move_speed_mult),
					_format_mult_delta(composed.sp_gain_mult),
					_format_mult_delta(composed.jp_gain_mult),
					_format_mult_delta(composed.sub_cooldown_mult),
					_format_mult_delta(composed.dash_cooldown_mult),
					_format_mult_delta(composed.transform_drain_mult),
				]
			),
			"label",
			UiThemeFactory.COL_TEXT,
			0.0,
			true
		)
	)
	sum_lbl.name = "WardrobeSummaryTotals"
	sum_vb.add_child(sum_lbl)

	var grid := UiThemeFactory.make_grid(3, 8, 6)
	grid.name = "WardrobeGrid"
	vb.add_child(grid)
	for raw_acc in GameDatabase.WARDROBE_ACCESSORIES:
		var acc: Dictionary = GameDatabase.localize_entry(raw_acc)
		var aid: String = str(acc.get("id", ""))
		var item_panel := UiThemeFactory.make_styled_panel(
			UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.20, 0.12, 0.88), 1)
		)
		item_panel.name = "WardrobeAccCard_" + aid
		item_panel.custom_minimum_size = Vector2(220, 56)
		item_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_panel.tooltip_text = str(acc.get("desc", ""))

		var item_vb := UiThemeFactory.make_vbox(2)
		item_panel.add_child(item_vb)

		var name_lbl := UiThemeFactory.make_label(
			tr("TOURNAMENT_WARDROBE_ACTIVE_FMT") % str(acc.get("name", aid)),
			"caption",
			UiThemeFactory.COL_TEXT,
			0.0,
			true
		)
		item_vb.add_child(name_lbl)

		var stat_lbl := UiThemeFactory.make_label(
			"[%s]" % str(acc.get("stat_label", "")), "caption", UiThemeFactory.COL_ACCENT, 0.0, true
		)
		item_vb.add_child(stat_lbl)

		grid.add_child(item_panel)


func _is_local_2p_active() -> bool:
	return _p2_control_scheme != "cpu" and not _p2_control_scheme.is_empty()


func _get_current_side_config() -> Dictionary:
	return {
		"p2_control_mode": _selected_p2_mode,
		"p1_control_scheme": _p1_control_scheme,
		"p2_control_scheme": _p2_control_scheme,
		"p1_device_id": _p1_device_id,
		"p2_device_id": _p2_device_id,
		"p2_is_local": _is_local_2p_active(),
	}


func _hydrate_roster_from_pending_match() -> void:
	var pm: Dictionary = GameState.pending_match
	var p1_id: String = str(pm.get("player_id", ""))
	if GameDatabase.ROSTER_ORDER.has(p1_id):
		_selected_roster_id = p1_id
	var p2_id: String = str(pm.get("opponent_id", ""))
	if not p2_id.is_empty():
		for op: Dictionary in GameDatabase.TOURNAMENT_OPPONENTS:
			if str(op.get("id", "")) == p2_id:
				_selected_opponent_id = p2_id
				break
	var ar_id: String = str(pm.get("arena_id", ""))
	if not ar_id.is_empty():
		for ar: Dictionary in GameDatabase.ARENAS:
			if str(ar.get("id", "")) == ar_id:
				_selected_arena_id = ar_id
				break

	var p2_mode: String = str(pm.get("p2_control_mode", _selected_p2_mode)).strip_edges()
	var p1_scheme: String = str(pm.get("p1_control_scheme", "")).strip_edges()
	var p2_scheme: String = str(pm.get("p2_control_scheme", "")).strip_edges()
	var p1_dev: int = int(pm.get("p1_device_id", -1))
	var p2_dev: int = int(pm.get("p2_device_id", -1))

	if p1_scheme.is_empty() and p2_scheme.is_empty():
		match p2_mode:
			"pad_vs_pad":
				p1_scheme = "pad_0"
				p2_scheme = "pad_1"
			"kbm_vs_pad":
				p1_scheme = "kbm_only"
				p2_scheme = "pad_0"
			"shared_kb":
				p1_scheme = "kb_shared_p1"
				p2_scheme = "kb_shared_p2"
			_:
				p1_scheme = "p1_default"
				p2_scheme = "cpu"
	else:
		if p1_scheme.is_empty():
			p1_scheme = "p1_default"
		if p2_scheme.is_empty():
			p2_scheme = "cpu"

	_selected_p2_mode = p2_mode if not p2_mode.is_empty() else "cpu"
	_p1_control_scheme = p1_scheme
	_p2_control_scheme = p2_scheme
	_p1_device_id = p1_dev
	_p2_device_id = p2_dev

	var p1_idx: int = GameDatabase.ROSTER_ORDER.find(_selected_roster_id)
	var p2_idx: int = GameDatabase.ROSTER_ORDER.find(_selected_opponent_id)
	_p1_cursor_idx = p1_idx if p1_idx >= 0 else 0
	_p2_cursor_idx = p2_idx if p2_idx >= 0 else mini(1, maxi(0, GameDatabase.ROSTER_ORDER.size() - 1))
	_p1_locked_in = false
	_p2_locked_in = false
	_roster_joy_axis_latches.clear()


func _apply_side_select_config(cfg: Dictionary) -> void:
	_selected_p2_mode = str(cfg.get("p2_control_mode", "cpu"))
	_p1_control_scheme = str(cfg.get("p1_control_scheme", "p1_default"))
	_p2_control_scheme = str(cfg.get("p2_control_scheme", "cpu"))
	_p1_device_id = int(cfg.get("p1_device_id", -1))
	_p2_device_id = int(cfg.get("p2_device_id", -1))
	_p1_locked_in = false
	_p2_locked_in = false
	_roster_joy_axis_latches.clear()
	_update_roster_grid_visuals()


func _on_side_select_assignment_changed(cfg: Dictionary) -> void:
	_apply_side_select_config(cfg)


func _on_side_select_confirmed(cfg: Dictionary) -> void:
	_apply_side_select_config(cfg)
	_side_select_active = false
	if _side_select_panel != null and is_instance_valid(_side_select_panel):
		_side_select_panel.set_input_active(false)
	_update_roster_grid_visuals()
	if not _roster_slot_buttons.is_empty():
		var focus_idx: int = clampi(_p1_cursor_idx, 0, _roster_slot_buttons.size() - 1)
		UiFocusManager.grab_focus_deferred(_roster_slot_buttons[focus_idx])


func _on_side_select_cancelled() -> void:
	_side_select_active = false
	if _side_select_panel != null and is_instance_valid(_side_select_panel):
		_side_select_panel.set_input_active(false)
	_update_roster_grid_visuals()


func _on_toggle_side_select_input() -> void:
	_side_select_active = not _side_select_active
	if _side_select_panel != null and is_instance_valid(_side_select_panel):
		_side_select_panel.set_input_active(_side_select_active)
	AudioManager.play_sfx("ui_beep")
	_update_roster_grid_visuals()


func _on_roster_slot_button_pressed(slot_idx: int, cid: String) -> void:
	if _is_local_2p_active():
		if _selected_pick_target == "p2":
			_p2_cursor_idx = slot_idx
			_selected_opponent_id = cid
			_p2_locked_in = true
		else:
			_p1_cursor_idx = slot_idx
			_selected_roster_id = cid
			_selected_form_id = ""
			_p1_locked_in = true
		AudioManager.play_sfx("ui_select")
		_update_roster_grid_visuals()
		return

	if _selected_pick_target == "p2":
		_p2_cursor_idx = slot_idx
		_selected_opponent_id = cid
	else:
		_p1_cursor_idx = slot_idx
		_selected_roster_id = cid
		_selected_form_id = ""
	AudioManager.play_sfx("ui_select")
	_refresh_tournament_tab("roster", "RosterSlotBtn_" + cid)


func _update_roster_grid_visuals() -> void:
	var is_2p: bool = _is_local_2p_active()
	var roster_count: int = GameDatabase.ROSTER_ORDER.size()
	if roster_count > 0:
		_p1_cursor_idx = clampi(_p1_cursor_idx, 0, roster_count - 1)
		_p2_cursor_idx = clampi(_p2_cursor_idx, 0, roster_count - 1)

	if _roster_side_toggle_btn != null and is_instance_valid(_roster_side_toggle_btn):
		_roster_side_toggle_btn.text = (
			"✓ LATI ATTIVI (PREMI PER ROSTER)" if _side_select_active else "⇄ ASSEGNA LATI / CONTROLLER"
		)
		if _side_select_active:
			UiThemeFactory.style_button_colors(
				_roster_side_toggle_btn,
				UiThemeFactory.COL_WARN,
				Color(0.24, 0.20, 0.06, 0.94),
				Color(-1, -1, -1, -1),
				2
			)
		else:
			UiThemeFactory.style_button_colors(
				_roster_side_toggle_btn,
				UiThemeFactory.COL_DOSSIER,
				UiThemeFactory.COL_GLASS_BG,
				Color(-1, -1, -1, -1),
				1
			)

	if _roster_pick_p1_btn != null and is_instance_valid(_roster_pick_p1_btn):
		var p1_lock_suffix: String = " [PRONTO]" if (is_2p and _p1_locked_in) else ""
		_roster_pick_p1_btn.text = (tr("TOURNAMENT_SELECT_P1") % _selected_roster_id.to_upper()) + p1_lock_suffix
		if (is_2p and _p1_locked_in) or (not is_2p and _selected_pick_target == "p1"):
			UiThemeFactory.style_button_colors(
				_roster_pick_p1_btn, UiThemeFactory.COL_ACCENT, Color(0.08, 0.28, 0.14, 0.9), Color(-1, -1, -1, -1), 2
			)
		else:
			UiThemeFactory.style_button_colors(
				_roster_pick_p1_btn, UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_GLASS_BG, Color(-1, -1, -1, -1), 1
			)

	if _roster_pick_p2_btn != null and is_instance_valid(_roster_pick_p2_btn):
		var p2_lock_suffix: String = " [PRONTO]" if (is_2p and _p2_locked_in) else ""
		_roster_pick_p2_btn.text = (tr("TOURNAMENT_SELECT_P2") % _selected_opponent_id.to_upper()) + p2_lock_suffix
		if (is_2p and _p2_locked_in) or (not is_2p and _selected_pick_target == "p2"):
			UiThemeFactory.style_button_colors(
				_roster_pick_p2_btn, UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.9), Color(-1, -1, -1, -1), 2
			)
		else:
			UiThemeFactory.style_button_colors(
				_roster_pick_p2_btn, UiThemeFactory.COL_CYAN, UiThemeFactory.COL_GLASS_BG, Color(-1, -1, -1, -1), 1
			)

	if _roster_dual_status_lbl != null and is_instance_valid(_roster_dual_status_lbl):
		if _side_select_active:
			_roster_dual_status_lbl.text = (
				"MODALITA' SELEZIONE LATI ATTIVA — Usa D-Pad/Stick o A/D e Frecce "
				+ "per assegnare i controller, poi Conferma."
			)
			UiThemeFactory.set_text_color(_roster_dual_status_lbl, UiThemeFactory.COL_WARN)
		elif is_2p:
			if _p1_locked_in and _p2_locked_in:
				_roster_dual_status_lbl.text = (
					"2P PRONTI! [P1: %s ✓] vs [P2: %s ✓] — Premi Conferma o AVVIA MATCH per iniziare."
					% [_selected_roster_id.to_upper(), _selected_opponent_id.to_upper()]
				)
				UiThemeFactory.set_text_color(_roster_dual_status_lbl, UiThemeFactory.COL_ACCENT)
			else:
				var p1_state: String = "PRONTO ✓" if _p1_locked_in else "IN SELEZIONE"
				var p2_state: String = "PRONTO ✓" if _p2_locked_in else "IN SELEZIONE"
				_roster_dual_status_lbl.text = (
					"DOPPIO CURSORE 2P — P1 (%s)  |  P2 (%s) — Muovi i cursori indipendenti e premi Conferma."
					% [p1_state, p2_state]
				)
				UiThemeFactory.set_text_color(_roster_dual_status_lbl, UiThemeFactory.COL_CYAN)
		else:
			_roster_dual_status_lbl.text = tr("TOURNAMENT_GRID_HEADER")
			UiThemeFactory.set_text_color(_roster_dual_status_lbl, UiThemeFactory.COL_MUTED)

	for i: int in range(_roster_slot_buttons.size()):
		var btn: Button = _roster_slot_buttons[i]
		if btn == null or not is_instance_valid(btn) or i >= roster_count:
			continue
		var cid: String = GameDatabase.ROSTER_ORDER[i]
		var ch: Dictionary = GameDatabase.get_character(cid)
		var suffix: String = " [ALT]" if str(ch.get("status", "")) == "ALT_FORM" else ""
		var is_p1: bool = (i == _p1_cursor_idx) if is_2p else (_selected_roster_id == cid)
		var is_p2: bool = (i == _p2_cursor_idx) if is_2p else (_selected_opponent_id == cid)

		var tag: String = ""
		if is_p1:
			tag += " [P1 ✓]" if (is_2p and _p1_locked_in) else " [P1]"
		if is_p2:
			tag += " [P2 ✓]" if (is_2p and _p2_locked_in) else " [P2]"
		btn.text = str(ch.get("name", cid)) + suffix + tag

		var slot_col: Color = Color(1.0, 1.0, 1.0, 0.18)
		var slot_bg: Color = UiThemeFactory.COL_GLASS_BG
		var slot_bw: int = 1
		if is_p1 and is_p2:
			slot_col = UiThemeFactory.COL_WARN
			slot_bg = Color(0.14, 0.22, 0.18, 0.94)
			slot_bw = 3 if is_2p else 2
		elif is_p1:
			slot_col = UiThemeFactory.COL_ACCENT
			slot_bg = Color(0.08, 0.30, 0.16, 0.94) if (is_2p and _p1_locked_in) else Color(0.08, 0.24, 0.16, 0.90)
			slot_bw = 3 if (is_2p and _p1_locked_in) else 2
		elif is_p2:
			slot_col = UiThemeFactory.COL_CYAN
			slot_bg = Color(0.06, 0.26, 0.36, 0.94) if (is_2p and _p2_locked_in) else Color(0.06, 0.20, 0.28, 0.90)
			slot_bw = 3 if (is_2p and _p2_locked_in) else 2

		var focus_col: Color = UiThemeFactory.COL_CYAN if _selected_pick_target == "p2" else UiThemeFactory.COL_ACCENT
		UiThemeFactory.apply_button_states(
			btn,
			UiThemeFactory.make_button_style(slot_col, slot_bg, slot_bw),
			UiThemeFactory.make_button_style(focus_col, Color(0.10, 0.22, 0.26, 0.94), 2),
			UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.10, 0.26, 0.22, 0.96), 2, 12)
		)
		UiThemeFactory.set_text_color(btn, UiThemeFactory.COL_TEXT)


func _handle_dual_cursor_roster_input(event: InputEvent) -> bool:
	if _roster_slot_buttons.is_empty():
		return false
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner is OptionButton or focus_owner is LineEdit or focus_owner is TextEdit:
		return false

	var cmd: Dictionary = _resolve_dual_cursor_input(event)
	var slot: int = int(cmd.get("slot", 0))
	if slot == 0:
		return false
	var kind: String = str(cmd.get("kind", ""))
	if kind == "move":
		_move_player_roster_cursor(slot, int(cmd.get("dx", 0)), int(cmd.get("dy", 0)))
		return true
	if kind == "confirm":
		_confirm_player_roster_cursor(slot)
		return true
	if kind == "cancel":
		return _cancel_player_roster_cursor(slot)
	return false


func _resolve_dual_cursor_input(event: InputEvent) -> Dictionary:
	if event is InputEventJoypadButton:
		return _resolve_dual_cursor_joypad_button(event as InputEventJoypadButton)
	if event is InputEventJoypadMotion:
		return _resolve_dual_cursor_joypad_motion(event as InputEventJoypadMotion)
	if event is InputEventKey:
		return _resolve_dual_cursor_key(event as InputEventKey)
	return {}


func _resolve_dual_cursor_joypad_button(jb: InputEventJoypadButton) -> Dictionary:
	if not jb.pressed:
		return {}
	var slot: int = _slot_for_joypad_device(jb.device)
	if slot == 0:
		return {}
	match jb.button_index:
		JOY_BUTTON_DPAD_LEFT:
			return {"slot": slot, "kind": "move", "dx": -1, "dy": 0}
		JOY_BUTTON_DPAD_RIGHT:
			return {"slot": slot, "kind": "move", "dx": 1, "dy": 0}
		JOY_BUTTON_DPAD_UP:
			return {"slot": slot, "kind": "move", "dx": 0, "dy": -1}
		JOY_BUTTON_DPAD_DOWN:
			return {"slot": slot, "kind": "move", "dx": 0, "dy": 1}
		JOY_BUTTON_A:
			return {"slot": slot, "kind": "confirm"}
		JOY_BUTTON_B:
			return {"slot": slot, "kind": "cancel"}
	return {}


func _resolve_dual_cursor_joypad_motion(jm: InputEventJoypadMotion) -> Dictionary:
	if jm.axis != JOY_AXIS_LEFT_X and jm.axis != JOY_AXIS_LEFT_Y:
		return {}
	var slot: int = _slot_for_joypad_device(jm.device)
	if slot == 0:
		return {}
	var latch_key: String = "%d_%d" % [jm.device, jm.axis]
	var prev_dir: int = int(_roster_joy_axis_latches.get(latch_key, 0))
	var cur_dir: int = prev_dir
	if jm.axis_value <= -0.55:
		cur_dir = -1
	elif jm.axis_value >= 0.55:
		cur_dir = 1
	elif absf(jm.axis_value) <= 0.25:
		cur_dir = 0
	_roster_joy_axis_latches[latch_key] = cur_dir
	if cur_dir != 0 and cur_dir != prev_dir:
		if jm.axis == JOY_AXIS_LEFT_X:
			return {"slot": slot, "kind": "move", "dx": cur_dir, "dy": 0}
		return {"slot": slot, "kind": "move", "dx": 0, "dy": cur_dir}
	return {}


func _resolve_dual_cursor_key(ke: InputEventKey) -> Dictionary:
	if not ke.pressed or ke.echo:
		return {}
	var code: Key = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
	var is_shared_kb: bool = (
		(_p1_control_scheme == "kb_shared_p1" and _p2_control_scheme == "kb_shared_p2")
		or (_p1_control_scheme == "kb_shared_p2" and _p2_control_scheme == "kb_shared_p1")
	)
	if is_shared_kb:
		var left_slot: int = 1 if _p1_control_scheme == "kb_shared_p1" else 2
		var right_slot: int = 2 if left_slot == 1 else 1
		match code:
			KEY_A:
				return {"slot": left_slot, "kind": "move", "dx": -1, "dy": 0}
			KEY_D:
				return {"slot": left_slot, "kind": "move", "dx": 1, "dy": 0}
			KEY_W:
				return {"slot": left_slot, "kind": "move", "dx": 0, "dy": -1}
			KEY_S:
				return {"slot": left_slot, "kind": "move", "dx": 0, "dy": 1}
			KEY_F, KEY_SPACE:
				return {"slot": left_slot, "kind": "confirm"}
			KEY_Q:
				return {"slot": left_slot, "kind": "cancel"}
			KEY_LEFT:
				return {"slot": right_slot, "kind": "move", "dx": -1, "dy": 0}
			KEY_RIGHT:
				return {"slot": right_slot, "kind": "move", "dx": 1, "dy": 0}
			KEY_UP:
				return {"slot": right_slot, "kind": "move", "dx": 0, "dy": -1}
			KEY_DOWN:
				return {"slot": right_slot, "kind": "move", "dx": 0, "dy": 1}
			KEY_ENTER, KEY_KP_ENTER, KEY_J:
				return {"slot": right_slot, "kind": "confirm"}
			KEY_K, KEY_U:
				return {"slot": right_slot, "kind": "cancel"}
		return {}

	var kbm_slot: int = 0
	if _p1_control_scheme == "kbm_only":
		kbm_slot = 1
	elif _p2_control_scheme == "kbm_only":
		kbm_slot = 2
	if kbm_slot == 0:
		return {}
	match code:
		KEY_A, KEY_LEFT:
			return {"slot": kbm_slot, "kind": "move", "dx": -1, "dy": 0}
		KEY_D, KEY_RIGHT:
			return {"slot": kbm_slot, "kind": "move", "dx": 1, "dy": 0}
		KEY_W, KEY_UP:
			return {"slot": kbm_slot, "kind": "move", "dx": 0, "dy": -1}
		KEY_S, KEY_DOWN:
			return {"slot": kbm_slot, "kind": "move", "dx": 0, "dy": 1}
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_F:
			return {"slot": kbm_slot, "kind": "confirm"}
		KEY_BACKSPACE:
			return {"slot": kbm_slot, "kind": "cancel"}
	return {}


func _slot_for_joypad_device(device_id: int) -> int:
	if _p1_control_scheme.begins_with("pad_"):
		var dev1: int = _p1_device_id
		if dev1 < 0 and _p1_control_scheme.substr(4).is_valid_int():
			dev1 = int(_p1_control_scheme.substr(4))
		if dev1 == device_id:
			return 1
	if _p2_control_scheme.begins_with("pad_"):
		var dev2: int = _p2_device_id
		if dev2 < 0 and _p2_control_scheme.substr(4).is_valid_int():
			dev2 = int(_p2_control_scheme.substr(4))
		if dev2 == device_id:
			return 2
	return 0


func _move_player_roster_cursor(slot: int, dx: int, dy: int) -> void:
	var roster_count: int = GameDatabase.ROSTER_ORDER.size()
	if roster_count <= 0:
		return
	if slot == 1 and _p1_locked_in:
		return
	if slot == 2 and _p2_locked_in:
		return
	var cur: int = _p1_cursor_idx if slot == 1 else _p2_cursor_idx
	var next_idx: int = cur
	if dx != 0:
		next_idx = posmod(cur + dx, roster_count)
	elif dy != 0:
		var cand: int = cur + dy * 4
		if cand >= 0 and cand < roster_count:
			next_idx = cand
		else:
			next_idx = posmod(cur + dy, roster_count)
	if slot == 1:
		_p1_cursor_idx = next_idx
		_selected_roster_id = GameDatabase.ROSTER_ORDER[next_idx]
		_selected_form_id = ""
	else:
		_p2_cursor_idx = next_idx
		_selected_opponent_id = GameDatabase.ROSTER_ORDER[next_idx]
	AudioManager.play_sfx("ui_beep")
	_update_roster_grid_visuals()


func _confirm_player_roster_cursor(slot: int) -> void:
	var roster_count: int = GameDatabase.ROSTER_ORDER.size()
	if roster_count <= 0:
		return
	if _p1_locked_in and _p2_locked_in:
		AudioManager.play_sfx("ui_select")
		_start_tournament_match("match")
		return
	if slot == 1:
		_p1_cursor_idx = clampi(_p1_cursor_idx, 0, roster_count - 1)
		_selected_roster_id = GameDatabase.ROSTER_ORDER[_p1_cursor_idx]
		_selected_form_id = ""
		_p1_locked_in = true
	else:
		_p2_cursor_idx = clampi(_p2_cursor_idx, 0, roster_count - 1)
		_selected_opponent_id = GameDatabase.ROSTER_ORDER[_p2_cursor_idx]
		_p2_locked_in = true
	AudioManager.play_sfx("ui_select")
	_update_roster_grid_visuals()


func _cancel_player_roster_cursor(slot: int) -> bool:
	if slot == 1 and _p1_locked_in:
		_p1_locked_in = false
		AudioManager.play_sfx("ui_beep")
		_update_roster_grid_visuals()
		return true
	if slot == 2 and _p2_locked_in:
		_p2_locked_in = false
		AudioManager.play_sfx("ui_beep")
		_update_roster_grid_visuals()
		return true
	return false


# ── Modular Overlay Entry-Points (Alpha 0.1 — riuso da SlugBunkerHub.tscn in Alpha 0.2–0.3) ──


func set_overlay_mode(enabled: bool) -> void:
	_overlay_mode = enabled
	if _ui_root != null:
		_ui_root.visible = not enabled
	if _bg_fill != null:
		_bg_fill.visible = not enabled
	if _title_keyart != null:
		_title_keyart.visible = not enabled
	if _vignette_rect != null:
		_vignette_rect.visible = not enabled


func open_combat_hub_overlay(active_tab: String = "roster") -> void:
	_open_tournament_modal(active_tab)


func open_bunker_files_overlay() -> void:
	_open_bunker_files_modal()


func open_research_overlay() -> void:
	_open_research_modal()


func open_character_select_overlay() -> void:
	_open_tournament_modal("roster")


func open_arena_select_overlay() -> void:
	_open_tournament_modal("arenas")


func open_tournament_bracket_overlay() -> void:
	_open_tournament_modal("bracket")


func open_wardrobe_overlay() -> void:
	_open_tournament_modal("wardrobe")


func open_settings_overlay(active_tab: String = "video") -> void:
	_open_settings_modal(active_tab)


func open_album_overlay(active_tab: String = "dossiers") -> void:
	_open_album_modal(active_tab)


func open_id_me_overlay() -> void:
	_open_id_me_terminal()


func close_overlay() -> void:
	if _id_me_terminal != null and is_instance_valid(_id_me_terminal) and _id_me_terminal.visible:
		_id_me_terminal.close_terminal()
		return
	_close_modal()


func _open_bunker_files_modal() -> void:
	_clear_modal_body()
	_active_modal_kind = "bunker_files"
	_active_modal_tab = ""
	_show_modal(tr("BUNKER_FILES_MODAL_TITLE"))
	var intro := UiThemeFactory.make_label(
		tr("BUNKER_FILES_INTRO") % _get_build_version(), "body", UiThemeFactory.COL_DOSSIER_MANILA
	)
	_modal_body.add_child(intro)

	var grid := UiThemeFactory.make_grid(2, 10, 10)
	grid.name = "BunkerFilesGrid"
	_modal_body.add_child(grid)

	if not GameDatabase.TOURNAMENT_PLAYABLE_IDS.is_empty():
		GameState.mark_bunker_file_examined(GameDatabase.TOURNAMENT_PLAYABLE_IDS[0])

	var open_buttons: Array[Control] = []
	for fid: String in GameDatabase.TOURNAMENT_PLAYABLE_IDS:
		var ch_info: Dictionary = GameDatabase.get_character(fid)
		var fd: FighterData = CombatDatabase.get_fighter_data(fid)
		var card := UiThemeFactory.make_dossier_panel(UiThemeFactory.COL_DOSSIER_MANILA)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)

		var hb := UiThemeFactory.make_hbox(10)
		card.add_child(hb)
		hb.add_child(UiThemeFactory.make_portrait_badge(fid, UiThemeFactory.COL_CYAN, Vector2(64, 64)))

		var vb := UiThemeFactory.make_vbox(4)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)

		var title := UiThemeFactory.make_label(
			"%s  [%s]" % [str(ch_info.get("name", fid)).to_upper(), str(ch_info.get("archetype", "Fighter"))],
			"body",
			UiThemeFactory.COL_DOSSIER_PAPER
		)
		vb.add_child(title)

		var moves_cnt: int = fd.moves.size() if fd != null else 15
		var bio := UiThemeFactory.make_label(
			tr("BUNKER_FILES_BIO_FMT") % [str(ch_info.get("bio", "")), moves_cnt], "label", UiThemeFactory.COL_MUTED
		)
		vb.add_child(bio)

		var open_btn := Button.new()
		open_btn.name = "BunkerOpenBtn_" + fid
		open_btn.text = tr("BUNKER_FILES_OPEN_CARD_BTN")
		open_btn.pressed.connect(
			func() -> void:
				GameState.mark_bunker_file_examined(fid)
				_selected_roster_id = fid
				AudioManager.play_sfx("ui_select")
				_open_tournament_modal("roster")
		)
		vb.add_child(open_btn)
		open_buttons.append(open_btn)
	UiFocusManager.wire_grid_neighbors(open_buttons, 2, false, false)
	if _modal_close_btn != null and is_instance_valid(_modal_close_btn) and not open_buttons.is_empty():
		UiFocusManager.link_vertical([_modal_close_btn], open_buttons.slice(0, mini(2, open_buttons.size())))


func _open_research_modal() -> void:
	_clear_modal_body()
	_active_modal_kind = "research"
	_active_modal_tab = ""
	_show_modal(tr("RESEARCH_MODAL_TITLE"))
	var ver_str: String = _get_build_version()
	var pill := UiThemeFactory.make_status_pill(
		tr("RESEARCH_ARCHIVE_PILL") % ver_str.to_upper(), UiThemeFactory.COL_CYAN
	)
	_modal_body.add_child(pill)

	var sections: Array[Dictionary] = [
		{
			"title": tr("RESEARCH_SEC1_TITLE"),
			"body": tr("RESEARCH_SEC1_BODY") % ver_str,
		},
		{
			"title": tr("RESEARCH_SEC2_TITLE"),
			"body": tr("RESEARCH_SEC2_BODY"),
		},
		{
			"title": tr("RESEARCH_SEC3_TITLE"),
			"body": tr("RESEARCH_SEC3_BODY") % ver_str,
		},
	]
	for sec: Dictionary in sections:
		var card := UiThemeFactory.make_styled_panel(
			UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN)
		)
		_modal_body.add_child(card)
		var vb := UiThemeFactory.make_vbox(4)
		card.add_child(vb)
		var h := UiThemeFactory.make_label(str(sec["title"]), "body", UiThemeFactory.COL_ACCENT)
		vb.add_child(h)
		var b := UiThemeFactory.make_label(str(sec["body"]), "body", UiThemeFactory.COL_TEXT)
		vb.add_child(b)
