class_name ArenaCameraController
extends Node3D

## Controller dedicato per la Dynamic Fighting Camera delle Arene (`Alpha 0.6.8`).
## Gestisce Scontro Diretto, Antico Torneo e Stanza Allenamento 04 (con Mokujin).
##  - Target sul midpoint pesato P1/P2 a quota busto (1.12m) con tracking verticale smorzato.
##  - Zoom dinamico calibrato su FOV e aspect ratio (margine sicurezza viewport >= 12%).
##  - Orientamento laterale continuo senza flip su cross-up o corner push.
##  - Clamp rigoroso dentro bounds fisici dell'arena (rect/radius, pavimento e soffitto/tettoia).
##  - Screenshake isolato sul nodo figlio dedicato `ShakeOffset` (zero NaN/INF).

const CAM_MODE_NAMES: Array[String] = ["STORM AUTO-CAM", "CLASSICA 2.5D", "SPALLA P1"]

const CHEST_HEIGHT: float = 1.12
const MIN_CAM_Y: float = 0.85
const DEFAULT_CEILING_Y: float = 6.8
const WALL_MARGIN: float = 0.35

const MIN_DIST: float = 4.2
const MAX_DIST: float = 13.8
const MIN_CLAMPED_DIST: float = 2.4
const MIN_FOV: float = 42.0
const MAX_FOV: float = 72.0

const BODY_HALF_WIDTH: float = 0.85
const BODY_HALF_HEIGHT: float = 1.05
const VIEWPORT_SAFE_MARGIN: float = 0.14

const TRACK_SPEED_XZ: float = 9.5
const TRACK_SPEED_Y: float = 5.2
const ORIENT_SPEED: float = 5.8
const LEN_SPEED: float = 6.2
const FOV_SPEED: float = 5.8
const RETURN_BLEND_SPEED: float = 2.5
const MANUAL_DECAY_SPEED: float = 3.2
const SHAKE_DECAY_RATE: float = 1.9
const SHAKE_MAX_OFFSET: float = 0.28
const SHAKE_MAX_ROLL: float = 0.032

const JANKIE_CUT_PROFILES: Dictionary = {
	"nastysean": {"fov": 34.0, "dist": 3.0, "height": 0.30, "side_sign": 1.0, "axis_bias": 1.10},
	"sonny_sawjer": {"fov": 38.0, "dist": 3.4, "height": 0.20, "side_sign": -1.0, "axis_bias": 1.25},
	"sansqlv": {"fov": 36.0, "dist": 3.1, "height": 0.35, "side_sign": 1.0, "axis_bias": 1.00},
	"sansqlv_awakened": {"fov": 32.0, "dist": 2.8, "height": 0.40, "side_sign": -1.0, "axis_bias": 0.90},
	"aledez": {"fov": 37.0, "dist": 3.3, "height": 0.15, "side_sign": 1.0, "axis_bias": 1.30},
	"dazz": {"fov": 35.0, "dist": 2.9, "height": 0.28, "side_sign": -1.0, "axis_bias": 1.05},
	"manuelito": {"fov": 33.0, "dist": 2.7, "height": 0.45, "side_sign": 1.0, "axis_bias": 0.85},
}

var _cam_pivot: Node3D = null
var _cam_spring: SpringArm3D = null
var _spring_tip: Node3D = null
var _shake_offset: Node3D = null
var _camera: Camera3D = null
var _cut_camera: Camera3D = null
var _fighter_light_rig: Node3D = null

var _p1: FighterActor = null
var _p2: FighterActor = null

var _bounds_radius: float = 8.8
var _bounds_rect: Vector2 = Vector2.ZERO
var _ceiling_y: float = DEFAULT_CEILING_Y
var _has_canopy: bool = false
var _canopy_min_x: float = 0.0
var _canopy_max_x: float = 0.0
var _canopy_min_z: float = 0.0
var _canopy_max_z: float = 0.0
var _canopy_ceiling_y: float = DEFAULT_CEILING_Y

var _cam_look_smooth: Vector3 = Vector3(0.0, CHEST_HEIGHT, 0.0)
var _cam_yaw_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _last_valid_axis: Vector3 = Vector3(1.0, 0.0, 0.0)
var _cam_side_sign: float = 1.0
var _cam_spring_len_smooth: float = 7.2
var _cam_fov_smooth: float = 50.0
var _cam_return_blend: float = 0.0
var _initialized: bool = false

var _manual_yaw_offset: float = 0.0
var _manual_pitch_offset: float = 0.0
var _manual_cam_timer: float = 0.0
var _cam_orbit_held: bool = false

var _shake_strength: float = 0.0
var _super_zoom_timer: float = 0.0

var _cut_timer: float = 0.0
var _cut_kind: String = ""
var _cut_focus_attacker: FighterActor = null
var _cut_focus_victim: FighterActor = null


func _ready() -> void:
	_ensure_rig()


func _ensure_rig() -> void:
	if _cam_pivot == null or not is_instance_valid(_cam_pivot):
		_cam_pivot = Node3D.new()
		_cam_pivot.name = "MatchCameraPivot"
		_cam_pivot.position = _cam_look_smooth
		add_child(_cam_pivot)

	if _cam_spring == null or not is_instance_valid(_cam_spring):
		_cam_spring = SpringArm3D.new()
		_cam_spring.name = "MatchCameraSpring"
		_cam_spring.collision_mask = CollisionLayers.CAMERA_MASK
		var sp := SphereShape3D.new()
		sp.radius = 0.28
		_cam_spring.shape = sp
		_cam_spring.margin = 0.25
		_cam_spring.spring_length = _cam_spring_len_smooth
		_cam_pivot.add_child(_cam_spring)

	if _spring_tip == null or not is_instance_valid(_spring_tip):
		_spring_tip = Node3D.new()
		_spring_tip.name = "SpringTip"
		_cam_spring.add_child(_spring_tip)

	if _shake_offset == null or not is_instance_valid(_shake_offset):
		_shake_offset = Node3D.new()
		_shake_offset.name = "ShakeOffset"
		_spring_tip.add_child(_shake_offset)

	if _camera == null or not is_instance_valid(_camera):
		_camera = Camera3D.new()
		_camera.name = "MatchCamera"
		_camera.fov = _cam_fov_smooth
		_camera.near = 0.1
		_camera.far = 260.0
		_camera.position = Vector3.ZERO
		_camera.rotation = Vector3.ZERO
		_camera.current = true
		_shake_offset.add_child(_camera)

	if _cut_camera == null or not is_instance_valid(_cut_camera):
		_cut_camera = Camera3D.new()
		_cut_camera.name = "CameraCut"
		_cut_camera.fov = 40.0
		_cut_camera.near = 0.1
		_cut_camera.far = 260.0
		_cut_camera.current = false
		add_child(_cut_camera)

	if _fighter_light_rig == null or not is_instance_valid(_fighter_light_rig):
		_fighter_light_rig = Node3D.new()
		_fighter_light_rig.name = "FighterLightRig"
		_cam_spring.add_child(_fighter_light_rig)

		var fill_pos := Vector3(-1.2, 2.2, 4.4)
		var fill_light := SpotLight3D.new()
		fill_light.name = "FighterFillLight"
		fill_light.transform = Transform3D(
			Basis.looking_at((Vector3.ZERO - fill_pos).normalized(), Vector3.UP), fill_pos
		)
		fill_light.light_color = Color("#dce8ff")
		fill_light.light_energy = 0.95
		fill_light.spot_range = 15.0
		fill_light.spot_angle = 54.0
		fill_light.spot_attenuation = 1.15
		fill_light.shadow_enabled = false
		_fighter_light_rig.add_child(fill_light)

		var rim_pos := Vector3(0.4, 2.6, -4.2)
		var rim_light := SpotLight3D.new()
		rim_light.name = "FighterRimLight"
		rim_light.transform = Transform3D(Basis.looking_at((Vector3.ZERO - rim_pos).normalized(), Vector3.UP), rim_pos)
		rim_light.light_color = Color("#e8f2ff")
		rim_light.light_energy = 1.45
		rim_light.spot_range = 15.0
		rim_light.spot_angle = 58.0
		rim_light.spot_attenuation = 1.0
		rim_light.shadow_enabled = false
		_fighter_light_rig.add_child(rim_light)


func get_pivot() -> Node3D:
	return _cam_pivot


func get_spring_arm() -> SpringArm3D:
	return _cam_spring


func get_camera() -> Camera3D:
	return _camera


func get_cut_camera() -> Camera3D:
	return _cut_camera


func get_fighter_light_rig() -> Node3D:
	return _fighter_light_rig


func get_shake_strength() -> float:
	return _shake_strength


func get_return_blend() -> float:
	return _cam_return_blend


func set_fighters(p1: FighterActor, p2: FighterActor) -> void:
	_ensure_rig()
	_p1 = p1
	_p2 = p2
	if _cam_spring != null and is_instance_valid(_cam_spring):
		if _p1 != null and is_instance_valid(_p1):
			_cam_spring.add_excluded_object(_p1.get_rid())
		if _p2 != null and is_instance_valid(_p2):
			_cam_spring.add_excluded_object(_p2.get_rid())
	_initialized = false


func configure_arena_bounds(
	bounds_radius: float, bounds_rect: Vector2, canopy_zone: Dictionary = {}, ceiling_y: float = DEFAULT_CEILING_Y
) -> void:
	_ensure_rig()
	_bounds_radius = maxf(2.5, _sanitize_float(bounds_radius, 8.8))
	_bounds_rect = Vector2(
		maxf(0.0, _sanitize_float(bounds_rect.x, 0.0)), maxf(0.0, _sanitize_float(bounds_rect.y, 0.0))
	)
	_ceiling_y = maxf(MIN_CAM_Y + 1.5, _sanitize_float(ceiling_y, DEFAULT_CEILING_Y))
	_has_canopy = not canopy_zone.is_empty()
	if _has_canopy:
		_canopy_min_x = _sanitize_float(float(canopy_zone.get("min_x", 0.0)), 0.0)
		_canopy_max_x = _sanitize_float(float(canopy_zone.get("max_x", 0.0)), 0.0)
		_canopy_min_z = _sanitize_float(float(canopy_zone.get("min_z", 0.0)), 0.0)
		_canopy_max_z = _sanitize_float(float(canopy_zone.get("max_z", 0.0)), 0.0)
		_canopy_ceiling_y = maxf(
			MIN_CAM_Y + 0.6, _sanitize_float(float(canopy_zone.get("ceiling_y", DEFAULT_CEILING_Y)), DEFAULT_CEILING_Y)
		)


func ensure_camera_active() -> void:
	_ensure_rig()
	if _cut_timer <= 0.0:
		_cut_camera.current = false
		_camera.current = true
	else:
		_camera.current = false
		_cut_camera.current = true


func add_shake(amount: float) -> void:
	var safe_amt: float = _sanitize_float(amount, 0.0)
	_shake_strength = clampf(maxf(_shake_strength, safe_amt), 0.0, 1.0)


func trigger_super_zoom(duration: float = 0.55) -> void:
	_super_zoom_timer = maxf(_super_zoom_timer, _sanitize_float(duration, 0.0))


func set_orbit_held(held: bool) -> void:
	_cam_orbit_held = held


func add_manual_orbit(delta_yaw: float, delta_pitch: float, hold_sec: float = 2.2) -> void:
	_manual_yaw_offset = _sanitize_float(_manual_yaw_offset + delta_yaw, 0.0)
	_manual_pitch_offset = clampf(_sanitize_float(_manual_pitch_offset + delta_pitch, 0.0), -0.22, 0.56)
	_manual_cam_timer = maxf(_manual_cam_timer, _sanitize_float(hold_sec, 0.0))


func reset_manual_orbit() -> void:
	_manual_yaw_offset = 0.0
	_manual_pitch_offset = 0.0
	_manual_cam_timer = 0.0
	_cam_orbit_held = false


func capture_orbit_state() -> Dictionary:
	return {
		"manual_yaw_offset": _manual_yaw_offset,
		"manual_pitch_offset": _manual_pitch_offset,
		"manual_cam_timer": _manual_cam_timer,
		"cam_side_sign": _cam_side_sign,
		"cam_mode": GameState.tournament_cam_mode if has_node("/root/GameState") else 0,
	}


func apply_orbit_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	_manual_yaw_offset = _sanitize_float(float(state.get("manual_yaw_offset", 0.0)), 0.0)
	_manual_pitch_offset = clampf(_sanitize_float(float(state.get("manual_pitch_offset", 0.0)), 0.0), -0.22, 0.56)
	_manual_cam_timer = maxf(0.0, _sanitize_float(float(state.get("manual_cam_timer", 0.0)), 0.0))
	var side: float = _sanitize_float(float(state.get("cam_side_sign", 1.0)), 1.0)
	_cam_side_sign = -1.0 if side < 0.0 else 1.0
	if has_node("/root/GameState") and state.has("cam_mode"):
		GameState.tournament_cam_mode = clampi(int(state.get("cam_mode", 0)), 0, CAM_MODE_NAMES.size() - 1)
	_cam_orbit_held = false


func reset_for_round() -> void:
	reset_manual_orbit()
	_shake_strength = 0.0
	_super_zoom_timer = 0.0
	_cam_return_blend = 0.0
	_clear_shake_node()
	_initialized = false
	end_camera_cut()


func trigger_camera_cut(attacker: FighterActor, victim: FighterActor, cut_kind: String, duration: float = 0.55) -> void:
	_ensure_rig()
	if _cut_camera == null or _camera == null:
		return
	_cut_focus_attacker = attacker
	_cut_focus_victim = victim
	_cut_kind = cut_kind
	_cut_timer = maxf(0.15, _sanitize_float(duration, 0.55))
	_cam_return_blend = 0.0
	if cut_kind == "ko":
		_cut_camera.fov = 34.0
	elif cut_kind == "jankie_link":
		var aid: String = attacker.fighter_id if (attacker != null and is_instance_valid(attacker)) else ""
		var prof: Dictionary = JANKIE_CUT_PROFILES.get(aid, {})
		_cut_camera.fov = clampf(_sanitize_float(float(prof.get("fov", 36.0)), 36.0), MIN_FOV - 10.0, MAX_FOV)
	elif cut_kind == "substitution":
		_cut_camera.fov = 44.0
	else:
		_cut_camera.fov = 42.0
	update_cut_camera()
	_camera.current = false
	_cut_camera.current = true


func end_camera_cut() -> void:
	_cut_timer = 0.0
	_cut_kind = ""
	if _cut_camera != null and is_instance_valid(_cut_camera):
		_cam_fov_smooth = clampf(_sanitize_float(_cut_camera.fov, 50.0), MIN_FOV, MAX_FOV)
		_cam_return_blend = 1.0
		_cut_camera.current = false
	_cut_focus_attacker = null
	_cut_focus_victim = null
	if _camera != null and is_instance_valid(_camera):
		_camera.current = true


func update_cut_camera() -> void:
	if _cut_camera == null or not is_instance_valid(_cut_camera):
		return
	if _cut_focus_attacker == null or not is_instance_valid(_cut_focus_attacker):
		return
	var a_pos: Vector3 = _sanitize_vec3(_cut_focus_attacker.global_position, Vector3(-1.5, 0.0, 0.0))
	var v_pos: Vector3 = (
		_sanitize_vec3(_cut_focus_victim.global_position, a_pos + Vector3.FORWARD * 2.0)
		if (_cut_focus_victim != null and is_instance_valid(_cut_focus_victim))
		else (a_pos + Vector3.FORWARD * 2.0)
	)
	var axis: Vector3 = v_pos - a_pos
	axis.y = 0.0
	if axis.length_squared() < 0.01:
		axis = _last_valid_axis
	else:
		axis = axis.normalized()
	var side := Vector3(-axis.z, 0.0, axis.x)
	var focus: Vector3 = a_pos.lerp(v_pos, 0.55 if _cut_kind == "ko" else 0.35) + Vector3(0.0, 1.24, 0.0)
	var dist: float = (
		2.7
		if _cut_kind == "ko"
		else (3.1 if _cut_kind == "jankie_link" else (3.6 if _cut_kind == "substitution" else 3.7))
	)
	var h: float = 0.18 if _cut_kind == "ko" else (0.25 if _cut_kind == "jankie_link" else 0.55)
	var side_sign: float = 1.0
	var axis_bias: float = 1.15
	if _cut_kind == "jankie_link":
		var prof: Dictionary = JANKIE_CUT_PROFILES.get(_cut_focus_attacker.fighter_id, {})
		dist = _sanitize_float(float(prof.get("dist", dist)), dist)
		h = _sanitize_float(float(prof.get("height", h)), h)
		side_sign = _sanitize_float(float(prof.get("side_sign", 1.0)), 1.0)
		axis_bias = _sanitize_float(float(prof.get("axis_bias", 1.15)), 1.15)
	var desired: Vector3 = focus + side * dist * side_sign - axis * axis_bias + Vector3(0.0, h, 0.0)
	desired = _clamp_to_arena_bounds(desired)
	var world: World3D = get_world_3d()
	if world != null and world.direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(focus, desired, CollisionLayers.CAMERA_MASK)
		var hit: Dictionary = world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hit_p: Vector3 = _sanitize_vec3(hit["position"], desired)
			var back_vec: Vector3 = focus - hit_p
			if back_vec.length_squared() > 0.0001:
				desired = hit_p + back_vec.normalized() * 0.35
	desired = _clamp_to_arena_bounds(desired)
	_cut_camera.global_position = _sanitize_vec3(desired, focus + Vector3(0.0, 0.5, 3.0))
	if _cut_camera.global_position.distance_squared_to(focus) > 0.04:
		_cut_camera.look_at(focus, Vector3.UP)


func update_camera(delta: float, cam_mode: int, stick_rot_input: float) -> void:
	if _p1 == null or _p2 == null or not is_instance_valid(_p1) or not is_instance_valid(_p2):
		return
	if _camera == null or _cam_pivot == null or _cam_spring == null:
		return

	var dt: float = clampf(_sanitize_float(delta, 0.016), 0.0, 0.1)
	if _super_zoom_timer > 0.0:
		_super_zoom_timer = maxf(0.0, _super_zoom_timer - dt)

	var p1: Vector3 = _sanitize_vec3(_p1.global_position, Vector3(-2.5, 0.0, 0.0))
	var p2: Vector3 = _sanitize_vec3(_p2.global_position, Vector3(2.5, 0.0, 0.0))
	var sep_xz := Vector3(p2.x - p1.x, 0.0, p2.z - p1.z)
	var sep_len_sq: float = sep_xz.length_squared()
	var horiz_dist: float = maxf(1.2, sqrt(sep_len_sq))
	var vert_sep: float = absf(p2.y - p1.y)

	# Preserva l'asse valido durante cross-up o sovrapposizione verticale.
	if sep_len_sq > 0.35:
		var cand_axis: Vector3 = sep_xz.normalized()
		_last_valid_axis = cand_axis
	var axis: Vector3 = _last_valid_axis

	var mode: int = posmod(cam_mode, CAM_MODE_NAMES.size())

	# Input orbita manuale (stick/tasti camera)
	var safe_rot: float = _sanitize_float(stick_rot_input, 0.0)
	if absf(safe_rot) > 0.001:
		_manual_yaw_offset = _sanitize_float(_manual_yaw_offset + safe_rot * dt * 1.9, 0.0)
		_manual_cam_timer = 2.0
	if _manual_cam_timer > 0.0:
		_manual_cam_timer = maxf(0.0, _manual_cam_timer - dt)
	elif not _cam_orbit_held:
		var decay_a: float = 1.0 - exp(-MANUAL_DECAY_SPEED * dt)
		_manual_yaw_offset = lerp_angle(_manual_yaw_offset, 0.0, decay_a)
		_manual_pitch_offset = lerpf(_manual_pitch_offset, 0.0, decay_a)

	# Midpoint pesato a quota busto (1.12m) con tracking verticale smorzato.
	var p1_weight: float = 0.56 if mode == 2 else 0.50
	var mid_xz: Vector3 = p1.lerp(p2, 1.0 - p1_weight)
	var avg_y: float = lerpf(p1.y, p2.y, 1.0 - p1_weight)
	var peak_y: float = maxf(p1.y, p2.y)
	var target_y: float = CHEST_HEIGHT + lerpf(avg_y, peak_y, 0.38) * 0.72 + clampf(vert_sep * 0.10, 0.0, 0.45)
	var target_pivot := Vector3(mid_xz.x, clampf(target_y, MIN_CAM_Y + 0.15, _ceiling_y - 0.65), mid_xz.z)

	# Direzione orizzontale continua con isteresi su cross-up / corner push.
	var desired_yaw_dir := Vector3(0.0, 0.0, 1.0)
	var elev_angle: float = 0.28
	var base_len: float = 5.0 + horiz_dist * 0.60 + vert_sep * 0.35

	if mode == 0:
		var auto_side := Vector3(-axis.z, 0.0, axis.x)
		if auto_side.z < -0.62 and _cam_side_sign > 0.0:
			_cam_side_sign = -1.0
		elif auto_side.z > 0.62 and _cam_side_sign < 0.0:
			_cam_side_sign = 1.0
		desired_yaw_dir = (auto_side * _cam_side_sign * 0.88 - axis * 0.28).normalized()
		elev_angle = 0.24 + clampf(horiz_dist * 0.011, 0.0, 0.14)
	elif mode == 2:
		var side_p1 := Vector3(-axis.z, 0.0, axis.x)
		if side_p1.z < -0.62 and _cam_side_sign > 0.0:
			_cam_side_sign = -1.0
		elif side_p1.z > 0.62 and _cam_side_sign < 0.0:
			_cam_side_sign = 1.0
		desired_yaw_dir = (side_p1 * _cam_side_sign * 0.72 - axis * 0.69).normalized()
		base_len = 4.6 + horiz_dist * 0.56 + vert_sep * 0.32
		elev_angle = 0.29
	else:
		# CLASSICA 2.5D: piano continuo senza flip su cross-up.
		desired_yaw_dir = Vector3(0.0, 0.0, 1.0)
		elev_angle = 0.22 + clampf(horiz_dist * 0.008, 0.0, 0.10)

	var yawed_target: Vector3 = desired_yaw_dir.rotated(Vector3.UP, _manual_yaw_offset)
	yawed_target.y = 0.0
	if yawed_target.length_squared() < 0.001:
		yawed_target = Vector3(0.0, 0.0, 1.0)
	yawed_target = yawed_target.normalized()

	if not _initialized:
		_cam_look_smooth = target_pivot
		_cam_yaw_dir = yawed_target
		_initialized = true
	else:
		var alpha_xz: float = 1.0 - exp(-TRACK_SPEED_XZ * dt)
		var alpha_y: float = 1.0 - exp(-TRACK_SPEED_Y * dt)
		_cam_look_smooth.x = lerpf(_cam_look_smooth.x, target_pivot.x, alpha_xz)
		_cam_look_smooth.z = lerpf(_cam_look_smooth.z, target_pivot.z, alpha_xz)
		_cam_look_smooth.y = lerpf(_cam_look_smooth.y, target_pivot.y, alpha_y)
		var orient_alpha: float = 1.0 - exp(-ORIENT_SPEED * dt)
		var blended_dir: Vector3 = _cam_yaw_dir.lerp(yawed_target, orient_alpha)
		blended_dir.y = 0.0
		if blended_dir.length_squared() < 0.001:
			_cam_yaw_dir = yawed_target
		else:
			_cam_yaw_dir = blended_dir.normalized()

	var pitch: float = clampf(elev_angle + _manual_pitch_offset, 0.08, 0.88)
	var cam_dir: Vector3 = (_cam_yaw_dir * cos(pitch) + Vector3.UP * sin(pitch)).normalized()

	# Calcolo esatto della distanza necessaria per mantenere P1 e P2 nel frustum (>= 12% margine).
	var aspect: float = _get_viewport_aspect()
	var zoom_kick: float = -1.4 if _super_zoom_timer > 0.0 else 0.0
	var base_fov: float = clampf(48.0 + horiz_dist * 1.25 + (-4.0 if _super_zoom_timer > 0.0 else 0.0), 44.0, 62.0)
	var frustum_dist: float = _compute_required_frustum_distance(p1, p2, _cam_look_smooth, cam_dir, base_fov, aspect)
	var target_len: float = clampf(maxf(base_len + zoom_kick, frustum_dist), MIN_DIST, MAX_DIST)

	# Clamp rigoroso della posizione camera nei bounds fisici dell'arena (pareti, pavimento, soffitto/tettoia).
	var raw_cam_pos: Vector3 = _cam_look_smooth + cam_dir * target_len
	var clamped_cam_pos: Vector3 = _clamp_to_arena_bounds(raw_cam_pos)
	var eff_vec: Vector3 = clamped_cam_pos - _cam_look_smooth
	var eff_len: float = eff_vec.length()
	var eff_dir: Vector3 = cam_dir
	if eff_len > 0.15:
		eff_dir = eff_vec / eff_len
	var clamped_len: float = clampf(eff_len, MIN_CLAMPED_DIST, MAX_DIST)

	# Compensazione adattiva FOV se un muro costringe la camera più vicina di `frustum_dist`.
	var target_fov: float = base_fov
	if clamped_len + 0.05 < frustum_dist:
		var needed_fov: float = _compute_required_fov_for_distance(
			p1, p2, _cam_look_smooth, eff_dir, clamped_len, aspect
		)
		target_fov = clampf(maxf(base_fov, needed_fov), MIN_FOV, MAX_FOV)

	var look_dir: Vector3 = -eff_dir
	if absf(look_dir.dot(Vector3.UP)) >= 0.96:
		look_dir = (look_dir + Vector3(0.0, 0.0, -0.25)).normalized()

	_cam_pivot.global_position = _sanitize_vec3(_cam_look_smooth, Vector3(0.0, CHEST_HEIGHT, 0.0))
	_cam_spring.global_basis = Basis.looking_at(look_dir, Vector3.UP)

	var len_alpha: float = 1.0 - exp(-LEN_SPEED * dt)
	var fov_alpha: float = 1.0 - exp(-FOV_SPEED * dt)
	_cam_spring_len_smooth = clampf(
		_sanitize_float(lerpf(_cam_spring_len_smooth, clamped_len, len_alpha), clamped_len), MIN_CLAMPED_DIST, MAX_DIST
	)
	_cam_spring.spring_length = _cam_spring_len_smooth
	_cam_fov_smooth = clampf(
		_sanitize_float(lerpf(_cam_fov_smooth, target_fov, fov_alpha), target_fov), MIN_FOV, MAX_FOV
	)
	_camera.fov = _cam_fov_smooth

	# Screenshake isolato sul nodo figlio dedicato `ShakeOffset` (zero sporcizia su MatchCamera).
	_update_shake(dt)

	if _cam_return_blend > 0.0:
		_cam_return_blend = maxf(0.0, _cam_return_blend - dt * RETURN_BLEND_SPEED)
	if _cut_timer > 0.0:
		_cut_timer -= dt
		if _cut_timer <= 0.0:
			end_camera_cut()
		else:
			update_cut_camera()


func _update_shake(dt: float) -> void:
	if _shake_offset == null or not is_instance_valid(_shake_offset):
		return
	if _shake_strength > 0.001:
		var shake_scale: float = float(GameState.screen_shake_percent) if has_node("/root/GameState") else 1.0
		var amp: float = _shake_strength * SHAKE_MAX_OFFSET * shake_scale
		var roll_amp: float = _shake_strength * SHAKE_MAX_ROLL * shake_scale
		_shake_offset.position = Vector3(
			_sanitize_float(randf_range(-amp, amp), 0.0), _sanitize_float(randf_range(-amp, amp), 0.0), 0.0
		)
		_shake_offset.rotation = Vector3(0.0, 0.0, _sanitize_float(randf_range(-roll_amp, roll_amp), 0.0))
		_shake_strength = maxf(0.0, _shake_strength - dt * SHAKE_DECAY_RATE)
	else:
		_shake_strength = 0.0
		_clear_shake_node()


func _clear_shake_node() -> void:
	if _shake_offset != null and is_instance_valid(_shake_offset):
		_shake_offset.position = Vector3.ZERO
		_shake_offset.rotation = Vector3.ZERO


func _get_viewport_aspect() -> float:
	var vp: Viewport = get_viewport()
	if vp == null:
		return 16.0 / 9.0
	var sz: Vector2 = vp.get_visible_rect().size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return 16.0 / 9.0
	return clampf(sz.x / sz.y, 0.75, 3.2)


func _compute_required_frustum_distance(
	p1: Vector3, p2: Vector3, pivot: Vector3, cam_dir: Vector3, fov_deg: float, aspect: float
) -> float:
	var fwd: Vector3 = -cam_dir
	var right: Vector3 = fwd.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3(1.0, 0.0, 0.0)
	else:
		right = right.normalized()
	var up: Vector3 = right.cross(fwd).normalized()

	var rel1: Vector3 = (p1 + Vector3(0.0, CHEST_HEIGHT, 0.0)) - pivot
	var rel2: Vector3 = (p2 + Vector3(0.0, CHEST_HEIGHT, 0.0)) - pivot

	var req_x: float = maxf(absf(rel1.dot(right)), absf(rel2.dot(right))) + BODY_HALF_WIDTH
	var req_y: float = maxf(absf(rel1.dot(up)), absf(rel2.dot(up))) + BODY_HALF_HEIGHT
	var depth_bias: float = maxf(rel1.dot(cam_dir), rel2.dot(cam_dir))

	var usable: float = maxf(0.45, 1.0 - 2.0 * VIEWPORT_SAFE_MARGIN)
	var tan_half_v: float = maxf(0.15, tan(deg_to_rad(fov_deg) * 0.5))
	var tan_half_h: float = maxf(0.15, tan_half_v * aspect)

	var d_h: float = (req_x / (tan_half_h * usable)) + depth_bias
	var d_v: float = (req_y / (tan_half_v * usable)) + depth_bias
	return _sanitize_float(maxf(d_h, d_v), MIN_DIST)


func _compute_required_fov_for_distance(
	p1: Vector3, p2: Vector3, pivot: Vector3, cam_dir: Vector3, cam_dist: float, aspect: float
) -> float:
	var fwd: Vector3 = -cam_dir
	var right: Vector3 = fwd.cross(Vector3.UP)
	if right.length_squared() < 0.0001:
		right = Vector3(1.0, 0.0, 0.0)
	else:
		right = right.normalized()
	var up: Vector3 = right.cross(fwd).normalized()

	var rel1: Vector3 = (p1 + Vector3(0.0, CHEST_HEIGHT, 0.0)) - pivot
	var rel2: Vector3 = (p2 + Vector3(0.0, CHEST_HEIGHT, 0.0)) - pivot

	var req_x: float = maxf(absf(rel1.dot(right)), absf(rel2.dot(right))) + BODY_HALF_WIDTH
	var req_y: float = maxf(absf(rel1.dot(up)), absf(rel2.dot(up))) + BODY_HALF_HEIGHT
	var depth_eff: float = maxf(0.85, cam_dist - maxf(rel1.dot(cam_dir), rel2.dot(cam_dir)))
	var usable: float = maxf(0.45, 1.0 - 2.0 * VIEWPORT_SAFE_MARGIN)

	var need_tan_v_from_y: float = req_y / (depth_eff * usable)
	var need_tan_v_from_x: float = (req_x / (depth_eff * usable)) / maxf(0.5, aspect)
	var need_tan_v: float = maxf(need_tan_v_from_y, need_tan_v_from_x)
	return _sanitize_float(rad_to_deg(2.0 * atan(need_tan_v)), MAX_FOV)


func _clamp_to_arena_bounds(pos: Vector3) -> Vector3:
	var p: Vector3 = _sanitize_vec3(pos, Vector3(0.0, 2.5, 5.0))
	if _bounds_rect.x > 0.5 and _bounds_rect.y > 0.5:
		var lim_x: float = maxf(1.0, _bounds_rect.x - WALL_MARGIN)
		var lim_z: float = maxf(1.0, _bounds_rect.y - WALL_MARGIN)
		p.x = clampf(p.x, -lim_x, lim_x)
		p.z = clampf(p.z, -lim_z, lim_z)
	else:
		var max_r: float = maxf(1.2, _bounds_radius - WALL_MARGIN)
		var r_sq: float = p.x * p.x + p.z * p.z
		if r_sq > max_r * max_r:
			var r_scale: float = max_r / sqrt(r_sq)
			p.x *= r_scale
			p.z *= r_scale

	var max_y: float = _ceiling_y
	if _has_canopy:
		if p.x >= _canopy_min_x and p.x <= _canopy_max_x and p.z >= _canopy_min_z and p.z <= _canopy_max_z:
			max_y = minf(max_y, _canopy_ceiling_y - 0.35)
	p.y = clampf(p.y, MIN_CAM_Y, maxf(MIN_CAM_Y + 0.1, max_y))
	return p


func _sanitize_float(v: float, fallback: float) -> float:
	if is_nan(v) or is_inf(v):
		return fallback
	return v


func _sanitize_vec3(v: Vector3, fallback: Vector3) -> Vector3:
	if is_nan(v.x) or is_inf(v.x) or is_nan(v.y) or is_inf(v.y) or is_nan(v.z) or is_inf(v.z):
		return fallback
	return v
