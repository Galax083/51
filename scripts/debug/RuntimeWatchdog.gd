class_name RuntimeWatchdog
extends Node

## Watchdog runtime a basso overhead (`SLA Debug Suite`).
## Controlla NaN/Inf, out-of-bounds (y < -2.0), i 5 socket standard e gli override SIAG.

const CHECK_INTERVAL_SEC: float = 0.25
const ALERT_COOLDOWN_MS: int = 2000
const MAX_ALERTS: int = 50
const KILL_ZONE_Y: float = -2.0
const WEAPONS_CATALOG_PATH: String = "res://data/studio_overrides/weapons_catalog.json"
const STANDARD_SOCKETS: Array[String] = [
	"Socket_Hand_R",
	"Socket_Hand_L",
	"Socket_Back",
	"Socket_Hip_R",
	"Socket_Hip_L",
]

var _enabled: bool = false
var _accum: float = 0.0
var _alerts: Array[Dictionary] = []
var _last_alert_ms: Dictionary = {}
var _error_count: int = 0
var _warning_count: int = 0
var _last_scene_id: int = 0
var _last_override_ok: bool = true
var _last_override_summary: String = "unchecked"


func _ready() -> void:
	name = "RuntimeWatchdog"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_check_siag_overrides()
	set_process(_enabled)


func is_enabled() -> bool:
	return _enabled


func set_enabled(on: bool) -> void:
	_enabled = on
	_accum = 0.0
	set_process(on)


func _process(delta: float) -> void:
	if not _enabled:
		return
	_accum += delta
	if _accum < CHECK_INTERVAL_SEC:
		return
	_accum = 0.0
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	var scene_id: int = tree.current_scene.get_instance_id()
	if scene_id != _last_scene_id:
		_last_scene_id = scene_id
		_check_siag_overrides()
	_check_scene_actors(tree.current_scene)


func run_immediate_check() -> Dictionary:
	_check_siag_overrides()
	var tree: SceneTree = get_tree()
	var fighters_checked: int = 0
	var weapons_checked: int = 0
	if tree != null and tree.current_scene != null:
		var counts: Vector2i = _check_scene_actors(tree.current_scene)
		fighters_checked = counts.x
		weapons_checked = counts.y
	return {
		"ok": _error_count == 0 and _last_override_ok,
		"fighters_checked": fighters_checked,
		"weapons_checked": weapons_checked,
		"error_count": _error_count,
		"warning_count": _warning_count,
		"override_ok": _last_override_ok,
		"override_summary": _last_override_summary,
		"alert_count": _alerts.size(),
	}


func get_alerts() -> Array[Dictionary]:
	return _alerts.duplicate()


func get_error_count() -> int:
	return _error_count


func get_warning_count() -> int:
	return _warning_count


func clear_alerts() -> void:
	_alerts.clear()
	_last_alert_ms.clear()
	_error_count = 0
	_warning_count = 0


func _check_scene_actors(scene_root: Node) -> Vector2i:
	var fighters_checked: int = 0
	var weapons_checked: int = 0
	var tree: SceneTree = get_tree()
	if tree == null or scene_root == null or not is_instance_valid(scene_root):
		return Vector2i.ZERO
	for node: Node in tree.get_nodes_in_group("fighters"):
		if not is_instance_valid(node) or not (node is FighterActor):
			continue
		if node != scene_root and not scene_root.is_ancestor_of(node):
			continue
		fighters_checked += 1
		_check_fighter(node as FighterActor)
	for node: Node in tree.get_nodes_in_group("weapons"):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		if node != scene_root and not scene_root.is_ancestor_of(node):
			continue
		weapons_checked += 1
		_check_weapon_node(node as Node3D)
	return Vector2i(fighters_checked, weapons_checked)


func _check_fighter(fighter: FighterActor) -> void:
	var tag: String = str(fighter.name)
	var pos: Vector3 = fighter.global_position
	var vel: Vector3 = fighter.velocity
	if not pos.is_finite():
		_emit_alert("ERR", "nan_pos_%s" % tag, "NaN/Inf global_position on %s" % tag)
	elif pos.y < KILL_ZONE_Y:
		_emit_alert("WARN", "oob_fighter_%s" % tag, "Fighter %s below kill-zone (y=%.2f)" % [tag, pos.y])

	if not vel.is_finite():
		_emit_alert("ERR", "nan_vel_%s" % tag, "NaN/Inf velocity on %s" % tag)

	if is_nan(fighter.hp) or is_inf(fighter.hp):
		_emit_alert("ERR", "nan_hp_%s" % tag, "NaN/Inf HP on %s" % tag)
	if is_nan(fighter.sp) or is_inf(fighter.sp):
		_emit_alert("ERR", "nan_sp_%s" % tag, "NaN/Inf SP on %s" % tag)
	if is_nan(fighter.jp) or is_inf(fighter.jp):
		_emit_alert("ERR", "nan_jp_%s" % tag, "NaN/Inf JP on %s" % tag)

	if fighter.has_method("get_standard_sockets"):
		var sockets_var: Variant = fighter.call("get_standard_sockets")
		if sockets_var is Dictionary:
			var sockets: Dictionary = sockets_var as Dictionary
			for socket_name: String in STANDARD_SOCKETS:
				if not sockets.has(socket_name) or sockets[socket_name] == null:
					_emit_alert(
						"WARN",
						"missing_socket_%s_%s" % [tag, socket_name],
						"Fighter %s missing socket %s" % [tag, socket_name]
					)
				elif not is_instance_valid(sockets[socket_name]):
					_emit_alert(
						"WARN",
						"invalid_socket_%s_%s" % [tag, socket_name],
						"Fighter %s has freed socket %s" % [tag, socket_name]
					)


func _check_weapon_node(weapon_node: Node3D) -> void:
	var tag: String = str(weapon_node.name)
	var pos: Vector3 = weapon_node.global_position
	if not pos.is_finite():
		_emit_alert("ERR", "nan_weapon_pos_%s" % tag, "NaN/Inf WeaponActor position on %s" % tag)
	elif pos.y < KILL_ZONE_Y:
		_emit_alert("WARN", "oob_weapon_%s" % tag, "WeaponActor %s below kill-zone (y=%.2f)" % [tag, pos.y])


func _check_siag_overrides() -> void:
	var catalog_ok: bool = true
	var catalog_count: int = 0
	if FileAccess.file_exists(WEAPONS_CATALOG_PATH):
		var raw: Dictionary = StudioOverridesLoader.load_json_safe(WEAPONS_CATALOG_PATH)
		if raw.is_empty():
			catalog_ok = false
			_emit_alert("ERR", "siag_weapons_catalog_invalid", "Invalid JSON or NaN/Inf in %s" % WEAPONS_CATALOG_PATH)
		elif not (raw.get("weapons", null) is Dictionary):
			catalog_ok = false
			_emit_alert(
				"ERR", "siag_weapons_catalog_schema", "Missing 'weapons' Dictionary in %s" % WEAPONS_CATALOG_PATH
			)
		else:
			var weapons_dict: Dictionary = raw["weapons"] as Dictionary
			catalog_count = weapons_dict.size()
			if catalog_count == 0:
				_emit_alert(
					"WARN", "siag_weapons_catalog_empty", "Empty 'weapons' Dictionary in %s" % WEAPONS_CATALOG_PATH
				)

	var visual_ov: Dictionary = StudioOverridesLoader.load_visual_overrides()
	var core_ov: Dictionary = StudioOverridesLoader.load_core_overrides()
	var audio_ov: Dictionary = StudioOverridesLoader.load_audio_mapping()
	_last_override_ok = catalog_ok
	_last_override_summary = (
		"catalog=%s(%d) visual=%d core=%d audio=%d"
		% [
			"OK" if catalog_ok else "ERR",
			catalog_count,
			visual_ov.size(),
			core_ov.size(),
			audio_ov.size(),
		]
	)


func _emit_alert(severity: String, key: String, message: String) -> void:
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_last_alert_ms.get(key, -ALERT_COOLDOWN_MS - 1))
	if now_ms - prev_ms < ALERT_COOLDOWN_MS:
		return
	_last_alert_ms[key] = now_ms

	var is_err: bool = severity == "ERR"
	if is_err:
		_error_count += 1
	else:
		_warning_count += 1

	var tag: String = "SLA_DEBUG_ERR" if is_err else "SLA_DEBUG_WARN"
	(
		_alerts
		. append(
			{
				"time_ms": now_ms,
				"severity": severity,
				"key": key,
				"message": message,
			}
		)
	)
	while _alerts.size() > MAX_ALERTS:
		_alerts.remove_at(0)

	print("[%s] %s" % [tag, message])
	PerfLogger.log_event(tag, message)
