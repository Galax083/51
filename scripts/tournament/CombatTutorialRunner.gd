class_name CombatTutorialRunner
extends Node

## Interactive Combat Tutorial controller loaded by TournamentMatch when
## pending_match["mode"] == "tutorial".
## Reuses FighterActor public signals, existing dummy modes (stand, block, counter),
## and TrainingTelemetry without modifying core fighter physics.
## Zero per-frame allocations in _physics_process().

signal lesson_changed(state: Dictionary)
signal lesson_progress_changed(current_count: int, target_count: int, passed: bool)
signal lesson_completed(lesson_id: String, lesson_index: int)
signal tutorial_finished(all_completed: bool)

const AUTO_ADVANCE_DELAY_SEC: float = 1.35
const DASH_DEBOUNCE_SEC: float = 0.25
const LIGHT_CHAIN_WINDOW_SEC: float = 1.85
const DUMMY_PROBE_INTERVAL_SEC: float = 1.65
const DUMMY_PROBE_MAX_DIST: float = 3.20

var _match_node: Node = null
var _player: FighterActor = null
var _dummy: FighterActor = null
var _telemetry: TrainingTelemetry = null
var _signals_connected: bool = false

var _lesson_index: int = 0
var _lesson_id: String = ""
var _target_count: int = 1
var _current_count: int = 0
var _lesson_passed: bool = false
var _single_lesson_only: bool = false
var _tutorial_done: bool = false
var _return_overlay: String = ""

# Pre-allocated scalar timers/trackers (zero per-frame allocations)
var _advance_timer: float = 0.0
var _dash_debounce_timer: float = 0.0
var _light_hit_window_timer: float = 0.0
var _dummy_probe_timer: float = 0.0
var _dummy_auto_attack: bool = false
var _last_player_sp: float = 0.0
var _last_player_jp: float = 0.0
var _sp_spent_window_timer: float = 0.0


func _exit_tree() -> void:
	teardown()


func teardown() -> void:
	_disconnect_fighter_signals()
	_telemetry = null
	_player = null
	_dummy = null
	_match_node = null
	set_physics_process(false)


func attach_telemetry(telemetry: TrainingTelemetry) -> void:
	_telemetry = telemetry


func setup(match_node: Node, player: FighterActor, dummy: FighterActor, payload: Dictionary) -> bool:
	_disconnect_fighter_signals()
	_match_node = match_node
	_player = player
	_dummy = dummy
	if _player == null or _dummy == null:
		return false

	var start_idx: int = int(payload.get("tutorial_lesson_index", 0))
	var lesson_id_override: String = str(payload.get("tutorial_lesson_id", ""))
	if not lesson_id_override.is_empty():
		var resolved: int = CombatTutorialCatalog.get_lesson_index_by_id(lesson_id_override)
		if resolved >= 0:
			start_idx = resolved

	_lesson_index = clampi(start_idx, 0, CombatTutorialCatalog.get_lesson_count() - 1)
	_single_lesson_only = bool(payload.get("tutorial_single_lesson", false))
	_return_overlay = str(payload.get("return_overlay", ""))
	_tutorial_done = false

	_connect_fighter_signals()
	set_physics_process(true)
	_load_lesson_metadata(_lesson_index)
	return true


func _load_lesson_metadata(idx: int) -> void:
	var lesson: Dictionary = CombatTutorialCatalog.get_lesson(idx)
	_lesson_index = idx
	_lesson_id = str(lesson.get("id", ""))
	_target_count = maxi(1, int(lesson.get("target_count", 1)))
	_dummy_auto_attack = bool(lesson.get("dummy_auto_attack", false))
	_current_count = 0
	_lesson_passed = false
	_advance_timer = 0.0
	_dash_debounce_timer = 0.0
	_light_hit_window_timer = 0.0
	_dummy_probe_timer = 1.0
	_sp_spent_window_timer = 0.0


func apply_lesson_setup() -> void:
	if _player == null or _dummy == null or not is_instance_valid(_player) or not is_instance_valid(_dummy):
		return
	var lesson: Dictionary = CombatTutorialCatalog.get_lesson(_lesson_index)
	if lesson.is_empty():
		return

	_load_lesson_metadata(_lesson_index)

	var spacing: float = float(lesson.get("spacing", 1.80))
	var half_dist: float = spacing * 0.5
	_player.global_position = Vector3(-half_dist, 0.02, 0.0)
	_player.velocity = Vector3.ZERO
	_dummy.global_position = Vector3(half_dist, 0.02, 0.0)
	_dummy.velocity = Vector3.ZERO

	_player.training_mode = true
	_dummy.training_mode = true
	_player.set_training_resource_refills(
		bool(lesson.get("refill_hp", true)),
		bool(lesson.get("refill_sp", true)),
		bool(lesson.get("refill_jp", false)),
		bool(lesson.get("refill_sub", true))
	)
	_dummy.set_training_resource_refills(true, true, true, true)
	_dummy.set_training_dummy_mode(str(lesson.get("dummy_mode", "stand")))

	if bool(lesson.get("grant_sp", false)):
		_player.add_sp(_player.sim.max_sp)
	if bool(lesson.get("grant_jp", false)):
		_player.add_jp(_player.sim.max_jp)
	if bool(lesson.get("reset_sub_cd", true)):
		_player.sim.sub_cd = 0.0
		_player.sub_cd_changed.emit(1.0)

	_last_player_sp = _player.sp
	_last_player_jp = _player.jp

	if _telemetry != null and is_instance_valid(_telemetry):
		_telemetry.clear_history()

	lesson_changed.emit(get_state_dict())
	lesson_progress_changed.emit(_current_count, _target_count, false)


func restart_current_lesson() -> void:
	_tutorial_done = false
	apply_lesson_setup()


func select_lesson(idx: int) -> void:
	var clamped: int = clampi(idx, 0, CombatTutorialCatalog.get_lesson_count() - 1)
	_tutorial_done = false
	_lesson_index = clamped
	apply_lesson_setup()


func skip_to_next_lesson() -> bool:
	var next_idx: int = _lesson_index + 1
	if next_idx >= CombatTutorialCatalog.get_lesson_count():
		_tutorial_done = true
		lesson_changed.emit(get_state_dict())
		tutorial_finished.emit(false)
		return false
	_lesson_index = next_idx
	apply_lesson_setup()
	return true


func _physics_process(delta: float) -> void:
	if _dash_debounce_timer > 0.0:
		_dash_debounce_timer = maxf(0.0, _dash_debounce_timer - delta)
	if _light_hit_window_timer > 0.0:
		_light_hit_window_timer = maxf(0.0, _light_hit_window_timer - delta)
	if _sp_spent_window_timer > 0.0:
		_sp_spent_window_timer = maxf(0.0, _sp_spent_window_timer - delta)

	if _lesson_passed and not _tutorial_done:
		_advance_timer -= delta
		if _advance_timer <= 0.0:
			_advance_after_pass()
		return

	if _dummy_auto_attack and not _lesson_passed and _dummy != null and _player != null:
		if is_instance_valid(_dummy) and is_instance_valid(_player) and _dummy.match_active:
			if _dummy.sim.state == FighterSimulation.State.IDLE_MOVE:
				_dummy_probe_timer -= delta
				if _dummy_probe_timer <= 0.0:
					_dummy_probe_timer = DUMMY_PROBE_INTERVAL_SEC
					var dx: float = _player.global_position.x - _dummy.global_position.x
					var dz: float = _player.global_position.z - _dummy.global_position.z
					var dist_sq: float = dx * dx + dz * dz
					if dist_sq <= DUMMY_PROBE_MAX_DIST * DUMMY_PROBE_MAX_DIST:
						_dummy.perform_light()


func _advance_after_pass() -> void:
	if _single_lesson_only or _lesson_index + 1 >= CombatTutorialCatalog.get_lesson_count():
		_tutorial_done = true
		var all_done: bool = _are_all_lessons_completed()
		lesson_changed.emit(get_state_dict())
		tutorial_finished.emit(all_done)
		return
	_lesson_index += 1
	apply_lesson_setup()


func _are_all_lessons_completed() -> bool:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_method("get_tutorial_completed_count"):
			return int(gs.call("get_tutorial_completed_count")) >= CombatTutorialCatalog.get_lesson_count()
	return false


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
		var cb_st := Callable(self, "_on_player_combat_state_changed")
		if not _player.combat_state_changed.is_connected(cb_st):
			_player.combat_state_changed.connect(cb_st)
		var cb_sp := Callable(self, "_on_player_sp_changed")
		if not _player.sp_changed.is_connected(cb_sp):
			_player.sp_changed.connect(cb_sp)
		var cb_jp := Callable(self, "_on_player_jp_changed")
		if not _player.jp_changed.is_connected(cb_jp):
			_player.jp_changed.connect(cb_jp)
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
		var cb_st := Callable(self, "_on_player_combat_state_changed")
		if _player.combat_state_changed.is_connected(cb_st):
			_player.combat_state_changed.disconnect(cb_st)
		var cb_sp := Callable(self, "_on_player_sp_changed")
		if _player.sp_changed.is_connected(cb_sp):
			_player.sp_changed.disconnect(cb_sp)
		var cb_jp := Callable(self, "_on_player_jp_changed")
		if _player.jp_changed.is_connected(cb_jp):
			_player.jp_changed.disconnect(cb_jp)
	if _dummy != null and is_instance_valid(_dummy):
		var cb_gb := Callable(self, "_on_dummy_guard_broken")
		if _dummy.guard_broken.is_connected(cb_gb):
			_dummy.guard_broken.disconnect(cb_gb)
		var cb_dhit := Callable(self, "_on_dummy_attack_landed")
		if _dummy.attack_landed.is_connected(cb_dhit):
			_dummy.attack_landed.disconnect(cb_dhit)
	_signals_connected = false


func _record_step_success() -> void:
	if _lesson_passed or _tutorial_done:
		return
	_current_count = mini(_target_count, _current_count + 1)
	if _current_count >= _target_count:
		_complete_current_lesson()
	else:
		if has_node("/root/AudioManager"):
			var am: Node = get_node("/root/AudioManager")
			if am.has_method("play_sfx"):
				am.call("play_sfx", "ui_select")
		lesson_progress_changed.emit(_current_count, _target_count, false)


func _complete_current_lesson() -> void:
	if _lesson_passed:
		return
	_lesson_passed = true
	_advance_timer = AUTO_ADVANCE_DELAY_SEC

	if has_node("/root/AudioManager"):
		var am: Node = get_node("/root/AudioManager")
		if am.has_method("play_sfx"):
			am.call("play_sfx", "dossier")

	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_method("mark_tutorial_lesson_completed"):
			gs.call("mark_tutorial_lesson_completed", _lesson_id, CombatTutorialCatalog.get_lesson_count())

	lesson_progress_changed.emit(_current_count, _target_count, true)
	lesson_completed.emit(_lesson_id, _lesson_index)


func _on_player_combat_state_changed(state_name: String) -> void:
	if _lesson_passed or _tutorial_done:
		return
	if _lesson_id == CombatTutorialCatalog.LESSON_MOVEMENT_DASH:
		if state_name == "Dash" and _dash_debounce_timer <= 0.0:
			_dash_debounce_timer = DASH_DEBOUNCE_SEC
			_record_step_success()


func _on_player_sp_changed(sp_val: float, _max_sp: float) -> void:
	if sp_val < _last_player_sp - 1.0:
		_sp_spent_window_timer = 1.25
	_last_player_sp = sp_val


func _on_player_jp_changed(jp_val: float, _max_jp: float) -> void:
	if _lesson_id == CombatTutorialCatalog.LESSON_JANKIE_LINK_JP:
		if not _lesson_passed and _last_player_jp >= 99.0 and jp_val < 10.0:
			_record_step_success()
	_last_player_jp = jp_val


func _on_player_move_triggered(attacker: FighterActor, mv: Dictionary) -> void:
	if attacker != _player or _lesson_passed or _tutorial_done:
		return
	if _lesson_id == CombatTutorialCatalog.LESSON_JANKIE_LINK_JP:
		var is_jl: bool = (
			bool(mv.get("is_jankie_link", false))
			or float(mv.get("jp_cost", 0.0)) >= 100.0
			or int(mv.get("slot_index", 0)) == 14
		)
		if is_jl:
			_record_step_success()


func _on_player_attack_landed(
	attacker: FighterActor,
	victim: FighterActor,
	_dmg: float,
	mv: Dictionary,
	is_blocked: bool,
	_is_finisher: bool,
	_applied_status: String
) -> void:
	if attacker != _player or victim != _dummy or _lesson_passed or _tutorial_done:
		return

	var kind_l: String = str(mv.get("kind", "")).to_lower()
	var move_id_l: String = str(mv.get("move_id", "")).to_lower()
	var slot_idx: int = int(mv.get("slot_index", 0))
	var sp_cost: float = float(mv.get("sp_cost", 0.0))
	var jp_cost: float = float(mv.get("jp_cost", 0.0))

	match _lesson_id:
		CombatTutorialCatalog.LESSON_LIGHT_HEAVY_CHAIN:
			if is_blocked:
				return
			var is_light: bool = (
				kind_l == "light"
				or move_id_l.contains("light")
				or (slot_idx >= 1 and slot_idx <= 3)
			)
			var is_heavy: bool = (
				kind_l == "heavy"
				or move_id_l.contains("heavy")
				or (slot_idx >= 4 and slot_idx <= 6)
			)
			if is_light:
				_light_hit_window_timer = LIGHT_CHAIN_WINDOW_SEC
			elif is_heavy and (_light_hit_window_timer > 0.0 or _player.combo_hits >= 2):
				_light_hit_window_timer = 0.0
				_record_step_success()
		CombatTutorialCatalog.LESSON_GUARD_BREAK:
			if bool(mv.get("breaks_guard", false)) and kind_l != "grab":
				_record_step_success()
		CombatTutorialCatalog.LESSON_CLOSE_GRAB:
			if kind_l == "grab" or move_id_l.contains("grab"):
				_record_step_success()
		CombatTutorialCatalog.LESSON_DIRECTIONAL_SP:
			if not is_blocked and ((sp_cost > 0.0 and jp_cost <= 0.0) or _sp_spent_window_timer > 0.0):
				_sp_spent_window_timer = 0.0
				_record_step_success()
		CombatTutorialCatalog.LESSON_JANKIE_LINK_JP:
			if bool(mv.get("is_jankie_link", false)) or jp_cost >= 100.0 or slot_idx == 14:
				_record_step_success()


func _on_dummy_attack_landed(
	attacker: FighterActor,
	victim: FighterActor,
	_dmg: float,
	_mv: Dictionary,
	is_blocked: bool,
	_is_finisher: bool,
	_applied_status: String
) -> void:
	if attacker != _dummy or victim != _player or _lesson_passed or _tutorial_done:
		return
	if _lesson_id == CombatTutorialCatalog.LESSON_GUARD_L2 and is_blocked:
		_record_step_success()


func _on_dummy_guard_broken(victim: FighterActor) -> void:
	if victim != _dummy or _lesson_passed or _tutorial_done:
		return
	if _lesson_id == CombatTutorialCatalog.LESSON_GUARD_BREAK:
		_record_step_success()


func _on_player_substitution_triggered(actor: FighterActor) -> void:
	if actor != _player or _lesson_passed or _tutorial_done:
		return
	if _lesson_id == CombatTutorialCatalog.LESSON_SUBSTITUTION_L1:
		_record_step_success()


func get_state_dict() -> Dictionary:
	var lesson: Dictionary = CombatTutorialCatalog.get_lesson(_lesson_index)
	var locale_code: String = ""
	if has_node("/root/GameState"):
		locale_code = str(get_node("/root/GameState").get("locale"))
	return {
		"lesson_index": _lesson_index,
		"lesson_count": CombatTutorialCatalog.get_lesson_count(),
		"lesson_id": _lesson_id,
		"title": CombatTutorialCatalog.get_localized_title(lesson, locale_code),
		"objective": CombatTutorialCatalog.get_localized_objective(lesson, locale_code),
		"prompt_tokens": str(lesson.get("prompt_tokens", "")),
		"current_count": _current_count,
		"target_count": _target_count,
		"passed": _lesson_passed,
		"finished": _tutorial_done,
		"single_lesson_only": _single_lesson_only,
		"return_overlay": _return_overlay,
	}


func get_lesson_index() -> int:
	return _lesson_index


func get_lesson_id() -> String:
	return _lesson_id


func get_return_overlay() -> String:
	return _return_overlay


func is_lesson_passed() -> bool:
	return _lesson_passed


func is_tutorial_finished() -> bool:
	return _tutorial_done
