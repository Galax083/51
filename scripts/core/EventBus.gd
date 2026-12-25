extends Node

## Autoload EventBus centrale (`Alpha 0.1`).
## Disaccoppia combat, progressione, audio, UI e input con segnali tipizzati staticamente.

signal move_landed(attacker_id: String, victim_id: String, move_id: String, damage: float, is_blocked: bool, is_finisher: bool)
signal jankie_link_started(attacker_id: String, victim_id: String)
signal substitution_triggered(actor_id: String, player_slot: int)
signal match_finished(winner_id: String, loser_id: String, mode: String, p1_won: bool, p1_rounds: int, p2_rounds: int)
signal trophy_unlocked(trophy_id: String)
signal evidence_collected(evidence_id: String)
signal input_device_changed(device_name: String)
signal settings_applied(preset: String)

func emit_move_landed(
	attacker_id: String,
	victim_id: String,
	move_id: String,
	damage: float,
	is_blocked: bool,
	is_finisher: bool
) -> void:
	move_landed.emit(attacker_id, victim_id, move_id, damage, is_blocked, is_finisher)

func emit_jankie_link_started(attacker_id: String, victim_id: String) -> void:
	jankie_link_started.emit(attacker_id, victim_id)

func emit_substitution_triggered(actor_id: String, player_slot: int) -> void:
	substitution_triggered.emit(actor_id, player_slot)

func emit_match_finished(
	winner_id: String,
	loser_id: String,
	mode: String,
	p1_won: bool,
	p1_rounds: int,
	p2_rounds: int
) -> void:
	match_finished.emit(winner_id, loser_id, mode, p1_won, p1_rounds, p2_rounds)

func emit_trophy_unlocked(trophy_id: String) -> void:
	trophy_unlocked.emit(trophy_id)

func emit_evidence_collected(evidence_id: String) -> void:
	evidence_collected.emit(evidence_id)

func emit_input_device_changed(device_name: String) -> void:
	input_device_changed.emit(device_name)

func emit_settings_applied(preset: String) -> void:
	settings_applied.emit(preset)
