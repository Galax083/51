class_name FighterPostureModifier3D
extends SkeletonModifier3D

## Additive SkeletonModifier3D postural overlay for Studio 3D fighters.
## Attached to GeneralSkeleton BEFORE SpringBoneSimulator3D so secondary
## physics react cleanly to low-HP fatigue, guard tremor, directional hit
## lean, low-hit buckle, air-juggle tumble, grounded, wakeup, grabbed, and
## charge_heavy postures.

const BLEND_LAMBDA: float = 18.0

const BONE_NAMES: Array[String] = [
	"Hips",
	"Spine",
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"RightUpperArm",
	"RightLowerArm",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"RightUpperLeg",
	"RightLowerLeg",
]

# Safe anatomical limits (radians) for additive bone rotation offsets (min, max per axis).
const ROT_MIN: Dictionary = {
	"Hips": Vector3(-0.45, -0.45, -0.35),
	"Spine": Vector3(-0.42, -0.45, -0.32),
	"Head": Vector3(-0.35, -0.40, -0.30),
	"LeftUpperArm": Vector3(-0.55, -0.45, -0.55),
	"LeftLowerArm": Vector3(-0.45, -0.25, -0.25),
	"RightUpperArm": Vector3(-0.55, -0.45, -0.55),
	"RightLowerArm": Vector3(-0.45, -0.25, -0.25),
	"LeftUpperLeg": Vector3(-0.55, -0.30, -0.30),
	"LeftLowerLeg": Vector3(-0.75, -0.18, -0.18),
	"RightUpperLeg": Vector3(-0.55, -0.30, -0.30),
	"RightLowerLeg": Vector3(-0.75, -0.18, -0.18),
}
const ROT_MAX: Dictionary = {
	"Hips": Vector3(0.45, 0.45, 0.35),
	"Spine": Vector3(0.32, 0.45, 0.32),
	"Head": Vector3(0.35, 0.40, 0.30),
	"LeftUpperArm": Vector3(0.55, 0.45, 0.55),
	"LeftLowerArm": Vector3(0.45, 0.25, 0.25),
	"RightUpperArm": Vector3(0.55, 0.45, 0.55),
	"RightLowerArm": Vector3(0.45, 0.25, 0.25),
	"LeftUpperLeg": Vector3(0.55, 0.30, 0.30),
	"LeftLowerLeg": Vector3(0.15, 0.18, 0.18),
	"RightUpperLeg": Vector3(0.55, 0.30, 0.30),
	"RightLowerLeg": Vector3(0.15, 0.18, 0.18),
}

const HIPS_Y_MIN: float = -0.35
const HIPS_Y_MAX: float = 0.22

var _combat_state: String = "idle"
var _time_sec: float = 0.0
var _move_progress: float = 0.5
var _hp_ratio: float = 1.0
var _guard_ratio: float = 1.0
var _is_guard_broken: bool = false
var _block_recoil: float = 0.0
var _hit_intensity: float = 1.0
var _hit_airborne: bool = false
var _is_floater: bool = false
var _anim_meta: Dictionary = {}

var _bone_indices: Dictionary = {}
var _cur_rot: Dictionary = {}
var _cur_hips_y: float = 0.0
var _last_applied_rot: Dictionary = {}
var _last_applied_hips_y: float = 0.0


func _init() -> void:
	name = "FighterPostureModifier3D"
	for bname: String in BONE_NAMES:
		_cur_rot[bname] = Vector3.ZERO
		_last_applied_rot[bname] = Vector3.ZERO


func set_posture_state(
	combat_state: String,
	time_sec: float,
	move_progress: float = 0.5,
	hp_ratio: float = 1.0,
	guard_ratio: float = 1.0,
	is_guard_broken: bool = false,
	block_recoil: float = 0.0,
	hit_intensity: float = 1.0,
	hit_airborne: bool = false,
	anim_meta: Dictionary = {},
	is_floater: bool = false
) -> void:
	_combat_state = combat_state
	_time_sec = time_sec
	_move_progress = clampf(move_progress, 0.0, 1.0)
	_hp_ratio = clampf(hp_ratio, 0.0, 1.0)
	_guard_ratio = clampf(guard_ratio, 0.0, 1.0)
	_is_guard_broken = is_guard_broken
	_block_recoil = clampf(block_recoil, 0.0, 1.5)
	_hit_intensity = clampf(hit_intensity, 0.5, 2.0)
	_hit_airborne = hit_airborne
	_anim_meta = anim_meta
	_is_floater = is_floater


func get_last_applied_offsets() -> Dictionary:
	return {
		"rot": _last_applied_rot.duplicate(),
		"hips_y": _last_applied_hips_y,
	}


func apply_immediate() -> void:
	_apply_offsets(0.0)


func _process_modification_with_delta(delta: float) -> void:
	_apply_offsets(delta)


func _cache_bones(skel: Skeleton3D) -> void:
	if not _bone_indices.is_empty():
		return
	for bname: String in BONE_NAMES:
		_bone_indices[bname] = skel.find_bone(bname)


func _apply_offsets(delta: float) -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	_cache_bones(skel)

	var target_rot: Dictionary = {}
	for bname: String in BONE_NAMES:
		target_rot[bname] = Vector3.ZERO
	var target_hips_y: float = _compute_target_offsets(target_rot)

	var w: float = 1.0 if delta <= 0.0 else (1.0 - exp(-BLEND_LAMBDA * delta))
	_cur_hips_y = lerpf(_cur_hips_y, clampf(target_hips_y, HIPS_Y_MIN, HIPS_Y_MAX), w)
	_last_applied_hips_y = _cur_hips_y

	var hips_idx: int = int(_bone_indices.get("Hips", -1))
	if hips_idx >= 0 and absf(_cur_hips_y) > 0.0001:
		var cur_pos: Vector3 = skel.get_bone_pose_position(hips_idx)
		skel.set_bone_pose_position(hips_idx, cur_pos + Vector3(0.0, _cur_hips_y, 0.0))

	for bname: String in BONE_NAMES:
		var clamped: Vector3 = _clamp_bone_rot(bname, target_rot[bname] as Vector3)
		var prev_v: Vector3 = _cur_rot.get(bname, Vector3.ZERO) as Vector3
		var blended: Vector3 = prev_v.lerp(clamped, w)
		_cur_rot[bname] = blended
		_last_applied_rot[bname] = blended
		var bidx: int = int(_bone_indices.get(bname, -1))
		if bidx >= 0 and blended.length_squared() > 0.000001:
			var base_q: Quaternion = skel.get_bone_pose_rotation(bidx)
			var add_q: Quaternion = Quaternion.from_euler(blended)
			skel.set_bone_pose_rotation(bidx, (base_q * add_q).normalized())


func _clamp_bone_rot(bname: String, v: Vector3) -> Vector3:
	var lo: Vector3 = ROT_MIN.get(bname, Vector3(-0.5, -0.5, -0.5)) as Vector3
	var hi: Vector3 = ROT_MAX.get(bname, Vector3(0.5, 0.5, 0.5)) as Vector3
	return Vector3(clampf(v.x, lo.x, hi.x), clampf(v.y, lo.y, hi.y), clampf(v.z, lo.z, hi.z))


func _compute_target_offsets(out_rot: Dictionary) -> float:
	var s: String = _combat_state.to_lower()
	var t: float = _time_sec
	var p: float = _move_progress
	var hips_y: float = 0.0
	var floater_scale: float = 0.45 if _is_floater else 1.0

	# 1. Distinct combat-state postures (grounded, wakeup, grabbed, charge_heavy, hits, guard_broken)
	if s == "grounded":
		hips_y -= 0.16 * floater_scale
		out_rot["Hips"] = Vector3(0.18, 0.0, 0.08)
		out_rot["Spine"] = Vector3(0.12, 0.0, 0.06)
		out_rot["Head"] = Vector3(0.14, 0.0, -0.05)
		out_rot["LeftUpperArm"] = Vector3(0.14, 0.0, -0.28)
		out_rot["RightUpperArm"] = Vector3(0.12, 0.0, 0.26)
	elif s == "wakeup":
		var rise: float = 1.0 - p
		hips_y -= 0.26 * rise * floater_scale
		out_rot["Spine"] = Vector3(-0.42 * rise, 0.0, 0.0)
		out_rot["Head"] = Vector3(0.28 * rise, 0.0, 0.0)
		out_rot["LeftUpperArm"] = Vector3(0.32 * rise, 0.0, -0.14 * rise)
		out_rot["RightUpperArm"] = Vector3(0.32 * rise, 0.0, 0.14 * rise)
		out_rot["LeftUpperLeg"] = Vector3(0.42 * rise, 0.0, 0.0)
		out_rot["RightUpperLeg"] = Vector3(0.28 * rise, 0.0, 0.0)
		out_rot["LeftLowerLeg"] = Vector3(-0.62 * rise, 0.0, 0.0)
		out_rot["RightLowerLeg"] = Vector3(-0.48 * rise, 0.0, 0.0)
	elif s == "grabbed":
		var struggle: float = sin(t * 20.0) * 0.07
		hips_y += 0.10
		out_rot["Hips"] = Vector3(0.16, 0.0, struggle * 0.6)
		out_rot["Spine"] = Vector3(0.24, 0.0, struggle)
		out_rot["Head"] = Vector3(0.22, 0.0, -struggle * 0.7)
		out_rot["LeftUpperArm"] = Vector3(0.18, 0.0, -0.44)
		out_rot["RightUpperArm"] = Vector3(0.18, 0.0, 0.44)
		out_rot["LeftUpperLeg"] = Vector3(0.26, 0.0, 0.0)
		out_rot["RightUpperLeg"] = Vector3(0.18, 0.0, 0.0)
		out_rot["LeftLowerLeg"] = Vector3(-0.52, 0.0, 0.0)
		out_rot["RightLowerLeg"] = Vector3(-0.44, 0.0, 0.0)
	elif s == "charge_heavy":
		var hum: float = sin(t * 28.0) * 0.022
		hips_y -= 0.11 * floater_scale
		out_rot["Spine"] = Vector3(-0.16, -0.40, 0.06 + hum)
		out_rot["Head"] = Vector3(0.12, 0.30, -hum)
		out_rot["RightUpperArm"] = Vector3(-0.34, 0.18, 0.28)
		out_rot["RightLowerArm"] = Vector3(0.32, 0.0, 0.0)
		out_rot["LeftUpperArm"] = Vector3(0.28, -0.16, -0.18)
		out_rot["LeftUpperLeg"] = Vector3(0.20, 0.0, -0.08)
		out_rot["RightUpperLeg"] = Vector3(-0.18, 0.0, 0.08)
		out_rot["LeftLowerLeg"] = Vector3(-0.34, 0.0, 0.0)
		out_rot["RightLowerLeg"] = Vector3(-0.28, 0.0, 0.0)
	elif s == "hit" or s.begins_with("hit_") or s == "stun":
		hips_y += _apply_hit_offsets(s, t, floater_scale, out_rot)
	elif s == "block" or s == "guard":
		if _block_recoil > 0.01:
			var h_side: float = clampf(float(_anim_meta.get("hit_side", 0.0)), -1.0, 1.0)
			hips_y -= 0.04 * _block_recoil * floater_scale
			out_rot["Spine"] = Vector3(0.18 * _block_recoil, h_side * 0.14 * _block_recoil, 0.0)
			out_rot["Head"] = Vector3(0.10 * _block_recoil, h_side * 0.08 * _block_recoil, 0.0)

	# 2. Vitals-driven additive modifiers: low-HP fatigue slump & guard-strain tremor
	var is_idle_pose: bool = s == "idle" or s == "" or s == "neutral"
	if is_idle_pose and _hp_ratio < 0.30:
		var fatigue_amt: float = clampf(0.35 + 0.65 * ((0.30 - _hp_ratio) / 0.30), 0.0, 1.0)
		var heavy_breath: float = sin(t * 4.4)
		hips_y -= (0.04 + 0.05 * fatigue_amt) * floater_scale
		hips_y += heavy_breath * (0.012 + 0.010 * fatigue_amt)
		out_rot["Spine"] = (out_rot["Spine"] as Vector3) + Vector3(-(0.16 + 0.14 * fatigue_amt), 0.0, 0.0)
		out_rot["Head"] = (out_rot["Head"] as Vector3) + Vector3(0.08 + 0.08 * fatigue_amt, 0.0, 0.0)
		out_rot["LeftUpperArm"] = (out_rot["LeftUpperArm"] as Vector3) + Vector3(-0.14 * fatigue_amt, 0.0, 0.0)
		out_rot["RightUpperArm"] = (out_rot["RightUpperArm"] as Vector3) + Vector3(-0.14 * fatigue_amt, 0.0, 0.0)
		out_rot["LeftLowerLeg"] = (out_rot["LeftLowerLeg"] as Vector3) + Vector3(-0.12 * fatigue_amt, 0.0, 0.0)
		out_rot["RightLowerLeg"] = (out_rot["RightLowerLeg"] as Vector3) + Vector3(-0.12 * fatigue_amt, 0.0, 0.0)

	if (s == "block" or s == "guard") and (_guard_ratio < 0.25 or _is_guard_broken):
		var strain_raw: float = 1.0 if _is_guard_broken else clampf((0.25 - _guard_ratio) / 0.25, 0.0, 1.0)
		var strain_eff: float = clampf(0.35 + 0.65 * strain_raw, 0.0, 1.0)
		var tremor: float = sin(t * 44.0) * (0.030 + 0.036 * strain_eff)
		var head_tremor: float = cos(t * 38.0) * (0.024 * strain_eff)
		hips_y -= 0.045 * strain_eff * floater_scale
		out_rot["Spine"] = (out_rot["Spine"] as Vector3) + Vector3(-0.10 * strain_eff, 0.0, tremor)
		out_rot["Head"] = (out_rot["Head"] as Vector3) + Vector3(0.0, 0.0, head_tremor)
		out_rot["LeftUpperArm"] = (out_rot["LeftUpperArm"] as Vector3) + Vector3(0.0, -0.14 * strain_eff, tremor * 0.85)
		out_rot["RightUpperArm"] = (
			(out_rot["RightUpperArm"] as Vector3) + Vector3(0.0, 0.14 * strain_eff, -tremor * 0.85)
		)
		out_rot["LeftLowerLeg"] = (out_rot["LeftLowerLeg"] as Vector3) + Vector3(-0.12 * strain_eff, 0.0, 0.0)
		out_rot["RightLowerLeg"] = (out_rot["RightLowerLeg"] as Vector3) + Vector3(-0.12 * strain_eff, 0.0, 0.0)
	elif _is_guard_broken or s == "guard_broken":
		var break_tremor: float = sin(t * 36.0) * 0.055
		hips_y -= 0.08 * floater_scale
		out_rot["Spine"] = (out_rot["Spine"] as Vector3) + Vector3(0.20, 0.0, break_tremor)
		out_rot["Head"] = (out_rot["Head"] as Vector3) + Vector3(0.14, 0.0, -break_tremor * 0.8)
		out_rot["LeftUpperArm"] = (out_rot["LeftUpperArm"] as Vector3) + Vector3(0.0, -0.18, -0.36 + break_tremor * 0.6)
		out_rot["RightUpperArm"] = (out_rot["RightUpperArm"] as Vector3) + Vector3(0.0, 0.18, 0.36 - break_tremor * 0.6)

	return hips_y


func _apply_hit_offsets(s: String, t: float, floater_scale: float, out_rot: Dictionary) -> float:
	if s == "stun":
		out_rot["Spine"] = Vector3(0.10, sin(t * 6.0) * 0.14, cos(t * 5.0) * 0.12)
		out_rot["Head"] = Vector3(0.08, 0.0, sin(t * 8.0) * 0.20)
		return -0.05 * floater_scale

	var h_side: float = clampf(float(_anim_meta.get("hit_side", 0.0)), -1.0, 1.0)
	var h_strength: String = str(_anim_meta.get("hit_strength", "heavy" if s == "hit_heavy" else "light"))
	var h_low: bool = (s == "hit_low") or bool(_anim_meta.get("hit_low", false))
	var h_air: bool = (s == "hit_air") or _hit_airborne or bool(_anim_meta.get("hit_airborne", false))
	var h_prog: float = clampf(float(_anim_meta.get("hit_progress", 0.20)), 0.0, 1.0)
	var snap: float = lerpf(1.15, 0.65, h_prog)
	var micro_jit: float = sin(t * 28.0) * 0.04 * (1.0 - h_prog)

	if h_air:
		# Air-juggle tumble
		out_rot["Hips"] = Vector3(0.32 + sin(t * 12.0) * 0.10, h_side * 0.28, h_side * 0.18 + cos(t * 10.0) * 0.08)
		out_rot["Spine"] = Vector3(0.18, h_side * 0.22 + micro_jit, h_side * 0.12)
		out_rot["Head"] = Vector3(0.16, h_side * 0.16, h_side * 0.10)
		out_rot["LeftUpperArm"] = Vector3(0.38, -0.16, -0.36)
		out_rot["RightUpperArm"] = Vector3(0.34, 0.16, 0.36)
		out_rot["LeftUpperLeg"] = Vector3(0.38, 0.0, -0.08)
		out_rot["RightUpperLeg"] = Vector3(0.22, 0.0, 0.08)
		out_rot["LeftLowerLeg"] = Vector3(-0.56, 0.0, 0.0)
		out_rot["RightLowerLeg"] = Vector3(-0.46, 0.0, 0.0)
		return 0.12

	if h_low:
		# Low-hit buckle: torso crunches forward, knees buckle sharply
		out_rot["Spine"] = Vector3(-0.34 * snap, h_side * 0.30 * snap + micro_jit, h_side * 0.12 * snap)
		out_rot["Head"] = Vector3(-0.18 * snap, h_side * 0.16 * snap, h_side * 0.10 * snap)
		out_rot["LeftUpperArm"] = Vector3(0.14, -0.12, -0.28)
		out_rot["RightUpperArm"] = Vector3(0.16, 0.12, 0.28)
		out_rot["LeftUpperLeg"] = Vector3(0.34, 0.0, -0.08)
		out_rot["RightUpperLeg"] = Vector3(0.28, 0.0, 0.08)
		out_rot["LeftLowerLeg"] = Vector3(-0.64, 0.0, 0.0)
		out_rot["RightLowerLeg"] = Vector3(-0.58, 0.0, 0.0)
		return -0.16 * floater_scale

	if s == "hit_heavy" or h_strength == "heavy" or h_strength == "finisher":
		var heavy_mult: float = 1.12 if h_strength == "finisher" else 1.0
		out_rot["Spine"] = Vector3(0.22 * heavy_mult * snap, h_side * 0.36 * snap + micro_jit, h_side * 0.14 * snap)
		out_rot["Head"] = Vector3(0.18 * snap, h_side * 0.24 * snap, h_side * 0.12 * snap)
		out_rot["LeftUpperArm"] = Vector3(0.16, -0.16, -0.34)
		out_rot["RightUpperArm"] = Vector3(0.18, 0.16, 0.34)
		out_rot["LeftLowerLeg"] = Vector3(-0.24, 0.0, 0.0)
		out_rot["RightLowerLeg"] = Vector3(-0.28, 0.0, 0.0)
		return -0.08 * floater_scale

	# Grounded light directional hit lean
	var hi: float = clampf(_hit_intensity, 0.6, 1.5)
	out_rot["Spine"] = Vector3(0.12 * hi * snap, h_side * 0.26 * snap + micro_jit, h_side * 0.10 * snap)
	out_rot["Head"] = Vector3(0.16 * snap, h_side * 0.22 * snap, h_side * 0.10 * snap)
	out_rot["LeftUpperArm"] = Vector3(0.10, -0.08, -0.18)
	out_rot["RightUpperArm"] = Vector3(0.12, 0.08, 0.18)
	return -0.03 * floater_scale
