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
var _exhaust_mat: ShaderMaterial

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

	var body_mesh := CharacterModelBuilder.instantiate_prop("buggy", Vector3.ONE)
	body_mesh.name = "SculptedBuggyBody"
	add_child(body_mesh)

	var tire_mat := PbrMaterialFactory.make_material(Color("#121518"), "stone", 0.86, 0.05, Vector2(2.0, 2.0), Color("#66ff9e"), 0.12)
	_exhaust_mat = PbrMaterialFactory.make_material(Color("#39ff6d"), "metal", 0.12, 0.2, Vector2(1.0, 1.0), Color("#39ff6d"), 0.6, Color("#39ff6d"), 2.0)

	# Scarico turbo luminoso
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
		add_child(th)

	# 4 ruote tassellate con cerchi metallici
	var rim_mat := PbrMaterialFactory.make_material(Color("#8c969e"), "metal", 0.22, 0.92, Vector2(1.0, 1.0), Color("#ff8a2e"), 0.2)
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
	for wp in [Vector3(-1.18, 0.52, -1.26), Vector3(1.18, 0.52, -1.26), Vector3(-1.18, 0.52, 1.24), Vector3(1.18, 0.52, 1.24)]:
		var w := MeshInstance3D.new()
		w.mesh = wheel_mesh
		w.material_override = tire_mat
		w.position = wp
		w.rotation_degrees = Vector3(0, 0, 90)
		add_child(w)
		var rm := MeshInstance3D.new()
		rm.mesh = rim_mesh
		rm.material_override = rim_mat
		w.add_child(rm)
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
		_exhaust_mat.set_shader_parameter("emission_energy", 4.8 if boosting else (2.6 if absf(_speed) > 1.0 else 1.2))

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
