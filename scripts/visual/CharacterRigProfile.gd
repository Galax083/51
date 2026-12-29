class_name CharacterRigProfile
extends RefCounted

## Rig condiviso & retargeting 2026 per i 7 Fighter ufficiali Beta (v2.0):
##   - SkeletonProfileHumanoid + BoneMap condivisi
##   - AnimationPlayer + AnimationTree (AnimationNodeStateMachine + BlendSpace2D locomotion) con 23 stati
##   - Transizioni pulite con xfade_time 0.06s-0.12s attivate solo quando il rig entra nell'albero.

const STATE_NAMES: Array[String] = [
	"idle",
	"run",
	"attack",
	"block",
	"hit",
	"jump",
	"overdrive",
	"ko",
	"grounded",
	"wakeup",
	"grabbed",
	"charge_heavy",
	"walk_back",
	"strafe_l",
	"strafe_r",
	"hit_low",
	"hit_heavy",
	"hit_air",
	"victory",
	"intro",
	"taunt",
	"hover_idle",
	"hover_move",
]

const LOOPING_STATES: Dictionary = {
	"idle": true,
	"run": true,
	"block": true,
	"walk_back": true,
	"strafe_l": true,
	"strafe_r": true,
	"hover_idle": true,
	"hover_move": true,
	"charge_heavy": true,
	"grounded": true,
	"grabbed": true,
}

const ATTACK_STATES: Dictionary = {
	"attack": true,
	"light": true,
	"heavy": true,
	"special": true,
	"jab_l": true,
	"jab_r": true,
	"palm_r": true,
	"hook_l": true,
	"hook_r": true,
	"elbow_l": true,
	"kick_l": true,
	"kick_r": true,
	"kick_low": true,
	"kick_high": true,
	"spin_kick": true,
	"sweep_low": true,
	"dash_knee": true,
	"uppercut": true,
	"slam_double": true,
	"overhead_slam": true,
	"staff_smash": true,
	"ground_pound": true,
	"sans_shoulder_ram": true,
	"sans_bone_upper": true,
	"sans_quake_slam": true,
	"slash_h": true,
	"dash_slash": true,
	"iaido_draw": true,
	"slash_v": true,
	"chainsaw_rip": true,
	"spin_slash": true,
	"scythe_reap": true,
	"grab_throw": true,
	"gun_shot": true,
	"gun_blast": true,
	"gun_spin": true,
	"gun_rail_beam": true,
	"gun_backflip": true,
	"occult_palm_slash": true,
	"occult_whip_arc": true,
	"occult_nova": true,
	"cast_rune": true,
	"cast_wave": true,
	"grimoire_beam": true,
	"tentacle_whip": true,
}

const SHARED_BONE_MAP_PATH: String = "res://resources/rigs/humanoid_bone_map.tres"
const SHARED_ANIM_PACK_PATH: String = "res://assets/studio_3d/animations/humanoid_combat_pack/humanoid_combat_pack.glb"
const UPPER_BODY_FILTER_TRACKS: Array[String] = [
	"%GeneralSkeleton:Spine",
	"%GeneralSkeleton:Chest",
	"%GeneralSkeleton:UpperChest",
	"%GeneralSkeleton:Neck",
	"%GeneralSkeleton:Head",
	"%GeneralSkeleton:LeftShoulder",
	"%GeneralSkeleton:LeftUpperArm",
	"%GeneralSkeleton:LeftLowerArm",
	"%GeneralSkeleton:LeftHand",
	"%GeneralSkeleton:RightShoulder",
	"%GeneralSkeleton:RightUpperArm",
	"%GeneralSkeleton:RightLowerArm",
	"%GeneralSkeleton:RightHand",
]

static var _humanoid_profile: SkeletonProfileHumanoid = null
static var _shared_bone_map: BoneMap = null
static var _shared_anim_library: AnimationLibrary = null


static func get_humanoid_profile() -> SkeletonProfileHumanoid:
	if _humanoid_profile == null:
		var bm: BoneMap = get_shared_bone_map()
		if bm != null and bm.profile is SkeletonProfileHumanoid:
			_humanoid_profile = bm.profile as SkeletonProfileHumanoid
		else:
			_humanoid_profile = SkeletonProfileHumanoid.new()
	return _humanoid_profile


static func get_shared_bone_map() -> BoneMap:
	if _shared_bone_map == null:
		if ResourceLoader.exists(SHARED_BONE_MAP_PATH):
			var loaded: Resource = load(SHARED_BONE_MAP_PATH)
			if loaded is BoneMap:
				_shared_bone_map = loaded as BoneMap
		if _shared_bone_map == null:
			var bm := BoneMap.new()
			bm.profile = SkeletonProfileHumanoid.new()
			var mapping := {
				"Root": "BodyPivot",
				"Hips": "Pelvis",
				"Spine": "Torso",
				"Head": "Head",
				"LeftUpperArm": "UpperArm_L",
				"LeftLowerArm": "Forearm_L",
				"LeftHand": "Hand_L",
				"RightUpperArm": "UpperArm_R",
				"RightLowerArm": "Forearm_R",
				"RightHand": "Hand_R",
				"LeftUpperLeg": "Thigh_L",
				"LeftLowerLeg": "Shin_L",
				"LeftFoot": "Foot_L",
				"RightUpperLeg": "Thigh_R",
				"RightLowerLeg": "Shin_R",
				"RightFoot": "Foot_R",
			}
			for profile_bone in mapping.keys():
				bm.set_skeleton_bone_name(str(profile_bone), str(mapping[profile_bone]))
			_shared_bone_map = bm
	return _shared_bone_map


static func _build_shared_library() -> AnimationLibrary:
	if _shared_anim_library != null:
		return _shared_anim_library
	if ResourceLoader.exists(SHARED_ANIM_PACK_PATH):
		var res: Resource = load(SHARED_ANIM_PACK_PATH)
		if res is AnimationLibrary:
			_shared_anim_library = res as AnimationLibrary
			for sname in LOOPING_STATES.keys():
				if _shared_anim_library.has_animation(sname):
					var clip: Animation = _shared_anim_library.get_animation(sname)
					if clip != null:
						clip.loop_mode = Animation.LOOP_LINEAR
			return _shared_anim_library
	var fallback := AnimationLibrary.new()
	for sname in STATE_NAMES:
		var anim := Animation.new()
		anim.length = 0.6
		if LOOPING_STATES.has(sname):
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE
		fallback.add_animation(sname, anim)
	return fallback


static func _bind_unique_skeleton_owner(rig: Node3D) -> Skeleton3D:
	var gen_skel: Skeleton3D = rig.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if gen_skel != null:
		gen_skel.owner = rig
		gen_skel.unique_name_in_owner = true
		return gen_skel
	return null


static func _add_sm_transition(sm: AnimationNodeStateMachine, from_st: String, to_st: String, xfade: float) -> void:
	if from_st == to_st or sm.has_transition(from_st, to_st):
		return
	var tr := AnimationNodeStateMachineTransition.new()
	tr.xfade_time = xfade
	sm.add_transition(from_st, to_st, tr)


static func attach_animation_tree(rig: Node3D) -> AnimationTree:
	if rig == null:
		return null
	var existing := rig.get_node_or_null("FighterAnimationTree") as AnimationTree
	if existing != null:
		return existing

	var bound_skel: Skeleton3D = _bind_unique_skeleton_owner(rig)
	var shared_lib: AnimationLibrary = _build_shared_library()

	var ap := AnimationPlayer.new()
	ap.name = "FighterAnimationPlayer"
	ap.add_animation_library("", shared_lib)
	rig.add_child(ap)
	ap.root_node = NodePath("..")

	var sm := AnimationNodeStateMachine.new()
	for i in range(STATE_NAMES.size()):
		var sname := STATE_NAMES[i]
		var node := AnimationNodeAnimation.new()
		node.animation = sname
		sm.add_node(sname, node, Vector2(float(i % 5) * 140.0, float(i / 5) * 100.0))

	# Directional locomotion BlendSpace2D (X = lateral strafe, Y = forward/back)
	var loco_bs := AnimationNodeBlendSpace2D.new()
	loco_bs.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED
	loco_bs.min_space = Vector2(-1.0, -1.0)
	loco_bs.max_space = Vector2(1.0, 1.0)
	for point_def in [
		["idle", Vector2(0.0, 0.0)],
		["run", Vector2(0.0, 1.0)],
		["walk_back", Vector2(0.0, -1.0)],
		["strafe_l", Vector2(-1.0, 0.0)],
		["strafe_r", Vector2(1.0, 0.0)],
	]:
		var bs_anim := AnimationNodeAnimation.new()
		bs_anim.animation = str(point_def[0])
		loco_bs.add_blend_point(bs_anim, point_def[1] as Vector2, -1, str(point_def[0]))
	sm.add_node("locomotion", loco_bs, Vector2(-180.0, -100.0))

	# Connect idle <-> every state and locomotion with responsive 0.10s crossfades
	for sname in STATE_NAMES:
		if sname == "idle":
			continue
		_add_sm_transition(sm, "idle", sname, 0.10)
		_add_sm_transition(sm, sname, "idle", 0.10)
	_add_sm_transition(sm, "idle", "locomotion", 0.09)
	_add_sm_transition(sm, "locomotion", "idle", 0.09)

	# Direct combat & directional transitions (0.06s - 0.10s for 60 FPS readability)
	for pair in [
		["locomotion", "attack", 0.07],
		["attack", "locomotion", 0.09],
		["locomotion", "jump", 0.08],
		["jump", "locomotion", 0.08],
		["locomotion", "block", 0.07],
		["block", "locomotion", 0.08],
		["locomotion", "charge_heavy", 0.08],
		["charge_heavy", "attack", 0.06],
		["charge_heavy", "block", 0.07],
		["charge_heavy", "locomotion", 0.08],
		["run", "attack", 0.07],
		["attack", "run", 0.09],
		["run", "jump", 0.08],
		["jump", "attack", 0.07],
		["attack", "overdrive", 0.08],
		["attack", "block", 0.07],
		["block", "attack", 0.07],
		["grounded", "wakeup", 0.08],
		["grounded", "ko", 0.08],
		["wakeup", "locomotion", 0.08],
		["wakeup", "block", 0.07],
		["wakeup", "attack", 0.07],
		["wakeup", "hover_idle", 0.09],
		["grabbed", "grounded", 0.07],
		["grabbed", "ko", 0.07],
		["hover_idle", "hover_move", 0.10],
		["hover_move", "hover_idle", 0.10],
		["hover_idle", "attack", 0.07],
		["hover_move", "attack", 0.07],
		["attack", "hover_idle", 0.09],
		["attack", "hover_move", 0.09],
		["hover_idle", "block", 0.07],
		["hover_move", "block", 0.07],
		["block", "hover_idle", 0.08],
		["block", "hover_move", 0.08],
		["hover_idle", "jump", 0.08],
		["hover_move", "jump", 0.08],
		["jump", "hover_idle", 0.08],
		["hover_idle", "charge_heavy", 0.08],
		["hover_idle", "overdrive", 0.08],
		["hover_idle", "victory", 0.10],
		["hover_idle", "intro", 0.10],
		["hover_idle", "taunt", 0.10],
		["intro", "locomotion", 0.10],
		["intro", "hover_idle", 0.10],
		["taunt", "locomotion", 0.08],
		["taunt", "attack", 0.07],
		["taunt", "block", 0.07],
		["taunt", "hover_idle", 0.10],
	]:
		_add_sm_transition(sm, str(pair[0]), str(pair[1]), float(pair[2]))

	var hit_states: Array[String] = ["hit", "hit_low", "hit_heavy", "hit_air"]
	var hit_sources: Array[String] = [
		"locomotion",
		"run",
		"attack",
		"block",
		"jump",
		"charge_heavy",
		"grabbed",
		"hover_idle",
		"hover_move",
		"taunt",
	]
	for h_st in hit_states:
		for src_st in hit_sources:
			_add_sm_transition(sm, src_st, h_st, 0.06)
		_add_sm_transition(sm, h_st, "ko", 0.08)
		_add_sm_transition(sm, h_st, "grounded", 0.08)
		_add_sm_transition(sm, h_st, "locomotion", 0.09)
		_add_sm_transition(sm, h_st, "hover_idle", 0.09)
		for other_h in hit_states:
			_add_sm_transition(sm, h_st, other_h, 0.06)

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "idle", start_tr)

	var upper_anim := AnimationNodeAnimation.new()
	upper_anim.animation = "hit_flinch_upper" if shared_lib.has_animation("hit_flinch_upper") else "hit"

	var upper_add := AnimationNodeAdd2.new()
	upper_add.filter_enabled = true
	for track_path in UPPER_BODY_FILTER_TRACKS:
		upper_add.set_filter_path(NodePath(track_path), true)

	var blend_tree := AnimationNodeBlendTree.new()
	blend_tree.add_node("state_machine", sm, Vector2(-260.0, 0.0))
	blend_tree.add_node("upper_layer", upper_anim, Vector2(-260.0, 180.0))
	blend_tree.add_node("upper_add", upper_add, Vector2(40.0, 40.0))
	blend_tree.connect_node("upper_add", 0, "state_machine")
	blend_tree.connect_node("upper_add", 1, "upper_layer")
	blend_tree.connect_node("output", 0, "upper_add")

	var tree := AnimationTree.new()
	tree.name = "FighterAnimationTree"
	tree.tree_root = blend_tree
	tree.anim_player = NodePath("../FighterAnimationPlayer")
	tree.root_node = NodePath("..")
	tree.active = rig.is_inside_tree()
	rig.add_child(tree)
	tree.set("parameters/upper_add/add_amount", 0.0)
	tree.set("parameters/state_machine/locomotion/blend_position", Vector2.ZERO)

	if not rig.is_inside_tree():
		rig.tree_entered.connect(
			func():
				if is_instance_valid(tree):
					_bind_unique_skeleton_owner(rig)
					tree.active = true,
			CONNECT_ONE_SHOT
		)

	rig.set_meta("skeleton_profile", get_humanoid_profile())
	rig.set_meta("bone_map", get_shared_bone_map())
	rig.set_meta("anim_tree", tree)
	rig.set_meta("anim_state_machine_state", "idle")
	rig.set_meta("anim_locomotion_blend", Vector2.ZERO)
	rig.set_meta("anim_upper_add_amount", 0.0)
	if bound_skel != null:
		rig.set_meta("retargeted_skeleton", bound_skel)
	return tree


static func map_combat_state_to_tree(state: String) -> String:
	var s := state.to_lower()
	if s == "" or s == "idle":
		return "idle"
	if s == "ko" or s == "dead" or s == "down":
		return "ko"
	if s == "grounded":
		return "grounded"
	if s == "wakeup":
		return "wakeup"
	if s == "grabbed":
		return "grabbed"
	if s == "charge_heavy":
		return "charge_heavy"
	if s == "victory":
		return "victory"
	if s == "intro":
		return "intro"
	if s == "taunt":
		return "taunt"
	if s == "hover_idle":
		return "hover_idle"
	if s == "hover_move":
		return "hover_move"
	if s == "overdrive" or s == "overdrive_pose" or s == "super_art" or s == "jankie_link":
		return "overdrive"
	if s == "block" or s == "guard":
		return "block"
	if s == "hit_low":
		return "hit_low"
	if s == "hit_heavy":
		return "hit_heavy"
	if s == "hit_air":
		return "hit_air"
	if s == "hit" or s == "hit_light" or s.begins_with("hit_") or s == "stun" or s == "guard_broken":
		return "hit"
	if s == "jump" or s == "air" or s == "launch":
		return "jump"
	if (
		s == "locomotion"
		or s == "run"
		or s == "walk"
		or s == "walk_back"
		or s == "strafe_l"
		or s == "strafe_r"
		or s == "dash_step"
	):
		return "locomotion"
	if ATTACK_STATES.has(s):
		return "attack"
	return "idle"


static func _resolve_locomotion_blend_position(combat_state: String, anim_meta: Dictionary) -> Vector2:
	if anim_meta.has("move_dir") and anim_meta["move_dir"] is Vector2:
		var v: Vector2 = anim_meta["move_dir"] as Vector2
		if v.length_squared() > 0.0001:
			return v.normalized() if v.length() > 1.0 else v
	if anim_meta.has("move_forward") or anim_meta.has("move_right"):
		var v2 := Vector2(float(anim_meta.get("move_right", 0.0)), float(anim_meta.get("move_forward", 0.0)))
		if v2.length_squared() > 0.0001:
			return v2.normalized() if v2.length() > 1.0 else v2
	match combat_state.to_lower():
		"run", "walk", "dash_step":
			return Vector2(0.0, 1.0)
		"walk_back":
			return Vector2(0.0, -1.0)
		"strafe_l":
			return Vector2(-1.0, 0.0)
		"strafe_r":
			return Vector2(1.0, 0.0)
		_:
			return Vector2.ZERO


static func _compute_upper_add_amount(target: String, anim_meta: Dictionary) -> float:
	var is_hit := target == "hit" or target == "hit_low" or target == "hit_heavy" or target == "hit_air"
	if is_hit:
		var strength_str := str(anim_meta.get("hit_strength", "light")).to_lower()
		var base_weight := 0.72 if strength_str == "heavy" else (0.50 if strength_str == "medium" else 0.30)
		if target == "hit_heavy" and strength_str == "light":
			base_weight = 0.72
		var hit_progress := clampf(float(anim_meta.get("hit_progress", 0.25)), 0.0, 1.0)
		var decay := clampf(1.0 - hit_progress * 0.75, 0.15, 1.0)
		var side_boost := 1.0 + absf(clampf(float(anim_meta.get("hit_side", 0.0)), -1.0, 1.0)) * 0.10
		return clampf(base_weight * decay * side_boost, 0.0, 1.0)
	if target == "block":
		var guard_recoil := clampf(float(anim_meta.get("guard_recoil", 0.0)), 0.0, 1.0)
		if guard_recoil > 0.001:
			return clampf(guard_recoil * 0.55, 0.0, 1.0)
	return 0.0


static func set_upper_body_add_amount(rig: Node3D, amount: float) -> void:
	if rig == null:
		return
	var clamped := clampf(amount, 0.0, 1.0)
	rig.set_meta("anim_upper_add_amount", clamped)
	if not rig.has_meta("anim_tree"):
		return
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree
	if tree != null and is_instance_valid(tree):
		tree.set("parameters/upper_add/add_amount", clamped)


static func travel_state(rig: Node3D, combat_state: String, anim_meta: Dictionary = {}) -> String:
	if rig == null:
		return "idle"
	var target := map_combat_state_to_tree(combat_state)
	var is_floater := bool(anim_meta.get("is_floater", str(rig.get_meta("char_id", "")) == "manuelito"))
	if is_floater:
		if target == "idle":
			target = "hover_idle"
		elif target == "locomotion":
			target = "hover_move"

	if target == "hit":
		if bool(anim_meta.get("hit_airborne", false)):
			target = "hit_air"
		elif bool(anim_meta.get("hit_low", false)):
			target = "hit_low"
		elif str(anim_meta.get("hit_strength", "")).to_lower() == "heavy":
			target = "hit_heavy"

	var prev := str(rig.get_meta("anim_state_machine_state", "idle"))
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree if rig.has_meta("anim_tree") else null

	if target == "locomotion":
		var blend_pos := _resolve_locomotion_blend_position(combat_state, anim_meta)
		rig.set_meta("anim_locomotion_blend", blend_pos)
		if tree != null and is_instance_valid(tree):
			tree.set("parameters/state_machine/locomotion/blend_position", blend_pos)

	var upper_amount := _compute_upper_add_amount(target, anim_meta)
	set_upper_body_add_amount(rig, upper_amount)

	if target == prev:
		return target
	rig.set_meta("anim_state_machine_state", target)
	if tree != null and is_instance_valid(tree) and tree.active:
		var playback: Variant = tree.get("parameters/state_machine/playback")
		if not (playback is AnimationNodeStateMachinePlayback):
			playback = tree.get("parameters/playback")
		if playback is AnimationNodeStateMachinePlayback:
			(playback as AnimationNodeStateMachinePlayback).travel(target)
	return target
