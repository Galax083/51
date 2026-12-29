class_name StudioOverridesLoader
extends RefCounted

## Loader runtime non distruttivo per gli override di SLA Studio (`Alpha 0.6.1`).
## Fallback 100% trasparente ai default procedurali di Alpha 0.6 se i file non esistono.

const AUDIO_MAPPING_PATH: String = "res://data/audio_mapping.json"
const VISUAL_OVERRIDES_DIR: String = "res://data/studio_overrides/visual"
const CORE_OVERRIDES_DIR: String = "res://data/studio_overrides/core"
const ALLOWED_AUDIO_BUSES: Array[String] = ["Master", "SFX", "BGM", "UI", "Ambient"]
const ALLOWED_AUDIO_PREFIXES: Array[String] = ["res://assets/audio/"]
const ALLOWED_AUDIO_EXTENSIONS: Array[String] = [".wav"]
const AUDIO_PATH_KEYS: Array[String] = ["resource_path", "file", "path"]

const VISUAL_OVERRIDE_FILES: Array[String] = [
	"combat_timings",
	"vfx_presets",
	"hitfeel_physics",
]
const CORE_OVERRIDE_FILES: Array[String] = [
	"moveset_balance",
	"accessories_balance",
	"utility_ai_profiles",
]
const MIN_SPAWN_CLEAR_RADIUS: float = 2.4


static func load_json_safe(res_path: String) -> Dictionary:
	if res_path.is_empty() or not FileAccess.file_exists(res_path):
		return {}
	var file: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	while text.begins_with("\ufeff"):
		text = text.substr(1)
	if text.strip_edges().is_empty():
		return {}
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return {}
	if not (json.data is Dictionary):
		return {}
	var data: Dictionary = json.data as Dictionary
	if _has_invalid_number(data):
		return {}
	return data


static func load_audio_mapping(res_path: String = AUDIO_MAPPING_PATH) -> Dictionary:
	var raw: Dictionary = load_json_safe(res_path)
	if raw.is_empty():
		return {}
	return validate_audio_mapping_dict(raw)


static func validate_audio_mapping_dict(raw: Dictionary) -> Dictionary:
	var source: Dictionary = raw
	if raw.has("events") and raw["events"] is Dictionary:
		source = raw["events"] as Dictionary
	var validated: Dictionary = {}
	for raw_key: Variant in source.keys():
		if not (raw_key is String):
			continue
		var signal_id: String = (raw_key as String).strip_edges()
		if signal_id.is_empty():
			continue
		var entry_var: Variant = source[raw_key]
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		if _has_invalid_number(entry):
			continue
		var bus_var: Variant = entry.get("bus", "")
		if not (bus_var is String):
			continue
		var bus_name: String = (bus_var as String).strip_edges()
		if not ALLOWED_AUDIO_BUSES.has(bus_name):
			continue
		var vol_var: Variant = entry.get("volume_db", null)
		if not (vol_var is float or vol_var is int):
			continue
		var volume_db: float = float(vol_var)
		if is_nan(volume_db) or is_inf(volume_db) or volume_db < -60.0 or volume_db > 0.0:
			continue
		var res_path_str: String = _extract_resource_path(entry)
		if res_path_str.is_empty():
			continue
		var pitch_min: float = _to_finite_float(entry.get("pitch_min", 1.0), 1.0)
		var pitch_max: float = _to_finite_float(entry.get("pitch_max", 1.0), 1.0)
		if pitch_min <= 0.0:
			pitch_min = 1.0
		if pitch_max < pitch_min:
			pitch_max = pitch_min
		validated[signal_id] = {
			"resource_path": res_path_str,
			"bus": bus_name,
			"volume_db": volume_db,
			"pitch_min": pitch_min,
			"pitch_max": pitch_max,
		}
	return validated


static func load_visual_overrides() -> Dictionary:
	var result: Dictionary = {}
	for key_name: String in VISUAL_OVERRIDE_FILES:
		var path: String = "%s/%s.json" % [VISUAL_OVERRIDES_DIR, key_name]
		var data: Dictionary = load_json_safe(path)
		if data.is_empty():
			continue
		if key_name == "hitfeel_physics" and not _is_valid_hitfeel_physics(data):
			continue
		result[key_name] = data
	return result


static func load_core_overrides() -> Dictionary:
	var result: Dictionary = {}
	for key_name: String in CORE_OVERRIDE_FILES:
		var path: String = "%s/%s.json" % [CORE_OVERRIDES_DIR, key_name]
		var data: Dictionary = load_json_safe(path)
		if data.is_empty():
			continue
		result[key_name] = data
	return result


static func has_any_overrides() -> bool:
	return (
		not load_audio_mapping().is_empty()
		or not load_visual_overrides().is_empty()
		or not load_core_overrides().is_empty()
	)


static func is_safe_res_path(
	raw_path: String, allowed_prefixes: Array[String], allowed_extensions: Array[String]
) -> bool:
	if raw_path.is_empty() or raw_path != raw_path.strip_edges():
		return false
	for i: int in range(raw_path.length()):
		var code: int = raw_path.unicode_at(i)
		if code < 32 or code == 127:
			return false
	if not raw_path.begins_with("res://") or raw_path.contains("\\"):
		return false
	var rel: String = raw_path.substr(6)
	if rel.is_empty() or rel.begins_with("/") or rel.ends_with("/") or rel.contains("://"):
		return false
	for seg: String in rel.split("/"):
		if seg.is_empty() or seg == "." or seg == "..":
			return false
	if allowed_prefixes.is_empty() or allowed_extensions.is_empty():
		return false
	var prefix_ok: bool = false
	for prefix: String in allowed_prefixes:
		if not prefix.begins_with("res://") or not raw_path.begins_with(prefix):
			continue
		if raw_path.length() <= prefix.length():
			continue
		if not prefix.ends_with("/") and raw_path.substr(prefix.length(), 1) != "/":
			continue
		prefix_ok = true
		break
	if not prefix_ok:
		return false
	var lower_path: String = raw_path.to_lower()
	var filename: String = lower_path.get_file()
	for ext: String in allowed_extensions:
		var norm_ext: String = ext.to_lower()
		if not norm_ext.begins_with("."):
			norm_ext = "." + norm_ext
		if lower_path.ends_with(norm_ext) and filename.length() > norm_ext.length():
			return true
	return false


static func _extract_resource_path(entry: Dictionary) -> String:
	var resolved: String = ""
	for key: String in AUDIO_PATH_KEYS:
		if not entry.has(key):
			continue
		var val_var: Variant = entry.get(key, null)
		if not (val_var is String):
			return ""
		var candidate: String = val_var as String
		if not is_safe_res_path(candidate, ALLOWED_AUDIO_PREFIXES, ALLOWED_AUDIO_EXTENSIONS):
			return ""
		if resolved.is_empty():
			resolved = candidate
		elif candidate != resolved:
			return ""
	return resolved


static func _is_valid_hitfeel_physics(data: Dictionary) -> bool:
	var radius_var: Variant = data.get("spawn_clear_radius", null)
	if not (radius_var is float or radius_var is int):
		return false
	var radius: float = float(radius_var)
	if is_nan(radius) or is_inf(radius) or radius < MIN_SPAWN_CLEAR_RADIUS:
		return false
	var reset_var: Variant = data.get("reset_sleeping", null)
	if not (reset_var is bool) or not (reset_var as bool):
		return false
	return true


static func _to_finite_float(value: Variant, fallback: float) -> float:
	if value is float:
		var f: float = value as float
		if not is_nan(f) and not is_inf(f):
			return f
	elif value is int:
		return float(value as int)
	return fallback


static func _has_invalid_number(value: Variant) -> bool:
	if value is float:
		var f: float = value as float
		return is_nan(f) or is_inf(f)
	if value is Dictionary:
		var dict: Dictionary = value as Dictionary
		for k: Variant in dict.keys():
			if _has_invalid_number(k) or _has_invalid_number(dict[k]):
				return true
		return false
	if value is Array:
		var arr: Array = value as Array
		for item: Variant in arr:
			if _has_invalid_number(item):
				return true
		return false
	return false
