class_name TrainingTelemetry
extends Node

## Modulo standalone di telemetria per la Stanza dell'Allenamento 04.
## Cattura l'Input History Tape (fino a 12 input recenti con glifi adattivi)
## e calcola i Frame Data live (Startup / Active / Recovery + vantaggio Hit/Block)
## con zero allocazioni per-frame in refresh_live_frame_data().
## Condiviso sia dal Free Training che dai Combo Drill guidati del Dossier.

signal input_recorded(entry: Dictionary)

const INPUT_HISTORY_MAX: int = 12

# Campi live zero-allocation letti dall'HUD in _process()
var live_startup_frames: int = 0
var live_active_frames: int = 0
var live_recovery_frames: int = 0
var live_current_frame: int = 0
var live_phase: String = "IDLE"
var live_advantage_hit: int = 0
var live_advantage_block: int = 0
var live_move_name: String = ""

var _player: FighterActor = null
var _fallback_move: MoveData = null
var _last_attack_move: MoveData = null
var _input_history: Array[Dictionary] = []
var _last_frame_count: int = 0
var _capture_enabled: bool = true


func setup(player: FighterActor, fallback_move: MoveData = null) -> void:
	_player = player
	_fallback_move = fallback_move
	_last_attack_move = null
	_input_history.clear()
	_last_frame_count = 0
	_capture_enabled = true
	refresh_live_frame_data()


func set_player(player: FighterActor) -> void:
	_player = player
	_last_attack_move = null
	refresh_live_frame_data()


func set_fallback_move(mv: MoveData) -> void:
	_fallback_move = mv
	refresh_live_frame_data()


func set_capture_enabled(enabled: bool) -> void:
	_capture_enabled = enabled


func is_capture_enabled() -> bool:
	return _capture_enabled


func clear_history() -> void:
	_input_history.clear()
	_last_frame_count = 0


func reset_frame_preview() -> void:
	_last_attack_move = null
	refresh_live_frame_data()


func _unhandled_input(event: InputEvent) -> void:
	if not _capture_enabled:
		return
	if _player == null or not is_instance_valid(_player) or not _player.match_active:
		return
	if _player.training_input_suspended:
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
	elif event.is_action_pressed("jump"):
		record_action("{JUMP}")
	elif (
		(InputMap.has_action("move_forward") and event.is_action_pressed("move_forward"))
		or (InputMap.has_action("move_up") and event.is_action_pressed("move_up"))
	):
		record_action("↑")
	elif (
		(InputMap.has_action("move_back") and event.is_action_pressed("move_back"))
		or (InputMap.has_action("move_down") and event.is_action_pressed("move_down"))
	):
		record_action("↓")
	elif event.is_action_pressed("move_left"):
		record_action("←")
	elif event.is_action_pressed("move_right"):
		record_action("→")


func record_action(token: String) -> void:
	if token.is_empty():
		return
	var fcount: int = Engine.get_physics_frames()
	var formatted: String = _format_token(token)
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


func _format_token(token: String) -> String:
	if has_node("/root/InputPromptManager"):
		return str(get_node("/root/InputPromptManager").call("format_tokens", token))
	return token


func refresh_input_labels() -> void:
	for i: int in range(_input_history.size()):
		var entry: Dictionary = _input_history[i]
		var tok: String = str(entry.get("token", ""))
		entry["label"] = _format_token(tok)


func get_input_history() -> Array[Dictionary]:
	return _input_history.duplicate()


func get_input_history_ref() -> Array[Dictionary]:
	return _input_history


func refresh_live_frame_data() -> bool:
	var mv: MoveData = _last_attack_move if _last_attack_move != null else _fallback_move
	var cur_frame: int = 0
	var phase: String = "IDLE"

	if _player != null and is_instance_valid(_player):
		var p_sim: FighterSimulation = _player.sim
		if p_sim != null and p_sim.state == FighterSimulation.State.ATTACKING and p_sim.active_move != null:
			mv = p_sim.active_move
			_last_attack_move = mv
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
	var m_name: String = mv.move_name if mv != null else ""

	var changed: bool = (
		live_startup_frames != s_f
		or live_active_frames != a_f
		or live_recovery_frames != r_f
		or live_current_frame != cur_frame
		or live_phase != phase
		or live_advantage_hit != adv_hit
		or live_advantage_block != adv_blk
		or live_move_name != m_name
	)
	if changed:
		live_startup_frames = s_f
		live_active_frames = a_f
		live_recovery_frames = r_f
		live_current_frame = cur_frame
		live_phase = phase
		live_advantage_hit = adv_hit
		live_advantage_block = adv_blk
		live_move_name = m_name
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
		"move_name": live_move_name,
	}
