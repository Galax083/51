class_name TrainingReversalController
extends RefCounted

## Controller multi-slot (8 slot) per Reversal Bank pesato e ritardabile
## nella Stanza dell'Allenamento 04.
## Usa TrainingDummyRecorder come buffer packed-array zero-allocation e mantiene
## pesi (0..5), ritardi in frame (0..10) e bitmask indipendenti per Wakeup,
## Guard Recovery e Hit Recovery con zero allocazioni heap per-frame.

const SLOT_COUNT: int = TrainingDummyRecorder.SLOT_COUNT
const MIN_WEIGHT: int = 0
const MAX_WEIGHT: int = 5
const DEFAULT_WEIGHT: int = 1
const MIN_DELAY_FRAMES: int = 0
const MAX_DELAY_FRAMES: int = 10

const TRIGGER_NONE: int = 0
const TRIGGER_WAKEUP: int = 1
const TRIGGER_GUARD_RECOVERY: int = 2
const TRIGGER_HIT_RECOVERY: int = 3
const TRIGGER_COUNT: int = 4

var recorder: TrainingDummyRecorder = null

var _slot_weights: PackedInt32Array = PackedInt32Array()
var _slot_delays: PackedInt32Array = PackedInt32Array()
var _trigger_masks: PackedInt32Array = PackedInt32Array()
var _pending_slot: int = -1
var _pending_delay_frames: int = 0
var _pending_trigger: int = TRIGGER_NONE
var _last_triggered_slot: int = -1
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(shared_recorder: TrainingDummyRecorder = null) -> void:
	recorder = shared_recorder if shared_recorder != null else TrainingDummyRecorder.new()
	_rng.randomize()
	_slot_weights.resize(SLOT_COUNT)
	_slot_delays.resize(SLOT_COUNT)
	_trigger_masks.resize(TRIGGER_COUNT)
	reset_matrix()


func reset_matrix() -> void:
	for i: int in range(SLOT_COUNT):
		_slot_weights[i] = DEFAULT_WEIGHT
		_slot_delays[i] = 0
	for t: int in range(TRIGGER_COUNT):
		_trigger_masks[t] = 0
	cancel_pending()
	_last_triggered_slot = -1


func set_rng_seed(seed_value: int) -> void:
	_rng.seed = seed_value


func set_slot_weight(slot_idx: int, weight: int) -> int:
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	var clamped: int = clampi(weight, MIN_WEIGHT, MAX_WEIGHT)
	_slot_weights[idx] = clamped
	return clamped


func get_slot_weight(slot_idx: int) -> int:
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	return _slot_weights[idx]


func set_slot_delay_frames(slot_idx: int, delay_frames: int) -> int:
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	var clamped: int = clampi(delay_frames, MIN_DELAY_FRAMES, MAX_DELAY_FRAMES)
	_slot_delays[idx] = clamped
	return clamped


func get_slot_delay_frames(slot_idx: int) -> int:
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	return _slot_delays[idx]


func set_trigger_slot_enabled(trigger_code: int, slot_idx: int, enabled: bool) -> void:
	if trigger_code <= TRIGGER_NONE or trigger_code >= TRIGGER_COUNT:
		return
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	var bit: int = 1 << idx
	if enabled:
		_trigger_masks[trigger_code] = _trigger_masks[trigger_code] | bit
	else:
		_trigger_masks[trigger_code] = _trigger_masks[trigger_code] & (~bit)


func is_trigger_slot_enabled(trigger_code: int, slot_idx: int) -> bool:
	if trigger_code <= TRIGGER_NONE or trigger_code >= TRIGGER_COUNT:
		return false
	var idx: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	return (_trigger_masks[trigger_code] & (1 << idx)) != 0


func set_trigger_mask(trigger_code: int, mask: int) -> void:
	if trigger_code <= TRIGGER_NONE or trigger_code >= TRIGGER_COUNT:
		return
	var valid_bits: int = (1 << SLOT_COUNT) - 1
	_trigger_masks[trigger_code] = mask & valid_bits


func get_trigger_mask(trigger_code: int) -> int:
	if trigger_code <= TRIGGER_NONE or trigger_code >= TRIGGER_COUNT:
		return 0
	return _trigger_masks[trigger_code]


func has_trigger_slots(trigger_code: int) -> bool:
	if trigger_code <= TRIGGER_NONE or trigger_code >= TRIGGER_COUNT:
		return false
	return _trigger_masks[trigger_code] != 0


func has_any_trigger_mask() -> bool:
	return (
		_trigger_masks[TRIGGER_WAKEUP] != 0
		or _trigger_masks[TRIGGER_GUARD_RECOVERY] != 0
		or _trigger_masks[TRIGGER_HIT_RECOVERY] != 0
	)


func pick_weighted_slot(trigger_code: int) -> int:
	if recorder == null or trigger_code <= TRIGGER_NONE or trigger_code >= TRIGGER_COUNT:
		return -1
	var mask: int = _trigger_masks[trigger_code]
	if mask == 0:
		return -1
	var total_weight: int = 0
	for i: int in range(SLOT_COUNT):
		if (mask & (1 << i)) == 0:
			continue
		if not recorder.is_slot_enabled(i) or not recorder.has_slot_recording(i):
			continue
		var w: int = _slot_weights[i]
		if w > 0:
			total_weight += w
	if total_weight <= 0:
		return -1
	var roll: int = _rng.randi() % total_weight
	var acc: int = 0
	for i: int in range(SLOT_COUNT):
		if (mask & (1 << i)) == 0:
			continue
		if not recorder.is_slot_enabled(i) or not recorder.has_slot_recording(i):
			continue
		var w: int = _slot_weights[i]
		if w <= 0:
			continue
		acc += w
		if roll < acc:
			return i
	return -1


func on_state_exit(trigger_code: int) -> bool:
	if recorder == null or trigger_code <= TRIGGER_NONE or trigger_code >= TRIGGER_COUNT:
		return false
	var chosen: int = pick_weighted_slot(trigger_code)
	if chosen < 0:
		return false
	_last_triggered_slot = chosen
	var delay_frames: int = _slot_delays[chosen]
	if delay_frames <= 0:
		cancel_pending()
		return recorder.start_playback_slot(chosen, false)
	_pending_slot = chosen
	_pending_delay_frames = delay_frames
	_pending_trigger = trigger_code
	return true


func step_delay() -> bool:
	if _pending_slot < 0 or recorder == null:
		return false
	_pending_delay_frames -= 1
	if _pending_delay_frames > 0:
		return false
	var slot_to_play: int = _pending_slot
	_pending_slot = -1
	_pending_delay_frames = 0
	_pending_trigger = TRIGGER_NONE
	return recorder.start_playback_slot(slot_to_play, false)


func has_pending_reversal() -> bool:
	return _pending_slot >= 0


func get_pending_slot() -> int:
	return _pending_slot


func get_pending_delay_frames() -> int:
	return _pending_delay_frames


func get_last_triggered_slot() -> int:
	return _last_triggered_slot


func cancel_pending() -> void:
	_pending_slot = -1
	_pending_delay_frames = 0
	_pending_trigger = TRIGGER_NONE


func to_preset_dict() -> Dictionary:
	var weights: Array[int] = []
	var delays: Array[int] = []
	for i: int in range(SLOT_COUNT):
		weights.append(_slot_weights[i])
		delays.append(_slot_delays[i])
	var slots_payload: Array[Dictionary] = []
	if recorder != null:
		slots_payload = recorder.export_all_slots()
	return {
		"weights": weights,
		"delays": delays,
		"wakeup_mask": _trigger_masks[TRIGGER_WAKEUP],
		"guard_mask": _trigger_masks[TRIGGER_GUARD_RECOVERY],
		"hit_mask": _trigger_masks[TRIGGER_HIT_RECOVERY],
		"active_slot": recorder.get_active_slot() if recorder != null else 0,
		"random_slot_enabled": recorder.is_random_slot_enabled() if recorder != null else false,
		"slots": slots_payload,
	}


func from_preset_dict(data: Dictionary) -> void:
	reset_matrix()
	if data.is_empty():
		return
	var raw_weights: Variant = data.get("weights", [])
	if raw_weights is Array:
		var w_arr: Array = raw_weights as Array
		var limit_w: int = mini(SLOT_COUNT, w_arr.size())
		for i: int in range(limit_w):
			set_slot_weight(i, int(w_arr[i]))
	var raw_delays: Variant = data.get("delays", [])
	if raw_delays is Array:
		var d_arr: Array = raw_delays as Array
		var limit_d: int = mini(SLOT_COUNT, d_arr.size())
		for i: int in range(limit_d):
			set_slot_delay_frames(i, int(d_arr[i]))
	set_trigger_mask(TRIGGER_WAKEUP, int(data.get("wakeup_mask", 0)))
	set_trigger_mask(TRIGGER_GUARD_RECOVERY, int(data.get("guard_mask", 0)))
	set_trigger_mask(TRIGGER_HIT_RECOVERY, int(data.get("hit_mask", 0)))
	if recorder != null:
		recorder.clear()
		var raw_slots: Variant = data.get("slots", [])
		if raw_slots is Array:
			recorder.import_all_slots(raw_slots as Array)
		recorder.set_random_slot_enabled(bool(data.get("random_slot_enabled", false)))
		recorder.set_active_slot(int(data.get("active_slot", 0)))
