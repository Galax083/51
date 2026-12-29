class_name CharacterRigProfile
extends RefCounted

## Rig condiviso & retargeting 2026 per i 7 Fighter ufficiali Beta (v1.9+):
##   - SkeletonProfileHumanoid + BoneMap condivisi
##   - AnimationPlayer + AnimationTree (AnimationNodeStateMachine) con tutti i 17 clip full-body
##   - Transizioni dirette 1-hop (0.06s-0.10s), AnimationNodeTimeScale e restart pulito su clip non-loop.

const STATE_NAMES: Array[String] = ["idle", "run", "attack", "block", "hit", "jump", "overdrive", "ko"]
const ATTACK_CLIP_NAMES: Array[String] = [
	"jab_l",
	"jab_r",
	"uppercut",
	"kick_high",
	"slash_h",
	"gun_shot",
	"occult_nova",
	"sans_quake_slam",
	"chainsaw_rip",
]
const COMBAT_HUBS: Array[String] = ["idle", "run", "block", "hit", "jump", "overdrive", "ko"]
const LOOPING_STATES: Array[String] = ["idle", "run", "block"]
const ATTACK_CLIP_ALIASES: Dictionary = {
	"hook_l": "jab_l",
	"elbow_l": "jab_l",
	"hook_r": "jab_r",
	"palm_r": "jab_r",
	"sans_bone_upper": "uppercut",
	"kick_r": "kick_high",
	"kick_l": "kick_high",
	"kick_low": "kick_high",
	"spin_kick": "kick_high",
	"sweep_low": "kick_high",
	"dash_knee": "kick_high",
	"dash_slash": "slash_h",
	"iaido_draw": "slash_h",
	"spin_slash": "slash_h",
	"scythe_reap": "slash_h",
	"gun_blast": "gun_shot",
	"gun_spin": "gun_shot",
	"gun_rail_beam": "gun_shot",
	"occult_palm_slash": "occult_nova",
	"occult_whip_arc": "occult_nova",
	"cast_rune": "occult_nova",
	"cast_wave": "occult_nova",
	"grimoire_beam": "occult_nova",
	"overhead_slam": "sans_quake_slam",
	"ground_pound": "sans_quake_slam",
	"slam_double": "sans_quake_slam",
	"sans_shoulder_ram": "sans_quake_slam",
	"slash_v": "chainsaw_rip",
}
const CLIP_IMPACT_RATIO: float = 0.35
const CLIP_ACTIVE_END_RATIO: float = 0.65
const TIME_SCALE_MIN: float = 0.35
const TIME_SCALE_MAX: float = 2.75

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


static func get_all_state_names() -> Array[String]:
	var all_names: Array[String] = []
	all_names.append_array(STATE_NAMES)
	all_names.append_array(ATTACK_CLIP_NAMES)
	return all_names


static func is_attack_state(state_name: String) -> bool:
	return state_name == "attack" or state_name in ATTACK_CLIP_NAMES


static func _build_shared_library() -> AnimationLibrary:
	if _shared_anim_library != null:
		return _shared_anim_library
	if ResourceLoader.exists(SHARED_ANIM_PACK_PATH):
		var res: Resource = load(SHARED_ANIM_PACK_PATH)
		if res is AnimationLibrary:
			_shared_anim_library = res as AnimationLibrary
			return _shared_anim_library
	var fallback := AnimationLibrary.new()
	for sname: String in get_all_state_names():
		var anim := Animation.new()
		anim.length = 0.6
		if sname in LOOPING_STATES:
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
	var all_states: Array[String] = get_all_state_names()
	for i in range(all_states.size()):
		var sname: String = all_states[i]
		var node := AnimationNodeAnimation.new()
		node.animation = sname if shared_lib.has_animation(sname) else "attack"
		sm.add_node(sname, node, Vector2(float(i % 5) * 150.0, float(i / 5) * 100.0))

	# Direct 1-hop transitions between all combat hubs (0.06s-0.10s)
	for from_hub: String in COMBAT_HUBS:
		for to_hub: String in COMBAT_HUBS:
			if from_hub == to_hub:
				continue
			var tr_hub := AnimationNodeStateMachineTransition.new()
			if to_hub == "hit" or to_hub == "block" or to_hub == "ko":
				tr_hub.xfade_time = 0.06
			elif from_hub == "hit" or from_hub == "block":
				tr_hub.xfade_time = 0.08
			else:
				tr_hub.xfade_time = 0.10
			sm.add_transition(from_hub, to_hub, tr_hub)

	# Direct 1-hop transitions between all combat hubs <-> all attack nodes (0.06s-0.08s)
	var attack_nodes: Array[String] = ["attack"]
	attack_nodes.append_array(ATTACK_CLIP_NAMES)
	for hub: String in COMBAT_HUBS:
		for atk: String in attack_nodes:
			var tr_to_atk := AnimationNodeStateMachineTransition.new()
			tr_to_atk.xfade_time = 0.06
			sm.add_transition(hub, atk, tr_to_atk)
			var tr_from_atk := AnimationNodeStateMachineTransition.new()
			tr_from_atk.xfade_time = 0.06 if (hub == "hit" or hub == "block" or hub == "ko") else 0.08
			sm.add_transition(atk, hub, tr_from_atk)

	# Direct 1-hop combo chaining between distinct attack nodes (0.06s)
	for atk_a: String in attack_nodes:
		for atk_b: String in attack_nodes:
			if atk_a == atk_b:
				continue
			var tr_combo := AnimationNodeStateMachineTransition.new()
			tr_combo.xfade_time = 0.06
			sm.add_transition(atk_a, atk_b, tr_combo)

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "idle", start_tr)

	var time_scale := AnimationNodeTimeScale.new()

	var upper_anim := AnimationNodeAnimation.new()
	upper_anim.animation = "hit_flinch_upper" if shared_lib.has_animation("hit_flinch_upper") else "hit"

	var upper_add := AnimationNodeAdd2.new()
	upper_add.filter_enabled = true
	for track_path in UPPER_BODY_FILTER_TRACKS:
		upper_add.set_filter_path(NodePath(track_path), true)

	var blend_tree := AnimationNodeBlendTree.new()
	blend_tree.add_node("state_machine", sm, Vector2(-420.0, 0.0))
	blend_tree.add_node("time_scale", time_scale, Vector2(-180.0, 0.0))
	blend_tree.add_node("upper_layer", upper_anim, Vector2(-180.0, 180.0))
	blend_tree.add_node("upper_add", upper_add, Vector2(80.0, 40.0))
	blend_tree.connect_node("time_scale", 0, "state_machine")
	blend_tree.connect_node("upper_add", 0, "time_scale")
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
	tree.set("parameters/time_scale/scale", 1.0)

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
	rig.set_meta("anim_player", ap)
	rig.set_meta("anim_state_machine_state", "idle")
	rig.set_meta("anim_action_seq", -1)
	rig.set_meta("anim_restart_count", 0)
	if bound_skel != null:
		rig.set_meta("retargeted_skeleton", bound_skel)
	return tree


static func map_combat_state_to_tree(state: String) -> String:
	var s := state.to_lower()
	if s == "ko" or s == "dead" or s == "down" or s == "grounded":
		return "ko"
	if s == "overdrive" or s == "overdrive_pose" or s == "super_art" or s == "jankie_link":
		return "overdrive"
	if s == "block" or s == "guard" or s == "charge_heavy":
		return "block"
	if s == "hit" or s.begins_with("hit_") or s == "stun" or s == "guard_broken" or s == "grabbed":
		return "hit"
	if s == "jump" or s == "air" or s == "launch":
		return "jump"
	if s == "run" or s == "walk" or s == "walk_back" or s == "strafe_l" or s == "strafe_r" or s == "dash_step":
		return "run"
	if s == "idle" or s == "victory" or s == "wakeup" or s == "":
		return "idle"
	if s in ATTACK_CLIP_NAMES:
		return s
	if ATTACK_CLIP_ALIASES.has(s):
		return str(ATTACK_CLIP_ALIASES[s])
	return "attack"


static func set_upper_body_add_amount(rig: Node3D, amount: float) -> void:
	if rig == null or not rig.has_meta("anim_tree"):
		return
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree
	if tree != null and is_instance_valid(tree):
		tree.set("parameters/upper_add/add_amount", clampf(amount, 0.0, 1.0))


static func update_attack_time_scale(
	rig: Node3D, target_state: String, move_progress: float = -1.0, anim_meta: Dictionary = {}
) -> float:
	if rig == null or not rig.has_meta("anim_tree"):
		return 1.0
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree
	if tree == null or not is_instance_valid(tree):
		return 1.0
	var scale_val: float = 1.0
	if is_attack_state(target_state):
		var move_dur: float = float(anim_meta.get("move_duration", 0.0))
		if move_dur > 0.05:
			var ap: AnimationPlayer = (
				(
					rig.get_meta("anim_player") as AnimationPlayer
					if rig.has_meta("anim_player")
					else rig.get_node_or_null("FighterAnimationPlayer")
				)
				as AnimationPlayer
			)
			var clip_len: float = 0.5
			if ap != null and is_instance_valid(ap):
				var clip_name: String = target_state if ap.has_animation(target_state) else "attack"
				if ap.has_animation(clip_name):
					var anim: Animation = ap.get_animation(clip_name)
					if anim != null and anim.length > 0.05:
						clip_len = anim.length
			scale_val = clip_len / move_dur
			var phase_v: Variant = anim_meta.get("phase_ratios", Vector2(-1.0, -1.0))
			if phase_v is Vector2 and move_progress >= 0.0:
				var pr: Vector2 = phase_v as Vector2
				if pr.x > 0.02 and pr.y > pr.x + 0.02 and pr.y < 0.98:
					var mp: float = clampf(move_progress, 0.0, 1.0)
					if mp < pr.x:
						scale_val = (clip_len * CLIP_IMPACT_RATIO) / maxf(0.03, move_dur * pr.x)
					elif mp < pr.y:
						scale_val = (
							(clip_len * (CLIP_ACTIVE_END_RATIO - CLIP_IMPACT_RATIO))
							/ maxf(0.03, move_dur * (pr.y - pr.x))
						)
					else:
						scale_val = (clip_len * (1.0 - CLIP_ACTIVE_END_RATIO)) / maxf(0.03, move_dur * (1.0 - pr.y))
			scale_val = clampf(scale_val, TIME_SCALE_MIN, TIME_SCALE_MAX)
	tree.set("parameters/time_scale/scale", scale_val)
	rig.set_meta("anim_time_scale", scale_val)
	return scale_val


static func travel_state(
	rig: Node3D, combat_state: String, action_seq: int = -1, move_progress: float = -1.0, anim_meta: Dictionary = {}
) -> String:
	if rig == null:
		return "idle"
	var target := map_combat_state_to_tree(combat_state)
	var prev := str(rig.get_meta("anim_state_machine_state", "idle"))
	var prev_seq: int = int(rig.get_meta("anim_action_seq", -1))
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree if rig.has_meta("anim_tree") else null
	if target == "hit":
		set_upper_body_add_amount(rig, 0.35)
	elif prev == "hit":
		set_upper_body_add_amount(rig, 0.0)
	update_attack_time_scale(rig, target, move_progress, anim_meta)

	var is_non_looping: bool = not (target in LOOPING_STATES)
	var should_restart: bool = target == prev and is_non_looping and action_seq >= 0 and action_seq != prev_seq
	if target == prev and not should_restart:
		return target

	rig.set_meta("anim_state_machine_state", target)
	if action_seq >= 0:
		rig.set_meta("anim_action_seq", action_seq)
	if tree != null and is_instance_valid(tree) and tree.active:
		var playback: Variant = tree.get("parameters/state_machine/playback")
		if not (playback is AnimationNodeStateMachinePlayback):
			playback = tree.get("parameters/playback")
		if playback is AnimationNodeStateMachinePlayback:
			var sm_pb: AnimationNodeStateMachinePlayback = playback as AnimationNodeStateMachinePlayback
			if should_restart:
				sm_pb.start(target, true)
				rig.set_meta("anim_restart_count", int(rig.get_meta("anim_restart_count", 0)) + 1)
			else:
				sm_pb.travel(target)
	return target
