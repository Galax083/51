class_name TrainingSessionController
extends RefCounted

## Controller persistente per preset multi-slot della Stanza dell'Allenamento 04.
## Salva e carica preset per matchup sotto `user://training_presets/` con metadati
## di versione schema, clamp coordinate nei bounds dell'arena, validazione move_id
## e fallback sicuro in caso di file corrotti o incompatibili.
## Le letture/scritture disco e la serializzazione JSON avvengono solo su azioni
## esplicite (save/load/list/delete), mai durante i frame di combattimento.

const SCHEMA_VERSION: int = 1
const DEFAULT_BASE_DIR: String = "user://training_presets"
const DEFAULT_PRESET_NAME: String = "Quick Setup"
const MAX_PRESET_NAME_LEN: int = 36
const WALL_CLAMP_MARGIN: float = 0.55

var base_dir: String = DEFAULT_BASE_DIR


func _init(custom_base_dir: String = "") -> void:
	if not custom_base_dir.is_empty():
		base_dir = custom_base_dir


static func build_matchup_key(p1_id: String, p2_id: String) -> String:
	var a: String = sanitize_slug(p1_id, "p1")
	var b: String = sanitize_slug(p2_id, "p2")
	return "%s__vs__%s" % [a, b]


static func sanitize_slug(raw: String, fallback: String = "preset") -> String:
	var src: String = raw.strip_edges().to_lower()
	var out: String = ""
	var prev_us: bool = false
	for i: int in range(src.length()):
		var ch: String = src.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_alnum: bool = (code >= 97 and code <= 122) or (code >= 48 and code <= 57)
		if is_alnum:
			out += ch
			prev_us = false
		elif not prev_us and not out.is_empty():
			out += "_"
			prev_us = true
	out = out.trim_suffix("_")
	if out.length() > 48:
		out = out.substr(0, 48).trim_suffix("_")
	return out if not out.is_empty() else fallback


func get_matchup_dir(matchup_key: String) -> String:
	var safe_matchup: String = sanitize_slug(matchup_key, "default_matchup")
	return base_dir.path_join(safe_matchup)


func get_preset_path(matchup_key: String, preset_id_or_name: String) -> String:
	var slug: String = sanitize_slug(preset_id_or_name, "preset")
	return get_matchup_dir(matchup_key).path_join("%s.json" % slug)


func capture_preset(
	preset_name: String,
	player: FighterActor,
	dummy: FighterActor,
	arena_cam: ArenaCameraController = null,
	reversal_ctrl: TrainingReversalController = null,
	arena_id: String = "",
	spawn_preset: String = "center"
) -> Dictionary:
	if player == null or dummy == null:
		return {}
	var clean_name: String = preset_name.strip_edges()
	if clean_name.is_empty():
		clean_name = DEFAULT_PRESET_NAME
	if clean_name.length() > MAX_PRESET_NAME_LEN:
		clean_name = clean_name.substr(0, MAX_PRESET_NAME_LEN)
	var matchup_key: String = build_matchup_key(player.fighter_id, dummy.fighter_id)
	var preset_id: String = sanitize_slug(clean_name, "preset")
	var cam_orbit: Dictionary = {}
	if arena_cam != null and is_instance_valid(arena_cam) and arena_cam.has_method("capture_orbit_state"):
		cam_orbit = arena_cam.capture_orbit_state()
	var rev_data: Dictionary = {}
	if reversal_ctrl != null:
		rev_data = reversal_ctrl.to_preset_dict()
	return {
		"schema_version": SCHEMA_VERSION,
		"preset_id": preset_id,
		"preset_name": clean_name,
		"matchup_key": matchup_key,
		"arena_id": arena_id,
		"spawn_preset": spawn_preset,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"p1": _serialize_fighter_snapshot(player.capture_training_snapshot()),
		"p2": _serialize_fighter_snapshot(dummy.capture_training_snapshot()),
		"camera_orbit": cam_orbit,
		"reversal": rev_data,
	}


func save_preset(preset_data: Dictionary) -> bool:
	if preset_data.is_empty():
		return false
	var matchup_key: String = str(preset_data.get("matchup_key", ""))
	var preset_id: String = sanitize_slug(str(preset_data.get("preset_id", preset_data.get("preset_name", ""))), "")
	if matchup_key.is_empty() or preset_id.is_empty():
		push_warning("[TrainingSessionController] Missing matchup_key or preset_id on save.")
		return false
	var dir_path: String = get_matchup_dir(matchup_key)
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(dir_path)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		push_warning("[TrainingSessionController] Cannot create preset directory '%s' (err=%d)." % [dir_path, mk_err])
		return false
	var target_path: String = get_preset_path(matchup_key, preset_id)
	var tmp_path: String = "%s.tmp" % target_path
	var json_text: String = JSON.stringify(preset_data, "\t")
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("[TrainingSessionController] Cannot open temp preset file '%s'." % tmp_path)
		return false
	file.store_string(json_text)
	file.flush()
	file.close()
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_target: String = ProjectSettings.globalize_path(target_path)
	if FileAccess.file_exists(target_path):
		DirAccess.remove_absolute(abs_target)
	var ren_err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if ren_err != OK:
		push_warning("[TrainingSessionController] Atomic rename failed for '%s' (err=%d)." % [target_path, ren_err])
		return false
	return true


func list_presets(matchup_key: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var dir_path: String = get_matchup_dir(matchup_key)
	if not DirAccess.dir_exists_absolute(dir_path):
		return results
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return results
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with(".json"):
			var full_path: String = dir_path.path_join(entry)
			var parsed: Dictionary = _read_and_validate_file(full_path)
			if not parsed.is_empty():
				(
					results
					. append(
						{
							"preset_id": str(parsed.get("preset_id", entry.trim_suffix(".json"))),
							"preset_name": str(parsed.get("preset_name", entry.trim_suffix(".json"))),
							"saved_at_unix": int(parsed.get("saved_at_unix", 0)),
							"path": full_path,
						}
					)
				)
		entry = dir.get_next()
	dir.list_dir_end()
	results.sort_custom(_sort_preset_entries)
	return results


func load_preset(matchup_key: String, preset_id_or_name: String) -> Dictionary:
	var target_path: String = get_preset_path(matchup_key, preset_id_or_name)
	if not FileAccess.file_exists(target_path):
		push_warning("[TrainingSessionController] Preset file not found: '%s'." % target_path)
		return {}
	return _read_and_validate_file(target_path)


func load_preset_from_path(file_path: String) -> Dictionary:
	if file_path.is_empty() or not FileAccess.file_exists(file_path):
		push_warning("[TrainingSessionController] Preset path not found: '%s'." % file_path)
		return {}
	return _read_and_validate_file(file_path)


func delete_preset(matchup_key: String, preset_id_or_name: String) -> bool:
	var target_path: String = get_preset_path(matchup_key, preset_id_or_name)
	if not FileAccess.file_exists(target_path):
		return false
	var abs_target: String = ProjectSettings.globalize_path(target_path)
	return DirAccess.remove_absolute(abs_target) == OK


func sanitize_fighter_snapshot(
	raw_snap: Dictionary, fighter_data: FighterData, bounds_radius: float, bounds_rect: Vector2, fallback_pos: Vector3
) -> Dictionary:
	var out: Dictionary = {}
	out["fighter_id"] = str(raw_snap.get("fighter_id", ""))
	var raw_pos: Vector3 = _parse_vector3(raw_snap.get("position", null), fallback_pos)
	out["position"] = clamp_position_to_arena(raw_pos, bounds_radius, bounds_rect)
	out["facing_yaw"] = _sanitize_float(raw_snap.get("facing_yaw", 0.0), 0.0)
	out["form_index"] = maxi(0, int(raw_snap.get("form_index", 0)))
	out["active_form_id"] = str(raw_snap.get("active_form_id", ""))
	var raw_sim: Variant = raw_snap.get("sim", {})
	var clean_sim: Dictionary = {}
	if raw_sim is Dictionary:
		clean_sim = (raw_sim as Dictionary).duplicate(true)
		var mid: String = str(clean_sim.get("active_move_id", ""))
		if not mid.is_empty():
			if fighter_data == null or fighter_data.get_move_by_id(mid) == null:
				push_warning("[TrainingSessionController] Stale or unknown move_id '%s' cleared on preset load." % mid)
				clean_sim["active_move_id"] = ""
				clean_sim["in_active_window"] = false
				clean_sim["state"] = int(FighterSimulation.State.IDLE_MOVE)
	out["sim"] = clean_sim
	return out


func apply_preset_to_session(
	preset: Dictionary,
	player: FighterActor,
	dummy: FighterActor,
	arena_cam: ArenaCameraController,
	reversal_ctrl: TrainingReversalController,
	bounds_radius: float,
	bounds_rect: Vector2
) -> bool:
	if preset.is_empty() or player == null or dummy == null:
		return false
	var raw_p1: Variant = preset.get("p1", {})
	var raw_p2: Variant = preset.get("p2", {})
	if not (raw_p1 is Dictionary) or not (raw_p2 is Dictionary):
		return false
	var p1_clean: Dictionary = sanitize_fighter_snapshot(
		raw_p1 as Dictionary, player.fighter_data, bounds_radius, bounds_rect, Vector3(-2.8, 0.02, 0.0)
	)
	var p2_clean: Dictionary = sanitize_fighter_snapshot(
		raw_p2 as Dictionary, dummy.fighter_data, bounds_radius, bounds_rect, Vector3(2.8, 0.02, 0.0)
	)
	player.apply_training_snapshot(p1_clean)
	dummy.apply_training_snapshot(p2_clean)
	if arena_cam != null and is_instance_valid(arena_cam) and arena_cam.has_method("apply_orbit_state"):
		var raw_cam: Variant = preset.get("camera_orbit", {})
		if raw_cam is Dictionary and not (raw_cam as Dictionary).is_empty():
			arena_cam.apply_orbit_state(raw_cam as Dictionary)
	if reversal_ctrl != null:
		var raw_rev: Variant = preset.get("reversal", {})
		if raw_rev is Dictionary and not (raw_rev as Dictionary).is_empty():
			reversal_ctrl.from_preset_dict(raw_rev as Dictionary)
	return true


static func clamp_position_to_arena(pos: Vector3, bounds_radius: float, bounds_rect: Vector2) -> Vector3:
	var x: float = _sanitize_float(pos.x, 0.0)
	var y: float = clampf(_sanitize_float(pos.y, 0.02), 0.02, 6.0)
	var z: float = _sanitize_float(pos.z, 0.0)
	if bounds_rect.x > 0.1 and bounds_rect.y > 0.1:
		var lim_x: float = maxf(1.0, bounds_rect.x - WALL_CLAMP_MARGIN)
		var lim_z: float = maxf(1.0, bounds_rect.y - WALL_CLAMP_MARGIN)
		x = clampf(x, -lim_x, lim_x)
		z = clampf(z, -lim_z, lim_z)
	else:
		var lim_r: float = maxf(1.5, _sanitize_float(bounds_radius, 8.8) - WALL_CLAMP_MARGIN)
		var xz: Vector2 = Vector2(x, z)
		if xz.length() > lim_r:
			xz = xz.normalized() * lim_r
			x = xz.x
			z = xz.y
	return Vector3(x, y, z)


func _read_and_validate_file(file_path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(file_path)
	if text.strip_edges().is_empty():
		push_warning("[TrainingSessionController] Empty preset file '%s'." % file_path)
		return {}
	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(text)
	if parse_err != OK:
		push_warning(
			(
				"[TrainingSessionController] Corrupt preset JSON '%s' (line %d: %s)."
				% [file_path, json.get_error_line(), json.get_error_message()]
			)
		)
		return {}
	var data: Variant = json.data
	if not (data is Dictionary):
		push_warning("[TrainingSessionController] Preset root is not a Dictionary in '%s'." % file_path)
		return {}
	var dict: Dictionary = data as Dictionary
	var ver: int = int(dict.get("schema_version", -1))
	if ver != SCHEMA_VERSION:
		push_warning(
			(
				"[TrainingSessionController] Incompatible preset schema_version=%d (expected %d) in '%s'."
				% [ver, SCHEMA_VERSION, file_path]
			)
		)
		return {}
	var p1_v: Variant = dict.get("p1", null)
	var p2_v: Variant = dict.get("p2", null)
	if not (p1_v is Dictionary) or not (p2_v is Dictionary):
		push_warning("[TrainingSessionController] Preset missing valid p1/p2 sections in '%s'." % file_path)
		return {}
	return dict


func _serialize_fighter_snapshot(snap: Dictionary) -> Dictionary:
	var out: Dictionary = snap.duplicate(true)
	var pos_v: Variant = out.get("position", Vector3.ZERO)
	if pos_v is Vector3:
		var p: Vector3 = pos_v as Vector3
		out["position"] = [p.x, p.y, p.z]
	return out


static func _parse_vector3(val: Variant, fallback: Vector3) -> Vector3:
	if val is Vector3:
		return val as Vector3
	if val is Array:
		var arr: Array = val as Array
		if arr.size() >= 3:
			return Vector3(
				_sanitize_float(arr[0], fallback.x),
				_sanitize_float(arr[1], fallback.y),
				_sanitize_float(arr[2], fallback.z)
			)
	return fallback


static func _sanitize_float(val: Variant, fallback: float) -> float:
	var f: float = float(val) if (val is float or val is int) else fallback
	if is_nan(f) or is_inf(f):
		return fallback
	return f


static func _sort_preset_entries(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("preset_name", "")).naturalnocasecmp_to(str(b.get("preset_name", ""))) < 0
