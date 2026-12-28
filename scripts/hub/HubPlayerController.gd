class_name HubPlayerController
extends CharacterBody3D

## Controller esplorativo in terza persona per SlugBunkerHub (`Alpha 0.2`).
## Isolato da FighterActor.gd per preservare il Combat Core.
## Locomozione camera-relative esclusiva via `velocity` + `move_and_slide()`.

signal anim_state_changed(new_state: String)

const DEFAULT_FIGHTER_ID: String = "nastysean"
const WALK_SPEED: float = 4.6
const RUN_SPEED: float = 7.8
const ACCEL_GROUND: float = 16.0
const DECEL_GROUND: float = 18.0
const TURN_SPEED: float = 11.5
const GRAVITY: float = 24.0

const CAM_DEFAULT_LEN: float = 4.6
const CAM_FOCUS_LEN: float = 3.15
const CAM_PIVOT_HEIGHT: float = 1.48
const CAM_LOOK_HEIGHT: float = 1.15
const CAM_MIN_Y: float = 0.45
const CAM_MIN_PITCH: float = -0.72
const CAM_MAX_PITCH: float = 0.22
const CAM_DEFAULT_PITCH: float = -0.24
const CAM_MOUSE_SENS: float = 0.0028
const CAM_STICK_SENS: float = 2.15
const CAM_ZOOM_SPEED: float = 6.5
const CAM_FOLLOW_SPEED: float = 12.0
const CAM_LOOK_SPEED: float = 16.0
const CAM_AUTO_ALIGN_SPEED: float = 1.85
const CAM_MANUAL_HOLD_SEC: float = 1.6

var active_fighter_id: String = DEFAULT_FIGHTER_ID
var movement_locked: bool = false
var focus_zoom_active: bool = false
var current_anim_state: String = "idle"

var _rig: Node3D = null
var _model_pivot: Node3D = null
var _cam_pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _camera: Camera3D = null
var _cam_yaw: float = 0.0
var _cam_pitch: float = CAM_DEFAULT_PITCH
var _cam_pivot_pos: Vector3 = Vector3(0.0, CAM_PIVOT_HEIGHT, 0.0)
var _cam_look_pos: Vector3 = Vector3(0.0, CAM_LOOK_HEIGHT, 0.0)
var _manual_cam_timer: float = 0.0
var _cam_initialized: bool = false
var _anim_time: float = 0.0
var _idle_style: String = "boxer"
var _mouse_captured: bool = false


func _ready() -> void:
	collision_layer = CollisionLayers.PLAYER_BODY
	collision_mask = CollisionLayers.WORLD | CollisionLayers.ARENA_WALL
	floor_max_angle = 0.785398  # 45°
	_ensure_collider()
	_ensure_model_pivot()
	_ensure_camera_rig()
	load_active_fighter_mesh()


func _ensure_collider() -> void:
	var existing: CollisionShape3D = get_node_or_null("BodyCollision") as CollisionShape3D
	if existing != null:
		return
	var col := CollisionShape3D.new()
	col.name = "BodyCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	add_child(col)


func _ensure_model_pivot() -> void:
	_model_pivot = get_node_or_null("ModelPivot") as Node3D
	if _model_pivot != null:
		return
	_model_pivot = Node3D.new()
	_model_pivot.name = "ModelPivot"
	add_child(_model_pivot)


func _ensure_camera_rig() -> void:
	# Rig ancorato al nodo root CharacterBody3D (mai a ModelPivot / ActiveFighterMesh).
	_cam_pivot = get_node_or_null("CameraPivot") as Node3D
	if _cam_pivot == null:
		_cam_pivot = Node3D.new()
		_cam_pivot.name = "CameraPivot"
		add_child(_cam_pivot)
	_cam_pivot.top_level = true

	_spring_arm = _cam_pivot.get_node_or_null("SpringArm3D") as SpringArm3D
	if _spring_arm == null:
		_spring_arm = SpringArm3D.new()
		_spring_arm.name = "SpringArm3D"
		_cam_pivot.add_child(_spring_arm)
	_spring_arm.collision_mask = CollisionLayers.WORLD | CollisionLayers.ARENA_WALL
	if _spring_arm.shape == null:
		var sp := SphereShape3D.new()
		sp.radius = 0.24
		_spring_arm.shape = sp
	_spring_arm.margin = 0.22
	_spring_arm.spring_length = CAM_DEFAULT_LEN
	_spring_arm.add_excluded_object(get_rid())

	_camera = _spring_arm.get_node_or_null("Camera3D") as Camera3D
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "Camera3D"
		_camera.fov = 62.0
		_camera.near = 0.1
		_camera.far = 260.0
		_spring_arm.add_child(_camera)

	_snap_camera_to_player()
	_camera.current = true


func _snap_camera_to_player() -> void:
	_cam_pivot_pos = Vector3(
		global_position.x, maxf(CAM_MIN_Y + 0.35, global_position.y + CAM_PIVOT_HEIGHT), global_position.z
	)
	_cam_look_pos = global_position + Vector3(0.0, CAM_LOOK_HEIGHT, 0.0)
	_cam_initialized = true
	if _cam_pivot != null and is_instance_valid(_cam_pivot):
		_cam_pivot.global_position = _cam_pivot_pos
		var safe_pitch: float = _compute_safe_pitch(
			_cam_pitch, _cam_pivot_pos.y, _spring_arm.spring_length if _spring_arm != null else CAM_DEFAULT_LEN
		)
		_cam_pivot.rotation = Vector3(safe_pitch, _cam_yaw, 0.0)
	if _spring_arm != null and is_instance_valid(_spring_arm):
		_spring_arm.spring_length = CAM_FOCUS_LEN if focus_zoom_active else CAM_DEFAULT_LEN
	if _camera != null and is_instance_valid(_camera):
		if _camera.position.length_squared() < 0.01:
			_camera.position = Vector3(0.0, 0.0, _spring_arm.spring_length if _spring_arm != null else CAM_DEFAULT_LEN)
		_aim_camera_at(_cam_look_pos)


func _compute_safe_pitch(desired_pitch: float, pivot_y: float, arm_len: float) -> float:
	var max_safe: float = asin(clampf((pivot_y - CAM_MIN_Y) / maxf(0.25, arm_len), -0.92, 0.92))
	return clampf(desired_pitch, CAM_MIN_PITCH, minf(CAM_MAX_PITCH, max_safe))


func _aim_camera_at(target: Vector3) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	var cam_pos: Vector3 = _camera.global_position
	var delta_vec: Vector3 = target - cam_pos
	if delta_vec.length_squared() > 0.09:
		_camera.look_at(target, Vector3.UP)


func ensure_camera_active() -> void:
	if _camera == null or not is_instance_valid(_camera):
		_ensure_camera_rig()
		return
	if _spring_arm != null and is_instance_valid(_spring_arm):
		_spring_arm.collision_mask = CollisionLayers.WORLD | CollisionLayers.ARENA_WALL
		_spring_arm.add_excluded_object(get_rid())
	if not _cam_initialized:
		_snap_camera_to_player()
	else:
		_apply_camera_transform()
	_camera.current = true


func exclude_camera_object(object_rid: RID) -> void:
	if _spring_arm != null and is_instance_valid(_spring_arm) and object_rid.is_valid():
		_spring_arm.add_excluded_object(object_rid)


func _apply_camera_transform() -> void:
	if _cam_pivot == null or not is_instance_valid(_cam_pivot):
		return
	var arm_len: float = (
		_spring_arm.spring_length if (_spring_arm != null and is_instance_valid(_spring_arm)) else CAM_DEFAULT_LEN
	)
	var safe_pitch: float = _compute_safe_pitch(_cam_pitch, _cam_pivot_pos.y, arm_len)
	_cam_pivot.global_position = _cam_pivot_pos
	_cam_pivot.rotation = Vector3(safe_pitch, _cam_yaw, 0.0)
	_aim_camera_at(_cam_look_pos)


func load_active_fighter_mesh(requested_id: String = "") -> void:
	var target_id: String = requested_id.strip_edges().to_lower()
	var form_id: String = ""
	if target_id.is_empty() and has_node("/root/GameState"):
		target_id = str(GameState.hub_fighter_id).strip_edges().to_lower()
	if target_id.is_empty() and has_node("/root/GameState"):
		var pm: Variant = GameState.pending_match
		if pm is Dictionary:
			target_id = str((pm as Dictionary).get("player_id", DEFAULT_FIGHTER_ID)).strip_edges().to_lower()
			form_id = str((pm as Dictionary).get("form_id", "")).strip_edges().to_lower()
	if target_id.is_empty():
		target_id = DEFAULT_FIGHTER_ID

	if _rig != null and is_instance_valid(_rig) and active_fighter_id == target_id and form_id.is_empty():
		return

	var new_rig: Node3D = CharacterModelBuilder.build_character(target_id, form_id)
	if new_rig == null and target_id != DEFAULT_FIGHTER_ID:
		target_id = DEFAULT_FIGHTER_ID
		new_rig = CharacterModelBuilder.build_character(DEFAULT_FIGHTER_ID, "")
	if new_rig == null:
		return

	if _rig != null and is_instance_valid(_rig):
		if _rig.get_parent() == _model_pivot:
			_model_pivot.remove_child(_rig)
		_rig.queue_free()
	_rig = new_rig
	_rig.name = "ActiveFighterMesh"
	active_fighter_id = target_id
	_idle_style = _resolve_idle_style(target_id)
	_model_pivot.add_child(_rig)
	CharacterModelBuilder.animate_rig(_rig, "idle", 0.0, _idle_style, 0.5, 0.016)


func _resolve_idle_style(fighter_id: String) -> String:
	match fighter_id:
		"manuelito":
			return "occult"
		"aledez":
			return "gunner"
		"dazz":
			return "wild"
		_:
			return "boxer"


func get_camera() -> Camera3D:
	return _camera


func get_spring_arm() -> SpringArm3D:
	return _spring_arm


func set_movement_locked(locked: bool) -> void:
	movement_locked = locked
	if locked:
		velocity.x = 0.0
		velocity.z = 0.0
		_set_anim_state("idle")


func set_focus_zoom(active: bool) -> void:
	focus_zoom_active = active


func set_mouse_capture(captured: bool) -> void:
	_mouse_captured = captured
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func teleport_to_anchor(target_pos: Vector3, yaw_rad: float = 0.0) -> void:
	# Chiamata solo su evento UI (Quick Menu), mai dentro _physics_process.
	global_position = target_pos
	velocity = Vector3.ZERO
	_cam_yaw = yaw_rad
	_manual_cam_timer = 0.0
	if _model_pivot != null:
		_model_pivot.rotation.y = yaw_rad
	_snap_camera_to_player()


func _unhandled_input(event: InputEvent) -> void:
	if movement_locked:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if (
			_mouse_captured
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
		):
			var sens: float = CAM_MOUSE_SENS * _get_camera_sensitivity_mult()
			_cam_yaw -= mm.relative.x * sens
			_cam_pitch = clampf(_cam_pitch - mm.relative.y * sens, CAM_MIN_PITCH, CAM_MAX_PITCH)
			_manual_cam_timer = CAM_MANUAL_HOLD_SEC


func _get_camera_sensitivity_mult() -> float:
	if has_node("/root/InputManager"):
		var dz: float = float(GameState.stick_deadzone)
		return clampf(1.25 - dz * 0.5, 0.75, 1.35)
	return 1.0


func _is_run_pressed() -> bool:
	if Input.is_action_pressed("dash_step"):
		return true
	if Input.is_key_pressed(KEY_SHIFT):
		return true
	var rt_val: float = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	if rt_val > 0.35:
		return true
	return false


func _physics_process(delta: float) -> void:
	_update_camera_stick(delta)

	var move_input: Vector2 = Vector2.ZERO
	if not movement_locked:
		move_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	var wish_dir: Vector3 = Vector3.ZERO
	if move_input.length_squared() > 0.0025:
		var basis_cam: Basis = Basis(Vector3.UP, _cam_yaw)
		var cam_forward: Vector3 = -basis_cam.z
		cam_forward.y = 0.0
		cam_forward = cam_forward.normalized()
		var cam_right: Vector3 = basis_cam.x
		cam_right.y = 0.0
		cam_right = cam_right.normalized()
		wish_dir = (cam_right * move_input.x - cam_forward * move_input.y).normalized()

	var running: bool = wish_dir.length_squared() > 0.01 and _is_run_pressed()
	var target_speed: float = RUN_SPEED if running else WALK_SPEED
	var target_vx: float = wish_dir.x * target_speed
	var target_vz: float = wish_dir.z * target_speed
	var blend_rate: float = ACCEL_GROUND if wish_dir.length_squared() > 0.01 else DECEL_GROUND

	velocity.x = lerpf(velocity.x, target_vx, 1.0 - exp(-blend_rate * delta))
	velocity.z = lerpf(velocity.z, target_vz, 1.0 - exp(-blend_rate * delta))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	move_and_slide()

	# Auto-allineamento fluido lungo lo spostamento laterale quando non c'è input camera manuale.
	if _manual_cam_timer > 0.0:
		_manual_cam_timer = maxf(0.0, _manual_cam_timer - delta)
	elif not movement_locked and wish_dir.length_squared() > 0.01 and move_input.y < 0.45 and absf(move_input.x) > 0.15:
		var move_yaw: float = atan2(-wish_dir.x, -wish_dir.z)
		var align_alpha: float = clampf(absf(move_input.x), 0.0, 1.0) * (1.0 - exp(-CAM_AUTO_ALIGN_SPEED * delta))
		_cam_yaw = lerp_angle(_cam_yaw, move_yaw, align_alpha)

	_update_camera_rig(delta)

	# Rotazione progressiva del modello lungo la direzione di marcia
	var horiz_speed_sq: float = velocity.x * velocity.x + velocity.z * velocity.z
	if horiz_speed_sq > 0.04 and _model_pivot != null:
		var target_yaw: float = atan2(-velocity.x, -velocity.z)
		_model_pivot.rotation.y = lerp_angle(_model_pivot.rotation.y, target_yaw, 1.0 - exp(-TURN_SPEED * delta))

	# Macchina a stati d'animazione pulita (idle / walk / run)
	if horiz_speed_sq > 28.0:
		_set_anim_state("run")
	elif horiz_speed_sq > 0.25:
		_set_anim_state("walk")
	else:
		_set_anim_state("idle")

	_anim_time += delta
	if _rig != null and is_instance_valid(_rig):
		var rig_state: String = "idle"
		var anim_speed_scale: float = 1.0
		if current_anim_state == "run":
			rig_state = "run"
			anim_speed_scale = 1.15
		elif current_anim_state == "walk":
			rig_state = "run"
			anim_speed_scale = 0.62
		CharacterModelBuilder.animate_rig(_rig, rig_state, _anim_time * anim_speed_scale, _idle_style, 0.5, delta)


func _update_camera_stick(delta: float) -> void:
	if movement_locked:
		return
	var rx: float = 0.0
	var ry: float = 0.0
	if Input.is_action_pressed("cam_left"):
		rx -= 1.0
	if Input.is_action_pressed("cam_right"):
		rx += 1.0
	var deadzone: float = maxf(0.15, GameState.stick_deadzone)
	var joy_rx: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var joy_ry: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(joy_rx) > deadzone:
		rx += joy_rx
	if absf(joy_ry) > deadzone:
		ry = joy_ry
	var sens: float = CAM_STICK_SENS * _get_camera_sensitivity_mult()
	var moved: bool = false
	if absf(rx) > 0.01:
		_cam_yaw -= rx * sens * delta
		moved = true
	if absf(ry) > 0.01:
		_cam_pitch = clampf(_cam_pitch - ry * sens * 0.72 * delta, CAM_MIN_PITCH, CAM_MAX_PITCH)
		moved = true
	if moved:
		_manual_cam_timer = CAM_MANUAL_HOLD_SEC


func _update_camera_rig(delta: float) -> void:
	if not _cam_initialized:
		_snap_camera_to_player()
		return
	var target_pivot := Vector3(
		global_position.x, maxf(CAM_MIN_Y + 0.35, global_position.y + CAM_PIVOT_HEIGHT), global_position.z
	)
	var target_look := global_position + Vector3(0.0, CAM_LOOK_HEIGHT, 0.0)
	var follow_alpha: float = 1.0 - exp(-CAM_FOLLOW_SPEED * delta)
	var look_alpha: float = 1.0 - exp(-CAM_LOOK_SPEED * delta)
	_cam_pivot_pos = _cam_pivot_pos.lerp(target_pivot, follow_alpha)
	_cam_pivot_pos.y = maxf(CAM_MIN_Y + 0.35, _cam_pivot_pos.y)
	_cam_look_pos = _cam_look_pos.lerp(target_look, look_alpha)

	if _spring_arm != null and is_instance_valid(_spring_arm):
		var target_len: float = CAM_FOCUS_LEN if focus_zoom_active else CAM_DEFAULT_LEN
		var zoom_alpha: float = 1.0 - exp(-CAM_ZOOM_SPEED * delta)
		_spring_arm.spring_length = lerpf(_spring_arm.spring_length, target_len, zoom_alpha)

	_apply_camera_transform()


func _set_anim_state(next_state: String) -> void:
	if current_anim_state == next_state:
		return
	current_anim_state = next_state
	anim_state_changed.emit(next_state)
