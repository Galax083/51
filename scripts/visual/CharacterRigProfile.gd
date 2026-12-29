class_name CharacterRigProfile
extends RefCounted

## Rig condiviso & retargeting 2026 per i 7 Fighter ufficiali Beta (v1.9):
##   - SkeletonProfileHumanoid + BoneMap condivisi
##   - AnimationPlayer + AnimationTree (AnimationNodeStateMachine) leggero con 8 stati base
##   - Transizioni pulite con xfade_time = 0.12s attivate solo quando il rig entra nell'albero.

const STATE_NAMES: Array[String] = ["idle", "run", "attack", "block", "hit", "jump", "overdrive", "ko"]
const OVERDRIVE_ANIM_STATES: Dictionary = {
	"overdrive_pose": true,
	"super_art": true,
	"jankie_link": true,
	"jl_aledez_rail": true,
	"jl_dazz_frenzy": true,
	"jl_manuelito_pact": true,
	"jl_nasty_echo": true,
	"jl_sans_nightfall": true,
	"jl_sans_bone_storm": true,
	"jl_sonny_nightmare": true,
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
			return _shared_anim_library
	var fallback := AnimationLibrary.new()
	for sname in STATE_NAMES:
		var anim := Animation.new()
		anim.length = 0.6
		if sname == "idle" or sname == "run" or sname == "block":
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
		sm.add_node(sname, node, Vector2(float(i % 4) * 140.0, float(i / 4) * 100.0))

	# Connect idle <-> every other state, and allow common combat transitions
	for sname in STATE_NAMES:
		if sname == "idle":
			continue
		var tr_to := AnimationNodeStateMachineTransition.new()
		tr_to.xfade_time = 0.12
		sm.add_transition("idle", sname, tr_to)
		var tr_back := AnimationNodeStateMachineTransition.new()
		tr_back.xfade_time = 0.12
		sm.add_transition(sname, "idle", tr_back)

	for pair in [
		["run", "attack"],
		["attack", "run"],
		["run", "jump"],
		["jump", "attack"],
		["attack", "overdrive"],
		["attack", "hit"],
		["hit", "ko"],
		["block", "hit"],
		["block", "attack"],
	]:
		var tr := AnimationNodeStateMachineTransition.new()
		tr.xfade_time = 0.10
		sm.add_transition(str(pair[0]), str(pair[1]), tr)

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
	if bound_skel != null:
		rig.set_meta("retargeted_skeleton", bound_skel)
	return tree


static func map_combat_state_to_tree(state: String) -> String:
	var s := state.to_lower()
	if s == "ko" or s == "dead" or s == "down":
		return "ko"
	if OVERDRIVE_ANIM_STATES.has(s):
		return "overdrive"
	if s == "block" or s == "guard":
		return "block"
	if s == "hit" or s.begins_with("hit_") or s == "stun" or s == "guard_broken":
		return "hit"
	if s == "jump" or s == "air" or s == "launch":
		return "jump"
	if s == "run" or s == "walk" or s == "walk_back" or s == "strafe_l" or s == "strafe_r" or s == "dash_step":
		return "run"
	if s == "idle" or s == "victory" or s == "":
		return "idle"
	return "attack"


static func set_upper_body_add_amount(rig: Node3D, amount: float) -> void:
	if rig == null or not rig.has_meta("anim_tree"):
		return
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree
	if tree != null and is_instance_valid(tree):
		tree.set("parameters/upper_add/add_amount", clampf(amount, 0.0, 1.0))


static func travel_state(rig: Node3D, combat_state: String) -> String:
	if rig == null:
		return "idle"
	var target := map_combat_state_to_tree(combat_state)
	var prev := str(rig.get_meta("anim_state_machine_state", "idle"))
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree if rig.has_meta("anim_tree") else null
	if target == "hit":
		set_upper_body_add_amount(rig, 0.35)
	elif prev == "hit":
		set_upper_body_add_amount(rig, 0.0)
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
