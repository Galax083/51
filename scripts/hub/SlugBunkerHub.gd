class_name SlugBunkerHub
extends Node3D

## Hub 3D Esplorabile "Slug Bunker Void Hub" (`Alpha 0.2`).
## Sostituisce la UI statica 2D come scena principale.
## Raggio compatto (21 m), Twin Peaks / Red Room x Bunker Industriale,
## sagoma Slaughter House, neve post-nucleare scalabile, 9 varchi/terminali attivi,
## HUD Dark Glass contestuale e Quick Menu di teletrasporto.

const HUB_RADIUS: float = 21.0
const BARRIER_RADIUS: float = 20.1
const BARRIER_SEGMENTS: int = 24
const TITLE_OVERLAY_PATH: String = "res://scenes/title/title_screen.tscn"
const TitleScreenScript := preload("res://scripts/title/TitleScreen.gd")
const TOURNAMENT_MATCH_SCENE_PATH: String = "res://scenes/tournament/tournament_arena.tscn"
const BUNKER_FILE_SCENE_PATH: String = "res://scenes/dossier/TopSecretBunkerFile.tscn"
const NUOVO_MONDO_SCENE_PATH: String = "res://scenes/open_world/nuovo_mondo.tscn"
const STORY_SCENE_PATH: String = "res://scenes/story/bunker_prologue.tscn"

const SECTOR_DEFS: Array[Dictionary] = [
	{
		"id": "tournament_arch",
		"title": "HUB_SEC_TOURNAMENT_TITLE",
		"subtitle": "HUB_SEC_TOURNAMENT_SUB",
		"sector": "HUB_SECTOR_CENTER_FOCUS",
		"pos": Vector3(0.0, 0.0, -15.2),
		"yaw": 0.0,
		"sealed": false,
		"overlay": "combat_hub",
		"color": "#34d97b",
		"kind": "arch",
	},
	{
		"id": "bunker_files",
		"title": "HUB_SEC_BUNKER_FILES_TITLE",
		"subtitle": "HUB_SEC_BUNKER_FILES_SUB",
		"sector": "HUB_SECTOR_LEFT_WING",
		"pos": Vector3(-9.3, 0.0, -12.8),
		"yaw": 0.63,
		"sealed": false,
		"overlay": "bunker_files",
		"color": "#38b6ff",
		"kind": "bay",
	},
	{
		"id": "id_me_terminal",
		"title": "HUB_SEC_IDME_TITLE",
		"subtitle": "HUB_SEC_IDME_SUB",
		"sector": "HUB_SECTOR_LEFT_WING",
		"pos": Vector3(-15.0, 0.0, -4.9),
		"yaw": 1.26,
		"sealed": false,
		"overlay": "id_me",
		"color": "#34d97b",
		"kind": "terminal",
	},
	{
		"id": "album_trophies",
		"title": "HUB_SEC_ALBUM_TITLE",
		"subtitle": "HUB_SEC_ALBUM_SUB",
		"sector": "HUB_SECTOR_LEFT_WING",
		"pos": Vector3(-15.0, 0.0, 4.9),
		"yaw": 1.88,
		"sealed": false,
		"overlay": "album",
		"color": "#ffbe3b",
		"kind": "bay",
	},
	{
		"id": "nuovo_mondo",
		"title": "HUB_SEC_NUOVO_MONDO_TITLE",
		"subtitle": "HUB_SEC_NUOVO_MONDO_SUB",
		"sector": "HUB_SECTOR_EXPLORATION",
		"pos": Vector3(-9.3, 0.0, 12.8),
		"yaw": 2.51,
		"sealed": false,
		"overlay": "",
		"target_scene": NUOVO_MONDO_SCENE_PATH,
		"color": "#38b6ff",
		"kind": "bay",
	},
	{
		"id": "research_files",
		"title": "HUB_SEC_RESEARCH_TITLE",
		"subtitle": "HUB_SEC_RESEARCH_SUB",
		"sector": "HUB_SECTOR_RIGHT_WING",
		"pos": Vector3(11.2, 0.0, -11.2),
		"yaw": -0.79,
		"sealed": false,
		"overlay": "research",
		"color": "#38b6ff",
		"kind": "terminal",
	},
	{
		"id": "settings_console",
		"title": "HUB_SEC_SETTINGS_TITLE",
		"subtitle": "HUB_SEC_SETTINGS_SUB",
		"sector": "HUB_SECTOR_RIGHT_WING",
		"pos": Vector3(15.8, 0.0, 0.0),
		"yaw": -1.57,
		"sealed": false,
		"overlay": "settings",
		"color": "#34d97b",
		"kind": "terminal",
	},
	{
		"id": "story_mode",
		"title": "HUB_SEC_STORY_TITLE",
		"subtitle": "HUB_SEC_STORY_SUB",
		"sector": "HUB_SECTOR_STORY",
		"pos": Vector3(11.2, 0.0, 11.2),
		"yaw": -2.36,
		"sealed": false,
		"overlay": "",
		"target_scene": STORY_SCENE_PATH,
		"color": "#c084fc",
		"kind": "bay",
	},
	{
		"id": "exit_terminal",
		"title": "HUB_SEC_EXIT_TITLE",
		"subtitle": "HUB_SEC_EXIT_SUB",
		"sector": "HUB_SECTOR_EXIT_THRESHOLD",
		"pos": Vector3(0.0, 0.0, 16.4),
		"yaw": PI,
		"sealed": false,
		"overlay": "exit",
		"color": "#ff8844",
		"kind": "exit_door",
	},
]

var _env_node: WorldEnvironment = null
var _env: Environment = null
var _player: HubPlayerController = null
var _snow_particles: GPUParticles3D = null
var _slaughter_house: Node3D = null
var _interactables: Array[HubInteractable] = []
var _monitor_interactables: Array[HubInteractable] = []
var _monitor_by_interactable_id: Dictionary = {}
var _sector_signs: Array[Dictionary] = []
var _monitor_signs: Array[Dictionary] = []
var _active_interactable: HubInteractable = null

# UI Dark Glass
var _hud_layer: CanvasLayer = null
var _hud_root: Control = null
var _ui_theme: Theme = null
var _interact_banner: PanelContainer = null
var _interact_sector_lbl: Label = null
var _interact_title_lbl: Label = null
var _interact_prompt_lbl: Label = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_timer: float = 0.0
var _tutorial_banner: PanelContainer = null
var _tutorial_banner_title_lbl: Label = null
var _tutorial_banner_desc_lbl: Label = null
var _tutorial_banner_start_btn: Button = null
var _tutorial_banner_dismiss_btn: Button = null
var _tutorial_banner_dismissed: bool = false
var _quick_tutorial_btn: Button = null
var _quick_menu: Control = null
var _quick_menu_open: bool = false
var _quick_title_lbl: Label = null
var _quick_left_hdr: Label = null
var _quick_right_hdr: Label = null
var _quick_footer_prompt_lbl: Label = null
var _quick_menu_buttons: Array[Dictionary] = []
var _quick_teleport_buttons: Array[Dictionary] = []
var _quick_first_btn: Button = null
var _quick_close_btn: Button = null
var _quick_status_badge_lbl: Label = null
var _quick_teleport_toggle_btn: Button = null
var _quick_teleport_grid: GridContainer = null
var _quick_teleport_expanded: bool = false
var _quick_teleport_count: int = 0
var _quick_menu_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _sealed_popup: Control = null
var _sealed_popup_open: bool = false
var _sealed_popup_title: Label = null
var _sealed_popup_msg: Label = null
var _sealed_popup_close_btn: Button = null
var _sealed_popup_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _exit_modal: Control = null
var _exit_modal_open: bool = false
var _exit_title_lbl: Label = null
var _exit_desc_lbl: Label = null
var _exit_cancel_btn: Button = null
var _exit_confirm_btn: Button = null
var _exit_modal_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _save_recovery_modal: Control = null
var _save_recovery_open: bool = false
var _save_recovery_badge_lbl: Label = null
var _save_recovery_heading_lbl: Label = null
var _save_recovery_helper_lbl: Label = null
var _save_recovery_body_lbl: Label = null
var _save_recovery_file_lbl: Label = null
var _save_recovery_checksum_lbl: Label = null
var _save_recovery_feedback_lbl: Label = null
var _save_recovery_import_btn: Button = null
var _save_recovery_new_btn: Button = null
var _save_recovery_import_dialog: FileDialog = null
var _save_recovery_focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
var _hint_bar_lbl: Label = null

# Overlay riutilizzabile (TitleScreen.gd) per Alpha 0.2 -> 0.3
var _overlay_layer: CanvasLayer = null
var _overlay_host: TitleScreenScript = null
var _overlay_open: bool = false

# Overlay ID|Me (Alpha 0.4)
var _id_me_layer: CanvasLayer = null
var _id_me_terminal: IdMeTerminalOverlay = null
var _id_me_open: bool = false
var _id_me_onboarding_active: bool = false

# Overlay Top Secret Bunker File
var _bunker_file_layer: CanvasLayer = null
var _bunker_file_view: TopSecretBunkerFile = null
var _bunker_file_open: bool = false

# Shared material cache (res://assets/library/)
var _mat_concrete: StandardMaterial3D = null
var _mat_marble: StandardMaterial3D = null
var _mat_stone: StandardMaterial3D = null
var _mat_stone_int: StandardMaterial3D = null
var _mat_iron: StandardMaterial3D = null
var _mat_velvet: StandardMaterial3D = null
var _mat_accent_light: StandardMaterial3D = null
var _mat_floor_dark: StandardMaterial3D = null
var _mat_floor_light: StandardMaterial3D = null


func _ready() -> void:
	_ui_theme = UiThemeFactory.get_shared_theme()
	_init_shared_materials()
	_setup_environment_and_lights()
	_build_hub_platform()
	_build_perimeter_barriers_and_balustrades()
	_build_red_room_curtains()
	_build_exterior_world()
	_build_snow_particles()
	_build_sector_portals()
	_build_diegetic_cctv_monitor()
	ArenaMaterialKitLoader.apply_material_kit_if_present(self, "slug_bunker_hub")
	_setup_player()
	_build_hud()
	_build_quick_menu()
	_build_sealed_popup()
	_build_exit_modal()
	_build_save_recovery_modal()

	RenderPipeline2026.configure_viewport(get_viewport())
	var max_sh: int = RenderPipeline2026.get_preset_max_shadow_lights(GameState.graphics_preset)
	RenderPipeline2026.enforce_shadow_light_budget(self, max_sh)
	_apply_graphics_preset_to_hub()

	if has_node("/root/GameState"):
		if not GameState.settings_changed.is_connected(_on_settings_changed):
			GameState.settings_changed.connect(_on_settings_changed)
		if not GameState.hub_fighter_changed.is_connected(_on_hub_fighter_changed):
			GameState.hub_fighter_changed.connect(_on_hub_fighter_changed)
		if not GameState.profile_switched.is_connected(_on_profile_switched):
			GameState.profile_switched.connect(_on_profile_switched)
		if (
			GameState.has_signal("save_recovery_resolved")
			and not GameState.save_recovery_resolved.is_connected(_on_save_recovery_resolved)
		):
			GameState.save_recovery_resolved.connect(_on_save_recovery_resolved)
		if GameState.has_signal("locale_changed"):
			var cb_loc := Callable(self, "_on_locale_changed")
			if not GameState.is_connected("locale_changed", cb_loc):
				GameState.connect("locale_changed", cb_loc)
	if has_node("/root/InputPromptManager"):
		InputPromptManager.input_device_changed.connect(_on_input_device_changed)
	if has_node("/root/EventBus"):
		var eb: Node = get_node("/root/EventBus")
		var cb_disc := Callable(self, "_on_gamepad_disconnected")
		if eb.has_signal("gamepad_disconnected") and not eb.is_connected("gamepad_disconnected", cb_disc):
			eb.connect("gamepad_disconnected", cb_disc)
		var cb_rec := Callable(self, "_on_gamepad_reconnected")
		if eb.has_signal("gamepad_reconnected") and not eb.is_connected("gamepad_reconnected", cb_rec):
			eb.connect("gamepad_reconnected", cb_rec)
	if has_node("/root/AudioManager"):
		AudioManager.play_music("slug_lofi")
	if has_node("/root/SteamManager"):
		SteamManager.set_rich_presence("Slug Bunker Void Hub (%s)" % _get_build_version())

	set_process(false)
	ensure_camera_active()

	if has_node("/root/GameState"):
		var recovery_notice: Dictionary = GameState.consume_save_recovery_notice()
		var recovery_status: String = str(recovery_notice.get("status", ""))
		if recovery_status == "failed" or GameState.save_recovery_pending:
			if has_node("/root/RuntimeRecoveryOverlay"):
				var rro: Node = get_node("/root/RuntimeRecoveryOverlay")
				if rro.has_method("is_recovery_visible") and bool(rro.call("is_recovery_visible")):
					rro.call("dismiss", "hub_modal")
			_open_save_recovery_modal(recovery_notice)
		elif recovery_status == "recovered_bak":
			GameState.consume_auto_login_banner()
			var bak_msg: String = str(recovery_notice.get("message", tr("HUB_TOAST_BAK_RECOVERED")))
			show_toast(bak_msg, 5.0)
		elif not GameState.profile_registered and not GameState.is_guest_session:
			GameState.start_guest_session()
			_refresh_quick_menu_status_badge()
			if _player != null:
				_player.load_active_fighter_mesh(GameState.hub_fighter_id)
				_sync_player_modal_lock()
			show_toast(tr("HUB_TOAST_GUEST_AUTO"), 4.2)
		else:
			var welcome_msg: String = GameState.consume_auto_login_banner()
			if not welcome_msg.is_empty():
				show_toast(welcome_msg, 3.6)

	if (
		not _id_me_open
		and not _save_recovery_open
		and not (has_node("/root/GameState") and GameState.save_recovery_pending)
	):
		if has_node("/root/HubSceneRouter"):
			var pending_ov: String = str(get_node("/root/HubSceneRouter").call("consume_pending_hub_overlay"))
			if not pending_ov.is_empty():
				_open_pending_hub_overlay(pending_ov)
		_refresh_tutorial_onboarding_ui()


func _exit_tree() -> void:
	_quick_menu_focus_scope.close(false)
	_sealed_popup_focus_scope.close(false)
	_exit_modal_focus_scope.close(false)
	_save_recovery_focus_scope.close(false)
	if has_node("/root/GameState"):
		if GameState.settings_changed.is_connected(_on_settings_changed):
			GameState.settings_changed.disconnect(_on_settings_changed)
		if GameState.hub_fighter_changed.is_connected(_on_hub_fighter_changed):
			GameState.hub_fighter_changed.disconnect(_on_hub_fighter_changed)
		if GameState.profile_switched.is_connected(_on_profile_switched):
			GameState.profile_switched.disconnect(_on_profile_switched)
		if (
			GameState.has_signal("save_recovery_resolved")
			and GameState.save_recovery_resolved.is_connected(_on_save_recovery_resolved)
		):
			GameState.save_recovery_resolved.disconnect(_on_save_recovery_resolved)
		if GameState.has_signal("locale_changed"):
			var cb_loc := Callable(self, "_on_locale_changed")
			if GameState.is_connected("locale_changed", cb_loc):
				GameState.disconnect("locale_changed", cb_loc)
	if (
		has_node("/root/InputPromptManager")
		and InputPromptManager.input_device_changed.is_connected(_on_input_device_changed)
	):
		InputPromptManager.input_device_changed.disconnect(_on_input_device_changed)
	if has_node("/root/EventBus"):
		var eb: Node = get_node("/root/EventBus")
		var cb_disc := Callable(self, "_on_gamepad_disconnected")
		if eb.has_signal("gamepad_disconnected") and eb.is_connected("gamepad_disconnected", cb_disc):
			eb.disconnect("gamepad_disconnected", cb_disc)
		var cb_rec := Callable(self, "_on_gamepad_reconnected")
		if eb.has_signal("gamepad_reconnected") and eb.is_connected("gamepad_reconnected", cb_rec):
			eb.disconnect("gamepad_reconnected", cb_rec)
	if _overlay_host != null and is_instance_valid(_overlay_host):
		_overlay_host.queue_free()
		_overlay_host = null
	if _id_me_terminal != null and is_instance_valid(_id_me_terminal):
		if _id_me_terminal.onboarding_completed.is_connected(_on_id_me_onboarding_completed):
			_id_me_terminal.onboarding_completed.disconnect(_on_id_me_onboarding_completed)
		if _id_me_terminal.guest_quick_play_selected.is_connected(_on_id_me_guest_selected):
			_id_me_terminal.guest_quick_play_selected.disconnect(_on_id_me_guest_selected)
		if _id_me_terminal.overlay_closed.is_connected(_on_id_me_closed):
			_id_me_terminal.overlay_closed.disconnect(_on_id_me_closed)
	_id_me_terminal = null
	_id_me_layer = null
	if _bunker_file_view != null and is_instance_valid(_bunker_file_view):
		if _bunker_file_view.overlay_closed.is_connected(_on_bunker_file_closed):
			_bunker_file_view.overlay_closed.disconnect(_on_bunker_file_closed)
		_bunker_file_view.queue_free()
	_bunker_file_view = null
	_bunker_file_layer = null


func _init_shared_materials() -> void:
	_mat_concrete = MaterialLibrary.get_material("concrete")
	_mat_marble = MaterialLibrary.get_material("marble")
	_mat_stone = MaterialLibrary.get_material("stone")
	_mat_stone_int = MaterialLibrary.get_material("stone_interior")
	_mat_iron = MaterialLibrary.get_material("rusted_iron")

	var fabric_base: StandardMaterial3D = MaterialLibrary.get_material("char_fabric")
	if fabric_base != null:
		_mat_velvet = fabric_base.duplicate() as StandardMaterial3D
		_mat_velvet.uv1_triplanar = true
		_mat_velvet.uv1_world_triplanar = true
		_mat_velvet.uv1_scale = Vector3(0.8, 0.8, 0.8)
	else:
		_mat_velvet = StandardMaterial3D.new()
	_mat_velvet.albedo_color = Color("#66101c")
	_mat_velvet.roughness = 0.88
	_mat_velvet.metallic = 0.04

	var tile_base: StandardMaterial3D = _mat_marble if _mat_marble != null else _mat_stone
	if tile_base != null:
		_mat_floor_dark = tile_base.duplicate() as StandardMaterial3D
		_mat_floor_dark.uv1_triplanar = true
		_mat_floor_dark.uv1_world_triplanar = true
		_mat_floor_dark.uv1_scale = Vector3(0.45, 0.45, 0.45)
		_mat_floor_dark.normal_scale = 0.55

		_mat_floor_light = tile_base.duplicate() as StandardMaterial3D
		_mat_floor_light.uv1_triplanar = true
		_mat_floor_light.uv1_world_triplanar = true
		_mat_floor_light.uv1_scale = Vector3(0.45, 0.45, 0.45)
		_mat_floor_light.normal_scale = 0.45
	else:
		_mat_floor_dark = StandardMaterial3D.new()
		_mat_floor_light = StandardMaterial3D.new()

	_mat_floor_dark.albedo_color = Color("#1c2430")
	_mat_floor_dark.roughness = 0.38
	_mat_floor_dark.metallic = 0.14

	_mat_floor_light.albedo_color = Color("#d8dfe6")
	_mat_floor_light.roughness = 0.32
	_mat_floor_light.metallic = 0.06

	_mat_accent_light = StandardMaterial3D.new()
	_mat_accent_light.albedo_color = Color("#34d97b")
	_mat_accent_light.emission_enabled = true
	_mat_accent_light.emission = Color("#34d97b")
	_mat_accent_light.emission_energy_multiplier = 2.0


func _setup_environment_and_lights() -> void:
	_env = (
		RenderPipeline2026
		. create_environment(
			{
				"use_sky": true,
				"sky_top": Color("#040914"),
				"sky_horizon": Color("#182c32"),
				"ambient_energy": 0.52,
				"fog_color": Color("#16282a"),
				"fog_density": 0.011,
				"gi_mode": "sdfgi",
				"tonemap": "agx",
			}
		)
	)
	_env_node = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if _env_node == null:
		_env_node = WorldEnvironment.new()
		_env_node.name = "WorldEnvironment"
		add_child(_env_node)
	_env_node.environment = _env

	var key_light: DirectionalLight3D = get_node_or_null("KeyDirectionalLight") as DirectionalLight3D
	if key_light == null:
		key_light = DirectionalLight3D.new()
		key_light.name = "KeyDirectionalLight"
		add_child(key_light)
	key_light.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	key_light.light_color = Color("#b8e0dc")
	key_light.light_energy = 1.15
	key_light.shadow_enabled = true

	var lights_root := Node3D.new()
	lights_root.name = "HubAccentLights"
	add_child(lights_root)

	# Warm Twin-Peaks accent near central arch
	var warm_center := OmniLight3D.new()
	warm_center.name = "WarmCenterAccent"
	warm_center.position = Vector3(0.0, 4.8, -6.5)
	warm_center.light_color = Color("#ffbe78")
	warm_center.light_energy = 2.2
	warm_center.omni_range = 18.0
	warm_center.shadow_enabled = false
	lights_root.add_child(warm_center)

	# Cold post-nuclear perimeter glow
	var rim_positions: Array[Vector3] = [
		Vector3(-15.0, 3.6, -10.0),
		Vector3(15.0, 3.6, -10.0),
		Vector3(0.0, 3.8, 14.5),
	]
	for i in range(rim_positions.size()):
		var rl := OmniLight3D.new()
		rl.name = "ColdRimLight_%d" % i
		rl.position = rim_positions[i]
		rl.light_color = Color("#34d97b") if i < 2 else Color("#ff3b5c")
		rl.light_energy = 1.65
		rl.omni_range = 16.0
		rl.shadow_enabled = false
		lights_root.add_child(rl)


func _build_hub_platform() -> void:
	var geo := Node3D.new()
	geo.name = "HubGeometry"
	add_child(geo)

	# Main circular void platform (radius 21 m)
	var floor_body := StaticBody3D.new()
	floor_body.name = "HubFloor"
	floor_body.collision_layer = CollisionLayers.WORLD
	floor_body.collision_mask = 0
	geo.add_child(floor_body)

	var floor_col := CollisionShape3D.new()
	var floor_cyl := CylinderShape3D.new()
	floor_cyl.radius = HUB_RADIUS
	floor_cyl.height = 1.2
	floor_col.shape = floor_cyl
	floor_col.position = Vector3(0.0, -0.6, 0.0)
	floor_body.add_child(floor_col)

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "PlatformDeck"
	var deck_mesh := CylinderMesh.new()
	deck_mesh.top_radius = HUB_RADIUS
	deck_mesh.bottom_radius = HUB_RADIUS - 1.4
	deck_mesh.height = 1.2
	deck_mesh.radial_segments = 48
	floor_mi.mesh = deck_mesh
	floor_mi.position = Vector3(0.0, -0.6, 0.0)
	floor_mi.material_override = _mat_stone if _mat_stone != null else _mat_concrete
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_body.add_child(floor_mi)

	# Red Room geometric inlay (batched MultiMesh: ~85 tiles -> 2 draw calls)
	var inlay := Node3D.new()
	inlay.name = "RedRoomInlay"
	geo.add_child(inlay)

	var tile_box := BoxMesh.new()
	tile_box.size = Vector3(1.92, 0.024, 1.92)
	var light_xforms: Array[Transform3D] = []
	var dark_xforms: Array[Transform3D] = []
	for r in range(-5, 6):
		for c in range(-5, 6):
			var tile_pos := Vector3(float(c) * 2.0, 0.012, float(r) * 2.0 - 1.5)
			if tile_pos.length() > 11.2:
				continue
			if (r + c) % 2 == 0:
				light_xforms.append(Transform3D(Basis.IDENTITY, tile_pos))
			else:
				dark_xforms.append(Transform3D(Basis.IDENTITY, tile_pos))
	var mm_light := MultiMesh.new()
	mm_light.transform_format = MultiMesh.TRANSFORM_3D
	mm_light.mesh = tile_box
	mm_light.instance_count = light_xforms.size()
	for i in range(light_xforms.size()):
		mm_light.set_instance_transform(i, light_xforms[i])
	var mmi_light := MultiMeshInstance3D.new()
	mmi_light.name = "InlayLightMM"
	mmi_light.multimesh = mm_light
	mmi_light.material_override = _mat_floor_light
	mmi_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inlay.add_child(mmi_light)
	var mm_dark := MultiMesh.new()
	mm_dark.transform_format = MultiMesh.TRANSFORM_3D
	mm_dark.mesh = tile_box
	mm_dark.instance_count = dark_xforms.size()
	for i in range(dark_xforms.size()):
		mm_dark.set_instance_transform(i, dark_xforms[i])
	var mmi_dark := MultiMeshInstance3D.new()
	mmi_dark.name = "InlayDarkMM"
	mmi_dark.multimesh = mm_dark
	mmi_dark.material_override = _mat_floor_dark
	mmi_dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inlay.add_child(mmi_dark)

	# Central walkway guiding gaze toward Antico Torneo ShadowSlug arch
	var walkway := MeshInstance3D.new()
	walkway.name = "CentralWalkway"
	var wm := BoxMesh.new()
	wm.size = Vector3(4.2, 0.03, 12.0)
	walkway.mesh = wm
	walkway.position = Vector3(0.0, 0.018, -9.0)
	walkway.material_override = _mat_marble if _mat_marble != null else _mat_floor_light
	walkway.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(walkway)

	# Under-platform bunker core truss
	var sub_core := MeshInstance3D.new()
	sub_core.name = "BunkerUnderCore"
	var scm := CylinderMesh.new()
	scm.top_radius = 12.0
	scm.bottom_radius = 6.5
	scm.height = 7.5
	scm.radial_segments = 16
	sub_core.mesh = scm
	sub_core.position = Vector3(0.0, -4.9, 0.0)
	sub_core.material_override = _mat_iron if _mat_iron != null else _mat_concrete
	sub_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(sub_core)

	# Perimeter Alpha 0.5 prop dressing (outside walkways, clear of camera)
	var props_root := Node3D.new()
	props_root.name = "HubPerimeterProps"
	geo.add_child(props_root)

	var term_fed: Node3D = CharacterModelBuilder.instantiate_prop("bunker_terminal_fed")
	term_fed.name = "BunkerTerminalFed"
	term_fed.position = Vector3(-4.8, 0.0, -7.2)
	term_fed.rotation.y = atan2(4.8, 7.2)
	props_root.add_child(term_fed)

	var barrel_prop: Node3D = CharacterModelBuilder.instantiate_prop("oil_barrel")
	barrel_prop.name = "PerimeterOilBarrel"
	barrel_prop.position = Vector3(6.8, 0.0, -6.4)
	barrel_prop.rotation.y = -0.65
	props_root.add_child(barrel_prop)

	var crate_prop: Node3D = CharacterModelBuilder.instantiate_prop("wooden_crate")
	crate_prop.name = "PerimeterWoodenCrate"
	crate_prop.position = Vector3(-6.8, 0.0, -5.8)
	crate_prop.rotation.y = 0.48
	props_root.add_child(crate_prop)


func _build_perimeter_barriers_and_balustrades() -> void:
	var barriers := StaticBody3D.new()
	barriers.name = "PerimeterBarriers"
	barriers.collision_layer = CollisionLayers.ARENA_WALL
	barriers.collision_mask = 0
	add_child(barriers)

	var seg_arc: float = TAU / float(BARRIER_SEGMENTS)
	var seg_width: float = 2.0 * BARRIER_RADIUS * tan(seg_arc * 0.5) + 0.35

	for i in range(BARRIER_SEGMENTS):
		var angle: float = float(i) * seg_arc
		var px: float = sin(angle) * BARRIER_RADIUS
		var pz: float = cos(angle) * BARRIER_RADIUS

		var col := CollisionShape3D.new()
		col.name = "BarrierSeg_%d" % i
		var box := BoxShape3D.new()
		box.size = Vector3(seg_width, 4.0, 0.55)
		col.shape = box
		col.position = Vector3(px, 2.0, pz)
		col.rotation.y = angle
		barriers.add_child(col)

		# Industrial balustrade rail visual
		var rail := MeshInstance3D.new()
		rail.name = "Balustrade_%d" % i
		var rm := BoxMesh.new()
		rm.size = Vector3(seg_width - 0.1, 0.95, 0.16)
		rail.mesh = rm
		rail.position = Vector3(sin(angle) * (HUB_RADIUS - 0.35), 0.48, cos(angle) * (HUB_RADIUS - 0.35))
		rail.rotation.y = angle
		rail.material_override = _mat_iron if _mat_iron != null else _mat_concrete
		barriers.add_child(rail)

		# Vertical steel bollard every 2 segments
		if i % 2 == 0:
			var post := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.14
			pm.bottom_radius = 0.16
			pm.height = 1.65
			pm.radial_segments = 8
			post.mesh = pm
			post.position = Vector3(sin(angle) * (HUB_RADIUS - 0.35), 0.82, cos(angle) * (HUB_RADIUS - 0.35))
			post.material_override = _mat_iron if _mat_iron != null else _mat_concrete
			barriers.add_child(post)


func _build_red_room_curtains() -> void:
	var curtains := Node3D.new()
	curtains.name = "RedRoomCurtains"
	add_child(curtains)

	var curtain_angles_deg: Array[float] = [-45.0, 45.0, -135.0, 135.0]
	for i in range(curtain_angles_deg.size()):
		var ang: float = deg_to_rad(curtain_angles_deg[i])
		var panel := MeshInstance3D.new()
		panel.name = "VelvetCurtain_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(4.6, 6.2, 0.28)
		panel.mesh = bm
		panel.position = Vector3(sin(ang) * 18.6, 3.1, -cos(ang) * 18.6)
		panel.rotation.y = -ang
		panel.material_override = _mat_velvet
		curtains.add_child(panel)


func _build_exterior_world() -> void:
	var ext := Node3D.new()
	ext.name = "ExteriorPerimeter"
	add_child(ext)

	# Snow/rock perimeter terrain below/around the void platform
	var terrain := MeshInstance3D.new()
	terrain.name = "SnowRockTerrain"
	var pm := PlaneMesh.new()
	pm.size = Vector2(220.0, 220.0)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	terrain.mesh = pm
	terrain.position = Vector3(0.0, -9.2, -18.0)
	var sh_path: String = "res://shaders/terrain_snow_rock.gdshader"
	if ResourceLoader.exists(sh_path):
		var sh: Shader = load(sh_path) as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.shader = sh
			terrain.material_override = sm
	ext.add_child(terrain)

	# Slaughter House industrial warehouse silhouette visible beyond balustrades
	_slaughter_house = CharacterModelBuilder.instantiate_prop("slaughterhouse_citadel", Vector3(2.8, 2.8, 2.8))
	if _slaughter_house == null or _slaughter_house.get_child_count() == 0:
		if _slaughter_house != null:
			_slaughter_house.queue_free()
		_slaughter_house = Node3D.new()
		var hall := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(34.0, 18.0, 16.0)
		hall.mesh = hm
		hall.position = Vector3(0.0, 9.0, 0.0)
		hall.material_override = _mat_concrete if _mat_concrete != null else _mat_floor_dark
		_slaughter_house.add_child(hall)
	_slaughter_house.name = "SlaughterHouseSilhouette"
	_slaughter_house.position = Vector3(0.0, -9.2, -56.0)
	ext.add_child(_slaughter_house)

	var sign_lbl := Label3D.new()
	sign_lbl.name = "SlaughterHouseBeaconLabel"
	sign_lbl.text = "SLAUGHTER HOUSE"
	sign_lbl.position = Vector3(0.0, 21.5, 8.5)
	sign_lbl.font_size = 64
	sign_lbl.outline_size = 12
	sign_lbl.modulate = Color("#ff3b5c")
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_slaughter_house.add_child(sign_lbl)


func _build_snow_particles() -> void:
	_snow_particles = GPUParticles3D.new()
	_snow_particles.name = "PostNuclearSnow"
	_snow_particles.position = Vector3(0.0, 14.0, 0.0)
	_snow_particles.amount = 280
	_snow_particles.lifetime = 5.5
	_snow_particles.preprocess = 2.0
	_snow_particles.visibility_aabb = AABB(Vector3(-32.0, -24.0, -32.0), Vector3(64.0, 32.0, 64.0))

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(28.0, 2.0, 28.0)
	proc.direction = Vector3(0.18, -1.0, 0.08)
	proc.spread = 14.0
	proc.initial_velocity_min = 1.6
	proc.initial_velocity_max = 3.2
	proc.gravity = Vector3(0.0, -0.35, 0.0)
	proc.scale_min = 0.04
	proc.scale_max = 0.11
	_snow_particles.process_material = proc

	var flake := SphereMesh.new()
	flake.radius = 0.06
	flake.height = 0.12
	flake.radial_segments = 6
	flake.rings = 4
	var flake_mat := StandardMaterial3D.new()
	flake_mat.albedo_color = Color(0.84, 0.90, 0.94, 0.85)
	flake_mat.emission_enabled = true
	flake_mat.emission = Color("#b8ccd4")
	flake_mat.emission_energy_multiplier = 0.45
	flake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake.material = flake_mat
	_snow_particles.draw_pass_1 = flake
	add_child(_snow_particles)


func _build_sector_portals() -> void:
	var root_int := get_node_or_null("Interactables") as Node3D
	if root_int == null:
		root_int = Node3D.new()
		root_int.name = "Interactables"
		add_child(root_int)

	for def: Dictionary in SECTOR_DEFS:
		var pos: Vector3 = def["pos"]
		var yaw: float = float(def["yaw"])
		var sealed: bool = bool(def["sealed"])
		var accent := Color(str(def["color"]))
		var kind: String = str(def["kind"])

		var station := Node3D.new()
		station.name = "Station_" + str(def["id"])
		station.position = pos
		station.rotation.y = yaw
		root_int.add_child(station)

		# Diegetic Slug Bunker Terminal signage
		var sign_lbl := Label3D.new()
		sign_lbl.name = "Sign_" + str(def["id"])
		sign_lbl.text = _format_sector_sign_text(def)
		sign_lbl.position = Vector3(0.0, 4.15 if kind == "arch" else 3.05, 0.35)
		sign_lbl.font_size = 26 if kind == "arch" else 20
		sign_lbl.outline_size = 8
		sign_lbl.modulate = Color("#ff3b5c") if sealed else accent.lightened(0.25)
		sign_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		station.add_child(sign_lbl)
		_sector_signs.append({"label": sign_lbl, "def": def})

		# Compute teleport anchor slightly in front of station facing it
		var fwd: Vector3 = Basis(Vector3.UP, yaw).z
		var anchor_pos: Vector3 = pos + fwd * 2.45
		anchor_pos.y = 0.05

		var inter := HubInteractable.new()
		inter.name = "Interact_" + str(def["id"])
		inter.interact_id = str(def["id"])
		inter.display_title = str(def["title"])
		inter.subtitle = str(def["subtitle"])
		inter.sector_label = str(def["sector"])
		inter.is_sealed = sealed
		inter.sealed_message = str(def.get("sealed_msg", ""))
		inter.target_overlay = str(def.get("overlay", ""))
		inter.target_scene = str(def.get("target_scene", ""))
		inter.accent_color = accent
		inter.radius = 3.6 if kind == "arch" else 2.85
		inter.anchor_position = anchor_pos
		inter.anchor_yaw = yaw
		inter.position = Vector3(0.0, 0.0, 1.05)
		inter.player_entered.connect(_on_interactable_entered)
		inter.player_exited.connect(_on_interactable_exited)
		inter.interacted.connect(_on_interactable_triggered)
		station.add_child(inter)
		_interactables.append(inter)

		# Greybox + base dressing per typology (passes inter for sealed visuals)
		_dress_station_structure(station, kind, sealed, accent, inter)


func _build_diegetic_cctv_monitor() -> void:
	# Montato in alto sul fianco destro dell'arco torneo, orientato verso lo spawn player, senza collider.
	var mon_pos := Vector3(5.35, 4.25, -14.55)
	var monitor: DiegeticVideoMonitor = DiegeticVideoMonitor.mount(
		self,
		"HubCctvMonitor",
		"res://assets/video/monitors/hub_cctv_bunker.ogv",
		"CCTV // BUNKER YARD",
		Vector2(2.4, 1.35),
		Color("#34d97b"),
		mon_pos,
		Vector3(deg_to_rad(6.0), atan2(-mon_pos.x, 2.5 - mon_pos.z), 0.0),
		"MONITOR_HUB_CCTV_CAPTION",
		true
	)
	if monitor == null:
		return

	# Staffa di supporto non-collidente collegata al pilastro destro dell'arco torneo.
	var bracket := MeshInstance3D.new()
	bracket.name = "HubCctvMonitorBracket"
	var bm := BoxMesh.new()
	bm.size = Vector3(2.45, 0.14, 0.14)
	bracket.mesh = bm
	bracket.position = Vector3(4.05, 4.25, -14.95)
	bracket.rotation.y = -0.24
	bracket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bracket.material_override = _mat_iron if _mat_iron != null else _mat_concrete
	add_child(bracket)

	_register_monitor_pause_interactable(monitor, Vector3(5.35, 0.0, -13.6))


func _register_monitor_pause_interactable(monitor: DiegeticVideoMonitor, control_pos: Vector3) -> HubInteractable:
	var root_int := get_node_or_null("Interactables") as Node3D
	var parent_node: Node3D = root_int if root_int != null else self
	var mon_key: String = "monitor_pause_" + str(monitor.name).to_lower()

	var station := Node3D.new()
	station.name = "MonitorControl_" + str(monitor.name)
	station.position = control_pos
	parent_node.add_child(station)

	var sign_lbl := Label3D.new()
	sign_lbl.name = "Sign_" + mon_key
	sign_lbl.text = tr("HUB_MONITOR_SIGN_FMT") % monitor.monitor_title
	sign_lbl.position = Vector3(0.0, 1.85, 0.0)
	sign_lbl.font_size = 18
	sign_lbl.outline_size = 6
	sign_lbl.modulate = monitor.accent_color.lightened(0.2)
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	station.add_child(sign_lbl)
	_monitor_signs.append({"label": sign_lbl, "title": monitor.monitor_title})

	var inter := HubInteractable.new()
	inter.name = "Interact_" + mon_key
	inter.interact_id = mon_key
	inter.display_title = monitor.monitor_title
	inter.subtitle = _get_monitor_pause_subtitle(monitor.is_feed_paused())
	inter.sector_label = "HUB_MONITOR_SECTOR"
	inter.is_sealed = false
	inter.accent_color = monitor.accent_color
	inter.radius = 2.0
	inter.anchor_position = control_pos + Vector3(0.0, 0.05, 1.2)
	inter.anchor_yaw = 0.0
	inter.position = Vector3.ZERO
	inter.player_entered.connect(_on_interactable_entered)
	inter.player_exited.connect(_on_interactable_exited)
	inter.interacted.connect(_on_interactable_triggered)
	station.add_child(inter)

	_monitor_interactables.append(inter)
	_monitor_by_interactable_id[mon_key] = monitor
	if _player != null and is_instance_valid(_player):
		_player.exclude_camera_object(inter.get_rid())
	return inter


func _get_monitor_pause_subtitle(is_paused: bool) -> String:
	return "HUB_MONITOR_RESUME" if is_paused else "HUB_MONITOR_PAUSE"


func _format_sector_sign_text(def: Dictionary) -> String:
	var title_txt: String = tr(str(def["title"]))
	if bool(def["sealed"]):
		return "%s\n%s" % [title_txt, tr("HUB_SEALED_TAG")]
	return "%s\n%s" % [tr(str(def["sector"])), title_txt]


func _dress_station_structure(
	station: Node3D, kind: String, sealed: bool, accent: Color, inter: HubInteractable = null
) -> void:
	var frame_mat: StandardMaterial3D = _mat_iron if _mat_iron != null else _mat_concrete
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = accent
	trim_mat.emission_enabled = true
	trim_mat.emission = accent
	trim_mat.emission_energy_multiplier = 1.65

	var visual_root := Node3D.new()
	visual_root.name = "VisualRoot"
	station.add_child(visual_root)

	if kind == "arch":
		# Monumental entry arch for Antico Torneo ShadowSlug
		for side: float in [-2.6, 2.6]:
			var pillar := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.85, 5.2, 0.95)
			pillar.mesh = pm
			pillar.position = Vector3(side, 2.6, 0.0)
			pillar.material_override = frame_mat
			visual_root.add_child(pillar)
		var lintel := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(6.8, 0.85, 1.15)
		lintel.mesh = lm
		lintel.position = Vector3(0.0, 5.35, 0.0)
		lintel.material_override = frame_mat
		visual_root.add_child(lintel)
		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(5.6, 0.14, 0.25)
		strip.mesh = sm
		strip.position = Vector3(0.0, 4.9, 0.55)
		strip.material_override = trim_mat
		visual_root.add_child(strip)
		return

	if kind == "terminal":
		var desk := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(2.0, 1.25, 0.85)
		desk.mesh = dm
		desk.position = Vector3(0.0, 0.62, 0.0)
		desk.material_override = frame_mat
		visual_root.add_child(desk)
		var screen := MeshInstance3D.new()
		var scm := BoxMesh.new()
		scm.size = Vector3(1.5, 0.85, 0.12)
		screen.mesh = scm
		screen.position = Vector3(0.0, 1.65, 0.15)
		screen.material_override = trim_mat
		visual_root.add_child(screen)
		return

	if kind == "arcade":
		# Disactivated arcade cabinet with CRT static snow + red beacon + hazard tape
		var cab := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(1.45, 2.35, 1.05)
		cab.mesh = cm
		cab.position = Vector3(0.0, 1.18, 0.0)
		cab.material_override = frame_mat
		visual_root.add_child(cab)

		var crt_mat := _make_crt_static_material()
		var crt := MeshInstance3D.new()
		var crtm := BoxMesh.new()
		crtm.size = Vector3(1.05, 0.72, 0.08)
		crt.mesh = crtm
		crt.position = Vector3(0.0, 1.55, 0.53)
		crt.material_override = crt_mat
		visual_root.add_child(crt)

		var warn_light := _attach_sealed_dressing(visual_root, Vector3(1.45, 2.35, 0.6))
		if inter != null:
			inter.set_sealed_visuals(visual_root, warn_light, crt_mat)
		return

	if kind == "exit_door":
		var door_exit := MeshInstance3D.new()
		var edm := BoxMesh.new()
		edm.size = Vector3(2.4, 3.1, 0.45)
		door_exit.mesh = edm
		door_exit.position = Vector3(0.0, 1.55, 0.0)
		door_exit.material_override = frame_mat
		visual_root.add_child(door_exit)
		var exit_strip := MeshInstance3D.new()
		var esm := BoxMesh.new()
		esm.size = Vector3(2.1, 0.18, 0.52)
		exit_strip.mesh = esm
		exit_strip.position = Vector3(0.0, 3.0, 0.05)
		exit_strip.material_override = trim_mat
		visual_root.add_child(exit_strip)
		return

	# Bay or sealed blast door
	var door := MeshInstance3D.new()
	var dmm := BoxMesh.new()
	dmm.size = Vector3(2.8, 3.3, 0.45)
	door.mesh = dmm
	door.position = Vector3(0.0, 1.65, 0.0)
	door.material_override = _mat_concrete if not sealed else frame_mat
	visual_root.add_child(door)

	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.5, 0.16, 0.55)
	bar.mesh = bm
	bar.position = Vector3(0.0, 2.35 if sealed else 3.2, 0.05)
	bar.material_override = trim_mat
	visual_root.add_child(bar)

	if sealed:
		var crt_mat := _make_crt_static_material()
		var aux_mon := MeshInstance3D.new()
		var amm := BoxMesh.new()
		amm.size = Vector3(0.85, 0.55, 0.1)
		aux_mon.mesh = amm
		aux_mon.position = Vector3(1.55, 1.45, 0.35)
		aux_mon.material_override = crt_mat
		visual_root.add_child(aux_mon)
		var warn_light := _attach_sealed_dressing(visual_root, Vector3(2.8, 3.1, 0.45))
		if inter != null:
			inter.set_sealed_visuals(visual_root, warn_light, crt_mat)


func _make_crt_static_material() -> StandardMaterial3D:
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y: int in range(32):
		for x: int in range(32):
			var v: float = 0.12 if ((x * 7 + y * 13) % 5 == 0) else (0.55 if ((x + y * 3) % 4 == 0) else 0.28)
			img.set_pixel(x, y, Color(v, v * 0.92, v * 0.95, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.85
	mat.uv1_scale = Vector3(3.0, 3.0, 1.0)
	return mat


func _attach_sealed_dressing(parent: Node3D, bounds: Vector3) -> OmniLight3D:
	var chain_mat := StandardMaterial3D.new()
	chain_mat.albedo_color = Color(0.18, 0.19, 0.22, 1.0)
	chain_mat.metallic = 0.85
	chain_mat.roughness = 0.35

	var tape_mat := StandardMaterial3D.new()
	tape_mat.albedo_color = Color(0.95, 0.72, 0.08, 1.0)
	tape_mat.emission_enabled = true
	tape_mat.emission = Color(0.95, 0.68, 0.06, 1.0)
	tape_mat.emission_energy_multiplier = 0.55

	# Crossed physical iron chains
	for rot_z: float in [0.42, -0.42]:
		var chain := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(bounds.x * 0.92, 0.09, 0.09)
		chain.mesh = cm
		chain.position = Vector3(0.0, bounds.y * 0.48, bounds.z * 0.5 + 0.08)
		chain.rotation.z = rot_z
		chain.material_override = chain_mat
		parent.add_child(chain)

	# FBI/Slug hazard warning tape
	var tape := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(bounds.x * 0.98, 0.14, 0.04)
	tape.mesh = tm
	tape.position = Vector3(0.0, bounds.y * 0.34, bounds.z * 0.5 + 0.14)
	tape.rotation.z = -0.08
	tape.material_override = tape_mat
	parent.add_child(tape)

	# Intermittent red warning beacon
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.15, 0.22, 1.0)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.12, 0.2, 1.0)
	beacon_mat.emission_energy_multiplier = 2.2
	var beacon_mesh := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.12
	bm.height = 0.24
	beacon_mesh.mesh = bm
	beacon_mesh.position = Vector3(0.0, bounds.y + 0.15, 0.1)
	beacon_mesh.material_override = beacon_mat
	parent.add_child(beacon_mesh)

	var warn_light := OmniLight3D.new()
	warn_light.name = "SealedWarningBeacon"
	warn_light.position = Vector3(0.0, bounds.y + 0.22, 0.35)
	warn_light.light_color = Color(1.0, 0.15, 0.22, 1.0)
	warn_light.light_energy = 1.6
	warn_light.omni_range = 4.5
	warn_light.shadow_enabled = false
	parent.add_child(warn_light)
	return warn_light


func _setup_player() -> void:
	_player = get_node_or_null("Player") as HubPlayerController
	if _player == null:
		_player = HubPlayerController.new()
		_player.name = "Player"
		add_child(_player)

	var spawn_pos: Vector3 = Vector3(0.0, 0.15, 2.5)
	var spawn_yaw: float = 0.0
	if has_node("/root/HubSceneRouter"):
		var last_pid: String = str(get_node("/root/HubSceneRouter").get("last_hub_portal_id"))
		if not last_pid.is_empty():
			for inter: HubInteractable in _interactables:
				if inter.interact_id == last_pid:
					spawn_pos = inter.anchor_position
					# Orient toward Hub center (0, 0, 0)
					spawn_yaw = atan2(-spawn_pos.x, -spawn_pos.z)
					break
	_player.teleport_to_anchor(spawn_pos, spawn_yaw)
	for inter: HubInteractable in _interactables:
		if inter != null and is_instance_valid(inter):
			_player.exclude_camera_object(inter.get_rid())
	for mon_inter: HubInteractable in _monitor_interactables:
		if mon_inter != null and is_instance_valid(mon_inter):
			_player.exclude_camera_object(mon_inter.get_rid())
	ensure_camera_active()


func _build_hud() -> void:
	_hud_layer = get_node_or_null("HubHud") as CanvasLayer
	if _hud_layer == null:
		_hud_layer = CanvasLayer.new()
		_hud_layer.name = "HubHud"
		add_child(_hud_layer)

	var root_ui := Control.new()
	root_ui.name = "HubHudRoot"
	root_ui.theme = _ui_theme
	root_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root_ui)
	_hud_root = root_ui

	# Top-left compact badge
	var top_bar := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT)
	)
	top_bar.position = Vector2(20, 18)
	var tb_lbl := UiThemeFactory.make_label(
		"SLUG BUNKER VOID HUB // %s" % _get_build_version().to_upper(),
		"label",
		UiThemeFactory.COL_ACCENT,
		UiThemeFactory.HUD_MAX_TEXT_SCALE,
		false
	)
	tb_lbl.name = "HubVersionBadge"
	top_bar.add_child(tb_lbl)
	root_ui.add_child(top_bar)

	# Bottom-left key hint strip
	var hint_panel := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_MUTED)
	)
	hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_panel.offset_left = 20
	hint_panel.offset_bottom = -18
	hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_bar_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	hint_panel.add_child(_hint_bar_lbl)
	root_ui.add_child(hint_panel)

	# Contextual interaction banner (Dark Glass Industrial)
	_interact_banner = UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT)
	)
	_interact_banner.name = "InteractBanner"
	_interact_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_banner.offset_left = -220
	_interact_banner.offset_right = 220
	_interact_banner.offset_bottom = -64
	_interact_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_interact_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_interact_banner.custom_minimum_size = Vector2(440, 0)
	_interact_banner.visible = false
	var vb := UiThemeFactory.make_vbox(3)
	_interact_sector_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_ACCENT, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	_interact_title_lbl = UiThemeFactory.make_label(
		"", "heading", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	_interact_prompt_lbl = UiThemeFactory.make_label(
		"", "label", UiThemeFactory.COL_MUTED, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	vb.add_child(_interact_sector_lbl)
	vb.add_child(_interact_title_lbl)
	vb.add_child(_interact_prompt_lbl)
	_interact_banner.add_child(vb)
	root_ui.add_child(_interact_banner)

	# Toast feedback
	_toast_panel = UiThemeFactory.make_styled_panel(UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_WARN))
	_toast_panel.name = "HubToast"
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -220
	_toast_panel.offset_right = 220
	_toast_panel.offset_top = 68
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_END
	_toast_panel.custom_minimum_size = Vector2(440, 0)
	_toast_panel.visible = false
	_toast_lbl = UiThemeFactory.make_label(
		"", "label", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, true
	)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)
	root_ui.add_child(_toast_panel)

	# Non-blocking first-launch Combat Tutorial banner (top-right, Dark Glass)
	_tutorial_banner = UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CYAN, Color(0.025, 0.045, 0.072, 0.92), 2)
	)
	_tutorial_banner.name = "CombatTutorialBanner"
	_tutorial_banner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tutorial_banner.offset_left = -390
	_tutorial_banner.offset_right = -20
	_tutorial_banner.offset_top = 18
	_tutorial_banner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tutorial_banner.grow_vertical = Control.GROW_DIRECTION_END
	_tutorial_banner.custom_minimum_size = Vector2(370, 0)
	_tutorial_banner.visible = false
	var tut_vb := UiThemeFactory.make_vbox(6)
	_tutorial_banner.add_child(tut_vb)

	_tutorial_banner_title_lbl = UiThemeFactory.make_label(
		"COMBAT TUTORIAL — 8 LEZIONI", "label", UiThemeFactory.COL_CYAN, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	_tutorial_banner_title_lbl.name = "TutorialBannerTitle"
	tut_vb.add_child(_tutorial_banner_title_lbl)

	_tutorial_banner_desc_lbl = UiThemeFactory.make_label(
		"Impara Parata, Guard Break, Presa, Sostituzione L1, SP e Jankie Link prima di entrare in arena.",
		"caption",
		UiThemeFactory.COL_TEXT,
		UiThemeFactory.HUD_MAX_TEXT_SCALE,
		true
	)
	_tutorial_banner_desc_lbl.name = "TutorialBannerDesc"
	_tutorial_banner_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut_vb.add_child(_tutorial_banner_desc_lbl)

	var tut_btns := UiThemeFactory.make_hbox(8)
	tut_vb.add_child(tut_btns)

	_tutorial_banner_start_btn = Button.new()
	_tutorial_banner_start_btn.name = "TutorialBannerStartBtn"
	_tutorial_banner_start_btn.text = "AVVIA TUTORIAL"
	_tutorial_banner_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.style_button_colors(
		_tutorial_banner_start_btn, UiThemeFactory.COL_CYAN, Color(0.06, 0.24, 0.34, 0.96), Color(-1, -1, -1, -1), 2
	)
	_tutorial_banner_start_btn.pressed.connect(_launch_combat_tutorial_direct)
	tut_btns.add_child(_tutorial_banner_start_btn)

	_tutorial_banner_dismiss_btn = Button.new()
	_tutorial_banner_dismiss_btn.name = "TutorialBannerDismissBtn"
	_tutorial_banner_dismiss_btn.text = "DOPO"
	_tutorial_banner_dismiss_btn.pressed.connect(dismiss_tutorial_banner)
	tut_btns.add_child(_tutorial_banner_dismiss_btn)

	root_ui.add_child(_tutorial_banner)

	_refresh_input_prompts()


func _make_multi_menu_button(
	btn_name: String,
	title_text: String,
	subtitle_text: String = "",
	accent: Color = UiThemeFactory.COL_ACCENT,
	is_primary: bool = false,
	min_height: float = 64.0
) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, min_height)
	btn.text = ("%s\n%s" % [title_text, subtitle_text]) if not subtitle_text.is_empty() else title_text
	var focus_sb := (
		UiThemeFactory.make_focus_style(accent, Color(0.07, 0.20, 0.14, 0.96), 2, 10).duplicate() as StyleBoxFlat
	)
	focus_sb.border_width_left = 4
	if is_primary:
		var normal_sb := (
			UiThemeFactory.make_button_style(accent, Color(0.06, 0.20, 0.12, 0.92), 2).duplicate() as StyleBoxFlat
		)
		normal_sb.border_width_left = 4
		var hover_sb := (
			UiThemeFactory.make_button_style(accent.lightened(0.15), Color(0.08, 0.26, 0.16, 0.96), 2).duplicate()
			as StyleBoxFlat
		)
		hover_sb.border_width_left = 4
		UiThemeFactory.apply_button_states(btn, normal_sb, hover_sb, focus_sb)
		UiThemeFactory.set_text_color(btn, accent.lightened(0.22))
	else:
		var normal_sb := UiThemeFactory.make_button_style(
			Color(0.28, 0.36, 0.42, 0.55), Color(0.055, 0.072, 0.098, 0.90), 1
		)
		var hover_sb := UiThemeFactory.make_button_style(accent, Color(0.08, 0.12, 0.16, 0.95), 2)
		UiThemeFactory.apply_button_states(btn, normal_sb, hover_sb, focus_sb)
		UiThemeFactory.set_text_color(btn, UiThemeFactory.COL_TEXT)
	return btn


func _refresh_quick_menu_status_badge() -> void:
	if _quick_status_badge_lbl == null or not is_instance_valid(_quick_status_badge_lbl):
		return
	if has_node("/root/GameState") and GameState.profile_registered:
		_quick_status_badge_lbl.text = tr("HUB_MM_STATUS_AGENT_FMT") % str(GameState.agent_tag).to_upper()
	else:
		_quick_status_badge_lbl.text = tr("HUB_MM_STATUS_GUEST")


func _set_quick_teleport_expanded(expanded: bool) -> void:
	_quick_teleport_expanded = expanded
	if _quick_teleport_grid != null and is_instance_valid(_quick_teleport_grid):
		_quick_teleport_grid.visible = expanded
	if _quick_teleport_toggle_btn != null and is_instance_valid(_quick_teleport_toggle_btn):
		var arrow: String = "▴" if expanded else "▾"
		_quick_teleport_toggle_btn.text = tr("HUB_MM_TELEPORT_TOGGLE_FMT") % [_quick_teleport_count, arrow]


func _build_quick_menu() -> void:
	_quick_menu = Control.new()
	_quick_menu.name = "QuickMenuOverlay"
	_quick_menu.theme = _ui_theme
	_quick_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_quick_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_quick_menu.visible = false
	_hud_layer.add_child(_quick_menu)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.02, 0.032, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_quick_menu.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quick_menu.add_child(center)

	var card := UiThemeFactory.make_styled_panel(UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT))
	card.name = "QuickMenuCard"
	card.custom_minimum_size = Vector2(900, 0)
	center.add_child(card)
	UiThemeFactory.attach_glass_blur_backdrop(card)
	UiThemeFactory.add_corner_brackets(card, UiThemeFactory.COL_ACCENT)

	var margin := UiThemeFactory.make_margin(18, 12, 18, 12)
	card.add_child(margin)

	var vb := UiThemeFactory.make_vbox(10)
	margin.add_child(vb)

	# Header
	var header_row := UiThemeFactory.make_hbox(12)
	vb.add_child(header_row)

	_quick_title_lbl = Label.new()
	_quick_title_lbl.text = tr("HUB_MM_TITLE")
	_quick_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiThemeFactory.style_outlined_label(_quick_title_lbl, 22, UiThemeFactory.COL_TEXT, 4)
	header_row.add_child(_quick_title_lbl)

	var status_pill := UiThemeFactory.make_status_pill(tr("HUB_MM_STATUS_GUEST"), UiThemeFactory.COL_ACCENT)
	status_pill.name = "QuickStatusBadge"
	status_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for ch: Node in status_pill.get_children():
		if ch is Label:
			_quick_status_badge_lbl = ch as Label
			_quick_status_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			break
	header_row.add_child(status_pill)

	_quick_close_btn = Button.new()
	_quick_close_btn.name = "QuickCloseBtn"
	_quick_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_quick_close_btn.text = tr("HUB_MM_CLOSE_BTN")
	_quick_close_btn.pressed.connect(func() -> void: toggle_quick_menu(false))
	header_row.add_child(_quick_close_btn)

	vb.add_child(HSeparator.new())

	# Two-Column Body: COMBATTIMENTO | TERMINALI & SISTEMA
	var cols := UiThemeFactory.make_hbox(18)
	cols.name = "MultiMenuColumns"
	vb.add_child(cols)

	# Left Column: COMBATTIMENTO
	var left_col := UiThemeFactory.make_vbox(8)
	left_col.name = "CombatColumn"
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left_col)

	_quick_left_hdr = UiThemeFactory.make_label(tr("HUB_MM_COL_COMBAT"), "caption", UiThemeFactory.COL_MUTED)
	left_col.add_child(_quick_left_hdr)

	_quick_menu_buttons.clear()
	var versus_btn := _make_multi_menu_button(
		"QuickVersusBtn", tr("HUB_MM_VERSUS_TITLE"), tr("HUB_MM_VERSUS_SUB"), UiThemeFactory.COL_ACCENT, true, 66.0
	)
	_quick_menu_buttons.append({"btn": versus_btn, "title_key": "HUB_MM_VERSUS_TITLE", "sub_key": "HUB_MM_VERSUS_SUB"})
	versus_btn.pressed.connect(
		func() -> void:
			toggle_quick_menu(false)
			if has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("set_last_portal", "tournament_arch")
			_open_title_overlay("roster")
	)
	left_col.add_child(versus_btn)
	_quick_first_btn = versus_btn

	var training_btn := _make_multi_menu_button(
		"QuickTrainingBtn",
		tr("HUB_MM_TRAINING_TITLE"),
		tr("HUB_MM_TRAINING_SUB"),
		UiThemeFactory.COL_ACCENT,
		false,
		66.0
	)
	_quick_menu_buttons.append(
		{"btn": training_btn, "title_key": "HUB_MM_TRAINING_TITLE", "sub_key": "HUB_MM_TRAINING_SUB"}
	)
	training_btn.pressed.connect(func() -> void: _launch_training_room_direct())
	left_col.add_child(training_btn)

	_quick_tutorial_btn = _make_multi_menu_button(
		"QuickTutorialBtn", "COMBAT TUTORIAL  ›", "8 lezioni interattive guidate", UiThemeFactory.COL_CYAN, false, 60.0
	)
	_quick_tutorial_btn.pressed.connect(func() -> void: _launch_combat_tutorial_direct())
	left_col.add_child(_quick_tutorial_btn)

	var tournament_btn := _make_multi_menu_button(
		"QuickTournamentBtn",
		tr("HUB_MM_TOURNAMENT_TITLE"),
		tr("HUB_MM_TOURNAMENT_SUB"),
		UiThemeFactory.COL_ACCENT,
		false,
		66.0
	)
	_quick_menu_buttons.append(
		{"btn": tournament_btn, "title_key": "HUB_MM_TOURNAMENT_TITLE", "sub_key": "HUB_MM_TOURNAMENT_SUB"}
	)
	tournament_btn.pressed.connect(
		func() -> void:
			toggle_quick_menu(false)
			if has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("set_last_portal", "tournament_arch")
			_open_title_overlay("bracket")
	)
	left_col.add_child(tournament_btn)

	# Right Column: TERMINALI & SISTEMA
	var right_col := UiThemeFactory.make_vbox(8)
	right_col.name = "SystemColumn"
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right_col)

	_quick_right_hdr = UiThemeFactory.make_label(tr("HUB_MM_COL_SYSTEM"), "caption", UiThemeFactory.COL_MUTED)
	right_col.add_child(_quick_right_hdr)

	var dossier_btn := _make_multi_menu_button(
		"QuickDossierBtn", tr("HUB_MM_DOSSIER_TITLE"), tr("HUB_MM_DOSSIER_SUB"), UiThemeFactory.COL_CYAN, false, 52.0
	)
	_quick_menu_buttons.append(
		{"btn": dossier_btn, "title_key": "HUB_MM_DOSSIER_TITLE", "sub_key": "HUB_MM_DOSSIER_SUB"}
	)
	dossier_btn.pressed.connect(
		func() -> void:
			toggle_quick_menu(false)
			if has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("set_last_portal", "bunker_files")
			_open_title_overlay("bunker_files")
	)
	right_col.add_child(dossier_btn)

	var idme_btn := _make_multi_menu_button(
		"QuickIdMeBtn", tr("HUB_MM_IDME_TITLE"), tr("HUB_MM_IDME_SUB"), UiThemeFactory.COL_ACCENT, false, 52.0
	)
	_quick_menu_buttons.append({"btn": idme_btn, "title_key": "HUB_MM_IDME_TITLE", "sub_key": "HUB_MM_IDME_SUB"})
	idme_btn.pressed.connect(
		func() -> void:
			toggle_quick_menu(false)
			if has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("set_last_portal", "id_me_terminal")
			_open_id_me_from_hub()
	)
	right_col.add_child(idme_btn)

	var settings_btn := _make_multi_menu_button(
		"QuickSettingsBtn",
		tr("HUB_MM_SETTINGS_TITLE"),
		tr("HUB_MM_SETTINGS_SUB"),
		UiThemeFactory.COL_ACCENT,
		false,
		52.0
	)
	_quick_menu_buttons.append(
		{"btn": settings_btn, "title_key": "HUB_MM_SETTINGS_TITLE", "sub_key": "HUB_MM_SETTINGS_SUB"}
	)
	settings_btn.pressed.connect(
		func() -> void:
			toggle_quick_menu(false)
			if has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("set_last_portal", "settings_console")
			_open_title_overlay("settings")
	)
	right_col.add_child(settings_btn)

	var exit_btn := _make_multi_menu_button(
		"QuickExitGameBtn", tr("HUB_MM_EXIT_TITLE"), "", UiThemeFactory.COL_DANGER, false, 42.0
	)
	_quick_menu_buttons.append({"btn": exit_btn, "title_key": "HUB_MM_EXIT_TITLE", "sub_key": ""})
	exit_btn.pressed.connect(
		func() -> void:
			toggle_quick_menu(false)
			_open_exit_modal()
	)
	right_col.add_child(exit_btn)

	# Bottom Collapsible 3D Portal Teleport Bar
	vb.add_child(HSeparator.new())

	_quick_teleport_count = 0
	for inter_cnt: HubInteractable in _interactables:
		if not inter_cnt.is_sealed and inter_cnt.target_overlay != "exit":
			_quick_teleport_count += 1

	_quick_teleport_toggle_btn = Button.new()
	_quick_teleport_toggle_btn.name = "QuickTeleportToggleBtn"
	_quick_teleport_toggle_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_quick_teleport_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_teleport_toggle_btn.pressed.connect(
		func() -> void: _set_quick_teleport_expanded(not _quick_teleport_expanded)
	)
	vb.add_child(_quick_teleport_toggle_btn)

	_quick_teleport_grid = UiThemeFactory.make_grid(2, 8, 6)
	_quick_teleport_grid.name = "QuickTeleportGrid"
	_quick_teleport_grid.visible = false
	vb.add_child(_quick_teleport_grid)

	_quick_teleport_buttons.clear()
	for inter: HubInteractable in _interactables:
		if inter.is_sealed or inter.target_overlay == "exit":
			continue
		var btn := Button.new()
		btn.name = "TpBtn_" + inter.interact_id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s — %s" % [tr(inter.sector_label), tr(inter.display_title)]
		var target_pos: Vector3 = inter.anchor_position
		var target_yaw: float = inter.anchor_yaw
		btn.pressed.connect(func() -> void: teleport_to_poi(target_pos, target_yaw))
		_quick_teleport_grid.add_child(btn)
		_quick_teleport_buttons.append({"btn": btn, "inter": inter})

	_set_quick_teleport_expanded(false)

	# Footer Prompt Bar
	vb.add_child(HSeparator.new())
	var footer_row := UiThemeFactory.make_hbox(12)
	vb.add_child(footer_row)

	_quick_footer_prompt_lbl = UiThemeFactory.make_label(
		tr("HUB_MM_FOOTER_PROMPT"), "caption", UiThemeFactory.COL_MUTED
	)
	_quick_footer_prompt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(_quick_footer_prompt_lbl)

	var bunker_id_lbl := UiThemeFactory.make_label("BUNKER-01 // VOID HUB", "caption", UiThemeFactory.COL_ACCENT_DIM)
	footer_row.add_child(bunker_id_lbl)

	_refresh_quick_menu_status_badge()


func _launch_training_room_direct() -> void:
	toggle_quick_menu(false)
	var p_id: String = GameState.hub_fighter_id if has_node("/root/GameState") else "nastysean"
	if has_node("/root/GameState"):
		var pm: Dictionary = GameState.pending_match
		var cand_p: String = str(pm.get("player_id", p_id))
		if GameDatabase.TOURNAMENT_PLAYABLE_IDS.has(cand_p):
			p_id = cand_p
		elif not GameDatabase.TOURNAMENT_PLAYABLE_IDS.has(p_id):
			p_id = "nastysean"
		var opp_id: String = str(pm.get("opponent_id", "sonny_sawjer"))
		if opp_id.is_empty():
			opp_id = "sonny_sawjer"
		var arena_id: String = str(pm.get("arena_id", "owl_cave_arena"))
		if arena_id.is_empty():
			arena_id = "owl_cave_arena"
		GameState.pending_match = {
			"player_id": p_id,
			"form_id": str(pm.get("form_id", "")),
			"opponent_id": opp_id,
			"arena_id": arena_id,
			"mode": "training",
			"best_of": int(pm.get("best_of", 3)),
			"dummy_mode": str(pm.get("dummy_mode", "stand")),
			"cage_enabled": GameState.owl_cave_cage_enabled,
			"p2_control_mode": "cpu",
			"ai_difficulty": GameState.ai_difficulty,
		}
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("go_to_scene_async", TOURNAMENT_MATCH_SCENE_PATH, true, "tournament_arch")
	elif get_tree() != null:
		get_tree().change_scene_to_file(TOURNAMENT_MATCH_SCENE_PATH)


func _launch_combat_tutorial_direct(start_index: int = 0) -> void:
	toggle_quick_menu(false)
	var p_id: String = GameState.hub_fighter_id if has_node("/root/GameState") else "nastysean"
	if has_node("/root/GameState"):
		var pm: Dictionary = GameState.pending_match
		var cand_p: String = str(pm.get("player_id", p_id))
		if GameDatabase.TOURNAMENT_PLAYABLE_IDS.has(cand_p):
			p_id = cand_p
		elif not GameDatabase.TOURNAMENT_PLAYABLE_IDS.has(p_id):
			p_id = "nastysean"
		var arena_id: String = str(pm.get("arena_id", "owl_cave_arena"))
		if arena_id.is_empty():
			arena_id = "owl_cave_arena"
		GameState.pending_match = {
			"player_id": p_id,
			"form_id": str(pm.get("form_id", "")),
			"opponent_id": "mokujin",
			"arena_id": arena_id,
			"mode": "tutorial",
			"best_of": 3,
			"dummy_mode": "stand",
			"cage_enabled": GameState.owl_cave_cage_enabled,
			"p2_control_mode": "cpu",
			"ai_difficulty": GameState.ai_difficulty,
			"tutorial_lesson_index": maxi(0, start_index),
			"tutorial_single_lesson": false,
			"return_overlay": "",
		}
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("go_to_scene_async", TOURNAMENT_MATCH_SCENE_PATH, true, "tournament_arch")
	elif get_tree() != null:
		get_tree().change_scene_to_file(TOURNAMENT_MATCH_SCENE_PATH)


func dismiss_tutorial_banner() -> void:
	_tutorial_banner_dismissed = true
	if _tutorial_banner != null and is_instance_valid(_tutorial_banner):
		_tutorial_banner.visible = false


func is_tutorial_banner_visible() -> bool:
	return _tutorial_banner != null and is_instance_valid(_tutorial_banner) and _tutorial_banner.visible


func _refresh_tutorial_onboarding_ui() -> void:
	var tut_done: bool = false
	var done_count: int = 0
	var is_it: bool = true
	if has_node("/root/GameState"):
		tut_done = bool(GameState.tutorial_completed)
		done_count = GameState.get_tutorial_completed_count()
		is_it = str(GameState.locale).to_lower().begins_with("it")
	var total_lessons: int = CombatTutorialCatalog.get_lesson_count()
	if _tutorial_banner != null and is_instance_valid(_tutorial_banner):
		_tutorial_banner.visible = (not tut_done) and (not _tutorial_banner_dismissed) and (not _overlay_open)
		if _tutorial_banner_title_lbl != null:
			_tutorial_banner_title_lbl.text = (
				("COMBAT TUTORIAL — %d/%d LEZIONI" % [done_count, total_lessons])
				if is_it
				else ("COMBAT TUTORIAL — %d/%d LESSONS" % [done_count, total_lessons])
			)
		if _tutorial_banner_desc_lbl != null:
			_tutorial_banner_desc_lbl.text = (
				"Impara Parata L2, Guard Break, Presa, Sostituzione L1, SP e Jankie Link prima di entrare in arena."
				if is_it
				else "Learn L2 Guard, Guard Break, Grab, L1 Substitution, SP Specials, and 100 JP Jankie Link before live matches."
			)
		if _tutorial_banner_start_btn != null:
			_tutorial_banner_start_btn.text = "AVVIA TUTORIAL" if is_it else "START TUTORIAL"
		if _tutorial_banner_dismiss_btn != null:
			_tutorial_banner_dismiss_btn.text = "DOPO" if is_it else "SKIP"
	if _quick_tutorial_btn != null and is_instance_valid(_quick_tutorial_btn):
		var sub_txt: String = (
			("✓ Completato (%d/%d)" % [done_count, total_lessons])
			if tut_done
			else ("%d/%d lezioni completate" % [done_count, total_lessons])
		)
		_quick_tutorial_btn.text = "COMBAT TUTORIAL  ›\n%s" % sub_txt


func _build_sealed_popup() -> void:
	_sealed_popup = Control.new()
	_sealed_popup.name = "SealedPopupOverlay"
	_sealed_popup.theme = _ui_theme
	_sealed_popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sealed_popup.visible = false
	_hud_layer.add_child(_sealed_popup)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.01, 0.02, 0.56)
	_sealed_popup.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sealed_popup.add_child(center)

	var card := UiThemeFactory.make_styled_panel(UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_DANGER))
	card.custom_minimum_size = Vector2(520, 0)
	center.add_child(card)

	var vb := UiThemeFactory.make_vbox(10)
	card.add_child(vb)

	_sealed_popup_title = UiThemeFactory.make_label(
		tr("HUB_SEALED_DEFAULT_TITLE"), "heading", UiThemeFactory.COL_DANGER
	)
	vb.add_child(_sealed_popup_title)

	_sealed_popup_msg = UiThemeFactory.make_label("", "label", UiThemeFactory.COL_TEXT)
	vb.add_child(_sealed_popup_msg)

	_sealed_popup_close_btn = Button.new()
	_sealed_popup_close_btn.name = "SealedPopupCloseBtn"
	_sealed_popup_close_btn.text = tr("HUB_SEALED_CLOSE_BTN")
	_sealed_popup_close_btn.pressed.connect(_close_sealed_popup)
	vb.add_child(_sealed_popup_close_btn)


func _build_exit_modal() -> void:
	_exit_modal = Control.new()
	_exit_modal.name = "ExitConfirmOverlay"
	_exit_modal.theme = _ui_theme
	_exit_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exit_modal.visible = false
	_hud_layer.add_child(_exit_modal)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.05, 0.68)
	_exit_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exit_modal.add_child(center)

	var card := UiThemeFactory.make_styled_panel(UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_WARN))
	card.custom_minimum_size = Vector2(460, 0)
	center.add_child(card)

	var vb := UiThemeFactory.make_vbox(10)
	card.add_child(vb)

	_exit_title_lbl = UiThemeFactory.make_label(tr("HUB_EXIT_TITLE"), "heading", UiThemeFactory.COL_WARN)
	vb.add_child(_exit_title_lbl)

	_exit_desc_lbl = UiThemeFactory.make_label(tr("HUB_EXIT_DESC"), "body", UiThemeFactory.COL_TEXT)
	vb.add_child(_exit_desc_lbl)

	var row := UiThemeFactory.make_hbox(12)
	vb.add_child(row)

	_exit_cancel_btn = Button.new()
	_exit_cancel_btn.name = "ExitCancelBtn"
	_exit_cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exit_cancel_btn.text = tr("HUB_EXIT_STAY_BTN")
	_exit_cancel_btn.pressed.connect(_close_exit_modal)
	row.add_child(_exit_cancel_btn)

	_exit_confirm_btn = Button.new()
	_exit_confirm_btn.name = "ExitConfirmBtn"
	_exit_confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exit_confirm_btn.text = tr("HUB_EXIT_CONFIRM_BTN")
	_exit_confirm_btn.pressed.connect(
		func() -> void:
			if get_tree() != null:
				get_tree().quit(0)
	)
	row.add_child(_exit_confirm_btn)
	UiFocusManager.wire_horizontal_chain([_exit_cancel_btn, _exit_confirm_btn], true)


func _build_save_recovery_modal() -> void:
	_save_recovery_modal = Control.new()
	_save_recovery_modal.name = "SaveRecoveryModalOverlay"
	_save_recovery_modal.theme = _ui_theme
	_save_recovery_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_recovery_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_save_recovery_modal.visible = false
	_hud_layer.add_child(_save_recovery_modal)

	var dim := ColorRect.new()
	dim.name = "SaveRecoveryDim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.02, 0.90)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_save_recovery_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_recovery_modal.add_child(center)

	var card := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY)
	)
	card.name = "SaveRecoveryCard"
	card.custom_minimum_size = Vector2(560, 0)
	center.add_child(card)
	UiThemeFactory.add_corner_brackets(card, UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY, 22.0, 1.3)

	var margin := UiThemeFactory.make_margin(24, 22, 24, 20)
	card.add_child(margin)

	var vb := UiThemeFactory.make_vbox(14)
	margin.add_child(vb)

	var header := UiThemeFactory.make_hbox(12)
	header.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.add_child(header)

	var badge_pill := UiThemeFactory.make_status_pill(tr("HUB_SAVE_REC_BADGE"), UiThemeFactory.COL_DANGER)
	badge_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for ch: Node in badge_pill.get_children():
		if ch is Label:
			_save_recovery_badge_lbl = ch as Label
			_save_recovery_badge_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(badge_pill)

	_save_recovery_heading_lbl = UiThemeFactory.make_label(
		tr("HUB_SAVE_REC_HEADING"), "heading", UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY
	)
	_save_recovery_heading_lbl.name = "SaveRecoveryHeading"
	_save_recovery_heading_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_recovery_heading_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_save_recovery_heading_lbl)

	_save_recovery_body_lbl = UiThemeFactory.make_label(
		tr("HUB_SAVE_REC_BODY_DEFAULT"), "body", UiThemeFactory.COL_TEXT
	)
	_save_recovery_body_lbl.name = "SaveRecoveryBodyLabel"
	vb.add_child(_save_recovery_body_lbl)

	var diag_panel := UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_panel_style(Color(0.56, 0.66, 0.60, 0.28), Color(0.024, 0.039, 0.031, 0.92), 1, 6, 14, 10)
	)
	diag_panel.name = "SaveRecoveryDiagBox"
	vb.add_child(diag_panel)

	var diag_vb := UiThemeFactory.make_vbox(4)
	diag_panel.add_child(diag_vb)

	_save_recovery_file_lbl = UiThemeFactory.make_label(
		tr("HUB_SAVE_REC_FILE_FMT") % "user://save_data.json", "caption", UiThemeFactory.COL_MUTED
	)
	_save_recovery_file_lbl.name = "SaveRecoveryFileLabel"
	diag_vb.add_child(_save_recovery_file_lbl)

	_save_recovery_checksum_lbl = UiThemeFactory.make_label(
		tr("HUB_SAVE_REC_CHECKSUM_INTEGRITY"), "caption", UiThemeFactory.COL_DANGER.lightened(0.25)
	)
	_save_recovery_checksum_lbl.name = "SaveRecoveryChecksumLabel"
	diag_vb.add_child(_save_recovery_checksum_lbl)

	_save_recovery_feedback_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_DANGER)
	_save_recovery_feedback_lbl.name = "SaveRecoveryFeedbackLabel"
	_save_recovery_feedback_lbl.visible = false
	vb.add_child(_save_recovery_feedback_lbl)

	var actions := UiThemeFactory.make_hbox(14)
	actions.name = "SaveRecoveryActionsRow"
	vb.add_child(actions)

	_save_recovery_import_btn = Button.new()
	_save_recovery_import_btn.name = "SaveRecoveryImportBtn"
	_save_recovery_import_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_recovery_import_btn.custom_minimum_size = Vector2(0, 44)
	_save_recovery_import_btn.text = tr("HUB_SAVE_REC_IMPORT_BTN")
	UiThemeFactory.apply_button_states(
		_save_recovery_import_btn,
		UiThemeFactory.make_button_style(
			UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY, UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY, 1
		),
		UiThemeFactory.make_button_style(
			UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY.lightened(0.15),
			UiThemeFactory.COL_CRT_PHOSPHOR_PRIMARY.lightened(0.15),
			1
		)
	)
	UiThemeFactory.set_text_color(_save_recovery_import_btn, UiThemeFactory.COL_CRT_BG)
	UiThemeFactory.set_text_color(_save_recovery_import_btn, UiThemeFactory.COL_CRT_BG, "font_hover_color")
	_save_recovery_import_btn.pressed.connect(_on_save_recovery_import_pressed)
	actions.add_child(_save_recovery_import_btn)

	_save_recovery_new_btn = Button.new()
	_save_recovery_new_btn.name = "SaveRecoveryNewProfileBtn"
	_save_recovery_new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_recovery_new_btn.custom_minimum_size = Vector2(0, 44)
	_save_recovery_new_btn.text = tr("HUB_SAVE_REC_NEW_PROFILE_BTN")
	UiThemeFactory.style_button_colors(
		_save_recovery_new_btn, Color(0.96, 0.94, 0.90, 0.28), Color(0.09, 0.11, 0.10, 0.78), UiThemeFactory.COL_TEXT, 1
	)
	_save_recovery_new_btn.pressed.connect(_on_save_recovery_new_profile_pressed)
	actions.add_child(_save_recovery_new_btn)
	UiFocusManager.wire_horizontal_chain([_save_recovery_import_btn, _save_recovery_new_btn], true)

	_save_recovery_helper_lbl = UiThemeFactory.make_label(
		tr("HUB_SAVE_REC_HELPER"), "caption", UiThemeFactory.COL_MUTED
	)
	_save_recovery_helper_lbl.name = "SaveRecoveryHelperLabel"
	_save_recovery_helper_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_save_recovery_helper_lbl)


func _open_save_recovery_modal(notice: Dictionary = {}) -> void:
	_save_recovery_open = true
	var file_path: String = str(notice.get("file_path", ""))
	if file_path.is_empty() and has_node("/root/GameState"):
		file_path = str(GameState.last_recovery_context.get("file_path", GameState.SAVE_DATA_PATH))
	var reason: String = str(notice.get("reason", ""))
	if reason.is_empty() and has_node("/root/GameState"):
		reason = str(GameState.last_recovery_context.get("reason", "corrupted"))
	var body_txt: String = str(notice.get("message", ""))
	if not body_txt.is_empty() and _save_recovery_body_lbl != null:
		_save_recovery_body_lbl.text = body_txt
	if _save_recovery_file_lbl != null:
		_save_recovery_file_lbl.text = (
			tr("HUB_SAVE_REC_FILE_FMT") % (file_path if not file_path.is_empty() else "user://save_data.json")
		)
	if _save_recovery_checksum_lbl != null:
		if reason == "checksum_mismatch":
			_save_recovery_checksum_lbl.text = tr("HUB_SAVE_REC_CHECKSUM_INTEGRITY")
		else:
			_save_recovery_checksum_lbl.text = tr("HUB_SAVE_REC_CHECKSUM_CORRUPT")
	if _save_recovery_feedback_lbl != null:
		_save_recovery_feedback_lbl.text = ""
		_save_recovery_feedback_lbl.visible = false
	if _save_recovery_modal != null:
		_save_recovery_modal.visible = true
	if _player != null:
		_sync_player_modal_lock()
		_player.set_mouse_capture(false)
	_save_recovery_focus_scope.open(
		_save_recovery_modal,
		_save_recovery_import_btn,
		_save_recovery_new_btn,
		[],
		null,
		20,
		Callable(self, "_on_save_recovery_cancel_blocked")
	)


func _on_save_recovery_cancel_blocked() -> void:
	pass


func _close_save_recovery_modal() -> void:
	_save_recovery_open = false
	if _save_recovery_modal != null:
		_save_recovery_modal.visible = false
	_save_recovery_focus_scope.close(true)
	_sync_player_modal_lock()
	ensure_camera_active()


func _on_save_recovery_import_pressed() -> void:
	var backups_abs: String = ProjectSettings.globalize_path("user://backups")
	DirAccess.make_dir_recursive_absolute(backups_abs)
	if _save_recovery_import_dialog == null or not is_instance_valid(_save_recovery_import_dialog):
		_save_recovery_import_dialog = FileDialog.new()
		_save_recovery_import_dialog.name = "SaveRecoveryImportDialog"
		_save_recovery_import_dialog.title = tr("HUB_SAVE_REC_DIALOG_TITLE")
		_save_recovery_import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_save_recovery_import_dialog.access = FileDialog.ACCESS_USERDATA
		_save_recovery_import_dialog.filters = PackedStringArray([tr("HUB_SAVE_REC_DIALOG_FILTER")])
		_save_recovery_import_dialog.file_selected.connect(_on_save_recovery_file_selected)
		_save_recovery_modal.add_child(_save_recovery_import_dialog)
	_save_recovery_import_dialog.current_dir = "user://backups"
	if DisplayServer.get_name() != "headless":
		_save_recovery_import_dialog.popup_centered_ratio(0.65)


func _on_save_recovery_file_selected(path: String) -> void:
	if not has_node("/root/GameState"):
		return
	var res: Dictionary = GameState.import_profile_backup(path)
	if bool(res.get("ok", false)):
		_close_save_recovery_modal()
		_refresh_quick_menu_status_badge()
		if _player != null:
			_player.load_active_fighter_mesh(GameState.hub_fighter_id)
		show_toast(tr("HUB_TOAST_BACKUP_RESTORED_FMT") % GameState.agent_tag, 4.0)
	elif _save_recovery_feedback_lbl != null:
		_save_recovery_feedback_lbl.text = str(res.get("error", tr("HUB_SAVE_REC_IMPORT_ERR_DEFAULT")))
		_save_recovery_feedback_lbl.visible = true


func _on_save_recovery_new_profile_pressed() -> void:
	_close_save_recovery_modal()
	if has_node("/root/GameState"):
		GameState.confirm_new_profile_after_corruption()


func teleport_to_poi(target_pos: Vector3, target_yaw: float = 0.0) -> void:
	if _player != null:
		_player.teleport_to_anchor(target_pos, target_yaw)
	toggle_quick_menu(false)
	ensure_camera_active()
	show_toast(tr("HUB_TOAST_TELEPORT_DONE"))


func _has_any_modal_open() -> bool:
	return (
		_save_recovery_open
		or _quick_menu_open
		or _overlay_open
		or _id_me_open
		or _bunker_file_open
		or _sealed_popup_open
		or _exit_modal_open
	)


func _sync_player_modal_lock() -> void:
	if _player == null:
		return
	_player.set_movement_locked(_has_any_modal_open())


func _on_quick_menu_cancel() -> void:
	toggle_quick_menu(false)


func toggle_quick_menu(force_state: Variant = null) -> void:
	var next: bool = (not _quick_menu_open) if force_state == null else bool(force_state)
	if next and _save_recovery_open:
		return
	_quick_menu_open = next
	if next:
		_refresh_quick_menu_status_badge()
	else:
		_set_quick_teleport_expanded(false)
	if _quick_menu != null:
		_quick_menu.visible = next
	if _player != null:
		_sync_player_modal_lock()
		if next:
			_player.set_mouse_capture(false)
		else:
			ensure_camera_active()
	if next:
		_quick_menu_focus_scope.open(
			_quick_menu, _quick_first_btn, _quick_close_btn, [], null, 0, Callable(self, "_on_quick_menu_cancel")
		)
	else:
		_quick_menu_focus_scope.close(true)


func _open_sealed_popup(title_text: String, msg_text: String) -> void:
	_sealed_popup_open = true
	if _sealed_popup_title != null:
		_sealed_popup_title.text = tr("HUB_SEALED_TITLE_FMT") % tr(title_text).to_upper()
	if _sealed_popup_msg != null:
		_sealed_popup_msg.text = tr(msg_text) if not msg_text.is_empty() else tr("HUB_SEALED_DEFAULT_MSG")
	if _sealed_popup != null:
		_sealed_popup.visible = true
	if _player != null:
		_sync_player_modal_lock()
		_player.set_mouse_capture(false)
	_sealed_popup_focus_scope.open(
		_sealed_popup,
		_sealed_popup_close_btn,
		_sealed_popup_close_btn,
		[],
		null,
		0,
		Callable(self, "_close_sealed_popup")
	)


func _close_sealed_popup() -> void:
	_sealed_popup_open = false
	if _sealed_popup != null:
		_sealed_popup.visible = false
	_sealed_popup_focus_scope.close(true)
	_sync_player_modal_lock()
	ensure_camera_active()


func _open_exit_modal() -> void:
	_exit_modal_open = true
	if _exit_modal != null:
		_exit_modal.visible = true
	if _player != null:
		_sync_player_modal_lock()
		_player.set_mouse_capture(false)
	_exit_modal_focus_scope.open(
		_exit_modal, _exit_cancel_btn, _exit_cancel_btn, [], null, 0, Callable(self, "_close_exit_modal")
	)


func _close_exit_modal() -> void:
	_exit_modal_open = false
	if _exit_modal != null:
		_exit_modal.visible = false
	_exit_modal_focus_scope.close(true)
	_sync_player_modal_lock()
	ensure_camera_active()


func show_toast(msg: String, duration: float = 2.4) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_timer = GameState.get_toast_duration(duration)
	set_process(true)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_timer = 0.0
			if _toast_panel != null:
				_toast_panel.visible = false
			set_process(false)


func _input(event: InputEvent) -> void:
	if _save_recovery_open and _save_recovery_modal != null and _save_recovery_modal.visible:
		if _save_recovery_focus_scope.handle_input(event):
			return
	if _exit_modal_open and _exit_modal != null and _exit_modal.visible:
		if _exit_modal_focus_scope.handle_input(event):
			return
	if _sealed_popup_open and _sealed_popup != null and _sealed_popup.visible:
		if _sealed_popup_focus_scope.handle_input(event):
			return
	if _quick_menu_open and _quick_menu != null and _quick_menu.visible:
		if _quick_menu_focus_scope.handle_input(event):
			return


func _unhandled_input(event: InputEvent) -> void:
	if _save_recovery_open:
		if (
			event.is_action_pressed("pause")
			or event.is_action_pressed("ui_cancel")
			or event.is_action_pressed("hub_quick_menu")
		):
			get_viewport().set_input_as_handled()
		return

	if _id_me_open:
		return

	if _sealed_popup_open:
		if (
			event.is_action_pressed("ui_cancel")
			or event.is_action_pressed("pause")
			or event.is_action_pressed("hub_interact")
		):
			_close_sealed_popup()
			get_viewport().set_input_as_handled()
		return

	if _exit_modal_open:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			_close_exit_modal()
			get_viewport().set_input_as_handled()
		return

	if _overlay_open:
		if event.is_action_pressed("pause"):
			_close_title_overlay()
			get_viewport().set_input_as_handled()
		return

	if _quick_menu_open and event.is_action_pressed("ui_cancel"):
		toggle_quick_menu(false)
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("hub_quick_menu") or event.is_action_pressed("pause"):
		toggle_quick_menu()
		get_viewport().set_input_as_handled()
		return

	if not _quick_menu_open and event.is_action_pressed("hub_interact"):
		if _active_interactable != null:
			_active_interactable.trigger_interact()
			get_viewport().set_input_as_handled()


func _on_interactable_entered(inter: HubInteractable) -> void:
	_active_interactable = inter
	if _player != null:
		_player.set_focus_zoom(true)
	_refresh_interact_banner()


func _on_interactable_exited(inter: HubInteractable) -> void:
	if _active_interactable == inter:
		_active_interactable = null
		if _player != null:
			_player.set_focus_zoom(false)
		_refresh_interact_banner()


func _on_interactable_triggered(inter: HubInteractable) -> void:
	if _monitor_by_interactable_id.has(inter.interact_id):
		var mon_var: Variant = _monitor_by_interactable_id[inter.interact_id]
		if is_instance_valid(mon_var) and mon_var is DiegeticVideoMonitor:
			var mon: DiegeticVideoMonitor = mon_var as DiegeticVideoMonitor
			var now_paused: bool = mon.toggle_paused()
			inter.subtitle = _get_monitor_pause_subtitle(now_paused)
			_refresh_interact_banner()
			if has_node("/root/AudioManager"):
				AudioManager.play_sfx("ui_beep")
			show_toast(
				(
					tr("HUB_TOAST_MONITOR_STATE_FMT")
					% [
						mon.monitor_title,
						tr("HUB_MONITOR_STATE_PAUSED") if now_paused else tr("HUB_MONITOR_STATE_PLAYING"),
					]
				),
				2.0
			)
		return
	if inter.is_sealed:
		inter.play_denied_feedback()
		_open_sealed_popup(inter.display_title, inter.sealed_message)
		return
	if inter.target_overlay == "exit":
		_open_exit_modal()
		return
	if not inter.target_scene.is_empty():
		if has_node("/root/HubSceneRouter"):
			var err: Error = (
				get_node("/root/HubSceneRouter").call(
					"go_to_scene_async", inter.target_scene, true, inter.interact_id, tr(inter.display_title)
				)
				as Error
			)
			if err != OK and err != ERR_BUSY:
				show_toast(tr("HUB_TOAST_SCENE_OPEN_ERR_FMT") % tr(inter.display_title))
		elif get_tree() != null:
			get_tree().change_scene_to_file(inter.target_scene)
		return
	if has_node("/root/HubSceneRouter"):
		get_node("/root/HubSceneRouter").call("set_last_portal", inter.interact_id)
	if inter.target_overlay == "id_me":
		_open_id_me_from_hub()
		return
	_open_title_overlay(inter.target_overlay)


func _open_id_me_from_hub() -> void:
	if has_node("/root/GameState") and not GameState.profile_registered:
		open_id_me_onboarding(true)
	else:
		open_id_me_dossier("identity")


func _open_pending_hub_overlay(overlay_id: String) -> void:
	if overlay_id.is_empty():
		return
	if overlay_id == "id_me":
		_open_id_me_from_hub()
		return
	_open_title_overlay(overlay_id)


func _open_title_overlay(overlay_id: String) -> void:
	if overlay_id == "bunker_files":
		_open_bunker_file_overlay()
		return
	if _overlay_layer == null:
		_overlay_layer = CanvasLayer.new()
		_overlay_layer.name = "HubOverlayLayer"
		_overlay_layer.layer = 12
		add_child(_overlay_layer)
	if _overlay_host == null or not is_instance_valid(_overlay_host):
		var ps: PackedScene = load(TITLE_OVERLAY_PATH) as PackedScene
		if ps == null:
			show_toast(tr("HUB_TOAST_OVERLAY_UNAVAILABLE"))
			return
		var inst: Node = ps.instantiate()
		_overlay_host = inst as TitleScreenScript
		if _overlay_host == null:
			if inst != null:
				inst.queue_free()
			show_toast(tr("HUB_TOAST_OVERLAY_UNAVAILABLE"))
			return
		_overlay_layer.add_child(_overlay_host)
		_overlay_host.call("set_overlay_mode", true)
		if not _overlay_host.overlay_closed.is_connected(_on_title_overlay_closed):
			_overlay_host.overlay_closed.connect(_on_title_overlay_closed)

	_overlay_open = true
	_overlay_layer.visible = true
	_refresh_tutorial_onboarding_ui()
	if _player != null:
		_sync_player_modal_lock()
		_player.set_mouse_capture(false)

	match overlay_id:
		"combat_hub":
			_overlay_host.call("open_combat_hub_overlay", "roster")
		"tutorial":
			_overlay_host.call("open_combat_hub_overlay", "tutorial")
		"bunker_files":
			_overlay_host.call("open_bunker_files_overlay")
		"roster", "character_select":
			_overlay_host.call("open_character_select_overlay")
		"arenas", "stage_select":
			_overlay_host.call("open_arena_select_overlay")
		"bracket", "tournament_bracket":
			_overlay_host.call("open_tournament_bracket_overlay")
		"album":
			_overlay_host.call("open_album_overlay", "dossiers")
		"research":
			_overlay_host.call("open_research_overlay")
		"settings":
			_overlay_host.call("open_settings_overlay", "video")
		"id_me":
			_overlay_host.call("open_id_me_overlay")
		_:
			_overlay_host.call("open_combat_hub_overlay", "roster")


func _on_title_overlay_closed() -> void:
	if _overlay_layer != null:
		_overlay_layer.visible = false
	_overlay_open = false
	_sync_player_modal_lock()
	ensure_camera_active()
	_refresh_tutorial_onboarding_ui()


func _open_bunker_file_overlay() -> void:
	if _bunker_file_layer == null or not is_instance_valid(_bunker_file_layer):
		_bunker_file_layer = CanvasLayer.new()
		_bunker_file_layer.name = "HubBunkerFileLayer"
		_bunker_file_layer.layer = 14
		add_child(_bunker_file_layer)
	if _bunker_file_view == null or not is_instance_valid(_bunker_file_view):
		var ps: PackedScene = load(BUNKER_FILE_SCENE_PATH) as PackedScene
		if ps == null:
			show_toast(tr("HUB_TOAST_BUNKER_FILE_UNAVAILABLE"))
			return
		var inst: Node = ps.instantiate()
		_bunker_file_view = inst as TopSecretBunkerFile
		if _bunker_file_view == null:
			if inst != null:
				inst.queue_free()
			show_toast(tr("HUB_TOAST_BUNKER_FILE_UNAVAILABLE"))
			return
		_bunker_file_layer.add_child(_bunker_file_view)
		_bunker_file_view.call("set_overlay_mode", true)
		if not _bunker_file_view.overlay_closed.is_connected(_on_bunker_file_closed):
			_bunker_file_view.overlay_closed.connect(_on_bunker_file_closed)
	_bunker_file_open = true
	_overlay_open = true
	_bunker_file_layer.visible = true
	_bunker_file_view.visible = true
	if _player != null:
		_sync_player_modal_lock()
		_player.set_mouse_capture(false)


func _on_bunker_file_closed() -> void:
	if _bunker_file_layer != null and is_instance_valid(_bunker_file_layer):
		_bunker_file_layer.visible = false
	if _bunker_file_view != null and is_instance_valid(_bunker_file_view):
		_bunker_file_view.visible = false
	_bunker_file_open = false
	_overlay_open = false
	_sync_player_modal_lock()
	ensure_camera_active()


func _close_title_overlay() -> void:
	if _id_me_open:
		close_id_me_terminal()
		return
	if _bunker_file_open:
		if _bunker_file_view != null and is_instance_valid(_bunker_file_view):
			_bunker_file_view.call("close_dossier")
		else:
			_on_bunker_file_closed()
		return
	if _overlay_host != null and is_instance_valid(_overlay_host):
		_overlay_host.call("close_overlay")
	_on_title_overlay_closed()


func _ensure_id_me_terminal() -> void:
	if _id_me_layer == null or not is_instance_valid(_id_me_layer):
		_id_me_layer = CanvasLayer.new()
		_id_me_layer.name = "HubIdMeLayer"
		_id_me_layer.layer = 15
		add_child(_id_me_layer)
	if _id_me_terminal == null or not is_instance_valid(_id_me_terminal):
		_id_me_terminal = IdMeTerminalOverlay.new()
		_id_me_layer.add_child(_id_me_terminal)
	if not _id_me_terminal.onboarding_completed.is_connected(_on_id_me_onboarding_completed):
		_id_me_terminal.onboarding_completed.connect(_on_id_me_onboarding_completed)
	if not _id_me_terminal.guest_quick_play_selected.is_connected(_on_id_me_guest_selected):
		_id_me_terminal.guest_quick_play_selected.connect(_on_id_me_guest_selected)
	if not _id_me_terminal.overlay_closed.is_connected(_on_id_me_closed):
		_id_me_terminal.overlay_closed.connect(_on_id_me_closed)


func open_id_me_onboarding(allow_cancel: bool = false) -> void:
	_ensure_id_me_terminal()
	_id_me_open = true
	_id_me_onboarding_active = true
	_overlay_open = true
	_id_me_layer.visible = true
	if _player != null:
		_sync_player_modal_lock()
		_player.set_mouse_capture(false)
	_id_me_terminal.open_onboarding(allow_cancel)


func open_id_me_dossier(tab: String = "identity") -> void:
	_ensure_id_me_terminal()
	_id_me_open = true
	_id_me_onboarding_active = false
	_overlay_open = true
	_id_me_layer.visible = true
	if _player != null:
		_sync_player_modal_lock()
		_player.set_mouse_capture(false)
	_id_me_terminal.open_dossier(tab)


func close_id_me_terminal() -> void:
	if _id_me_terminal != null and is_instance_valid(_id_me_terminal):
		_id_me_terminal.close_terminal()
	if _id_me_layer != null and is_instance_valid(_id_me_layer):
		_id_me_layer.visible = false
	_id_me_open = false
	_id_me_onboarding_active = false
	_overlay_open = false
	_sync_player_modal_lock()
	ensure_camera_active()


func _on_id_me_onboarding_completed(_uid: String) -> void:
	close_id_me_terminal()
	_refresh_quick_menu_status_badge()
	if has_node("/root/GameState"):
		if _player != null:
			_player.load_active_fighter_mesh(GameState.hub_fighter_id)
		show_toast(tr("HUB_TOAST_AGENT_REGISTERED_FMT") % [GameState.agent_tag, GameState.slug_uid])


func _on_id_me_guest_selected() -> void:
	_refresh_quick_menu_status_badge()
	if has_node("/root/GameState"):
		if _player != null:
			_player.load_active_fighter_mesh(GameState.hub_fighter_id)
		show_toast(tr("HUB_TOAST_GUEST_ACTIVE"), 3.0)


func _on_id_me_closed() -> void:
	if _id_me_layer != null and is_instance_valid(_id_me_layer):
		_id_me_layer.visible = false
	_id_me_open = false
	_id_me_onboarding_active = false
	_overlay_open = false
	_sync_player_modal_lock()
	ensure_camera_active()


func _on_hub_fighter_changed(fighter_id: String) -> void:
	if _player != null:
		_player.load_active_fighter_mesh(fighter_id)


func _on_profile_switched(_uid: String) -> void:
	_refresh_quick_menu_status_badge()
	_refresh_tutorial_onboarding_ui()
	if has_node("/root/GameState"):
		if _player != null:
			_player.load_active_fighter_mesh(GameState.hub_fighter_id)
		show_toast(tr("HUB_TOAST_WELCOME_AGENT_FMT") % GameState.agent_tag, 3.0)


func _on_save_recovery_resolved(choice: String) -> void:
	if not has_node("/root/GameState"):
		return
	if _save_recovery_open:
		_close_save_recovery_modal()
	if choice == "new_profile" and not GameState.profile_registered:
		open_id_me_onboarding(true)
	elif choice == "reloaded" and GameState.profile_registered:
		_refresh_quick_menu_status_badge()
		if _player != null:
			_player.load_active_fighter_mesh(GameState.hub_fighter_id)
		var welcome_msg: String = GameState.consume_auto_login_banner()
		if not welcome_msg.is_empty():
			show_toast(welcome_msg, 3.6)


func _refresh_interact_banner() -> void:
	if _interact_banner == null:
		return
	if _active_interactable == null:
		_interact_banner.visible = false
		return
	_interact_banner.visible = true
	_interact_sector_lbl.text = tr(_active_interactable.sector_label)
	_interact_title_lbl.text = tr(_active_interactable.display_title)
	var glyph_txt: String = _get_hub_interact_glyph()
	if _active_interactable.is_sealed:
		UiThemeFactory.set_text_color(_interact_sector_lbl, UiThemeFactory.COL_DANGER)
		_interact_prompt_lbl.text = tr("HUB_BANNER_SEALED_FMT") % tr(_active_interactable.subtitle)
	else:
		UiThemeFactory.set_text_color(_interact_sector_lbl, _active_interactable.accent_color)
		_interact_prompt_lbl.text = tr("HUB_BANNER_INTERACT_FMT") % [glyph_txt, tr(_active_interactable.subtitle)]


func _get_active_binding_scope() -> String:
	if has_node("/root/InputManager"):
		var dev: String = str(InputManager.current_device)
		return InputManager.BINDING_SCOPE_PC if dev == InputManager.DEVICE_KBM else InputManager.BINDING_SCOPE_GAMEPAD
	return "pc"


func _get_hub_interact_glyph() -> String:
	if has_node("/root/InputManager"):
		var scope: String = _get_active_binding_scope()
		var dev: String = str(InputManager.current_device)
		return InputManager.get_action_binding_label("hub_interact", scope, dev)
	if has_node("/root/InputPromptManager"):
		return InputPromptManager.format_tokens("{HUB_INTERACT}")
	return "[E]"


func _get_hub_quick_glyph() -> String:
	if has_node("/root/InputManager"):
		var scope: String = _get_active_binding_scope()
		var dev: String = str(InputManager.current_device)
		return InputManager.get_action_binding_label("hub_quick_menu", scope, dev)
	if has_node("/root/InputPromptManager"):
		return InputPromptManager.format_tokens("{HUB_QUICK_MENU}")
	return "[Tab / M]"


func _refresh_input_prompts() -> void:
	if _hint_bar_lbl != null:
		if has_node("/root/InputPromptManager"):
			_hint_bar_lbl.text = (
				InputPromptManager
				. format_tokens(
					(
						tr("HUB_HINT_BAR_TOKENS_FMT")
						% [
							_get_hub_interact_glyph(),
							_get_hub_quick_glyph(),
						]
					)
				)
			)
		else:
			_hint_bar_lbl.text = (
				tr("HUB_HINT_BAR_FALLBACK_FMT")
				% [
					_get_hub_interact_glyph(),
					_get_hub_quick_glyph(),
				]
			)
	_refresh_interact_banner()


func _on_locale_changed(_loc: String) -> void:
	for s_info in _sector_signs:
		var lbl: Label3D = s_info.get("label") as Label3D
		if lbl != null and is_instance_valid(lbl):
			lbl.text = _format_sector_sign_text(s_info.get("def", {}))
	for m_info in _monitor_signs:
		var mlbl: Label3D = m_info.get("label") as Label3D
		if mlbl != null and is_instance_valid(mlbl):
			mlbl.text = tr("HUB_MONITOR_SIGN_FMT") % str(m_info.get("title", ""))
	if _quick_title_lbl and is_instance_valid(_quick_title_lbl):
		_quick_title_lbl.text = tr("HUB_MM_TITLE")
	if _quick_close_btn and is_instance_valid(_quick_close_btn):
		_quick_close_btn.text = tr("HUB_MM_CLOSE_BTN")
	if _quick_left_hdr and is_instance_valid(_quick_left_hdr):
		_quick_left_hdr.text = tr("HUB_MM_COL_COMBAT")
	if _quick_right_hdr and is_instance_valid(_quick_right_hdr):
		_quick_right_hdr.text = tr("HUB_MM_COL_SYSTEM")
	for b_info in _quick_menu_buttons:
		var btn: Button = b_info.get("btn") as Button
		if btn != null and is_instance_valid(btn):
			var t_txt: String = tr(str(b_info.get("title_key", "")))
			var s_key: String = str(b_info.get("sub_key", ""))
			var s_txt: String = tr(s_key) if not s_key.is_empty() else ""
			btn.text = ("%s\n%s" % [t_txt, s_txt]) if not s_txt.is_empty() else t_txt
	for tp_info in _quick_teleport_buttons:
		var tp_btn: Button = tp_info.get("btn") as Button
		var tp_inter: HubInteractable = tp_info.get("inter") as HubInteractable
		if tp_btn != null and is_instance_valid(tp_btn) and tp_inter != null and is_instance_valid(tp_inter):
			tp_btn.text = "%s — %s" % [tr(tp_inter.sector_label), tr(tp_inter.display_title)]
	if _quick_footer_prompt_lbl and is_instance_valid(_quick_footer_prompt_lbl):
		_quick_footer_prompt_lbl.text = tr("HUB_MM_FOOTER_PROMPT")
	_refresh_quick_menu_status_badge()
	_set_quick_teleport_expanded(_quick_teleport_expanded)
	if _sealed_popup_close_btn and is_instance_valid(_sealed_popup_close_btn):
		_sealed_popup_close_btn.text = tr("HUB_SEALED_CLOSE_BTN")
	if _exit_title_lbl and is_instance_valid(_exit_title_lbl):
		_exit_title_lbl.text = tr("HUB_EXIT_TITLE")
	if _exit_desc_lbl and is_instance_valid(_exit_desc_lbl):
		_exit_desc_lbl.text = tr("HUB_EXIT_DESC")
	if _exit_cancel_btn and is_instance_valid(_exit_cancel_btn):
		_exit_cancel_btn.text = tr("HUB_EXIT_STAY_BTN")
	if _exit_confirm_btn and is_instance_valid(_exit_confirm_btn):
		_exit_confirm_btn.text = tr("HUB_EXIT_CONFIRM_BTN")
	if _save_recovery_badge_lbl and is_instance_valid(_save_recovery_badge_lbl):
		_save_recovery_badge_lbl.text = tr("HUB_SAVE_REC_BADGE")
	if _save_recovery_heading_lbl and is_instance_valid(_save_recovery_heading_lbl):
		_save_recovery_heading_lbl.text = tr("HUB_SAVE_REC_HEADING")
	if _save_recovery_import_btn and is_instance_valid(_save_recovery_import_btn):
		_save_recovery_import_btn.text = tr("HUB_SAVE_REC_IMPORT_BTN")
	if _save_recovery_new_btn and is_instance_valid(_save_recovery_new_btn):
		_save_recovery_new_btn.text = tr("HUB_SAVE_REC_NEW_PROFILE_BTN")
	if _save_recovery_helper_lbl and is_instance_valid(_save_recovery_helper_lbl):
		_save_recovery_helper_lbl.text = tr("HUB_SAVE_REC_HELPER")
	if _save_recovery_import_dialog and is_instance_valid(_save_recovery_import_dialog):
		_save_recovery_import_dialog.title = tr("HUB_SAVE_REC_DIALOG_TITLE")
		_save_recovery_import_dialog.filters = PackedStringArray([tr("HUB_SAVE_REC_DIALOG_FILTER")])
	_refresh_input_prompts()


func _on_input_device_changed(_dev: String) -> void:
	_refresh_input_prompts()


func _on_gamepad_disconnected(_device_id: int, _player_slot: int) -> void:
	show_toast(tr("HUB_TOAST_GAMEPAD_DISCONNECTED"), 3.2)
	_refresh_input_prompts()


func _on_gamepad_reconnected(device_id: int, _player_slot: int) -> void:
	var pad_name: String = "GAMEPAD"
	if has_node("/root/InputManager"):
		pad_name = str(get_node("/root/InputManager").call("get_joypad_display_name", device_id))
	show_toast(tr("HUB_TOAST_GAMEPAD_CONNECTED_FMT") % pad_name, 2.8)
	_refresh_input_prompts()


func _on_settings_changed() -> void:
	_apply_graphics_preset_to_hub()
	_ui_theme = UiThemeFactory.get_shared_theme()
	if _hud_root and is_instance_valid(_hud_root):
		_hud_root.theme = _ui_theme
	if _quick_menu and is_instance_valid(_quick_menu):
		_quick_menu.theme = _ui_theme
	if _sealed_popup and is_instance_valid(_sealed_popup):
		_sealed_popup.theme = _ui_theme
	if _exit_modal and is_instance_valid(_exit_modal):
		_exit_modal.theme = _ui_theme
	if _save_recovery_modal and is_instance_valid(_save_recovery_modal):
		_save_recovery_modal.theme = _ui_theme
	UiThemeFactory.refresh_node_high_contrast(self)


func _apply_graphics_preset_to_hub() -> void:
	RenderPipeline2026.apply_environment_settings(_env)
	RenderPipeline2026.configure_viewport(get_viewport())
	var max_sh: int = RenderPipeline2026.get_preset_max_shadow_lights(GameState.graphics_preset)
	RenderPipeline2026.enforce_shadow_light_budget(self, max_sh)

	if _snow_particles != null:
		match str(GameState.graphics_preset).to_lower():
			"low":
				_snow_particles.emitting = false
				_snow_particles.visible = false
			"medium":
				_snow_particles.visible = true
				_snow_particles.amount = 240
				_snow_particles.emitting = true
			"high":
				_snow_particles.visible = true
				_snow_particles.amount = 520
				_snow_particles.emitting = true
			"ultra":
				_snow_particles.visible = true
				_snow_particles.amount = 880
				_snow_particles.emitting = true
			_:
				_snow_particles.visible = true
				_snow_particles.amount = 240
				_snow_particles.emitting = true


func get_interactable_count() -> int:
	return _interactables.size()


func get_monitor_interactables() -> Array[HubInteractable]:
	return _monitor_interactables


func get_snow_particles() -> GPUParticles3D:
	return _snow_particles


func get_slaughter_house() -> Node3D:
	return _slaughter_house


func get_player() -> HubPlayerController:
	return _player


func ensure_camera_active() -> void:
	if _player != null and is_instance_valid(_player):
		_player.ensure_camera_active()


func _get_build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "Alpha 0.6.9")).strip_edges()


func is_id_me_open() -> bool:
	return _id_me_open


func get_id_me_terminal() -> IdMeTerminalOverlay:
	return _id_me_terminal
