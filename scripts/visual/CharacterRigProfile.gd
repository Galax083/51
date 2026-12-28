class_name CharacterRigProfile
extends RefCounted

## Rig condiviso & retargeting 2026 per i 7 Fighter ufficiali Beta (v1.9):
##   - SkeletonProfileHumanoid + BoneMap condivisi
##   - AnimationPlayer + AnimationTree (AnimationNodeStateMachine) leggero con 8 stati base
##   - Transizioni pulite con xfade_time = 0.12s attivate solo quando il rig entra nell'albero.

const STATE_NAMES: Array[String] = [
	"idle", "run", "attack", "block", "hit", "jump", "overdrive", "ko"
]

static var _humanoid_profile: SkeletonProfileHumanoid = null
static var _shared_bone_map: BoneMap = null

static func get_humanoid_profile() -> SkeletonProfileHumanoid:
	if _humanoid_profile == null:
		_humanoid_profile = SkeletonProfileHumanoid.new()
	return _humanoid_profile

static func get_shared_bone_map() -> BoneMap:
	if _shared_bone_map == null:
		var bm := BoneMap.new()
		bm.profile = get_humanoid_profile()
		var mapping := {
			"Hips": "BodyPivot",
			"Spine": "BodyPivot",
			"Head": "HeadPivot",
			"LeftUpperArm": "LeftArm",
			"LeftLowerArm": "LeftForearm",
			"RightUpperArm": "RightArm",
			"RightLowerArm": "RightForearm",
			"LeftUpperLeg": "LeftLeg",
			"LeftLowerLeg": "LeftShin",
			"RightUpperLeg": "RightLeg",
			"RightLowerLeg": "RightShin",
			"LeftHand": "LeftWeaponSocket",
			"RightHand": "RightWeaponSocket",
		}
		for profile_bone in mapping.keys():
			bm.set_skeleton_bone_name(str(profile_bone), str(mapping[profile_bone]))
		_shared_bone_map = bm
	return _shared_bone_map

static func _build_shared_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for sname in STATE_NAMES:
		var anim := Animation.new()
		anim.length = 0.6
		if sname == "idle" or sname == "run" or sname == "block":
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE
		lib.add_animation(sname, anim)
	return lib

static func attach_animation_tree(rig: Node3D) -> AnimationTree:
	if rig == null:
		return null
	var existing := rig.get_node_or_null("FighterAnimationTree") as AnimationTree
	if existing != null:
		return existing

	var ap := AnimationPlayer.new()
	ap.name = "FighterAnimationPlayer"
	ap.add_animation_library("", _build_shared_library())
	rig.add_child(ap)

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
		["run", "attack"], ["attack", "run"],
		["run", "jump"], ["jump", "attack"],
		["attack", "overdrive"], ["attack", "hit"],
		["hit", "ko"], ["block", "hit"], ["block", "attack"],
	]:
		var tr := AnimationNodeStateMachineTransition.new()
		tr.xfade_time = 0.10
		sm.add_transition(str(pair[0]), str(pair[1]), tr)

	var tree := AnimationTree.new()
	tree.name = "FighterAnimationTree"
	tree.tree_root = sm
	tree.anim_player = NodePath("../FighterAnimationPlayer")
	tree.active = rig.is_inside_tree()
	rig.add_child(tree)

	if not rig.is_inside_tree():
		rig.tree_entered.connect(func():
			if is_instance_valid(tree):
				tree.active = true
		, CONNECT_ONE_SHOT)

	rig.set_meta("skeleton_profile", get_humanoid_profile())
	rig.set_meta("bone_map", get_shared_bone_map())
	rig.set_meta("anim_tree", tree)
	rig.set_meta("anim_state_machine_state", "idle")
	return tree

static func map_combat_state_to_tree(state: String) -> String:
	var s := state.to_lower()
	if s == "ko" or s == "dead" or s == "down":
		return "ko"
	if s == "overdrive_pose" or s == "super_art" or s == "jankie_link":
		return "overdrive"
	if s == "block" or s == "guard":
		return "block"
	if s == "hit" or s == "stun" or s == "guard_broken":
		return "hit"
	if s == "jump" or s == "air" or s == "launch":
		return "jump"
	if s == "run" or s == "walk" or s == "walk_back" or s == "strafe_l" or s == "strafe_r" or s == "dash_step":
		return "run"
	if s == "idle" or s == "victory" or s == "":
		return "idle"
	return "attack"

static func travel_state(rig: Node3D, combat_state: String) -> String:
	if rig == null:
		return "idle"
	var target := map_combat_state_to_tree(combat_state)
	var prev := str(rig.get_meta("anim_state_machine_state", "idle"))
	if target == prev:
		return target
	rig.set_meta("anim_state_machine_state", target)
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree if rig.has_meta("anim_tree") else null
	if tree != null and is_instance_valid(tree) and tree.active:
		var playback: Variant = tree.get("parameters/playback")
		if playback is AnimationNodeStateMachinePlayback:
			(playback as AnimationNodeStateMachinePlayback).travel(target)
	return target
