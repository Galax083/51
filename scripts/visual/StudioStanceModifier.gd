class_name StudioStanceModifier
extends SkeletonModifier3D

## Lightweight additive upper-body stance and weapon-aim overlay for approved studio 3D rigs.
## Runs post-AnimationTree inside Skeleton3D modification pass (and deterministically on
## force_update_all_bone_transforms()) with zero per-frame allocations and clamped anatomical limits.

const BLEND_LAMBDA: float = 14.0

# Safe biomechanical Euler clamps (radians) so elbows, shoulders, spine, and head never invert.
const SPINE_MIN := Vector3(-0.32, -0.35, -0.22)
const SPINE_MAX := Vector3(0.28, 0.35, 0.22)
const HEAD_MIN := Vector3(-0.28, -0.35, -0.20)
const HEAD_MAX := Vector3(0.28, 0.35, 0.20)
const ARM_MIN := Vector3(-0.55, -0.45, -0.45)
const ARM_MAX := Vector3(0.65, 0.45, 0.45)
const FOREARM_MIN := Vector3(0.0, -0.25, -0.25)
const FOREARM_MAX := Vector3(0.75, 0.25, 0.25)

var _cached_skel: Skeleton3D = null
var _bone_spine: int = -1
var _bone_head: int = -1
var _bone_l_arm: int = -1
var _bone_l_forearm: int = -1
var _bone_r_arm: int = -1
var _bone_r_forearm: int = -1

var _cur_spine: Vector3 = Vector3.ZERO
var _cur_head: Vector3 = Vector3.ZERO
var _cur_l_arm: Vector3 = Vector3.ZERO
var _cur_l_forearm: Vector3 = Vector3.ZERO
var _cur_r_arm: Vector3 = Vector3.ZERO
var _cur_r_forearm: Vector3 = Vector3.ZERO

var _active_style: String = "boxer"
var _active_weight: float = 0.0


func _refresh_bone_cache(skel: Skeleton3D) -> void:
	if skel == null or skel == _cached_skel:
		return
	_cached_skel = skel
	_bone_spine = _find_first_bone(skel, "Spine", "Torso")
	_bone_head = _find_first_bone(skel, "Head", "Neck")
	_bone_l_arm = _find_first_bone(skel, "LeftUpperArm", "UpperArm_L")
	_bone_l_forearm = _find_first_bone(skel, "LeftLowerArm", "Forearm_L")
	_bone_r_arm = _find_first_bone(skel, "RightUpperArm", "UpperArm_R")
	_bone_r_forearm = _find_first_bone(skel, "RightLowerArm", "Forearm_R")


static func _find_first_bone(skel: Skeleton3D, primary: String, fallback: String) -> int:
	var idx: int = skel.find_bone(primary)
	if idx >= 0:
		return idx
	return skel.find_bone(fallback)


static func _clamp_vec3(v: Vector3, lo: Vector3, hi: Vector3) -> Vector3:
	return Vector3(clampf(v.x, lo.x, hi.x), clampf(v.y, lo.y, hi.y), clampf(v.z, lo.z, hi.z))


func set_stance_state(
	idle_style: String,
	combat_state: String,
	time_sec: float,
	move_progress: float,
	delta: float,
) -> void:
	var style: String = idle_style.to_lower()
	if style.is_empty():
		style = "boxer"
	_active_style = style

	var st: String = combat_state.to_lower()
	var weight: float = 0.0
	if st == "idle" or st == "" or st == "neutral" or st == "victory":
		weight = 1.0
	elif st == "run" or st == "walk" or st == "walk_back" or st == "strafe_l" or st == "strafe_r" or st == "dash_step":
		weight = 0.45
	elif st == "overdrive" or st == "overdrive_pose" or st == "super_art" or st == "jankie_link":
		weight = 0.35
	elif (
		st == "block"
		or st == "guard"
		or st == "hit"
		or st.begins_with("hit_")
		or st == "stun"
		or st == "guard_broken"
		or st == "ko"
		or st == "dead"
		or st == "down"
		or st == "jump"
		or st == "air"
		or st == "launch"
	):
		weight = 0.0
	else:
		weight = 0.25

	var breath: float = sin(time_sec * 2.8)
	var sway: float = sin(time_sec * 1.45)

	var tgt_spine := Vector3.ZERO
	var tgt_head := Vector3.ZERO
	var tgt_l_arm := Vector3.ZERO
	var tgt_l_fa := Vector3.ZERO
	var tgt_r_arm := Vector3.ZERO
	var tgt_r_fa := Vector3.ZERO

	match style:
		"gun_kata", "gunner":
			tgt_spine = Vector3(-0.04, 0.22 + sway * 0.03, 0.0)
			tgt_head = Vector3(-0.02, -0.18 + sway * 0.04, 0.0)
			tgt_r_arm = Vector3(0.32 + breath * 0.03, 0.06, 0.06)
			tgt_r_fa = Vector3(0.24, 0.0, 0.0)
			tgt_l_arm = Vector3(0.10 - breath * 0.02, -0.08, -0.12)
			tgt_l_fa = Vector3(0.32, 0.0, 0.0)
		"occult":
			tgt_spine = Vector3(-0.05 + sway * 0.03, sway * 0.08, sway * 0.04)
			tgt_head = Vector3(-0.04, -sway * 0.05, 0.02)
			tgt_l_arm = Vector3(0.14 + breath * 0.04, -0.12, -0.22)
			tgt_l_fa = Vector3(0.26, 0.0, 0.0)
			tgt_r_arm = Vector3(0.26 - breath * 0.04, 0.14, 0.16)
			tgt_r_fa = Vector3(0.30 + maxf(0.0, breath) * 0.06, 0.0, 0.0)
		"grappler":
			tgt_spine = Vector3(-0.14, sway * 0.04, 0.0)
			tgt_head = Vector3(0.08, -sway * 0.03, 0.0)
			tgt_l_arm = Vector3(0.20 + breath * 0.03, -0.10, -0.22)
			tgt_l_fa = Vector3(0.42, 0.0, 0.0)
			tgt_r_arm = Vector3(0.20 - breath * 0.03, 0.10, 0.22)
			tgt_r_fa = Vector3(0.42, 0.0, 0.0)
		"chainsaw":
			var rev: float = sin(time_sec * 22.0) * 0.015
			tgt_spine = Vector3(-0.12, 0.18, rev)
			tgt_head = Vector3(0.06, -0.12, 0.0)
			tgt_r_arm = Vector3(0.30, 0.08, 0.14)
			tgt_r_fa = Vector3(0.28 + absf(rev), 0.0, 0.0)
			tgt_l_arm = Vector3(0.28, -0.28, -0.10)
			tgt_l_fa = Vector3(0.34, 0.0, 0.0)
		"samurai":
			tgt_spine = Vector3(-0.07, -0.22 + sway * 0.03, 0.0)
			tgt_head = Vector3(0.04, 0.18, 0.0)
			tgt_r_arm = Vector3(0.24, 0.20, 0.14)
			tgt_r_fa = Vector3(0.40, 0.0, 0.0)
			tgt_l_arm = Vector3(0.18, -0.16, -0.14)
			tgt_l_fa = Vector3(0.36, 0.0, 0.0)
		_:  # boxer
			tgt_spine = Vector3(-0.06, 0.15 + sway * 0.04, 0.0)
			tgt_head = Vector3(0.03, -0.10 + sway * 0.03, 0.0)
			tgt_l_arm = Vector3(0.26 + breath * 0.03, -0.12, -0.14)
			tgt_l_fa = Vector3(0.50, 0.0, 0.0)
			tgt_r_arm = Vector3(0.22 - breath * 0.03, 0.12, 0.14)
			tgt_r_fa = Vector3(0.46, 0.0, 0.0)

	tgt_spine *= weight
	tgt_head *= weight
	tgt_l_arm *= weight
	tgt_l_fa *= weight
	tgt_r_arm *= weight
	tgt_r_fa *= weight

	# Subtle weapon aim accent during gunner attacks so pistol tip stays aligned forward (-Z)
	if st == "gun_shot" or st == "gun_blast" or st == "gun_rail_beam" or st == "gun_spin":
		var aim_env: float = sin(clampf(move_progress, 0.0, 1.0) * PI)
		tgt_r_arm += Vector3(0.18 * aim_env, 0.0, 0.0)
		tgt_r_fa = Vector3(maxf(0.0, tgt_r_fa.x * (1.0 - aim_env * 0.5)), 0.0, 0.0)

	tgt_spine = _clamp_vec3(tgt_spine, SPINE_MIN, SPINE_MAX)
	tgt_head = _clamp_vec3(tgt_head, HEAD_MIN, HEAD_MAX)
	tgt_l_arm = _clamp_vec3(tgt_l_arm, ARM_MIN, ARM_MAX)
	tgt_l_fa = _clamp_vec3(tgt_l_fa, FOREARM_MIN, FOREARM_MAX)
	tgt_r_arm = _clamp_vec3(tgt_r_arm, ARM_MIN, ARM_MAX)
	tgt_r_fa = _clamp_vec3(tgt_r_fa, FOREARM_MIN, FOREARM_MAX)

	_active_weight = weight
	if delta <= 0.0:
		_cur_spine = tgt_spine
		_cur_head = tgt_head
		_cur_l_arm = tgt_l_arm
		_cur_l_forearm = tgt_l_fa
		_cur_r_arm = tgt_r_arm
		_cur_r_forearm = tgt_r_fa
	else:
		var w: float = clampf(1.0 - exp(-BLEND_LAMBDA * delta), 0.0, 1.0)
		_cur_spine = _cur_spine.lerp(tgt_spine, w)
		_cur_head = _cur_head.lerp(tgt_head, w)
		_cur_l_arm = _cur_l_arm.lerp(tgt_l_arm, w)
		_cur_l_forearm = _cur_l_forearm.lerp(tgt_l_fa, w)
		_cur_r_arm = _cur_r_arm.lerp(tgt_r_arm, w)
		_cur_r_forearm = _cur_r_forearm.lerp(tgt_r_fa, w)


func get_current_stance_magnitude() -> float:
	return (
		_cur_spine.length()
		+ _cur_head.length()
		+ _cur_l_arm.length()
		+ _cur_l_forearm.length()
		+ _cur_r_arm.length()
		+ _cur_r_forearm.length()
	)


func get_current_offsets_signature() -> Vector3:
	return _cur_spine + _cur_r_arm + _cur_l_arm


func _process_modification() -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	_refresh_bone_cache(skel)
	_apply_bone_offset(skel, _bone_spine, _cur_spine)
	_apply_bone_offset(skel, _bone_head, _cur_head)
	_apply_bone_offset(skel, _bone_l_arm, _cur_l_arm)
	_apply_bone_offset(skel, _bone_l_forearm, _cur_l_forearm)
	_apply_bone_offset(skel, _bone_r_arm, _cur_r_arm)
	_apply_bone_offset(skel, _bone_r_forearm, _cur_r_forearm)


static func _apply_bone_offset(skel: Skeleton3D, bone_idx: int, euler_offset: Vector3) -> void:
	if bone_idx < 0 or euler_offset.length_squared() <= 1e-8:
		return
	var cur_q: Quaternion = skel.get_bone_pose_rotation(bone_idx)
	var add_q: Quaternion = Quaternion.from_euler(euler_offset)
	skel.set_bone_pose_rotation(bone_idx, (cur_q * add_q).normalized())
