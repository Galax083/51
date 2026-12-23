class_name PlayerController
extends CharacterBody3D

## Controller 3D di terza persona per gli Slaughter-boy nel Prologo Bunker Slug.
## Gestisce movimento camera-relativo, salto con coyote time, camera orbitale (J/L o tasto destro),
## Tag-Switch (1-4 / Q) e abilità caratteristiche con integrazione ResourceMeterHook.

signal character_switched(char_id: String)
signal ability_used(char_id: String, origin: Vector3, forward: Vector3)

const GRAVITY := 22.0
const COYOTE_TIME := 0.14
const CAMERA_DISTANCE := 6.6
const CAMERA_HEIGHT := 2.9

var active_char_id: String = "nastysean"
var movement_locked: bool = false
var resource_meter: ResourceMeterHook = ResourceMeterHook.new()

var _rig_container: Node3D
var _active_rig: Node3D
var _cam_pivot: Node3D
var _camera: Camera3D
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.24
var _coyote_timer: float = 0.0
var _attack_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _anim_time: float = 0.0
var _dragging_cam: bool = false

func _ready() -> void:
	name = "Player"
	_setup_collision_and_camera()
	switch_character("nastysean", true)

func _setup_collision_and_camera() -> void:
	var col := CollisionShape3D.new()
	col.name = "BodyCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0, 0.85, 0)
	add_child(col)

	_rig_container = Node3D.new()
	_rig_container.name = "RigContainer"
	add_child(_rig_container)

	_cam_pivot = Node3D.new()
	_cam_pivot.name = "CameraPivot"
	_cam_pivot.position = Vector3(0, 1.4, 0)
	add_child(_cam_pivot)

	_camera = Camera3D.new()
	_camera.name = "PlayerCamera"
	_camera.fov = 58.0
	_camera.current = true
	_cam_pivot.add_child(_camera)
	_update_camera_transform()

func _update_camera_transform() -> void:
	var hor := cos(_cam_pitch) * CAMERA_DISTANCE
	var ver := sin(-_cam_pitch) * CAMERA_DISTANCE + CAMERA_HEIGHT * 0.45
	_camera.position = Vector3(sin(_cam_yaw) * hor, ver, cos(_cam_yaw) * hor)
	_camera.look_at(_cam_pivot.global_position + Vector3(0, 0.25, 0), Vector3.UP)

func switch_character(char_id: String, silent: bool = false) -> void:
	if not GameDatabase.PLAYABLE_PROLOGUE_IDS.has(char_id):
		return
	active_char_id = char_id
	for c in _rig_container.get_children():
		c.queue_free()
	_active_rig = CharacterModelBuilder.build_character(char_id)
	_rig_container.add_child(_active_rig)
	if not silent:
		AudioManager.play_sfx("switch")
	character_switched.emit(char_id)

func cycle_character() -> void:
	var ids := GameDatabase.PLAYABLE_PROLOGUE_IDS
	var idx := ids.find(active_char_id)
	var next_id := ids[(idx + 1) % ids.size()]
	switch_character(next_id)

func get_forward_dir() -> Vector3:
	return (-_rig_container.global_transform.basis.z).normalized()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_cam = mb.pressed
	elif event is InputEventMouseMotion and _dragging_cam and not movement_locked:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.006
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.004, -0.65, 0.08)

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
	elif event.is_action_pressed("ability"):
		_trigger_ability()

func _trigger_ability() -> void:
	if _cooldown_timer > 0.0:
		return
	if not resource_meter.consume(0.0, "ability"):
		return
	_attack_timer = 0.28
	_cooldown_timer = 0.42

	var forward := get_forward_dir()
	match active_char_id:
		"nastysean":
			velocity.x += forward.x * 11.0
			velocity.z += forward.z * 11.0
			if not is_on_floor():
				velocity.y = maxf(velocity.y, 6.2)
			else:
				velocity.y = 5.4
			AudioManager.play_sfx("jump")
		"sansqlv":
			AudioManager.play_sfx("slam")
			var spikes := _active_rig.get_node_or_null("BodyPivot/BoneSpikes") as Node3D if _active_rig else null
			if spikes:
				spikes.visible = true
				get_tree().create_timer(0.45).timeout.connect(func():
					if is_instance_valid(spikes):
						spikes.visible = false
				)
		"aledez":
			AudioManager.play_sfx("plasma")
		"manuelito":
			AudioManager.play_sfx("occult")

	ability_used.emit(active_char_id, global_position + Vector3(0, 1.0, 0), forward)

func _physics_process(delta: float) -> void:
	_anim_time += delta
	_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	_attack_timer = maxf(0.0, _attack_timer - delta)

	if not movement_locked:
		var cam_rot := Input.get_axis("cam_right", "cam_left")
		_cam_yaw += cam_rot * delta * 2.1

	_update_camera_transform()

	var ch := GameDatabase.get_character(active_char_id)
	var move_speed := float(ch.get("move_speed", 6.4))
	var jump_vel := float(ch.get("jump_velocity", 9.4))

	if is_on_floor():
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		velocity.y -= GRAVITY * delta

	var input_vec := Vector2.ZERO
	if not movement_locked:
		input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("jump") and _coyote_timer > 0.0:
			velocity.y = jump_vel
			_coyote_timer = 0.0
			AudioManager.play_sfx("jump")

	var forward_cam := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw)).normalized()
	var right_cam := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw)).normalized()
	var wish_dir := (right_cam * input_vec.x - forward_cam * input_vec.y).normalized()

	var accel := 14.0 if is_on_floor() else 6.0
	velocity.x = lerpf(velocity.x, wish_dir.x * move_speed, minf(1.0, accel * delta))
	velocity.z = lerpf(velocity.z, wish_dir.z * move_speed, minf(1.0, accel * delta))

	if wish_dir.length_squared() > 0.02:
		var target_yaw := atan2(-wish_dir.x, -wish_dir.z)
		_rig_container.rotation.y = lerp_angle(_rig_container.rotation.y, target_yaw, minf(1.0, 12.0 * delta))

	move_and_slide()

	if _active_rig:
		var anim_state := "idle"
		if _attack_timer > 0.0:
			anim_state = "attack"
		elif not is_on_floor():
			anim_state = "jump"
		elif Vector2(velocity.x, velocity.z).length() > 0.4:
			anim_state = "run"
		CharacterModelBuilder.animate_rig(_active_rig, anim_state, _anim_time)
