extends Control

## Schermata iniziale v1.4 BETA: pure Control UI (zero Node3D nella scena iniziale o negli autoload).
## Il turntable 3D è isolato esclusivamente dentro un SubViewport nella modale Roster dell'Antico Torneo.
## Include perimetro Beta bloccato, caricamento asincrono arena (load_threaded_request),
## roster ufficiale a 7 slot e Impostazioni complete a 4 schede (Video, Audio, Controlli, Accessibilità).

signal overlay_closed

const TOURNAMENT_SCENE_PATH := "res://scenes/tournament/tournament_arena.tscn"

const FIGHTER_CARDS := {
	"nastysean": "res://assets/ui/portrait_nastysean.jpg",
	"sansqlv": "res://assets/ui/portrait_sansqlv.jpg",
	"sansqlv_awakened": "res://assets/ui/portrait_sansqlv.jpg",
	"aledez": "res://assets/ui/card_aledez.jpg",
	"manuelito": "res://assets/ui/card_manuelito.jpg",
	"sonny_sawjer": "res://assets/ui/card_sonny_sawjer.jpg",
}

const PRESET_OPTIONS: Array[Dictionary] = [
	{"id": "low", "label": "Basso"},
	{"id": "medium", "label": "Medio"},
	{"id": "high", "label": "Alto"},
	{"id": "ultra", "label": "Ultra"},
]

const WINDOW_MODE_OPTIONS: Array[Dictionary] = [
	{"id": "windowed", "label": "Finestra"},
	{"id": "borderless", "label": "Senza bordi"},
	{"id": "fullscreen", "label": "Schermo intero"},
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
var _vignette_rect: ColorRect

var _preview_rig: Node3D
var _preview_mount: Node3D
var _preview_idle_style: String = "boxer"
var _selected_roster_id: String = "nastysean"
var _selected_form_id: String = ""
var _selected_opponent_id: String = "sonny_sawjer"
var _selected_arena_id: String = "owl_cave_arena"
var _selected_best_of: int = 3
var _selected_p2_mode: String = "cpu"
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
var _last_remap_info: Dictionary = {}
var _remap_status_message: String = ""
var _remap_status_is_swap: bool = false

func _get_card_texture(card_key: String) -> Texture2D:
	if _card_tex_cache.has(card_key):
		return _card_tex_cache[card_key]
	if not FIGHTER_CARDS.has(card_key):
		return null
	var path := str(FIGHTER_CARDS[card_key])
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	_card_tex_cache[card_key] = tex
	return tex

func _get_build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "Alpha 0.6.9")).strip_edges()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	RenderPipeline2026.configure_viewport(get_viewport())
	SteamManager.set_rich_presence("Nel Terminale Slug Bunker (%s)" % _get_build_version())
	if GameState.autoplay_title_music and not GameState.music_muted:
		AudioManager.play_music("slug_lofi")
	if not GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.connect(_on_settings_changed)
	if not GameState.profile_changed.is_connected(_update_id_badge):
		GameState.profile_changed.connect(_update_id_badge)
	if not AudioManager.music_track_changed.is_connected(_on_music_track_changed):
		AudioManager.music_track_changed.connect(_on_music_track_changed)
	if not AudioManager.music_mute_changed.is_connected(_on_music_mute_changed):
		AudioManager.music_mute_changed.connect(_on_music_mute_changed)

	_build_ui()
	_build_loading_overlay()
	_update_id_badge()
	_update_music_mute_button()
	_sync_process_state()
	if not _overlay_mode and _first_menu_btn != null:
		UiFocusManager.grab_focus_deferred(_first_menu_btn)

func _exit_tree() -> void:
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)
	if GameState.profile_changed.is_connected(_update_id_badge):
		GameState.profile_changed.disconnect(_update_id_badge)
	if AudioManager.music_track_changed.is_connected(_on_music_track_changed):
		AudioManager.music_track_changed.disconnect(_on_music_track_changed)
	if AudioManager.music_mute_changed.is_connected(_on_music_mute_changed):
		AudioManager.music_mute_changed.disconnect(_on_music_mute_changed)
	if _id_me_terminal != null and is_instance_valid(_id_me_terminal):
		if _id_me_terminal.overlay_closed.is_connected(_on_id_me_terminal_closed):
			_id_me_terminal.overlay_closed.disconnect(_on_id_me_terminal_closed)
		if _id_me_terminal.onboarding_completed.is_connected(_on_id_me_onboarding_completed):
			_id_me_terminal.onboarding_completed.disconnect(_on_id_me_onboarding_completed)
	_id_me_terminal = null

func _sync_process_state() -> void:
	var has_preview := (_preview_rig != null and is_instance_valid(_preview_rig))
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
				_loading_lbl.text = "Caricamento risorse arena... %d%%" % int(roundf(pct * 100.0))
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
					_open_load_error_modal("ERRORE CARICAMENTO SCENA", "Impossibile caricare la scena dell'arena selezionata. Puoi riprovare oppure tornare all'Hub.", done_path)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var failed_path := _loading_path
			cancel_async_scene_load()
			printerr("[TitleScreen] Errore caricamento asincrono arena: ", failed_path)
			if has_node("/root/RuntimeRecoveryOverlay"):
				_emit_scene_load_failure(failed_path, "load_failed")
			else:
				_open_load_error_modal("ERRORE CARICAMENTO SCENA", "Il caricamento asincrono dell'arena è stato interrotto. Puoi riprovare oppure tornare all'Hub.", failed_path)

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
		_loading_lbl.text = "Preparazione arena... 0%"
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
	_terminal_theme = UiThemeFactory.create_terminal_theme()
	if _ui_root and is_instance_valid(_ui_root):
		_ui_root.theme = _terminal_theme
	if _modal_layer and is_instance_valid(_modal_layer):
		_modal_layer.theme = _terminal_theme
	if _loading_layer and is_instance_valid(_loading_layer):
		_loading_layer.theme = _terminal_theme
	UiThemeFactory.refresh_node_high_contrast(self)

func _build_ui() -> void:
	_bg_fill = ColorRect.new()
	_bg_fill.name = "BackgroundFill"
	_bg_fill.color = Color("#050908")
	_bg_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_fill)

	if ResourceLoader.exists("res://assets/ui/title_keyart.jpg"):
		_title_keyart = TextureRect.new()
		_title_keyart.name = "TitleKeyArt"
		_title_keyart.texture = load("res://assets/ui/title_keyart.jpg")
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

	_terminal_theme = UiThemeFactory.create_terminal_theme()
	_ui_root = Control.new()
	_ui_root.name = "UiRoot"
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.theme = _terminal_theme
	add_child(_ui_root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 34)
	_ui_root.add_child(margin)

	var layout := Control.new()
	margin.add_child(layout)

	var left_col := VBoxContainer.new()
	left_col.position = Vector2(0, 0)
	left_col.custom_minimum_size = Vector2(510, 0)
	left_col.add_theme_constant_override("separation", 12)
	layout.add_child(left_col)

	var ver_str: String = _get_build_version()
	var ver_upper: String = ver_str.to_upper()

	var badge := Label.new()
	badge.name = "TitleVersionBadge"
	badge.text = "POST-NUCLEAR WINTER // SLUG TERMINAL // %s" % ver_upper
	badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(badge, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	badge.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	left_col.add_child(badge)

	var title := Label.new()
	title.text = "The Slaughter~out!?"
	UiThemeFactory.apply_font_size(title, 46, 1.35)
	title.add_theme_color_override("font_color", Color.WHITE)
	left_col.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "TitleSubtitle"
	subtitle.text = "Retrogame's  •  %s" % ver_upper
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_subheading(subtitle, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	subtitle.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	left_col.add_child(subtitle)

	var sep := ColorRect.new()
	sep.color = Color(1.0, 1.0, 1.0, 0.16)
	sep.custom_minimum_size = Vector2(440, 1)
	left_col.add_child(sep)

	var top_right_hud := VBoxContainer.new()
	top_right_hud.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right_hud.offset_left = -330
	top_right_hud.offset_right = 0
	top_right_hud.offset_top = 0
	top_right_hud.offset_bottom = 148
	top_right_hud.add_theme_constant_override("separation", 6)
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

	var arcade_row := HBoxContainer.new()
	arcade_row.alignment = BoxContainer.ALIGNMENT_END
	arcade_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_hud.add_child(arcade_row)
	arcade_row.add_child(UiThemeFactory.make_status_pill("TORNEO %s // 7 SLOT" % ver_upper, UiThemeFactory.COL_ACCENT))

	var mute_row := HBoxContainer.new()
	mute_row.alignment = BoxContainer.ALIGNMENT_END
	mute_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_hud.add_child(mute_row)
	_music_mute_btn = Button.new()
	_music_mute_btn.name = "BtnTitleMusicMute"
	_music_mute_btn.focus_mode = Control.FOCUS_ALL
	_music_mute_btn.custom_minimum_size = Vector2(260, 36)
	_music_mute_btn.tooltip_text = "Silenzia o riattiva la musica di sottofondo (Scorciatoia: M)"
	_music_mute_btn.pressed.connect(_toggle_title_music_mute)
	mute_row.add_child(_music_mute_btn)

	var menu_frame := PanelContainer.new()
	menu_frame.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1))
	left_col.add_child(menu_frame)
	UiThemeFactory.add_corner_brackets(menu_frame, UiThemeFactory.COL_ACCENT, 20.0, 1.2)

	var menu_box := VBoxContainer.new()
	menu_box.name = "MainMenuButtons"
	menu_box.add_theme_constant_override("separation", 7)
	menu_frame.add_child(menu_box)

	var items := [
		{
			"name": "BtnTournament",
			"label": "•  Antico torneo Shadow Slug  [1v1]",
			"cb": Callable(self, "_open_tournament_modal").bind("roster"),
			"style": "accent",
		},
		{
			"name": "BtnSettings",
			"label": "•  Impostazioni",
			"cb": Callable(self, "_open_settings_modal").bind("video"),
			"style": "normal",
		},
		{
			"name": "BtnAlbum",
			"label": "•  Album, trofei & Jukebox",
			"cb": Callable(self, "_open_album_modal").bind("dossiers"),
			"style": "normal",
		},
	]
	for item in items:
		var btn := Button.new()
		btn.name = str(item["name"])
		btn.text = str(item["label"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(470, 42)
		var st := str(item["style"])
		if st == "accent":
			btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(0.20, 0.85, 0.48, 0.55), Color(0.14, 0.42, 0.28, 0.42), 1))
			btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		elif st == "danger":
			btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 0.23, 0.36, 0.42), Color(0.32, 0.06, 0.11, 0.34), 1))
			btn.add_theme_color_override("font_color", Color("#ffb0bc"))
		elif st == "locked":
			btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(0.65, 0.65, 0.65, 0.20), Color(0.08, 0.09, 0.10, 0.45), 1))
			btn.add_theme_color_override("font_color", Color(0.68, 0.72, 0.70, 0.85))
		else:
			btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.16), Color(1.0, 1.0, 1.0, 0.08), 1))
			btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		var cb: Callable = item["cb"]
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_select")
			cb.call()
		)
		menu_box.add_child(btn)
		if _first_menu_btn == null:
			_first_menu_btn = btn

	_id_badge_btn = Button.new()
	_id_badge_btn.name = "IdMeButton"
	_id_badge_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_id_badge_btn.offset_left = -290
	_id_badge_btn.offset_top = -68
	_id_badge_btn.offset_right = 0
	_id_badge_btn.offset_bottom = 0
	_id_badge_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1))
	_id_badge_btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_id_badge_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_beep")
		_open_id_me_terminal()
	)
	layout.add_child(_id_badge_btn)
	UiThemeFactory.add_corner_brackets(_id_badge_btn, UiThemeFactory.COL_ACCENT, 14.0, 1.2)

	var steam_lbl := Label.new()
	steam_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	steam_lbl.offset_top = -32
	steam_lbl.offset_right = 680
	steam_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	steam_lbl.text = "STEAM: %s  •  BUILD: %s  •  ROSTER: 7 SLOT" % ["CONNESSO" if SteamManager.is_online() else "MODALITÀ LOCALE", ver_upper]
	UiThemeFactory.apply_caption(steam_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	steam_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	layout.add_child(steam_lbl)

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
	if ResourceLoader.exists("res://assets/ui/roster_backdrop.jpg"):
		_modal_backdrop.texture = load("res://assets/ui/roster_backdrop.jpg")
	_modal_layer.add_child(_modal_backdrop)

	_modal_container = PanelContainer.new()
	_modal_container.set_anchors_preset(Control.PRESET_CENTER)
	_modal_container.offset_left = -540
	_modal_container.offset_right = 540
	_modal_container.offset_top = -310
	_modal_container.offset_bottom = 310
	_modal_container.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.24), UiThemeFactory.COL_BG_SOLID, 1))
	_modal_layer.add_child(_modal_container)
	UiThemeFactory.add_corner_brackets(_modal_container, UiThemeFactory.COL_ACCENT, 22.0, 1.2)

	var m_vbox := VBoxContainer.new()
	m_vbox.add_theme_constant_override("separation", 12)
	_modal_container.add_child(m_vbox)

	var m_header := HBoxContainer.new()
	m_vbox.add_child(m_header)

	_modal_title = Label.new()
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_title(_modal_title)
	_modal_title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	m_header.add_child(_modal_title)

	_modal_close_btn = Button.new()
	_modal_close_btn.text = "CHIUDI [ESC]"
	_modal_close_btn.pressed.connect(_close_modal)
	m_header.add_child(_modal_close_btn)

	_modal_scroll = ScrollContainer.new()
	_modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_vbox.add_child(_modal_scroll)

	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 10)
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

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -260
	card.offset_right = 260
	card.offset_top = -95
	card.offset_bottom = 95
	card.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, UiThemeFactory.COL_BG_SOLID, 1))
	_loading_layer.add_child(card)
	UiThemeFactory.add_corner_brackets(card, UiThemeFactory.COL_ACCENT, 18.0, 1.4)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var head := Label.new()
	head.text = "CARICAMENTO ARENA SHADOWSLUG..."
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_heading(head)
	head.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	vb.add_child(head)

	_loading_bar = ProgressBar.new()
	_loading_bar.min_value = 0.0
	_loading_bar.max_value = 100.0
	_loading_bar.value = 0.0
	_loading_bar.custom_minimum_size = Vector2(440, 24)
	vb.add_child(_loading_bar)

	_loading_lbl = Label.new()
	_loading_lbl.text = "Preparazione arena... 0%"
	_loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	vb.add_child(_loading_lbl)

	_loading_cancel_btn = Button.new()
	_loading_cancel_btn.text = "ANNULLA"
	_loading_cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_loading_cancel_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_beep")
		cancel_async_scene_load()
	)
	vb.add_child(_loading_cancel_btn)

func _remap_button_name(action_id: String, scope: String) -> String:
	return "RemapBtn_%s_%s" % [scope, action_id]

func _cancel_remap_capture() -> void:
	var cancelled_action: String = _awaiting_remap_action
	var cancelled_scope: String = _awaiting_remap_scope
	_awaiting_remap_action = ""
	_awaiting_remap_scope = ""
	get_viewport().set_input_as_handled()
	AudioManager.play_sfx("ui_beep")
	_refresh_settings_tab("controls", _remap_button_name(cancelled_action, cancelled_scope))

func _complete_remap_capture(captured_event: InputEvent) -> void:
	var target_action: String = _awaiting_remap_action
	var target_scope: String = _awaiting_remap_scope
	_awaiting_remap_action = ""
	_awaiting_remap_scope = ""
	if InputManager.remap_action(target_action, captured_event, target_scope):
		AudioManager.play_sfx("ui_select")
		_last_remap_info = InputManager.get_last_remap_result()
		if bool(_last_remap_info.get("swapped", false)):
			_remap_status_is_swap = true
			_remap_status_message = "⇄  Scambio automatico: %s e %s hanno scambiato %s e %s." % [
				str(_last_remap_info.get("swapped_action_label", "")),
				str(_last_remap_info.get("action_label", "")),
				str(_last_remap_info.get("new_label", "")),
				str(_last_remap_info.get("swapped_to_label", "")),
			]
		else:
			_remap_status_is_swap = false
			var scope_lbl: String = "Controller" if target_scope == InputManager.BINDING_SCOPE_GAMEPAD else "Tastiera / Mouse"
			_remap_status_message = "✓  %s (%s) aggiornato a %s." % [
				str(_last_remap_info.get("action_label", target_action)),
				scope_lbl,
				str(_last_remap_info.get("new_label", "")),
			]
	get_viewport().set_input_as_handled()
	_refresh_settings_tab("controls", _remap_button_name(target_action, target_scope))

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
			if jb_chk.pressed and (
				jb_chk.button_index == JOY_BUTTON_B
				or (
					_awaiting_remap_scope != InputManager.BINDING_SCOPE_GAMEPAD
					and (jb_chk.button_index == JOY_BUTTON_BACK or jb_chk.button_index == JOY_BUTTON_START)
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
			elif event is InputEventJoypadMotion:
				var jm := event as InputEventJoypadMotion
				if absf(jm.axis_value) < InputManager.stick_deadzone:
					return
				_complete_remap_capture(jm)
				return
			elif event is InputEventKey:
				if (event as InputEventKey).pressed:
					get_viewport().set_input_as_handled()
				return
			elif event is InputEventMouseButton:
				if (event as InputEventMouseButton).pressed:
					get_viewport().set_input_as_handled()
				return
			return
		else:
			if event is InputEventKey:
				var ke := event as InputEventKey
				if not ke.pressed or ke.echo:
					return
				_complete_remap_capture(ke)
				return
			elif event is InputEventMouseButton:
				var mb := event as InputEventMouseButton
				if not mb.pressed:
					return
				_complete_remap_capture(mb)
				return
			elif event is InputEventJoypadButton:
				if (event as InputEventJoypadButton).pressed:
					get_viewport().set_input_as_handled()
				return
			return
	if _loading_layer != null and _loading_layer.visible:
		if _loading_focus_scope.handle_input(event):
			return
	elif _modal_layer != null and _modal_layer.visible:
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
			if not typing_text and (_loading_layer == null or not _loading_layer.visible) and (_modal_layer == null or not _modal_layer.visible):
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
	if _active_modal_kind == "album" and _active_album_tab == "jukebox":
		_refresh_album_tab("jukebox")

func _update_music_mute_button() -> void:
	if _music_mute_btn == null or not is_instance_valid(_music_mute_btn):
		return
	var playing: bool = AudioManager.is_music_playing()
	var muted: bool = AudioManager.is_music_muted()
	if muted or not playing:
		_music_mute_btn.text = "🔇  MUSICA: MUTO [M]  •  RIATTIVA" if muted else "🔇  MUSICA: FERMA [M]  •  AVVIA"
		_music_mute_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_WARN, Color(0.16, 0.12, 0.04, 0.88), 1))
		_music_mute_btn.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
	else:
		_music_mute_btn.text = "🔊  MUSICA: ON [M]  •  SILENZIA"
		_music_mute_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.18, 0.12, 0.88), 1))
		_music_mute_btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_music_mute_btn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, UiThemeFactory.COL_FOCUS_BG, 2, 10))

func _update_id_badge() -> void:
	if _id_badge_btn:
		_id_badge_btn.text = "• Id|me  //  %s\nRANK: %s  |  KARMA: %s" % [GameState.agent_tag, GameState.rank, GameState.karma_label]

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
	_last_remap_info.clear()
	_remap_status_message = ""
	_remap_status_is_swap = false
	_active_modal_kind = ""
	_modal_tab_buttons.clear()
	_modal_tab_content = null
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
	GameState.pending_match = {
		"player_id": p_id,
		"form_id": _selected_form_id,
		"opponent_id": opp_id,
		"arena_id": _selected_arena_id,
		"mode": mode,
		"best_of": _selected_best_of,
		"dummy_mode": _selected_dummy_mode,
		"cage_enabled": GameState.owl_cave_cage_enabled,
		"p2_control_mode": _selected_p2_mode if mode == "match" else "cpu",
		"ai_difficulty": GameState.ai_difficulty,
	}
	var err := request_async_scene_load(TOURNAMENT_SCENE_PATH)
	if err != OK:
		var delegated_to_router: bool = _overlay_mode and has_node("/root/HubSceneRouter")
		if not delegated_to_router:
			var reason: String = "busy" if err == ERR_BUSY else ("not_found" if err == ERR_FILE_NOT_FOUND else "request_failed")
			printerr("[TitleScreen] Errore avvio match (%d): %s" % [int(err), TOURNAMENT_SCENE_PATH])
			if has_node("/root/RuntimeRecoveryOverlay"):
				_emit_scene_load_failure(TOURNAMENT_SCENE_PATH, reason, err)
			else:
				_open_load_error_modal("ERRORE CARICAMENTO SCENA", "Impossibile avviare il caricamento dell'arena. Puoi riprovare oppure tornare all'Hub.", TOURNAMENT_SCENE_PATH)

func _start_training_room() -> void:
	_start_tournament_match("training")

func _open_load_error_modal(title_text: String, desc_text: String, retry_scene_path: String = TOURNAMENT_SCENE_PATH) -> void:
	_clear_modal_body()
	_active_modal_kind = "load_error"
	var pill := UiThemeFactory.make_status_pill("ERRORE CARICAMENTO", UiThemeFactory.COL_DANGER)
	_modal_body.add_child(pill)

	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = desc_text
	lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	_modal_body.add_child(lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	_modal_body.add_child(actions)

	var retry_btn := Button.new()
	retry_btn.name = "LoadErrorRetryBtn"
	retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	retry_btn.text = "RIPROVA"
	retry_btn.pressed.connect(func() -> void:
		_close_modal()
		if not retry_scene_path.is_empty():
			request_async_scene_load(retry_scene_path)
	)
	actions.add_child(retry_btn)

	var hub_btn := Button.new()
	hub_btn.name = "LoadErrorHubBtn"
	hub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub_btn.text = "TORNA ALL'HUB"
	hub_btn.pressed.connect(func() -> void:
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_tab_content_root().add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(260, 0)
	row.add_child(lbl)
	return row

func _refresh_settings_tab_styles() -> void:
	for tab_def: Dictionary in [
		{"id": "video", "label": "Video"},
		{"id": "audio", "label": "Audio"},
		{"id": "controls", "label": "Controlli"},
		{"id": "accessibility", "label": "Accessibilità"},
	]:
		var tid: String = str(tab_def["id"])
		var b: Button = _modal_tab_buttons.get(tid, null) as Button
		if b == null or not is_instance_valid(b):
			continue
		b.text = str(tab_def["label"]) + ("  ●" if _active_settings_tab == tid else "")
		if _active_settings_tab == tid:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.10, 0.30, 0.18, 0.88), 2))
			b.add_theme_stylebox_override("hover", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.12, 0.36, 0.22, 0.94), 2))
			b.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.10, 0.30, 0.18, 0.96), 2, 12))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		else:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.16), UiThemeFactory.COL_GLASS_BG, 1))
			b.add_theme_stylebox_override("hover", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.08, 0.16, 0.22, 0.86), 1))
			b.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.06, 0.16, 0.18, 0.96), 2, 12))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)

func _refresh_settings_tab(active_tab: String, restore_focus_name: String = "") -> void:
	if _active_modal_kind != "settings" or _modal_tab_content == null or not is_instance_valid(_modal_tab_content):
		_open_settings_modal(active_tab)
		return
	var target_focus_name: String = restore_focus_name
	if target_focus_name.is_empty() and active_tab == _active_settings_tab:
		var vp: Viewport = get_viewport()
		var focused: Control = vp.gui_get_focus_owner() if vp != null else null
		if focused != null and is_instance_valid(focused) and _modal_tab_content.is_ancestor_of(focused):
			target_focus_name = str(focused.name)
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
	if not target_focus_name.is_empty():
		var target_ctrl: Control = UiFocusManager.find_control_by_name(_modal_tab_content, target_focus_name)
		if target_ctrl != null and is_instance_valid(target_ctrl):
			UiFocusManager.grab_focus_deferred(target_ctrl)

func _open_settings_modal(active_tab: String = "video") -> void:
	if _active_modal_kind == "settings" and _modal_tab_content != null and is_instance_valid(_modal_tab_content):
		_refresh_settings_tab(active_tab)
		return
	_clear_modal_body()
	_active_modal_kind = "settings"
	_active_settings_tab = active_tab

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_modal_body.add_child(tabs)

	for t: Dictionary in [
		{"id": "video", "label": "Video"},
		{"id": "audio", "label": "Audio"},
		{"id": "controls", "label": "Controlli"},
		{"id": "accessibility", "label": "Accessibilità"},
	]:
		var tid: String = str(t["id"])
		var b := Button.new()
		b.name = "SettingsTab_" + tid
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_beep")
			_refresh_settings_tab(tid)
		)
		tabs.add_child(b)
		_modal_tab_buttons[tid] = b

	_modal_tab_content = VBoxContainer.new()
	_modal_tab_content.name = "SettingsTabContent"
	_modal_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_tab_content.add_theme_constant_override("separation", 10)
	_modal_body.add_child(_modal_tab_content)

	_refresh_settings_tab(active_tab)
	var initial_tab_btn: Control = _modal_tab_buttons.get(_active_settings_tab, null) as Control
	_show_modal("IMPOSTAZIONI — VIDEO, AUDIO, CONTROLLI & ACCESSIBILITÀ", false, initial_tab_btn)

func _build_settings_video_tab() -> void:
	var preset_row := _add_settings_row("Preset Grafico")
	var preset_opt := OptionButton.new()
	preset_opt.name = "VideoPresetOption"
	preset_opt.custom_minimum_size = Vector2(240, 32)
	var p_sel := 2
	for i in range(PRESET_OPTIONS.size()):
		preset_opt.add_item(str(PRESET_OPTIONS[i]["label"]), i)
		if str(PRESET_OPTIONS[i]["id"]) == GameState.graphics_preset:
			p_sel = i
	preset_opt.selected = p_sel
	preset_opt.item_selected.connect(func(idx: int):
		GameState.set_setting("graphics_preset", str(PRESET_OPTIONS[idx]["id"]))
		AudioManager.play_sfx("ui_select")
		_refresh_settings_tab("video", "VideoPresetOption")
	)
	preset_row.add_child(preset_opt)

	var res_row := _add_settings_row("Risoluzione Schermo")
	var res_opt := OptionButton.new()
	res_opt.custom_minimum_size = Vector2(240, 32)
	for i in range(GameState.VIDEO_RESOLUTIONS.size()):
		var rv: Vector2i = GameState.VIDEO_RESOLUTIONS[i]
		res_opt.add_item("%dx%d" % [rv.x, rv.y], i)
	res_opt.selected = clampi(GameState.resolution_index, 0, GameState.VIDEO_RESOLUTIONS.size() - 1)
	res_opt.item_selected.connect(func(idx: int):
		GameState.set_setting("resolution_index", idx)
		AudioManager.play_sfx("ui_beep")
	)
	res_row.add_child(res_opt)

	var wm_row := _add_settings_row("Modalità Finestra")
	var wm_opt := OptionButton.new()
	wm_opt.custom_minimum_size = Vector2(240, 32)
	var wm_sel := 0
	for i in range(WINDOW_MODE_OPTIONS.size()):
		wm_opt.add_item(str(WINDOW_MODE_OPTIONS[i]["label"]), i)
		if str(WINDOW_MODE_OPTIONS[i]["id"]) == GameState.window_mode:
			wm_sel = i
	wm_opt.selected = wm_sel
	wm_opt.item_selected.connect(func(idx: int):
		GameState.set_setting("window_mode", str(WINDOW_MODE_OPTIONS[idx]["id"]))
		AudioManager.play_sfx("ui_beep")
	)
	wm_row.add_child(wm_opt)

	var sc_row := _add_settings_row("Upscaling 3D")
	var sc_opt := OptionButton.new()
	sc_opt.custom_minimum_size = Vector2(240, 32)
	var sc_sel := 2
	for i in range(SCALING_MODE_OPTIONS.size()):
		sc_opt.add_item(str(SCALING_MODE_OPTIONS[i]["label"]), i)
		if str(SCALING_MODE_OPTIONS[i]["id"]) == GameState.scaling_3d_mode:
			sc_sel = i
	sc_opt.selected = sc_sel
	sc_opt.item_selected.connect(func(idx: int):
		GameState.set_setting("scaling_3d_mode", str(SCALING_MODE_OPTIONS[idx]["id"]))
		AudioManager.play_sfx("ui_beep")
	)
	sc_row.add_child(sc_opt)

	var scale_row := _add_settings_row("Scala Risoluzione 3D")
	var scale_sl := HSlider.new()
	scale_sl.min_value = 0.50
	scale_sl.max_value = 1.00
	scale_sl.step = 0.05
	scale_sl.value = GameState.scaling_3d_scale
	scale_sl.custom_minimum_size = Vector2(260, 24)
	var scale_val := Label.new()
	scale_val.text = "%d%%" % int(roundf(GameState.scaling_3d_scale * 100.0))
	scale_val.custom_minimum_size = Vector2(60, 0)
	scale_sl.value_changed.connect(func(v: float):
		scale_val.text = "%d%%" % int(roundf(v * 100.0))
		GameState.set_setting("scaling_3d_scale", v)
	)
	scale_row.add_child(scale_sl)
	scale_row.add_child(scale_val)

	var fps_row := _add_settings_row("Limite FPS")
	var fps_opt := OptionButton.new()
	fps_opt.custom_minimum_size = Vector2(240, 32)
	var fps_sel := 0
	for i in range(GameState.FPS_CAP_OPTIONS.size()):
		var cap: int = int(GameState.FPS_CAP_OPTIONS[i])
		fps_opt.add_item("Illimitato" if cap == 0 else ("%d FPS" % cap), i)
		if cap == GameState.fps_cap:
			fps_sel = i
	fps_opt.selected = fps_sel
	fps_opt.item_selected.connect(func(idx: int):
		GameState.set_setting("fps_cap", int(GameState.FPS_CAP_OPTIONS[idx]))
		AudioManager.play_sfx("ui_beep")
	)
	fps_row.add_child(fps_opt)

	var toggles := [
		{"key": "vsync_enabled", "label": "VSync (Sincronizzazione verticale)", "val": GameState.vsync_enabled},
		{"key": "auto_camera", "label": "Auto-Cam Fluida (Attiva di default)", "val": GameState.auto_camera},
		{"key": "outline_enabled", "label": "Contorni 3D Stilizzati", "val": GameState.outline_enabled},
		{"key": "gore_enabled", "label": "Gore / Fatality Splatter", "val": GameState.gore_enabled},
		{"key": "bloom_enabled", "label": "HDR Glow / Bloom (Forward+)", "val": GameState.bloom_enabled},
		{"key": "ssao_enabled", "label": "SSAO (Occlusione Ambientale)", "val": GameState.ssao_enabled},
		{"key": "volumetric_fog_enabled", "label": "Nebbia Volumetrica", "val": GameState.volumetric_fog_enabled},
	]
	for t in toggles:
		var chk := CheckButton.new()
		chk.text = str(t["label"])
		chk.button_pressed = bool(t["val"])
		var tkey := str(t["key"])
		chk.toggled.connect(func(pressed: bool):
			GameState.set_setting(tkey, pressed)
			AudioManager.play_sfx("ui_beep")
		)
		_tab_content_root().add_child(chk)

func _build_settings_audio_tab() -> void:
	var sliders := [
		{"key": "master_volume", "label": "Master — Volume Generale", "val": GameState.master_volume},
		{"key": "music_volume", "label": "Music — Musica / Jukebox", "val": GameState.music_volume},
		{"key": "voice_volume", "label": "Voice — Annunciatore / Voci", "val": GameState.voice_volume},
		{"key": "sfx_volume", "label": "SFX — Effetti Combattimento", "val": GameState.sfx_volume},
		{"key": "ambience_volume", "label": "Ambience — Ambiente", "val": GameState.ambience_volume},
		{"key": "ui_volume", "label": "UI — Interfaccia", "val": GameState.ui_volume},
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
		pct.text = "%d%%" % int(roundf(float(s["val"]) * 100.0))
		pct.custom_minimum_size = Vector2(60, 0)
		sl.value_changed.connect(func(v: float):
			pct.text = "%d%%" % int(roundf(v * 100.0))
			GameState.set_setting(skey, v)
		)
		row.add_child(sl)
		row.add_child(pct)

	var autoplay_chk := CheckButton.new()
	autoplay_chk.name = "AutoplayTitleMusicCheck"
	autoplay_chk.text = "Avvia musica automaticamente nella schermata iniziale"
	autoplay_chk.button_pressed = GameState.autoplay_title_music
	autoplay_chk.toggled.connect(func(pressed: bool):
		GameState.set_setting("autoplay_title_music", pressed)
		AudioManager.play_sfx("ui_beep")
	)
	_tab_content_root().add_child(autoplay_chk)

func _build_settings_controls_tab() -> void:
	var tab_root: VBoxContainer = _tab_content_root()

	# 1. Fascia controlli compatta superiore (Preset PC, Deadzone, Vibrazione)
	var strip_panel := PanelContainer.new()
	var strip_sb := UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.14), Color(0.055, 0.078, 0.105, 0.88), 1)
	strip_sb.content_margin_top = 8
	strip_sb.content_margin_bottom = 8
	strip_sb.content_margin_left = 12
	strip_sb.content_margin_right = 12
	strip_panel.add_theme_stylebox_override("panel", strip_sb)
	tab_root.add_child(strip_panel)

	var strip_vb := VBoxContainer.new()
	strip_vb.add_theme_constant_override("separation", 6)
	strip_panel.add_child(strip_vb)

	var toggles_row := HBoxContainer.new()
	toggles_row.add_theme_constant_override("separation", 18)
	strip_vb.add_child(toggles_row)

	var preset_chk := CheckButton.new()
	preset_chk.name = "ControlsPresetCheck"
	preset_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_chk.text = "Preset Comandi: Solo Tastiera (WASD + J/K/L/U/I)"
	preset_chk.button_pressed = GameState.input_preset == "keyboard_only"
	preset_chk.toggled.connect(func(pressed: bool):
		var preset_id := "keyboard_only" if pressed else "pc_primary"
		GameState.set_setting("input_preset", preset_id)
		_last_remap_info.clear()
		_remap_status_is_swap = false
		_remap_status_message = "✓  Preset PC aggiornato (%s). I comandi Controller personalizzati sono stati preservati." % ("Solo Tastiera" if pressed else "Tastiera + Mouse")
		AudioManager.play_sfx("ui_beep")
		_refresh_settings_tab("controls", "ControlsPresetCheck")
	)
	toggles_row.add_child(preset_chk)

	var vib_chk := CheckButton.new()
	vib_chk.name = "ControlsVibrationCheck"
	vib_chk.text = "Vibrazione Controller (Gamepad Rumble)"
	vib_chk.button_pressed = GameState.vibration_enabled
	vib_chk.toggled.connect(func(pressed: bool):
		GameState.set_setting("vibration_enabled", pressed)
		AudioManager.play_sfx("ui_beep")
	)
	toggles_row.add_child(vib_chk)

	var dz_row := HBoxContainer.new()
	dz_row.add_theme_constant_override("separation", 12)
	strip_vb.add_child(dz_row)

	var dz_title := Label.new()
	dz_title.text = "Deadzone Stick Analogico"
	dz_title.custom_minimum_size = Vector2(220, 0)
	dz_title.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	UiThemeFactory.apply_label(dz_title)
	dz_row.add_child(dz_title)

	var dz_sl := HSlider.new()
	dz_sl.name = "ControlsDeadzoneSlider"
	dz_sl.min_value = 0.10
	dz_sl.max_value = 0.50
	dz_sl.step = 0.05
	dz_sl.value = GameState.stick_deadzone
	dz_sl.custom_minimum_size = Vector2(260, 22)
	var dz_lbl := Label.new()
	dz_lbl.name = "ControlsDeadzoneValueLabel"
	dz_lbl.text = "%d%%" % int(roundf(GameState.stick_deadzone * 100.0))
	dz_lbl.custom_minimum_size = Vector2(56, 0)
	dz_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	UiThemeFactory.apply_label(dz_lbl)
	dz_sl.value_changed.connect(func(v: float):
		dz_lbl.text = "%d%%" % int(roundf(v * 100.0))
		GameState.set_setting("stick_deadzone", v)
	)
	dz_row.add_child(dz_sl)
	dz_row.add_child(dz_lbl)

	# 2. Banner istruzioni (ciano) + conferma scambio conflitti (verde fosforo)
	var hint := Label.new()
	hint.name = "ControlsRemapHintLabel"
	if not _awaiting_remap_action.is_empty():
		var awaiting_scope_lbl := "Controller" if _awaiting_remap_scope == InputManager.BINDING_SCOPE_GAMEPAD else "Tastiera / Mouse"
		var awaiting_action_lbl := _awaiting_remap_action
		for e_it in InputManager.REMAPPABLE_ACTIONS:
			if str(e_it.get("action", "")) == _awaiting_remap_action:
				awaiting_action_lbl = str(e_it.get("label", _awaiting_remap_action))
				break
		hint.text = "ⓘ  In ascolto per %s (%s) — premi il nuovo input (ESC o Cerchio/B annulla)." % [awaiting_action_lbl, awaiting_scope_lbl]
	else:
		hint.text = "ⓘ  Seleziona una cella Tastiera / Mouse o Controller e premi il nuovo input (ESC o Cerchio/B annulla)."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	UiThemeFactory.apply_label(hint)
	tab_root.add_child(hint)

	if not _remap_status_message.is_empty():
		var status_panel := PanelContainer.new()
		status_panel.name = "ControlsRemapStatusBanner"
		var border_col: Color = UiThemeFactory.COL_ACCENT if _remap_status_is_swap else UiThemeFactory.COL_CYAN
		var bg_col: Color = Color(0.04, 0.16, 0.08, 0.90) if _remap_status_is_swap else Color(0.04, 0.14, 0.20, 0.88)
		var status_sb := UiThemeFactory.make_panel_style(border_col, bg_col, 1)
		status_sb.content_margin_top = 6
		status_sb.content_margin_bottom = 6
		status_sb.content_margin_left = 12
		status_sb.content_margin_right = 12
		status_panel.add_theme_stylebox_override("panel", status_sb)
		tab_root.add_child(status_panel)

		var status_lbl := Label.new()
		status_lbl.name = "ControlsRemapStatusLabel"
		status_lbl.text = _remap_status_message
		status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status_lbl.add_theme_color_override("font_color", border_col)
		UiThemeFactory.apply_label(status_lbl)
		status_panel.add_child(status_lbl)

	# 3. Tabella rimappatura a doppia colonna (Azione | Tastiera / Mouse | Controller)
	var header_panel := PanelContainer.new()
	header_panel.name = "ControlsTableHeader"
	var header_sb := UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.14), Color(0.04, 0.06, 0.085, 0.94), 1)
	header_sb.content_margin_top = 6
	header_sb.content_margin_bottom = 6
	header_sb.content_margin_left = 12
	header_sb.content_margin_right = 12
	header_panel.add_theme_stylebox_override("panel", header_sb)
	tab_root.add_child(header_panel)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	header_panel.add_child(header_row)

	var h_action := Label.new()
	h_action.text = "AZIONE"
	h_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_action.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	UiThemeFactory.apply_caption(h_action)
	header_row.add_child(h_action)

	var h_pc := Label.new()
	h_pc.text = "TASTIERA / MOUSE"
	h_pc.custom_minimum_size = Vector2(200, 0)
	h_pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_pc.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	UiThemeFactory.apply_caption(h_pc)
	header_row.add_child(h_pc)

	var h_gp := Label.new()
	h_gp.text = "CONTROLLER"
	h_gp.custom_minimum_size = Vector2(200, 0)
	h_gp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_gp.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	UiThemeFactory.apply_caption(h_gp)
	header_row.add_child(h_gp)

	var table_scroll := ScrollContainer.new()
	table_scroll.name = "ControlsRemapScroll"
	table_scroll.custom_minimum_size = Vector2(0, 215 if not _remap_status_message.is_empty() else 252)
	table_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table_scroll.follow_focus = true
	tab_root.add_child(table_scroll)

	var table_vb := VBoxContainer.new()
	table_vb.name = "ControlsRemapTable"
	table_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_vb.add_theme_constant_override("separation", 3)
	table_scroll.add_child(table_vb)

	var updated_action: String = str(_last_remap_info.get("action", ""))
	var updated_scope: String = str(_last_remap_info.get("scope", ""))
	var swapped_action: String = str(_last_remap_info.get("swapped_action", "")) if bool(_last_remap_info.get("swapped", false)) else ""

	for i in range(InputManager.REMAPPABLE_ACTIONS.size()):
		var entry: Dictionary = InputManager.REMAPPABLE_ACTIONS[i]
		var action_id := str(entry["action"])
		var is_updated_row: bool = (action_id == updated_action)
		var row_bg: Color = Color(0.06, 0.088, 0.118, 0.72) if (i % 2 == 1) else Color(0.042, 0.062, 0.086, 0.52)
		var row_border: Color = UiThemeFactory.COL_CYAN if is_updated_row else Color(1.0, 1.0, 1.0, 0.08)

		var row_panel := PanelContainer.new()
		row_panel.name = "RemapRow_" + action_id
		row_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row_sb := UiThemeFactory.make_panel_style(row_border, row_bg, 1)
		row_sb.content_margin_top = 4
		row_sb.content_margin_bottom = 4
		row_sb.content_margin_left = 12
		row_sb.content_margin_right = 12
		row_panel.add_theme_stylebox_override("panel", row_sb)
		table_vb.add_child(row_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row_panel.add_child(row)

		var label_box := HBoxContainer.new()
		label_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label_box.add_theme_constant_override("separation", 8)
		row.add_child(label_box)

		var act_lbl := Label.new()
		act_lbl.text = str(entry["label"])
		act_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		UiThemeFactory.apply_body(act_lbl)
		label_box.add_child(act_lbl)

		if is_updated_row:
			var badge := Label.new()
			badge.text = "AGGIORNATO"
			badge.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
			UiThemeFactory.apply_caption(badge)
			label_box.add_child(badge)
		elif not swapped_action.is_empty() and action_id == swapped_action:
			var swap_badge := Label.new()
			swap_badge.text = "SCAMBIATO"
			swap_badge.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
			UiThemeFactory.apply_caption(swap_badge)
			label_box.add_child(swap_badge)

		for scope in [InputManager.BINDING_SCOPE_PC, InputManager.BINDING_SCOPE_GAMEPAD]:
			var rbtn := Button.new()
			rbtn.name = _remap_button_name(action_id, scope)
			rbtn.custom_minimum_size = Vector2(200, 30)
			var is_listening: bool = (_awaiting_remap_action == action_id and _awaiting_remap_scope == scope)
			var is_updated_cell: bool = (action_id == updated_action and scope == updated_scope)
			var is_swapped_cell: bool = (not swapped_action.is_empty() and action_id == swapped_action and scope == updated_scope)
			if is_listening:
				rbtn.text = "[ ... ]"
				rbtn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.24, 0.14, 0.92), 2))
				rbtn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.24, 0.14, 0.96), 2, 8))
				rbtn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
			elif is_updated_cell:
				rbtn.text = InputManager.get_action_binding_label(action_id, scope)
				rbtn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_CYAN, Color(0.06, 0.22, 0.30, 0.90), 2))
				rbtn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.96), 2, 8))
				rbtn.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
			elif is_swapped_cell:
				rbtn.text = InputManager.get_action_binding_label(action_id, scope)
				rbtn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.20, 0.12, 0.88), 1))
				rbtn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, UiThemeFactory.COL_FOCUS_BG, 2, 8))
				rbtn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
			else:
				rbtn.text = InputManager.get_action_binding_label(action_id, scope)
				rbtn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.18), Color(0.032, 0.048, 0.068, 0.94), 1))
				rbtn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, UiThemeFactory.COL_FOCUS_BG, 2, 8))
				rbtn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
			rbtn.pressed.connect(func():
				_awaiting_remap_action = action_id
				_awaiting_remap_scope = scope
				AudioManager.play_sfx("ui_beep")
				_refresh_settings_tab("controls", _remap_button_name(action_id, scope))
			)
			row.add_child(rbtn)

	# 4. Barra azioni footer con reset separati per PC, Controller e Tutto
	var footer_row := HBoxContainer.new()
	footer_row.name = "ControlsFooterBar"
	footer_row.add_theme_constant_override("separation", 10)
	tab_root.add_child(footer_row)

	var footer_tag := Label.new()
	footer_tag.text = "THE SLAUGHTER~OUT!? // SYSTEM CONFIG"
	footer_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_tag.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	UiThemeFactory.apply_caption(footer_tag)
	footer_row.add_child(footer_tag)

	var reset_pc_btn := Button.new()
	reset_pc_btn.name = "ResetPcBindingsBtn"
	reset_pc_btn.text = "Ripristina PC"
	reset_pc_btn.custom_minimum_size = Vector2(150, 36)
	reset_pc_btn.pressed.connect(func():
		InputManager.reset_pc_bindings_to_default()
		_last_remap_info.clear()
		_remap_status_is_swap = false
		_remap_status_message = "✓  Comandi Tastiera / Mouse ripristinati al preset attivo."
		AudioManager.play_sfx("ui_select")
		_refresh_settings_tab("controls", "ResetPcBindingsBtn")
	)
	footer_row.add_child(reset_pc_btn)

	var reset_gp_btn := Button.new()
	reset_gp_btn.name = "ResetGamepadBindingsBtn"
	reset_gp_btn.text = "Ripristina Controller"
	reset_gp_btn.custom_minimum_size = Vector2(185, 36)
	reset_gp_btn.pressed.connect(func():
		InputManager.reset_gamepad_bindings_to_default()
		_last_remap_info.clear()
		_remap_status_is_swap = false
		_remap_status_message = "✓  Comandi Controller ripristinati ai predefiniti."
		AudioManager.play_sfx("ui_select")
		_refresh_settings_tab("controls", "ResetGamepadBindingsBtn")
	)
	footer_row.add_child(reset_gp_btn)

	var reset_all_btn := Button.new()
	reset_all_btn.name = "ResetPredefinitiBtn"
	reset_all_btn.text = "Ripristina Tutto"
	reset_all_btn.custom_minimum_size = Vector2(165, 36)
	reset_all_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.22, 0.12, 0.90), 2))
	reset_all_btn.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	reset_all_btn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.08, 0.28, 0.16, 0.96), 2, 8))
	reset_all_btn.pressed.connect(func():
		InputManager.reset_bindings_to_default()
		_last_remap_info.clear()
		_remap_status_is_swap = false
		_remap_status_message = "✓  Tutti i comandi (PC e Controller) e la deadzone sono stati ripristinati."
		AudioManager.play_sfx("ui_select")
		_refresh_settings_tab("controls", "ResetPredefinitiBtn")
	)
	footer_row.add_child(reset_all_btn)

func _build_settings_accessibility_tab() -> void:
	var tab_root: VBoxContainer = _tab_content_root()
	var shake_row := _add_settings_row("Intensità Screen-Shake")
	var shake_sl := HSlider.new()
	shake_sl.min_value = 0.0
	shake_sl.max_value = 1.0
	shake_sl.step = 0.05
	shake_sl.value = GameState.screen_shake_percent
	shake_sl.custom_minimum_size = Vector2(280, 24)
	var shake_lbl := Label.new()
	shake_lbl.text = "%d%%" % int(roundf(GameState.screen_shake_percent * 100.0))
	shake_lbl.custom_minimum_size = Vector2(60, 0)
	shake_sl.value_changed.connect(func(v: float):
		shake_lbl.text = "%d%%" % int(roundf(v * 100.0))
		GameState.set_setting("screen_shake_percent", v)
	)
	shake_row.add_child(shake_sl)
	shake_row.add_child(shake_lbl)

	var flash_chk := CheckButton.new()
	flash_chk.text = "Riduci Flash e Lampi Visivi (fotosensibilità)"
	flash_chk.button_pressed = GameState.reduce_flash_enabled
	flash_chk.toggled.connect(func(pressed: bool):
		GameState.set_setting("reduce_flash_enabled", pressed)
		AudioManager.play_sfx("ui_beep")
	)
	tab_root.add_child(flash_chk)

	var hc_chk := CheckButton.new()
	hc_chk.name = "HighContrastChk"
	hc_chk.text = "Modalità Alto Contrasto (WCAG AAA — superfici opache, zero blur, bordi netti)"
	hc_chk.button_pressed = GameState.high_contrast_enabled
	hc_chk.toggled.connect(func(pressed: bool):
		GameState.set_setting("high_contrast_enabled", pressed)
		AudioManager.play_sfx("ui_beep")
	)
	tab_root.add_child(hc_chk)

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
	text_scale_sl.value_changed.connect(func(v: float) -> void:
		text_scale_lbl.text = "%d%%" % int(roundf(v * 100.0))
		GameState.set_setting("ui_text_scale", v)
	)
	text_scale_row.add_child(text_scale_sl)
	text_scale_row.add_child(text_scale_lbl)

	var captions_chk := CheckButton.new()
	captions_chk.name = "CaptionsEnabledChk"
	captions_chk.text = "Sottotitoli (Closed Captions — Annunciatore e Monitor Video)"
	captions_chk.button_pressed = GameState.captions_enabled
	captions_chk.toggled.connect(func(pressed: bool):
		GameState.set_setting("captions_enabled", pressed)
		AudioManager.play_sfx("ui_beep")
	)
	tab_root.add_child(captions_chk)

	var sfx_captions_chk := CheckButton.new()
	sfx_captions_chk.name = "SfxCaptionsEnabledChk"
	sfx_captions_chk.text = "Indicatori Sonori SFX e Ambiente (con direzione 3D)"
	sfx_captions_chk.button_pressed = GameState.sfx_captions_enabled
	sfx_captions_chk.toggled.connect(func(pressed: bool):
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
	cap_scale_sl.value_changed.connect(func(v: float) -> void:
		cap_scale_lbl.text = "%d%%" % int(roundf(v * 100.0))
		GameState.set_setting("caption_scale", v)
	)
	cap_scale_row.add_child(cap_scale_sl)
	cap_scale_row.add_child(cap_scale_lbl)

	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	note.text = "Le opzioni di accessibilità regolano istantaneamente la scala testo (fino al 200%), riducono la vibrazione telecamera, l'intensità di hit-flash e luci OmniLight3D dei colpi, dimezzano le scintille e attivano superfici opache ad alto contrasto su tutti i menu e HUD."
	tab_root.add_child(note)

func _refresh_album_tab_styles() -> void:
	for tab_def: Dictionary in [
		{"id": "dossiers", "label": "Dossier FBI"},
		{"id": "trophies", "label": "Trofei / Steam"},
		{"id": "jukebox", "label": "Jukebox Records"},
		{"id": "arenas", "label": "Codex Arene"},
	]:
		var tid: String = str(tab_def["id"])
		var b: Button = _modal_tab_buttons.get(tid, null) as Button
		if b == null or not is_instance_valid(b):
			continue
		b.text = str(tab_def["label"]) + ("  ●" if _active_album_tab == tid else "")
		if _active_album_tab == tid:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.10, 0.30, 0.18, 0.88), 2))
			b.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.10, 0.30, 0.18, 0.96), 2, 12))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		else:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.16), UiThemeFactory.COL_GLASS_BG, 1))
			b.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.06, 0.16, 0.18, 0.96), 2, 12))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)

func _refresh_album_tab(active_tab: String, restore_focus_name: String = "") -> void:
	if _active_modal_kind != "album" or _modal_tab_content == null or not is_instance_valid(_modal_tab_content):
		_open_album_modal(active_tab)
		return
	var target_focus_name: String = restore_focus_name
	var same_tab: bool = (active_tab == _active_album_tab)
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
			for d in GameDatabase.DOSSIERS:
				var unlocked := GameState.dossiers_found.has(d["id"])
				var card := PanelContainer.new()
				tab_root.add_child(card)
				var vb := VBoxContainer.new()
				card.add_child(vb)
				var h := Label.new()
				h.text = "%s — %s  [%s]" % [d["code"], d["title"], "RECUPERATO" if unlocked else "NON TROVATO"]
				h.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if unlocked else UiThemeFactory.COL_MUTED)
				vb.add_child(h)
				var body_lbl := Label.new()
				body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body_lbl.text = "\n".join(d["body"]) if unlocked else ("Settore: %s — Disponibile nello Story Mode post-Beta." % d["sector"])
				vb.add_child(body_lbl)
		"trophies":
			for tr in GameDatabase.TROPHIES:
				var got := GameState.trophies_unlocked.has(tr["id"])
				var card := PanelContainer.new()
				tab_root.add_child(card)
				var l := Label.new()
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.text = "[%s] %s — %s" % ["✓" if got else " ", tr["name"], tr["desc"]]
				l.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if got else UiThemeFactory.COL_MUTED)
				card.add_child(l)
		"jukebox":
			if ResourceLoader.exists("res://assets/ui/jukebox_audio_terminal.png"):
				var jt := TextureRect.new()
				jt.name = "JukeboxTerminalBanner"
				jt.texture = load("res://assets/ui/jukebox_audio_terminal.png")
				jt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				jt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				jt.custom_minimum_size = Vector2(0, 150)
				tab_root.add_child(jt)
			var cur_track: String = AudioManager.get_current_track()
			var is_playing: bool = AudioManager.is_music_playing()
			var is_muted: bool = AudioManager.is_music_muted()
			var status_card := PanelContainer.new()
			status_card.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT if is_playing else UiThemeFactory.COL_MUTED, UiThemeFactory.COL_GLASS_BG, 1))
			tab_root.add_child(status_card)
			var status_lbl := Label.new()
			status_lbl.name = "JukeboxStatusLabel"
			status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if is_playing and not cur_track.is_empty():
				status_lbl.text = "STATO: IN RIPRODUZIONE  •  %s" % AudioManager.get_track_title(cur_track)
				status_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
			elif is_muted and not cur_track.is_empty():
				status_lbl.text = "STATO: FERMO (MUTO)  •  %s" % AudioManager.get_track_title(cur_track)
				status_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_WARN)
			else:
				status_lbl.text = "STATO: FERMO  •  Nessuna traccia attiva"
				status_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
			status_card.add_child(status_lbl)
			for track in AudioManager.get_track_list():
				var tr_id := str(track["id"])
				var is_active: bool = (tr_id == cur_track and is_playing)
				var row := HBoxContainer.new()
				row.name = "JukeboxTrackRow_" + tr_id
				row.add_theme_constant_override("separation", 10)
				tab_root.add_child(row)
				var l := Label.new()
				l.name = "JukeboxTrackLabel_" + tr_id
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.text = "%s  (%s)%s" % [track["title"], track["bpm"], "  [IN RIPRODUZIONE]" if is_active else ""]
				if is_active:
					l.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
				row.add_child(l)
				var play_b := Button.new()
				play_b.name = "JukeboxPlayBtn_" + tr_id
				play_b.text = "IN RIPRODUZIONE" if is_active else "RIPRODUCI"
				if is_active:
					play_b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.10, 0.30, 0.18, 0.88), 2))
					play_b.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
				play_b.pressed.connect(func():
					if AudioManager.is_music_muted():
						AudioManager.set_music_muted(false)
					AudioManager.play_music(tr_id)
				)
				row.add_child(play_b)
			var stop_b := Button.new()
			stop_b.name = "JukeboxStopBtn"
			stop_b.text = "FERMA AUDIO"
			stop_b.pressed.connect(func(): AudioManager.stop_music())
			tab_root.add_child(stop_b)
		"arenas":
			for a in GameDatabase.ARENAS:
				var card := PanelContainer.new()
				tab_root.add_child(card)
				var vb := VBoxContainer.new()
				card.add_child(vb)
				var h := Label.new()
				h.text = "%s — %s" % [a["name"], a["subtitle"]]
				h.add_theme_color_override("font_color", a["accent"])
				vb.add_child(h)
				var l := Label.new()
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.text = "%s\nCaratteristica: %s" % [a["lore"], a["stage_feature"]]
				vb.add_child(l)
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

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_modal_body.add_child(tabs)

	for t: Dictionary in [
		{"id": "dossiers", "label": "Dossier FBI"},
		{"id": "trophies", "label": "Trofei / Steam"},
		{"id": "jukebox", "label": "Jukebox Records"},
		{"id": "arenas", "label": "Codex Arene"},
	]:
		var tid: String = str(t["id"])
		var b := Button.new()
		b.name = "AlbumTab_" + tid
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_beep")
			_refresh_album_tab(tid)
		)
		tabs.add_child(b)
		_modal_tab_buttons[tid] = b

	_modal_tab_content = VBoxContainer.new()
	_modal_tab_content.name = "AlbumTabContent"
	_modal_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_tab_content.add_theme_constant_override("separation", 10)
	_modal_body.add_child(_modal_tab_content)

	_refresh_album_tab(active_tab)
	var initial_tab_btn: Control = _modal_tab_buttons.get(_active_album_tab, null) as Control
	_show_modal("ALBUM, TROFEI & ARCHIVIO SLAUGHTERHOUSE", false, initial_tab_btn)

func _refresh_tournament_tab_styles() -> void:
	for t: Dictionary in [
		{"id": "roster", "label": "01. Scontro Diretto"},
		{"id": "bracket", "label": "02. Antico Torneo ShadowSlug"},
		{"id": "wardrobe", "label": "03. Abbigliamento & Potenziamenti"},
		{"id": "training", "label": "04. Stanza Allenamento"},
		{"id": "arenas", "label": "Arene (10)"},
	]:
		var tid: String = str(t["id"])
		var b: Button = _modal_tab_buttons.get(tid, null) as Button
		if b == null or not is_instance_valid(b):
			continue
		b.text = str(t["label"])
		var tab_col: Color = UiThemeFactory.COL_CYAN if tid == "training" else UiThemeFactory.COL_ACCENT
		if _active_tournament_tab == tid:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(tab_col, Color(0.08, 0.24, 0.30, 0.88), 2))
			b.add_theme_stylebox_override("hover", UiThemeFactory.make_button_style(tab_col, Color(0.11, 0.31, 0.38, 0.94), 2))
			b.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.08, 0.24, 0.30, 0.96), 2, 12))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		else:
			b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.16), UiThemeFactory.COL_GLASS_BG, 1))
			b.add_theme_stylebox_override("hover", UiThemeFactory.make_button_style(tab_col, Color(0.08, 0.16, 0.22, 0.86), 1))
			b.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.06, 0.16, 0.22, 0.96), 2, 12))
			b.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)

func _open_tournament_modal(active_tab: String = "roster") -> void:
	if _active_modal_kind == "tournament" and _modal_tab_content != null and is_instance_valid(_modal_tab_content):
		_refresh_tournament_tab(active_tab)
		return
	_clear_modal_body()
	_active_modal_kind = "tournament"
	_active_tournament_tab = active_tab

	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 6)
	_modal_body.add_child(tabs)
	for t: Dictionary in [
		{"id": "roster", "label": "01. Scontro Diretto"},
		{"id": "bracket", "label": "02. Antico Torneo ShadowSlug"},
		{"id": "wardrobe", "label": "03. Abbigliamento & Potenziamenti"},
		{"id": "training", "label": "04. Stanza Allenamento"},
		{"id": "arenas", "label": "Arene (10)"},
	]:
		var tid: String = str(t["id"])
		var b := Button.new()
		b.name = "TournamentTab_" + tid
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_beep")
			_refresh_tournament_tab(tid)
		)
		tabs.add_child(b)
		_modal_tab_buttons[tid] = b

	_modal_tab_content = VBoxContainer.new()
	_modal_tab_content.name = "TournamentTabContent"
	_modal_tab_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_tab_content.add_theme_constant_override("separation", 10)
	_modal_body.add_child(_modal_tab_content)

	_refresh_tournament_tab(active_tab)
	var initial_tab_btn: Control = _modal_tab_buttons.get(_active_tournament_tab, null) as Control
	_show_modal("HUB COMBATTIMENTO — %s (16 SLOT: 7 ATTIVI)" % _get_build_version().to_upper(), true, initial_tab_btn)

func _refresh_tournament_tab(active_tab: String, restore_focus_name: String = "") -> void:
	if _active_modal_kind != "tournament" or _modal_tab_content == null or not is_instance_valid(_modal_tab_content):
		_open_tournament_modal(active_tab)
		return
	_active_tournament_tab = active_tab
	_refresh_tournament_tab_styles()
	_preview_rig = null
	_preview_mount = null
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
		var ahdr := Label.new()
		ahdr.text = "SCELTA ARENA DI COMBATTIMENTO (10 LOCATION UFFICIALI)"
		ahdr.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
		tab_root.add_child(ahdr)
		for a in GameDatabase.ARENAS:
			var aid_str := str(a.get("id", ""))
			var card := PanelContainer.new()
			tab_root.add_child(card)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 10)
			card.add_child(hb)
			var l := Label.new()
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.text = "%s — %s\n%s\n[%s]" % [a["name"], a["subtitle"], a["lore"], a.get("stage_feature", "")]
			hb.add_child(l)
			var sel_b := Button.new()
			sel_b.name = "ArenaSelectBtn_" + aid_str
			sel_b.text = "SELEZIONATA ✓" if _selected_arena_id == aid_str else "USA ARENA"
			sel_b.pressed.connect(func():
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

	if active_tab == "training":
		var tr_card := PanelContainer.new()
		tr_card.name = "TrainingSetupCard"
		tr_card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN))
		tab_root.add_child(tr_card)
		var tr_vb := VBoxContainer.new()
		tr_vb.add_theme_constant_override("separation", 10)
		tr_card.add_child(tr_vb)

		var tr_hdr := Label.new()
		tr_hdr.text = "04 STANZA DELL'ALLENAMENTO — LAB COMBAT & 15 MOSSE"
		tr_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_subheading(tr_hdr)
		tr_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
		tr_vb.add_child(tr_hdr)

		var tr_desc := Label.new()
		tr_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tr_desc.text = "Selezione fighter/dummy live, comportamenti dummy (Fermo, Parata, Contrattacca, CPU), reset rapido posizioni/barre ([Backspace]), toggle Hitbox/Hurtbox 3D e checklist live delle 15 mosse."
		tr_vb.add_child(tr_desc)

		var tr_row := HFlowContainer.new()
		tr_row.add_theme_constant_override("h_separation", 12)
		tr_row.add_theme_constant_override("v_separation", 8)
		tr_vb.add_child(tr_row)

		var tp_opt := OptionButton.new()
		var tp_idx := 0
		for i in range(GameDatabase.ROSTER_ORDER.size()):
			var cid := GameDatabase.ROSTER_ORDER[i]
			tp_opt.add_item("P1: %s" % str(GameDatabase.get_fighter_profile(cid).get("name", cid)), i)
			if cid == _selected_roster_id:
				tp_idx = i
		tp_opt.selected = tp_idx
		tp_opt.item_selected.connect(func(idx: int):
			_selected_roster_id = GameDatabase.ROSTER_ORDER[idx]
			_selected_form_id = ""
		)
		tr_row.add_child(tp_opt)

		var td_opt := OptionButton.new()
		var td_idx := 0
		for i in range(GameDatabase.TOURNAMENT_OPPONENTS.size()):
			var op: Dictionary = GameDatabase.TOURNAMENT_OPPONENTS[i]
			td_opt.add_item("Dummy: %s" % str(op["name"]), i)
			if str(op["id"]) == _selected_opponent_id:
				td_idx = i
		td_opt.selected = td_idx
		td_opt.item_selected.connect(func(idx: int):
			_selected_opponent_id = str(GameDatabase.TOURNAMENT_OPPONENTS[idx]["id"])
		)
		tr_row.add_child(td_opt)

		var dm_defs := [
			{"id": "stand", "label": "Fermo"},
			{"id": "block", "label": "Parata"},
			{"id": "counter", "label": "Contrattacca"},
			{"id": "cpu", "label": "CPU"},
		]
		var dm_opt := OptionButton.new()
		var dm_idx := 0
		for i in range(dm_defs.size()):
			dm_opt.add_item("Comportamento: %s" % str(dm_defs[i]["label"]), i)
			if str(dm_defs[i]["id"]) == _selected_dummy_mode:
				dm_idx = i
		dm_opt.selected = dm_idx
		dm_opt.item_selected.connect(func(idx: int):
			_selected_dummy_mode = str(dm_defs[idx]["id"])
		)
		tr_row.add_child(dm_opt)

		var ta_cage_chk := CheckButton.new()
		ta_cage_chk.name = "OwlCageToggle"
		ta_cage_chk.text = "Gabbia Metallica (Owl Cave)"
		ta_cage_chk.button_pressed = GameState.owl_cave_cage_enabled
		ta_cage_chk.visible = (_selected_arena_id == "owl_cave_arena")
		ta_cage_chk.toggled.connect(func(on: bool):
			GameState.owl_cave_cage_enabled = on
		)

		var ta_opt := OptionButton.new()
		var ta_idx := 0
		for i in range(GameDatabase.ARENAS.size()):
			var ar: Dictionary = GameDatabase.ARENAS[i]
			ta_opt.add_item("Arena: %s" % str(ar["name"]), i)
			if str(ar["id"]) == _selected_arena_id:
				ta_idx = i
		ta_opt.selected = ta_idx
		ta_opt.item_selected.connect(func(idx: int):
			_selected_arena_id = str(GameDatabase.ARENAS[idx]["id"])
			ta_cage_chk.visible = (_selected_arena_id == "owl_cave_arena")
		)
		tr_row.add_child(ta_opt)
		tr_row.add_child(ta_cage_chk)

		var go_tr := Button.new()
		go_tr.name = "StartTrainingModalButton"
		go_tr.text = "🎯  AVVIA STANZA ALLENAMENTO (04)"
		go_tr.custom_minimum_size = Vector2(0, 44)
		go_tr.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.96), 2))
		go_tr.pressed.connect(func():
			AudioManager.play_sfx("ui_select")
			_start_training_room()
		)
		tr_vb.add_child(go_tr)
		_restore_tab_focus(restore_focus_name)
		return

	var pick_bar := HBoxContainer.new()
	pick_bar.add_theme_constant_override("separation", 10)
	tab_root.add_child(pick_bar)
	var p1_pick := Button.new()
	p1_pick.name = "PickTargetP1Btn"
	p1_pick.text = "SELEZIONA P1 (%s)" % _selected_roster_id.to_upper()
	if _selected_pick_target == "p1":
		p1_pick.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.08, 0.28, 0.14, 0.9), 1))
	p1_pick.pressed.connect(func():
		_selected_pick_target = "p1"
		_refresh_tournament_tab("roster", "PickTargetP1Btn")
	)
	pick_bar.add_child(p1_pick)
	var p2_pick := Button.new()
	p2_pick.name = "PickTargetP2Btn"
	p2_pick.text = "SELEZIONA P2 (%s)" % _selected_opponent_id.to_upper()
	if _selected_pick_target == "p2":
		p2_pick.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.9), 1))
	p2_pick.pressed.connect(func():
		_selected_pick_target = "p2"
		_refresh_tournament_tab("roster", "PickTargetP2Btn")
	)
	pick_bar.add_child(p2_pick)

	var p2_mode_opt := OptionButton.new()
	p2_mode_opt.name = "LocalModeSelect"
	var p2_modes := [
		{"id": "cpu", "label": "1P vs CPU"},
		{"id": "pad_vs_pad", "label": "2P: Pad vs Pad"},
		{"id": "kbm_vs_pad", "label": "2P: KB+Mouse vs Pad"},
		{"id": "shared_kb", "label": "2P: Tastiera Condivisa"},
	]
	var pm_sel := 0
	for i in range(p2_modes.size()):
		p2_mode_opt.add_item(str(p2_modes[i]["label"]), i)
		if str(p2_modes[i]["id"]) == _selected_p2_mode:
			pm_sel = i
	p2_mode_opt.selected = pm_sel
	p2_mode_opt.item_selected.connect(func(idx: int):
		_selected_p2_mode = str(p2_modes[idx]["id"])
	)
	pick_bar.add_child(p2_mode_opt)

	var diff_opt := OptionButton.new()
	diff_opt.name = "AiDifficultySelect"
	var diffs := [
		{"id": "easy", "label": "IA: Facile"},
		{"id": "normal", "label": "IA: Normale"},
		{"id": "hard", "label": "IA: Difficile"},
		{"id": "master", "label": "IA: Master"},
	]
	var d_sel := 1
	for i in range(diffs.size()):
		diff_opt.add_item(str(diffs[i]["label"]), i)
		if str(diffs[i]["id"]) == GameState.ai_difficulty:
			d_sel = i
	diff_opt.selected = d_sel
	diff_opt.item_selected.connect(func(idx: int):
		GameState.ai_difficulty = str(diffs[idx]["id"])
		GameState.save_progress()
	)
	pick_bar.add_child(diff_opt)

	var grid_hdr := Label.new()
	grid_hdr.text = "SCELTA PERSONAGGI — GRIGLIA 16 SLOT (7 ATTIVI / 9 BLOCCATI)"
	grid_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(grid_hdr)
	grid_hdr.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	tab_root.add_child(grid_hdr)

	var slot_grid := GridContainer.new()
	slot_grid.name = "CharacterSelectGrid"
	slot_grid.columns = 4
	slot_grid.add_theme_constant_override("h_separation", 8)
	slot_grid.add_theme_constant_override("v_separation", 6)
	tab_root.add_child(slot_grid)

	for i in range(16):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 34)
		if i < GameDatabase.ROSTER_ORDER.size():
			var cid := GameDatabase.ROSTER_ORDER[i]
			btn.name = "RosterSlotBtn_" + cid
			var ch := GameDatabase.get_character(cid)
			var suffix := " [ALT]" if ch.get("status", "") == "ALT_FORM" else ""
			var tag := ""
			var is_p1: bool = (_selected_roster_id == cid)
			var is_p2: bool = (_selected_opponent_id == cid)
			if is_p1:
				tag += " [P1]"
			if is_p2:
				tag += " [P2]"
			btn.text = str(ch.get("name", cid)) + suffix + tag
			var slot_col: Color = UiThemeFactory.COL_ACCENT if is_p1 else (UiThemeFactory.COL_CYAN if is_p2 else Color(1.0, 1.0, 1.0, 0.18))
			var slot_bg: Color = Color(0.08, 0.24, 0.16, 0.90) if is_p1 else (Color(0.06, 0.20, 0.28, 0.90) if is_p2 else UiThemeFactory.COL_GLASS_BG)
			var slot_bw: int = 2 if (is_p1 or is_p2) else 1
			var focus_col: Color = UiThemeFactory.COL_CYAN if _selected_pick_target == "p2" else UiThemeFactory.COL_ACCENT
			btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(slot_col, slot_bg, slot_bw))
			btn.add_theme_stylebox_override("hover", UiThemeFactory.make_button_style(focus_col, Color(0.10, 0.22, 0.26, 0.94), 2))
			btn.add_theme_stylebox_override("focus", UiThemeFactory.make_focus_style(UiThemeFactory.COL_FOCUS_RING, Color(0.10, 0.26, 0.22, 0.96), 2, 12))
			btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
			btn.pressed.connect(func():
				if _selected_pick_target == "p2":
					_selected_opponent_id = cid
				else:
					_selected_roster_id = cid
					_selected_form_id = ""
				AudioManager.play_sfx("ui_select")
				_refresh_tournament_tab("roster", "RosterSlotBtn_" + cid)
			)
		else:
			btn.text = "🔒 SLOT #%02d" % (i + 1)
			btn.disabled = true
			btn.add_theme_stylebox_override("disabled", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.10), Color(0.04, 0.05, 0.07, 0.48), 1))
			btn.add_theme_color_override("font_disabled_color", UiThemeFactory.COL_MUTED)
		slot_grid.add_child(btn)

	var sel := GameDatabase.get_character(_selected_roster_id)
	var match_box := HFlowContainer.new()
	match_box.name = "TournamentLaunchBar"
	match_box.add_theme_constant_override("h_separation", 10)
	match_box.add_theme_constant_override("v_separation", 6)
	tab_root.add_child(match_box)

	var opp_lbl := Label.new()
	opp_lbl.text = "AVVERSARIO:"
	match_box.add_child(opp_lbl)
	var opp_opt := OptionButton.new()
	opp_opt.name = "OpponentSelect"
	var opp_sel_idx := 0
	for i in range(GameDatabase.TOURNAMENT_OPPONENTS.size()):
		var op: Dictionary = GameDatabase.TOURNAMENT_OPPONENTS[i]
		opp_opt.add_item(str(op["name"]), i)
		if str(op["id"]) == _selected_opponent_id:
			opp_sel_idx = i
	opp_opt.selected = opp_sel_idx
	opp_opt.item_selected.connect(func(idx: int):
		_selected_opponent_id = str(GameDatabase.TOURNAMENT_OPPONENTS[idx]["id"])
	)
	match_box.add_child(opp_opt)

	var ar_lbl := Label.new()
	ar_lbl.text = "ARENA:"
	match_box.add_child(ar_lbl)
	var ar_cage_chk := CheckButton.new()
	ar_cage_chk.name = "OwlCageToggle"
	ar_cage_chk.text = "Gabbia Metallica (Owl Cave)"
	ar_cage_chk.button_pressed = GameState.owl_cave_cage_enabled
	ar_cage_chk.visible = (_selected_arena_id == "owl_cave_arena")
	ar_cage_chk.toggled.connect(func(on: bool):
		GameState.owl_cave_cage_enabled = on
	)

	var ar_opt := OptionButton.new()
	ar_opt.name = "ArenaSelect"
	var ar_sel_idx := 0
	for i in range(GameDatabase.ARENAS.size()):
		var ar: Dictionary = GameDatabase.ARENAS[i]
		ar_opt.add_item(str(ar["name"]), i)
		if str(ar["id"]) == _selected_arena_id:
			ar_sel_idx = i
	ar_opt.selected = ar_sel_idx
	ar_opt.item_selected.connect(func(idx: int):
		_selected_arena_id = str(GameDatabase.ARENAS[idx]["id"])
		ar_cage_chk.visible = (_selected_arena_id == "owl_cave_arena")
	)
	match_box.add_child(ar_opt)
	match_box.add_child(ar_cage_chk)

	var bo_opt := OptionButton.new()
	bo_opt.name = "BestOfSelect"
	bo_opt.add_item("Best of 3 (2 Round)", 0)
	bo_opt.add_item("Best of 5 (3 Round)", 1)
	bo_opt.selected = 1 if _selected_best_of == 5 else 0
	bo_opt.item_selected.connect(func(idx: int):
		_selected_best_of = 5 if idx == 1 else 3
	)
	match_box.add_child(bo_opt)

	var fight_btn := Button.new()
	fight_btn.name = "StartTournamentButton"
	fight_btn.text = "⚔  AVVIA SCONTRO 1v1"
	fight_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.08, 0.28, 0.14, 0.96), 2))
	fight_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_select")
		_start_tournament_match("match")
	)
	match_box.add_child(fight_btn)

	var train_btn := Button.new()
	train_btn.name = "StartTrainingButton"
	train_btn.text = "🎯  ALLENAMENTO 04"
	train_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_CYAN, Color(0.06, 0.22, 0.30, 0.94), 1))
	train_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_select")
		_start_training_room()
	)
	match_box.add_child(train_btn)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 18)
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
	var prev_env := CharacterModelBuilder.create_modern_environment(Color("#090f16"), Color("#1b2634"), 0.72, Color("#12202d"), 0.0)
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

	var card_key := _selected_form_id if not _selected_form_id.is_empty() and FIGHTER_CARDS.has(_selected_form_id) else _selected_roster_id
	if FIGHTER_CARDS.has(card_key) and ResourceLoader.exists(str(FIGHTER_CARDS[card_key])):
		var cframe := PanelContainer.new()
		cframe.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cframe.custom_minimum_size = Vector2(180, 250)
		split.add_child(cframe)
		UiThemeFactory.add_corner_brackets(cframe, sel.get("accent_color", UiThemeFactory.COL_ACCENT), 10.0, 2.0)
		var crect := TextureRect.new()
		crect.name = "FighterCardPortrait"
		crect.texture = _get_card_texture(card_key)
		crect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		crect.custom_minimum_size = Vector2(164, 236)
		cframe.add_child(crect)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	split.add_child(info)

	var head := Label.new()
	head.text = "%s  —  %s" % [sel["name"], sel["role"]]
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_font_size(head, 20)
	head.add_theme_color_override("font_color", sel.get("accent_color", UiThemeFactory.COL_ACCENT))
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
		var st_lbl := Label.new()
		st_lbl.text = InputPromptManager.format_tokens("COMBO BASE: %s\nABILITÀ: %s" % [
			sel["combo_notation"], sel["ability_name"]
		])
		st_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
		info.add_child(st_lbl)

		var bar_grid := VBoxContainer.new()
		bar_grid.add_theme_constant_override("separation", 3)
		info.add_child(bar_grid)
		for stat_def in [
			{"label": "ATK", "val": int(st["atk"]), "col": UiThemeFactory.COL_DANGER},
			{"label": "DEF", "val": int(st["def"]), "col": UiThemeFactory.COL_ACCENT},
			{"label": "ST ", "val": int(st["st"]), "col": UiThemeFactory.COL_CYAN},
		]:
			var srow := HBoxContainer.new()
			srow.add_theme_constant_override("separation", 8)
			bar_grid.add_child(srow)
			var slbl := Label.new()
			slbl.text = "%s %d/5" % [str(stat_def["label"]), int(stat_def["val"])]
			slbl.custom_minimum_size = Vector2(72, 0)
			UiThemeFactory.apply_label(slbl)
			slbl.add_theme_color_override("font_color", UiThemeFactory.COL_DOSSIER)
			srow.add_child(slbl)
			var sbar := UiThemeFactory.SegmentedBar.new(5, stat_def["col"], Vector2(140, 12))
			sbar.ratio = float(stat_def["val"]) / 5.0
			srow.add_child(sbar)

	var forms: Array = sel.get("alternate_forms", [])
	if not forms.is_empty():
		var f_row := HFlowContainer.new()
		f_row.add_theme_constant_override("h_separation", 6)
		info.add_child(f_row)
		var base_b := Button.new()
		base_b.name = "FormBaseBtn"
		base_b.text = "FORMA BASE" + (" ✓" if _selected_form_id.is_empty() else "")
		base_b.pressed.connect(func():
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
			fb.pressed.connect(func():
				_selected_form_id = fid
				AudioManager.play_sfx("occult")
				_refresh_tournament_tab("roster", "FormBtn_" + fid)
			)
			f_row.add_child(fb)

	var styles: Array = sel.get("fighting_styles", [])
	if not styles.is_empty():
		var sl := Label.new()
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.text = "STILI DI LOTTA: " + ", ".join(styles)
		info.add_child(sl)

	if not sel_mv.is_empty():
		var fd: FighterData = sel_mv.get("fighter_data") as FighterData
		var mv_lbl := Label.new()
		mv_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_label(mv_lbl)
		mv_lbl.add_theme_color_override("font_color", Color("#b8e5ff"))
		if fd != null:
			var lines: Array[String] = []
			var mod := fd.get_effective_modifier()
			var mod_txt := ("  •  " + mod.label) if not mod.label.is_empty() else ""
			lines.append("RISORSE: %d HP  •  SP 0-100 (25/35/30)  •  JP 0-100 (100 Jankie Link)%s" % [int(fd.max_hp), mod_txt])
			for mv in fd.moves:
				if mv == null:
					continue
				var cost_s := ""
				if mv.sp_cost > 0.0:
					cost_s = " [%d SP]" % int(mv.sp_cost)
				elif mv.jp_cost > 0.0:
					cost_s = " [%d JP]" % int(mv.jp_cost)
				lines.append("%02d. %s — %s%s  (%d/%d/%df)" % [
					mv.slot_index, mv.input_notation, mv.move_name, cost_s,
					mv.startup_frames, mv.active_frames, mv.recovery_frames
				])
			mv_lbl.text = InputPromptManager.format_tokens("\n".join(lines))
		else:
			var btns: Dictionary = sel_mv.get("buttons", {})
			var gr: Dictionary = sel_mv.get("grab", {})
			var sp_mv: Dictionary = sel_mv.get("super", {})
			mv_lbl.text = InputPromptManager.format_tokens("{ATK1}: %s | {ATK2}: %s | {ATK3}: %s | {ATK4}: %s\nPRESA {GRAB}: %s • JANKIE {SUPER}: %s" % [
				str(btns.get("1", {}).get("name", "-")),
				str(btns.get("2", {}).get("name", "-")),
				str(btns.get("3", {}).get("name", "-")),
				str(btns.get("4", {}).get("name", "-")),
				str(gr.get("name", "-")),
				str(sp_mv.get("name", "-")),
			])
		info.add_child(mv_lbl)
	_restore_tab_focus(restore_focus_name)


func _restore_tab_focus(restore_focus_name: String) -> void:
	if restore_focus_name.is_empty() or _modal_tab_content == null or not is_instance_valid(_modal_tab_content):
		return
	var target_ctrl: Control = UiFocusManager.find_control_by_name(_modal_tab_content, restore_focus_name)
	if target_ctrl != null:
		UiFocusManager.grab_focus_deferred(target_ctrl)


func _build_tournament_bracket_tab() -> void:
	var card := PanelContainer.new()
	card.name = "TournamentBracketCard"
	card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT))
	_tab_content_root().add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "02. ANTICO TORNEO SHADOWSLUG — TABELLONI 4 / 8 / 12 / 16"
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_subheading(hdr)
	hdr.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	vb.add_child(hdr)

	var size_row := HBoxContainer.new()
	size_row.add_theme_constant_override("separation", 8)
	vb.add_child(size_row)
	for sz in TournamentBracket.SUPPORTED_SIZES:
		var sb := Button.new()
		sb.name = "BracketSizeBtn_" + str(sz)
		sb.text = "%d PARTECIPANTI" % sz + (" ✓" if _selected_bracket_size == sz else "")
		sb.pressed.connect(func():
			_selected_bracket_size = sz
			AudioManager.play_sfx("ui_beep")
			_refresh_tournament_tab("bracket", "BracketSizeBtn_" + str(sz))
		)
		size_row.add_child(sb)

	var start_b := Button.new()
	start_b.name = "StartBracketButton"
	start_b.text = "🏆  AVVIA NUOVO TORNEO (%d)" % _selected_bracket_size
	start_b.custom_minimum_size = Vector2(0, 42)
	start_b.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.08, 0.28, 0.14, 0.96), 2))
	start_b.pressed.connect(func():
		GameState.active_tournament = TournamentBracket.create_bracket(_selected_bracket_size, _selected_roster_id, _selected_form_id, GameState.ai_difficulty)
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
			st_lbl.text = "TORNEO COMPLETATO (%d) — CAMPIONE: %s" % [int(br.get("size", 8)), str(br.get("champion", "")).to_upper()]
			st_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
		else:
			var nxt_m: Dictionary = TournamentBracket.get_next_player_match(br)
			st_lbl.text = "TORNEO IN CORSO (%d) — %s: %s vs %s" % [
				int(br.get("size", 8)),
				str(nxt_m.get("round_label", "")),
				str(nxt_m.get("player_id", "")).to_upper(),
				str(nxt_m.get("opponent_id", "")).to_upper(),
			]
		vb.add_child(st_lbl)

func _format_mult_delta(mult: float) -> String:
	var pct: int = int(roundf((mult - 1.0) * 100.0))
	if pct > 0:
		return "+%d%%" % pct
	return "%d%%" % pct

func _build_wardrobe_tab() -> void:
	var card := PanelContainer.new()
	card.name = "WardrobeCard"
	card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN))
	_tab_content_root().add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var total_acc: int = GameDatabase.WARDROBE_ACCESSORIES.size()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	vb.add_child(top)
	var hdr := Label.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.text = "03. ABBIGLIAMENTO & POTENZIAMENTI (%d/%d SEMPRE ATTIVI)" % [total_acc, total_acc]
	hdr.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	top.add_child(hdr)

	var active_badge := Label.new()
	active_badge.name = "WardrobeAlwaysActiveBadge"
	active_badge.text = "EFFETTI SEMPRE ATTIVI (CAP BILANCIATO)"
	active_badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(active_badge)
	active_badge.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	top.add_child(active_badge)

	var composed: StatModifier = GameState.get_composed_wardrobe_modifier()
	var summary_panel := PanelContainer.new()
	summary_panel.name = "WardrobeSummaryPanel"
	summary_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, Color(0.05, 0.14, 0.10, 0.90), 1))
	vb.add_child(summary_panel)

	var sum_vb := VBoxContainer.new()
	sum_vb.add_theme_constant_override("separation", 4)
	summary_panel.add_child(sum_vb)

	var sum_title := Label.new()
	sum_title.text = "BONUS COMBINATI ATTIVI (LIMITI DI BILANCIAMENTO APPLICATI)"
	UiThemeFactory.apply_caption(sum_title)
	sum_title.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	sum_vb.add_child(sum_title)

	var sum_lbl := Label.new()
	sum_lbl.name = "WardrobeSummaryTotals"
	sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(sum_lbl)
	sum_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	sum_lbl.text = "ATK %s  •  DEF %s  •  VEL %s  •  SP %s  •  JP %s  •  CD L1 %s  •  CD DASH %s  •  DRENO %s" % [
		_format_mult_delta(composed.atk_mult),
		_format_mult_delta(composed.def_mult),
		_format_mult_delta(composed.move_speed_mult),
		_format_mult_delta(composed.sp_gain_mult),
		_format_mult_delta(composed.jp_gain_mult),
		_format_mult_delta(composed.sub_cooldown_mult),
		_format_mult_delta(composed.dash_cooldown_mult),
		_format_mult_delta(composed.transform_drain_mult),
	]
	sum_vb.add_child(sum_lbl)

	var grid := GridContainer.new()
	grid.name = "WardrobeGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	for acc in GameDatabase.WARDROBE_ACCESSORIES:
		var aid: String = str(acc.get("id", ""))
		var item_panel := PanelContainer.new()
		item_panel.name = "WardrobeAccCard_" + aid
		item_panel.custom_minimum_size = Vector2(220, 56)
		item_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_panel.tooltip_text = str(acc.get("desc", ""))
		item_panel.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(UiThemeFactory.COL_ACCENT, Color(0.06, 0.20, 0.12, 0.88), 1))

		var item_vb := VBoxContainer.new()
		item_vb.add_theme_constant_override("separation", 2)
		item_panel.add_child(item_vb)

		var name_lbl := Label.new()
		name_lbl.text = "%s  ✓ ATTIVO" % str(acc.get("name", aid))
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_caption(name_lbl)
		name_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		item_vb.add_child(name_lbl)

		var stat_lbl := Label.new()
		stat_lbl.text = "[%s]" % str(acc.get("stat_label", ""))
		stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_caption(stat_lbl)
		stat_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
		item_vb.add_child(stat_lbl)

		grid.add_child(item_panel)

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
	_show_modal("TOP SECRET BUNKER FILE  —  DATABASE PERSONAGGI")
	var intro := Label.new()
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	intro.text = "ARCHIVIO INVESTIGATIVO FEDERALE // 7 FIGHTER UFFICIALI (%s)" % _get_build_version()
	_modal_body.add_child(intro)

	var grid := GridContainer.new()
	grid.name = "BunkerFilesGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_modal_body.add_child(grid)

	if not GameDatabase.TOURNAMENT_PLAYABLE_IDS.is_empty():
		GameState.mark_bunker_file_examined(GameDatabase.TOURNAMENT_PLAYABLE_IDS[0])

	for fid: String in GameDatabase.TOURNAMENT_PLAYABLE_IDS:
		var ch_info: Dictionary = GameDatabase.get_character(fid)
		var fd: FighterData = CombatDatabase.get_fighter_data(fid)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN))
		grid.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)
		hb.add_child(UiThemeFactory.make_portrait_badge(fid, UiThemeFactory.COL_CYAN, Vector2(64, 64)))

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		hb.add_child(vb)

		var title := Label.new()
		title.text = "%s  [%s]" % [str(ch_info.get("name", fid)).to_upper(), str(ch_info.get("archetype", "Fighter"))]
		title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		vb.add_child(title)

		var bio := Label.new()
		bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiThemeFactory.apply_label(bio)
		bio.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
		var moves_cnt: int = fd.moves.size() if fd != null else 15
		bio.text = "%s\nMosse registrate: %d · Stato dossier: CLASSIFICATO" % [str(ch_info.get("bio", "")), moves_cnt]
		vb.add_child(bio)

		var open_btn := Button.new()
		open_btn.text = "Apri Scheda Combattimento"
		open_btn.pressed.connect(func() -> void:
			GameState.mark_bunker_file_examined(fid)
			_selected_roster_id = fid
			AudioManager.play_sfx("ui_select")
			_open_tournament_modal("roster")
		)
		vb.add_child(open_btn)

func _open_research_modal() -> void:
	_clear_modal_body()
	_show_modal("SLAUGHTERHOUSE RESEARCH FILES  —  INFO & BRAND HUB")
	var ver_str: String = _get_build_version()
	var pill := UiThemeFactory.make_status_pill("ARCHIVE // %s" % ver_str.to_upper(), UiThemeFactory.COL_CYAN)
	_modal_body.add_child(pill)

	var sections: Array[Dictionary] = [
		{
			"title": "IDENTITÀ PROGETTO // THE SLAUGHTER~OUT!?",
			"body": "Ibrido investigativo 3D & picchiaduro 1v1 ambientato nel Bunker Slug (Godot 4.8 Forward+ PBR). Build %s con 7 fighter ufficiali x 15 mosse data-driven." % ver_str,
		},
		{
			"title": "CANALI UFFICIALI & COMMUNITY",
			"body": "Aggiornamenti di sviluppo e note di rilascio disponibili sui canali ufficiali della community Slaughterhouse.",
		},
		{
			"title": "NOTE DI RICERCA & ARCHIVIO",
			"body": "Catalogo lore, reperti fisici dell'Hub, collezione album e archivio Slug Bunker — %s." % ver_str,
		},
	]
	for sec: Dictionary in sections:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN))
		_modal_body.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)
		var h := Label.new()
		h.text = str(sec["title"])
		h.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
		vb.add_child(h)
		var b := Label.new()
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		b.text = str(sec["body"])
		vb.add_child(b)

