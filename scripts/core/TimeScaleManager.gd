extends Node

## Autoload TimeScaleManager (`Alpha 0.1`).
## Centralizza ogni modifica a Engine.time_scale (hit-stop, KO slow-mo) tramite coda a priorità
## con reset garantito a 1.0 su cambio scena, tree_exited o clear_all().

const PRIORITY_HITSTOP: int = 10
const PRIORITY_KO_SLOWMO: int = 50
const PRIORITY_DEBUG: int = 80
const PRIORITY_SYSTEM: int = 100

var _entries: Dictionary = {}
var _current_scale: float = 1.0
var _last_scene_id: int = 0
var _debug_slowmo: float = 1.0
var _debug_paused: bool = false
var _frame_step_pending: int = 0
var _was_paused: bool = false
var _expired_keys: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sync_scene_guard()


func _exit_tree() -> void:
	clear_all()


func _process(delta: float) -> void:
	_sync_scene_guard()
	var tree: SceneTree = get_tree()
	if _frame_step_pending > 0:
		_frame_step_pending -= 1
		if _frame_step_pending == 0 and tree != null:
			tree.paused = true
	var is_paused: bool = tree != null and tree.paused
	if is_paused:
		if not _was_paused:
			_was_paused = true
			Engine.time_scale = 1.0
		return
	if _was_paused:
		_was_paused = false
		_recompute_scale()
	if _entries.is_empty():
		return
	var unscaled_dt: float = delta / maxf(0.05, _current_scale)
	_expired_keys.clear()
	for key_variant: Variant in _entries:
		var key: String = str(key_variant)
		var entry: Dictionary = _entries[key]
		var remaining: float = float(entry["remaining"])
		if remaining >= 0.0:
			remaining -= unscaled_dt
			entry["remaining"] = remaining
			if remaining <= 0.0:
				_expired_keys.append(key)
	for expired_key: String in _expired_keys:
		_entries.erase(expired_key)
	if not _expired_keys.is_empty():
		_recompute_scale()


func sync_pause_state() -> void:
	var tree: SceneTree = get_tree()
	var is_paused: bool = tree != null and tree.paused
	if is_paused:
		_was_paused = true
		Engine.time_scale = 1.0
	else:
		_was_paused = false
		_recompute_scale()


func _sync_scene_guard() -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	var current_id: int = tree.current_scene.get_instance_id()
	if _last_scene_id != 0 and current_id != _last_scene_id:
		clear_all()
	_last_scene_id = current_id


func request_scale(tag: String, scale: float, priority: int = PRIORITY_HITSTOP, duration_sec: float = -1.0) -> void:
	var clamped_scale: float = clampf(scale, 0.05, 4.0)
	_entries[tag] = {
		"scale": clamped_scale,
		"priority": priority,
		"remaining": duration_sec,
	}
	_recompute_scale()


func release_scale(tag: String) -> void:
	if _entries.erase(tag):
		_recompute_scale()


func clear_all() -> void:
	_entries.clear()
	_expired_keys.clear()
	_current_scale = 1.0
	_debug_slowmo = 1.0
	_debug_paused = false
	_was_paused = false
	_frame_step_pending = 0
	Engine.time_scale = 1.0
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false


func set_debug_slowmo(scale: float) -> void:
	if absf(scale - 1.0) < 0.001:
		_debug_slowmo = 1.0
		release_scale("debug_slowmo")
	else:
		_debug_slowmo = clampf(scale, 0.05, 4.0)
		request_scale("debug_slowmo", _debug_slowmo, PRIORITY_DEBUG, -1.0)


func clear_debug_slowmo() -> void:
	_debug_slowmo = 1.0
	release_scale("debug_slowmo")


func get_debug_slowmo() -> float:
	return _debug_slowmo


func set_debug_paused(paused: bool) -> void:
	_debug_paused = paused
	_frame_step_pending = 0
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = paused


func is_debug_paused() -> bool:
	return _debug_paused


func request_frame_step() -> void:
	if not _debug_paused:
		_debug_paused = true
	_frame_step_pending = 2
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false


func get_current_scale() -> float:
	return _current_scale


func get_active_count() -> int:
	return _entries.size()


func get_highest_priority() -> int:
	var best_priority: int = -1
	for key_variant: Variant in _entries:
		var entry: Dictionary = _entries[key_variant]
		var prio: int = int(entry["priority"])
		if prio > best_priority:
			best_priority = prio
	return best_priority


func _recompute_scale() -> void:
	if _entries.is_empty():
		_current_scale = 1.0
		Engine.time_scale = 1.0
		return
	var best_priority: int = -1
	var best_scale: float = 1.0
	for key_variant: Variant in _entries:
		var entry: Dictionary = _entries[key_variant]
		var prio: int = int(entry["priority"])
		if prio > best_priority:
			best_priority = prio
			best_scale = float(entry["scale"])
	_current_scale = best_scale
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		_was_paused = true
		Engine.time_scale = 1.0
	else:
		Engine.time_scale = best_scale
