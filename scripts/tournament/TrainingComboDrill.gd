class_name TrainingComboDrill
extends Node

## Protocollo Drill di prova combo per la Stanza Allenamento 04 (Alpha 0.6).
## Gestisce classificazione automatica del drill (5 categorie), setup dummy/risorse,
## rilevamento completamento, Input History Tape (buffer 10 input) e Frame Data live.

signal drill_state_changed(state: Dictionary)
signal drill_completed(fighter_id: String, move_index: int, move_id: String)
signal input_recorded(entry: Dictionary)

const DEFAULT_RETURN_SCENE: String = "res://scenes/dossier/TopSecretBunkerFile.tscn"
const INPUT_HISTORY_MAX: int = TrainingTelemetry.INPUT_HISTORY_MAX
const TRIGGER_CONFIRM_WINDOW_MS: int = 1200
const STEP_LINK_WINDOW_MS: int = 1800

const DIST_CLOSE: float = 1.45
const DIST_SUB: float = 1.80
const DIST_RANGED: float = 2.20

const DRILL_BASE: String = "base"
const DRILL_GUARD_BREAK: String = "guard_break"
const DRILL_SPECIAL_SP: String = "special_sp"
const DRILL_JANKIE_LINK: String = "jankie_link"
const DRILL_SUBSTITUTION_L1: String = "substitution_l1"

# Campi live zero-allocation mirrorati da TrainingTelemetry per retrocompatibilità
var live_startup_frames: int = 0
var live_active_frames: int = 0
var live_recovery_frames: int = 0
var live_current_frame: int = 0
var live_phase: String = "IDLE"
var live_advantage_hit: int = 0
var live_advantage_block: int = 0

var _match_node: Node = null
var _player: FighterActor = null
var _dummy: FighterActor = null
var _fighter_id: String = ""
var _target_move_index: int = 0
var _target_move_id: String = ""
var _target_move_name: String = ""
var _target_move_notation: String = ""
var _target_move: MoveData = null
var _return_to: String = DEFAULT_RETURN_SCENE
var _drill_type: String = DRILL_BASE
var _is_grab_drill: bool = false
var _required_dummy_mode: String = "stand"
var _optimal_distance: float = DIST_CLOSE
var _completed: bool = false
var _recent_target_trigger_msec: int = -10000
var _step_moves: Array[MoveData] = []
var _steps: Array[Dictionary] = []
var _current_step_index: int = 0
var _last_step_hit_msec: int = -10000
var _signals_connected: bool = false
var _telemetry: TrainingTelemetry = null
var _owns_telemetry: bool = false


func _exit_tree() -> void:
	_disconnect_fighter_signals()
	_disconnect_telemetry()


func attach_telemetry(telemetry: TrainingTelemetry) -> void:
	if _telemetry == telemetry:
		if _telemetry != null and _target_move != null:
			_telemetry.set_fallback_move(_target_move)
		return
	_disconnect_telemetry()
	if _owns_telemetry and _telemetry != null and is_instance_valid(_telemetry):
		_telemetry.queue_free()
	_owns_telemetry = false
	_telemetry = telemetry
	if _telemetry != null and is_instance_valid(_telemetry):
		var cb_in := Callable(self, "_on_telemetry_input_recorded")
		if not _telemetry.input_recorded.is_connected(cb_in):
			_telemetry.input_recorded.connect(cb_in)
		if _target_move != null:
			_telemetry.set_fallback_move(_target_move)


func _ensure_telemetry() -> TrainingTelemetry:
	if _telemetry != null and is_instance_valid(_telemetry):
		return _telemetry
	_telemetry = TrainingTelemetry.new()
	_telemetry.name = "DrillTelemetryFallback"
	_owns_telemetry = true
	add_child(_telemetry)
	_telemetry.setup(_player, _target_move)
	var cb_in := Callable(self, "_on_telemetry_input_recorded")
	if not _telemetry.input_recorded.is_connected(cb_in):
		_telemetry.input_recorded.connect(cb_in)
	return _telemetry


func _disconnect_telemetry() -> void:
	if _telemetry != null and is_instance_valid(_telemetry):
		var cb_in := Callable(self, "_on_telemetry_input_recorded")
		if _telemetry.input_recorded.is_connected(cb_in):
			_telemetry.input_recorded.disconnect(cb_in)


func _on_telemetry_input_recorded(entry: Dictionary) -> void:
	input_recorded.emit(entry)


func setup(match_node: Node, player: FighterActor, dummy: FighterActor, payload: Dictionary) -> bool:
	_disconnect_fighter_signals()
	_match_node = match_node
	_player = player
	_dummy = dummy
	_completed = false
	_recent_target_trigger_msec = -10000
	_step_moves.clear()
	_steps.clear()
	_current_step_index = 0
	_last_step_hit_msec = -10000

	if _player == null or _dummy == null:
		return false

	_fighter_id = str(payload.get("fighter_id", _player.fighter_id))
	if _fighter_id.is_empty():
		_fighter_id = _player.fighter_id
	_target_move_index = clampi(int(payload.get("target_move_index", 0)), 0, 14)
	_return_to = str(payload.get("return_to", DEFAULT_RETURN_SCENE))
	if _return_to.is_empty():
		_return_to = DEFAULT_RETURN_SCENE

	var fd: FighterData = CombatDatabase.get_fighter_data(_fighter_id)
	if fd == null:
		fd = _player.fighter_data
	if fd == null or fd.moves.is_empty():
		return false

	_target_move = _resolve_move_for_index(fd, _target_move_index)
	if _target_move == null:
		return false

	_target_move_id = _target_move.move_id
	_target_move_name = _target_move.move_name
	_target_move_notation = _target_move.input_notation

	_build_sequence_steps(fd, payload.get("sequence_move_indices", []))
	_classify_drill()
	_connect_fighter_signals()
	var tel: TrainingTelemetry = _ensure_telemetry()
	tel.set_player(_player)
	tel.set_fallback_move(_get_active_step_move())
	tel.clear_history()
	refresh_live_frame_data()
	drill_state_changed.emit(get_state_dict())
	return true


func _resolve_move_for_index(fd: FighterData, move_index: int) -> MoveData:
	var clamped: int = clampi(move_index, 0, 14)
	var mv: MoveData = fd.get_move_by_slot(clamped + 1)
	if mv == null and clamped >= 0 and clamped < fd.moves.size():
		mv = fd.moves[clamped]
	return mv


func _build_sequence_steps(fd: FighterData, raw_seq: Variant) -> void:
	_step_moves.clear()
	_steps.clear()
	var resolved_indices: Array[int] = []
	if raw_seq is Array:
		for item: Variant in raw_seq as Array:
			if item is int:
				resolved_indices.append(clampi(int(item), 0, 14))
			elif item is float:
				resolved_indices.append(clampi(int(item), 0, 14))
			elif item is String and (item as String).strip_edges().is_valid_int():
				resolved_indices.append(clampi((item as String).strip_edges().to_int(), 0, 14))
	if resolved_indices.is_empty():
		resolved_indices.append(_target_move_index)
	for idx: int in resolved_indices:
		var mv: MoveData = _resolve_move_for_index(fd, idx)
		if mv == null:
			continue
		_step_moves.append(mv)
		var step_dict: Dictionary = {
			"move_index": idx,
			"slot_index": mv.slot_index,
			"move_id": mv.move_id,
			"move_name": mv.move_name,
			"input_notation": mv.input_notation,
			"drill_type": _classify_move(mv),
			"completed": false,
		}
		_steps.append(step_dict)
	if _step_moves.is_empty() and _target_move != null:
		_step_moves.append(_target_move)
		var fallback_step: Dictionary = {
			"move_index": _target_move_index,
			"slot_index": _target_move.slot_index,
			"move_id": _target_move.move_id,
			"move_name": _target_move.move_name,
			"input_notation": _target_move.input_notation,
			"drill_type": _classify_move(_target_move),
			"completed": false,
		}
		_steps.append(fallback_step)


func _classify_move(mv: MoveData) -> String:
	if mv == null:
		return DRILL_BASE
	var kind_l: String = mv.kind.to_lower()
	var name_l: String = mv.move_name.to_lower()
	var nota_l: String = mv.input_notation.to_lower()
	if mv.slot_index == 15 or kind_l == "sub" or kind_l == "substitution" or mv.move_id == "m15_substitution":
		return DRILL_SUBSTITUTION_L1
	if mv.is_jankie_link or mv.jp_cost >= 100.0 or mv.slot_index == 14:
		return DRILL_JANKIE_LINK
	if mv.sp_cost > 0.0 and mv.jp_cost <= 0.0:
		return DRILL_SPECIAL_SP
	if mv.breaks_guard or mv.slot_index == 5 or nota_l.contains("tenuto") or name_l.contains("tenuto"):
		return DRILL_GUARD_BREAK
	return DRILL_BASE


func _classify_drill() -> void:
	var kind_l: String = _target_move.kind.to_lower()
	var name_l: String = _target_move.move_name.to_lower()
	var nota_l: String = _target_move.input_notation.to_lower()

	_is_grab_drill = (kind_l == "grab" or name_l.contains("presa") or nota_l.contains("presa"))
	_drill_type = _classify_move(_target_move)

	match _drill_type:
		DRILL_SUBSTITUTION_L1:
			_required_dummy_mode = "counter"
			_optimal_distance = DIST_SUB
		DRILL_JANKIE_LINK, DRILL_SPECIAL_SP:
			_required_dummy_mode = "stand"
			_optimal_distance = DIST_RANGED
		DRILL_GUARD_BREAK:
			_required_dummy_mode = "block"
			_optimal_distance = DIST_CLOSE
		_:
			_required_dummy_mode = "stand"
			_optimal_distance = DIST_CLOSE

	if _is_grab_drill:
		_optimal_distance = DIST_CLOSE


func _connect_fighter_signals() -> void:
	if _signals_connected:
		return
	if _player != null and is_instance_valid(_player):
		var cb_mv := Callable(self, "_on_player_move_triggered")
		if not _player.move_triggered.is_connected(cb_mv):
			_player.move_triggered.connect(cb_mv)
		var cb_hit := Callable(self, "_on_player_attack_landed")
		if not _player.attack_landed.is_connected(cb_hit):
			_player.attack_landed.connect(cb_hit)
		var cb_sub := Callable(self, "_on_player_substitution_triggered")
		if not _player.substitution_triggered.is_connected(cb_sub):
			_player.substitution_triggered.connect(cb_sub)
	if _dummy != null and is_instance_valid(_dummy):
		var cb_gb := Callable(self, "_on_dummy_guard_broken")
		if not _dummy.guard_broken.is_connected(cb_gb):
			_dummy.guard_broken.connect(cb_gb)
	_signals_connected = true


func _disconnect_fighter_signals() -> void:
	if not _signals_connected:
		return
	if _player != null and is_instance_valid(_player):
		var cb_mv := Callable(self, "_on_player_move_triggered")
		if _player.move_triggered.is_connected(cb_mv):
			_player.move_triggered.disconnect(cb_mv)
		var cb_hit := Callable(self, "_on_player_attack_landed")
		if _player.attack_landed.is_connected(cb_hit):
			_player.attack_landed.disconnect(cb_hit)
		var cb_sub := Callable(self, "_on_player_substitution_triggered")
		if _player.substitution_triggered.is_connected(cb_sub):
			_player.substitution_triggered.disconnect(cb_sub)
	if _dummy != null and is_instance_valid(_dummy):
		var cb_gb := Callable(self, "_on_dummy_guard_broken")
		if _dummy.guard_broken.is_connected(cb_gb):
			_dummy.guard_broken.disconnect(cb_gb)
	_signals_connected = false


func apply_drill_setup() -> void:
	if _player == null or _dummy == null or not is_instance_valid(_player) or not is_instance_valid(_dummy):
		return
	_completed = false
	_reset_sequence_progress(false)

	var half_dist: float = _optimal_distance * 0.5
	_player.global_position = Vector3(-half_dist, 0.02, 0.0)
	_player.velocity = Vector3.ZERO
	_dummy.global_position = Vector3(half_dist, 0.02, 0.0)
	_dummy.velocity = Vector3.ZERO

	_dummy.training_mode = true
	_dummy.set_training_dummy_mode(_required_dummy_mode)
	_player.training_mode = true

	var needs_sp: bool = _drill_type == DRILL_SPECIAL_SP
	var needs_jp: bool = _drill_type == DRILL_JANKIE_LINK
	var needs_sub: bool = _drill_type == DRILL_SUBSTITUTION_L1
	for sm: MoveData in _step_moves:
		if sm == null:
			continue
		if sm.sp_cost > 0.0:
			needs_sp = true
		if sm.is_jankie_link or sm.jp_cost >= 100.0 or sm.slot_index == 14:
			needs_jp = true
		if sm.slot_index == 15 or sm.move_id == "m15_substitution":
			needs_sub = true
	if needs_sp:
		_player.add_sp(100.0)
	if needs_jp:
		_player.add_jp(100.0)
	if needs_sub:
		_player.sim.sub_cd = 0.0
		_player.sub_cd_changed.emit(1.0)

	refresh_live_frame_data()
	drill_state_changed.emit(get_state_dict())


func _get_active_step_move() -> MoveData:
	if _current_step_index >= 0 and _current_step_index < _step_moves.size():
		return _step_moves[_current_step_index]
	return _target_move


func _get_active_step_drill_type() -> String:
	if _current_step_index >= 0 and _current_step_index < _steps.size():
		return str(_steps[_current_step_index].get("drill_type", _drill_type))
	return _drill_type


func _is_link_window_expired(now_msec: int) -> bool:
	return (
		_current_step_index > 0 and _last_step_hit_msec >= 0 and (now_msec - _last_step_hit_msec) > STEP_LINK_WINDOW_MS
	)


func _reset_sequence_progress(emit_state: bool = true) -> void:
	_current_step_index = 0
	_last_step_hit_msec = -10000
	_recent_target_trigger_msec = -10000
	for step: Dictionary in _steps:
		step["completed"] = false
	if _telemetry != null and is_instance_valid(_telemetry) and _get_active_step_move() != null:
		_telemetry.set_fallback_move(_get_active_step_move())
	if emit_state:
		drill_state_changed.emit(get_state_dict())


func _advance_step() -> void:
	if _completed:
		return
	if _current_step_index >= 0 and _current_step_index < _steps.size():
		_steps[_current_step_index]["completed"] = true
	_current_step_index += 1
	_last_step_hit_msec = Time.get_ticks_msec()
	_recent_target_trigger_msec = -10000
	if _current_step_index >= maxi(1, _step_moves.size()):
		_complete_drill()
		return
	if _telemetry != null and is_instance_valid(_telemetry) and _get_active_step_move() != null:
		_telemetry.set_fallback_move(_get_active_step_move())
	drill_state_changed.emit(get_state_dict())


func _move_matches_move(mv: Dictionary, expected: MoveData) -> bool:
	if expected == null:
		return false
	var mv_id: String = str(mv.get("move_id", ""))
	if not mv_id.is_empty() and mv_id == expected.move_id:
		return true
	var mv_slot: int = int(mv.get("slot_index", -1))
	if mv_slot > 0 and mv_slot == expected.slot_index:
		return true
	var mv_name: String = str(mv.get("name", mv.get("move_name", ""))).to_lower()
	if not mv_name.is_empty() and mv_name == expected.move_name.to_lower():
		return true
	if _player != null and is_instance_valid(_player) and _player.sim.active_move != null:
		if _player.sim.active_move.move_id == expected.move_id:
			return true
	return false


func _move_matches_target(mv: Dictionary) -> bool:
	return _move_matches_move(mv, _get_active_step_move())


func _on_player_move_triggered(attacker: FighterActor, mv: Dictionary) -> void:
	if attacker != _player or _completed:
		return
	var now_msec: int = Time.get_ticks_msec()
	if _is_link_window_expired(now_msec):
		_reset_sequence_progress(true)
	var active_move: MoveData = _get_active_step_move()
	var active_type: String = _get_active_step_drill_type()
	if _move_matches_move(mv, active_move):
		_recent_target_trigger_msec = now_msec
		if active_type == DRILL_SUBSTITUTION_L1 or active_type == DRILL_JANKIE_LINK:
			_advance_step()
		return
	if _current_step_index > 0:
		_reset_sequence_progress(true)
		var first_move: MoveData = _get_active_step_move()
		var first_type: String = _get_active_step_drill_type()
		if _move_matches_move(mv, first_move):
			_recent_target_trigger_msec = now_msec
			if first_type == DRILL_SUBSTITUTION_L1 or first_type == DRILL_JANKIE_LINK:
				_advance_step()


func _on_player_attack_landed(
	attacker: FighterActor,
	victim: FighterActor,
	_dmg: float,
	mv: Dictionary,
	is_blocked: bool,
	_is_finisher: bool,
	_applied_status: String
) -> void:
	if attacker != _player or victim != _dummy or _completed:
		return
	var now_msec: int = Time.get_ticks_msec()
	if _is_link_window_expired(now_msec):
		_reset_sequence_progress(true)
	var active_move: MoveData = _get_active_step_move()
	var active_type: String = _get_active_step_drill_type()
	var matched: bool = _move_matches_move(mv, active_move)
	var within_window: bool = (now_msec - _recent_target_trigger_msec) <= TRIGGER_CONFIRM_WINDOW_MS
	if (
		not matched
		and _current_step_index > 0
		and _current_step_index - 1 < _step_moves.size()
		and _move_matches_move(mv, _step_moves[_current_step_index - 1])
		and (now_msec - _last_step_hit_msec) <= TRIGGER_CONFIRM_WINDOW_MS
	):
		return
	var step_ok: bool = false
	match active_type:
		DRILL_GUARD_BREAK:
			step_ok = matched or within_window or bool(mv.get("breaks_guard", false))
		DRILL_JANKIE_LINK:
			step_ok = matched or within_window or bool(mv.get("is_jankie_link", false))
		DRILL_SPECIAL_SP, DRILL_BASE:
			step_ok = not is_blocked and (matched or within_window)
	if step_ok:
		_advance_step()
		return
	if _current_step_index > 0 and not matched:
		_reset_sequence_progress(true)
		var first_move: MoveData = _get_active_step_move()
		var first_type: String = _get_active_step_drill_type()
		if _move_matches_move(mv, first_move):
			var first_ok: bool = (
				(first_type == DRILL_GUARD_BREAK)
				or (first_type == DRILL_JANKIE_LINK)
				or (not is_blocked and (first_type == DRILL_SPECIAL_SP or first_type == DRILL_BASE))
			)
			if first_ok:
				_advance_step()


func _on_player_substitution_triggered(actor: FighterActor) -> void:
	if actor != _player or _completed:
		return
	if _is_link_window_expired(Time.get_ticks_msec()):
		_reset_sequence_progress(true)
	if _get_active_step_drill_type() == DRILL_SUBSTITUTION_L1:
		_advance_step()


func _on_dummy_guard_broken(victim: FighterActor) -> void:
	if victim != _dummy or _completed:
		return
	if _is_link_window_expired(Time.get_ticks_msec()):
		_reset_sequence_progress(true)
	if _get_active_step_drill_type() == DRILL_GUARD_BREAK:
		_advance_step()


func _complete_drill() -> void:
	if _completed:
		return
	_completed = true

	if has_node("/root/AudioManager"):
		var am: Node = get_node("/root/AudioManager")
		if am.has_method("play_sfx"):
			am.call("play_sfx", "dossier")

	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_method("mark_combo_trial_completed"):
			gs.call("mark_combo_trial_completed", _fighter_id, _target_move_index, _target_move_id)
		elif gs.has_method("certify_training_combo"):
			gs.call("certify_training_combo", "%s:%d:%s" % [_fighter_id, _target_move_index, _target_move_id])

	drill_state_changed.emit(get_state_dict())
	drill_completed.emit(_fighter_id, _target_move_index, _target_move_id)


func record_action(token: String) -> void:
	_ensure_telemetry().record_action(token)


func get_input_history() -> Array[Dictionary]:
	return _ensure_telemetry().get_input_history()


func refresh_live_frame_data() -> bool:
	var tel: TrainingTelemetry = _ensure_telemetry()
	var changed: bool = tel.refresh_live_frame_data()
	live_startup_frames = tel.live_startup_frames
	live_active_frames = tel.live_active_frames
	live_recovery_frames = tel.live_recovery_frames
	live_current_frame = tel.live_current_frame
	live_phase = tel.live_phase
	live_advantage_hit = tel.live_advantage_hit
	live_advantage_block = tel.live_advantage_block
	return changed


func get_live_frame_data() -> Dictionary:
	refresh_live_frame_data()
	return _ensure_telemetry().get_live_frame_data()


func get_state_dict() -> Dictionary:
	var steps_copy: Array[Dictionary] = []
	for step: Dictionary in _steps:
		steps_copy.append(step.duplicate())
	return {
		"fighter_id": _fighter_id,
		"target_move_index": _target_move_index,
		"move_id": _target_move_id,
		"move_name": _target_move_name,
		"input_notation": _target_move_notation,
		"drill_type": _drill_type,
		"dummy_mode": _required_dummy_mode,
		"optimal_distance": _optimal_distance,
		"return_to": _return_to,
		"completed": _completed,
		"steps": steps_copy,
		"current_step_index": _current_step_index,
		"step_count": _steps.size(),
	}


func get_steps() -> Array[Dictionary]:
	var steps_copy: Array[Dictionary] = []
	for step: Dictionary in _steps:
		steps_copy.append(step.duplicate())
	return steps_copy


func get_current_step_index() -> int:
	return _current_step_index


func get_step_count() -> int:
	return _steps.size()


func get_fighter_id() -> String:
	return _fighter_id


func get_target_move_index() -> int:
	return _target_move_index


func get_target_move_id() -> String:
	return _target_move_id


func get_target_move_name() -> String:
	return _target_move_name


func get_target_move_notation() -> String:
	return _target_move_notation


func get_drill_type() -> String:
	return _drill_type


func get_return_to() -> String:
	return _return_to


func is_completed() -> bool:
	return _completed
