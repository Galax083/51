class_name FighterActor
extends CharacterBody3D

## Combattente 3D per Antico Torneo Shadow Slug (Player o IA reattiva).
## Supporta attacco leggero/pesante, parata, cambio forma Grip/Risveglio [R],
## ResourceMeterHook disaccoppiato e statistiche reali da GameDatabase.

signal hp_changed(hp: float, max_hp: float)
signal form_changed(form_label: String)
signal attack_landed(attacker: FighterActor, victim: FighterActor, dmg: float, is_heavy: bool, is_blocked: bool, is_finisher: bool)
signal knocked_out(victim: FighterActor)

const GRAVITY := 24.0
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

var _rig_mount: Node3D
var _rig: Node3D
var _forms_list: Array[Dictionary] = []
var _form_index: int = 0

var _state: String = "idle"
var _state_timer: float = 0.0
var _attack_hit_done: bool = false
var _attack_is_heavy: bool = false
var _is_blocking: bool = false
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
	speed = 5.4 + float(stats.get("st", 4)) * 0.42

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
	_damage_mult = 1.0 if active_form_id.is_empty() else 1.18

	_rebuild_rig()
	form_changed.emit(get_form_label())

func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.40
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0, 0.86, 0)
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

func reset_for_round(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	hp = MAX_HP
	combo_hits = 0
	combo_reset_timer = 0.0
	_state = "idle"
	_state_timer = 0.0
	_is_blocking = false
	_attack_hit_done = false
	if _rig_mount != null and opponent != null and is_instance_valid(opponent):
		var to_opp := opponent.global_position - global_position
		to_opp.y = 0.0
		if to_opp.length_squared() > 0.01:
			_rig_mount.rotation.y = atan2(-to_opp.x, -to_opp.z)
	hp_changed.emit(hp, MAX_HP)

func cycle_form() -> void:
	if _forms_list.size() <= 1 or _state == "ko":
		return
	_form_index = (_form_index + 1) % _forms_list.size()
	active_form_id = str(_forms_list[_form_index]["id"])
	_damage_mult = 1.0 if active_form_id.is_empty() else 1.18
	_rebuild_rig()
	AudioManager.play_sfx("occult")
	form_changed.emit(get_form_label())

func set_victory() -> void:
	_state = "victory"
	_state_timer = 99.0

func _physics_process(delta: float) -> void:
	_anim_time += delta
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_hits = 0

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	if _state == "ko" or _state == "victory":
		velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)
		move_and_slide()
		CharacterModelBuilder.animate_rig(_rig, _state, _anim_time)
		return

	if _state_timer > 0.0:
		_state_timer -= delta
		if (_state == "attack" or _state == "attack_heavy") and not _attack_hit_done:
			var trigger_t := 0.14 if not _attack_is_heavy else 0.22
			if _state_timer <= trigger_t:
				_attack_hit_done = true
				_check_hit_opponent()
		if _state_timer <= 0.0:
			_state = "idle"

	if match_active and opponent and is_instance_valid(opponent):
		var to_opp := opponent.global_position - global_position
		to_opp.y = 0.0
		if to_opp.length_squared() > 0.01:
			var target_yaw := atan2(-to_opp.x, -to_opp.z)
			_rig_mount.rotation.y = lerp_angle(_rig_mount.rotation.y, target_yaw, minf(1.0, 14.0 * delta))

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

	# Mantieni entro i confini circolari dell'arena
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > bounds_radius:
		flat = flat.normalized() * bounds_radius
		global_position.x = flat.x
		global_position.z = flat.y

	var anim := _state
	if anim == "idle" and not is_on_floor():
		anim = "jump"
	elif anim == "idle" and Vector2(velocity.x, velocity.z).length() > 0.5:
		anim = "run"
	CharacterModelBuilder.animate_rig(_rig, anim, _anim_time)

func _process_player_input(delta: float) -> void:
	_is_blocking = Input.is_action_pressed("block")
	if _is_blocking:
		_state = "block"
		velocity.x = lerpf(velocity.x, 0.0, 14.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 14.0 * delta)
		return

	if Input.is_action_just_pressed("transform_form"):
		cycle_form()
	if Input.is_action_just_pressed("ability"):
		_start_attack(false)
		return
	if Input.is_action_just_pressed("attack_heavy"):
		_start_attack(true)
		return
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = 9.8
		AudioManager.play_sfx("jump")

	var move_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Movimento su asse arena (camera posizionata lungo +Z)
	var wish := Vector3(move_vec.x, 0.0, move_vec.y).normalized()
	velocity.x = lerpf(velocity.x, wish.x * speed, 14.0 * delta)
	velocity.z = lerpf(velocity.z, wish.z * speed, 14.0 * delta)
	_state = "run" if wish.length() > 0.1 else "idle"

func _process_ai(delta: float, to_opp: Vector3) -> void:
	var dist := to_opp.length()
	_ai_decision_timer -= delta
	if _ai_decision_timer <= 0.0:
		_ai_decision_timer = randf_range(0.28, 0.62)
		var roll := randf()
		if dist > 2.45:
			_ai_action = "approach"
		elif roll < 0.42:
			_ai_action = "light"
		elif roll < 0.66:
			_ai_action = "heavy"
		elif roll < 0.84:
			_ai_action = "block"
		else:
			_ai_action = "strafe"
		if _forms_list.size() > 1 and hp < 55.0 and _form_index == 0 and randf() < 0.35:
			cycle_form()

	_is_blocking = _ai_action == "block"
	if _ai_action == "light":
		_start_attack(false)
		_ai_action = "strafe"
		return
	if _ai_action == "heavy":
		_start_attack(true)
		_ai_action = "strafe"
		return

	var dir := Vector3.ZERO
	if _ai_action == "approach" and dist > 0.1:
		dir = to_opp.normalized()
	elif _ai_action == "strafe" and dist > 0.1:
		dir = Vector3(-to_opp.z, 0.0, to_opp.x).normalized() * (1.0 if sin(_anim_time * 1.3) >= 0.0 else -1.0)
	velocity.x = lerpf(velocity.x, dir.x * speed * 0.82, 10.0 * delta)
	velocity.z = lerpf(velocity.z, dir.z * speed * 0.82, 10.0 * delta)
	_state = "block" if _is_blocking else ("run" if dir.length() > 0.1 else "idle")

func _start_attack(heavy: bool) -> void:
	if not resource_meter.consume(0.0, "tournament_attack"):
		return
	_attack_is_heavy = heavy
	_attack_hit_done = false
	_is_blocking = false
	_state = "attack_heavy" if heavy else "attack"
	_state_timer = 0.46 if heavy else 0.28
	# Piccolo scatto in avanti verso avversario
	if opponent and is_instance_valid(opponent):
		var fwd := (opponent.global_position - global_position)
		fwd.y = 0.0
		if fwd.length() > 0.2:
			fwd = fwd.normalized()
			velocity.x = fwd.x * (6.2 if heavy else 4.2)
			velocity.z = fwd.z * (6.2 if heavy else 4.2)
	AudioManager.play_sfx("slam" if heavy else "switch")

func _check_hit_opponent() -> void:
	if opponent == null or not is_instance_valid(opponent) or opponent._state == "ko":
		return
	var reach := 2.95 if _attack_is_heavy else 2.35
	var dist := global_position.distance_to(opponent.global_position)
	if dist > reach:
		return
	var raw_dmg := (11.5 if _attack_is_heavy else 6.8) * (0.85 + atk_stat * 0.12) * _damage_mult
	var is_blocked := opponent._is_blocking
	var final_dmg := raw_dmg / (0.88 + opponent.def_stat * 0.10)
	if is_blocked:
		final_dmg *= 0.24
	else:
		combo_hits += 1
		combo_reset_timer = 1.9
		if not is_ai:
			GameState.register_combo(combo_hits)

	var will_ko := opponent.hp - final_dmg <= 0.0
	var is_finisher := will_ko and (_attack_is_heavy or combo_hits >= 3)
	opponent.receive_damage(final_dmg, global_position, _attack_is_heavy, is_blocked)
	attack_landed.emit(self, opponent, final_dmg, _attack_is_heavy, is_blocked, is_finisher)

func receive_damage(amount: float, from_pos: Vector3, heavy: bool, blocked: bool) -> void:
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp, MAX_HP)
	var push := (global_position - from_pos)
	push.y = 0.0
	if push.length() > 0.05:
		push = push.normalized()
		velocity.x = push.x * (3.2 if blocked else (8.8 if heavy else 4.8))
		velocity.z = push.z * (3.2 if blocked else (8.8 if heavy else 4.8))
	if hp <= 0.0:
		_state = "ko"
		_state_timer = 99.0
		AudioManager.play_sfx("fatality")
		knocked_out.emit(self)
	elif not blocked:
		_state = "hit"
		_state_timer = 0.34 if heavy else 0.20
		AudioManager.play_sfx("hit")
	else:
		AudioManager.play_sfx("ui_beep")
