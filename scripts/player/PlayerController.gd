class_name PlayerController
extends CharacterBody3D

## Controller 3D unificato v0.6 per gli Slaughter-boy (Prologo Bunker Slug & ~Nuovo Mondo~).
## Auto-Cam ON di default (disattivabile con [T]), nessuna camera libera col mouse
## (ruotabile solo tenendo cam_orbit_hold = MMB/Alt o tasti J/L), attacchi LMB/RMB con combo sbloccabili,
## fix anti-volo Nastysean, muzzle TipAnchor AleDez, spinta e rottura casse/barili RigidBody3D.

signal character_switched(char_id: String)
signal ability_used(char_id: String, origin: Vector3, forward: Vector3)
signal attack_performed(char_id: String, move_info: Dictionary, origin: Vector3, forward: Vector3)
signal auto_cam_changed(enabled: bool)

const GRAVITY := 22.0
const COYOTE_TIME := 0.14
const CAMERA_DISTANCE := 6.4
const CAMERA_MIN_DIST := 1.65
const CAMERA_HEIGHT := 1.55
const BASE_FOV := 58.0

var active_char_id: String = "nastysean"
var movement_locked: bool = false

var _rig_container: Node3D
var _active_rig: Node3D
var _cam_pivot: Node3D
var _cam_spring: SpringArm3D
var _camera: Camera3D
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.26
var _cam_pivot_y_smooth: float = CAMERA_HEIGHT
var _manual_cam_timer: float = 0.0
var _coyote_timer: float = 0.0
var _attack_timer: float = 0.0
var _attack_dur: float = 0.3
var _attack_anim_state: String = "jab_l"
var _cooldown_timer: float = 0.0
var _anim_time: float = 0.0
var _orbit_hold_cam: bool = false
var _idle_style: String = "boxer"
var _air_lunge_used: bool = false
var _light_step: int = 0
var _combo_window: float = 0.0
var _dash_window: float = 0.0
var _dash_cd: float = 0.0
var _last_wish_dir: Vector3 = Vector3.ZERO
var _landing_squash: float = 0.0
var _was_on_floor: bool = true
var _move_speed: float = 6.4
var _jump_vel: float = 9.4
var _bone_spikes_node: Node3D = null
var _bone_spikes_timer: float = 0.0
var _stride_phase: float = 0.0


func _ready() -> void:
	name = "Player"
	collision_layer = CollisionLayers.PLAYER_BODY
	collision_mask = CollisionLayers.PLAYER_BODY_MASK
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.30
	floor_stop_on_slope = true
	floor_block_on_wall = true
	safe_margin = 0.002
	_setup_collision_and_camera()
	switch_character("nastysean", true)


func _setup_collision_and_camera() -> void:
	var col := CollisionShape3D.new()
	col.name = "BodyCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.70
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

	_rig_container = Node3D.new()
	_rig_container.name = "RigContainer"
	add_child(_rig_container)

	_cam_pivot = Node3D.new()
	_cam_pivot.name = "CameraPivot"
	_cam_pivot.position = Vector3(0.0, CAMERA_HEIGHT, 0.0)
	add_child(_cam_pivot)

	_cam_spring = SpringArm3D.new()
	_cam_spring.name = "PlayerCameraSpring"
	_cam_spring.collision_mask = CollisionLayers.CAMERA_MASK
	var sp := SphereShape3D.new()
	sp.radius = 0.25
	_cam_spring.shape = sp
	_cam_spring.margin = 0.2
	_cam_spring.spring_length = CAMERA_DISTANCE
	_cam_spring.add_excluded_object(get_rid())
	_cam_pivot.add_child(_cam_spring)

	_camera = Camera3D.new()
	_camera.name = "PlayerCamera"
	_camera.fov = BASE_FOV
	_camera.near = 0.15
	_camera.far = 360.0
	_camera.current = true
	_cam_spring.add_child(_camera)
	_update_camera_transform(1.0)


func _update_camera_transform(delta: float) -> void:
	if _camera == null or _cam_pivot == null or _cam_spring == null:
		return
	var target_pivot_y := global_position.y + CAMERA_HEIGHT
	_cam_pivot_y_smooth = lerpf(_cam_pivot_y_smooth, target_pivot_y, 1.0 - exp(-10.0 * delta))
	_cam_pivot.position.y = _cam_pivot_y_smooth - global_position.y

	_cam_spring.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	_cam_spring.spring_length = CAMERA_DISTANCE

	var speed_xz := Vector2(velocity.x, velocity.z).length()
	var target_fov := BASE_FOV + clampf(speed_xz - 4.0, 0.0, 10.0) * 0.85
	_camera.fov = lerpf(_camera.fov, target_fov, 1.0 - exp(-5.5 * delta))


func switch_character(char_id: String, silent: bool = false) -> void:
	if not GameDatabase.PLAYABLE_PROLOGUE_IDS.has(char_id):
		return
	active_char_id = char_id
	_light_step = 0
	_combo_window = 0.0
	_attack_timer = 0.0
	for c in _rig_container.get_children():
		c.queue_free()
	var ch := GameDatabase.get_character(char_id)
	_move_speed = float(ch.get("move_speed", 6.4))
	_jump_vel = float(ch.get("jump_velocity", 9.4))
	var mv := CombatDatabase.get_moveset(char_id)
	_idle_style = str(mv.get("idle_style", "boxer"))
	_active_rig = CharacterModelBuilder.build_character(char_id)
	_rig_container.add_child(_active_rig)
	_bone_spikes_node = _active_rig.find_child("BoneSpikes", true, false) as Node3D if _active_rig else null
	_bone_spikes_timer = 0.0
	if not silent:
		AudioManager.play_sfx("switch")
	character_switched.emit(char_id)


func cycle_character() -> void:
	var ids := GameDatabase.PLAYABLE_PROLOGUE_IDS
	var idx := ids.find(active_char_id)
	switch_character(ids[(idx + 1) % ids.size()])


func get_forward_dir() -> Vector3:
	return (-_rig_container.global_transform.basis.z).normalized()


func _compute_muzzle_origin(forward: Vector3) -> Vector3:
	var chest := global_position + Vector3(0.0, 1.32, 0.0) + forward * 0.88
	if (active_char_id == "aledez" or active_char_id == "manuelito") and _active_rig:
		var tip := CharacterModelBuilder.get_weapon_tip_global(_active_rig)
		var rel := tip - global_position
		if rel.length_squared() < 4.5 and rel.dot(forward) > 0.15 and rel.y > 0.7 and rel.y < 2.2:
			return tip
		return chest
	return global_position + Vector3(0.0, 1.05, 0.0) + forward * 0.55


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cam_orbit_hold"):
		_orbit_hold_cam = true
	elif event.is_action_released("cam_orbit_hold"):
		_orbit_hold_cam = false
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_MIDDLE:
		_orbit_hold_cam = (event as InputEventMouseButton).pressed
	elif (
		event is InputEventMouseMotion
		and (_orbit_hold_cam or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE))
		and not movement_locked
	):
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.0052
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.0040, -0.78, 0.12)
		_manual_cam_timer = 2.0

	if event.is_action_pressed("toggle_auto_cam"):
		GameState.set_setting("auto_camera", not GameState.auto_camera)
		auto_cam_changed.emit(GameState.auto_camera)
		AudioManager.play_sfx("ui_beep")
		return

	if movement_locked:
		return

	if event.is_action_pressed("switch_1"):
		switch_character("nastysean")
	elif event.is_action_pressed("switch_2"):
		switch_character("sansqlv")
	elif event.is_action_pressed("switch_3"):
		switch_character("aledez")
	elif event.is_action_pressed("switch_4"):
		switch_character("manuelito")
	elif event.is_action_pressed("switch_next"):
		cycle_character()
	elif event.is_action_pressed("dash_step") and _dash_cd <= 0.0:
		_trigger_dash()
	elif event.is_action_pressed("ability") or event.is_action_pressed("attack_light"):
		_trigger_attack(false)
	elif event.is_action_pressed("attack_heavy"):
		_trigger_attack(true)


func _trigger_dash() -> void:
	_dash_cd = 0.65
	_dash_window = 0.45
	var dir := _last_wish_dir if _last_wish_dir.length_squared() > 0.05 else get_forward_dir()
	velocity.x = dir.x * 16.5
	velocity.z = dir.z * 16.5
	_attack_anim_state = "dash_step"
	_attack_dur = 0.22
	_attack_timer = 0.22
	AudioManager.play_sfx("jump")


func _smash_nearby_props(origin: Vector3, forward: Vector3, is_heavy: bool) -> void:
	var reach := 3.8 if is_heavy else 3.0
	var dmg := 22.0 if is_heavy else 12.0
	var power := 280.0 if is_heavy else 150.0
	for node in get_tree().get_nodes_in_group("physics_props"):
		if not is_instance_valid(node) or not (node is RigidBody3D):
			continue
		var rb := node as RigidBody3D
		var delta_v := rb.global_position - origin
		if delta_v.length() <= reach:
			var imp_dir := (delta_v.normalized() + forward * 0.65 + Vector3(0, 0.35, 0)).normalized()
			if rb.has_method("take_damage"):
				rb.call("take_damage", dmg, imp_dir * power)
			else:
				rb.apply_central_impulse(imp_dir * power)


func _select_combo_move(is_heavy: bool) -> Dictionary:
	var light_id := CombatDatabase.get_branch_combo_id(active_char_id, "light_chain")
	var heavy_id := CombatDatabase.get_branch_combo_id(active_char_id, "heavy")
	var lc_info := CombatDatabase.get_combo_info(light_id)
	var hv_info := CombatDatabase.get_combo_info(heavy_id)

	if not is_heavy:
		if _dash_window > 0.0:
			var d_id := CombatDatabase.get_branch_combo_id(active_char_id, "dash_light")
			if not d_id.is_empty() and GameState.is_combo_unlocked(d_id):
				var ci := CombatDatabase.get_combo_info(d_id)
				_dash_window = 0.0
				_light_step = 0
				return {
					"name": str(ci["name"]),
					"anim": str(ci["anim_seq"][0]),
					"dmg": float(ci["dmg"]),
					"reach": 3.8,
					"dur": 0.36,
					"dash": 11.0,
					"kind": "dash_light",
					"vfx_kind": str(ci.get("vfx_kind", "melee")),
					"effect": str(ci.get("effect", "")),
					"proj_count": 3 if active_char_id == "aledez" else (2 if active_char_id == "manuelito" else 0),
				}
		var anim_seq: Array = lc_info.get("anim_seq", ["jab_l", "jab_r", "hook_r"])
		var step_names: Array = lc_info.get("step_names", ["Colpo I", "Colpo II", "Colpo III"])
		var step := _light_step % maxi(1, anim_seq.size())
		_light_step = step + 1
		_combo_window = 1.05
		var dmg_mults: Array[float] = [0.75, 0.90, 1.15]
		var step_dmg: float = float(lc_info.get("dmg", 11.0)) * dmg_mults[step % 3]
		var vfx_kind := str(lc_info.get("vfx_kind", "melee"))
		var proj_cnt := 0
		if active_char_id == "aledez":
			proj_cnt = 1
			vfx_kind = "bolt"
		elif active_char_id == "manuelito":
			if step == 0:
				proj_cnt = 1
				vfx_kind = "rune_dart"
			elif step == 1:
				proj_cnt = 2
				vfx_kind = "rune_dart"
			else:
				proj_cnt = 0
				vfx_kind = "occult_wave"
		return {
			"name": str(step_names[step % step_names.size()]),
			"anim": str(anim_seq[step]),
			"dmg": step_dmg,
			"reach": 3.8 if active_char_id == "manuelito" else (3.1 if step == 2 else 2.8),
			"dur": 0.34 if step == 2 else 0.28,
			"dash": 5.2 if step == 2 else 3.8,
			"kind": "light",
			"vfx_kind": vfx_kind,
			"step": step,
			"step_label": "%d/3" % (step + 1),
			"effect": str(lc_info.get("effect", "")),
			"proj_count": proj_cnt,
		}

	if _light_step >= 3:
		var fin_id := CombatDatabase.get_branch_combo_id(active_char_id, "finisher")
		if not fin_id.is_empty() and GameState.is_combo_unlocked(fin_id):
			var fci := CombatDatabase.get_combo_info(fin_id)
			_light_step = 0
			return {
				"name": str(fci["name"]),
				"anim": str(fci["anim_seq"][0]),
				"dmg": float(fci["dmg"]),
				"reach": 4.8,
				"dur": 0.54,
				"dash": 6.5,
				"kind": "finisher",
				"vfx_kind": str(fci.get("vfx_kind", "melee")),
				"effect": str(fci.get("effect", "")),
				"proj_count": 5 if active_char_id == "aledez" else (2 if active_char_id == "manuelito" else 0),
			}

	if _light_step == 2:
		var ffk_id := CombatDatabase.get_branch_combo_id(active_char_id, "branch_ffk")
		if not ffk_id.is_empty() and GameState.is_combo_unlocked(ffk_id):
			var b2 := CombatDatabase.get_combo_info(ffk_id)
			_light_step = 0
			return {
				"name": str(b2["name"]),
				"anim": str(b2["anim_seq"][0]),
				"dmg": float(b2["dmg"]),
				"reach": 14.0 if str(b2.get("vfx_kind", "")) == "beam" else 4.2,
				"dur": 0.46,
				"dash": 5.5,
				"kind": "branch_ffk",
				"vfx_kind": str(b2.get("vfx_kind", "melee")),
				"effect": str(b2.get("effect", "")),
				"proj_count": 0,
			}

	if _light_step == 1:
		var fk_id := CombatDatabase.get_branch_combo_id(active_char_id, "branch_fk")
		if not fk_id.is_empty() and GameState.is_combo_unlocked(fk_id):
			var b1 := CombatDatabase.get_combo_info(fk_id)
			_light_step = 0
			return {
				"name": str(b1["name"]),
				"anim": str(b1["anim_seq"][0]),
				"dmg": float(b1["dmg"]),
				"reach": 14.0 if str(b1.get("vfx_kind", "")) == "beam" else 3.8,
				"dur": 0.42,
				"dash": 4.5,
				"kind": "branch_fk",
				"vfx_kind": str(b1.get("vfx_kind", "melee")),
				"effect": str(b1.get("effect", "")),
				"proj_count": 0,
			}

	_light_step = 0
	var hv_anim_seq: Array = hv_info.get("anim_seq", ["overhead_slam"])
	var hv_anim := str(hv_anim_seq[0])
	var hv_vfx := str(hv_info.get("vfx_kind", "melee"))
	var hv_reach := 3.6
	var hv_dur := 0.46
	var hv_dash := 4.8
	if active_char_id == "sansqlv":
		hv_anim = "sans_quake_slam"
		hv_vfx = "quake_slam"
		hv_reach = 4.6
		hv_dur = 0.56
		hv_dash = 3.2
	elif active_char_id == "aledez":
		hv_anim = "gun_rail_beam"
		hv_vfx = "beam"
		hv_reach = 14.0
		hv_dur = 0.48
		hv_dash = -1.2
	elif active_char_id == "manuelito":
		hv_anim = "occult_nova"
		hv_vfx = "seal_implosion"
		hv_reach = 4.5
		hv_dur = 0.52
		hv_dash = 0.0
	elif active_char_id == "nastysean":
		hv_anim = "uppercut"
		hv_vfx = "melee"
	return {
		"name": str(hv_info.get("name", "Attacco Pesante")),
		"anim": hv_anim,
		"dmg": float(hv_info.get("dmg", 15.5)),
		"reach": hv_reach,
		"dur": hv_dur,
		"dash": hv_dash,
		"kind": "heavy",
		"vfx_kind": hv_vfx,
		"effect": str(hv_info.get("effect", "")),
		"proj_count": 0,
	}


func _trigger_attack(is_heavy: bool) -> void:
	if _cooldown_timer > 0.0:
		return

	var move_info := _select_combo_move(is_heavy)
	_attack_dur = float(move_info.get("dur", 0.32))
	_attack_timer = _attack_dur
	_attack_anim_state = str(move_info.get("anim", "jab_l"))
	_cooldown_timer = 0.24 if not is_heavy else 0.36

	var forward := get_forward_dir()
	var dash_force := float(move_info.get("dash", 0.0))

	match active_char_id:
		"nastysean":
			# Fix anti-volo: solo scatto orizzontale, massimo 1 air-lunge senza boost verso l'alto.
			if is_on_floor():
				var horiz_impulse := minf(dash_force, 8.8)
				velocity.x += forward.x * horiz_impulse
				velocity.z += forward.z * horiz_impulse
			elif not _air_lunge_used:
				_air_lunge_used = true
				velocity.x = forward.x * 6.8
				velocity.z = forward.z * 6.8
			AudioManager.play_sfx("slam" if is_heavy else "switch")
		"sansqlv":
			velocity.x += forward.x * minf(dash_force * 0.65, 5.5)
			velocity.z += forward.z * minf(dash_force * 0.65, 5.5)
			AudioManager.play_sfx("slam")
			if is_instance_valid(_bone_spikes_node):
				_bone_spikes_node.visible = true
				_bone_spikes_timer = 0.55 if is_heavy else 0.40
		"aledez":
			if int(move_info.get("proj_count", 0)) > 0 or str(move_info.get("vfx_kind", "")) == "beam":
				AudioManager.play_sfx("plasma")
			else:
				AudioManager.play_sfx("slam" if is_heavy else "switch")
		"manuelito":
			AudioManager.play_sfx("occult")

	var origin := _compute_muzzle_origin(forward)
	_smash_nearby_props(origin, forward, is_heavy or active_char_id == "sansqlv")
	ability_used.emit(active_char_id, origin, forward)
	attack_performed.emit(active_char_id, move_info, origin, forward)


func _physics_process(delta: float) -> void:
	_anim_time += delta
	_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_manual_cam_timer = maxf(0.0, _manual_cam_timer - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_dash_window = maxf(0.0, _dash_window - delta)
	if _bone_spikes_timer > 0.0:
		_bone_spikes_timer -= delta
		if _bone_spikes_timer <= 0.0 and is_instance_valid(_bone_spikes_node):
			_bone_spikes_node.visible = false
	if _combo_window > 0.0:
		_combo_window -= delta
		if _combo_window <= 0.0:
			_light_step = 0

	if not movement_locked:
		var cam_rot := Input.get_axis("cam_right", "cam_left")
		if absf(cam_rot) > 0.05:
			_cam_yaw += cam_rot * delta * 2.25
			_manual_cam_timer = 1.6
		var deadzone := maxf(0.15, GameState.stick_deadzone)
		var joy_id := maxi(0, InputManager.last_joy_id) if has_node("/root/InputManager") else 0
		var joy_ry := Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_Y)
		if absf(joy_ry) > deadzone:
			_cam_pitch = clampf(_cam_pitch - joy_ry * delta * 1.6, -0.78, 0.12)
			_manual_cam_timer = 1.6

	var move_speed := _move_speed
	var jump_vel := _jump_vel

	var on_floor_now := is_on_floor()
	if on_floor_now:
		if not _was_on_floor:
			_landing_squash = 0.14
		_coyote_timer = COYOTE_TIME
		_air_lunge_used = false
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		velocity.y -= GRAVITY * delta
	_was_on_floor = on_floor_now

	var input_vec := Vector2.ZERO
	if not movement_locked:
		input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("jump") and _coyote_timer > 0.0:
			velocity.y = jump_vel
			_coyote_timer = 0.0
			_landing_squash = -0.10
			AudioManager.play_sfx("jump")

	var forward_cam := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw)).normalized()
	var right_cam := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw)).normalized()
	var wish_dir := right_cam * input_vec.x - forward_cam * input_vec.y
	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()
	_last_wish_dir = wish_dir

	var accel := 15.0 if on_floor_now else 6.0
	velocity.x = lerpf(velocity.x, wish_dir.x * move_speed, 1.0 - exp(-accel * delta))
	velocity.z = lerpf(velocity.z, wish_dir.z * move_speed, 1.0 - exp(-accel * delta))

	if wish_dir.length_squared() > 0.02:
		var target_yaw := atan2(-wish_dir.x, -wish_dir.z)
		_rig_container.rotation.y = lerp_angle(_rig_container.rotation.y, target_yaw, 1.0 - exp(-12.5 * delta))

		if GameState.auto_camera and _manual_cam_timer <= 0.0 and not _orbit_hold_cam and input_vec.y < 0.15:
			var angle_diff := absf(wrapf(target_yaw - _cam_yaw, -PI, PI))
			var follow_rate := lerpf(1.6, 3.8, clampf(angle_diff / 1.4, 0.0, 1.0))
			_cam_yaw = lerp_angle(_cam_yaw, target_yaw, 1.0 - exp(-follow_rate * delta))

	StepAssistHelper.apply(self)
	move_and_slide()

	# Spinta fisica su casse e barili RigidBody3D durante il movimento
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is RigidBody3D:
			var rb := collider as RigidBody3D
			var push_dir := -col.get_normal()
			push_dir.y = 0.08
			rb.apply_central_impulse(push_dir.normalized() * 14.0)

	_update_camera_transform(delta)

	_landing_squash = lerpf(_landing_squash, 0.0, 1.0 - exp(-12.0 * delta))
	var sy := clampf(1.0 - _landing_squash, 0.86, 1.12)
	var sxz := 1.0 / sqrt(sy)
	_rig_container.scale = Vector3(sxz, sy, sxz)

	if _active_rig:
		var horiz_speed := Vector2(velocity.x, velocity.z).length()
		if on_floor_now and horiz_speed > 0.05:
			_stride_phase += (horiz_speed * delta / CharacterModelBuilder.DEFAULT_STRIDE_LENGTH) * TAU
		var anim_state := "idle"
		var prog := 0.5
		if _attack_timer > 0.0:
			prog = 1.0 - (_attack_timer / maxf(0.01, _attack_dur))
			anim_state = _attack_anim_state
		elif not on_floor_now:
			anim_state = "jump"
		elif horiz_speed > 0.4:
			anim_state = "run"
		CharacterModelBuilder.animate_rig(_active_rig, anim_state, _anim_time, _idle_style, prog, delta, _stride_phase)
