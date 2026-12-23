class_name FighterActor
extends CharacterBody3D

## Combattente 3D articolato con moveset unico per personaggio (CombatDatabase):
##  - Combo leggera a 3 colpi ([F] / Click sx) con buffering
##  - Attacco pesante ([K]) con lancio o guardia spezzata
##  - Mossa speciale unica ([U] / Click dx): dash, AoE o proiettile 3D
##  - Effetti di stato: BLEED, BURN, SHOCK, CURSE, ARMOR_BREAK, POISON, STUN
##  - Hit flash PBR, aura di stato e animazioni multi-articolazione (gomiti/ginocchia/busto)

signal hp_changed(hp: float, max_hp: float)
signal form_changed(form_label: String)
signal special_cd_changed(ratio: float)
signal statuses_changed(active_statuses: Array)
signal move_triggered(attacker: FighterActor, move_data: Dictionary)
signal projectile_requested(attacker: FighterActor, move_data: Dictionary, origin: Vector3, forward: Vector3)
signal attack_landed(attacker: FighterActor, victim: FighterActor, dmg: float, move_data: Dictionary, is_blocked: bool, is_finisher: bool, applied_status: String)
signal status_tick_damaged(victim: FighterActor, dmg: float, status_id: String)
signal knocked_out(victim: FighterActor)

const GRAVITY := 25.0
const MAX_HP := 100.0

var fighter_id: String = "nastysean"
var active_form_id: String = ""
var is_ai: bool = false
var opponent: FighterActor = null
var bounds_radius: float = 8.6
var match_active: bool = false

var hp: float = MAX_HP
var atk_stat: float = 4.0
var def_stat: float = 4.0
var speed: float = 6.4
var combo_hits: int = 0
var combo_reset_timer: float = 0.0
var resource_meter: ResourceMeterHook = ResourceMeterHook.new()

var moveset: Dictionary = {}
var idle_style: String = "boxer"
var active_statuses: Dictionary = {} # status_id -> {"timer": float, "tick": float}
var special_cd: float = 0.0
var special_max_cd: float = 2.5

var _rig_mount: Node3D
var _rig: Node3D
var _forms_list: Array[Dictionary] = []
var _form_index: int = 0

var _state: String = "idle"
var _anim_override: String = ""
var _state_timer: float = 0.0
var _active_move: Dictionary = {}
var _attack_hit_done: bool = false
var _light_step: int = 0
var _light_chain_window: float = 0.0
var _queued_light: bool = false
var _is_blocking: bool = false
var _hit_flash: float = 0.0
var _anim_time: float = 0.0
var _ai_decision_timer: float = 0.35
var _ai_action: String = "approach"
var _damage_mult: float = 1.0

func setup(f_id: String, initial_form_id: String, ai_controlled: bool, arena_bounds: float) -> void:
	fighter_id = f_id
	is_ai = ai_controlled
	bounds_radius = arena_bounds

	var prof := GameDatabase.get_fighter_profile(fighter_id)
	var stats: Dictionary = prof.get("stats", {"atk": 4, "def": 4, "st": 4})
	atk_stat = float(stats.get("atk", 4))
	def_stat = float(stats.get("def", 4))
	speed = 5.4 + float(stats.get("st", 4)) * 0.44

	_forms_list.clear()
	_forms_list.append({"id": "", "name": "BASE"})
	var alt: Array = prof.get("alternate_forms", [])
	for f in alt:
		_forms_list.append({"id": str(f.get("id", "")), "name": str(f.get("tag", f.get("name", "ALT")))})

	_form_index = 0
	for i in range(_forms_list.size()):
		if str(_forms_list[i]["id"]) == initial_form_id:
			_form_index = i
			break
	active_form_id = str(_forms_list[_form_index]["id"])
	_damage_mult = 1.0 if active_form_id.is_empty() else 1.20
	_refresh_moveset()
	_rebuild_rig()
	form_changed.emit(get_form_label())

func _refresh_moveset() -> void:
	moveset = CombatDatabase.get_moveset(fighter_id, active_form_id)
	idle_style = str(moveset.get("idle_style", "boxer"))
	var sp: Dictionary = moveset.get("special", {})
	special_max_cd = float(sp.get("cooldown", 2.5))

func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.78
	col.shape = cap
	col.position = Vector3(0, 0.89, 0)
	add_child(col)

	_rig_mount = Node3D.new()
	_rig_mount.name = "RigMount"
	add_child(_rig_mount)

func _rebuild_rig() -> void:
	if _rig_mount == null:
		return
	for c in _rig_mount.get_children():
		c.queue_free()
	_rig = CharacterModelBuilder.build_character(fighter_id, active_form_id)
	_rig_mount.add_child(_rig)

func get_form_label() -> String:
	if _form_index >= 0 and _form_index < _forms_list.size():
		return str(_forms_list[_form_index]["name"])
	return "BASE"

func get_active_status_list() -> Array[String]:
	var out: Array[String] = []
	for k in active_statuses.keys():
		out.append(str(k))
	return out

func reset_for_round(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	hp = MAX_HP
	combo_hits = 0
	combo_reset_timer = 0.0
	special_cd = 0.0
	_light_step = 0
	_light_chain_window = 0.0
	_queued_light = false
	_state = "idle"
	_anim_override = ""
	_state_timer = 0.0
	_is_blocking = false
	_attack_hit_done = false
	_hit_flash = 0.0
	active_statuses.clear()
	_update_status_visuals()
	if _rig_mount != null and opponent != null and is_instance_valid(opponent):
		var to_opp := opponent.global_position - global_position
		to_opp.y = 0.0
		if to_opp.length_squared() > 0.01:
			_rig_mount.rotation.y = atan2(-to_opp.x, -to_opp.z)
	hp_changed.emit(hp, MAX_HP)
	special_cd_changed.emit(1.0)
	statuses_changed.emit(get_active_status_list())

func cycle_form() -> void:
	if _forms_list.size() <= 1 or _state == "ko":
		return
	_form_index = (_form_index + 1) % _forms_list.size()
	active_form_id = str(_forms_list[_form_index]["id"])
	_damage_mult = 1.0 if active_form_id.is_empty() else 1.20
	_refresh_moveset()
	_rebuild_rig()
	AudioManager.play_sfx("occult")
	form_changed.emit(get_form_label())

func set_victory() -> void:
	_state = "victory"
	_anim_override = "victory"
	_state_timer = 99.0

func apply_status(status_id: String) -> void:
	if status_id.is_empty() or not CombatDatabase.STATUS_META.has(status_id) or _state == "ko":
		return
	var meta: Dictionary = CombatDatabase.STATUS_META[status_id]
	active_statuses[status_id] = {
		"timer": float(meta.get("dur", 3.0)),
		"tick": float(meta.get("tick_int", 0.75)),
	}
	if bool(meta.get("locked", false)):
		_state = "stun"
		_anim_override = "stun"
		_state_timer = maxf(_state_timer, float(meta.get("dur", 1.1)))
		_is_blocking = false
	elif bool(meta.get("no_block", false)):
		_is_blocking = false
	_update_status_visuals()
	statuses_changed.emit(get_active_status_list())

func _update_status_visuals() -> void:
	if _rig == null:
		return
	if active_statuses.is_empty():
		CharacterModelBuilder.set_status_visual(_rig, Color.BLACK, 0.0)
		return
	var first_key := str(active_statuses.keys()[0])
	var meta: Dictionary = CombatDatabase.STATUS_META.get(first_key, {})
	CharacterModelBuilder.set_status_visual(_rig, meta.get("color", Color.WHITE), 0.75)

func _tick_statuses(delta: float) -> void:
	if active_statuses.is_empty() or _state == "ko":
		return
	var changed := false
	for sid in active_statuses.keys():
		var st: Dictionary = active_statuses[sid]
		st["timer"] = float(st["timer"]) - delta
		var meta: Dictionary = CombatDatabase.STATUS_META[sid]
		if meta.has("tick_dmg"):
			st["tick"] = float(st["tick"]) - delta
			if float(st["tick"]) <= 0.0:
				st["tick"] = float(meta.get("tick_int", 0.75))
				var td := float(meta["tick_dmg"])
				hp = maxf(0.0, hp - td)
				hp_changed.emit(hp, MAX_HP)
				status_tick_damaged.emit(self, td, str(sid))
				if hp <= 0.0:
					_state = "ko"
					_anim_override = "ko"
					_state_timer = 99.0
					AudioManager.play_sfx("fatality")
					knocked_out.emit(self)
					return
		if float(st["timer"]) <= 0.0:
			active_statuses.erase(sid)
			changed = true
	if changed:
		_update_status_visuals()
		statuses_changed.emit(get_active_status_list())

func _physics_process(delta: float) -> void:
	_anim_time += delta
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 6.5)
		CharacterModelBuilder.set_hit_flash(_rig, _hit_flash)

	if special_cd > 0.0:
		special_cd = maxf(0.0, special_cd - delta)
		special_cd_changed.emit(1.0 - (special_cd / maxf(0.01, special_max_cd)))

	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_hits = 0

	if _light_chain_window > 0.0:
		_light_chain_window -= delta
		if _light_chain_window <= 0.0:
			_light_step = 0

	if match_active:
		_tick_statuses(delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	if _state == "ko" or _state == "victory":
		velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)
		move_and_slide()
		CharacterModelBuilder.animate_rig(_rig, _state, _anim_time, idle_style)
		return

	if _state_timer > 0.0:
		_state_timer -= delta
		if _state == "attack" and not _attack_hit_done:
			var trigger_t := float(_active_move.get("dur", 0.28)) - float(_active_move.get("hit_t", 0.12))
			if _state_timer <= trigger_t:
				_attack_hit_done = true
				_resolve_active_move()
		if _state == "attack" and _queued_light and _state_timer <= 0.06:
			_queued_light = false
			_start_light_attack()
			return
		if _state_timer <= 0.0:
			_state = "idle"
			_anim_override = ""

	if match_active and opponent and is_instance_valid(opponent):
		var to_opp := opponent.global_position - global_position
		to_opp.y = 0.0
		if to_opp.length_squared() > 0.01 and _state != "stun":
			var target_yaw := atan2(-to_opp.x, -to_opp.z)
			_rig_mount.rotation.y = lerp_angle(_rig_mount.rotation.y, target_yaw, minf(1.0, 15.0 * delta))

		if _state == "idle" or _state == "run" or _state == "block":
			if is_ai:
				_process_ai(delta, to_opp)
			else:
				_process_player_input(delta)
		else:
			velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
			velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)
	else:
		velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)

	move_and_slide()

	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > bounds_radius:
		flat = flat.normalized() * bounds_radius
		global_position.x = flat.x
		global_position.z = flat.y

	var anim := _anim_override if not _anim_override.is_empty() else _state
	if anim == "idle" and not is_on_floor():
		anim = "jump"
	elif anim == "idle" and Vector2(velocity.x, velocity.z).length() > 0.45:
		anim = "run"
	CharacterModelBuilder.animate_rig(_rig, anim, _anim_time, idle_style)

func _effective_speed() -> float:
	return speed * (0.62 if active_statuses.has("SHOCK") else 1.0)

func _process_player_input(delta: float) -> void:
	var no_block := active_statuses.has("ARMOR_BREAK")
	_is_blocking = Input.is_action_pressed("block") and not no_block
	if _is_blocking:
		_state = "block"
		_anim_override = "block"
		velocity.x = lerpf(velocity.x, 0.0, 14.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 14.0 * delta)
		return
	elif _anim_override == "block":
		_anim_override = ""

	if Input.is_action_just_pressed("transform_form"):
		cycle_form()
	if Input.is_action_just_pressed("special_move") and special_cd <= 0.0:
		_start_special_attack()
		return
	if Input.is_action_just_pressed("attack_heavy"):
		_start_heavy_attack()
		return
	if Input.is_action_just_pressed("ability"):
		_start_light_attack()
		return
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = 10.4
		AudioManager.play_sfx("jump")

	var move_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wish := Vector3(move_vec.x, 0.0, move_vec.y).normalized()
	var spd := _effective_speed()
	velocity.x = lerpf(velocity.x, wish.x * spd, 14.0 * delta)
	velocity.z = lerpf(velocity.z, wish.z * spd, 14.0 * delta)
	_state = "run" if wish.length() > 0.1 else "idle"

func _unhandled_input(event: InputEvent) -> void:
	if is_ai or not match_active:
		return
	# Input buffering per la combo 1-2-3 e click destro = Speciale!
	if _state == "attack" and event.is_action_pressed("ability"):
		_queued_light = true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and special_cd <= 0.0 and (_state == "idle" or _state == "run"):
			_start_special_attack()

func _process_ai(delta: float, to_opp: Vector3) -> void:
	var dist := to_opp.length()
	_ai_decision_timer -= delta
	if _ai_decision_timer <= 0.0:
		_ai_decision_timer = randf_range(0.24, 0.56)
		var roll := randf()
		if dist > 4.6 and special_cd <= 0.0 and roll < 0.45:
			_ai_action = "special"
		elif dist > 2.55:
			_ai_action = "approach"
		elif roll < 0.42:
			_ai_action = "light"
		elif roll < 0.65:
			_ai_action = "heavy"
		elif roll < 0.80 and special_cd <= 0.0:
			_ai_action = "special"
		elif roll < 0.90 and not active_statuses.has("ARMOR_BREAK"):
			_ai_action = "block"
		else:
			_ai_action = "strafe"
		if _forms_list.size() > 1 and hp < 58.0 and _form_index == 0 and randf() < 0.35:
			cycle_form()

	_is_blocking = _ai_action == "block" and not active_statuses.has("ARMOR_BREAK")
	if _ai_action == "light":
		_start_light_attack()
		_ai_action = "light" if (_light_step > 0 and randf() < 0.55) else "strafe"
		return
	if _ai_action == "heavy":
		_start_heavy_attack()
		_ai_action = "strafe"
		return
	if _ai_action == "special" and special_cd <= 0.0:
		_start_special_attack()
		_ai_action = "strafe"
		return

	var dir := Vector3.ZERO
	if _ai_action == "approach" and dist > 0.1:
		dir = to_opp.normalized()
	elif _ai_action == "strafe" and dist > 0.1:
		dir = Vector3(-to_opp.z, 0.0, to_opp.x).normalized() * (1.0 if sin(_anim_time * 1.4) >= 0.0 else -1.0)
	var spd := _effective_speed() * 0.84
	velocity.x = lerpf(velocity.x, dir.x * spd, 10.0 * delta)
	velocity.z = lerpf(velocity.z, dir.z * spd, 10.0 * delta)
	_state = "block" if _is_blocking else ("run" if dir.length() > 0.1 else "idle")
	_anim_override = "block" if _is_blocking else ""

func _start_light_attack() -> void:
	var chain: Array = moveset.get("light_combo", [])
	if chain.is_empty():
		return
	var idx := _light_step % chain.size()
	var mv: Dictionary = chain[idx]
	_light_step = (idx + 1) % chain.size()
	_light_chain_window = 0.68
	_begin_move(mv, false)

func _start_heavy_attack() -> void:
	_light_step = 0
	var mv: Dictionary = moveset.get("heavy", {})
	if mv.is_empty():
		return
	_begin_move(mv, true)

func _start_special_attack() -> void:
	_light_step = 0
	var mv: Dictionary = moveset.get("special", {})
	if mv.is_empty():
		return
	special_cd = special_max_cd
	special_cd_changed.emit(0.0)
	_begin_move(mv, true)

func _begin_move(mv: Dictionary, heavy_sfx: bool) -> void:
	if not resource_meter.consume(0.0, str(mv.get("name", "move"))):
		return
	_active_move = mv
	_attack_hit_done = false
	_is_blocking = false
	_state = "attack"
	_anim_override = str(mv.get("anim", "jab_r"))
	_state_timer = float(mv.get("dur", 0.30))

	var dash := float(mv.get("dash", 0.0))
	if opponent and is_instance_valid(opponent) and absf(dash) > 0.01:
		var fwd := opponent.global_position - global_position
		fwd.y = 0.0
		if fwd.length() > 0.15:
			fwd = fwd.normalized()
			velocity.x = fwd.x * dash
			velocity.z = fwd.z * dash
	AudioManager.play_sfx("slam" if heavy_sfx else "switch")
	move_triggered.emit(self, mv)

func _resolve_active_move() -> void:
	if opponent == null or not is_instance_valid(opponent) or opponent._state == "ko":
		return
	var kind := str(_active_move.get("kind", "melee"))
	if kind == "projectile":
		var fwd := (opponent.global_position - global_position)
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
		projectile_requested.emit(self, _active_move, global_position + Vector3(0, 1.18, 0) + fwd * 0.75, fwd)
		AudioManager.play_sfx("plasma" if fighter_id == "aledez" else "occult")
		return
	_check_hit_move(_active_move)

func _check_hit_move(mv: Dictionary) -> void:
	if opponent == null or not is_instance_valid(opponent) or opponent._state == "ko":
		return
	var reach := float(mv.get("reach", 2.5))
	var dist := global_position.distance_to(opponent.global_position)
	if dist > reach:
		return
	apply_move_to_victim(mv, opponent)

func apply_move_to_victim(mv: Dictionary, victim: FighterActor) -> void:
	var base_dmg := float(mv.get("dmg", 7.0))
	var atk_weak := 0.78 if active_statuses.has("POISON") else 1.0
	var raw_dmg := base_dmg * (0.86 + atk_stat * 0.10) * _damage_mult * atk_weak
	var curse_mult := 1.30 if victim.active_statuses.has("CURSE") else 1.0
	var breaks_guard := bool(mv.get("breaks_guard", false))
	var is_blocked := victim._is_blocking and not breaks_guard
	var final_dmg := (raw_dmg * curse_mult) / (0.88 + victim.def_stat * 0.08)
	if is_blocked:
		final_dmg *= 0.22
	else:
		combo_hits += 1
		combo_reset_timer = 2.0
		if not is_ai:
			GameState.register_combo(combo_hits)

	var applied_status := ""
	if not is_blocked:
		var eff := str(mv.get("effect", ""))
		var chance := float(mv.get("effect_chance", 0.0))
		if not eff.is_empty() and randf() <= chance:
			victim.apply_status(eff)
			applied_status = eff
	elif breaks_guard:
		victim.apply_status("ARMOR_BREAK")
		applied_status = "ARMOR_BREAK"

	var will_ko := victim.hp - final_dmg <= 0.0
	var is_finisher := will_ko and (base_dmg >= 14.0 or combo_hits >= 3)
	victim.receive_damage(final_dmg, global_position, float(mv.get("knock", 5.5)), float(mv.get("launch", 0.0)), is_blocked)
	attack_landed.emit(self, victim, final_dmg, mv, is_blocked, is_finisher, applied_status)

func receive_damage(amount: float, from_pos: Vector3, knock: float, launch: float, blocked: bool) -> void:
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp, MAX_HP)
	_hit_flash = 0.25 if blocked else 1.0
	CharacterModelBuilder.set_hit_flash(_rig, _hit_flash)

	var push := (global_position - from_pos)
	push.y = 0.0
	if push.length() > 0.05:
		push = push.normalized()
		var p_str := knock * (0.35 if blocked else 1.0)
		velocity.x = push.x * p_str
		velocity.z = push.z * p_str
	if not blocked and launch > 0.0 and is_on_floor():
		velocity.y = launch

	if hp <= 0.0:
		_state = "ko"
		_anim_override = "ko"
		_state_timer = 99.0
		AudioManager.play_sfx("fatality")
		knocked_out.emit(self)
	elif not blocked:
		if _state != "stun":
			_state = "hit"
			_anim_override = "hit"
			_state_timer = 0.30 if knock >= 9.0 else 0.19
		AudioManager.play_sfx("hit")
	else:
		AudioManager.play_sfx("ui_beep")
