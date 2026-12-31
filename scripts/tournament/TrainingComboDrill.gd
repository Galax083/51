class_name TrainingComboDrill
extends Node

## Protocollo Drill di prova combo per la Stanza Allenamento 04 (Alpha 0.6+).
## Gestisce classificazione automatica del drill (6 categorie + presa), playlist guidate multi-step,
## setup dummy/risorse, rilevamento completamento, Input History Tape (buffer 10 input) e Frame Data live.

signal drill_state_changed(state: Dictionary)
signal drill_completed(fighter_id: String, move_index: int, move_id: String)
signal playlist_step_changed(step_index: int, total_steps: int, state: Dictionary)
signal playlist_completed(fighter_id: String, playlist_id: String)
signal input_recorded(entry: Dictionary)

const DEFAULT_RETURN_SCENE: String = "res://scenes/dossier/TopSecretBunkerFile.tscn"
const DEFAULT_PLAYLIST_ID: String = "combat_fundamentals"
const INPUT_HISTORY_MAX: int = TrainingTelemetry.INPUT_HISTORY_MAX
const TRIGGER_CONFIRM_WINDOW_MS: int = 1200
const AUTO_ADVANCE_DELAY_SEC: float = 1.25
const DUMMY_PROBE_INITIAL_DELAY_SEC: float = 0.85
const DUMMY_PROBE_INTERVAL_SEC: float = 1.55
const DUMMY_PROBE_MAX_DIST: float = 3.25

const DIST_CLOSE: float = 1.45
const DIST_SUB: float = 1.80
const DIST_RANGED: float = 2.20

const DRILL_BASE: String = "base"
const DRILL_GUARD_DEFENSE: String = "guard_defense"
const DRILL_GUARD_BREAK: String = "guard_break"
const DRILL_GRAB: String = "grab"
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
var _target_objective_text: String = ""
var _target_move: MoveData = null
var _return_to: String = DEFAULT_RETURN_SCENE
var _drill_type: String = DRILL_BASE
var _is_grab_drill: bool = false
var _is_synthetic_step: bool = false
var _required_dummy_mode: String = "stand"
var _optimal_distance: float = DIST_CLOSE
var _completed: bool = false
var _recent_target_trigger_msec: int = -10000
var _signals_connected: bool = false
var _telemetry: TrainingTelemetry = null
var _owns_telemetry: bool = false

# Stato playlist multi-step (zero-allocation nel loop physics)
var _playlist: Array[Dictionary] = []
var _is_playlist: bool = false
var _playlist_id: String = DEFAULT_PLAYLIST_ID
var _playlist_index: int = 0
var _playlist_completed: bool = false
var _auto_advance_timer: float = 0.0
var _dummy_probe_timer: float = 0.0
var _dummy_auto_probe: bool = false


func _ready() -> void:
	set_physics_process(false)


func _exit_tree() -> void:
	set_physics_process(false)
	_disconnect_fighter_signals()
	_disconnect_telemetry()


func _physics_process(delta: float) -> void:
	if _auto_advance_timer > 0.0:
		_auto_advance_timer -= delta
		if _auto_advance_timer <= 0.0:
			_auto_advance_timer = 0.0
			advance_playlist_step()
		return

	if _dummy_auto_probe and not _completed and _dummy != null and _player != null:
		if is_instance_valid(_dummy) and is_instance_valid(_player) and _dummy.match_active:
			if _dummy.sim.state == FighterSimulation.State.IDLE_MOVE:
				_dummy_probe_timer -= delta
				if _dummy_probe_timer <= 0.0:
					_dummy_probe_timer = DUMMY_PROBE_INTERVAL_SEC
					var dx: float = _player.global_position.x - _dummy.global_position.x
					var dz: float = _player.global_position.z - _dummy.global_position.z
					if dx * dx + dz * dz <= DUMMY_PROBE_MAX_DIST * DUMMY_PROBE_MAX_DIST:
						_dummy.perform_light()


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
	set_physics_process(false)
	_match_node = match_node
	_player = player
	_dummy = dummy
	_completed = false
	_recent_target_trigger_msec = -10000
	_playlist.clear()
	_is_playlist = false
	_playlist_id = DEFAULT_PLAYLIST_ID
	_playlist_index = 0
	_playlist_completed = false
	_auto_advance_timer = 0.0
	_dummy_probe_timer = DUMMY_PROBE_INITIAL_DELAY_SEC
	_dummy_auto_probe = false

	if _player == null or _dummy == null:
		return false

	_fighter_id = str(payload.get("fighter_id", _player.fighter_id))
	if _fighter_id.is_empty():
		_fighter_id = _player.fighter_id
	_return_to = str(payload.get("return_to", DEFAULT_RETURN_SCENE))
	if _return_to.is_empty():
		_return_to = DEFAULT_RETURN_SCENE

	var playlist_raw: Variant = payload.get("playlist", [])
	if playlist_raw is Array and not (playlist_raw as Array).is_empty():
		for item_v: Variant in playlist_raw as Array:
			if item_v is Dictionary:
				_playlist.append((item_v as Dictionary).duplicate(true))
		if not _playlist.is_empty():
			_is_playlist = true
			var pid: String = str(payload.get("playlist_id", DEFAULT_PLAYLIST_ID)).strip_edges()
			_playlist_id = pid if not pid.is_empty() else DEFAULT_PLAYLIST_ID
			_playlist_index = clampi(int(payload.get("playlist_start_index", 0)), 0, _playlist.size() - 1)

	var step_cfg: Dictionary = _playlist[_playlist_index] if _is_playlist else payload
	if not _load_step_config(step_cfg):
		return false

	_connect_fighter_signals()
	var tel: TrainingTelemetry = _ensure_telemetry()
	tel.set_player(_player)
	tel.set_fallback_move(_target_move)
	tel.clear_history()
	_sync_physics_process_state()
	refresh_live_frame_data()
	drill_state_changed.emit(get_state_dict())
	if _is_playlist:
		playlist_step_changed.emit(_playlist_index, _playlist.size(), get_state_dict())
	return true


func _resolve_fighter_data() -> FighterData:
	var fd: FighterData = CombatDatabase.get_fighter_data(_fighter_id)
	if fd == null and _player != null:
		fd = _player.fighter_data
	return fd


func _is_italian_locale() -> bool:
	return has_node("/root/GameState") and str(GameState.locale).to_lower().begins_with("it")


func _load_step_config(step_cfg: Dictionary) -> bool:
	var fd: FighterData = _resolve_fighter_data()
	if fd == null or fd.moves.is_empty():
		return false

	_completed = false
	_recent_target_trigger_msec = -10000
	_auto_advance_timer = 0.0
	_dummy_probe_timer = DUMMY_PROBE_INITIAL_DELAY_SEC
	_target_objective_text = ""

	var drill_override: String = str(step_cfg.get("drill_type", "")).strip_edges().to_lower()
	_is_synthetic_step = (
		bool(step_cfg.get("is_synthetic", false)) or drill_override in [DRILL_GUARD_DEFENSE, DRILL_GRAB]
	)

	_target_move_index = clampi(int(step_cfg.get("target_move_index", 0)), 0, maxi(0, fd.moves.size() - 1))
	_target_move = fd.get_move_by_slot(_target_move_index + 1)
	if _target_move == null and _target_move_index >= 0 and _target_move_index < fd.moves.size():
		_target_move = fd.moves[_target_move_index]
	if _target_move == null:
		return false

	var is_it: bool = _is_italian_locale()
	var custom_id: String = str(step_cfg.get("move_id", "")).strip_edges()
	var custom_name: String = (
		str(step_cfg.get("title_it" if is_it else "title_en", step_cfg.get("move_name", ""))).strip_edges()
	)
	var custom_notation: String = str(step_cfg.get("input_notation", "")).strip_edges()
	var custom_objective: String = (
		str(step_cfg.get("objective_it" if is_it else "objective_en", step_cfg.get("objective_text", ""))).strip_edges()
	)

	_target_move_id = custom_id if not custom_id.is_empty() else _target_move.move_id
	_target_move_name = custom_name if not custom_name.is_empty() else _target_move.move_name
	_target_move_notation = custom_notation if not custom_notation.is_empty() else _target_move.input_notation
	_target_objective_text = custom_objective

	_classify_drill(drill_override, step_cfg)
	if _telemetry != null and is_instance_valid(_telemetry):
		_telemetry.set_fallback_move(_target_move)
	_sync_physics_process_state()
	return true


func _sync_physics_process_state() -> void:
	var need_tick: bool = _is_playlist or _dummy_auto_probe or _auto_advance_timer > 0.0
	set_physics_process(need_tick)


func _classify_drill(drill_override: String = "", step_cfg: Dictionary = {}) -> void:
	var kind_l: String = _target_move.kind.to_lower()
	var name_l: String = _target_move_name.to_lower()
	var nota_l: String = _target_move_notation.to_lower()

	_is_grab_drill = (
		drill_override == DRILL_GRAB or kind_l == "grab" or name_l.contains("presa") or nota_l.contains("presa")
	)
	_dummy_auto_probe = false

	if drill_override == DRILL_GUARD_DEFENSE:
		_drill_type = DRILL_GUARD_DEFENSE
		_required_dummy_mode = "counter"
		_optimal_distance = 1.55
		_dummy_auto_probe = true
	elif drill_override == DRILL_GRAB:
		_drill_type = DRILL_GRAB
		_required_dummy_mode = "block"
		_optimal_distance = DIST_CLOSE
	elif (
		drill_override == DRILL_SUBSTITUTION_L1
		or _target_move.slot_index == 15
		or kind_l == "sub"
		or kind_l == "substitution"
		or _target_move_id == "m15_substitution"
	):
		_drill_type = DRILL_SUBSTITUTION_L1
		_required_dummy_mode = "counter"
		_optimal_distance = DIST_SUB
		_dummy_auto_probe = _is_playlist or bool(step_cfg.get("dummy_auto_probe", false))
	elif (
		drill_override == DRILL_JANKIE_LINK
		or _target_move.is_jankie_link
		or _target_move.jp_cost >= 100.0
		or _target_move.slot_index == 14
	):
		_drill_type = DRILL_JANKIE_LINK
		_required_dummy_mode = "stand"
		_optimal_distance = DIST_RANGED
	elif drill_override == DRILL_SPECIAL_SP or (_target_move.sp_cost > 0.0 and _target_move.jp_cost <= 0.0):
		_drill_type = DRILL_SPECIAL_SP
		_required_dummy_mode = "stand"
		_optimal_distance = DIST_RANGED
	elif (
		drill_override == DRILL_GUARD_BREAK
		or _target_move.breaks_guard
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

	var dummy_override: String = str(step_cfg.get("dummy_mode", "")).strip_edges().to_lower()
	if not dummy_override.is_empty():
		_required_dummy_mode = dummy_override
	if step_cfg.has("optimal_distance"):
		_optimal_distance = maxf(1.1, float(step_cfg.get("optimal_distance", _optimal_distance)))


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
		var cb_dhit := Callable(self, "_on_dummy_attack_landed")
		if not _dummy.attack_landed.is_connected(cb_dhit):
			_dummy.attack_landed.connect(cb_dhit)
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
		var cb_dhit := Callable(self, "_on_dummy_attack_landed")
		if _dummy.attack_landed.is_connected(cb_dhit):
			_dummy.attack_landed.disconnect(cb_dhit)
	_signals_connected = false


func apply_drill_setup() -> void:
	if _player == null or _dummy == null or not is_instance_valid(_player) or not is_instance_valid(_dummy):
		return
	_completed = false
	_recent_target_trigger_msec = -10000
	_auto_advance_timer = 0.0
	_dummy_probe_timer = DUMMY_PROBE_INITIAL_DELAY_SEC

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

	_sync_physics_process_state()
	refresh_live_frame_data()
	drill_state_changed.emit(get_state_dict())


func advance_playlist_step() -> bool:
	if not _is_playlist:
		return false
	_auto_advance_timer = 0.0
	var next_idx: int = _playlist_index + 1
	if next_idx >= _playlist.size():
		return false
	_playlist_index = next_idx
	if not _load_step_config(_playlist[_playlist_index]):
		return false
	if _telemetry != null and is_instance_valid(_telemetry):
		_telemetry.clear_history()
	if _match_node != null and is_instance_valid(_match_node) and _match_node.has_method("reset_training_state"):
		_match_node.call("reset_training_state")
	else:
		apply_drill_setup()
	playlist_step_changed.emit(_playlist_index, _playlist.size(), get_state_dict())
	return true


func _move_matches_target(mv: Dictionary) -> bool:
	if _target_move == null:
		return false
	var mv_id: String = str(mv.get("move_id", ""))
	if not mv_id.is_empty() and mv_id == _target_move_id:
		return true
	var mv_slot: int = int(mv.get("slot_index", -1))
	if not _is_synthetic_step and mv_slot > 0 and mv_slot == _target_move.slot_index:
		return true
	var mv_name: String = str(mv.get("name", mv.get("move_name", ""))).to_lower()
	if not mv_name.is_empty() and mv_name == _target_move_name.to_lower():
		return true
	if not _is_synthetic_step and _player != null and is_instance_valid(_player) and _player.sim.active_move != null:
		if _player.sim.active_move.move_id == _target_move_id:
			return true
	return false


func _on_player_move_triggered(attacker: FighterActor, mv: Dictionary) -> void:
	if attacker != _player or _completed:
		return
	if _drill_type == DRILL_GUARD_DEFENSE:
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
	if _drill_type == DRILL_GUARD_DEFENSE:
		return
	var matched: bool = _move_matches_target(mv)
	var within_window: bool = (Time.get_ticks_msec() - _recent_target_trigger_msec) <= TRIGGER_CONFIRM_WINDOW_MS
	var kind_l: String = str(mv.get("kind", "")).to_lower()
	var mv_id_l: String = str(mv.get("move_id", "")).to_lower()
	match _drill_type:
		DRILL_GRAB:
			if kind_l == "grab" or mv_id_l.contains("grab") or matched:
				_complete_drill()
		DRILL_GUARD_BREAK:
			if matched or within_window or (bool(mv.get("breaks_guard", false)) and kind_l != "grab"):
				_complete_drill()
		DRILL_JANKIE_LINK:
			if matched or within_window or bool(mv.get("is_jankie_link", false)):
				_complete_drill()
		DRILL_SPECIAL_SP:
			if not is_blocked and (matched or within_window or float(mv.get("sp_cost", 0.0)) > 0.0):
				_complete_drill()
		DRILL_BASE:
			if not is_blocked and (matched or within_window):
				_complete_drill()


func _on_dummy_attack_landed(
	attacker: FighterActor,
	victim: FighterActor,
	_dmg: float,
	_mv: Dictionary,
	is_blocked: bool,
	_is_finisher: bool,
	_applied_status: String
) -> void:
	if attacker != _dummy or victim != _player or _completed:
		return
	if _drill_type == DRILL_GUARD_DEFENSE and is_blocked:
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
		if _is_synthetic_step:
			if gs.has_method("certify_training_combo"):
				gs.call("certify_training_combo", "%s:step:%s" % [_fighter_id, _target_move_id])
		elif gs.has_method("mark_combo_trial_completed"):
			gs.call("mark_combo_trial_completed", _fighter_id, _target_move_index, _target_move_id)
		elif gs.has_method("certify_training_combo"):
			gs.call("certify_training_combo", "%s:%d:%s" % [_fighter_id, _target_move_index, _target_move_id])

	var finished_playlist_now: bool = false
	if _is_playlist:
		if _playlist_index + 1 < _playlist.size():
			_auto_advance_timer = AUTO_ADVANCE_DELAY_SEC
			_sync_physics_process_state()
		else:
			_playlist_completed = true
			finished_playlist_now = true
			if has_node("/root/GameState"):
				var gs_p: Node = get_node("/root/GameState")
				if gs_p.has_method("certify_training_playlist"):
					gs_p.call("certify_training_playlist", _fighter_id, _playlist_id)
				elif gs_p.has_method("certify_training_combo"):
					gs_p.call("certify_training_combo", "%s:playlist:%s" % [_fighter_id, _playlist_id])

	drill_state_changed.emit(get_state_dict())
	drill_completed.emit(_fighter_id, _target_move_index, _target_move_id)
	if finished_playlist_now:
		playlist_completed.emit(_fighter_id, _playlist_id)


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
	return {
		"fighter_id": _fighter_id,
		"target_move_index": _target_move_index,
		"move_id": _target_move_id,
		"move_name": _target_move_name,
		"input_notation": _target_move_notation,
		"objective_text": _target_objective_text,
		"drill_type": _drill_type,
		"dummy_mode": _required_dummy_mode,
		"optimal_distance": _optimal_distance,
		"return_to": _return_to,
		"completed": _completed,
		"is_playlist": _is_playlist,
		"playlist_id": _playlist_id,
		"playlist_step": _playlist_index,
		"playlist_total": _playlist.size(),
		"playlist_completed": _playlist_completed,
		"has_next_step": has_next_playlist_step(),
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


func is_playlist_mode() -> bool:
	return _is_playlist


func get_playlist_id() -> String:
	return _playlist_id


func get_playlist_index() -> int:
	return _playlist_index


func get_playlist_size() -> int:
	return _playlist.size()


func is_playlist_completed() -> bool:
	return _playlist_completed


func has_next_playlist_step() -> bool:
	return _is_playlist and (_playlist_index + 1 < _playlist.size())
