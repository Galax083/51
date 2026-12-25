extends Node

## Stato persistente del profilo Id|me, impostazioni complete (Video/Audio/Controlli/Accessibilità),
## punti combo e sblocchi. v1.4: salvataggi atomici separati in user://settings.cfg e user://save_data.json.

signal settings_changed
signal profile_changed
signal dossier_unlocked(dossier_id: String)
signal trophy_unlocked(trophy_id: String)
signal combo_unlocked(combo_id: String)
signal combo_points_changed(points: int)

const SETTINGS_PATH := "user://settings.cfg"
const SAVE_DATA_PATH := "user://save_data.json"
const LEGACY_SAVE_PATH := "user://save_profile.cfg"
const SETTINGS_VERSION := 3
const SAVE_VERSION := 1

const VIDEO_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
const FPS_CAP_OPTIONS: Array[int] = [0, 30, 60, 120, 144]

# Profilo Id|me
var agent_tag: String = "AGENT-00"
var rank: String = "LV. 0"
var karma_value: int = 0
var karma_label: String = "Normal"
var prologue_completed: bool = false
var max_combo: int = 0
var tournament_wins: int = 0
var combo_points: int = 0
var dossiers_found: Array[String] = []
var trophies_unlocked: Array[String] = []
var beacons_activated: Array[String] = []
var unlocked_combos: Array[String] = []
var hits_by_char: Dictionary = {}

# Configurazione scontro pendente per Antico Torneo Shadow Slug (roster Beta 7 slot)
var pending_match: Dictionary = {
	"player_id": "nastysean",
	"form_id": "",
	"opponent_id": "sonny_sawjer",
	"arena_id": "owl_cave_arena",
	"cage_enabled": false,
}
var owl_cave_cage_enabled: bool = false
var equipped_accessories: Array[String] = []
var wardrobe_boosts_enabled: bool = true
var ai_difficulty: String = "normal" # easy | normal | hard | master
var active_tournament: Dictionary = {}

# Impostazioni grafiche moderne (Forward+ PBR 2026) — default fluidi 60 FPS
var bloom_enabled: bool = true
var ssao_enabled: bool = false
var ssil_enabled: bool = false
var sdfgi_enabled: bool = false
var volumetric_fog_enabled: bool = false
var tonemap_mode: String = "agx"
var outline_enabled: bool = true
var gore_enabled: bool = true
var auto_camera: bool = true
var tournament_cam_mode: int = 0

# Video (v1.4)
var resolution_index: int = 0
var window_mode: String = "windowed" # windowed | borderless | fullscreen
var scaling_3d_mode: String = "fsr2" # bilinear | fsr | fsr2
var scaling_3d_scale: float = 1.0
var graphics_preset: String = "medium" # low | medium | high | ultra
var vsync_enabled: bool = true
var fps_cap: int = 0

# Audio 5 bus (v1.4)
var master_volume: float = 0.85
var music_volume: float = 0.55
var sfx_volume: float = 0.85
var ambience_volume: float = 0.70
var ui_volume: float = 0.80

# Controlli (v1.4)
var input_preset: String = "pc_primary"
var stick_deadzone: float = 0.25
var vibration_enabled: bool = true
var custom_bindings: Dictionary = {}

# Accessibilità (v1.4)
var screen_shake_percent: float = 1.0
var reduce_flash_enabled: bool = false

var dev_overlay: DevOverlay = null

func _ready() -> void:
	load_data()
	PerfLogger.init_session()
	call_deferred("apply_video_settings")
	call_deferred("_attach_dev_overlay")

func _attach_dev_overlay() -> void:
	if dev_overlay != null or get_node_or_null("DevOverlay") != null:
		return
	dev_overlay = DevOverlay.new()
	add_child(dev_overlay)

func _atomic_write_text(target_path: String, text: String) -> Error:
	var tmp_path := target_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.flush()
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_target := ProjectSettings.globalize_path(target_path)
	var err := DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK:
		if FileAccess.file_exists(target_path):
			DirAccess.remove_absolute(abs_target)
		err = DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK and FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(abs_tmp)
	return err

func _parse_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for x in raw:
			out.append(str(x))
	return out

func load_data() -> void:
	var has_settings := FileAccess.file_exists(SETTINGS_PATH)
	var has_save := FileAccess.file_exists(SAVE_DATA_PATH)
	if not has_settings and not has_save and FileAccess.file_exists(LEGACY_SAVE_PATH):
		_load_legacy_cfg(LEGACY_SAVE_PATH)
		save_data()
		return
	if has_settings:
		_load_settings_cfg(SETTINGS_PATH)
	if has_save:
		_load_progress_json(SAVE_DATA_PATH)

func _load_settings_cfg(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	resolution_index = clampi(int(cfg.get_value("video", "resolution_index", resolution_index)), 0, VIDEO_RESOLUTIONS.size() - 1)
	window_mode = str(cfg.get_value("video", "window_mode", window_mode)).to_lower()
	scaling_3d_mode = str(cfg.get_value("video", "scaling_3d_mode", scaling_3d_mode)).to_lower()
	scaling_3d_scale = clampf(float(cfg.get_value("video", "scaling_3d_scale", scaling_3d_scale)), 0.5, 1.0)
	graphics_preset = str(cfg.get_value("video", "graphics_preset", graphics_preset)).to_lower()
	vsync_enabled = bool(cfg.get_value("video", "vsync_enabled", vsync_enabled))
	fps_cap = int(cfg.get_value("video", "fps_cap", fps_cap))

	bloom_enabled = bool(cfg.get_value("graphics", "bloom_enabled", bloom_enabled))
	ssao_enabled = bool(cfg.get_value("graphics", "ssao_enabled", ssao_enabled))
	ssil_enabled = bool(cfg.get_value("graphics", "ssil_enabled", ssil_enabled))
	sdfgi_enabled = bool(cfg.get_value("graphics", "sdfgi_enabled", sdfgi_enabled))
	volumetric_fog_enabled = bool(cfg.get_value("graphics", "volumetric_fog_enabled", volumetric_fog_enabled))
	tonemap_mode = str(cfg.get_value("graphics", "tonemap_mode", tonemap_mode))
	outline_enabled = bool(cfg.get_value("graphics", "outline_enabled", outline_enabled))
	gore_enabled = bool(cfg.get_value("graphics", "gore_enabled", gore_enabled))
	auto_camera = bool(cfg.get_value("graphics", "auto_camera", auto_camera))
	tournament_cam_mode = int(cfg.get_value("graphics", "tournament_cam_mode", tournament_cam_mode))

	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience_volume", ambience_volume)), 0.0, 1.0)
	ui_volume = clampf(float(cfg.get_value("audio", "ui_volume", ui_volume)), 0.0, 1.0)

	input_preset = str(cfg.get_value("controls", "input_preset", input_preset))
	stick_deadzone = clampf(float(cfg.get_value("controls", "stick_deadzone", stick_deadzone)), 0.10, 0.50)
	vibration_enabled = bool(cfg.get_value("controls", "vibration_enabled", vibration_enabled))
	var raw_binds = cfg.get_value("controls", "custom_bindings", {})
	custom_bindings = raw_binds.duplicate(true) if raw_binds is Dictionary else {}

	screen_shake_percent = clampf(float(cfg.get_value("accessibility", "screen_shake_percent", screen_shake_percent)), 0.0, 1.0)
	reduce_flash_enabled = bool(cfg.get_value("accessibility", "reduce_flash_enabled", reduce_flash_enabled))

	var loaded_ver: int = int(cfg.get_value("meta", "save_version", 1))
	if loaded_ver < SETTINGS_VERSION:
		graphics_preset = "medium"
		bloom_enabled = true
		ssao_enabled = false
		ssil_enabled = false
		sdfgi_enabled = false
		volumetric_fog_enabled = false
		scaling_3d_mode = "fsr2"
		scaling_3d_scale = 1.0
		save_settings()

func _load_progress_json(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	agent_tag = str(d.get("agent_tag", agent_tag))
	rank = str(d.get("rank", rank))
	karma_value = int(d.get("karma_value", karma_value))
	karma_label = str(d.get("karma_label", karma_label))
	prologue_completed = bool(d.get("prologue_completed", prologue_completed))
	max_combo = int(d.get("max_combo", max_combo))
	tournament_wins = int(d.get("tournament_wins", tournament_wins))
	combo_points = int(d.get("combo_points", combo_points))
	dossiers_found = _parse_string_array(d.get("dossiers_found", []))
	trophies_unlocked = _parse_string_array(d.get("trophies_unlocked", []))
	beacons_activated = _parse_string_array(d.get("beacons_activated", []))
	unlocked_combos = _parse_string_array(d.get("unlocked_combos", []))
	var hc: Variant = d.get("hits_by_char", {})
	hits_by_char = (hc as Dictionary).duplicate(true) if hc is Dictionary else {}
	equipped_accessories = _parse_string_array(d.get("equipped_accessories", []))
	wardrobe_boosts_enabled = bool(d.get("wardrobe_boosts_enabled", wardrobe_boosts_enabled))
	var saved_diff: String = str(d.get("ai_difficulty", ai_difficulty))
	if saved_diff in ["easy", "normal", "hard", "master"]:
		ai_difficulty = saved_diff

func _load_legacy_cfg(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	agent_tag = str(cfg.get_value("profile", "agent_tag", agent_tag))
	rank = str(cfg.get_value("profile", "rank", rank))
	karma_value = int(cfg.get_value("profile", "karma_value", karma_value))
	karma_label = str(cfg.get_value("profile", "karma_label", karma_label))
	prologue_completed = bool(cfg.get_value("profile", "prologue_completed", prologue_completed))
	max_combo = int(cfg.get_value("profile", "max_combo", max_combo))
	tournament_wins = int(cfg.get_value("profile", "tournament_wins", tournament_wins))
	combo_points = int(cfg.get_value("profile", "combo_points", combo_points))
	dossiers_found = _parse_string_array(cfg.get_value("profile", "dossiers_found", []))
	trophies_unlocked = _parse_string_array(cfg.get_value("profile", "trophies_unlocked", []))
	beacons_activated = _parse_string_array(cfg.get_value("profile", "beacons_activated", []))
	unlocked_combos = _parse_string_array(cfg.get_value("profile", "unlocked_combos", []))
	var hc: Variant = cfg.get_value("profile", "hits_by_char", {})
	hits_by_char = (hc as Dictionary).duplicate(true) if hc is Dictionary else {}

	bloom_enabled = bool(cfg.get_value("settings", "bloom_enabled", bloom_enabled))
	ssao_enabled = bool(cfg.get_value("settings", "ssao_enabled", ssao_enabled))
	ssil_enabled = bool(cfg.get_value("settings", "ssil_enabled", ssil_enabled))
	sdfgi_enabled = bool(cfg.get_value("settings", "sdfgi_enabled", sdfgi_enabled))
	volumetric_fog_enabled = bool(cfg.get_value("settings", "volumetric_fog_enabled", volumetric_fog_enabled))
	tonemap_mode = str(cfg.get_value("settings", "tonemap_mode", tonemap_mode))
	outline_enabled = bool(cfg.get_value("settings", "outline_enabled", outline_enabled))
	gore_enabled = bool(cfg.get_value("settings", "gore_enabled", gore_enabled))
	auto_camera = bool(cfg.get_value("settings", "auto_camera", true))
	tournament_cam_mode = int(cfg.get_value("settings", "tournament_cam_mode", tournament_cam_mode))
	input_preset = str(cfg.get_value("settings", "input_preset", input_preset))
	master_volume = float(cfg.get_value("settings", "master_volume", master_volume))
	music_volume = float(cfg.get_value("settings", "music_volume", music_volume))
	sfx_volume = float(cfg.get_value("settings", "sfx_volume", sfx_volume))

func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "save_version", SETTINGS_VERSION)

	cfg.set_value("video", "resolution_index", resolution_index)
	cfg.set_value("video", "window_mode", window_mode)
	cfg.set_value("video", "scaling_3d_mode", scaling_3d_mode)
	cfg.set_value("video", "scaling_3d_scale", scaling_3d_scale)
	cfg.set_value("video", "graphics_preset", graphics_preset)
	cfg.set_value("video", "vsync_enabled", vsync_enabled)
	cfg.set_value("video", "fps_cap", fps_cap)

	cfg.set_value("graphics", "bloom_enabled", bloom_enabled)
	cfg.set_value("graphics", "ssao_enabled", ssao_enabled)
	cfg.set_value("graphics", "ssil_enabled", ssil_enabled)
	cfg.set_value("graphics", "sdfgi_enabled", sdfgi_enabled)
	cfg.set_value("graphics", "volumetric_fog_enabled", volumetric_fog_enabled)
	cfg.set_value("graphics", "tonemap_mode", tonemap_mode)
	cfg.set_value("graphics", "outline_enabled", outline_enabled)
	cfg.set_value("graphics", "gore_enabled", gore_enabled)
	cfg.set_value("graphics", "auto_camera", auto_camera)
	cfg.set_value("graphics", "tournament_cam_mode", tournament_cam_mode)

	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "ambience_volume", ambience_volume)
	cfg.set_value("audio", "ui_volume", ui_volume)

	cfg.set_value("controls", "input_preset", input_preset)
	cfg.set_value("controls", "stick_deadzone", stick_deadzone)
	cfg.set_value("controls", "vibration_enabled", vibration_enabled)
	cfg.set_value("controls", "custom_bindings", custom_bindings)

	cfg.set_value("accessibility", "screen_shake_percent", screen_shake_percent)
	cfg.set_value("accessibility", "reduce_flash_enabled", reduce_flash_enabled)

	return _atomic_write_text(SETTINGS_PATH, cfg.encode_to_text())

func save_progress() -> Error:
	var data := {
		"save_version": SAVE_VERSION,
		"agent_tag": agent_tag,
		"rank": rank,
		"karma_value": karma_value,
		"karma_label": karma_label,
		"prologue_completed": prologue_completed,
		"max_combo": max_combo,
		"tournament_wins": tournament_wins,
		"combo_points": combo_points,
		"dossiers_found": dossiers_found,
		"trophies_unlocked": trophies_unlocked,
		"beacons_activated": beacons_activated,
		"unlocked_combos": unlocked_combos,
		"hits_by_char": hits_by_char,
		"equipped_accessories": equipped_accessories,
		"wardrobe_boosts_enabled": wardrobe_boosts_enabled,
		"ai_difficulty": ai_difficulty,
	}
	return _atomic_write_text(SAVE_DATA_PATH, JSON.stringify(data, "\t"))

func toggle_accessory(acc_id: String) -> bool:
	var target := acc_id.to_lower()
	if equipped_accessories.has(target):
		equipped_accessories.erase(target)
		save_progress()
		return false
	if equipped_accessories.size() >= 3:
		return false
	if GameDatabase.get_wardrobe_accessory(target).is_empty():
		return false
	equipped_accessories.append(target)
	save_progress()
	return true

func get_active_wardrobe_modifiers() -> Array[StatModifier]:
	var out: Array[StatModifier] = []
	if not wardrobe_boosts_enabled:
		return out
	for acc_id in equipped_accessories:
		out.append(StatModifier.make_wardrobe_accessory(acc_id))
	return out

func save_data() -> void:
	save_progress()
	save_settings()
	if has_node("/root/SteamManager"):
		get_node("/root/SteamManager").sync_cloud()

func apply_graphics_preset(preset: String) -> void:
	var p: String = preset.to_lower()
	match p:
		"low":
			graphics_preset = "low"
			bloom_enabled = true
			ssao_enabled = false
			ssil_enabled = false
			sdfgi_enabled = false
			volumetric_fog_enabled = false
			scaling_3d_mode = "fsr2"
			scaling_3d_scale = 0.75
		"medium":
			graphics_preset = "medium"
			bloom_enabled = true
			ssao_enabled = false
			ssil_enabled = false
			sdfgi_enabled = false
			volumetric_fog_enabled = false
			scaling_3d_mode = "fsr2"
			scaling_3d_scale = 1.0
			tonemap_mode = "agx"
		"ultra":
			graphics_preset = "ultra"
			bloom_enabled = true
			ssao_enabled = true
			ssil_enabled = true
			sdfgi_enabled = true
			volumetric_fog_enabled = true
			scaling_3d_mode = "fsr2"
			scaling_3d_scale = 1.0
		_:
			graphics_preset = "high"
			bloom_enabled = true
			ssao_enabled = true
			ssil_enabled = false
			sdfgi_enabled = false
			volumetric_fog_enabled = true
			scaling_3d_mode = "fsr2"
			scaling_3d_scale = 1.0
	apply_video_settings()
	settings_changed.emit()
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").emit_settings_applied(graphics_preset)

func apply_video_settings(vp: Viewport = null) -> void:
	Engine.max_fps = maxi(0, fps_cap)
	var target_vp: Viewport = vp
	if target_vp == null and is_inside_tree():
		target_vp = get_viewport()
	if target_vp != null:
		RenderPipeline2026.configure_viewport(target_vp)
	if DisplayServer.get_name() == "headless":
		return
	var res: Vector2i = VIDEO_RESOLUTIONS[clampi(resolution_index, 0, VIDEO_RESOLUTIONS.size() - 1)]
	match window_mode:
		"fullscreen":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(res)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)

func set_agent_tag(new_tag: String) -> void:
	var clean := new_tag.strip_edges().left(18)
	if clean.is_empty():
		return
	agent_tag = clean.to_upper()
	save_progress()
	profile_changed.emit()

func apply_karma_choice(delta: int, label: String) -> void:
	karma_value += delta
	karma_label = label
	prologue_completed = true
	rank = "LV. 1"
	add_combo_points(5)
	unlock_trophy("prologue_clear")
	save_progress()
	profile_changed.emit()

func register_combo(combo_count: int) -> void:
	if combo_count > max_combo:
		max_combo = combo_count
		add_combo_points(1)
		save_progress()
		profile_changed.emit()
	if combo_count >= 5:
		unlock_trophy("fatality_mokujin")

func add_combo_points(amount: int) -> void:
	if amount <= 0:
		return
	combo_points += amount
	combo_points_changed.emit(combo_points)
	save_progress()

func record_char_hit(char_id: String, points: int = 1) -> void:
	hits_by_char[char_id] = int(hits_by_char.get(char_id, 0)) + 1
	combo_points += points
	combo_points_changed.emit(combo_points)

func is_combo_unlocked(combo_id: String) -> bool:
	if combo_id.is_empty():
		return true
	if unlocked_combos.has(combo_id):
		return true
	var info := CombatDatabase.get_combo_info(combo_id)
	return bool(info.get("default_unlocked", false))

func unlock_combo(combo_id: String, spend_cost: bool = true) -> bool:
	if unlocked_combos.has(combo_id):
		return false
	var info := CombatDatabase.get_combo_info(combo_id)
	if info.is_empty():
		return false
	var cost := int(info.get("cost", 0))
	if spend_cost and combo_points < cost:
		return false
	if spend_cost:
		combo_points -= cost
		combo_points_changed.emit(combo_points)
	unlocked_combos.append(combo_id)
	save_progress()
	combo_unlocked.emit(combo_id)
	profile_changed.emit()
	return true

func record_tournament_win(fighter_id: String) -> void:
	tournament_wins += 1
	add_combo_points(4)
	unlock_trophy("tournament_win")
	if fighter_id == "sonny_sawjer":
		unlock_trophy("sonny_unleashed")
	save_progress()
	profile_changed.emit()

func unlock_beacon(beacon_id: String) -> bool:
	if beacons_activated.has(beacon_id):
		return false
	beacons_activated.append(beacon_id)
	add_combo_points(3)
	if beacons_activated.size() >= 3:
		unlock_trophy("beacons_online")
	save_progress()
	profile_changed.emit()
	return true

func unlock_dossier(dossier_id: String) -> bool:
	if dossiers_found.has(dossier_id):
		return false
	dossiers_found.append(dossier_id)
	add_combo_points(2)
	if dossiers_found.size() >= GameDatabase.DOSSIERS.size():
		unlock_trophy("all_dossiers")
	save_progress()
	dossier_unlocked.emit(dossier_id)
	profile_changed.emit()
	return true

func unlock_trophy(trophy_id: String) -> bool:
	if trophies_unlocked.has(trophy_id):
		return false
	trophies_unlocked.append(trophy_id)
	save_progress()
	trophy_unlocked.emit(trophy_id)
	profile_changed.emit()
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").emit_trophy_unlocked(trophy_id)
	if has_node("/root/SteamManager"):
		get_node("/root/SteamManager").unlock_achievement(trophy_id)
	return true

func set_setting(key: String, value: Variant) -> void:
	var need_video := false
	match key:
		"bloom_enabled": bloom_enabled = bool(value)
		"ssao_enabled": ssao_enabled = bool(value)
		"ssil_enabled": ssil_enabled = bool(value)
		"sdfgi_enabled": sdfgi_enabled = bool(value)
		"volumetric_fog_enabled": volumetric_fog_enabled = bool(value)
		"tonemap_mode": tonemap_mode = "aces" if str(value).to_lower() == "aces" else "agx"
		"outline_enabled": outline_enabled = bool(value)
		"gore_enabled": gore_enabled = bool(value)
		"auto_camera": auto_camera = bool(value)
		"tournament_cam_mode": tournament_cam_mode = int(value)
		"resolution_index":
			resolution_index = clampi(int(value), 0, VIDEO_RESOLUTIONS.size() - 1)
			need_video = true
		"window_mode":
			var wm := str(value).to_lower()
			window_mode = wm if (wm == "windowed" or wm == "borderless" or wm == "fullscreen") else "windowed"
			need_video = true
		"scaling_3d_mode":
			var sm := str(value).to_lower()
			scaling_3d_mode = sm if (sm == "bilinear" or sm == "fsr" or sm == "fsr2") else "fsr2"
			need_video = true
		"scaling_3d_scale":
			scaling_3d_scale = clampf(float(value), 0.5, 1.0)
			need_video = true
		"graphics_preset":
			apply_graphics_preset(str(value))
		"vsync_enabled":
			vsync_enabled = bool(value)
			need_video = true
		"fps_cap":
			fps_cap = maxi(0, int(value))
			need_video = true
		"master_volume": master_volume = clampf(float(value), 0.0, 1.0)
		"music_volume": music_volume = clampf(float(value), 0.0, 1.0)
		"sfx_volume": sfx_volume = clampf(float(value), 0.0, 1.0)
		"ambience_volume": ambience_volume = clampf(float(value), 0.0, 1.0)
		"ui_volume": ui_volume = clampf(float(value), 0.0, 1.0)
		"input_preset":
			input_preset = "keyboard_only" if str(value) == "keyboard_only" else "pc_primary"
			if has_node("/root/InputManager"):
				var im := get_node("/root/InputManager")
				if str(im.get("current_preset")) != input_preset:
					im.call("set_pc_preset", input_preset)
		"stick_deadzone":
			stick_deadzone = clampf(float(value), 0.10, 0.50)
			if has_node("/root/InputManager"):
				var im := get_node("/root/InputManager")
				if not is_equal_approx(float(im.get("stick_deadzone")), stick_deadzone):
					im.call("set_stick_deadzone", stick_deadzone)
		"vibration_enabled":
			vibration_enabled = bool(value)
			if has_node("/root/InputManager"):
				var im := get_node("/root/InputManager")
				im.set("vibration_enabled", vibration_enabled)
		"custom_bindings":
			if value is Dictionary:
				custom_bindings = (value as Dictionary).duplicate(true)
			else:
				custom_bindings = {}
		"screen_shake_percent":
			screen_shake_percent = clampf(float(value), 0.0, 1.0)
		"reduce_flash_enabled":
			reduce_flash_enabled = bool(value)
		_: return
	if need_video:
		apply_video_settings()
	save_settings()
	settings_changed.emit()
