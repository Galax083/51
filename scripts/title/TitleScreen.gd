extends Node3D

## Schermata iniziale: Terminale Bunker Slug moderno su scena 3D Forward+ PBR (v0.6 unificata).
## Integra TitleKeyArt, RosterBackdrop, card/ritratti HD dei lottatori accanto al turntable 3D,
## Jukebox Audio Terminal, toggle Auto-Cam, Punti Combo / Combo Sbloccate in Id|me
## e movelist 4-tasti con prompt adattivi InputPromptManager.

const STORY_SCENE_PATH := "res://scenes/story/bunker_prologue.tscn"
const HUB_SCENE_PATH := "res://scenes/open_world/nuovo_mondo.tscn"
const TOURNAMENT_SCENE_PATH := "res://scenes/tournament/tournament_arena.tscn"

const FIGHTER_CARDS := {
	"nastysean": "res://assets/ui/portrait_nastysean.jpg",
	"sansqlv": "res://assets/ui/portrait_sansqlv.jpg",
	"aledez": "res://assets/ui/card_aledez.jpg",
	"manuelito": "res://assets/ui/card_manuelito.jpg",
	"sonny_sawjer": "res://assets/ui/card_sonny_sawjer.jpg",
}

var _env: Environment
var _camera: Camera3D
var _emblem_pivot: Node3D
var _green_light: SpotLight3D
var _time_acc: float = 0.0

var _ui_root: Control
var _modal_layer: Control
var _modal_backdrop: TextureRect
var _modal_title: Label
var _modal_body: VBoxContainer
var _modal_container: PanelContainer
var _id_badge_btn: Button
var _preview_rig: Node3D
var _preview_mount: Node3D
var _preview_idle_style: String = "boxer"
var _selected_roster_id: String = "nastysean"
var _selected_form_id: String = ""
var _selected_opponent_id: String = "vecchio_mihay"
var _selected_arena_id: String = "owl_cave_arena"
var _vignette_rect: ColorRect
var _card_tex_cache: Dictionary = {}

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

func _ready() -> void:
	RenderPipeline2026.configure_viewport(get_viewport())
	SteamManager.set_rich_presence("Nel Terminale Slug Bunker")
	AudioManager.play_music("slug_lofi")
	GameState.settings_changed.connect(_on_settings_changed)
	GameState.profile_changed.connect(_update_id_badge)

	_build_3d_backdrop()
	_build_ui()
	_update_id_badge()

func _process(delta: float) -> void:
	_time_acc += delta
	if _camera:
		_camera.position.x = sin(_time_acc * 0.28) * 0.65
		_camera.position.y = 2.0 + cos(_time_acc * 0.21) * 0.14
		_camera.look_at(Vector3(0.0, 1.5, -6.5), Vector3.UP)
	if _emblem_pivot:
		_emblem_pivot.rotation.y += delta * 0.45
		_emblem_pivot.position.y = 1.95 + sin(_time_acc * 1.6) * 0.12
	if _green_light:
		_green_light.light_energy = 5.4 + sin(_time_acc * 5.2) * 0.35 + (0.0 if fmod(_time_acc, 4.7) > 0.08 else -1.8)
	if _preview_rig and is_instance_valid(_preview_rig):
		_preview_rig.rotation.y += delta * 0.55
		CharacterModelBuilder.animate_rig(_preview_rig, "idle", _time_acc, _preview_idle_style, 0.5, delta)

func _on_settings_changed() -> void:
	CharacterModelBuilder.apply_environment_settings(_env)
	CharacterModelBuilder.apply_outline_setting(self, GameState.outline_enabled)
	if _preview_rig and is_instance_valid(_preview_rig):
		CharacterModelBuilder.apply_outline_setting(_preview_rig, GameState.outline_enabled)

func _build_3d_backdrop() -> void:
	_env = CharacterModelBuilder.create_modern_environment(
		Color("#050908"),
		Color("#102018"),
		0.45,
		Color("#0f2b1c"),
		0.032
	)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_camera = Camera3D.new()
	_camera.name = "TitleCamera"
	_camera.fov = 52.0
	_camera.position = Vector3(0.0, 2.0, 5.2)
	add_child(_camera)

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "BunkerFloor"
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(14.0, 0.3, 28.0)
	floor_mi.mesh = floor_mesh
	floor_mi.position = Vector3(0, -0.15, -5.0)
	floor_mi.material_override = CharacterModelBuilder.make_pbr_mat(Color("#121916"), 0.28, 0.14, false, Color.BLACK, 0.0, false, true)
	add_child(floor_mi)

	var wall_mat := CharacterModelBuilder.make_pbr_mat(Color("#18201c"), 0.68, 0.08, false, Color.BLACK, 0.0, false, true)
	var steel_mat := CharacterModelBuilder.make_pbr_mat(Color("#2a3430"), 0.36, 0.82, false)
	for side in [-1.0, 1.0]:
		var wall := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.4, 6.0, 28.0)
		wall.mesh = wm
		wall.position = Vector3(side * 5.2, 3.0, -5.0)
		wall.material_override = wall_mat
		add_child(wall)
		for z in [0.0, -4.5, -9.0, -13.5]:
			var pillar := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.65, 6.0, 0.65)
			pillar.mesh = pm
			pillar.position = Vector3(side * 4.75, 3.0, z)
			pillar.material_override = steel_mat
			add_child(pillar)

	var ceil_mi := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(14.0, 0.3, 28.0)
	ceil_mi.mesh = cm
	ceil_mi.position = Vector3(0, 6.0, -5.0)
	ceil_mi.material_override = wall_mat
	add_child(ceil_mi)

	var red_door_mat := CharacterModelBuilder.make_pbr_mat(Color("#36070d"), 0.35, 0.25, false, Color("#ff1e3a"), 1.8)
	var red_door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(2.4, 3.8, 0.2)
	red_door.mesh = dm
	red_door.position = Vector3(0, 1.9, -15.2)
	red_door.material_override = red_door_mat
	add_child(red_door)

	_emblem_pivot = Node3D.new()
	_emblem_pivot.name = "EmblemPivot"
	_emblem_pivot.position = Vector3(2.35, 1.95, -4.6)
	add_child(_emblem_pivot)

	var core_mat := CharacterModelBuilder.make_pbr_mat(Color("#0c1f14"), 0.22, 0.85, true, Color("#39ff6d"), 0.75)
	var ring_mat := CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.14, 0.4, false, Color("#39ff6d"), 3.2)
	var red_mat := CharacterModelBuilder.make_pbr_mat(Color("#ff2b4a"), 0.14, 0.2, false, Color("#ff2b4a"), 3.4)

	var mon := MeshInstance3D.new()
	var mon_m := BoxMesh.new()
	mon_m.size = Vector3(1.15, 1.55, 0.28)
	mon.mesh = mon_m
	mon.material_override = core_mat
	_emblem_pivot.add_child(mon)

	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 1.02
	rm.outer_radius = 1.12
	ring.mesh = rm
	ring.material_override = ring_mat
	_emblem_pivot.add_child(ring)

	for sx in [-0.26, 0.26]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.09
		em.height = 0.18
		eye.mesh = em
		eye.position = Vector3(sx, 0.22, 0.16)
		eye.material_override = red_mat
		_emblem_pivot.add_child(eye)

	_green_light = SpotLight3D.new()
	_green_light.position = Vector3(1.8, 5.2, -2.5)
	_green_light.rotation_degrees = Vector3(-68, 12, 0)
	_green_light.light_color = Color("#39ff6d")
	_green_light.light_energy = 5.4
	_green_light.spot_range = 18.0
	_green_light.spot_angle = 46.0
	_green_light.shadow_enabled = true
	add_child(_green_light)

	var red_back := OmniLight3D.new()
	red_back.position = Vector3(0.0, 2.2, -13.6)
	red_back.light_color = Color("#ff2442")
	red_back.light_energy = 4.6
	red_back.omni_range = 14.0
	red_back.shadow_enabled = false
	add_child(red_back)

	var rim_key := OmniLight3D.new()
	rim_key.position = Vector3(-2.5, 3.2, 2.0)
	rim_key.light_color = Color("#a8cfff")
	rim_key.light_energy = 1.8
	rim_key.omni_range = 14.0
	add_child(rim_key)

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "UiCanvas"
	add_child(canvas)

	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "VignetteOverlay"
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://shaders/vignette_grade.gdshader")
	_vignette_rect.material = vmat
	canvas.add_child(_vignette_rect)

	if ResourceLoader.exists("res://assets/ui/title_keyart.jpg"):
		var ka := TextureRect.new()
		ka.name = "TitleKeyArt"
		ka.texture = load("res://assets/ui/title_keyart.jpg")
		ka.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ka.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		ka.set_anchors_preset(Control.PRESET_FULL_RECT)
		ka.modulate = Color(1, 1, 1, 0.24)
		ka.mouse_filter = Control.MOUSE_FILTER_IGNORE
		canvas.add_child(ka)

	_ui_root = Control.new()
	_ui_root.name = "UiRoot"
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.theme = UiThemeFactory.create_terminal_theme()
	canvas.add_child(_ui_root)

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
	left_col.custom_minimum_size = Vector2(490, 0)
	left_col.add_theme_constant_override("separation", 12)
	layout.add_child(left_col)

	var badge := Label.new()
	badge.text = "POST-NUCLEAR WINTER // SLUG TERMINAL // v1.1"
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	left_col.add_child(badge)

	var title := Label.new()
	title.text = "The Slaughter~out!?"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color.WHITE)
	left_col.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Retrogame's  •  GODOT 4.8 FORWARD+ PBR"
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	left_col.add_child(subtitle)

	var sep := ColorRect.new()
	sep.color = Color(1.0, 1.0, 1.0, 0.16)
	sep.custom_minimum_size = Vector2(420, 1)
	left_col.add_child(sep)

	var top_right_hud := VBoxContainer.new()
	top_right_hud.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right_hud.offset_left = -310
	top_right_hud.offset_right = 0
	top_right_hud.offset_top = 0
	top_right_hud.offset_bottom = 96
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
	top_right_hud.add_child(tr_tag_row)
	tr_tag_row.add_child(UiThemeFactory.make_dossier_tag("CLASSIFIED // TOP SECRET"))

	var arcade_row := HBoxContainer.new()
	arcade_row.alignment = BoxContainer.ALIGNMENT_END
	top_right_hud.add_child(arcade_row)
	arcade_row.add_child(UiThemeFactory.make_status_pill("ARCADE MODE // ACTIVE", UiThemeFactory.COL_ACCENT))

	var menu_frame := PanelContainer.new()
	menu_frame.add_theme_stylebox_override("panel", UiThemeFactory.make_panel_style(Color(1.0, 1.0, 1.0, 0.22), UiThemeFactory.COL_BG, 1))
	left_col.add_child(menu_frame)
	UiThemeFactory.add_corner_brackets(menu_frame, UiThemeFactory.COL_ACCENT, 20.0, 1.2)

	var menu_box := VBoxContainer.new()
	menu_box.name = "MainMenuButtons"
	menu_box.add_theme_constant_override("separation", 7)
	menu_frame.add_child(menu_box)

	var items := [
		{"label": "•  ~Nuovo Mondo~  [HUB 3D]", "cb": Callable(self, "_start_nuovo_mondo"), "accent": true},
		{"label": "•  Story Mode  [FILE #00]", "cb": Callable(self, "_start_story_mode"), "accent": true},
		{"label": "•  Antico torneo Shadow Slug  [1v1]", "cb": Callable(self, "_open_tournament_modal"), "accent": true},
		{"label": "•  [Stanza Chiusa]", "cb": Callable(self, "_open_locked_room_modal"), "danger": true},
		{"label": "•  Minigame online", "cb": Callable(self, "_open_roadmap_modal").bind("Minigame online", "Modalità party multiplayer via GodotSteam P2P Lobby: Demolition Derby, Nuclear Motocross, Riot Survival.")},
		{"label": "•  Album, trofei, e altra roba da collezione", "cb": Callable(self, "_open_album_modal")},
		{"label": "•  Impostazioni", "cb": Callable(self, "_open_settings_modal")},
	]
	for item in items:
		var btn := Button.new()
		btn.text = item["label"]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(450, 44)
		if item.get("accent", false):
			btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(0.20, 0.85, 0.48, 0.42), Color(0.14, 0.42, 0.28, 0.34), 1))
			btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		elif item.get("danger", false):
			btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 0.23, 0.36, 0.45), Color(0.42, 0.08, 0.14, 0.38), 1))
			btn.add_theme_color_override("font_color", Color("#ffb0bc"))
		else:
			btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(Color(1.0, 1.0, 1.0, 0.16), Color(1.0, 1.0, 1.0, 0.08), 1))
			btn.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_select")
			item["cb"].call()
		)
		menu_box.add_child(btn)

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
		_open_id_me_modal()
	)
	layout.add_child(_id_badge_btn)
	UiThemeFactory.add_corner_brackets(_id_badge_btn, UiThemeFactory.COL_ACCENT, 14.0, 1.2)

	var steam_lbl := Label.new()
	steam_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	steam_lbl.offset_top = -28
	steam_lbl.offset_right = 460
	steam_lbl.text = "STEAM: %s  •  GRAFICA: FORWARD+ PBR" % ("CONNESSO" if SteamManager.is_online() else "MODALITÀ LOCALE (GodotSteam Ready)")
	steam_lbl.add_theme_font_size_override("font_size", 11)
	steam_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	layout.add_child(steam_lbl)

	_modal_layer = Control.new()
	_modal_layer.name = "ModalLayer"
	_modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_layer.visible = false
	_ui_root.add_child(_modal_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.62)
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
	_modal_title.add_theme_font_size_override("font_size", 22)
	_modal_title.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	m_header.add_child(_modal_title)

	var close_btn := Button.new()
	close_btn.text = "CHIUDI [ESC]"
	close_btn.pressed.connect(_close_modal)
	m_header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_vbox.add_child(scroll)

	_modal_body = VBoxContainer.new()
	_modal_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_modal_body)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _modal_layer.visible:
		_close_modal()

func _update_id_badge() -> void:
	if _id_badge_btn:
		_id_badge_btn.text = "• Id|me  //  %s\nRANK: %s  |  KARMA: %s" % [GameState.agent_tag, GameState.rank, GameState.karma_label]

func _clear_modal_body() -> void:
	_preview_rig = null
	_preview_mount = null
	for c in _modal_body.get_children():
		c.queue_free()

func _show_modal(title_text: String, show_roster_bg: bool = false) -> void:
	_modal_title.text = title_text
	if _modal_backdrop:
		_modal_backdrop.visible = show_roster_bg and _modal_backdrop.texture != null
	_modal_layer.visible = true

func _close_modal() -> void:
	AudioManager.play_sfx("ui_beep")
	_clear_modal_body()
	if _modal_backdrop:
		_modal_backdrop.visible = false
	_modal_layer.visible = false

func _start_story_mode() -> void:
	get_tree().change_scene_to_file(STORY_SCENE_PATH)

func _start_nuovo_mondo() -> void:
	get_tree().change_scene_to_file(HUB_SCENE_PATH)

func _start_tournament_match() -> void:
	var p_id := _selected_roster_id
	if not GameDatabase.TOURNAMENT_PLAYABLE_IDS.has(p_id):
		p_id = "nastysean"
	GameState.pending_match = {
		"player_id": p_id,
		"form_id": _selected_form_id,
		"opponent_id": _selected_opponent_id,
		"arena_id": _selected_arena_id,
	}
	get_tree().change_scene_to_file(TOURNAMENT_SCENE_PATH)

func _open_roadmap_modal(title_text: String, desc_text: String) -> void:
	_clear_modal_body()
	_show_modal(title_text)
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.text = desc_text + "\n\nQuesta modalità fa parte della roadmap successiva alla Milestone 2."
	_modal_body.add_child(lbl)

func _open_locked_room_modal() -> void:
	AudioManager.play_sfx("glitch")
	_clear_modal_body()
	_show_modal("[STANZA CHIUSA] — ACCESSO NEGATO")
	var warn := Label.new()
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.add_theme_color_override("font_color", UiThemeFactory.COL_DANGER)
	warn.text = "ERRORE 0x00RED: \"...I gufi non sono ciò che sembrano. Il nastro gira al contrario...\"\n\nPuoi già trovare la porta fisica nell'alcova Ovest del Settore 2 (Story Mode)."
	_modal_body.add_child(warn)

func _open_id_me_modal() -> void:
	_clear_modal_body()
	_show_modal("• Id|me  —  SCHEDA AGENTE FBI")

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_modal_body.add_child(row)

	var tag_lbl := Label.new()
	tag_lbl.text = "TAG AGENTE:"
	row.add_child(tag_lbl)

	var edit := LineEdit.new()
	edit.text = GameState.agent_tag
	edit.custom_minimum_size = Vector2(220, 36)
	row.add_child(edit)

	var save_btn := Button.new()
	save_btn.text = "SALVA"
	save_btn.pressed.connect(func():
		GameState.set_agent_tag(edit.text)
		AudioManager.play_sfx("ui_select")
	)
	row.add_child(save_btn)

	var stats := Label.new()
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.text = "RANK: %s\nKARMA: %s (%d)\nMAX COMBO: %d\nPUNTI COMBO: %d  |  COMBO SBLOCCATE: %d\nSCONTRI TORNEO VINTI: %d\nRADIO-FARI NUOVO MONDO: %d / 3\nDOSSIER FBI: %d / %d\nTROFEI SBLOCCATI: %d / %d\nPROLOGO COMPLETATO: %s" % [
		GameState.rank,
		GameState.karma_label,
		GameState.karma_value,
		GameState.max_combo,
		GameState.combo_points,
		GameState.unlocked_combos.size(),
		GameState.tournament_wins,
		GameState.beacons_activated.size(),
		GameState.dossiers_found.size(),
		GameDatabase.DOSSIERS.size(),
		GameState.trophies_unlocked.size(),
		GameDatabase.TROPHIES.size(),
		"SÌ" if GameState.prologue_completed else "NO",
	]
	_modal_body.add_child(stats)

func _open_settings_modal() -> void:
	_clear_modal_body()
	_show_modal("IMPOSTAZIONI — GRAFICA MODERNA & AUDIO")

	var toggles := [
		{"key": "auto_camera", "label": "Auto-Cam Fluida (Attiva di default)", "val": GameState.auto_camera},
		{"key": "bloom_enabled", "label": "HDR Glow / Bloom (Forward+)", "val": GameState.bloom_enabled},
		{"key": "ssao_enabled", "label": "SSAO (Occlusione Ambientale)", "val": GameState.ssao_enabled},
		{"key": "volumetric_fog_enabled", "label": "Nebbia Volumetrica", "val": GameState.volumetric_fog_enabled},
		{"key": "outline_enabled", "label": "Contorni 3D Stilizzati", "val": GameState.outline_enabled},
		{"key": "gore_enabled", "label": "Gore / Fatality Splatter", "val": GameState.gore_enabled},
	]
	for t in toggles:
		var chk := CheckButton.new()
		chk.text = t["label"]
		chk.button_pressed = t["val"]
		chk.toggled.connect(func(pressed: bool):
			GameState.set_setting(t["key"], pressed)
			AudioManager.play_sfx("ui_beep")
		)
		_modal_body.add_child(chk)

	var preset_chk := CheckButton.new()
	preset_chk.text = "Preset Comandi: Solo Tastiera (WASD + J/K/L/U/I)"
	preset_chk.button_pressed = GameState.input_preset == "keyboard_only"
	preset_chk.toggled.connect(func(pressed: bool):
		var preset_id := "keyboard_only" if pressed else "pc_primary"
		GameState.set_setting("input_preset", preset_id)
		AudioManager.play_sfx("ui_beep")
	)
	_modal_body.add_child(preset_chk)

	var sliders := [
		{"key": "master_volume", "label": "Volume Generale", "val": GameState.master_volume},
		{"key": "music_volume", "label": "Volume Musica / Jukebox", "val": GameState.music_volume},
		{"key": "sfx_volume", "label": "Volume Effetti SFX", "val": GameState.sfx_volume},
	]
	for s in sliders:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_modal_body.add_child(row)
		var l := Label.new()
		l.text = s["label"]
		l.custom_minimum_size = Vector2(240, 0)
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = s["val"]
		sl.custom_minimum_size = Vector2(280, 24)
		sl.value_changed.connect(func(v: float):
			GameState.set_setting(s["key"], v)
		)
		row.add_child(sl)

func _open_album_modal(active_tab: String = "dossiers") -> void:
	_clear_modal_body()
	_show_modal("ALBUM, TROFEI & ARCHIVIO SLAUGHTERHOUSE")

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_modal_body.add_child(tabs)

	for t in [
		{"id": "dossiers", "label": "Dossier FBI"},
		{"id": "trophies", "label": "Trofei / Steam"},
		{"id": "jukebox", "label": "Jukebox Records"},
		{"id": "arenas", "label": "Codex Arene"},
	]:
		var b := Button.new()
		b.text = t["label"]
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_beep")
			_open_album_modal(t["id"])
		)
		tabs.add_child(b)

	match active_tab:
		"dossiers":
			for d in GameDatabase.DOSSIERS:
				var unlocked := GameState.dossiers_found.has(d["id"])
				var card := PanelContainer.new()
				_modal_body.add_child(card)
				var vb := VBoxContainer.new()
				card.add_child(vb)
				var h := Label.new()
				h.text = "%s — %s  [%s]" % [d["code"], d["title"], "RECUPERATO" if unlocked else "NON TROVATO"]
				h.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT if unlocked else UiThemeFactory.COL_MUTED)
				vb.add_child(h)
				var body_lbl := Label.new()
				body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body_lbl.text = "\n".join(d["body"]) if unlocked else ("Settore: %s — Recuperalo nello Story Mode per decrittare il testo." % d["sector"])
				vb.add_child(body_lbl)
		"trophies":
			for tr in GameDatabase.TROPHIES:
				var got := GameState.trophies_unlocked.has(tr["id"])
				var card := PanelContainer.new()
				_modal_body.add_child(card)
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
				_modal_body.add_child(jt)
			for track in AudioManager.get_track_list():
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				_modal_body.add_child(row)
				var l := Label.new()
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.text = "%s  (%s)" % [track["title"], track["bpm"]]
				row.add_child(l)
				var play_b := Button.new()
				play_b.text = "RIPRODUCI"
				play_b.pressed.connect(func():
					AudioManager.play_music(track["id"])
				)
				row.add_child(play_b)
			var stop_b := Button.new()
			stop_b.text = "FERMA AUDIO"
			stop_b.pressed.connect(func(): AudioManager.stop_music())
			_modal_body.add_child(stop_b)
		"arenas":
			for a in GameDatabase.ARENAS:
				var card := PanelContainer.new()
				_modal_body.add_child(card)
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

func _open_tournament_modal(active_tab: String = "roster") -> void:
	_clear_modal_body()
	_show_modal("ANTICO TORNEO SHADOW SLUG — PREVIEW 3D", true)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	_modal_body.add_child(tabs)
	for t in [
		{"id": "roster", "label": "Roster Slaughter-boy (+ Sonny)"},
		{"id": "guests", "label": "Sfidanti Ospiti"},
		{"id": "arenas", "label": "Arene Ufficiali"},
	]:
		var b := Button.new()
		b.text = t["label"]
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_beep")
			_open_tournament_modal(t["id"])
		)
		tabs.add_child(b)

	if active_tab == "guests":
		for g in GameDatabase.TOURNAMENT_GUESTS:
			var card := PanelContainer.new()
			_modal_body.add_child(card)
			var l := Label.new()
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.text = "%s  [%s]\n%s" % [g["name"], g["role"], g["description"]]
			card.add_child(l)
		return
	if active_tab == "arenas":
		for a in GameDatabase.ARENAS:
			var card := PanelContainer.new()
			_modal_body.add_child(card)
			var l := Label.new()
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.text = "%s — %s\n%s" % [a["name"], a["subtitle"], a["lore"]]
			card.add_child(l)
		return

	var slot_row := HFlowContainer.new()
	slot_row.add_theme_constant_override("h_separation", 8)
	slot_row.add_theme_constant_override("v_separation", 6)
	_modal_body.add_child(slot_row)

	for cid in GameDatabase.ROSTER_ORDER:
		var ch := GameDatabase.get_character(cid)
		var btn := Button.new()
		btn.text = ch["name"] + (" [ALT]" if ch["status"] == "ALT_FORM" else (" [TBD]" if ch["status"] == "COMING_SOON" else ""))
		btn.pressed.connect(func():
			_selected_roster_id = cid
			_selected_form_id = ""
			AudioManager.play_sfx("ui_select")
			_open_tournament_modal("roster")
		)
		slot_row.add_child(btn)

	var sel := GameDatabase.get_character(_selected_roster_id)
	if sel["status"] != "COMING_SOON":
		var match_box := HBoxContainer.new()
		match_box.name = "TournamentLaunchBar"
		match_box.add_theme_constant_override("separation", 10)
		_modal_body.add_child(match_box)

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
		)
		match_box.add_child(ar_opt)

		var fight_btn := Button.new()
		fight_btn.name = "StartTournamentButton"
		fight_btn.text = "⚔  AVVIA SCONTRO 1v1"
		fight_btn.add_theme_stylebox_override("normal", UiThemeFactory.make_button_style(UiThemeFactory.COL_ACCENT, Color(0.08, 0.28, 0.14, 0.96), 2))
		fight_btn.pressed.connect(func():
			AudioManager.play_sfx("ui_select")
			_start_tournament_match()
		)
		match_box.add_child(fight_btn)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 18)
	_modal_body.add_child(split)

	var vp_frame := PanelContainer.new()
	vp_frame.custom_minimum_size = Vector2(280, 260)
	split.add_child(vp_frame)

	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(252, 236)
	vp_frame.add_child(svc)

	var svp := SubViewport.new()
	svp.own_world_3d = true
	svp.size = Vector2i(252, 236)
	svp.msaa_3d = Viewport.MSAA_DISABLED
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(svp)

	var wenv := WorldEnvironment.new()
	var prev_env := CharacterModelBuilder.create_modern_environment(Color("#090f16"), Color("#1b2634"), 0.72, Color("#12202d"), 0.0)
	prev_env.ssao_enabled = false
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

	var sel_mv: Dictionary = {}
	_preview_idle_style = "boxer"
	_preview_mount = Node3D.new()
	svp.add_child(_preview_mount)
	if sel["status"] != "COMING_SOON":
		sel_mv = CombatDatabase.get_moveset(_selected_roster_id, _selected_form_id)
		_preview_idle_style = str(sel_mv.get("idle_style", "boxer"))
		_preview_rig = CharacterModelBuilder.build_character(_selected_roster_id, _selected_form_id)
		_preview_rig.rotation.y = PI
		_preview_mount.add_child(_preview_rig)
		CharacterModelBuilder.animate_rig(_preview_rig, "idle", _time_acc, _preview_idle_style, 0.5, 0.0)

	# Card / Ritratto HD del personaggio (v5.1.4)
	var card_key := _selected_form_id if not _selected_form_id.is_empty() and FIGHTER_CARDS.has(_selected_form_id) else _selected_roster_id
	if FIGHTER_CARDS.has(card_key) and ResourceLoader.exists(str(FIGHTER_CARDS[card_key])):
		var cframe := PanelContainer.new()
		cframe.custom_minimum_size = Vector2(180, 260)
		split.add_child(cframe)
		UiThemeFactory.add_corner_brackets(cframe, sel.get("accent_color", UiThemeFactory.COL_ACCENT), 10.0, 2.0)
		var crect := TextureRect.new()
		crect.name = "FighterCardPortrait"
		crect.texture = _get_card_texture(card_key)
		crect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		crect.custom_minimum_size = Vector2(164, 244)
		cframe.add_child(crect)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	split.add_child(info)

	var head := Label.new()
	head.text = "%s  —  %s" % [sel["name"], sel["role"]]
	head.add_theme_font_size_override("font_size", 20)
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
	bio.text = sel["bio"]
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
			slbl.add_theme_font_size_override("font_size", 12)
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
		base_b.text = "FORMA BASE" + (" ✓" if _selected_form_id.is_empty() else "")
		base_b.pressed.connect(func():
			_selected_form_id = ""
			AudioManager.play_sfx("ui_beep")
			_open_tournament_modal("roster")
		)
		f_row.add_child(base_b)
		for f in forms:
			var fid := str(f["id"])
			var fb := Button.new()
			fb.text = str(f["tag"]) + (" ✓" if _selected_form_id == fid else "")
			fb.pressed.connect(func():
				_selected_form_id = fid
				AudioManager.play_sfx("occult")
				_open_tournament_modal("roster")
			)
			f_row.add_child(fb)

	var styles: Array = sel.get("fighting_styles", [])
	if not styles.is_empty():
		var sl := Label.new()
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.text = "STILI DI LOTTA: " + ", ".join(styles)
		info.add_child(sl)

	if not sel_mv.is_empty():
		var btns: Dictionary = sel_mv.get("buttons", {})
		var combos: Dictionary = sel_mv.get("combos", {})
		var gr: Dictionary = sel_mv.get("grab", {})
		var sp: Dictionary = sel_mv.get("super", {})
		var mv_lbl := Label.new()
		mv_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		mv_lbl.add_theme_color_override("font_color", Color("#b8e5ff"))
		var combo_strs: Array[String] = []
		for ck in combos.keys():
			combo_strs.append("%s (%s)" % [str(ck), str(combos[ck].get("name", ""))])
		mv_lbl.text = InputPromptManager.format_tokens("{ATK1}: %s  |  {ATK2}: %s\n{ATK3}: %s  |  {ATK4}: %s\nCOMBO: %s\nPRESA {GRAB}: %s  •  SUPER {SUPER}: %s" % [
			str(btns.get("1", {}).get("name", "-")),
			str(btns.get("2", {}).get("name", "-")),
			str(btns.get("3", {}).get("name", "-")),
			str(btns.get("4", {}).get("name", "-")),
			"  •  ".join(combo_strs),
			str(gr.get("name", "-")),
			str(sp.get("name", "-")),
		])
		info.add_child(mv_lbl)
