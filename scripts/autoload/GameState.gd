extends Node

## Stato persistente del profilo Id|me, impostazioni moderne, punti combo e sblocchi.

signal settings_changed
signal profile_changed
signal dossier_unlocked(dossier_id: String)
signal trophy_unlocked(trophy_id: String)
signal combo_unlocked(combo_id: String)
signal combo_points_changed(points: int)

const SAVE_PATH := "user://save_profile.cfg"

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

# Configurazione scontro pendente per Antico Torneo Shadow Slug
var pending_match: Dictionary = {
	"player_id": "nastysean",
	"form_id": "",
	"opponent_id": "vecchio_mihay",
	"arena_id": "owl_cave_arena",
}

# Impostazioni grafiche moderne (Forward+ PBR 2026) & audio
var bloom_enabled: bool = true
var ssao_enabled: bool = true
var ssil_enabled: bool = true
var sdfgi_enabled: bool = true
var volumetric_fog_enabled: bool = true
var tonemap_mode: String = "agx"
var outline_enabled: bool = true
var gore_enabled: bool = true
var auto_camera: bool = true
var tournament_cam_mode: int = 0
var input_preset: String = "pc_primary"
var master_volume: float = 0.85
var music_volume: float = 0.55
var sfx_volume: float = 0.85
var dev_overlay: DevOverlay = null

func _ready() -> void:
	load_data()
	if DevOverlay.is_dev_build():
		call_deferred("_attach_dev_overlay")

func _attach_dev_overlay() -> void:
	if dev_overlay != null or get_node_or_null("DevOverlay") != null:
		return
	dev_overlay = DevOverlay.new()
	add_child(dev_overlay)

func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	agent_tag = str(cfg.get_value("profile", "agent_tag", agent_tag))
	rank = str(cfg.get_value("profile", "rank", rank))
	karma_value = int(cfg.get_value("profile", "karma_value", karma_value))
	karma_label = str(cfg.get_value("profile", "karma_label", karma_label))
	prologue_completed = bool(cfg.get_value("profile", "prologue_completed", prologue_completed))
	max_combo = int(cfg.get_value("profile", "max_combo", max_combo))
	tournament_wins = int(cfg.get_value("profile", "tournament_wins", tournament_wins))
	combo_points = int(cfg.get_value("profile", "combo_points", combo_points))
	var d_arr = cfg.get_value("profile", "dossiers_found", [])
	dossiers_found.clear()
	for x in d_arr:
		dossiers_found.append(str(x))
	var t_arr = cfg.get_value("profile", "trophies_unlocked", [])
	trophies_unlocked.clear()
	for x in t_arr:
		trophies_unlocked.append(str(x))
	var b_arr = cfg.get_value("profile", "beacons_activated", [])
	beacons_activated.clear()
	for x in b_arr:
		beacons_activated.append(str(x))
	var c_arr = cfg.get_value("profile", "unlocked_combos", [])
	unlocked_combos.clear()
	for x in c_arr:
		unlocked_combos.append(str(x))
	var hc = cfg.get_value("profile", "hits_by_char", {})
	if hc is Dictionary:
		hits_by_char = hc.duplicate(true)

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

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "agent_tag", agent_tag)
	cfg.set_value("profile", "rank", rank)
	cfg.set_value("profile", "karma_value", karma_value)
	cfg.set_value("profile", "karma_label", karma_label)
	cfg.set_value("profile", "prologue_completed", prologue_completed)
	cfg.set_value("profile", "max_combo", max_combo)
	cfg.set_value("profile", "tournament_wins", tournament_wins)
	cfg.set_value("profile", "combo_points", combo_points)
	cfg.set_value("profile", "dossiers_found", dossiers_found)
	cfg.set_value("profile", "trophies_unlocked", trophies_unlocked)
	cfg.set_value("profile", "beacons_activated", beacons_activated)
	cfg.set_value("profile", "unlocked_combos", unlocked_combos)
	cfg.set_value("profile", "hits_by_char", hits_by_char)

	cfg.set_value("settings", "bloom_enabled", bloom_enabled)
	cfg.set_value("settings", "ssao_enabled", ssao_enabled)
	cfg.set_value("settings", "ssil_enabled", ssil_enabled)
	cfg.set_value("settings", "sdfgi_enabled", sdfgi_enabled)
	cfg.set_value("settings", "volumetric_fog_enabled", volumetric_fog_enabled)
	cfg.set_value("settings", "tonemap_mode", tonemap_mode)
	cfg.set_value("settings", "outline_enabled", outline_enabled)
	cfg.set_value("settings", "gore_enabled", gore_enabled)
	cfg.set_value("settings", "auto_camera", auto_camera)
	cfg.set_value("settings", "tournament_cam_mode", tournament_cam_mode)
	cfg.set_value("settings", "input_preset", input_preset)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "sfx_volume", sfx_volume)
	cfg.save(SAVE_PATH)

	if has_node("/root/SteamManager"):
		get_node("/root/SteamManager").sync_cloud()

func set_agent_tag(new_tag: String) -> void:
	var clean := new_tag.strip_edges().left(18)
	if clean.is_empty():
		return
	agent_tag = clean.to_upper()
	save_data()
	profile_changed.emit()

func apply_karma_choice(delta: int, label: String) -> void:
	karma_value += delta
	karma_label = label
	prologue_completed = true
	rank = "LV. 1"
	add_combo_points(5)
	unlock_trophy("prologue_clear")
	save_data()
	profile_changed.emit()

func register_combo(combo_count: int) -> void:
	if combo_count > max_combo:
		max_combo = combo_count
		add_combo_points(1)
		save_data()
		profile_changed.emit()
	if combo_count >= 5:
		unlock_trophy("fatality_mokujin")

func add_combo_points(amount: int) -> void:
	if amount <= 0:
		return
	combo_points += amount
	combo_points_changed.emit(combo_points)
	save_data()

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
	save_data()
	combo_unlocked.emit(combo_id)
	profile_changed.emit()
	return true

func record_tournament_win(fighter_id: String) -> void:
	tournament_wins += 1
	add_combo_points(4)
	unlock_trophy("tournament_win")
	if fighter_id == "sonny_sawjer":
		unlock_trophy("sonny_unleashed")
	save_data()
	profile_changed.emit()

func unlock_beacon(beacon_id: String) -> bool:
	if beacons_activated.has(beacon_id):
		return false
	beacons_activated.append(beacon_id)
	add_combo_points(3)
	if beacons_activated.size() >= 3:
		unlock_trophy("beacons_online")
	save_data()
	profile_changed.emit()
	return true

func unlock_dossier(dossier_id: String) -> bool:
	if dossiers_found.has(dossier_id):
		return false
	dossiers_found.append(dossier_id)
	add_combo_points(2)
	if dossiers_found.size() >= GameDatabase.DOSSIERS.size():
		unlock_trophy("all_dossiers")
	save_data()
	dossier_unlocked.emit(dossier_id)
	profile_changed.emit()
	return true

func unlock_trophy(trophy_id: String) -> bool:
	if trophies_unlocked.has(trophy_id):
		return false
	trophies_unlocked.append(trophy_id)
	save_data()
	trophy_unlocked.emit(trophy_id)
	profile_changed.emit()
	if has_node("/root/SteamManager"):
		get_node("/root/SteamManager").unlock_achievement(trophy_id)
	return true

func set_setting(key: String, value: Variant) -> void:
	match key:
		"bloom_enabled": bloom_enabled = bool(value)
		"ssao_enabled": ssao_enabled = bool(value)
		"volumetric_fog_enabled": volumetric_fog_enabled = bool(value)
		"outline_enabled": outline_enabled = bool(value)
		"gore_enabled": gore_enabled = bool(value)
		"auto_camera": auto_camera = bool(value)
		"tournament_cam_mode": tournament_cam_mode = int(value)
		"input_preset":
			input_preset = "keyboard_only" if str(value) == "keyboard_only" else "pc_primary"
			if has_node("/root/InputManager"):
				var im := get_node("/root/InputManager")
				if str(im.get("current_preset")) != input_preset:
					im.call("set_pc_preset", input_preset)
		"master_volume": master_volume = clampf(float(value), 0.0, 1.0)
		"music_volume": music_volume = clampf(float(value), 0.0, 1.0)
		"sfx_volume": sfx_volume = clampf(float(value), 0.0, 1.0)
		_: return
	save_data()
	settings_changed.emit()
