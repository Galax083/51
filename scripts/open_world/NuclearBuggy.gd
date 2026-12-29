class_name NuclearBuggy
extends CharacterBody3D

## Veicolo off-road corazzato "Slug Interceptor" per l'hub 3D ~Nuovo Mondo~ (v0.6 unificata).
## Allineamento pitch/roll alla normale del pendio/rampe, sospensioni all'atterraggio,
## sterzata visiva ruote anteriori, camera dinamica raycast con FOV velocità,
## orbita manuale solo tramite cam_orbit_hold (MMB/Alt) o J/L, e speronamento distruttivo.

const MAX_SPEED := 28.0
const BOOST_SPEED := 42.0
const ACCEL := 24.0
const TURN_SPEED := 2.45
const GRAVITY := 22.0
const BASE_FOV := 66.0

var is_driven: bool = false
var movement_locked: bool = false
var _speed: float = 0.0
var _steer_vis: float = 0.0
var _air_time: float = 0.0
var _bounce_offset: float = 0.0
var _chassis: Node3D
var _wheels: Array[MeshInstance3D] = []
var _front_pivots: Array[Node3D] = []
var _camera: Camera3D
var _cam_world_pos: Vector3 = Vector3.ZERO
var _cam_yaw_offset: float = 0.0
var _cam_pitch_offset: float = 0.0
var _dragging_cam: bool = false
var _manual_cam_timer: float = 0.0
var _exhaust_mat: ShaderMaterial


func _ready() -> void:
	name = "NuclearBuggy"
	collision_layer = CollisionLayers.PLAYER_BODY
	collision_mask = CollisionLayers.PLAYER_BODY_MASK
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.45
	_build_model()


func set_driven(driven: bool) -> void:
	is_driven = driven
	if not driven:
		_dragging_cam = false
	if _camera:
		_camera.current = driven
		if driven:
			var back := transform.basis.z
			_cam_world_pos = global_position + back * 9.2 + Vector3(0, 4.4, 0)
			_camera.global_position = _cam_world_pos
	if driven:
		GameState.unlock_trophy("wasteland_driver")


func get_speed_kmh() -> int:
	return int(absf(_speed) * 3.6)


func _build_model() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.3, 1.4, 4.1)
	col.shape = bs
	col.position = Vector3(0, 0.95, 0)
	add_child(col)

	_chassis = Node3D.new()
	_chassis.name = "ChassisTilt"
	add_child(_chassis)

	var body_mesh := CharacterModelBuilder.instantiate_prop("buggy", Vector3.ONE)
	body_mesh.name = "SculptedBuggyBody"
	_chassis.add_child(body_mesh)

	var tire_mat := PbrMaterialFactory.make_material(
		Color("#121518"), "stone", 0.86, 0.05, Vector2(2.0, 2.0), Color("#66ff9e"), 0.12
	)
	_exhaust_mat = PbrMaterialFactory.make_material(
		Color("#39ff6d"), "metal", 0.12, 0.2, Vector2(1.0, 1.0), Color("#39ff6d"), 0.6, Color("#39ff6d"), 2.0
	)

	for ex in [-0.56, 0.56]:
		var th := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.13
		tm.bottom_radius = 0.13
		tm.height = 0.12
		th.mesh = tm
		th.material_override = _exhaust_mat
		th.position = Vector3(ex, 0.94, 2.06)
		th.rotation_degrees = Vector3(90, 0, 0)
		_chassis.add_child(th)

	var rim_mat := PbrMaterialFactory.make_material(
		Color("#8c969e"), "metal", 0.22, 0.92, Vector2(1.0, 1.0), Color("#ff8a2e"), 0.2
	)
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.52
	wheel_mesh.bottom_radius = 0.52
	wheel_mesh.height = 0.44
	wheel_mesh.radial_segments = 20
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 0.28
	rim_mesh.bottom_radius = 0.28
	rim_mesh.height = 0.48
	rim_mesh.radial_segments = 12
	var w_positions := [
		{"pos": Vector3(-1.18, 0.52, -1.26), "front": true},
		{"pos": Vector3(1.18, 0.52, -1.26), "front": true},
		{"pos": Vector3(-1.18, 0.52, 1.24), "front": false},
		{"pos": Vector3(1.18, 0.52, 1.24), "front": false},
	]
	for wd in w_positions:
		var piv := Node3D.new()
		piv.position = wd["pos"]
		_chassis.add_child(piv)
		if bool(wd["front"]):
			_front_pivots.append(piv)
		var w := MeshInstance3D.new()
		w.mesh = wheel_mesh
		w.material_override = tire_mat
		w.rotation_degrees = Vector3(0, 0, 90)
		piv.add_child(w)
		var rm := MeshInstance3D.new()
		rm.mesh = rim_mesh
		rm.material_override = rim_mat
		w.add_child(rm)
		_wheels.append(w)

	for hx in [-0.68, 0.68]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(hx, 0.96, -1.96)
		spot.light_color = Color("#fff0cc")
		spot.light_energy = 7.8
		spot.spot_range = 38.0
		spot.spot_angle = 38.0
		_chassis.add_child(spot)

	_camera = Camera3D.new()
	_camera.name = "BuggyChaseCamera"
	_camera.fov = BASE_FOV
	_camera.top_level = true
	_camera.far = 360.0
	add_child(_camera)


func _unhandled_input(event: InputEvent) -> void:
	if not is_driven or movement_locked:
		_dragging_cam = false
		return
	if event.is_action_pressed("cam_orbit_hold"):
		_dragging_cam = true
	elif event.is_action_released("cam_orbit_hold"):
		_dragging_cam = false
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_MIDDLE:
		_dragging_cam = (event as InputEventMouseButton).pressed
	elif event is InputEventMouseMotion and (_dragging_cam or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)):
		var mm := event as InputEventMouseMotion
		_cam_yaw_offset -= mm.relative.x * 0.0052
		_cam_pitch_offset = clampf(_cam_pitch_offset - mm.relative.y * 0.0040, -0.35, 0.45)
		_manual_cam_timer = 1.8


func _physics_process(delta: float) -> void:
	if movement_locked:
		_dragging_cam = false
		_speed = 0.0
		velocity = Vector3.ZERO
		return

	var on_floor := is_on_floor()
	if not on_floor:
		velocity.y -= GRAVITY * delta
		_air_time += delta
	elif _air_time > 0.25:
		_bounce_offset = -clampf(_air_time * 0.28, 0.08, 0.30)
		AudioManager.play_sfx("slam")
		_air_time = 0.0
	else:
		_air_time = 0.0

	_bounce_offset = lerpf(_bounce_offset, 0.0, minf(1.0, 10.0 * delta))
	_manual_cam_timer = maxf(0.0, _manual_cam_timer - delta)

	var throttle := 0.0
	var steer := 0.0
	var boosting := false
	if is_driven:
		throttle = Input.get_axis("move_back", "move_forward")
		steer = Input.get_axis("move_right", "move_left")
		boosting = Input.is_action_pressed("dash_step") and throttle > 0.1
		var cam_rot := Input.get_axis("cam_right", "cam_left")
		if absf(cam_rot) > 0.05:
			_cam_yaw_offset += cam_rot * delta * 2.1
			_manual_cam_timer = 1.5
		var deadzone := maxf(0.15, GameState.stick_deadzone)
		var joy_id := maxi(0, InputManager.last_joy_id) if has_node("/root/InputManager") else 0
		var joy_ry := Input.get_joy_axis(joy_id, JOY_AXIS_RIGHT_Y)
		if absf(joy_ry) > deadzone:
			_cam_pitch_offset = clampf(_cam_pitch_offset - joy_ry * delta * 1.4, -0.35, 0.45)
			_manual_cam_timer = 1.5

	if GameState.auto_camera and _manual_cam_timer <= 0.0 and not _dragging_cam:
		_cam_yaw_offset = lerp_angle(_cam_yaw_offset, 0.0, 1.0 - exp(-2.8 * delta))
		_cam_pitch_offset = lerpf(_cam_pitch_offset, 0.0, 1.0 - exp(-2.8 * delta))

	var target_max := BOOST_SPEED if boosting else MAX_SPEED
	if absf(throttle) > 0.05:
		_speed = clampf(_speed + throttle * (ACCEL * (1.45 if boosting else 1.0)) * delta, -12.0, target_max)
	else:
		_speed = lerpf(_speed, 0.0, minf(1.0, 2.8 * delta))

	if _exhaust_mat:
		_exhaust_mat.set_shader_parameter("emission_energy", 5.4 if boosting else (2.8 if absf(_speed) > 1.0 else 1.2))

	if absf(_speed) > 0.4:
		var sign_dir := 1.0 if _speed >= 0.0 else -1.0
		rotation.y += steer * TURN_SPEED * sign_dir * clampf(absf(_speed) / 8.0, 0.25, 1.0) * delta

	var fwd := -transform.basis.z
	velocity.x = fwd.x * _speed
	velocity.z = fwd.z * _speed
	move_and_slide()

	# Speronamento casse, barili esplosivi e barricate
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is RigidBody3D:
			var rb := collider as RigidBody3D
			var imp_dir := (fwd + Vector3(0, 0.28, 0)).normalized()
			var imp_mag := maxf(80.0, absf(_speed) * 28.0)
			if rb.has_method("take_impact"):
				rb.call("take_impact", absf(_speed), imp_dir * imp_mag)
			else:
				rb.apply_central_impulse(imp_dir * imp_mag)
				if rb.has_meta("explosive") and absf(_speed) > 11.0 and rb.has_method("trigger_explode"):
					rb.call("trigger_explode")

	# Allineamento pitch/roll del telaio alla normale del pendio o rampa
	if _chassis:
		var target_up := Vector3.UP
		if on_floor:
			target_up = get_floor_normal().normalized()
		var local_up := (global_transform.basis.inverse() * target_up).normalized()
		var target_pitch := clampf(asin(clampf(local_up.z, -0.6, 0.6)), -0.52, 0.52)
		var target_roll := clampf(asin(clampf(-local_up.x, -0.6, 0.6)), -0.45, 0.45)
		_chassis.rotation.x = lerp_angle(_chassis.rotation.x, target_pitch, minf(1.0, 9.0 * delta))
		_chassis.rotation.z = lerp_angle(_chassis.rotation.z, target_roll, minf(1.0, 9.0 * delta))
		_chassis.position.y = _bounce_offset

	_steer_vis = lerpf(_steer_vis, steer * 0.42, minf(1.0, 10.0 * delta))
	for fp in _front_pivots:
		fp.rotation.y = _steer_vis
	for w in _wheels:
		w.rotation.x -= _speed * delta * 1.4

	if _camera and is_driven:
		var cam_yaw := rotation.y + _cam_yaw_offset
		var back_dir := Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
		var dist := 9.2 + clampf(absf(_speed) * 0.08, 0.0, 2.2)
		var base_pitch := 0.42
		var pitch_angle := clampf(base_pitch - _cam_pitch_offset, 0.12, 0.88)
		var horiz_dist := dist * (cos(pitch_angle) / cos(base_pitch))
		var height_offset := 4.1 + (sin(pitch_angle) - sin(base_pitch)) * dist
		var desired := global_position + back_dir * horiz_dist + Vector3(0.0, height_offset, 0.0)
		var world := get_world_3d()
		if world != null and world.direct_space_state != null:
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.8, 0), desired)
			q.exclude = [get_rid()]
			var hit := world.direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				desired = hit["position"] - back_dir * 0.5
		desired.y = maxf(desired.y, global_position.y + 1.8)
		_cam_world_pos = _cam_world_pos.lerp(desired, 1.0 - exp(-6.8 * delta))
		_camera.global_position = _cam_world_pos
		var look_t := global_position + fwd * 3.5 + Vector3(0, 1.35, 0)
		if _camera.global_position.distance_to(look_t) > 0.2:
			_camera.look_at(look_t, Vector3.UP)
		_camera.fov = lerpf(
			_camera.fov,
			BASE_FOV + (12.0 if boosting else clampf(absf(_speed) * 0.25, 0.0, 8.0)),
			1.0 - exp(-5.5 * delta)
		)
