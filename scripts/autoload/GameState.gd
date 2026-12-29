extends Node

## Stato persistente del profilo Id|me, impostazioni complete (Video/Audio/Controlli/Accessibilità),
## punti combo e sblocchi. Alpha 0.4: profili multipli in user://profiles/<slug_uid>/save_data.json
## con scrittura atomica (.tmp + flush + .bak) e settings separati in user://settings.cfg.

signal settings_changed
signal locale_changed(new_locale: String)
signal profile_changed
signal profile_switched(new_slug_uid: String)
signal hub_fighter_changed(fighter_id: String)
signal dossier_unlocked(dossier_id: String)
signal trophy_unlocked(trophy_id: String)
signal combo_unlocked(combo_id: String)
signal combo_points_changed(points: int)
signal save_recovery_resolved(choice: String)

const SETTINGS_PATH := "user://settings.cfg"
const SAVE_DATA_PATH := "user://save_data.json"
const LEGACY_SAVE_PATH := "user://save_profile.cfg"
const ACTIVE_PROFILE_CFG_PATH := "user://active_profile.cfg"
const PROFILES_DIR := "user://profiles"
const QA_SANDBOX_PREFIX := "user://live_qa_sandbox/"
const SETTINGS_VERSION := 3
const SAVE_VERSION := 3
const MAX_MATCH_HISTORY: int = 50
const MAX_AUTO_REPLAYS: int = 20
const REPLAYS_SUBDIR := "replays"
const DIRTY_FLUSH_DEBOUNCE_SEC: float = 1.0
const UI_TEXT_SCALE_MIN: float = 1.0
const UI_TEXT_SCALE_MAX: float = 2.0
const UI_TEXT_SCALE_STEP: float = 0.05
const CAPTION_SCALE_MIN: float = 0.75
const CAPTION_SCALE_MAX: float = 2.0
const CAPTION_SCALE_STEP: float = 0.05
const TOAST_MIN_DURATION: float = 3.5
const BANNER_MIN_DURATION: float = 2.0
const EXTENDED_NOTIFICATION_MULTIPLIER: float = 2.0

const OFFICIAL_HUB_FIGHTERS: Array[String] = [
	"nastysean",
	"sonny_sawjer",
	"sansqlv",
	"sansqlv_awakened",
	"aledez",
	"dazz",
	"manuelito",
]

const AGENT_AVATARS: Array[Dictionary] = [
	{"id": "fbi_shield", "label": "FBI Shield", "glyph": "[FBI]", "color": "#38b6ff"},
	{"id": "slug_sigil", "label": "Slug Sigil", "glyph": "[SLG]", "color": "#34d97b"},
	{"id": "red_owl", "label": "Red Owl", "glyph": "[OWL]", "color": "#ff3b5c"},
	{"id": "crt_eye", "label": "CRT Eye", "glyph": "[CRT]", "color": "#ffbe3b"},
	{"id": "biohazard_seal", "label": "Bunker Seal", "glyph": "[BNK]", "color": "#ff8844"},
	{"id": "shadow_star", "label": "Shadow Star", "glyph": "[SHD]", "color": "#b47cff"},
]

const RANK_THRESHOLDS: Array[Dictionary] = [
	{"min_score": 245, "label": "RANK_LV_10"},
	{"min_score": 190, "label": "RANK_LV_9"},
	{"min_score": 145, "label": "RANK_LV_8"},
	{"min_score": 110, "label": "RANK_LV_7"},
	{"min_score": 82, "label": "RANK_LV_6"},
	{"min_score": 58, "label": "RANK_LV_5"},
	{"min_score": 38, "label": "RANK_LV_4"},
	{"min_score": 22, "label": "RANK_LV_3"},
	{"min_score": 10, "label": "RANK_LV_2"},
	{"min_score": 0, "label": "RANK_LV_1"},
]

const SUPPORTED_LOCALES: Array[String] = ["en", "it"]
const LOCALE_OPTIONS: Array[Dictionary] = [
	{"id": "en", "label": "English"},
	{"id": "it", "label": "Italiano"},
]

const VIDEO_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
const FPS_CAP_OPTIONS: Array[int] = [0, 30, 60, 120, 144]

# Profilo Id|me (Alpha 0.4 + retrocompatibilità Beta 1.01 / Alpha 0.1-0.3)
var slug_uid: String = ""
var agent_tag: String = "AGENT-00"
var agent_avatar: String = "fbi_shield"
var hub_fighter_id: String = "nastysean"
var registered_at_utc: String = ""
var last_updated_utc: String = ""
var profile_registered: bool = false
var is_guest_session: bool = false
var auto_login_banner_pending: bool = false
var cloud_provider: String = "local_only"
var last_checksum_sha256: String = ""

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

# Telemetria Investigatore (Alpha 0.4)
var matches_played: int = 0
var matches_won: int = 0
var tournament_wins_by_bracket: Dictionary = {"4": 0, "8": 0, "12": 0, "16": 0}
var fighter_usage: Dictionary = {}
var fighter_records: Dictionary = {}
var match_history: Array[Dictionary] = []
var max_combo_damage: int = 0
var jankie_links_total: int = 0
var substitutions_total: int = 0
var bunker_files_examined: Array[String] = []
var training_combos_certified: Array[String] = []
var evidence_collected: Array[String] = []
var combo_trials_completed: Dictionary = {}
var tutorial_completed: bool = false
var tutorial_lessons_completed: Array[String] = []
var pending_dossier_state: Dictionary = {}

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
var ai_difficulty: String = "normal"  # easy | normal | hard | master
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
var window_mode: String = "windowed"  # windowed | borderless | fullscreen
var scaling_3d_mode: String = "fsr2"  # bilinear | fsr | fsr2
var scaling_3d_scale: float = 1.0
var graphics_preset: String = "medium"  # low | medium | high | ultra
var vsync_enabled: bool = true
var fps_cap: int = 0

# Audio 6 bus (v1.4+)
var master_volume: float = 0.85
var music_volume: float = 0.55
var sfx_volume: float = 0.85
var voice_volume: float = 0.90
var ambience_volume: float = 0.70
var ui_volume: float = 0.80
var music_muted: bool = false
var autoplay_title_music: bool = true

# Controlli (v1.4)
var input_preset: String = "pc_primary"
var stick_deadzone: float = 0.25
var vibration_enabled: bool = true
var custom_bindings: Dictionary = {}

# Localizzazione (TranslationServer + gettext PO)
var locale: String = "en"
var locale_is_auto: bool = true

# Accessibilità (v1.4)
var screen_shake_percent: float = 1.0
var reduce_flash_enabled: bool = false
var high_contrast_enabled: bool = false
var ui_text_scale: float = 1.0
var captions_enabled: bool = false
var sfx_captions_enabled: bool = true
var caption_scale: float = 1.0
var extended_notification_duration_enabled: bool = false

var save_recovery_pending: bool = false
var pending_save_recovery: Dictionary = {}
var last_quarantined_files: Array[String] = []
var last_recovery_context: Dictionary = {}

var _qa_sandbox: bool = false
var _progress_dirty: bool = false
var _combat_active: bool = false
var _dirty_flush_timer: Timer = null
var _save_io_mutex: Mutex = Mutex.new()
var _pending_save_task_id: int = -1
var _progress_disk_writes: int = 0
var _pending_recovery_uid: String = ""
var _pending_recovery_is_legacy: bool = false
var _pending_failed_profile_args: Dictionary = {}


func _p_settings() -> String:
	return (QA_SANDBOX_PREFIX + "settings.cfg") if _qa_sandbox else SETTINGS_PATH


func _p_active_profile() -> String:
	return (QA_SANDBOX_PREFIX + "active_profile.cfg") if _qa_sandbox else ACTIVE_PROFILE_CFG_PATH


func _p_profiles_dir() -> String:
	return (QA_SANDBOX_PREFIX + "profiles") if _qa_sandbox else PROFILES_DIR


func _p_save_data() -> String:
	return (QA_SANDBOX_PREFIX + "save_data.json") if _qa_sandbox else SAVE_DATA_PATH


func _ready() -> void:
	var dev_tools_enabled: bool = BuildCapabilities.are_dev_tools_enabled()
	if dev_tools_enabled:
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--live-qa"):
				_qa_sandbox = true
				break
	_dirty_flush_timer = Timer.new()
	_dirty_flush_timer.name = "DirtyFlushTimer"
	_dirty_flush_timer.one_shot = true
	_dirty_flush_timer.wait_time = DIRTY_FLUSH_DEBOUNCE_SEC
	_dirty_flush_timer.timeout.connect(_on_dirty_flush_timeout)
	add_child(_dirty_flush_timer)
	load_data()
	_connect_event_bus()
	PerfLogger.init_session()
	call_deferred("apply_video_settings")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		flush_progress_if_dirty(false)


func _on_dirty_flush_timeout() -> void:
	if _combat_active:
		return
	flush_progress_if_dirty(true)


func is_progress_dirty() -> bool:
	return _progress_dirty


func is_combat_active() -> bool:
	return _combat_active


func set_combat_active(active: bool) -> void:
	_combat_active = active
	if _combat_active and _dirty_flush_timer != null and is_instance_valid(_dirty_flush_timer):
		_dirty_flush_timer.stop()


func get_progress_disk_write_count() -> int:
	return _progress_disk_writes


func mark_progress_dirty() -> void:
	if is_guest_session:
		return
	_progress_dirty = true
	if not _combat_active and _dirty_flush_timer != null and is_instance_valid(_dirty_flush_timer) and is_inside_tree():
		_dirty_flush_timer.start(DIRTY_FLUSH_DEBOUNCE_SEC)


func wait_for_pending_progress_write() -> void:
	if _pending_save_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_pending_save_task_id)
		_pending_save_task_id = -1


func flush_progress_if_dirty(allow_async: bool = true) -> Error:
	if _dirty_flush_timer != null and is_instance_valid(_dirty_flush_timer):
		_dirty_flush_timer.stop()
	if not _progress_dirty:
		if not allow_async:
			wait_for_pending_progress_write()
		return OK
	return save_progress(allow_async)


func _connect_event_bus() -> void:
	if not has_node("/root/EventBus"):
		return
	if not EventBus.jankie_link_started.is_connected(_on_eventbus_jankie_link_started):
		EventBus.jankie_link_started.connect(_on_eventbus_jankie_link_started)
	if not EventBus.substitution_triggered.is_connected(_on_eventbus_substitution_triggered):
		EventBus.substitution_triggered.connect(_on_eventbus_substitution_triggered)
	if not EventBus.match_finished.is_connected(_on_eventbus_match_finished):
		EventBus.match_finished.connect(_on_eventbus_match_finished)


func _on_eventbus_jankie_link_started(_attacker_id: String, _victim_id: String) -> void:
	jankie_links_total += 1
	mark_progress_dirty()


func _on_eventbus_substitution_triggered(_actor_id: String, _player_slot: int) -> void:
	substitutions_total += 1
	mark_progress_dirty()


func _on_eventbus_match_finished(
	winner_id: String,
	loser_id: String,
	mode: String,
	p1_won: bool,
	p1_rounds: int,
	p2_rounds: int,
	details: Dictionary = {}
) -> void:
	set_combat_active(false)
	var mode_clean: String = mode.strip_edges().to_lower()
	if mode_clean.is_empty():
		mode_clean = "match"
	if mode_clean == "training" or mode_clean == "replay":
		return
	matches_played += 1
	if p1_won:
		matches_won += 1
	var p1_id: String = str(details.get("player_id", winner_id if p1_won else loser_id)).strip_edges().to_lower()
	var p2_id: String = str(details.get("opponent_id", loser_id if p1_won else winner_id)).strip_edges().to_lower()
	if not p1_id.is_empty():
		fighter_usage[p1_id] = int(fighter_usage.get(p1_id, 0)) + 1
	if not is_guest_session:
		_record_match_telemetry(
			p1_id, p2_id, mode_clean, p1_won, p1_rounds, p2_rounds, details
		)
	compute_investigator_rank()
	mark_progress_dirty()
	flush_progress_if_dirty(true)
	profile_changed.emit()


func _record_match_telemetry(
	p1_id: String,
	p2_id: String,
	mode_clean: String,
	p1_won: bool,
	p1_rounds: int,
	p2_rounds: int,
	details: Dictionary = {}
) -> void:
	if is_guest_session or mode_clean == "training" or mode_clean == "replay":
		return
	var p1_max_combo: int = maxi(0, int(details.get("p1_max_combo", 0)))
	var p2_max_combo: int = maxi(0, int(details.get("p2_max_combo", 0)))
	var p1_dmg: int = maxi(0, int(details.get("p1_damage_dealt", 0)))
	var p2_dmg: int = maxi(0, int(details.get("p2_damage_dealt", 0)))
	var duration_sec: int = maxi(0, int(details.get("duration_sec", 0)))
	var default_best_of: int = maxi(1, maxi(p1_rounds, p2_rounds) * 2 - 1)
	var best_of: int = maxi(1, int(details.get("best_of", default_best_of)))
	var p2_is_local: bool = bool(details.get("p2_is_local", false))
	var arena_id: String = str(details.get("arena_id", str(pending_match.get("arena_id", "")))).strip_edges().to_lower()
	var ts_utc: String = str(details.get("timestamp_utc", "")).strip_edges()
	if ts_utc.is_empty():
		ts_utc = _utc_now_iso()
	var match_id: String = str(details.get("match_id", "")).strip_edges()
	if match_id.is_empty():
		match_id = generate_match_id()
	var replay_file: String = _sanitize_replay_filename(str(details.get("replay_file", "")))
	var build_ver: String = str(details.get("build_version", "")).strip_edges()
	if build_ver.is_empty():
		build_ver = get_build_version()
	var is_fav: bool = bool(details.get("is_favorite", false))
	var form_id: String = str(details.get("form_id", "")).strip_edges().to_lower()
	var opp_form_id: String = str(details.get("opponent_form_id", "")).strip_edges().to_lower()

	if not p1_id.is_empty():
		var rec_v: Variant = fighter_records.get(p1_id, {})
		var rec: Dictionary = (rec_v as Dictionary).duplicate(true) if rec_v is Dictionary else {}
		rec["played"] = maxi(0, int(rec.get("played", 0))) + 1
		rec["won"] = maxi(0, int(rec.get("won", 0))) + (1 if p1_won else 0)
		rec["lost"] = maxi(0, int(rec.get("lost", 0))) + (0 if p1_won else 1)
		rec["max_combo"] = maxi(maxi(0, int(rec.get("max_combo", 0))), p1_max_combo)
		rec["max_damage_dealt"] = maxi(maxi(0, int(rec.get("max_damage_dealt", 0))), p1_dmg)
		fighter_records[p1_id] = rec

	var entry: Dictionary = {
		"match_id": match_id,
		"replay_file": replay_file,
		"build_version": build_ver,
		"is_favorite": is_fav,
		"player_id": p1_id,
		"form_id": form_id,
		"opponent_id": p2_id,
		"opponent_form_id": opp_form_id,
		"mode": mode_clean,
		"p2_is_local": p2_is_local,
		"best_of": best_of,
		"p1_won": p1_won,
		"p1_rounds": maxi(0, p1_rounds),
		"p2_rounds": maxi(0, p2_rounds),
		"p1_max_combo": p1_max_combo,
		"p2_max_combo": p2_max_combo,
		"p1_damage_dealt": p1_dmg,
		"p2_damage_dealt": p2_dmg,
		"duration_sec": duration_sec,
		"arena_id": arena_id,
		"timestamp_utc": ts_utc,
	}
	match_history.append(entry)
	while match_history.size() > MAX_MATCH_HISTORY:
		var evict_idx: int = -1
		for idx: int in range(match_history.size()):
			if not bool(match_history[idx].get("is_favorite", false)):
				evict_idx = idx
				break
		if evict_idx < 0:
			evict_idx = 0
		match_history.remove_at(evict_idx)
	if not replay_file.is_empty():
		prune_auto_saved_replays()


func _utc_now_iso() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"


func _ensure_parent_dir(target_path: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(target_path).get_base_dir()
	if not abs_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(abs_dir)


func _atomic_write_text(target_path: String, text: String) -> Error:
	_ensure_parent_dir(target_path)
	var tmp_path: String = target_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		var open_err: Error = FileAccess.get_open_error()
		return open_err if open_err != OK else ERR_FILE_CANT_WRITE
	f.store_string(text)
	f.flush()
	f.close()
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_target: String = ProjectSettings.globalize_path(target_path)
	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK:
		if FileAccess.file_exists(target_path):
			DirAccess.remove_absolute(abs_target)
		err = DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK and FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(abs_tmp)
	return err


func _atomic_write_text_with_backup(target_path: String, text: String) -> Error:
	_ensure_parent_dir(target_path)
	var tmp_path: String = target_path + ".tmp"
	var bak_path: String = target_path + ".bak"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		var open_err: Error = FileAccess.get_open_error()
		return open_err if open_err != OK else ERR_FILE_CANT_WRITE
	f.store_string(text)
	f.flush()
	f.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_target: String = ProjectSettings.globalize_path(target_path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)

	if FileAccess.file_exists(target_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(abs_bak)
		DirAccess.rename_absolute(abs_target, abs_bak)

	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK:
		if FileAccess.file_exists(target_path):
			DirAccess.remove_absolute(abs_target)
		err = DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(abs_tmp)
		return err

	if not FileAccess.file_exists(bak_path):
		var bf: FileAccess = FileAccess.open(bak_path, FileAccess.WRITE)
		if bf != null:
			bf.store_string(text)
			bf.flush()
			bf.close()
	return OK


func _normalize_json_for_checksum(v: Variant) -> Variant:
	if v is Dictionary:
		var out_d: Dictionary = {}
		var src_d: Dictionary = v as Dictionary
		for k: Variant in src_d.keys():
			out_d[k] = _normalize_json_for_checksum(src_d[k])
		return out_d
	if v is Array:
		var out_a: Array = []
		for item: Variant in v as Array:
			out_a.append(_normalize_json_for_checksum(item))
		return out_a
	if v is float:
		var fv: float = float(v)
		if is_finite(fv) and absf(fv) <= 9007199254740991.0 and fv == floor(fv):
			return int(fv)
	return v


func _verify_profile_checksum(d: Dictionary) -> bool:
	if not d.has("last_checksum_sha256"):
		return true
	var expected: String = str(d.get("last_checksum_sha256", "")).strip_edges().to_lower()
	if expected.is_empty():
		return true
	var copy: Dictionary = d.duplicate(true)
	copy.erase("last_checksum_sha256")
	copy.erase("cloud_sync_meta")
	var normalized: Variant = _normalize_json_for_checksum(copy)
	var computed_norm: String = JSON.stringify(normalized).sha256_text().to_lower()
	if computed_norm == expected:
		return true
	var computed_raw: String = JSON.stringify(copy).sha256_text().to_lower()
	return computed_raw == expected


func _try_parse_profile_json_detailed(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {"ok": false, "data": {}, "reason": "missing"}
	var f: FileAccess = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {"ok": false, "data": {}, "reason": "read_error"}
	var txt: String = f.get_as_text()
	f.close()
	if txt.strip_edges().is_empty():
		return {"ok": false, "data": {}, "reason": "parse_error"}
	var parser := JSON.new()
	if parser.parse(txt) != OK:
		return {"ok": false, "data": {}, "reason": "parse_error"}
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return {"ok": false, "data": {}, "reason": "parse_error"}
	var d: Dictionary = parsed as Dictionary
	if d.is_empty():
		return {"ok": false, "data": {}, "reason": "parse_error"}
	if not d.has("agent_tag") and not d.has("save_version"):
		return {"ok": false, "data": {}, "reason": "invalid_schema"}
	if not _verify_profile_checksum(d):
		return {"ok": false, "data": {}, "reason": "checksum_mismatch"}
	return {"ok": true, "data": d, "reason": "ok"}


func _try_parse_profile_json(p: String) -> Dictionary:
	var res: Dictionary = _try_parse_profile_json_detailed(p)
	if bool(res.get("ok", false)):
		var data_v: Variant = res.get("data", {})
		return (data_v as Dictionary) if data_v is Dictionary else {}
	return {}


func _read_profile_json_with_status(path: String) -> Dictionary:
	var bak_path: String = path + ".bak"
	var primary_exists: bool = FileAccess.file_exists(path)
	var bak_exists: bool = FileAccess.file_exists(bak_path)

	var primary_res: Dictionary = _try_parse_profile_json_detailed(path)
	if bool(primary_res.get("ok", false)):
		return {
			"status": "ok",
			"data": primary_res.get("data", {}),
			"corrupted_files": [],
			"reason": "ok",
			"file_path": path
		}

	var primary_reason: String = str(primary_res.get("reason", "parse_error"))
	var recovered_res: Dictionary = _try_parse_profile_json_detailed(bak_path)
	if bool(recovered_res.get("ok", false)):
		var bf: FileAccess = FileAccess.open(bak_path, FileAccess.READ)
		if bf != null:
			var bak_text: String = bf.get_as_text()
			bf.close()
			_atomic_write_text(path, bak_text)
		return {
			"status": "recovered_bak",
			"data": recovered_res.get("data", {}),
			"corrupted_files": [],
			"reason": primary_reason,
			"file_path": path,
		}

	if not primary_exists and not bak_exists:
		return {"status": "missing", "data": {}, "corrupted_files": [], "reason": "missing", "file_path": path}

	var damaged: Array[String] = []
	if primary_exists:
		damaged.append(path)
	if bak_exists:
		damaged.append(bak_path)
	var bak_reason: String = str(recovered_res.get("reason", "parse_error"))
	var fail_reason: String = (
		"checksum_mismatch"
		if (primary_reason == "checksum_mismatch" or bak_reason == "checksum_mismatch")
		else primary_reason
	)
	return {
		"status": "corrupted",
		"data": {},
		"corrupted_files": damaged,
		"reason": fail_reason,
		"file_path": path,
	}


func _read_json_dict_with_bak_recovery(path: String) -> Dictionary:
	var res: Dictionary = _read_profile_json_with_status(path)
	var data_v: Variant = res.get("data", {})
	return (data_v as Dictionary) if data_v is Dictionary else {}


func _quarantine_corrupted_files(paths: Array[String]) -> Array[String]:
	var moved: Array[String] = []
	if paths.is_empty():
		return moved
	var stamp: String = _utc_now_iso().replace(":", "-").replace("T", "_")
	for src_path: String in paths:
		if not FileAccess.file_exists(src_path):
			continue
		var abs_src: String = ProjectSettings.globalize_path(src_path)
		var base_dir: String = abs_src.get_base_dir()
		var file_name: String = abs_src.get_file()
		var quarantine_dir: String = "%s/quarantine_%s" % [base_dir, stamp]
		DirAccess.make_dir_recursive_absolute(quarantine_dir)
		var dst_abs: String = "%s/%s.quarantine_%s" % [quarantine_dir, file_name, stamp]
		var err: Error = DirAccess.rename_absolute(abs_src, dst_abs)
		if err != OK:
			var rf: FileAccess = FileAccess.open(src_path, FileAccess.READ)
			if rf != null:
				var raw_bytes: PackedByteArray = rf.get_buffer(rf.get_length())
				rf.close()
				var wf: FileAccess = FileAccess.open(dst_abs, FileAccess.WRITE)
				if wf != null:
					wf.store_buffer(raw_bytes)
					wf.flush()
					wf.close()
					DirAccess.remove_absolute(abs_src)
					err = OK
		if err == OK:
			moved.append(dst_abs)
		else:
			printerr("[GameState] Impossibile spostare file corrotto in quarantena: ", src_path)
	return moved


func _emit_save_load_failed(reason: String, details: Dictionary) -> void:
	printerr("[GameState] Errore caricamento salvataggio (%s): %s" % [reason, str(details)])
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").call("emit_save_load_failed", reason, details)


func _emit_save_write_failed(scope: String, err: Error, extra: Dictionary = {}) -> void:
	var reason: String = "permission_denied" if err == ERR_UNAUTHORIZED else "write_failed"
	var details: Dictionary = extra.duplicate(true)
	details["error_code"] = int(err)
	printerr("[GameState] Errore scrittura salvataggio [%s] (code=%d)" % [scope, int(err)])
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").call("emit_save_write_failed", scope, reason, details)


func _parse_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for x in raw:
			out.append(str(x))
	return out


func _sanitize_hub_fighter(fighter_id: String) -> String:
	var clean: String = fighter_id.strip_edges().to_lower()
	if OFFICIAL_HUB_FIGHTERS.has(clean):
		return clean
	return "nastysean"


func _sanitize_avatar_id(avatar_id: String) -> String:
	var clean: String = avatar_id.strip_edges().to_lower()
	for entry: Dictionary in AGENT_AVATARS:
		if str(entry.get("id", "")) == clean:
			return clean
	return "fbi_shield"


func _normalize_bracket_dict(raw: Variant) -> Dictionary:
	var out: Dictionary = {"4": 0, "8": 0, "12": 0, "16": 0}
	if raw is Dictionary:
		var src: Dictionary = raw as Dictionary
		for key_var in src.keys():
			var k: String = str(key_var)
			out[k] = int(src[key_var])
	return out


func _normalize_combo_trials(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (raw is Dictionary):
		return out
	var src: Dictionary = raw as Dictionary
	for fid_v: Variant in src.keys():
		var fid: String = str(fid_v).strip_edges().to_lower()
		if fid.is_empty():
			continue
		var val: Variant = src[fid_v]
		if val is Array:
			var arr: Array[String] = []
			for item: Variant in val as Array:
				var entry: String = str(item).strip_edges()
				if not entry.is_empty() and not arr.has(entry):
					arr.append(entry)
			out[fid] = arr
	return out


func _normalize_match_entry(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var src: Dictionary = raw as Dictionary
	var player_id: String = str(src.get("player_id", "")).strip_edges().to_lower()
	var opponent_id: String = str(src.get("opponent_id", "")).strip_edges().to_lower()
	var mode_clean: String = str(src.get("mode", "match")).strip_edges().to_lower()
	if mode_clean.is_empty():
		mode_clean = "match"
	return {
		"match_id": str(src.get("match_id", "")).strip_edges(),
		"replay_file": _sanitize_replay_filename(str(src.get("replay_file", ""))),
		"build_version": str(src.get("build_version", "")).strip_edges(),
		"is_favorite": bool(src.get("is_favorite", false)),
		"player_id": player_id,
		"form_id": str(src.get("form_id", "")).strip_edges().to_lower(),
		"opponent_id": opponent_id,
		"opponent_form_id": str(src.get("opponent_form_id", "")).strip_edges().to_lower(),
		"mode": mode_clean,
		"p2_is_local": bool(src.get("p2_is_local", false)),
		"best_of": maxi(1, int(src.get("best_of", 3))),
		"p1_won": bool(src.get("p1_won", false)),
		"p1_rounds": maxi(0, int(src.get("p1_rounds", 0))),
		"p2_rounds": maxi(0, int(src.get("p2_rounds", 0))),
		"p1_max_combo": maxi(0, int(src.get("p1_max_combo", 0))),
		"p2_max_combo": maxi(0, int(src.get("p2_max_combo", 0))),
		"p1_damage_dealt": maxi(0, int(src.get("p1_damage_dealt", 0))),
		"p2_damage_dealt": maxi(0, int(src.get("p2_damage_dealt", 0))),
		"duration_sec": maxi(0, int(src.get("duration_sec", 0))),
		"arena_id": str(src.get("arena_id", "")).strip_edges().to_lower(),
		"timestamp_utc": str(src.get("timestamp_utc", "")).strip_edges(),
	}


func _normalize_match_history(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not (raw is Array):
		return out
	for item: Variant in raw as Array:
		var entry: Dictionary = _normalize_match_entry(item)
		if not entry.is_empty():
			out.append(entry)
	while out.size() > MAX_MATCH_HISTORY:
		out.remove_at(0)
	return out


func _normalize_fighter_records(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (raw is Dictionary):
		return out
	var src: Dictionary = raw as Dictionary
	for fid_v: Variant in src.keys():
		var fid: String = str(fid_v).strip_edges().to_lower()
		if fid.is_empty():
			continue
		var val: Variant = src[fid_v]
		if not (val is Dictionary):
			continue
		var rec: Dictionary = val as Dictionary
		var won: int = maxi(0, int(rec.get("won", 0)))
		var lost: int = maxi(0, int(rec.get("lost", 0)))
		var played: int = maxi(won + lost, int(rec.get("played", won + lost)))
		out[fid] = {
			"played": played,
			"won": won,
			"lost": lost,
			"max_combo": maxi(0, int(rec.get("max_combo", 0))),
			"max_damage_dealt": maxi(0, int(rec.get("max_damage_dealt", 0))),
		}
	return out


func _reset_profile_state() -> void:
	slug_uid = ""
	agent_tag = "AGENT-00"
	agent_avatar = "fbi_shield"
	hub_fighter_id = "nastysean"
	registered_at_utc = ""
	last_updated_utc = ""
	cloud_provider = "local_only"
	last_checksum_sha256 = ""

	rank = tr("RANK_LV_1")
	karma_value = 0
	karma_label = "Normal"
	prologue_completed = false
	max_combo = 0
	tournament_wins = 0
	combo_points = 0
	dossiers_found.clear()
	trophies_unlocked.clear()
	beacons_activated.clear()
	unlocked_combos.clear()
	hits_by_char.clear()
	equipped_accessories.clear()
	ai_difficulty = "normal"
	active_tournament.clear()

	matches_played = 0
	matches_won = 0
	tournament_wins_by_bracket = {"4": 0, "8": 0, "12": 0, "16": 0}
	fighter_usage.clear()
	fighter_records.clear()
	match_history.clear()
	max_combo_damage = 0
	jankie_links_total = 0
	substitutions_total = 0
	bunker_files_examined.clear()
	training_combos_certified.clear()
	evidence_collected.clear()
	combo_trials_completed.clear()
	tutorial_completed = false
	tutorial_lessons_completed.clear()


func is_valid_slug_uid(uid: String) -> bool:
	if uid.length() != 13:
		return false
	if not uid.begins_with("SLG-") or uid[8] != "-":
		return false
	for i: int in [4, 5, 6, 7, 9, 10, 11, 12]:
		var code: int = uid.unicode_at(i)
		var is_digit: bool = code >= 48 and code <= 57
		var is_hex_upper: bool = code >= 65 and code <= 70
		if not (is_digit or is_hex_upper):
			return false
	return true


func _normalize_abs_path(raw_path: String) -> String:
	if raw_path.strip_edges().is_empty():
		return ""
	for i: int in range(raw_path.length()):
		if raw_path.unicode_at(i) < 32:
			return ""
	var abs_path: String = ProjectSettings.globalize_path(raw_path).replace("\\", "/").simplify_path()
	if abs_path.is_empty():
		return ""
	for seg: String in abs_path.split("/", false):
		if seg == "." or seg == "..":
			return ""
	while abs_path.length() > 1 and abs_path.ends_with("/"):
		abs_path = abs_path.left(abs_path.length() - 1)
	return abs_path


func _is_path_within_dir(target_path: String, base_dir: String) -> bool:
	var norm_target: String = _normalize_abs_path(target_path)
	var norm_base: String = _normalize_abs_path(base_dir)
	if norm_target.is_empty() or norm_base.is_empty():
		return false
	if norm_target == norm_base:
		return false
	var base_prefix: String = norm_base if norm_base.ends_with("/") else (norm_base + "/")
	return norm_target.begins_with(base_prefix)


func get_profile_save_path(uid: String = "") -> String:
	var target_uid: String = uid if not uid.is_empty() else slug_uid
	if not is_valid_slug_uid(target_uid):
		return ""
	var save_path: String = "%s/%s/save_data.json" % [_p_profiles_dir(), target_uid]
	if not _is_path_within_dir(save_path, _p_profiles_dir()):
		return ""
	return save_path


func _sanitize_replay_filename(raw_name: String) -> String:
	var clean: String = raw_name.strip_edges()
	if clean.is_empty():
		return ""
	if clean.contains("/") or clean.contains("\\") or clean.contains(".."):
		return ""
	if not clean.ends_with(".replay"):
		return ""
	return clean


func generate_match_id() -> String:
	var raw_seed: String = (
		"%s|%d|%d|%d"
		% [
			slug_uid if not slug_uid.is_empty() else "LOCAL",
			int(Time.get_unix_time_from_system()),
			Time.get_ticks_usec(),
			match_history.size(),
		]
	)
	var digest: String = raw_seed.sha256_text().to_upper().substr(0, 8)
	return "M-%d-%s" % [int(Time.get_unix_time_from_system()), digest]


func get_profile_replays_dir(uid: String = "") -> String:
	var target_uid: String = uid if not uid.is_empty() else slug_uid
	if not is_valid_slug_uid(target_uid):
		return ""
	var dir_path: String = "%s/%s/%s" % [_p_profiles_dir(), target_uid, REPLAYS_SUBDIR]
	if not _is_path_within_dir(dir_path, _p_profiles_dir()):
		return ""
	return dir_path


func get_replay_file_path(replay_file: String, uid: String = "") -> String:
	var clean_file: String = _sanitize_replay_filename(replay_file)
	if clean_file.is_empty():
		return ""
	var replays_dir: String = get_profile_replays_dir(uid)
	if replays_dir.is_empty():
		return ""
	var full_path: String = "%s/%s" % [replays_dir, clean_file]
	if not _is_path_within_dir(full_path, replays_dir):
		return ""
	return full_path


func save_match_replay(recorder: MatchReplayRecorder, match_id: String = "") -> Dictionary:
	if is_guest_session or not profile_registered or not is_valid_slug_uid(slug_uid):
		return {"ok": false, "match_id": match_id, "replay_file": "", "path": "", "build_version": get_build_version()}
	if recorder == null or recorder.get_frame_count() <= 0:
		return {"ok": false, "match_id": match_id, "replay_file": "", "path": "", "build_version": get_build_version()}
	var clean_id: String = match_id.strip_edges()
	if clean_id.is_empty():
		clean_id = generate_match_id()
	var replay_file: String = _sanitize_replay_filename("%s.replay" % clean_id)
	var target_path: String = get_replay_file_path(replay_file)
	if target_path.is_empty():
		return {"ok": false, "match_id": clean_id, "replay_file": "", "path": "", "build_version": get_build_version()}
	var build_ver: String = get_build_version()
	recorder.metadata["match_id"] = clean_id
	recorder.metadata["build_version"] = build_ver
	if str(recorder.metadata.get("timestamp_utc", "")).is_empty():
		recorder.metadata["timestamp_utc"] = _utc_now_iso()
	var err: Error = recorder.save_to_file_atomic(target_path)
	if err != OK:
		return {"ok": false, "match_id": clean_id, "replay_file": "", "path": target_path, "build_version": build_ver}
	return {
		"ok": true,
		"match_id": clean_id,
		"replay_file": replay_file,
		"path": target_path,
		"build_version": build_ver,
	}


func prune_auto_saved_replays(uid: String = "") -> int:
	var replays_dir: String = get_profile_replays_dir(uid)
	if replays_dir.is_empty():
		return 0
	var abs_dir: String = ProjectSettings.globalize_path(replays_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return 0

	var fav_files: Dictionary = {}
	var history_order: Dictionary = {}
	for i: int in range(match_history.size()):
		var entry: Dictionary = match_history[i]
		var rf: String = _sanitize_replay_filename(str(entry.get("replay_file", "")))
		if rf.is_empty():
			continue
		history_order[rf] = i
		if bool(entry.get("is_favorite", false)):
			fav_files[rf] = true

	var non_fav_files: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".replay"):
			var clean_f: String = _sanitize_replay_filename(fname)
			if not clean_f.is_empty() and not fav_files.has(clean_f):
				var full_p: String = get_replay_file_path(clean_f, uid)
				var order_rank: int = int(history_order.get(clean_f, -1))
				var mtime: int = int(FileAccess.get_modified_time(full_p)) if not full_p.is_empty() else 0
				non_fav_files.append(
					{
						"file": clean_f,
						"path": full_p,
						"order": order_rank,
						"mtime": mtime,
					}
				)
		fname = dir.get_next()
	dir.list_dir_end()

	if non_fav_files.size() <= MAX_AUTO_REPLAYS:
		return 0

	non_fav_files.sort_custom(Callable(self, "_compare_replay_eviction_newest_first"))
	var deleted_files: Dictionary = {}
	var removed_count: int = 0
	for idx: int in range(MAX_AUTO_REPLAYS, non_fav_files.size()):
		var item: Dictionary = non_fav_files[idx]
		var fpath: String = str(item.get("path", ""))
		if not fpath.is_empty() and FileAccess.file_exists(fpath):
			var abs_p: String = ProjectSettings.globalize_path(fpath)
			if DirAccess.remove_absolute(abs_p) == OK:
				deleted_files[str(item.get("file", ""))] = true
				removed_count += 1

	if not deleted_files.is_empty():
		for entry: Dictionary in match_history:
			var rf: String = _sanitize_replay_filename(str(entry.get("replay_file", "")))
			if deleted_files.has(rf):
				entry["replay_file"] = ""
	return removed_count


func _compare_replay_eviction_newest_first(a: Dictionary, b: Dictionary) -> bool:
	var ao: int = int(a.get("order", -1))
	var bo: int = int(b.get("order", -1))
	if ao != bo:
		return ao > bo
	var am: int = int(a.get("mtime", 0))
	var bm: int = int(b.get("mtime", 0))
	if am != bm:
		return am > bm
	return str(a.get("file", "")) > str(b.get("file", ""))


func toggle_match_favorite(match_id: String) -> bool:
	var clean_id: String = match_id.strip_edges()
	if clean_id.is_empty():
		return false
	for i: int in range(match_history.size()):
		var entry: Dictionary = match_history[i]
		if str(entry.get("match_id", "")) == clean_id:
			var next_val: bool = not bool(entry.get("is_favorite", false))
			entry["is_favorite"] = next_val
			match_history[i] = entry
			prune_auto_saved_replays()
			mark_progress_dirty()
			flush_progress_if_dirty(true)
			profile_changed.emit()
			return next_val
	return false


func is_replay_compatible(entry: Dictionary) -> bool:
	var entry_ver: String = str(entry.get("build_version", "")).strip_edges()
	if entry_ver.is_empty():
		return false
	return entry_ver == get_build_version()


func get_replay_status(entry: Dictionary) -> String:
	var rf: String = _sanitize_replay_filename(str(entry.get("replay_file", "")))
	if rf.is_empty():
		return "missing"
	var full_path: String = get_replay_file_path(rf)
	if full_path.is_empty() or not FileAccess.file_exists(full_path):
		return "missing"
	if not is_replay_compatible(entry):
		return "incompatible"
	var hdr: Dictionary = MatchReplayRecorder.peek_header(full_path)
	if hdr.is_empty():
		return "missing"
	var hdr_ver: String = str(hdr.get("build_version", "")).strip_edges()
	if hdr_ver != get_build_version():
		return "incompatible"
	return "ready"


func _write_active_profile_cfg(uid: String) -> Error:
	if not is_valid_slug_uid(uid):
		return ERR_INVALID_PARAMETER
	var cfg := ConfigFile.new()
	cfg.set_value("active", "slug_uid", uid)
	return _atomic_write_text(_p_active_profile(), cfg.encode_to_text())


func _read_active_profile_uid() -> String:
	if not FileAccess.file_exists(_p_active_profile()):
		return ""
	var cfg := ConfigFile.new()
	if cfg.load(_p_active_profile()) != OK:
		return ""
	var raw_uid: String = str(cfg.get_value("active", "slug_uid", "")).strip_edges()
	if not is_valid_slug_uid(raw_uid):
		return ""
	return raw_uid


func _load_profile_by_uid_with_status(uid: String) -> Dictionary:
	wait_for_pending_progress_write()
	if not is_valid_slug_uid(uid):
		return {"status": "missing", "corrupted_files": [], "reason": "invalid_uid", "file_path": ""}
	var path: String = get_profile_save_path(uid)
	if path.is_empty():
		return {"status": "missing", "corrupted_files": [], "reason": "invalid_path", "file_path": ""}
	var read_res: Dictionary = _read_profile_json_with_status(path)
	var status: String = str(read_res.get("status", "missing"))
	if status == "ok" or status == "recovered_bak":
		var d: Dictionary = read_res.get("data", {}) as Dictionary
		_reset_profile_state()
		_apply_progress_dict(d)
		if not is_valid_slug_uid(slug_uid) or slug_uid != uid:
			slug_uid = uid
		return {
			"status": status,
			"corrupted_files": [],
			"reason": str(read_res.get("reason", "ok")),
			"file_path": path,
		}
	return {
		"status": status,
		"corrupted_files": read_res.get("corrupted_files", []),
		"reason": str(read_res.get("reason", "parse_error")),
		"file_path": path,
	}


func _load_profile_by_uid(uid: String) -> bool:
	var res: Dictionary = _load_profile_by_uid_with_status(uid)
	var status: String = str(res.get("status", "missing"))
	return status == "ok" or status == "recovered_bak"


func _enter_save_corruption_recovery(
	damaged_files: Array[String],
	recovery_uid: String,
	is_legacy: bool,
	fail_reason: String = "corrupted",
	file_path: String = ""
) -> void:
	var quarantined: Array[String] = _quarantine_corrupted_files(damaged_files)
	save_recovery_pending = true
	last_quarantined_files = quarantined
	_pending_recovery_uid = recovery_uid
	_pending_recovery_is_legacy = is_legacy
	profile_registered = false
	auto_login_banner_pending = false
	var target_file: String = file_path
	if target_file.is_empty():
		target_file = _p_save_data() if is_legacy else get_profile_save_path(recovery_uid)
	var recovery_msg := (
		"Il file di salvataggio principale risulta danneggiato e il backup automatico non è valido. "
		+ "Puoi ripristinare un backup esportato oppure creare un nuovo profilo."
	)
	pending_save_recovery = {
		"status": "failed",
		"slug_uid": recovery_uid,
		"file_path": target_file,
		"reason": fail_reason,
		"message": recovery_msg,
	}
	last_recovery_context = {
		"profile_uid": recovery_uid,
		"is_legacy": is_legacy,
		"quarantined_files": quarantined,
		"reason": fail_reason,
		"file_path": target_file,
	}
	_emit_save_load_failed("corrupted", last_recovery_context)


func retry_save_load() -> bool:
	if not save_recovery_pending:
		return profile_registered
	var retry_uid: String = _pending_recovery_uid
	var was_legacy: bool = _pending_recovery_is_legacy
	if not retry_uid.is_empty():
		var res: Dictionary = _load_profile_by_uid_with_status(retry_uid)
		var st: String = str(res.get("status", "missing"))
		if st == "ok" or st == "recovered_bak":
			save_recovery_pending = false
			_pending_recovery_uid = ""
			_pending_recovery_is_legacy = false
			profile_registered = true
			is_guest_session = false
			auto_login_banner_pending = true
			pending_match["player_id"] = hub_fighter_id
			compute_investigator_rank()
			profile_changed.emit()
			profile_switched.emit(slug_uid)
			save_recovery_resolved.emit("reloaded")
			return true
		if st == "corrupted":
			var more: Array[String] = _quarantine_corrupted_files(res.get("corrupted_files", []))
			for q: String in more:
				last_quarantined_files.append(q)
		return false
	if was_legacy:
		var leg_res: Dictionary = _read_profile_json_with_status(_p_save_data())
		var lst: String = str(leg_res.get("status", "missing"))
		if lst == "ok" or lst == "recovered_bak":
			save_recovery_pending = false
			_pending_recovery_is_legacy = false
			load_data()
			if profile_registered:
				profile_changed.emit()
				profile_switched.emit(slug_uid)
				save_recovery_resolved.emit("reloaded")
				return true
		elif lst == "corrupted":
			var more_leg: Array[String] = _quarantine_corrupted_files(leg_res.get("corrupted_files", []))
			for q: String in more_leg:
				last_quarantined_files.append(q)
	return false


func confirm_new_profile_after_corruption() -> void:
	save_recovery_pending = false
	pending_save_recovery.clear()
	_pending_recovery_uid = ""
	_pending_recovery_is_legacy = false
	_reset_profile_state()
	profile_registered = false
	is_guest_session = false
	auto_login_banner_pending = false
	slug_uid = ""
	save_recovery_resolved.emit("new_profile")


func normalize_locale(raw_locale: String) -> String:
	var clean: String = raw_locale.strip_edges().to_lower().replace("-", "_")
	if clean == "it" or clean.begins_with("it_") or clean == "italian":
		return "it"
	return "en"


func detect_initial_locale() -> String:
	if has_node("/root/SteamManager"):
		var sm: Node = get_node("/root/SteamManager")
		if sm.has_method("get_steam_locale"):
			var steam_loc: String = str(sm.call("get_steam_locale")).strip_edges()
			if not steam_loc.is_empty():
				return normalize_locale(steam_loc)
	var os_loc: String = OS.get_locale_language()
	if os_loc.is_empty():
		os_loc = OS.get_locale()
	return normalize_locale(os_loc)


func _apply_locale_runtime(new_locale: String) -> void:
	locale = normalize_locale(new_locale)
	TranslationServer.set_locale(locale)
	compute_investigator_rank()


func apply_detected_locale(detected_locale: String) -> void:
	if not locale_is_auto:
		return
	var normalized: String = normalize_locale(detected_locale)
	if normalized == locale and TranslationServer.get_locale().begins_with(normalized):
		return
	_apply_locale_runtime(normalized)
	locale_changed.emit(locale)
	settings_changed.emit()


func set_locale(new_locale: String, persist: bool = true) -> void:
	var normalized: String = normalize_locale(new_locale)
	var changed: bool = (normalized != locale) or locale_is_auto
	locale_is_auto = false
	_apply_locale_runtime(normalized)
	if persist:
		save_settings()
	if changed:
		locale_changed.emit(locale)
		settings_changed.emit()


func load_data() -> void:
	wait_for_pending_progress_write()
	save_recovery_pending = false
	pending_save_recovery.clear()
	last_quarantined_files.clear()
	last_recovery_context.clear()
	_pending_recovery_uid = ""
	_pending_recovery_is_legacy = false
	if FileAccess.file_exists(_p_settings()):
		_load_settings_cfg(_p_settings())
	else:
		locale_is_auto = true
		_apply_locale_runtime(detect_initial_locale())

	var active_uid: String = _read_active_profile_uid()
	if not active_uid.is_empty():
		var active_res: Dictionary = _load_profile_by_uid_with_status(active_uid)
		var active_status: String = str(active_res.get("status", "missing"))
		if active_status == "ok" or active_status == "recovered_bak":
			profile_registered = true
			is_guest_session = false
			auto_login_banner_pending = true
			pending_match["player_id"] = hub_fighter_id
			compute_investigator_rank()
			if active_status == "recovered_bak":
				var rec_reason: String = str(active_res.get("reason", "parse_error"))
				pending_save_recovery = {
					"status": "recovered_bak",
					"slug_uid": slug_uid,
					"file_path": str(active_res.get("file_path", get_profile_save_path(slug_uid))),
					"reason": rec_reason,
					"message":
					"AVVISO INTEGRITÀ: profilo %s ripristinato automaticamente dal backup (.bak)." % agent_tag,
				}
			return
		if active_status == "corrupted":
			var damaged_active: Array[String] = []
			for p_var: Variant in active_res.get("corrupted_files", []) as Array:
				damaged_active.append(str(p_var))
			_enter_save_corruption_recovery(
				damaged_active,
				active_uid,
				false,
				str(active_res.get("reason", "corrupted")),
				str(active_res.get("file_path", get_profile_save_path(active_uid)))
			)
			return

	var has_legacy_json: bool = (
		FileAccess.file_exists(_p_save_data()) or FileAccess.file_exists(_p_save_data() + ".bak")
	)
	var has_legacy_cfg: bool = (not _qa_sandbox) and FileAccess.file_exists(LEGACY_SAVE_PATH)
	if has_legacy_json or has_legacy_cfg:
		var loaded_legacy: bool = false
		var legacy_recovered_bak: bool = false
		var legacy_fail_reason: String = "ok"
		if has_legacy_json:
			var legacy_res: Dictionary = _read_profile_json_with_status(_p_save_data())
			var legacy_status: String = str(legacy_res.get("status", "missing"))
			if legacy_status == "ok" or legacy_status == "recovered_bak":
				_reset_profile_state()
				_apply_progress_dict(legacy_res.get("data", {}) as Dictionary)
				loaded_legacy = true
				if legacy_status == "recovered_bak":
					legacy_recovered_bak = true
					legacy_fail_reason = str(legacy_res.get("reason", "parse_error"))
			elif legacy_status == "corrupted" and not has_legacy_cfg:
				var damaged_legacy: Array[String] = []
				for p_var: Variant in legacy_res.get("corrupted_files", []) as Array:
					damaged_legacy.append(str(p_var))
				_enter_save_corruption_recovery(
					damaged_legacy,
					"",
					true,
					str(legacy_res.get("reason", "corrupted")),
					str(legacy_res.get("file_path", _p_save_data()))
				)
				return
		if not loaded_legacy and has_legacy_cfg:
			_reset_profile_state()
			_load_legacy_cfg(LEGACY_SAVE_PATH)
			if not FileAccess.file_exists(_p_settings()):
				save_settings()
			loaded_legacy = true
		if loaded_legacy:
			slug_uid = generate_slug_uid(agent_tag, "migrated")
			if registered_at_utc.is_empty():
				registered_at_utc = _utc_now_iso()
			hub_fighter_id = _sanitize_hub_fighter(str(pending_match.get("player_id", hub_fighter_id)))
			pending_match["player_id"] = hub_fighter_id
			profile_registered = true
			is_guest_session = false
			auto_login_banner_pending = true
			var cfg_err: Error = _write_active_profile_cfg(slug_uid)
			if cfg_err != OK:
				_emit_save_write_failed("profile", cfg_err)
			compute_investigator_rank()
			save_progress()
			if legacy_recovered_bak:
				pending_save_recovery = {
					"status": "recovered_bak",
					"slug_uid": slug_uid,
					"file_path": _p_save_data(),
					"reason": legacy_fail_reason,
					"message":
					"AVVISO INTEGRITÀ: profilo %s ripristinato automaticamente dal backup (.bak)." % agent_tag,
				}
			return

	_reset_profile_state()
	profile_registered = false
	is_guest_session = false
	auto_login_banner_pending = false
	slug_uid = ""


func _load_settings_cfg(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	resolution_index = clampi(
		int(cfg.get_value("video", "resolution_index", resolution_index)), 0, VIDEO_RESOLUTIONS.size() - 1
	)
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
	voice_volume = clampf(float(cfg.get_value("audio", "voice_volume", voice_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("audio", "ambience_volume", ambience_volume)), 0.0, 1.0)
	ui_volume = clampf(float(cfg.get_value("audio", "ui_volume", ui_volume)), 0.0, 1.0)
	music_muted = bool(cfg.get_value("audio", "music_muted", music_muted))
	autoplay_title_music = bool(cfg.get_value("audio", "autoplay_title_music", autoplay_title_music))

	input_preset = str(cfg.get_value("controls", "input_preset", input_preset))
	stick_deadzone = clampf(float(cfg.get_value("controls", "stick_deadzone", stick_deadzone)), 0.10, 0.50)
	vibration_enabled = bool(cfg.get_value("controls", "vibration_enabled", vibration_enabled))
	var raw_binds: Variant = cfg.get_value("controls", "custom_bindings", {})
	custom_bindings = CustomBindingNormalizer.normalize_custom_bindings(raw_binds)

	screen_shake_percent = clampf(
		float(cfg.get_value("accessibility", "screen_shake_percent", screen_shake_percent)), 0.0, 1.0
	)
	reduce_flash_enabled = bool(cfg.get_value("accessibility", "reduce_flash_enabled", reduce_flash_enabled))
	high_contrast_enabled = bool(cfg.get_value("accessibility", "high_contrast_enabled", high_contrast_enabled))
	ui_text_scale = clampf(
		float(cfg.get_value("accessibility", "ui_text_scale", ui_text_scale)), UI_TEXT_SCALE_MIN, UI_TEXT_SCALE_MAX
	)
	captions_enabled = bool(cfg.get_value("accessibility", "captions_enabled", captions_enabled))
	sfx_captions_enabled = bool(cfg.get_value("accessibility", "sfx_captions_enabled", sfx_captions_enabled))
	caption_scale = clampf(
		float(cfg.get_value("accessibility", "caption_scale", caption_scale)), CAPTION_SCALE_MIN, CAPTION_SCALE_MAX
	)
	extended_notification_duration_enabled = bool(
		cfg.get_value("accessibility", "extended_notification_duration_enabled", extended_notification_duration_enabled)
	)

	if cfg.has_section_key("general", "locale"):
		var raw_loc: String = str(cfg.get_value("general", "locale", "")).strip_edges().to_lower()
		if SUPPORTED_LOCALES.has(raw_loc):
			locale_is_auto = false
			_apply_locale_runtime(raw_loc)
		else:
			locale_is_auto = true
			_apply_locale_runtime(detect_initial_locale())
	else:
		locale_is_auto = true
		_apply_locale_runtime(detect_initial_locale())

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


func _apply_progress_dict(d: Dictionary) -> void:
	var raw_uid: String = str(d.get("slug_uid", "")).strip_edges()
	if is_valid_slug_uid(raw_uid):
		slug_uid = raw_uid
	elif not is_valid_slug_uid(slug_uid):
		slug_uid = ""
	agent_tag = str(d.get("agent_tag", agent_tag))
	agent_avatar = _sanitize_avatar_id(str(d.get("agent_avatar", agent_avatar)))
	hub_fighter_id = _sanitize_hub_fighter(str(d.get("hub_fighter_id", hub_fighter_id)))
	registered_at_utc = str(d.get("registered_at_utc", registered_at_utc))
	last_updated_utc = str(d.get("last_updated_utc", last_updated_utc))
	cloud_provider = str(d.get("cloud_provider", cloud_provider))
	last_checksum_sha256 = str(d.get("last_checksum_sha256", last_checksum_sha256))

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
	# Migrazione non distruttiva: ignora eventuali flag legacy ON/OFF degli accessori (ora sempre attivi).
	equipped_accessories = _sanitize_equipped_accessories(_parse_string_array(d.get("equipped_accessories", [])))
	var saved_diff: String = str(d.get("ai_difficulty", ai_difficulty))
	if saved_diff in ["easy", "normal", "hard", "master"]:
		ai_difficulty = saved_diff

	matches_played = int(d.get("matches_played", matches_played))
	matches_won = int(d.get("matches_won", matches_won))
	tournament_wins_by_bracket = _normalize_bracket_dict(
		d.get("tournament_wins_by_bracket", tournament_wins_by_bracket)
	)
	var fu: Variant = d.get("fighter_usage", {})
	fighter_usage = (fu as Dictionary).duplicate(true) if fu is Dictionary else {}
	fighter_records = _normalize_fighter_records(d.get("fighter_records", {}))
	match_history = _normalize_match_history(d.get("match_history", []))
	max_combo_damage = int(d.get("max_combo_damage", max_combo_damage))
	jankie_links_total = int(d.get("jankie_links_total", jankie_links_total))
	substitutions_total = int(d.get("substitutions_total", substitutions_total))
	bunker_files_examined = _parse_string_array(d.get("bunker_files_examined", []))
	training_combos_certified = _parse_string_array(d.get("training_combos_certified", []))
	evidence_collected = _parse_string_array(d.get("evidence_collected", []))
	combo_trials_completed = _normalize_combo_trials(d.get("combo_trials_completed", {}))
	tutorial_completed = bool(d.get("tutorial_completed", false))
	tutorial_lessons_completed = _parse_string_array(d.get("tutorial_lessons_completed", []))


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


func save_settings(emit_failure: bool = true) -> Error:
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
	cfg.set_value("audio", "voice_volume", voice_volume)
	cfg.set_value("audio", "ambience_volume", ambience_volume)
	cfg.set_value("audio", "ui_volume", ui_volume)
	cfg.set_value("audio", "music_muted", music_muted)
	cfg.set_value("audio", "autoplay_title_music", autoplay_title_music)

	cfg.set_value("controls", "input_preset", input_preset)
	cfg.set_value("controls", "stick_deadzone", stick_deadzone)
	cfg.set_value("controls", "vibration_enabled", vibration_enabled)
	cfg.set_value("controls", "custom_bindings", custom_bindings)

	cfg.set_value("accessibility", "screen_shake_percent", screen_shake_percent)
	cfg.set_value("accessibility", "reduce_flash_enabled", reduce_flash_enabled)
	cfg.set_value("accessibility", "high_contrast_enabled", high_contrast_enabled)
	cfg.set_value("accessibility", "ui_text_scale", ui_text_scale)
	cfg.set_value("accessibility", "captions_enabled", captions_enabled)
	cfg.set_value("accessibility", "sfx_captions_enabled", sfx_captions_enabled)
	cfg.set_value("accessibility", "caption_scale", caption_scale)
	cfg.set_value("accessibility", "extended_notification_duration_enabled", extended_notification_duration_enabled)

	if not locale_is_auto:
		cfg.set_value("general", "locale", locale)

	var err: Error = _atomic_write_text(_p_settings(), cfg.encode_to_text())
	if err != OK and emit_failure:
		_emit_save_write_failed("settings", err)
	return err


func _build_state_dict() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"slug_uid": slug_uid,
		"agent_tag": agent_tag,
		"agent_avatar": agent_avatar,
		"hub_fighter_id": hub_fighter_id,
		"registered_at_utc": registered_at_utc,
		"last_updated_utc": last_updated_utc,
		"profile_registered": profile_registered,
		"cloud_provider": cloud_provider,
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
		"ai_difficulty": ai_difficulty,
		"matches_played": matches_played,
		"matches_won": matches_won,
		"tournament_wins_by_bracket": tournament_wins_by_bracket,
		"fighter_usage": fighter_usage,
		"fighter_records": fighter_records,
		"match_history": match_history,
		"max_combo_damage": max_combo_damage,
		"jankie_links_total": jankie_links_total,
		"substitutions_total": substitutions_total,
		"bunker_files_examined": bunker_files_examined,
		"training_combos_certified": training_combos_certified,
		"evidence_collected": evidence_collected,
		"combo_trials_completed": combo_trials_completed,
		"tutorial_completed": tutorial_completed,
		"tutorial_lessons_completed": tutorial_lessons_completed,
	}


func _write_progress_payload_locked(target_path: String, payload: String, emit_failure_deferred: bool = false) -> Error:
	_save_io_mutex.lock()
	var err: Error = _atomic_write_text_with_backup(target_path, payload)
	_save_io_mutex.unlock()
	if err != OK and emit_failure_deferred:
		call_deferred("_emit_save_write_failed", "progress", err)
	return err


func save_progress(async_write: bool = false, emit_failure: bool = true) -> Error:
	if _dirty_flush_timer != null and is_instance_valid(_dirty_flush_timer):
		_dirty_flush_timer.stop()
	if is_guest_session:
		_progress_dirty = false
		return OK
	if slug_uid.is_empty():
		if not profile_registered:
			_progress_dirty = false
			return OK
		slug_uid = generate_slug_uid(agent_tag, "auto")
	if not is_valid_slug_uid(slug_uid):
		_progress_dirty = false
		return ERR_INVALID_PARAMETER
	var profile_path: String = get_profile_save_path(slug_uid)
	if profile_path.is_empty() or not _is_path_within_dir(profile_path, _p_profiles_dir()):
		_progress_dirty = false
		return ERR_INVALID_PARAMETER
	last_updated_utc = _utc_now_iso()
	var state_dict: Dictionary = _build_state_dict()
	last_checksum_sha256 = JSON.stringify(state_dict).sha256_text()
	state_dict["last_checksum_sha256"] = last_checksum_sha256
	state_dict["cloud_sync_meta"] = {
		"schema_version": SAVE_VERSION,
		"slug_uid": slug_uid,
		"last_updated_utc": last_updated_utc,
		"checksum_sha256": last_checksum_sha256,
		"cloud_provider": cloud_provider,
	}
	var abs_target: String = ProjectSettings.globalize_path(profile_path)
	if not _is_path_within_dir(abs_target, _p_profiles_dir()):
		_progress_dirty = false
		return ERR_INVALID_PARAMETER
	var payload: String = JSON.stringify(state_dict, "\t")
	_progress_dirty = false
	wait_for_pending_progress_write()
	_progress_disk_writes += 1
	if async_write:
		_pending_save_task_id = WorkerThreadPool.add_task(
			Callable(self, "_write_progress_payload_locked").bind(abs_target, payload, emit_failure)
		)
		return OK
	var err: Error = _write_progress_payload_locked(abs_target, payload, false)
	if err != OK and emit_failure:
		_emit_save_write_failed("progress", err)
	return err


func validate_agent_tag(raw_tag: String) -> Dictionary:
	var clean: String = raw_tag.strip_edges().to_upper()
	if clean.length() < 3:
		return {"ok": false, "clean": clean, "error": tr("IDME_ERR_TAG_TOO_SHORT")}
	if clean.length() > 16:
		return {"ok": false, "clean": clean.left(16), "error": tr("IDME_ERR_TAG_TOO_LONG")}
	for i: int in range(clean.length()):
		var ch: String = clean[i]
		var is_upper: bool = ch >= "A" and ch <= "Z"
		var is_digit: bool = ch >= "0" and ch <= "9"
		var is_symbol: bool = ch == "-" or ch == "_" or ch == " "
		if not (is_upper or is_digit or is_symbol):
			return {"ok": false, "clean": clean, "error": tr("IDME_ERR_TAG_INVALID_CHARS")}
	return {"ok": true, "clean": clean, "error": ""}


func get_build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "Alpha 0.6.9")).strip_edges()


func generate_slug_uid(tag: String, extra_seed: String = "") -> String:
	var raw_seed: String = (
		"%s|%s|%d|%d"
		% [
			tag.strip_edges().to_upper(),
			extra_seed,
			int(Time.get_unix_time_from_system()),
			Time.get_ticks_usec(),
		]
	)
	var digest: String = raw_seed.sha256_text().to_upper()
	return "SLG-%s-%s" % [digest.substr(0, 4), digest.substr(4, 4)]


func generate_unique_slug_uid(tag: String = "AGENT") -> String:
	var candidate_uid: String = generate_slug_uid(tag, "new")
	var attempt: int = 0
	while (
		DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("%s/%s" % [_p_profiles_dir(), candidate_uid]))
		and attempt < 8
	):
		attempt += 1
		candidate_uid = generate_slug_uid(tag, "retry_%d" % attempt)
	return candidate_uid


func compute_investigator_rank() -> String:
	var score: int = (
		matches_won * 2
		+ tournament_wins * 5
		+ dossiers_found.size() * 3
		+ bunker_files_examined.size() * 2
		+ trophies_unlocked.size() * 4
		+ training_combos_certified.size() * 2
		+ int(float(max_combo) / 3.0)
	)
	for tier: Dictionary in RANK_THRESHOLDS:
		if score >= int(tier["min_score"]):
			rank = tr(str(tier["label"]))
			return rank
	rank = tr("RANK_LV_1")
	return rank


func start_guest_session(fighter_id: String = "") -> void:
	if _dirty_flush_timer != null and is_instance_valid(_dirty_flush_timer):
		_dirty_flush_timer.stop()
	_progress_dirty = false
	_reset_profile_state()
	is_guest_session = true
	profile_registered = false
	slug_uid = ""
	agent_tag = "OSPITE"
	agent_avatar = "slug_sigil"
	hub_fighter_id = _sanitize_hub_fighter(fighter_id) if not fighter_id.is_empty() else "nastysean"
	pending_match["player_id"] = hub_fighter_id
	auto_login_banner_pending = false
	compute_investigator_rank()
	profile_changed.emit()
	hub_fighter_changed.emit(hub_fighter_id)


func create_profile(
	raw_tag: String, avatar_id: String, fighter_id: String, preferred_slug_uid: String = ""
) -> Dictionary:
	var validation: Dictionary = validate_agent_tag(raw_tag)
	if not bool(validation["ok"]):
		return {"ok": false, "slug_uid": "", "error": str(validation["error"])}

	flush_progress_if_dirty(false)
	_reset_profile_state()
	agent_tag = str(validation["clean"])
	agent_avatar = _sanitize_avatar_id(avatar_id)
	hub_fighter_id = _sanitize_hub_fighter(fighter_id)

	var candidate_uid: String = ""
	var clean_pref: String = preferred_slug_uid.strip_edges().to_upper()
	if not clean_pref.is_empty() and is_valid_slug_uid(clean_pref):
		var pref_dir_abs: String = ProjectSettings.globalize_path("%s/%s" % [_p_profiles_dir(), clean_pref])
		if not DirAccess.dir_exists_absolute(pref_dir_abs):
			candidate_uid = clean_pref
	if candidate_uid.is_empty():
		candidate_uid = generate_unique_slug_uid(agent_tag)

	slug_uid = candidate_uid
	registered_at_utc = _utc_now_iso()
	cloud_provider = "local_only"
	profile_registered = true
	is_guest_session = false
	auto_login_banner_pending = false

	var cfg_err: Error = _write_active_profile_cfg(slug_uid)
	compute_investigator_rank()
	var prog_err: Error = save_progress(false, false)
	if cfg_err != OK or prog_err != OK:
		var write_err: Error = cfg_err if cfg_err != OK else prog_err
		_pending_failed_profile_args = {
			"raw_tag": raw_tag,
			"avatar_id": avatar_id,
			"fighter_id": fighter_id,
		}
		profile_registered = false
		_emit_save_write_failed("profile", write_err)
		return {
			"ok": false,
			"slug_uid": slug_uid,
			"error": "Impossibile salvare il profilo sul disco. Verifica i permessi e riprova.",
		}
	_pending_failed_profile_args.clear()
	pending_match["player_id"] = hub_fighter_id

	profile_changed.emit()
	profile_switched.emit(slug_uid)
	hub_fighter_changed.emit(hub_fighter_id)
	return {"ok": true, "slug_uid": slug_uid, "error": ""}


func retry_failed_write(scope: String) -> Error:
	match scope:
		"settings":
			return save_settings(false)
		"profile":
			if not _pending_failed_profile_args.is_empty():
				var res: Dictionary = create_profile(
					str(_pending_failed_profile_args.get("raw_tag", agent_tag)),
					str(_pending_failed_profile_args.get("avatar_id", agent_avatar)),
					str(_pending_failed_profile_args.get("fighter_id", hub_fighter_id))
				)
				return OK if bool(res.get("ok", false)) else ERR_FILE_CANT_WRITE
			var cfg_err: Error = _write_active_profile_cfg(slug_uid)
			if cfg_err != OK:
				return cfg_err
			return save_progress(false, false)
		_:
			return save_progress(false, false)


func update_profile_identity(new_tag: String, new_avatar: String, new_fighter_id: String) -> Dictionary:
	var validation: Dictionary = validate_agent_tag(new_tag)
	if not bool(validation["ok"]):
		return {"ok": false, "slug_uid": slug_uid, "error": str(validation["error"])}

	var old_fighter: String = hub_fighter_id
	agent_tag = str(validation["clean"])
	agent_avatar = _sanitize_avatar_id(new_avatar)
	hub_fighter_id = _sanitize_hub_fighter(new_fighter_id)
	pending_match["player_id"] = hub_fighter_id

	save_progress()
	profile_changed.emit()
	if hub_fighter_id != old_fighter:
		hub_fighter_changed.emit(hub_fighter_id)
	return {"ok": true, "slug_uid": slug_uid, "error": ""}


func list_profiles() -> Array[Dictionary]:
	wait_for_pending_progress_write()
	var profiles: Array[Dictionary] = []
	var abs_dir: String = ProjectSettings.globalize_path(_p_profiles_dir())
	if not DirAccess.dir_exists_absolute(abs_dir):
		return profiles
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return profiles
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if dir.current_is_dir() and not entry.begins_with(".") and is_valid_slug_uid(entry):
			var save_path: String = get_profile_save_path(entry)
			if not save_path.is_empty():
				var d: Dictionary = _read_json_dict_with_bak_recovery(save_path)
				if not d.is_empty():
					var uid_val: String = entry
					(
						profiles
						. append(
							{
								"slug_uid": uid_val,
								"agent_tag": str(d.get("agent_tag", "AGENT-00")),
								"agent_avatar": _sanitize_avatar_id(str(d.get("agent_avatar", "fbi_shield"))),
								"hub_fighter_id": _sanitize_hub_fighter(str(d.get("hub_fighter_id", "nastysean"))),
								"rank": str(d.get("rank", tr("RANK_LV_1"))),
								"last_updated_utc": str(d.get("last_updated_utc", "")),
								"is_active": uid_val == slug_uid,
							}
						)
					)
		entry = dir.get_next()
	dir.list_dir_end()
	profiles.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			if bool(a["is_active"]) != bool(b["is_active"]):
				return bool(a["is_active"])
			return str(a["last_updated_utc"]) > str(b["last_updated_utc"])
	)
	return profiles


func switch_profile(target_uid: String) -> bool:
	if not is_valid_slug_uid(target_uid):
		return false
	flush_progress_if_dirty(false)
	if not _load_profile_by_uid(target_uid):
		return false
	profile_registered = true
	is_guest_session = false
	auto_login_banner_pending = false
	_write_active_profile_cfg(slug_uid)
	pending_match["player_id"] = hub_fighter_id
	compute_investigator_rank()
	profile_changed.emit()
	profile_switched.emit(slug_uid)
	hub_fighter_changed.emit(hub_fighter_id)
	return true


func _remove_dir_recursive_abs(abs_dir: String) -> bool:
	if abs_dir.is_empty() or not DirAccess.dir_exists_absolute(abs_dir):
		return false
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return false
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if entry == "." or entry == "..":
			entry = dir.get_next()
			continue
		var child_path: String = abs_dir.path_join(entry)
		if dir.current_is_dir():
			_remove_dir_recursive_abs(child_path)
		else:
			DirAccess.remove_absolute(child_path)
		entry = dir.get_next()
	dir.list_dir_end()
	return DirAccess.remove_absolute(abs_dir) == OK


func delete_profile(target_uid: String, allow_active: bool = false) -> Dictionary:
	wait_for_pending_progress_write()
	var clean_uid: String = target_uid.strip_edges().to_upper()
	if not is_valid_slug_uid(clean_uid):
		return {"ok": false, "deleted_uid": "", "error": "Codice profilo non valido."}
	var prof_dir_abs: String = ProjectSettings.globalize_path("%s/%s" % [_p_profiles_dir(), clean_uid])
	if not DirAccess.dir_exists_absolute(prof_dir_abs):
		return {"ok": false, "deleted_uid": "", "error": "Profilo locale non trovato."}

	var is_active: bool = clean_uid == slug_uid
	if is_active and not allow_active:
		return {
			"ok": false,
			"deleted_uid": "",
			"error": "Non puoi eliminare il profilo attivo. Attiva prima un altro profilo."
		}

	if not _remove_dir_recursive_abs(prof_dir_abs):
		return {"ok": false, "deleted_uid": "", "error": "Impossibile eliminare i file del profilo locale."}

	var remaining: Array[Dictionary] = list_profiles()
	if remaining.is_empty():
		var active_cfg_abs: String = ProjectSettings.globalize_path(_p_active_profile())
		if FileAccess.file_exists(_p_active_profile()):
			DirAccess.remove_absolute(active_cfg_abs)
		start_guest_session()
	elif is_active:
		var fallback_uid: String = str(remaining[0].get("slug_uid", ""))
		if not fallback_uid.is_empty() and switch_profile(fallback_uid):
			pass
		else:
			var active_cfg_abs: String = ProjectSettings.globalize_path(_p_active_profile())
			if FileAccess.file_exists(_p_active_profile()):
				DirAccess.remove_absolute(active_cfg_abs)
			start_guest_session()
	else:
		profile_changed.emit()

	return {"ok": true, "deleted_uid": clean_uid, "error": ""}


func list_profile_backups(target_dir: String = "user://backups") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var clean_dir: String = target_dir.rstrip("/")
	var abs_dir: String = ProjectSettings.globalize_path(clean_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return out
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return out
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.ends_with(".json"):
			var full_path: String = "%s/%s" % [clean_dir, entry]
			var parsed: Dictionary = _try_parse_profile_json(full_path)
			if not parsed.is_empty():
				var tag_val: String = str(parsed.get("agent_tag", "AGENTE"))
				var uid_val: String = str(parsed.get("slug_uid", ""))
				var upd_val: String = str(parsed.get("last_updated_utc", ""))
				var short_date: String = upd_val.left(10) if upd_val.length() >= 10 else "Data N/D"
				(
					out
					. append(
						{
							"path": full_path,
							"agent_tag": tag_val,
							"slug_uid": uid_val,
							"last_updated_utc": upd_val,
							"display_label": "%s • %s" % [tag_val, short_date],
						}
					)
				)
		entry = dir.get_next()
	dir.list_dir_end()
	out.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("last_updated_utc", "")) > str(b.get("last_updated_utc", ""))
	)
	return out


func export_profile_backup(target_dir: String = "user://backups") -> String:
	if is_guest_session:
		return ""
	if not is_valid_slug_uid(slug_uid):
		return ""
	var clean_dir: String = target_dir.strip_edges().replace("\\", "/").rstrip("/")
	if clean_dir.is_empty():
		return ""
	flush_progress_if_dirty(false)
	if not is_valid_slug_uid(slug_uid):
		return ""
	var stamp: String = _utc_now_iso().replace(":", "-")
	var out_path: String = "%s/%s_backup_%s.json" % [clean_dir, slug_uid, stamp]
	if not _is_path_within_dir(out_path, clean_dir):
		return ""
	var state_dict: Dictionary = _build_state_dict()
	var checksum: String = JSON.stringify(state_dict).sha256_text()
	state_dict["last_checksum_sha256"] = checksum
	state_dict["cloud_sync_meta"] = {
		"schema_version": SAVE_VERSION,
		"slug_uid": slug_uid,
		"last_updated_utc": str(state_dict["last_updated_utc"]),
		"checksum_sha256": checksum,
		"cloud_provider": cloud_provider,
	}
	var err: Error = _atomic_write_text(out_path, JSON.stringify(state_dict, "\t"))
	if err != OK:
		return ""
	return out_path


func consume_save_recovery_notice() -> Dictionary:
	if pending_save_recovery.is_empty():
		return {}
	var out: Dictionary = pending_save_recovery.duplicate(true)
	pending_save_recovery.clear()
	return out


func import_profile_backup(path: String) -> Dictionary:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty() or not FileAccess.file_exists(clean_path):
		return {"ok": false, "slug_uid": "", "agent_tag": "", "error": "File di backup non trovato."}
	var parsed_res: Dictionary = _try_parse_profile_json_detailed(clean_path)
	if not bool(parsed_res.get("ok", false)):
		var reason: String = str(parsed_res.get("reason", "parse_error"))
		if reason == "checksum_mismatch":
			return {
				"ok": false,
				"slug_uid": "",
				"agent_tag": "",
				"error": "Checksum SHA256 non valido: il backup risulta danneggiato o alterato."
			}
		return {"ok": false, "slug_uid": "", "agent_tag": "", "error": "Formato backup JSON non valido."}

	var d: Dictionary = (parsed_res.get("data", {}) as Dictionary).duplicate(true)
	var tag_check: Dictionary = validate_agent_tag(str(d.get("agent_tag", "")))
	if not bool(tag_check.get("ok", false)):
		return {"ok": false, "slug_uid": "", "agent_tag": "", "error": "Tag agente nel backup non valido."}

	var target_uid: String = str(d.get("slug_uid", "")).strip_edges().to_upper()
	if not is_valid_slug_uid(target_uid):
		target_uid = generate_unique_slug_uid(str(tag_check.get("clean", "AGENT")))
		d["slug_uid"] = target_uid
		d.erase("last_checksum_sha256")
		d.erase("cloud_sync_meta")
		var norm_d: Variant = _normalize_json_for_checksum(d)
		var new_checksum: String = JSON.stringify(norm_d).sha256_text()
		d["last_checksum_sha256"] = new_checksum
		d["cloud_sync_meta"] = {
			"schema_version": SAVE_VERSION,
			"slug_uid": target_uid,
			"last_updated_utc": str(d.get("last_updated_utc", _utc_now_iso())),
			"checksum_sha256": new_checksum,
			"cloud_provider": str(d.get("cloud_provider", "local_only")),
		}
	elif not is_valid_slug_uid(target_uid):
		return {"ok": false, "slug_uid": "", "error": "Identificatore profilo (slug_uid) non valido nel backup."}

	wait_for_pending_progress_write()
	var target_path: String = get_profile_save_path(target_uid)
	if target_path.is_empty() or not _is_path_within_dir(target_path, _p_profiles_dir()):
		return {"ok": false, "slug_uid": "", "error": "Percorso profilo di destinazione non valido."}
	var abs_target: String = ProjectSettings.globalize_path(target_path)
	if not _is_path_within_dir(abs_target, _p_profiles_dir()):
		return {"ok": false, "slug_uid": "", "error": "Percorso profilo di destinazione non valido."}
	var payload: String = JSON.stringify(d, "\t")
	var write_err: Error = _write_progress_payload_locked(abs_target, payload, false)
	if write_err != OK:
		return {
			"ok": false,
			"slug_uid": target_uid,
			"agent_tag": "",
			"error": "Impossibile scrivere il profilo ripristinato sul disco."
		}
	var cfg_err: Error = _write_active_profile_cfg(target_uid)
	if cfg_err != OK:
		return {
			"ok": false, "slug_uid": target_uid, "agent_tag": "", "error": "Impossibile aggiornare il profilo attivo."
		}

	var was_recovery: bool = save_recovery_pending
	var load_res: Dictionary = _load_profile_by_uid_with_status(target_uid)
	var load_status: String = str(load_res.get("status", "missing"))
	if load_status != "ok" and load_status != "recovered_bak":
		return {
			"ok": false,
			"slug_uid": target_uid,
			"agent_tag": "",
			"error": "Errore nel ricaricamento del profilo importato."
		}

	save_recovery_pending = false
	pending_save_recovery.clear()
	_pending_recovery_uid = ""
	_pending_recovery_is_legacy = false
	profile_registered = true
	is_guest_session = false
	auto_login_banner_pending = false
	pending_match["player_id"] = hub_fighter_id
	compute_investigator_rank()
	profile_changed.emit()
	profile_switched.emit(slug_uid)
	hub_fighter_changed.emit(hub_fighter_id)
	if was_recovery:
		save_recovery_resolved.emit("reloaded")
	return {"ok": true, "slug_uid": slug_uid, "agent_tag": agent_tag, "error": ""}


func consume_auto_login_banner() -> String:
	if not auto_login_banner_pending:
		return ""
	auto_login_banner_pending = false
	return tr("IDME_WELCOME_BACK_BANNER") % agent_tag


func record_combo_damage(dmg: int) -> void:
	if dmg > max_combo_damage:
		max_combo_damage = dmg
		mark_progress_dirty()
		profile_changed.emit()


func record_tournament_bracket_win(bracket_size: int, fighter_id: String) -> void:
	var key: String = str(bracket_size)
	tournament_wins_by_bracket[key] = int(tournament_wins_by_bracket.get(key, 0)) + 1
	if not fighter_id.is_empty():
		fighter_usage[fighter_id] = int(fighter_usage.get(fighter_id, 0)) + 1
	record_tournament_win(fighter_id)


func mark_bunker_file_examined(fighter_id: String) -> void:
	if fighter_id.is_empty():
		return
	if not bunker_files_examined.has(fighter_id):
		bunker_files_examined.append(fighter_id)
		compute_investigator_rank()
		save_progress()
		profile_changed.emit()


func certify_training_combo(combo_id: String) -> void:
	if combo_id.is_empty():
		return
	if not training_combos_certified.has(combo_id):
		training_combos_certified.append(combo_id)
		compute_investigator_rank()
		save_progress()
		profile_changed.emit()


func _resolve_combo_trial_key(fighter_id: String, move_index: int, move_id: String = "") -> String:
	var clean_id: String = move_id.strip_edges()
	if not clean_id.is_empty():
		return clean_id
	if move_index >= 0:
		var fd: FighterData = CombatDatabase.get_fighter_data(fighter_id)
		if fd != null and move_index < fd.moves.size() and fd.moves[move_index] != null:
			var resolved_id: String = fd.moves[move_index].move_id.strip_edges()
			if not resolved_id.is_empty():
				return resolved_id
	return "idx_%d" % move_index


func mark_combo_trial_completed(fighter_id: String, move_index: int, move_id: String = "") -> bool:
	var fid: String = fighter_id.strip_edges().to_lower()
	if fid.is_empty():
		return false
	var key: String = _resolve_combo_trial_key(fid, move_index, move_id)
	var list: Array = []
	var existing: Variant = combo_trials_completed.get(fid, null)
	if existing is Array:
		list = existing as Array
	else:
		combo_trials_completed[fid] = list
	if list.has(key):
		return false
	list.append(key)
	compute_investigator_rank()
	save_progress()
	profile_changed.emit()
	return true


func is_combo_trial_completed(fighter_id: String, move_index: int, move_id: String = "") -> bool:
	var fid: String = fighter_id.strip_edges().to_lower()
	if fid.is_empty() or not combo_trials_completed.has(fid):
		return false
	var existing: Variant = combo_trials_completed.get(fid, null)
	if not (existing is Array):
		return false
	var list: Array = existing as Array
	var key: String = _resolve_combo_trial_key(fid, move_index, move_id)
	if list.has(key):
		return true
	if move_index >= 0 and list.has("idx_%d" % move_index):
		return true
	return false


func get_fighter_trials_completed_count(fighter_id: String) -> int:
	var fid: String = fighter_id.strip_edges().to_lower()
	if fid.is_empty() or not combo_trials_completed.has(fid):
		return 0
	var existing: Variant = combo_trials_completed.get(fid, null)
	if existing is Array:
		return (existing as Array).size()
	return 0


func get_total_trials_completed_count() -> int:
	var total: int = 0
	for fid_v: Variant in combo_trials_completed.keys():
		var existing: Variant = combo_trials_completed.get(fid_v, null)
		if existing is Array:
			total += (existing as Array).size()
	return total


func mark_tutorial_lesson_completed(lesson_id: String, total_lessons: int = 8) -> bool:
	var clean_id: String = lesson_id.strip_edges()
	if clean_id.is_empty():
		return false
	var changed: bool = false
	if not tutorial_lessons_completed.has(clean_id):
		tutorial_lessons_completed.append(clean_id)
		changed = true
	if total_lessons > 0 and tutorial_lessons_completed.size() >= total_lessons and not tutorial_completed:
		tutorial_completed = true
		changed = true
	if changed:
		compute_investigator_rank()
		save_progress()
		profile_changed.emit()
	return changed


func mark_tutorial_completed() -> void:
	if tutorial_completed:
		return
	tutorial_completed = true
	compute_investigator_rank()
	save_progress()
	profile_changed.emit()


func is_tutorial_lesson_completed(lesson_id: String) -> bool:
	var clean_id: String = lesson_id.strip_edges()
	if clean_id.is_empty():
		return false
	return tutorial_lessons_completed.has(clean_id)


func get_tutorial_completed_count() -> int:
	return tutorial_lessons_completed.size()


func get_primary_fighter() -> String:
	if not fighter_usage.is_empty():
		var best_id: String = ""
		var best_count: int = 0
		for key_var: Variant in fighter_usage.keys():
			var count: int = int(fighter_usage.get(key_var, 0))
			if count > best_count:
				best_count = count
				best_id = str(key_var)
		if best_count > 0 and not best_id.is_empty():
			return _sanitize_hub_fighter(best_id)
	return _sanitize_hub_fighter(hub_fighter_id)


func _compare_fighter_record_rows(a: Dictionary, b: Dictionary) -> bool:
	var ap: int = int(a.get("played", 0))
	var bp: int = int(b.get("played", 0))
	if ap != bp:
		return ap > bp
	var aw: int = int(a.get("won", 0))
	var bw: int = int(b.get("won", 0))
	if aw != bw:
		return aw > bw
	return str(a.get("fighter_id", "")) < str(b.get("fighter_id", ""))


func get_sorted_fighter_records() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for fid_v: Variant in fighter_records.keys():
		var fid: String = str(fid_v).strip_edges().to_lower()
		if fid.is_empty():
			continue
		var rec_v: Variant = fighter_records.get(fid_v, null)
		if not (rec_v is Dictionary):
			continue
		var rec: Dictionary = rec_v as Dictionary
		var played: int = maxi(0, int(rec.get("played", 0)))
		var won: int = maxi(0, int(rec.get("won", 0)))
		var lost: int = maxi(0, int(rec.get("lost", 0)))
		var win_rate: float = (float(won) / float(played) * 100.0) if played > 0 else 0.0
		rows.append(
			{
				"fighter_id": fid,
				"played": played,
				"won": won,
				"lost": lost,
				"win_rate": win_rate,
				"max_combo": maxi(0, int(rec.get("max_combo", 0))),
				"max_damage_dealt": maxi(0, int(rec.get("max_damage_dealt", 0))),
			}
		)
	rows.sort_custom(Callable(self, "_compare_fighter_record_rows"))
	return rows


func get_recent_match_history(mode_filter: String = "all", fighter_filter: String = "all") -> Array[Dictionary]:
	var filter_clean: String = mode_filter.strip_edges().to_lower()
	if filter_clean.is_empty():
		filter_clean = "all"
	var fighter_clean: String = fighter_filter.strip_edges().to_lower()
	if fighter_clean.is_empty():
		fighter_clean = "all"
	var out: Array[Dictionary] = []
	for i: int in range(match_history.size() - 1, -1, -1):
		var entry: Dictionary = match_history[i]
		var entry_mode: String = str(entry.get("mode", "match")).strip_edges().to_lower()
		var include_entry: bool = true
		if filter_clean == "versus":
			include_entry = entry_mode == "match" or entry_mode == "versus"
		elif filter_clean == "tournament":
			include_entry = entry_mode == "tournament_bracket" or entry_mode == "tournament"
		if include_entry and fighter_clean != "all":
			var p1_f: String = str(entry.get("player_id", "")).strip_edges().to_lower()
			include_entry = p1_f == fighter_clean
		if include_entry:
			out.append(entry.duplicate(true))
	return out


func get_match_history_fighters() -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for i: int in range(match_history.size() - 1, -1, -1):
		var fid: String = str(match_history[i].get("player_id", "")).strip_edges().to_lower()
		if not fid.is_empty() and not seen.has(fid):
			seen[fid] = true
			out.append(fid)
	out.sort()
	return out


func get_avatar_info(avatar_id: String = "") -> Dictionary:
	var target: String = avatar_id.strip_edges().to_lower() if not avatar_id.is_empty() else agent_avatar
	for entry: Dictionary in AGENT_AVATARS:
		if str(entry.get("id", "")) == target:
			return entry
	return AGENT_AVATARS[0]


func _sanitize_equipped_accessories(raw_ids: Array[String]) -> Array[String]:
	var clean: Array[String] = []
	for item: String in raw_ids:
		var aid: String = item.strip_edges().to_lower()
		if aid.is_empty() or clean.has(aid):
			continue
		if GameDatabase.get_wardrobe_accessory(aid).is_empty():
			continue
		clean.append(aid)
		if clean.size() >= StatModifier.MAX_EQUIPPED_ACCESSORIES:
			break
	return clean


func get_active_wardrobe_modifiers() -> Array[StatModifier]:
	var out: Array[StatModifier] = []
	for acc: Dictionary in GameDatabase.WARDROBE_ACCESSORIES:
		var aid: String = str(acc.get("id", "")).strip_edges().to_lower()
		if aid.is_empty():
			continue
		var mod: StatModifier = StatModifier.make_wardrobe_accessory(aid)
		if mod != null and mod.modifier_id != "neutral":
			out.append(mod)
	return out


func get_composed_wardrobe_modifier() -> StatModifier:
	return StatModifier.compose(get_active_wardrobe_modifiers())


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


func apply_karma_choice(delta: int, label: String) -> void:
	karma_value += delta
	karma_label = label
	prologue_completed = true
	compute_investigator_rank()
	add_combo_points(5)
	unlock_trophy("prologue_clear")
	save_progress()
	profile_changed.emit()


func register_combo(combo_count: int) -> void:
	if combo_count > max_combo:
		max_combo = combo_count
		add_combo_points(1)
		compute_investigator_rank()
		mark_progress_dirty()
		profile_changed.emit()
	if combo_count >= 5:
		unlock_trophy("fatality_mokujin")


func add_combo_points(amount: int) -> void:
	if amount <= 0:
		return
	combo_points += amount
	combo_points_changed.emit(combo_points)
	mark_progress_dirty()


func record_char_hit(char_id: String, points: int = 1) -> void:
	hits_by_char[char_id] = int(hits_by_char.get(char_id, 0)) + 1
	combo_points += points
	combo_points_changed.emit(combo_points)
	mark_progress_dirty()


func is_combo_unlocked(combo_id: String) -> bool:
	if combo_id.is_empty():
		return true
	if unlocked_combos.has(combo_id):
		return true
	var info: Dictionary = CombatDatabase.get_combo_info(combo_id)
	return bool(info.get("default_unlocked", false))


func unlock_combo(combo_id: String, spend_cost: bool = true) -> bool:
	if unlocked_combos.has(combo_id):
		return false
	var info: Dictionary = CombatDatabase.get_combo_info(combo_id)
	if info.is_empty():
		return false
	var cost: int = int(info.get("cost", 0))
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
	compute_investigator_rank()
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
	compute_investigator_rank()
	save_progress()
	dossier_unlocked.emit(dossier_id)
	profile_changed.emit()
	return true


func unlock_trophy(trophy_id: String) -> bool:
	if trophies_unlocked.has(trophy_id):
		return false
	trophies_unlocked.append(trophy_id)
	compute_investigator_rank()
	mark_progress_dirty()
	trophy_unlocked.emit(trophy_id)
	profile_changed.emit()
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").emit_trophy_unlocked(trophy_id)
	if has_node("/root/SteamManager"):
		get_node("/root/SteamManager").unlock_achievement(trophy_id)
	return true


func set_setting(key: String, value: Variant) -> void:
	var need_video: bool = false
	match key:
		"bloom_enabled":
			bloom_enabled = bool(value)
		"ssao_enabled":
			ssao_enabled = bool(value)
		"ssil_enabled":
			ssil_enabled = bool(value)
		"sdfgi_enabled":
			sdfgi_enabled = bool(value)
		"volumetric_fog_enabled":
			volumetric_fog_enabled = bool(value)
		"tonemap_mode":
			tonemap_mode = "aces" if str(value).to_lower() == "aces" else "agx"
		"outline_enabled":
			outline_enabled = bool(value)
		"gore_enabled":
			gore_enabled = bool(value)
		"auto_camera":
			auto_camera = bool(value)
		"tournament_cam_mode":
			tournament_cam_mode = int(value)
		"resolution_index":
			resolution_index = clampi(int(value), 0, VIDEO_RESOLUTIONS.size() - 1)
			need_video = true
		"window_mode":
			var wm: String = str(value).to_lower()
			window_mode = wm if (wm == "windowed" or wm == "borderless" or wm == "fullscreen") else "windowed"
			need_video = true
		"scaling_3d_mode":
			var sm: String = str(value).to_lower()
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
		"master_volume":
			master_volume = clampf(float(value), 0.0, 1.0)
		"music_volume":
			music_volume = clampf(float(value), 0.0, 1.0)
		"sfx_volume":
			sfx_volume = clampf(float(value), 0.0, 1.0)
		"voice_volume":
			voice_volume = clampf(float(value), 0.0, 1.0)
		"ambience_volume":
			ambience_volume = clampf(float(value), 0.0, 1.0)
		"ui_volume":
			ui_volume = clampf(float(value), 0.0, 1.0)
		"music_muted":
			music_muted = bool(value)
		"autoplay_title_music":
			autoplay_title_music = bool(value)
		"input_preset":
			input_preset = "keyboard_only" if str(value) == "keyboard_only" else "pc_primary"
			if has_node("/root/InputManager"):
				var im: Node = get_node("/root/InputManager")
				if str(im.get("current_preset")) != input_preset:
					im.call("set_pc_preset", input_preset)
		"stick_deadzone":
			stick_deadzone = clampf(float(value), 0.10, 0.50)
			if has_node("/root/InputManager"):
				var im: Node = get_node("/root/InputManager")
				if not is_equal_approx(float(im.get("stick_deadzone")), stick_deadzone):
					im.call("set_stick_deadzone", stick_deadzone)
		"vibration_enabled":
			vibration_enabled = bool(value)
			if has_node("/root/InputManager"):
				var im: Node = get_node("/root/InputManager")
				im.set("vibration_enabled", vibration_enabled)
		"custom_bindings":
			custom_bindings = CustomBindingNormalizer.normalize_custom_bindings(value)
		"screen_shake_percent":
			screen_shake_percent = clampf(float(value), 0.0, 1.0)
		"reduce_flash_enabled":
			reduce_flash_enabled = bool(value)
		"locale":
			set_locale(str(value), true)
			return
		"high_contrast_enabled":
			high_contrast_enabled = bool(value)
		"ui_text_scale":
			ui_text_scale = clampf(float(value), UI_TEXT_SCALE_MIN, UI_TEXT_SCALE_MAX)
		"captions_enabled":
			captions_enabled = bool(value)
		"sfx_captions_enabled":
			sfx_captions_enabled = bool(value)
		"caption_scale":
			caption_scale = clampf(float(value), CAPTION_SCALE_MIN, CAPTION_SCALE_MAX)
		"extended_notification_duration_enabled":
			extended_notification_duration_enabled = bool(value)
		_:
			return
	if need_video:
		apply_video_settings()
	var save_err: Error = save_settings()
	if save_err != OK:
		printerr("[GameState] set_setting(%s): salvataggio impostazioni non riuscito" % key)
	settings_changed.emit()


func get_notification_duration(base_duration: float, kind: String = "toast") -> float:
	var min_floor: float = BANNER_MIN_DURATION if kind == "banner" else TOAST_MIN_DURATION
	var effective: float = maxf(base_duration, min_floor)
	if extended_notification_duration_enabled:
		effective *= EXTENDED_NOTIFICATION_MULTIPLIER
	return effective


func get_toast_duration(base_duration: float = TOAST_MIN_DURATION) -> float:
	return get_notification_duration(base_duration, "toast")


func get_banner_duration(base_duration: float = BANNER_MIN_DURATION) -> float:
	return get_notification_duration(base_duration, "banner")
