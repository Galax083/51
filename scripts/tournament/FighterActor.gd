class_name FighterActor
extends CharacterBody3D

## Combattente 3D unificato v0.6 (4 pulsanti + combo + Presa + Super/Rage + drop arma al K.O.).
##  - Pulsanti: "1" (J/F/LMB), "2" (K/RMB), "3" (L), "4" (U/I)
##  - Chord 80ms: 1+2 = Presa (o [G] diretto), 3+4 = Super Art (o con RAGE 100% istantanea!)
##  - Dash evasivo [C], weapon TipAnchor per proiettili/raggi, heal_self, pull_victim
##  - Super Armor, multi-hit, 7 effetti di stato, hit flash PBR, drop arma fisica al K.O.

signal hp_changed(hp: float, max_hp: float)
signal rage_changed(rage: float)
signal form_changed(form_label: String)
signal super_cd_changed(ratio: float)
signal special_cd_changed(ratio: float)
signal combo_sequence_changed(seq_text: String)
signal statuses_changed(active_statuses: Array)
signal move_triggered(attacker: FighterActor, move_data: Dictionary)
signal projectile_requested(attacker: FighterActor, move_data: Dictionary, origin: Vector3, forward: Vector3)
signal beam_requested(attacker: FighterActor, move_data: Dictionary, origin: Vector3, end_pos: Vector3)
signal trap_requested(attacker: FighterActor, move_data: Dictionary, target_pos: Vector3)
signal pull_requested(attacker: FighterActor, move_data: Dictionary, origin: Vector3, target_pos: Vector3)
signal attack_landed(attacker: FighterActor, victim: FighterActor, dmg: float, move_data: Dictionary, is_blocked: bool, is_finisher: bool, applied_status: String)
signal status_tick_damaged(victim: FighterActor, dmg: float, status_id: String)
signal knocked_out(victim: FighterActor)
signal weapon_dropped(victim: FighterActor, weapon_node: Node3D)
signal substitution_triggered(actor: FighterActor)

const GRAVITY := 25.0
const MAX_HP := 100.0
const MAX_RAGE := 100.0
const CHORD_WINDOW := 0.08
const COMBO_WINDOW := 0.88
const STEP_HEIGHT := 0.32
const SUB_COOLDOWN := 4.0
const SUB_INVULN_TIME := 0.35

var fighter_id: String = "nastysean"
var active_form_id: String = ""
var is_ai: bool = false
var opponent: FighterActor = null
var bounds_radius: float = 8.6
var match_active: bool = false

var hp: float = MAX_HP
var rage: float = 0.0
var atk_stat: float = 4.0
var def_stat: float = 4.0
var speed: float = 6.4
var combo_hits: int = 0
var combo_reset_timer: float = 0.0
var resource_meter: ResourceMeterHook = ResourceMeterHook.new()

var moveset: Dictionary = {}
var idle_style: String = "boxer"
var active_statuses: Dictionary = {}
var super_cd: float = 0.0
var super_max_cd: float = 6.0
var btn_cds: Dictionary = {"1": 0.0, "2": 0.0, "3": 0.0, "4": 0.0}

var _rig_mount: Node3D
var _rig: Node3D
var _hurtbox: Area3D
var _weapon_hitbox: Area3D
var _forms_list: Array[Dictionary] = []
var _form_index: int = 0

var _state: String = "idle"
var _anim_override: String = ""
var _state_timer: float = 0.0
var _move_dur: float = 0.30
var _active_move: Dictionary = {}
var _hit_ticks_done: int = 0
var _hit_ticks_total: int = 1
var _combo_seq: Array[String] = []
var _combo_window_timer: float = 0.0
var _pending_btn: String = ""
var _chord_timer: float = 0.0
var _queued_btn: String = ""
var _dash_cd: float = 0.0
var _sub_cd: float = 0.0
var _invuln_timer: float = 0.0
var _last_relative_dir: String = "neutral"
var _is_blocking: bool = false
var _hit_flash: float = 0.0
var _anim_time: float = 0.0
var _ai_decision_timer: float = 0.32
var _ai_action: String = "approach"
var _ai_combo_queue: Array[String] = []
var _damage_mult: float = 1.0

func _apply_collision_layers() -> void:
	collision_layer = CollisionLayers.ENEMY_BODY if is_ai else CollisionLayers.PLAYER_BODY
	collision_mask = CollisionLayers.ENEMY_BODY_MASK if is_ai else CollisionLayers.PLAYER_BODY_MASK
	if _hurtbox != null and is_instance_valid(_hurtbox):
		_hurtbox.collision_layer = CollisionLayers.ENEMY_HURTBOX if is_ai else CollisionLayers.PLAYER_HURTBOX
		_hurtbox.collision_mask = CollisionLayers.PLAYER_HITBOX if is_ai else CollisionLayers.ENEMY_HITBOX

func setup(f_id: String, initial_form_id: String, ai_controlled: bool, arena_bounds: float) -> void:
	fighter_id = f_id
	is_ai = ai_controlled
	bounds_radius = arena_bounds
	_apply_collision_layers()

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
	var sp: Dictionary = moveset.get("super", {})
	super_max_cd = float(sp.get("cooldown", 6.0))

func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25
	floor_stop_on_slope = true
	floor_block_on_wall = true
	safe_margin = 0.002

	var col := CollisionShape3D.new()
	col.name = "BodyCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	add_child(col)

	_hurtbox = Area3D.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.monitoring = false
	_hurtbox.monitorable = true
	var hb_col := CollisionShape3D.new()
	var hb_cap := CapsuleShape3D.new()
	hb_cap.radius = 0.44
	hb_cap.height = 1.76
	hb_col.shape = hb_cap
	hb_col.position = Vector3(0.0, 0.88, 0.0)
	_hurtbox.add_child(hb_col)
	add_child(_hurtbox)
	_apply_collision_layers()

	_rig_mount = Node3D.new()
	_rig_mount.name = "RigMount"
	add_child(_rig_mount)

func _rebuild_rig() -> void:
	if _rig_mount == null:
		return
	for c in _rig_mount.get_children():
		c.queue_free()
	_weapon_hitbox = null
	_rig = CharacterModelBuilder.build_character(fighter_id, active_form_id)
	_rig_mount.add_child(_rig)
	_weapon_hitbox = CharacterModelBuilder.attach_weapon_hitbox(_rig, is_ai)

func get_form_label() -> String:
	if _form_index >= 0 and _form_index < _forms_list.size():
		return str(_forms_list[_form_index]["name"])
	return "BASE"

func get_weapon_tip_pos() -> Vector3:
	if _rig and _rig.has_meta("weapon_tip"):
		var tip := CharacterModelBuilder.get_weapon_tip_global(_rig)
		var rel := tip - global_position
		if rel.length_squared() < 5.0 and rel.y > 0.5 and rel.y < 2.2:
			return tip
	return global_position + Vector3(0, 1.18, 0)

func get_active_status_list() -> Array[String]:
	var out: Array[String] = []
	for k in active_statuses.keys():
		out.append(str(k))
	return out

func get_current_move() -> Dictionary:
	return _active_move

func get_last_combo_seq() -> Array[String]:
	return _combo_seq.duplicate()

func get_relative_dir() -> String:
	return _last_relative_dir

func get_relative_dir_symbol() -> String:
	match _last_relative_dir:
		InputManager.DIR_UP: return "↑"
		InputManager.DIR_DOWN: return "↓"
		_: return "N"

func get_hurtbox() -> Area3D:
	return _hurtbox

func get_weapon_hitbox() -> Area3D:
	return _weapon_hitbox

func _add_rage(amount: float) -> void:
	rage = clampf(rage + amount, 0.0, MAX_RAGE)
	rage_changed.emit(rage)

func reset_for_round(spawn_pos: Vector3) -> void:
	global_position = spawn_pos
	velocity = Vector3.ZERO
	hp = MAX_HP
	rage = 0.0
	combo_hits = 0
	combo_reset_timer = 0.0
	super_cd = 0.0
	_dash_cd = 0.0
	_sub_cd = 0.0
	_invuln_timer = 0.0
	_last_relative_dir = InputManager.DIR_NEUTRAL
	if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox):
		_weapon_hitbox.monitoring = false
	for k in btn_cds.keys():
		btn_cds[k] = 0.0
	_combo_seq.clear()
	_combo_window_timer = 0.0
	_pending_btn = ""
	_chord_timer = 0.0
	_queued_btn = ""
	_ai_combo_queue.clear()
	_state = "idle"
	_anim_override = ""
	_state_timer = 0.0
	_move_dur = 0.30
	_active_move = {}
	_is_blocking = false
	_hit_ticks_done = 0
	_hit_ticks_total = 1
	_hit_flash = 0.0
	active_statuses.clear()
	_rebuild_rig()
	_update_status_visuals()
	if _rig_mount != null and opponent != null and is_instance_valid(opponent):
		var to_opp := opponent.global_position - global_position
		to_opp.y = 0.0
		if to_opp.length_squared() > 0.01:
			_rig_mount.rotation.y = atan2(-to_opp.x, -to_opp.z)
	hp_changed.emit(hp, MAX_HP)
	rage_changed.emit(rage)
	super_cd_changed.emit(1.0)
	special_cd_changed.emit(1.0)
	combo_sequence_changed.emit("")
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

func _trigger_ko() -> void:
	if _state == "ko":
		return
	_state = "ko"
	_anim_override = "ko"
	_state_timer = 99.0
	if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox):
		_weapon_hitbox.monitoring = false
	var dropped := CharacterModelBuilder.detach_primary_weapon(_rig)
	if dropped != null:
		weapon_dropped.emit(self, dropped)
	AudioManager.play_sfx("fatality")
	knocked_out.emit(self)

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
					_trigger_ko()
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

	if super_cd > 0.0:
		super_cd = maxf(0.0, super_cd - delta)
		var r := 1.0 - (super_cd / maxf(0.01, super_max_cd))
		super_cd_changed.emit(r)
		special_cd_changed.emit(r)

	if _dash_cd > 0.0:
		_dash_cd = maxf(0.0, _dash_cd - delta)
	if _sub_cd > 0.0:
		_sub_cd = maxf(0.0, _sub_cd - delta)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)

	for k in btn_cds.keys():
		if float(btn_cds[k]) > 0.0:
			btn_cds[k] = maxf(0.0, float(btn_cds[k]) - delta)

	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_hits = 0

	if _combo_window_timer > 0.0:
		_combo_window_timer -= delta
		if _combo_window_timer <= 0.0:
			_combo_seq.clear()
			combo_sequence_changed.emit("")

	if not _pending_btn.is_empty():
		_chord_timer -= delta
		if _chord_timer <= 0.0:
			var b := _pending_btn
			_pending_btn = ""
			if _state == "idle" or _state == "run":
				perform_button(b)

	if match_active:
		_tick_statuses(delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	if _state == "ko" or _state == "victory":
		if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox):
			_weapon_hitbox.monitoring = false
		velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)
		move_and_slide()
		CharacterModelBuilder.animate_rig(_rig, _state, _anim_time, idle_style, 0.5, delta)
		return

	if _state_timer > 0.0:
		_state_timer -= delta
		if _state == "attack" and _hit_ticks_done < _hit_ticks_total:
			var dur := maxf(0.05, _move_dur)
			var progress := 1.0 - clampf(_state_timer / dur, 0.0, 1.0)
			var hit_start := clampf(float(_active_move.get("hit_t", dur * 0.4)) / dur, 0.15, 0.85)
			var span := maxf(0.05, 0.84 - hit_start)
			var tick_frac := hit_start + (float(_hit_ticks_done) / maxf(1.0, float(_hit_ticks_total))) * span
			if progress >= tick_frac:
				_hit_ticks_done += 1
				_resolve_active_move(_hit_ticks_done, _hit_ticks_total)
		if _state == "attack" and not _queued_btn.is_empty() and _state_timer <= 0.08:
			var qb := _queued_btn
			_queued_btn = ""
			perform_button(qb)
		elif _state_timer <= 0.0:
			_state = "idle"
			_anim_override = ""

	if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox) and _weapon_hitbox.is_inside_tree():
		_weapon_hitbox.monitoring = (_state == "attack")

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
			var drag := 4.5 if _state == "dash" else (6.2 if _state == "hit" else (8.5 if _state == "attack" else 10.0))
			velocity.x = lerpf(velocity.x, 0.0, drag * delta)
			velocity.z = lerpf(velocity.z, 0.0, drag * delta)
	else:
		velocity.x = lerpf(velocity.x, 0.0, 10.0 * delta)
		velocity.z = lerpf(velocity.z, 0.0, 10.0 * delta)

	_apply_step_assist()
	move_and_slide()

	var anim := _anim_override if not _anim_override.is_empty() else _state
	var move_prog := 0.5
	if _state == "attack":
		move_prog = 1.0 - clampf(_state_timer / maxf(0.05, _move_dur), 0.0, 1.0)
	elif anim == "idle" and not is_on_floor():
		anim = "jump"
	elif anim == "idle" and Vector2(velocity.x, velocity.z).length() > 0.45:
		anim = "run"
	CharacterModelBuilder.animate_rig(_rig, anim, _anim_time, idle_style, move_prog, delta)

func _apply_step_assist() -> void:
	if not is_on_floor():
		return
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if horiz.length_squared() <= 0.04:
		return
	var step_probe := horiz.normalized() * 0.30
	if test_move(global_transform, step_probe):
		var lifted := global_transform
		lifted.origin.y += STEP_HEIGHT
		if not test_move(lifted, step_probe):
			velocity.y = maxf(velocity.y, 4.6)

func _effective_speed() -> float:
	return speed * (0.62 if active_statuses.has("SHOCK") else 1.0)

func _pressed_btn_from_event(event: InputEvent) -> String:
	if event.is_action_pressed("atk_1") or event.is_action_pressed("attack_light"):
		return "1"
	elif event.is_action_pressed("atk_2") or event.is_action_pressed("attack_heavy"):
		return "2"
	elif event.is_action_pressed("substitution") or event.is_action_pressed("atk_3"):
		return "3"
	elif event.is_action_pressed("special_move") or event.is_action_pressed("jankie_link") or event.is_action_pressed("atk_4"):
		return "4"
	return ""

func _handle_button_tap(btn: String) -> void:
	if (_pending_btn == "1" and btn == "2") or (_pending_btn == "2" and btn == "1"):
		_pending_btn = ""
		_chord_timer = 0.0
		perform_grab()
		return
	if (_pending_btn == "3" and btn == "4") or (_pending_btn == "4" and btn == "3"):
		_pending_btn = ""
		_chord_timer = 0.0
		if super_cd <= 0.0 or rage >= MAX_RAGE:
			perform_super()
		return

	if (btn == "1" and (Input.is_action_pressed("atk_2") or Input.is_action_pressed("attack_heavy"))) or (btn == "2" and (Input.is_action_pressed("atk_1") or Input.is_action_pressed("attack_light"))):
		_pending_btn = ""
		perform_grab()
		return
	if (btn == "3" and (Input.is_action_pressed("atk_4") or Input.is_action_pressed("special_move") or Input.is_action_pressed("jankie_link"))) or (btn == "4" and (Input.is_action_pressed("atk_3") or Input.is_action_pressed("substitution"))):
		_pending_btn = ""
		if super_cd <= 0.0 or rage >= MAX_RAGE:
			perform_super()
		return

	if _state == "attack":
		_queued_btn = btn
		return

	_pending_btn = btn
	_chord_timer = CHORD_WINDOW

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
	if Input.is_action_just_pressed("grab_move"):
		perform_grab()
		return
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = 10.4
		AudioManager.play_sfx("jump")

	var active_cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	var wish := InputManager.get_camera_relative_move_xz(active_cam)
	if opponent and is_instance_valid(opponent):
		_last_relative_dir = InputManager.get_relative_direction(wish, global_position, opponent.global_position)
	else:
		_last_relative_dir = InputManager.DIR_NEUTRAL

	if Input.is_action_just_pressed("dash_step") and _dash_cd <= 0.0:
		var d_dir := wish
		if d_dir.length_squared() < 0.05 and opponent and is_instance_valid(opponent):
			d_dir = (opponent.global_position - global_position)
			d_dir.y = 0.0
			d_dir = d_dir.normalized()
		_start_dash_step(d_dir)
		return

	var spd := _effective_speed()
	velocity.x = lerpf(velocity.x, wish.x * spd, 14.0 * delta)
	velocity.z = lerpf(velocity.z, wish.z * spd, 14.0 * delta)
	_state = "run" if wish.length() > 0.1 else "idle"

func _start_dash_step(dir: Vector3) -> void:
	_dash_cd = 0.62
	_state = "dash"
	_anim_override = "dash_step"
	_state_timer = 0.22
	velocity.x = dir.x * 16.5
	velocity.z = dir.z * 16.5
	AudioManager.play_sfx("jump")

func perform_substitution() -> void:
	if _sub_cd > 0.0 or _state == "ko":
		return
	_sub_cd = SUB_COOLDOWN
	_invuln_timer = SUB_INVULN_TIME
	_state = "dash"
	_anim_override = "dash_step"
	_state_timer = 0.24
	_is_blocking = false
	var escape_dir := Vector3.BACK
	if opponent and is_instance_valid(opponent):
		var away := global_position - opponent.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			escape_dir = away.normalized().rotated(Vector3.UP, 0.65)
	velocity.x = escape_dir.x * 15.5
	velocity.z = escape_dir.z * 15.5
	combo_sequence_changed.emit("SOSTITUZIONE!")
	AudioManager.play_sfx("switch")
	substitution_triggered.emit(self)

func _unhandled_input(event: InputEvent) -> void:
	if is_ai or not match_active:
		return
	if (event.is_action_pressed("substitution") or event.is_action_pressed("atk_3")) and (_state == "hit" or _state == "stun") and _sub_cd <= 0.0:
		perform_substitution()
		return
	if (event.is_action_pressed("jankie_link") or event.is_action_pressed("special_move") or event.is_action_pressed("atk_4")) and rage >= MAX_RAGE:
		perform_super()
		return
	var btn := _pressed_btn_from_event(event)
	if not btn.is_empty():
		_handle_button_tap(btn)

func _process_ai(delta: float, to_opp: Vector3) -> void:
	var dist := to_opp.length()
	if not _ai_combo_queue.is_empty():
		var next_b: String = _ai_combo_queue.pop_front()
		perform_button(next_b)
		return

	_ai_decision_timer -= delta
	if _ai_decision_timer <= 0.0:
		_ai_decision_timer = randf_range(0.24, 0.54)
		var roll := randf()
		if rage >= MAX_RAGE and dist < 5.5 and roll < 0.65:
			_ai_action = "super"
		elif dist > 4.6 and roll < 0.45:
			_ai_action = "ranged"
		elif dist > 2.65:
			_ai_action = "approach"
		elif opponent and opponent._is_blocking and roll < 0.42:
			_ai_action = "grab"
		elif super_cd <= 0.0 and dist < 5.2 and roll < 0.24:
			_ai_action = "super"
		elif roll < 0.48:
			_ai_action = "combo"
		elif roll < 0.72:
			_ai_action = "single_btn"
		elif roll < 0.86 and not active_statuses.has("ARMOR_BREAK"):
			_ai_action = "block"
		else:
			_ai_action = "strafe"
		if _forms_list.size() > 1 and hp < 58.0 and _form_index == 0 and randf() < 0.35:
			cycle_form()

	_is_blocking = _ai_action == "block" and not active_statuses.has("ARMOR_BREAK")
	if _ai_action == "grab":
		perform_grab()
		_ai_action = "strafe"
		return
	if _ai_action == "super" and (super_cd <= 0.0 or rage >= MAX_RAGE):
		perform_super()
		_ai_action = "strafe"
		return
	if _ai_action == "ranged":
		var r_btn := "4" if float(btn_cds.get("4", 0.0)) <= 0.0 else "3"
		perform_button(r_btn)
		_ai_action = "approach"
		return
	if _ai_action == "combo":
		var combos: Dictionary = moveset.get("combos", {})
		var keys := combos.keys()
		if not keys.is_empty():
			var pick := str(keys[randi() % keys.size()])
			var parts := pick.split("-")
			for p in parts:
				_ai_combo_queue.append(str(p))
			var first_b: String = _ai_combo_queue.pop_front()
			perform_button(first_b)
		_ai_action = "strafe"
		return
	if _ai_action == "single_btn":
		var pick_btn := str(["1", "2", "3", "4"][randi() % 4])
		perform_button(pick_btn)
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

func perform_button(btn: String) -> Dictionary:
	var buttons: Dictionary = moveset.get("buttons", {})
	if not buttons.has(btn):
		return {}
	if float(btn_cds.get(btn, 0.0)) > 0.0 and _combo_seq.is_empty():
		return {}

	_combo_seq.append(btn)
	while _combo_seq.size() > 4:
		_combo_seq.pop_front()
	_combo_window_timer = COMBO_WINDOW

	var combos: Dictionary = moveset.get("combos", {})
	var matched_key := ""
	var matched_move: Dictionary = {}
	for length in range(_combo_seq.size(), 1, -1):
		var start_idx := _combo_seq.size() - length
		var slice := _combo_seq.slice(start_idx, _combo_seq.size())
		var key := "-".join(slice)
		if combos.has(key):
			matched_key = key
			matched_move = combos[key]
			break

	var mv: Dictionary
	var is_combo_finisher := false
	if not matched_move.is_empty():
		mv = matched_move
		is_combo_finisher = true
		combo_sequence_changed.emit("%s: %s" % [matched_key.replace("-", " → "), str(mv.get("name", ""))])
		var has_longer := false
		for ck in combos.keys():
			if str(ck).begins_with(matched_key + "-"):
				has_longer = true
				break
		if not has_longer:
			_combo_seq.clear()
	else:
		mv = buttons[btn]
		combo_sequence_changed.emit(" → ".join(_combo_seq))
		var cd := float(mv.get("cooldown", 0.0))
		if cd > 0.0:
			btn_cds[btn] = cd

	_begin_move(mv, is_combo_finisher or float(mv.get("dmg", 0.0)) >= 10.5)
	return mv

func perform_grab() -> Dictionary:
	var mv: Dictionary = moveset.get("grab", {})
	if mv.is_empty():
		return {}
	_combo_seq.clear()
	combo_sequence_changed.emit("PRESA: %s" % str(mv.get("name", "")))
	_begin_move(mv, true)
	return mv

func perform_super() -> Dictionary:
	var mv: Dictionary = moveset.get("super", {})
	if mv.is_empty():
		return {}
	var is_jankie := rage >= MAX_RAGE
	if is_jankie:
		mv = mv.duplicate()
		mv["is_jankie_link"] = true
		rage = 0.0
		rage_changed.emit(rage)
	super_cd = super_max_cd
	super_cd_changed.emit(0.0)
	special_cd_changed.emit(0.0)
	_combo_seq.clear()
	combo_sequence_changed.emit(("JANKIE LINK: %s" if is_jankie else "SUPER / OVERDRIVE: %s") % str(mv.get("name", "")))
	_begin_move(mv, true)
	return mv

func _hitbox_overlaps_opponent() -> bool:
	if _weapon_hitbox == null or not is_instance_valid(_weapon_hitbox) or not _weapon_hitbox.monitoring:
		return false
	if opponent == null or not is_instance_valid(opponent) or opponent._hurtbox == null or not is_instance_valid(opponent._hurtbox):
		return false
	return _weapon_hitbox.overlaps_area(opponent._hurtbox)

func _begin_move(mv: Dictionary, heavy_sfx: bool) -> void:
	if not resource_meter.consume(0.0, str(mv.get("name", "move"))):
		return
	_active_move = mv
	_hit_ticks_done = 0
	_hit_ticks_total = maxi(1, int(mv.get("multi_hit", 1)))
	_is_blocking = false
	_state = "attack"
	_anim_override = str(mv.get("anim", "jab_r"))
	_move_dur = maxf(0.18, float(mv.get("dur", 0.30)))
	_state_timer = _move_dur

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

func _resolve_active_move(tick_idx: int, tick_total: int) -> void:
	if opponent == null or not is_instance_valid(opponent) or opponent._state == "ko":
		return
	var kind := str(_active_move.get("kind", "melee"))
	var fwd := opponent.global_position - global_position
	fwd.y = 0.0
	var dir := fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	var origin := get_weapon_tip_pos() + dir * 0.42

	if kind == "projectile":
		projectile_requested.emit(self, _active_move, origin, dir)
		AudioManager.play_sfx("plasma" if fighter_id == "aledez" else "occult")
		return
	if kind == "beam":
		var reach := float(_active_move.get("reach", 12.0))
		var end_p := origin + dir * reach
		beam_requested.emit(self, _active_move, origin, end_p)
		AudioManager.play_sfx("plasma")
		if fwd.length() <= reach:
			apply_move_to_victim(_active_move, opponent, 1.0 / float(tick_total))
		return
	if kind == "trap":
		trap_requested.emit(self, _active_move, opponent.global_position)
		AudioManager.play_sfx("occult")
		return
	if kind == "pull":
		var reach := float(_active_move.get("reach", 6.2))
		pull_requested.emit(self, _active_move, origin, opponent.global_position + Vector3(0, 1.1, 0))
		AudioManager.play_sfx("switch")
		if fwd.length() <= reach:
			apply_move_to_victim(_active_move, opponent, 1.0 / float(tick_total))
		return

	var dist := global_position.distance_to(opponent.global_position)
	if _hitbox_overlaps_opponent() or dist <= float(_active_move.get("reach", 2.6)):
		apply_move_to_victim(_active_move, opponent, 1.0 / float(tick_total), tick_idx == tick_total)

func apply_move_to_victim(mv: Dictionary, victim: FighterActor, dmg_scale: float = 1.0, allow_status: bool = true) -> void:
	var base_dmg := float(mv.get("dmg", 7.0)) * dmg_scale
	var atk_weak := 0.78 if active_statuses.has("POISON") else 1.0
	var raw_dmg := base_dmg * (0.86 + atk_stat * 0.10) * _damage_mult * atk_weak
	var curse_mult := 1.30 if victim.active_statuses.has("CURSE") else 1.0
	var kind := str(mv.get("kind", "melee"))
	var breaks_guard := bool(mv.get("breaks_guard", false)) or kind == "grab"
	var is_blocked := victim._is_blocking and not breaks_guard
	var final_dmg := (raw_dmg * curse_mult) / (0.88 + victim.def_stat * 0.08)
	if victim._state == "attack" and bool(victim._active_move.get("super_armor", false)) and not breaks_guard:
		final_dmg *= 0.50

	if is_blocked:
		final_dmg *= 0.22
		_add_rage(4.0)
		victim._add_rage(6.0)
	else:
		combo_hits += 1
		combo_reset_timer = 2.2
		_add_rage(9.0 if base_dmg < 13.0 else 14.0)
		victim._add_rage(10.0)
		var heal_amt := float(mv.get("heal_self", 0.0)) * dmg_scale
		if heal_amt > 0.0:
			hp = minf(MAX_HP, hp + heal_amt)
			hp_changed.emit(hp, MAX_HP)
		if not is_ai:
			GameState.register_combo(combo_hits)
			GameState.record_char_hit(fighter_id, 1)

	var applied_status := ""
	if allow_status:
		if not is_blocked:
			var eff := str(mv.get("effect", ""))
			var chance := float(mv.get("effect_chance", 0.0))
			if not eff.is_empty() and randf() <= chance:
				victim.apply_status(eff)
				applied_status = eff
		elif breaks_guard:
			victim.apply_status("ARMOR_BREAK")
			applied_status = "ARMOR_BREAK"

	var knock := float(mv.get("knock", 5.5))
	var is_pull := kind == "pull" or bool(mv.get("pull_victim", false))
	if is_pull:
		knock = -absf(knock) if knock >= 0.0 else knock

	var will_ko := victim.hp - final_dmg <= 0.0
	var is_finisher := will_ko and (float(mv.get("dmg", 7.0)) >= 14.0 or combo_hits >= 3)
	victim.receive_damage(final_dmg, global_position, knock, float(mv.get("launch", 0.0)), is_blocked, is_pull)
	attack_landed.emit(self, victim, final_dmg, mv, is_blocked, is_finisher, applied_status)

func receive_damage(amount: float, from_pos: Vector3, knock: float, launch: float, blocked: bool, pull_victim: bool = false) -> void:
	if _invuln_timer > 0.0:
		return
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp, MAX_HP)
	var raw_flash := 0.25 if blocked else 1.0
	_hit_flash = minf(raw_flash, 0.20) if GameState.reduce_flash_enabled else raw_flash
	CharacterModelBuilder.set_hit_flash(_rig, _hit_flash)

	var has_armor := _state == "attack" and bool(_active_move.get("super_armor", false))
	var push := (global_position - from_pos)
	push.y = 0.0
	if push.length() > 0.05:
		push = push.normalized()
		if pull_victim and not blocked:
			velocity.x = -push.x * absf(knock)
			velocity.z = -push.z * absf(knock)
		else:
			var mult := 0.22 if has_armor else (0.35 if blocked else 1.0)
			velocity.x = push.x * knock * mult
			velocity.z = push.z * knock * mult
	if not blocked and not has_armor and launch > 0.0 and is_on_floor():
		velocity.y = launch

	if hp <= 0.0:
		_trigger_ko()
	elif not blocked and not has_armor:
		if _state != "stun":
			_state = "hit"
			_anim_override = "hit"
			_state_timer = 0.28 if absf(knock) >= 9.0 else 0.18
		AudioManager.play_sfx("hit")
	else:
		AudioManager.play_sfx("ui_beep")
