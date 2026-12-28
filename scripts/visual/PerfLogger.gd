class_name PerfLogger
extends RefCounted

## Logger diagnostico delle prestazioni e degli eventi (file + buffer live per Dev Op).

const LOG_DIR := "user://logs"
const LOG_PATH := "user://logs/slaughter_perf.log"
const MAX_RING_LINES := 60
const MAX_FILE_BYTES := 262144

static var _initialized: bool = false
static var _ring: PackedStringArray = PackedStringArray()
static var _last_spike_ms: int = 0


static func init_session() -> void:
	if _initialized:
		return
	_initialized = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
	if FileAccess.file_exists(LOG_PATH):
		var f_check := FileAccess.open(LOG_PATH, FileAccess.READ)
		if f_check != null and f_check.get_length() > MAX_FILE_BYTES:
			f_check.close()
			var f_reset := FileAccess.open(LOG_PATH, FileAccess.WRITE)
			if f_reset != null:
				f_reset.store_line("=== LOG ROTATED ===")
				f_reset.close()
		elif f_check != null:
			f_check.close()
	var ver := str(ProjectSettings.get_setting("application/config/version", "Beta 1"))
	var adapter := RenderingServer.get_video_adapter_name()
	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
	log_event("BOOT", "Session start | ver=%s | os=%s | renderer=%s | gpu=%s" % [ver, OS.get_name(), renderer, adapter])


static func _timestamp() -> String:
	var t := Time.get_time_dict_from_system()
	return "%02d:%02d:%02d" % [int(t.get("hour", 0)), int(t.get("minute", 0)), int(t.get("second", 0))]


static func log_event(tag: String, msg: String) -> void:
	if not _initialized:
		init_session()
	var line := "[%s][%s] %s" % [_timestamp(), tag, msg]
	_ring.append(line)
	if _ring.size() > MAX_RING_LINES:
		_ring.remove_at(0)
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(LOG_PATH) else FileAccess.WRITE
	var f := FileAccess.open(LOG_PATH, mode)
	if f != null:
		f.seek_end()
		f.store_line(line)
		f.close()


static func log_spike(
	fps: int, frame_ms: float, draw_calls: int, prims: int, scene_name: String, flags: String
) -> void:
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_spike_ms < 1500:
		return
	_last_spike_ms = now_ms
	log_event(
		"SPIKE", "fps=%d ms=%.1f dc=%d prim=%d scene=%s %s" % [fps, frame_ms, draw_calls, prims, scene_name, flags]
	)


static func dump_snapshot(snap: Dictionary) -> String:
	log_event(
		"SNAPSHOT",
		(
			"fps=%s ms=%.2f dc=%s prim=%s vram=%.1fMB shadow=%s scene=%s"
			% [
				str(snap.get("fps", 0)),
				float(snap.get("frame_time_ms", 0.0)),
				str(snap.get("draw_calls", 0)),
				str(snap.get("primitives", 0)),
				float(snap.get("vram_mb", 0.0)),
				str(snap.get("shadow_lights", 0)),
				str(snap.get("active_scene", "none")),
			]
		)
	)
	return get_log_file_path()


static func get_recent_lines(max_lines: int = 10) -> PackedStringArray:
	if _ring.is_empty():
		return PackedStringArray()
	var start := maxi(0, _ring.size() - max_lines)
	return _ring.slice(start, _ring.size())


static func get_log_file_path() -> String:
	return ProjectSettings.globalize_path(LOG_PATH)
