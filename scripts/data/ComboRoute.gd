class_name ComboRoute
extends Resource

## Risorsa data-driven per una rotta combo (sequenza di input, mosse per step,
## stato di sblocco e rotte di diramazione).

@export var route_id: String = ""
@export var route_name: String = ""
@export var input_sequence: Array[String] = []
@export var steps: Array[MoveData] = []
@export var default_unlocked: bool = true
@export var unlock_id: String = ""
@export var branch_targets: Array[String] = []


func is_unlocked() -> bool:
	return default_unlocked


func matches_exact(seq: Array[String]) -> bool:
	if input_sequence.is_empty() or seq.size() != input_sequence.size():
		return false
	for i in range(seq.size()):
		if seq[i] != input_sequence[i]:
			return false
	return true


func matches_prefix(seq: Array[String]) -> bool:
	if input_sequence.is_empty() or seq.is_empty() or seq.size() > input_sequence.size():
		return false
	for i in range(seq.size()):
		if seq[i] != input_sequence[i]:
			return false
	return true


func matches_strict_prefix(seq: Array[String]) -> bool:
	if input_sequence.is_empty() or seq.is_empty() or seq.size() >= input_sequence.size():
		return false
	for i in range(seq.size()):
		if seq[i] != input_sequence[i]:
			return false
	return true


func get_step_move(seq_len: int) -> MoveData:
	if steps.is_empty() or seq_len <= 0:
		return null
	if steps.size() == 1 and seq_len == input_sequence.size():
		return steps[0]
	var idx := seq_len - 1
	if idx >= 0 and idx < steps.size():
		return steps[idx]
	return null
