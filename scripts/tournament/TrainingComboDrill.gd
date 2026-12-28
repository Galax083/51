class_name TrainingComboDrill
extends Node

## Protocollo Drill di prova combo per la Stanza Allenamento 04 (Alpha 0.6).
## Gestisce classificazione automatica del drill (5 categorie), setup dummy/risorse,
## rilevamento completamento, Input History Tape (buffer 10 input) e Frame Data live.

signal drill_state_changed(state: Dictionary)
signal drill_completed(fighter_id: String, move_index: int, move_id: String)
signal input_recorded(entry: Dictionary)

const DEFAULT_RETURN_SCENE: String = "res://scenes/dossier/TopSecretBunkerFile.tscn"
const INPUT_HISTORY_MAX: int = 10
const TRIGGER_CONFIRM_WINDOW_MS: int = 1200

const DIST_CLOSE: float = 1.45
const DIST_SUB: float = 1.80
const DIST_RANGED: float = 2.20

const DRILL_BASE: String = "base"
const DRILL_GUARD_BREAK: String = "guard_break"
const DRILL_SPECIAL_SP: String = "special_sp"
const DRILL_JANKIE_LINK: String = "jankie_link"
const DRILL_SUBSTITUTION_L1: String = "substitution_l1"

# Campi live zero-allocation letti dall'HUD in _process()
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
var _signals_connected: bool = false
var _input_history: Array[Dictionary] = []
var _last_frame_count: int = 0


func _exit_tree() -> void:
	_disconnect_fighter_signals()


func setup(match_node: Node, player: FighterActor, dummy: FighterActor, payload: Dictionary) -> bool:
	_disconnect_fighter_signals()
	_match_node = match_node
	_player = player
	_dummy = dummy
	_completed = false
	_recent_target_trigger_msec = -10000
	_input_history.clear()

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

	_target_move = fd.get_move_by_slot(_target_move_index + 1)
	if _target_move == null and _target_move_index >= 0 and _target_move_index < fd.moves.size():
		_target_move = fd.moves[_target_move_index]
	if _target_move == null:
		return false

	_target_move_id = _target_move.move_id
	_target_move_name = _target_move.move_name
	_target_move_notation = _target_move.input_notation

	_classify_drill()
	_connect_fighter_signals()
	refresh_live_frame_data()
	drill_state_changed.emit(get_state_dict())
	return true


func _classify_drill() -> void:
	var kind_l: String = _target_move.kind.to_lower()
	var name_l: String = _target_move.move_name.to_lower()
	var nota_l: String = _target_move.input_notation.to_lower()

	_is_grab_drill = (kind_l == "grab" or name_l.contains("presa") or nota_l.contains("presa"))

	if (
		_target_move.slot_index == 15
		or kind_l == "sub"
		or kind_l == "substitution"
		or _target_move_id == "m15_substitution"
	):
		_drill_type = DRILL_SUBSTITUTION_L1
		_required_dummy_mode = "counter"
		_optimal_distance = DIST_SUB
	elif _target_move.is_jankie_link or _target_move.jp_cost >= 100.0 or _target_move.slot_index == 14:
		_drill_type = DRILL_JANKIE_LINK
		_required_dummy_mode = "stand"
		_optimal_distance = DIST_RANGED
	elif _target_move.sp_cost > 0.0 and _target_move.jp_cost <= 0.0:
		_drill_type = DRILL_SPECIAL_SP
		_required_dummy_mode = "stand"
		_optimal_distance = DIST_RANGED
	elif (
		_target_move.breaks_guard
		or _target_move.slot_index == 5
		or nota_l.contains("tenuto")
		or name_l.contains("tenuto")
	):
		_drill_type = DRILL_GUARD_BREAK
		_required_dummy_mode = "block"
		_optimal_distance = DIST_CLOSE
	else:
		_drill_type = DRILL_BASE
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
	_recent_target_trigger_msec = -10000

	var half_dist: float = _optimal_distance * 0.5
	_player.global_position = Vector3(-half_dist, 0.02, 0.0)
	_player.velocity = Vector3.ZERO
	_dummy.global_position = Vector3(half_dist, 0.02, 0.0)
	_dummy.velocity = Vector3.ZERO

	_dummy.training_mode = true
	_dummy.set_training_dummy_mode(_required_dummy_mode)
	_player.training_mode = true

	if _drill_type == DRILL_SPECIAL_SP:
		_player.add_sp(100.0)
	elif _drill_type == DRILL_JANKIE_LINK:
		_player.add_jp(100.0)
	elif _drill_type == DRILL_SUBSTITUTION_L1:
		_player.sim.sub_cd = 0.0
		_player.sub_cd_changed.emit(1.0)

	refresh_live_frame_data()
	drill_state_changed.emit(get_state_dict())


func _move_matches_target(mv: Dictionary) -> bool:
	if _target_move == null:
		return false
	var mv_id: String = str(mv.get("move_id", ""))
	if not mv_id.is_empty() and mv_id == _target_move_id:
		return true
	var mv_slot: int = int(mv.get("slot_index", -1))
	if mv_slot > 0 and mv_slot == _target_move.slot_index:
		return true
	var mv_name: String = str(mv.get("name", mv.get("move_name", ""))).to_lower()
	if not mv_name.is_empty() and mv_name == _target_move_name.to_lower():
		return true
	if _player != null and is_instance_valid(_player) and _player.sim.active_move != null:
		if _player.sim.active_move.move_id == _target_move_id:
			return true
	return false


func _on_player_move_triggered(attacker: FighterActor, mv: Dictionary) -> void:
	if attacker != _player or _completed:
		return
	if _move_matches_target(mv):
		_recent_target_trigger_msec = Time.get_ticks_msec()
		if _drill_type == DRILL_SUBSTITUTION_L1 or _drill_type == DRILL_JANKIE_LINK:
			_complete_drill()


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
	var matched: bool = _move_matches_target(mv)
	var within_window: bool = (Time.get_ticks_msec() - _recent_target_trigger_msec) <= TRIGGER_CONFIRM_WINDOW_MS
	match _drill_type:
		DRILL_GUARD_BREAK:
			if matched or within_window or bool(mv.get("breaks_guard", false)):
				_complete_drill()
		DRILL_JANKIE_LINK:
			if matched or within_window or bool(mv.get("is_jankie_link", false)):
				_complete_drill()
		DRILL_SPECIAL_SP, DRILL_BASE:
			if not is_blocked and (matched or within_window):
				_complete_drill()


func _on_player_substitution_triggered(actor: FighterActor) -> void:
	if actor != _player or _completed:
		return
	if _drill_type == DRILL_SUBSTITUTION_L1:
		_complete_drill()


func _on_dummy_guard_broken(victim: FighterActor) -> void:
	if victim != _dummy or _completed:
		return
	if _drill_type == DRILL_GUARD_BREAK:
		_complete_drill()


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


func _unhandled_input(event: InputEvent) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.match_active:
		return
	if event.is_echo():
		return
	if event.is_action_pressed("attack_light") or event.is_action_pressed("atk_1"):
		record_action("{LIGHT}")
	elif event.is_action_pressed("attack_heavy") or event.is_action_pressed("atk_2"):
		record_action("{HEAVY}")
	elif (
		event.is_action_pressed("special_move")
		or event.is_action_pressed("jankie_link")
		or event.is_action_pressed("atk_4")
	):
		record_action("{SPECIAL}")
	elif event.is_action_pressed("grab_move"):
		record_action("{GRAB}")
	elif event.is_action_pressed("block"):
		record_action("{BLOCK}")
	elif event.is_action_pressed("dash_step"):
		record_action("{DASH}")
	elif event.is_action_pressed("substitution") or event.is_action_pressed("atk_3"):
		record_action("{SUBSTITUTION}")
	elif event.is_action_pressed("move_up"):
		record_action("↑")
	elif event.is_action_pressed("move_down"):
		record_action("↓")
	elif event.is_action_pressed("move_left"):
		record_action("←")
	elif event.is_action_pressed("move_right"):
		record_action("→")


func record_action(token: String) -> void:
	if token.is_empty():
		return
	var fcount: int = Engine.get_physics_frames()
	var formatted: String = token
	if has_node("/root/InputPromptManager"):
		formatted = str(get_node("/root/InputPromptManager").call("format_tokens", token))
	var entry: Dictionary = {
		"token": token,
		"label": formatted,
		"frame": fcount,
		"delta_frames": maxi(0, fcount - _last_frame_count) if _last_frame_count > 0 else 0,
		"time_ms": Time.get_ticks_msec(),
	}
	_last_frame_count = fcount
	_input_history.append(entry)
	while _input_history.size() > INPUT_HISTORY_MAX:
		_input_history.pop_front()
	input_recorded.emit(entry)


func get_input_history() -> Array[Dictionary]:
	return _input_history.duplicate()


func refresh_live_frame_data() -> bool:
	var mv: MoveData = _target_move
	var cur_frame: int = 0
	var phase: String = "IDLE"

	if _player != null and is_instance_valid(_player):
		var p_sim: FighterSimulation = _player.sim
		if p_sim != null and p_sim.state == FighterSimulation.State.ATTACKING and p_sim.active_move != null:
			mv = p_sim.active_move
			cur_frame = p_sim.move_frame
			var act_end: int = mv.startup_frames + mv.active_frames
			if cur_frame < mv.startup_frames:
				phase = "STARTUP"
			elif cur_frame < act_end:
				phase = "ACTIVE"
			else:
				phase = "RECOVERY"

	var s_f: int = mv.startup_frames if mv != null else 0
	var a_f: int = mv.active_frames if mv != null else 0
	var r_f: int = mv.recovery_frames if mv != null else 0
	var adv_hit: int = (mv.hit_stun_frames - r_f) if mv != null else 0
	var adv_blk: int = (mv.block_stun_frames - r_f) if mv != null else 0

	var changed: bool = (
		live_startup_frames != s_f
		or live_active_frames != a_f
		or live_recovery_frames != r_f
		or live_current_frame != cur_frame
		or live_phase != phase
		or live_advantage_hit != adv_hit
		or live_advantage_block != adv_blk
	)
	if changed:
		live_startup_frames = s_f
		live_active_frames = a_f
		live_recovery_frames = r_f
		live_current_frame = cur_frame
		live_phase = phase
		live_advantage_hit = adv_hit
		live_advantage_block = adv_blk
	return changed


func get_live_frame_data() -> Dictionary:
	refresh_live_frame_data()
	return {
		"startup_frames": live_startup_frames,
		"active_frames": live_active_frames,
		"recovery_frames": live_recovery_frames,
		"current_frame": live_current_frame,
		"phase": live_phase,
		"advantage_hit": live_advantage_hit,
		"advantage_block": live_advantage_block,
	}


func get_state_dict() -> Dictionary:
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
	}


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
