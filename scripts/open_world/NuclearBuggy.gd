class_name NuclearBuggy
extends CharacterBody3D

## Veicolo off-road corazzato "Slug Interceptor" per l'hub 3D ~Nuovo Mondo~.
## Fisica arcade fluida, fari SpotLight3D volumetrici, nitro boost [Shift],
## ruote rotanti e camera di inseguimento dedicata.

const MAX_SPEED := 26.0
const BOOST_SPEED := 38.0
const ACCEL := 22.0
const TURN_SPEED := 2.4
const GRAVITY := 22.0

var is_driven: bool = false
var _speed: float = 0.0
var _wheels: Array[MeshInstance3D] = []
var _cam_pivot: Node3D
var _camera: Camera3D
var _exhaust_mat: StandardMaterial3D

func _ready() -> void:
	name = "NuclearBuggy"
	_build_model()

func set_driven(driven: bool) -> void:
	is_driven = driven
	if _camera:
		_camera.current = driven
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

	var chassis_mat := CharacterModelBuilder.make_pbr_mat(Color("#2a312d"), 0.36, 0.72, true)
	var accent_mat := CharacterModelBuilder.make_pbr_mat(Color("#ff7b1c"), 0.32, 0.35, true, Color("#ff7b1c"), 0.45)
	var tire_mat := CharacterModelBuilder.make_pbr_mat(Color("#121416"), 0.86, 0.05, true)
	var glass_mat := CharacterModelBuilder.make_pbr_mat(Color("#0e1f1c"), 0.08, 0.85, false, Color("#39ff6d"), 0.85)
	_exhaust_mat = CharacterModelBuilder.make_pbr_mat(Color("#39ff6d"), 0.1, 0.0, false, Color("#39ff6d"), 1.6)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.1, 0.72, 3.8)
	body.mesh = bm
	body.material_override = chassis_mat
	body.position = Vector3(0, 0.82, 0)
	add_child(body)

	var hood := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.8, 0.32, 1.35)
	hood.mesh = hm
	hood.material_override = accent_mat
	hood.position = Vector3(0, 1.24, -1.05)
	add_child(hood)

	var cab := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.78, 0.78, 1.55)
	cab.mesh = cm
	cab.material_override = glass_mat
	cab.position = Vector3(0, 1.48, 0.18)
	add_child(cab)

	# Roll-bar / Spoiler posteriore
	var spoiler := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(2.15, 0.12, 0.48)
	spoiler.mesh = sm
	spoiler.material_override = accent_mat
	spoiler.position = Vector3(0, 1.68, 1.62)
	add_child(spoiler)

	# Scarico turbo luminoso
	for ex in [-0.55, 0.55]:
		var th := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.16
		tm.bottom_radius = 0.16
		tm.height = 0.36
		th.mesh = tm
		th.material_override = _exhaust_mat
		th.position = Vector3(ex, 0.72, 1.98)
		th.rotation_degrees = Vector3(90, 0, 0)
		add_child(th)

	# 4 ruote tassellate
	var wheel_mesh := CylinderMesh.new()
	wheel_mesh.top_radius = 0.52
	wheel_mesh.bottom_radius = 0.52
	wheel_mesh.height = 0.42
	wheel_mesh.radial_segments = 18
	for wp in [Vector3(-1.18, 0.52, -1.28), Vector3(1.18, 0.52, -1.28), Vector3(-1.18, 0.52, 1.28), Vector3(1.18, 0.52, 1.28)]:
		var w := MeshInstance3D.new()
		w.mesh = wheel_mesh
		w.material_override = tire_mat
		w.position = wp
		w.rotation_degrees = Vector3(0, 0, 90)
		add_child(w)
		_wheels.append(w)

	# Doppio faro SpotLight3D volumetrico
	for hx in [-0.68, 0.68]:
		var spot := SpotLight3D.new()
		spot.position = Vector3(hx, 0.96, -1.96)
		spot.light_color = Color("#fff0cc")
		spot.light_energy = 7.5
		spot.spot_range = 36.0
		spot.spot_angle = 38.0
		add_child(spot)

	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0, 2.6, 0)
	add_child(_cam_pivot)
	_camera = Camera3D.new()
	_camera.fov = 66.0
	_camera.position = Vector3(0, 2.8, 8.8)
	_camera.rotation_degrees = Vector3(-17.0, 0.0, 0.0)
	_cam_pivot.add_child(_camera)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var throttle := 0.0
	var steer := 0.0
	var boosting := false
	if is_driven:
		throttle = Input.get_axis("move_back", "move_forward")
		steer = Input.get_axis("move_right", "move_left")
		boosting = Input.is_action_pressed("block") and throttle > 0.1

	var target_max := BOOST_SPEED if boosting else MAX_SPEED
	if absf(throttle) > 0.05:
		_speed = clampf(_speed + throttle * (ACCEL * (1.45 if boosting else 1.0)) * delta, -12.0, target_max)
	else:
		_speed = lerpf(_speed, 0.0, minf(1.0, 2.8 * delta))

	if _exhaust_mat:
		_exhaust_mat.emission_energy_multiplier = 4.6 if boosting else (2.4 if absf(_speed) > 1.0 else 1.0)

	if absf(_speed) > 0.4:
		var sign_dir := 1.0 if _speed >= 0.0 else -1.0
		rotation.y += steer * TURN_SPEED * sign_dir * clampf(absf(_speed) / 8.0, 0.25, 1.0) * delta

	var fwd := -transform.basis.z
	velocity.x = fwd.x * _speed
	velocity.z = fwd.z * _speed
	move_and_slide()

	# Limite valle innevata
	global_position.x = clampf(global_position.x, -82.0, 82.0)
	global_position.z = clampf(global_position.z, -82.0, 82.0)

	for w in _wheels:
		w.rotation.x -= _speed * delta * 1.4
	if _camera and is_driven:
		_camera.look_at(global_position + Vector3(0, 1.6, 0), Vector3.UP)
