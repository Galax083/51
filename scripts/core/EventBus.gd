extends Node

## Autoload EventBus centrale (`Alpha 0.1`).
## Disaccoppia combat, progressione, audio, UI e input con segnali tipizzati staticamente.

signal move_landed(
	attacker_id: String, victim_id: String, move_id: String, damage: float, is_blocked: bool, is_finisher: bool
)
signal jankie_link_started(attacker_id: String, victim_id: String)
signal substitution_triggered(actor_id: String, player_slot: int)
signal match_finished(winner_id: String, loser_id: String, mode: String, p1_won: bool, p1_rounds: int, p2_rounds: int)
signal trophy_unlocked(trophy_id: String)
signal evidence_collected(evidence_id: String)
signal input_device_changed(device_name: String)
signal settings_applied(preset: String)
signal gamepad_disconnected(device_id: int, player_slot: int)
signal gamepad_reconnected(device_id: int, player_slot: int)
signal save_load_failed(reason: String, details: Dictionary)
signal save_write_failed(scope: String, reason: String, details: Dictionary)
signal scene_load_failed(scene_path: String, reason: String, details: Dictionary)

const MAX_EVENT_HISTORY: int = 100

var _event_history: Array[Dictionary] = []


func _push_event(category: String, signal_name: String, details: Dictionary) -> void:
	(
		_event_history
		. append(
			{
				"time_ms": Time.get_ticks_msec(),
				"category": category,
				"signal": signal_name,
				"details": details,
			}
		)
	)
	while _event_history.size() > MAX_EVENT_HISTORY:
		_event_history.remove_at(0)


func record_event(category: String, signal_name: String, details: Dictionary = {}) -> void:
	_push_event(category, signal_name, details)


func get_recent_events(category_filter: String = "") -> Array[Dictionary]:
	if category_filter.is_empty() or category_filter == "ALL":
		return _event_history.duplicate()
	var filtered: Array[Dictionary] = []
	for item: Dictionary in _event_history:
		if str(item.get("category", "")) == category_filter:
			filtered.append(item)
	return filtered


func clear_event_history() -> void:
	_event_history.clear()


func emit_move_landed(
	attacker_id: String, victim_id: String, move_id: String, damage: float, is_blocked: bool, is_finisher: bool
) -> void:
	_push_event(
		"combat",
		"move_landed",
		{
			"attacker_id": attacker_id,
			"victim_id": victim_id,
			"move_id": move_id,
			"damage": damage,
			"is_blocked": is_blocked,
			"is_finisher": is_finisher,
		}
	)
	move_landed.emit(attacker_id, victim_id, move_id, damage, is_blocked, is_finisher)


func emit_jankie_link_started(attacker_id: String, victim_id: String) -> void:
	_push_event(
		"combat",
		"jankie_link_started",
		{
			"attacker_id": attacker_id,
			"victim_id": victim_id,
		}
	)
	jankie_link_started.emit(attacker_id, victim_id)


func emit_substitution_triggered(actor_id: String, player_slot: int) -> void:
	_push_event(
		"combat",
		"substitution_triggered",
		{
			"actor_id": actor_id,
			"player_slot": player_slot,
		}
	)
	substitution_triggered.emit(actor_id, player_slot)


func emit_match_finished(
	winner_id: String, loser_id: String, mode: String, p1_won: bool, p1_rounds: int, p2_rounds: int
) -> void:
	_push_event(
		"match",
		"match_finished",
		{
			"winner_id": winner_id,
			"loser_id": loser_id,
			"mode": mode,
			"p1_won": p1_won,
			"p1_rounds": p1_rounds,
			"p2_rounds": p2_rounds,
		}
	)
	match_finished.emit(winner_id, loser_id, mode, p1_won, p1_rounds, p2_rounds)


func emit_trophy_unlocked(trophy_id: String) -> void:
	_push_event("progression", "trophy_unlocked", {"trophy_id": trophy_id})
	trophy_unlocked.emit(trophy_id)


func emit_evidence_collected(evidence_id: String) -> void:
	_push_event("progression", "evidence_collected", {"evidence_id": evidence_id})
	evidence_collected.emit(evidence_id)


func emit_input_device_changed(device_name: String) -> void:
	_push_event("system", "input_device_changed", {"device_name": device_name})
	input_device_changed.emit(device_name)


func emit_settings_applied(preset: String) -> void:
	_push_event("system", "settings_applied", {"preset": preset})
	settings_applied.emit(preset)


func emit_gamepad_disconnected(device_id: int, player_slot: int) -> void:
	_push_event(
		"input",
		"gamepad_disconnected",
		{
			"device_id": device_id,
			"player_slot": player_slot,
		}
	)
	gamepad_disconnected.emit(device_id, player_slot)


func emit_gamepad_reconnected(device_id: int, player_slot: int) -> void:
	_push_event(
		"input",
		"gamepad_reconnected",
		{
			"device_id": device_id,
			"player_slot": player_slot,
		}
	)
	gamepad_reconnected.emit(device_id, player_slot)


func emit_save_load_failed(reason: String, details: Dictionary = {}) -> void:
	var payload: Dictionary = details.duplicate(true)
	payload["reason"] = reason
	_push_event("system", "save_load_failed", payload)
	save_load_failed.emit(reason, payload)


func emit_save_write_failed(scope: String, reason: String, details: Dictionary = {}) -> void:
	var payload: Dictionary = details.duplicate(true)
	payload["scope"] = scope
	payload["reason"] = reason
	_push_event("system", "save_write_failed", payload)
	save_write_failed.emit(scope, reason, payload)


func emit_scene_load_failed(scene_path: String, reason: String, details: Dictionary = {}) -> void:
	var payload: Dictionary = details.duplicate(true)
	payload["scene_path"] = scene_path
	payload["reason"] = reason
	_push_event("system", "scene_load_failed", payload)
	scene_load_failed.emit(scene_path, reason, payload)
