class_name FighterSimulation
extends RefCounted

## Simulazione deterministica pura (zero riferimenti a Node) per FighterActor v1.5.
## Gestisce macchina a 10 stati ufficiali (+ KO/Victory), risorse 1000 HP / SP / JP,
## Final Bar (FP) disabilitata in Beta, Input Buffer, Hold Heavy, Damage/Gravity Scaling,
## Clash/Trade e serializzazione snapshot per futura compatibilità online/rollback.

enum State {
	IDLE_MOVE,
	DASH,
	ATTACKING,
	BLOCKING,
	GUARD_BROKEN,
	HITSTUN,
	AIRBORNE_JUGGLED,
	GRABBED,
	GROUNDED_WAKEUP,
	SUBSTITUTION,
	KO,
	VICTORY,
}

enum HitState {
	NORMAL,
	COUNTER,
	PUNISH,
}

const FRAME_RATE := 60.0
const MAX_HP := 1000.0
const MAX_SP := 100.0
const MAX_JP := 100.0
const MAX_FP := 100.0
const INPUT_BUFFER_WINDOW := 0.16
const HEAVY_HOLD_THRESHOLD := 0.34
const SP_PASSIVE_PER_SEC := 2.0
const WAKEUP_GROUND_TIME := 0.55
const WAKEUP_RISE_TIME := 0.40
const GUARD_BREAK_STUN := 1.10

var state: State = State.IDLE_MOVE
var hp: float = MAX_HP
var max_hp: float = MAX_HP
var sp: float = 0.0
var max_sp: float = MAX_SP
var jp: float = 0.0
var max_jp: float = MAX_JP
var fp: float = 0.0
var max_fp: float = MAX_FP
var final_bar_enabled: bool = false
var guard_meter: float = 100.0

var state_timer: float = 0.0
var move_elapsed: float = 0.0
var move_duration: float = 0.35
var move_frame: int = 0
var in_active_window: bool = false
var active_move: MoveData = null
var hit_ticks_done: int = 0
var hit_ticks_total: int = 1

var sub_cd: float = 0.0
var dash_cd: float = 0.0
var invuln_timer: float = 0.0
var is_wakeup_phase: bool = false
var grounded_timer: float = 0.0

var juggle_hits: int = 0
var combo_hits_taken: int = 0
var combo_hits_dealt: int = 0
var combo_reset_timer: float = 0.0
var combo_seq: Array[String] = []
var combo_window_timer: float = 0.0

var buffered_action: String = ""
var buffer_timer: float = 0.0
var buffer_dir: String = "neutral"

var heavy_held: bool = false
var heavy_hold_time: float = 0.0
var heavy_charge_triggered: bool = false

var effective_modifier: StatModifier = StatModifier.new()


static func state_to_string(s: State) -> String:
	match s:
		State.IDLE_MOVE:
			return "Idle/Move"
		State.DASH:
			return "Dash"
		State.ATTACKING:
			return "Attacking"
		State.BLOCKING:
			return "Blocking"
		State.GUARD_BROKEN:
			return "GuardBroken"
		State.HITSTUN:
			return "Hitstun"
		State.AIRBORNE_JUGGLED:
			return "Airborne/Juggled"
		State.GRABBED:
			return "Grabbed"
		State.GROUNDED_WAKEUP:
			return "Grounded/Wakeup"
		State.SUBSTITUTION:
			return "Substitution"
		State.KO:
			return "KO"
		State.VICTORY:
			return "Victory"
		_:
			return "Idle/Move"


func configure(fd: FighterData, extra_mods: Array[StatModifier] = []) -> void:
	if fd != null:
		max_hp = fd.max_hp
		max_sp = fd.max_sp
		max_jp = fd.max_jp
		max_fp = fd.max_fp
		final_bar_enabled = fd.final_bar_enabled
		effective_modifier = fd.get_effective_modifier(extra_mods)
	else:
		max_hp = MAX_HP
		max_sp = MAX_SP
		max_jp = MAX_JP
		max_fp = MAX_FP
		final_bar_enabled = false
		effective_modifier = StatModifier.compose(extra_mods)


func reset_round() -> void:
	state = State.IDLE_MOVE
	hp = max_hp
	sp = 0.0
	jp = 0.0
	fp = 0.0
	guard_meter = 100.0
	state_timer = 0.0
	move_elapsed = 0.0
	move_duration = 0.35
	move_frame = 0
	in_active_window = false
	active_move = null
	hit_ticks_done = 0
	hit_ticks_total = 1
	sub_cd = 0.0
	dash_cd = 0.0
	invuln_timer = 0.0
	is_wakeup_phase = false
	grounded_timer = 0.0
	juggle_hits = 0
	combo_hits_taken = 0
	combo_hits_dealt = 0
	combo_reset_timer = 0.0
	combo_seq.clear()
	combo_window_timer = 0.0
	buffered_action = ""
	buffer_timer = 0.0
	buffer_dir = "neutral"
	heavy_held = false
	heavy_hold_time = 0.0
	heavy_charge_triggered = false


func add_sp(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var gain := amount * effective_modifier.sp_gain_mult
	var prev := sp
	sp = clampf(sp + gain, 0.0, max_sp)
	return sp - prev


func spend_sp(cost: float) -> bool:
	if sp < cost:
		return false
	sp = maxf(0.0, sp - cost)
	return true


func add_jp(amount: float) -> float:
	if amount <= 0.0:
		return 0.0
	var gain := amount * effective_modifier.jp_gain_mult
	var prev := jp
	jp = clampf(jp + gain, 0.0, max_jp)
	return jp - prev


func spend_jp(cost: float) -> bool:
	if jp < cost:
		return false
	jp = maxf(0.0, jp - cost)
	return true


func add_fp(amount: float) -> float:
	if not final_bar_enabled or amount <= 0.0:
		return 0.0
	var prev := fp
	fp = clampf(fp + amount, 0.0, max_fp)
	return fp - prev


func can_use_final_bar() -> bool:
	return final_bar_enabled and fp >= max_fp


func get_sub_cooldown(base_cd: float) -> float:
	return maxf(0.5, base_cd * effective_modifier.sub_cooldown_mult)


func get_dash_cooldown(base_cd: float) -> float:
	return maxf(0.15, base_cd * effective_modifier.dash_cooldown_mult)


func queue_input(action: String, rel_dir: String = "neutral") -> void:
	buffered_action = action
	buffer_dir = rel_dir
	buffer_timer = INPUT_BUFFER_WINDOW


func tick_buffer(delta: float) -> void:
	if buffer_timer > 0.0:
		buffer_timer = maxf(0.0, buffer_timer - delta)
		if buffer_timer <= 0.0:
			buffered_action = ""
			buffer_dir = "neutral"


func consume_buffered_input() -> Dictionary:
	if buffered_action.is_empty() or buffer_timer <= 0.0:
		return {}
	var res := {"action": buffered_action, "dir": buffer_dir}
	buffered_action = ""
	buffer_dir = "neutral"
	buffer_timer = 0.0
	return res


func get_damage_scaling(hits_in_combo: int) -> float:
	return maxf(0.30, 1.0 - float(maxi(0, hits_in_combo)) * 0.10)


func get_gravity_scaling(juggle_count: int) -> float:
	return minf(2.60, 1.0 + float(maxi(0, juggle_count)) * 0.22)


func get_launch_scaling(juggle_count: int) -> float:
	return maxf(0.35, 1.0 - float(maxi(0, juggle_count)) * 0.16)


static func classify_hit_state(
	victim_state: State, victim_move: MoveData = null, victim_move_frame: int = 0, is_blocked: bool = false
) -> HitState:
	if is_blocked:
		return HitState.NORMAL
	if victim_state == State.GUARD_BROKEN:
		return HitState.PUNISH
	if victim_state == State.ATTACKING:
		if victim_move != null:
			var active_end_frame: int = victim_move.startup_frames + victim_move.active_frames
			if victim_move_frame < active_end_frame:
				return HitState.COUNTER
			return HitState.PUNISH
		return HitState.COUNTER
	return HitState.NORMAL


static func hit_state_to_string(hs: HitState) -> String:
	match hs:
		HitState.COUNTER:
			return "counter"
		HitState.PUNISH:
			return "punish"
		_:
			return "normal"


static func resolve_clash_or_trade(a: FighterSimulation, b: FighterSimulation) -> String:
	if a == null or b == null:
		return ""
	if a.state != State.ATTACKING or b.state != State.ATTACKING:
		return ""
	if not a.in_active_window or not b.in_active_window:
		return ""
	if a.active_move == null or b.active_move == null:
		return ""
	var ka := a.active_move.kind
	var kb := b.active_move.kind
	var melee_a := ka == "melee" or ka == "dash"
	var melee_b := kb == "melee" or kb == "dash"
	if melee_a and melee_b and absf(a.active_move.damage - b.active_move.damage) <= 35.0:
		return "clash"
	return "trade"


func to_snapshot() -> Dictionary:
	return {
		"state": int(state),
		"hp": hp,
		"max_hp": max_hp,
		"sp": sp,
		"jp": jp,
		"fp": fp,
		"final_bar_enabled": final_bar_enabled,
		"guard_meter": guard_meter,
		"state_timer": state_timer,
		"move_elapsed": move_elapsed,
		"move_duration": move_duration,
		"move_frame": move_frame,
		"in_active_window": in_active_window,
		"active_move_id": active_move.move_id if active_move != null else "",
		"sub_cd": sub_cd,
		"dash_cd": dash_cd,
		"invuln_timer": invuln_timer,
		"is_wakeup_phase": is_wakeup_phase,
		"grounded_timer": grounded_timer,
		"juggle_hits": juggle_hits,
		"combo_hits_taken": combo_hits_taken,
		"combo_hits_dealt": combo_hits_dealt,
		"combo_seq": combo_seq.duplicate(),
	}


func apply_snapshot(snap: Dictionary, fd: FighterData = null) -> void:
	state = int(snap.get("state", int(State.IDLE_MOVE))) as State
	hp = float(snap.get("hp", max_hp))
	max_hp = float(snap.get("max_hp", MAX_HP))
	sp = float(snap.get("sp", 0.0))
	jp = float(snap.get("jp", 0.0))
	fp = float(snap.get("fp", 0.0))
	final_bar_enabled = bool(snap.get("final_bar_enabled", false))
	guard_meter = float(snap.get("guard_meter", 100.0))
	state_timer = float(snap.get("state_timer", 0.0))
	move_elapsed = float(snap.get("move_elapsed", 0.0))
	move_duration = float(snap.get("move_duration", 0.35))
	move_frame = int(snap.get("move_frame", 0))
	in_active_window = bool(snap.get("in_active_window", false))
	var mid := str(snap.get("active_move_id", ""))
	if fd != null and not mid.is_empty():
		active_move = fd.get_move_by_id(mid)
	elif mid.is_empty():
		active_move = null
	sub_cd = float(snap.get("sub_cd", 0.0))
	dash_cd = float(snap.get("dash_cd", 0.0))
	invuln_timer = float(snap.get("invuln_timer", 0.0))
	is_wakeup_phase = bool(snap.get("is_wakeup_phase", false))
	grounded_timer = float(snap.get("grounded_timer", 0.0))
	juggle_hits = int(snap.get("juggle_hits", 0))
	combo_hits_taken = int(snap.get("combo_hits_taken", 0))
	combo_hits_dealt = int(snap.get("combo_hits_dealt", 0))
	var seq: Variant = snap.get("combo_seq", [])
	combo_seq.clear()
	if seq is Array:
		for item in seq:
			combo_seq.append(str(item))
