class_name ReproSnapshotExporter
extends RefCounted

## Esporta snapshot diagnostici JSON + PNG (`SLA Debug Suite`, F9).
## Fallback automatico da `res://tmp/debug_dumps` a `user://debug_dumps` su build esportate.

const PRIMARY_DUMP_DIR: String = "res://tmp/debug_dumps"
const FALLBACK_DUMP_DIR: String = "user://debug_dumps"
const WEAPONS_CATALOG_PATH: String = "res://data/studio_overrides/weapons_catalog.json"


static func export_snapshot(tree: SceneTree, extra_context: Dictionary = {}) -> Dictionary:
	var out_dir: String = _resolve_writable_dir()
	var ts: String = _make_timestamp()
	var json_path: String = out_dir.path_join("snapshot_%s.json" % ts)
	var png_path: String = ""

	if tree != null and tree.root != null and DisplayServer.get_name() != "headless":
		var vp: Viewport = tree.root.get_viewport()
		if vp != null and vp.get_texture() != null:
			var img: Image = vp.get_texture().get_image()
			if img != null:
				var candidate_png: String = out_dir.path_join("snapshot_%s.png" % ts)
				if img.save_png(candidate_png) == OK:
					png_path = candidate_png

	var active_scene_str: String = "none"
	var scene_root: Node = null
	if tree != null and tree.current_scene != null:
		scene_root = tree.current_scene
		active_scene_str = (
			scene_root.scene_file_path if not scene_root.scene_file_path.is_empty() else str(scene_root.name)
		)

	var metrics: Dictionary = _collect_metrics(active_scene_str, extra_context)
	var fighters_data: Array[Dictionary] = []
	var arena_bounds: Dictionary = {"bounds_radius": 0.0, "bounds_rect": [0.0, 0.0]}
	if scene_root != null:
		_collect_fighters_info(scene_root, fighters_data, arena_bounds)

	var watchdog_info: Dictionary = _collect_watchdog_info(tree)
	var eb_events: Array[Dictionary] = []
	if tree != null and tree.root != null and tree.root.has_node("EventBus"):
		var eb: Node = tree.root.get_node("EventBus")
		if eb.has_method("get_recent_events"):
			var raw_events: Variant = eb.call("get_recent_events", "")
			if raw_events is Array:
				for item: Variant in raw_events as Array:
					if item is Dictionary:
						eb_events.append(item as Dictionary)

	var payload: Dictionary = {
		"timestamp": ts,
		"version": str(ProjectSettings.get_setting("application/config/version", "Alpha 0.6")),
		"active_scene": active_scene_str,
		"metrics": metrics,
		"fighters": fighters_data,
		"arena_bounds": arena_bounds,
		"siag_overrides": _collect_siag_overrides(),
		"watchdog": watchdog_info,
		"event_bus_recent": eb_events,
		"extra_context": extra_context,
	}

	var ok: bool = false
	var file: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "  "))
		file.close()
		ok = true

	PerfLogger.dump_snapshot(metrics)
	return {
		"ok": ok,
		"json_path": json_path,
		"png_path": png_path,
		"dir": out_dir,
		"timestamp": ts,
	}


static func _resolve_writable_dir() -> String:
	if OS.has_feature("editor"):
		var primary_abs: String = ProjectSettings.globalize_path(PRIMARY_DUMP_DIR)
		if _ensure_dir_writable(primary_abs):
			return primary_abs
	var fallback_abs: String = ProjectSettings.globalize_path(FALLBACK_DUMP_DIR)
	_ensure_dir_writable(fallback_abs)
	return fallback_abs


static func _ensure_dir_writable(abs_dir: String) -> bool:
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(abs_dir):
		return false
	var probe_path: String = abs_dir.path_join(".write_probe")
	var f: FileAccess = FileAccess.open(probe_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("ok")
	f.close()
	DirAccess.remove_absolute(probe_path)
	return true


static func _make_timestamp() -> String:
	var dt: Dictionary = Time.get_datetime_dict_from_system()
	var ms: int = Time.get_ticks_msec() % 1000
	return (
		"%04d%02d%02d_%02d%02d%02d_%03d"
		% [
			int(dt.get("year", 2026)),
			int(dt.get("month", 1)),
			int(dt.get("day", 1)),
			int(dt.get("hour", 0)),
			int(dt.get("minute", 0)),
			int(dt.get("second", 0)),
			ms,
		]
	)


static func _collect_metrics(active_scene_str: String, extra_context: Dictionary) -> Dictionary:
	var fps: int = int(Performance.get_monitor(Performance.TIME_FPS))
	var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var p99_ms: float = float(extra_context.get("p99_ms", frame_ms))
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram_mb: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var object_count: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var orphan_nodes: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	return {
		"fps": fps,
		"frame_ms": frame_ms,
		"frame_time_ms": frame_ms,
		"p99_ms": p99_ms,
		"draw_calls": draw_calls,
		"primitives": primitives,
		"vram_mb": vram_mb,
		"object_count": object_count,
		"orphan_nodes": orphan_nodes,
		"active_scene": active_scene_str,
	}


static func _collect_fighters_info(scene_root: Node, out_fighters: Array[Dictionary], arena_bounds: Dictionary) -> void:
	var stack: Array[Node] = [scene_root]
	var bounds_captured: bool = false
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if not is_instance_valid(node):
			continue
		if node is FighterActor:
			var f: FighterActor = node as FighterActor
			if not bounds_captured:
				bounds_captured = true
				arena_bounds["bounds_radius"] = f.bounds_radius
				arena_bounds["bounds_rect"] = [f.bounds_rect.x, f.bounds_rect.y]
			var mv: Dictionary = f.get_current_move()
			var weapon_dbg: Dictionary = {}
			if f.has_method("get_weapon_debug_state"):
				var wvar: Variant = f.call("get_weapon_debug_state")
				if wvar is Dictionary:
					weapon_dbg = _sanitize_for_json(wvar as Dictionary) as Dictionary
			var pos: Vector3 = f.global_position
			var vel: Vector3 = f.velocity
			(
				out_fighters
				. append(
					{
						"name": str(f.name),
						"fighter_id": f.fighter_id,
						"player_slot": f.player_slot,
						"is_ai": f.is_ai,
						"hp": f.hp,
						"max_hp": f.sim.max_hp if f.sim != null else 1000.0,
						"sp": f.sp,
						"jp": f.jp,
						"guard_meter": f.sim.guard_meter if f.sim != null else 0.0,
						"position": [pos.x, pos.y, pos.z],
						"velocity": [vel.x, vel.y, vel.z],
						"fsm_state": f.get_state_name(),
						"move_id": str(mv.get("id", mv.get("move_id", ""))),
						"weapon": weapon_dbg,
					}
				)
			)
		for i: int in range(node.get_child_count()):
			stack.append(node.get_child(i))


static func _collect_siag_overrides() -> Dictionary:
	var visual_ov: Dictionary = StudioOverridesLoader.load_visual_overrides()
	var core_ov: Dictionary = StudioOverridesLoader.load_core_overrides()
	var audio_ov: Dictionary = StudioOverridesLoader.load_audio_mapping()
	var catalog_exists: bool = FileAccess.file_exists(WEAPONS_CATALOG_PATH)
	var catalog_ok: bool = false
	var catalog_count: int = 0
	if catalog_exists:
		var cat: Dictionary = StudioOverridesLoader.load_json_safe(WEAPONS_CATALOG_PATH)
		if cat.has("weapons") and cat["weapons"] is Dictionary:
			catalog_ok = true
			catalog_count = (cat["weapons"] as Dictionary).size()
	return {
		"has_any": not visual_ov.is_empty() or not core_ov.is_empty() or not audio_ov.is_empty() or catalog_ok,
		"audio_count": audio_ov.size(),
		"visual_keys": visual_ov.keys(),
		"core_keys": core_ov.keys(),
		"weapons_catalog_exists": catalog_exists,
		"weapons_catalog_ok": catalog_ok,
		"weapons_catalog_count": catalog_count,
	}


static func _collect_watchdog_info(tree: SceneTree) -> Dictionary:
	if tree == null or tree.root == null or not tree.root.has_node("DebugSuite"):
		return {"error_count": 0, "warning_count": 0, "recent_alerts": []}
	var suite: Node = tree.root.get_node("DebugSuite")
	var wd: Node = suite.get_node_or_null("RuntimeWatchdog")
	if wd == null:
		return {"error_count": 0, "warning_count": 0, "recent_alerts": []}
	var err_c: int = int(wd.call("get_error_count")) if wd.has_method("get_error_count") else 0
	var warn_c: int = int(wd.call("get_warning_count")) if wd.has_method("get_warning_count") else 0
	var alerts_v: Variant = wd.call("get_alerts") if wd.has_method("get_alerts") else []
	return {
		"error_count": err_c,
		"warning_count": warn_c,
		"recent_alerts": alerts_v if alerts_v is Array else [],
	}


static func _sanitize_for_json(value: Variant) -> Variant:
	if value is Vector3:
		var v: Vector3 = value as Vector3
		return [v.x, v.y, v.z]
	if value is Vector2:
		var v2: Vector2 = value as Vector2
		return [v2.x, v2.y]
	if value is Color:
		var c: Color = value as Color
		return c.to_html(true)
	if value is Dictionary:
		var d: Dictionary = {}
		var src: Dictionary = value as Dictionary
		for k: Variant in src.keys():
			d[str(k)] = _sanitize_for_json(src[k])
		return d
	if value is Array:
		var a: Array = []
		for item: Variant in value as Array:
			a.append(_sanitize_for_json(item))
		return a
	if value is Object:
		return str(value)
	return value
