class_name CharacterRigProfile
extends RefCounted

## Rig condiviso & retargeting 2026 per i 7 Fighter ufficiali Beta (v1.9):
##   - SkeletonProfileHumanoid + BoneMap condivisi
##   - AnimationPlayer + AnimationTree (AnimationNodeStateMachine per 7 stati base +
##     AnimationNodeOneShot/AnimationNodeTimeScale per le clip d'attacco + AnimationNodeAdd2 hit-flinch)
##   - Transizioni pulite con xfade_time = 0.12s attivate solo quando il rig entra nell'albero.

const STATE_NAMES: Array[String] = ["idle", "run", "block", "hit", "jump", "overdrive", "ko"]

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

const ATTACK_CLIP_FALLBACKS: Dictionary = {
	# 19 non-exact attack anim keys from the 7 official fighter .tres files
	"cast_rune": "occult_nova",
	"cast_wave": "occult_nova",
	"dash_knee": "kick_high",
	"dash_slash": "slash_h",
	"grab_throw": "uppercut",
	"gun_blast": "gun_shot",
	"gun_rail_beam": "gun_shot",
	"gun_spin": "gun_shot",
	"hook_l": "jab_l",
	"hook_r": "jab_r",
	"occult_palm_slash": "occult_nova",
	"occult_whip_arc": "occult_nova",
	"overhead_slam": "sans_quake_slam",
	"sans_bone_upper": "uppercut",
	"sans_shoulder_ram": "jab_r",
	"spin_kick": "kick_high",
	"spin_slash": "slash_h",
	"sweep_low": "kick_high",
	"tentacle_whip": "slash_h",
	# Legacy / auxiliary combat keys
	"charge_heavy": "uppercut",
	"elbow_l": "jab_l",
	"ground_pound": "sans_quake_slam",
	"iaido_draw": "slash_h",
	"palm_r": "jab_r",
	"slash_v": "slash_h",
}

const ONESHOT_FADEIN_TIME: float = 0.05
const ONESHOT_FADEOUT_TIME: float = 0.08
const ONESHOT_PROGRESS_RESET_EPS: float = 0.08
const MIN_ONESHOT_TIME_SCALE: float = 0.35
const MAX_ONESHOT_TIME_SCALE: float = 3.0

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
	for cname in ATTACK_CLIP_NAMES:
		var canim := Animation.new()
		canim.length = 0.5
		canim.loop_mode = Animation.LOOP_NONE
		fallback.add_animation(cname, canim)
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

	# Connect idle <-> every other locomotion/status state, plus common combat transitions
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
		["run", "jump"],
		["hit", "ko"],
		["block", "hit"],
	]:
		var tr := AnimationNodeStateMachineTransition.new()
		tr.xfade_time = 0.10
		sm.add_transition(str(pair[0]), str(pair[1]), tr)

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "idle", start_tr)

	var default_move_clip: StringName = &"jab_r" if shared_lib.has_animation("jab_r") else &"attack"
	var move_clip := AnimationNodeAnimation.new()
	move_clip.animation = default_move_clip

	var move_scale := AnimationNodeTimeScale.new()

	var move_oneshot := AnimationNodeOneShot.new()
	move_oneshot.fadein_time = ONESHOT_FADEIN_TIME
	move_oneshot.fadeout_time = ONESHOT_FADEOUT_TIME
	move_oneshot.autorestart = false

	var upper_anim := AnimationNodeAnimation.new()
	upper_anim.animation = "hit_flinch_upper" if shared_lib.has_animation("hit_flinch_upper") else "hit"

	var upper_add := AnimationNodeAdd2.new()
	upper_add.filter_enabled = true
	for track_path in UPPER_BODY_FILTER_TRACKS:
		upper_add.set_filter_path(NodePath(track_path), true)

	var blend_tree := AnimationNodeBlendTree.new()
	blend_tree.add_node("state_machine", sm, Vector2(-420.0, 0.0))
	blend_tree.add_node("move_clip", move_clip, Vector2(-620.0, 180.0))
	blend_tree.add_node("move_scale", move_scale, Vector2(-420.0, 180.0))
	blend_tree.add_node("move_oneshot", move_oneshot, Vector2(-180.0, 60.0))
	blend_tree.add_node("upper_layer", upper_anim, Vector2(-180.0, 240.0))
	blend_tree.add_node("upper_add", upper_add, Vector2(80.0, 100.0))
	blend_tree.connect_node("move_scale", 0, "move_clip")
	blend_tree.connect_node("move_oneshot", 0, "state_machine")
	blend_tree.connect_node("move_oneshot", 1, "move_scale")
	blend_tree.connect_node("upper_add", 0, "move_oneshot")
	blend_tree.connect_node("upper_add", 1, "upper_layer")
	blend_tree.connect_node("output", 0, "upper_add")

	var tree := AnimationTree.new()
	tree.name = "FighterAnimationTree"
	tree.tree_root = blend_tree
	tree.anim_player = NodePath("../FighterAnimationPlayer")
	tree.root_node = NodePath("..")
	tree.active = rig.is_inside_tree()
	rig.add_child(tree)
	tree.set("parameters/move_scale/scale", 1.0)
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
	rig.set_meta("anim_player", ap)
	rig.set_meta("anim_move_clip_node", move_clip)
	rig.set_meta("anim_state_machine_state", "idle")
	rig.set_meta("anim_oneshot_active", false)
	rig.set_meta("anim_oneshot_clip", "")
	rig.set_meta("anim_oneshot_state", "")
	rig.set_meta("anim_oneshot_last_progress", -1.0)
	rig.set_meta("anim_oneshot_clip_length", 0.5)
	rig.set_meta("anim_oneshot_time_scale", 1.0)
	rig.set_meta("anim_resolved_clip", "idle")
	if bound_skel != null:
		rig.set_meta("retargeted_skeleton", bound_skel)
	return tree


static func map_combat_state_to_tree(state: String) -> String:
	var s := state.to_lower()
	if s == "ko" or s == "dead" or s == "down":
		return "ko"
	if s == "overdrive" or s == "overdrive_pose" or s == "super_art" or s == "jankie_link":
		return "overdrive"
	if s == "block" or s == "guard":
		return "block"
	if s == "hit" or s.begins_with("hit_") or s == "stun" or s == "guard_broken":
		return "hit"
	if s == "jump" or s == "air" or s == "launch":
		return "jump"
	if s == "run" or s == "walk" or s == "walk_back" or s == "strafe_l" or s == "strafe_r" or s == "dash_step":
		return "run"
	if s == "idle" or s == "victory" or s == "" or s == "neutral":
		return "idle"
	return "attack"


static func _find_exact_clip_in_player(ap: AnimationPlayer, key: String) -> String:
	if ap == null or key.is_empty():
		return ""
	if ap.has_animation(key):
		return key
	var libs: Array[StringName] = ap.get_animation_library_list()
	if libs.size() <= 1:
		return ""
	for lib_name: StringName in libs:
		if lib_name == &"":
			continue
		var lib: AnimationLibrary = ap.get_animation_library(lib_name)
		if lib != null and lib.has_animation(key):
			return String(lib_name) + "/" + key
	return ""


static func _resolve_attack_clip_for_player(ap: AnimationPlayer, combat_state: String) -> String:
	var key := combat_state.to_lower()
	var exact := _find_exact_clip_in_player(ap, key)
	if not exact.is_empty():
		return exact

	var mapped: String = str(ATTACK_CLIP_FALLBACKS.get(key, ""))
	if not mapped.is_empty():
		var mapped_exact := _find_exact_clip_in_player(ap, mapped)
		if not mapped_exact.is_empty():
			return mapped_exact

	var heuristic := "jab_r"
	if key.find("gun") != -1 or key.find("shoot") != -1 or key.find("rail") != -1:
		heuristic = "gun_shot"
	elif key.find("chainsaw") != -1 or key.find("saw") != -1:
		heuristic = "chainsaw_rip"
	elif key.find("occult") != -1 or key.find("cast") != -1 or key.find("rune") != -1 or key.find("nova") != -1:
		heuristic = "occult_nova"
	elif key.find("slam") != -1 or key.find("quake") != -1 or key.find("pound") != -1:
		heuristic = "sans_quake_slam"
	elif key.find("slash") != -1 or key.find("whip") != -1 or key.find("blade") != -1 or key.find("katana") != -1:
		heuristic = "slash_h"
	elif key.find("kick") != -1 or key.find("knee") != -1 or key.find("sweep") != -1:
		heuristic = "kick_high"
	elif key.find("upper") != -1 or key.find("grab") != -1 or key.find("throw") != -1:
		heuristic = "uppercut"
	elif key.ends_with("_l") or key.find("left") != -1:
		heuristic = "jab_l"

	var heur_exact := _find_exact_clip_in_player(ap, heuristic)
	if not heur_exact.is_empty():
		return heur_exact
	var jab_exact := _find_exact_clip_in_player(ap, "jab_r")
	if not jab_exact.is_empty():
		return jab_exact
	return "attack"


static func resolve_attack_clip(rig: Node3D, combat_state: String) -> String:
	var ap: AnimationPlayer = null
	if rig != null:
		if rig.has_meta("anim_player"):
			ap = rig.get_meta("anim_player") as AnimationPlayer
		if ap == null or not is_instance_valid(ap):
			ap = rig.get_node_or_null("FighterAnimationPlayer") as AnimationPlayer
	return _resolve_attack_clip_for_player(ap, combat_state)


static func set_upper_body_add_amount(rig: Node3D, amount: float) -> void:
	if rig == null or not rig.has_meta("anim_tree"):
		return
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree
	if tree != null and is_instance_valid(tree):
		tree.set("parameters/upper_add/add_amount", clampf(amount, 0.0, 1.0))


static func travel_state(
	rig: Node3D,
	combat_state: String,
	move_progress: float = -1.0,
	move_duration: float = 0.0,
) -> String:
	if rig == null:
		return "idle"
	var target := map_combat_state_to_tree(combat_state)
	var prev_sm := str(rig.get_meta("anim_state_machine_state", "idle"))
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree if rig.has_meta("anim_tree") else null
	var tree_ready: bool = tree != null and is_instance_valid(tree) and tree.active

	if target == "hit":
		set_upper_body_add_amount(rig, 0.35)
	elif prev_sm == "hit":
		set_upper_body_add_amount(rig, 0.0)

	if target == "attack":
		var ap: AnimationPlayer = (
			(
				rig.get_meta("anim_player") as AnimationPlayer
				if rig.has_meta("anim_player")
				else rig.get_node_or_null("FighterAnimationPlayer")
			)
			as AnimationPlayer
		)
		var resolved_clip := _resolve_attack_clip_for_player(ap, combat_state)
		var was_active: bool = bool(rig.get_meta("anim_oneshot_active", false))
		var prev_clip: String = str(rig.get_meta("anim_oneshot_clip", ""))
		var prev_state: String = str(rig.get_meta("anim_oneshot_state", ""))
		var prev_prog: float = float(rig.get_meta("anim_oneshot_last_progress", -1.0))
		var prog_reset: bool = (
			move_progress >= 0.0 and prev_prog >= 0.0 and move_progress < prev_prog - ONESHOT_PROGRESS_RESET_EPS
		)
		var oneshot_running: bool = tree_ready and bool(tree.get("parameters/move_oneshot/active"))
		var restarted_at_zero: bool = move_progress >= 0.0 and move_progress <= 0.05 and not oneshot_running
		var should_fire: bool = (
			(not was_active)
			or resolved_clip != prev_clip
			or combat_state != prev_state
			or prog_reset
			or restarted_at_zero
		)

		if prev_sm == "hit" or prev_sm == "ko":
			rig.set_meta("anim_state_machine_state", "idle")
			if tree_ready:
				var pb_idle: Variant = tree.get("parameters/state_machine/playback")
				if pb_idle is AnimationNodeStateMachinePlayback:
					(pb_idle as AnimationNodeStateMachinePlayback).travel("idle")

		if should_fire:
			var move_clip_node: AnimationNodeAnimation = (
				rig.get_meta("anim_move_clip_node") as AnimationNodeAnimation
				if rig.has_meta("anim_move_clip_node")
				else null
			)
			if move_clip_node != null:
				move_clip_node.animation = StringName(resolved_clip)

			var clip_len: float = 0.5
			if ap != null and is_instance_valid(ap) and ap.has_animation(resolved_clip):
				var anim_res: Animation = ap.get_animation(resolved_clip)
				if anim_res != null and anim_res.length > 0.01:
					clip_len = anim_res.length
			var time_scale: float = 1.0
			if move_duration > 0.05:
				time_scale = clampf(clip_len / move_duration, MIN_ONESHOT_TIME_SCALE, MAX_ONESHOT_TIME_SCALE)

			rig.set_meta("anim_oneshot_active", true)
			rig.set_meta("anim_oneshot_clip", resolved_clip)
			rig.set_meta("anim_oneshot_state", combat_state)
			rig.set_meta("anim_oneshot_clip_length", clip_len)
			rig.set_meta("anim_oneshot_time_scale", time_scale)
			rig.set_meta("anim_resolved_clip", resolved_clip)

			if tree_ready:
				tree.set("parameters/move_scale/scale", time_scale)
				tree.set("parameters/move_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

		if move_progress >= 0.0:
			rig.set_meta("anim_oneshot_last_progress", move_progress)
		return resolved_clip

	# Non-attack base state: fade out any active one-shot clip cleanly within ONESHOT_FADEOUT_TIME (0.10s)
	var oneshot_was_active: bool = bool(rig.get_meta("anim_oneshot_active", false))
	if oneshot_was_active or (tree_ready and bool(tree.get("parameters/move_oneshot/active"))):
		if tree_ready:
			tree.set("parameters/move_oneshot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
		rig.set_meta("anim_oneshot_active", false)
		rig.set_meta("anim_oneshot_state", "")
		rig.set_meta("anim_oneshot_last_progress", -1.0)

	rig.set_meta("anim_resolved_clip", target)
	if target == prev_sm:
		return target
	rig.set_meta("anim_state_machine_state", target)
	if tree_ready:
		var playback: Variant = tree.get("parameters/state_machine/playback")
		if not (playback is AnimationNodeStateMachinePlayback):
			playback = tree.get("parameters/playback")
		if playback is AnimationNodeStateMachinePlayback:
			(playback as AnimationNodeStateMachinePlayback).travel(target)
	return target
