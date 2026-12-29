class_name CharacterRigProfile
extends RefCounted

## Rig condiviso & retargeting 2026 per i 7 Fighter ufficiali Beta (v1.9):
##   - SkeletonProfileHumanoid + BoneMap condivisi
##   - AnimationPlayer + AnimationTree (AnimationNodeStateMachine) leggero con 8 stati base
##   - Transizioni pulite con xfade_time = 0.12s attivate solo quando il rig entra nell'albero.

const STATE_NAMES: Array[String] = ["idle", "run", "attack", "block", "hit", "jump", "overdrive", "ko"]

const SHARED_BONE_MAP_PATH: String = "res://resources/rigs/humanoid_bone_map.tres"
const SHARED_ANIM_PACK_PATH: String = "res://assets/studio_3d/animations/humanoid_combat_pack/humanoid_combat_pack.glb"
const FIGHTER_ANIM_PACK_DIR: String = "res://assets/studio_3d/animations/"
const UPPER_BODY_FILTER_TRACKS: Array[String] = [
	"%GeneralSkeleton:Spine",
	"%GeneralSkeleton:Head",
	"%GeneralSkeleton:LeftUpperArm",
	"%GeneralSkeleton:LeftLowerArm",
	"%GeneralSkeleton:LeftHand",
	"%GeneralSkeleton:RightUpperArm",
	"%GeneralSkeleton:RightLowerArm",
	"%GeneralSkeleton:RightHand",
]
const EXTENDED_UPPER_BODY_FILTER_BONES: Array[String] = [
	"Chest",
	"UpperChest",
	"Neck",
	"LeftShoulder",
	"RightShoulder",
]

static var _humanoid_profile: SkeletonProfileHumanoid = null
static var _shared_bone_map: BoneMap = null
static var _shared_anim_library: AnimationLibrary = null
static var _fighter_anim_libraries: Dictionary = {}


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


static func get_upper_body_filter_tracks(skel: Skeleton3D = null, bone_map: BoneMap = null) -> Array[String]:
	var tracks: Array[String] = []
	for track_path: String in UPPER_BODY_FILTER_TRACKS:
		var bone_name: String = track_path.get_slice(":", 1)
		if skel == null or skel.find_bone(bone_name) >= 0:
			tracks.append(track_path)
	var bm: BoneMap = bone_map if bone_map != null else get_shared_bone_map()
	if bm != null:
		for ext_bone: String in EXTENDED_UPPER_BODY_FILTER_BONES:
			var mapped: StringName = bm.get_skeleton_bone_name(StringName(ext_bone))
			if str(mapped) != "" and (skel == null or skel.find_bone(ext_bone) >= 0):
				tracks.append("%GeneralSkeleton:" + ext_bone)
	return tracks


static func _resolve_fighter_pack_path(pack_id: String) -> String:
	var clean: String = pack_id.strip_edges().to_lower()
	if clean.is_empty():
		return ""
	var anims_path: String = "%s%s/%s_anims.glb" % [FIGHTER_ANIM_PACK_DIR, clean, clean]
	if ResourceLoader.exists(anims_path):
		return anims_path
	var bundle_path: String = "%s%s/%s.glb" % [FIGHTER_ANIM_PACK_DIR, clean, clean]
	if ResourceLoader.exists(bundle_path):
		return bundle_path
	return ""


static func resolve_fighter_pack_id(char_id: String, form_id: String = "") -> String:
	var clean_form: String = form_id.strip_edges().to_lower()
	var clean_char: String = char_id.strip_edges().to_lower()
	var candidates: Array[String] = []
	if not clean_form.is_empty():
		candidates.append(clean_form)
		if not clean_char.is_empty() and not clean_form.begins_with(clean_char + "_"):
			candidates.append("%s_%s" % [clean_char, clean_form])
	if not clean_char.is_empty():
		candidates.append(clean_char)
	for candidate: String in candidates:
		if not _resolve_fighter_pack_path(candidate).is_empty():
			return candidate
	return ""


static func _merge_animation_libraries(base_lib: AnimationLibrary, override_lib: AnimationLibrary) -> AnimationLibrary:
	var merged := AnimationLibrary.new()
	if base_lib != null:
		for anim_name: StringName in base_lib.get_animation_list():
			merged.add_animation(anim_name, base_lib.get_animation(anim_name))
	if override_lib != null:
		for anim_name: StringName in override_lib.get_animation_list():
			if merged.has_animation(anim_name):
				merged.remove_animation(anim_name)
			merged.add_animation(anim_name, override_lib.get_animation(anim_name))
	return merged


static func get_animation_library_for_fighter(char_id: String, form_id: String = "") -> AnimationLibrary:
	var base_lib: AnimationLibrary = _build_shared_library()
	var pack_id: String = resolve_fighter_pack_id(char_id, form_id)
	if pack_id.is_empty():
		return base_lib
	if _fighter_anim_libraries.has(pack_id):
		var cached: Variant = _fighter_anim_libraries[pack_id]
		if cached is AnimationLibrary:
			return cached as AnimationLibrary
	var pack_path: String = _resolve_fighter_pack_path(pack_id)
	if not pack_path.is_empty():
		var res: Resource = load(pack_path)
		if res is AnimationLibrary:
			var merged: AnimationLibrary = _merge_animation_libraries(base_lib, res as AnimationLibrary)
			_fighter_anim_libraries[pack_id] = merged
			return merged
	return base_lib


static func _bind_unique_skeleton_owner(rig: Node3D) -> Skeleton3D:
	var gen_skel: Skeleton3D = rig.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if gen_skel != null:
		gen_skel.owner = rig
		gen_skel.unique_name_in_owner = true
		return gen_skel
	return null


static func _add_sm_transition(
	sm: AnimationNodeStateMachine, from_state: String, to_state: String, xfade: float
) -> void:
	if from_state == to_state or sm.has_transition(from_state, to_state):
		return
	var tr := AnimationNodeStateMachineTransition.new()
	tr.xfade_time = xfade
	sm.add_transition(from_state, to_state, tr)


static func attach_animation_tree(rig: Node3D) -> AnimationTree:
	if rig == null:
		return null
	var existing := rig.get_node_or_null("FighterAnimationTree") as AnimationTree
	if existing != null:
		return existing

	var bound_skel: Skeleton3D = _bind_unique_skeleton_owner(rig)
	var char_id: String = str(rig.get_meta("char_id", ""))
	var form_id: String = str(rig.get_meta("form_id", ""))
	var pack_id: String = resolve_fighter_pack_id(char_id, form_id)
	var anim_lib: AnimationLibrary = get_animation_library_for_fighter(char_id, form_id)

	var ap := AnimationPlayer.new()
	ap.name = "FighterAnimationPlayer"
	ap.add_animation_library("", anim_lib)
	rig.add_child(ap)
	ap.root_node = NodePath("..")

	var sm := AnimationNodeStateMachine.new()
	var sm_nodes: Dictionary = {}
	for i in range(STATE_NAMES.size()):
		var sname := STATE_NAMES[i]
		var node := AnimationNodeAnimation.new()
		node.animation = sname
		sm.add_node(sname, node, Vector2(float(i % 4) * 140.0, float(i / 4) * 100.0))
		sm_nodes[sname] = true

	# Connect idle <-> every other core state, and allow common combat transitions
	for sname in STATE_NAMES:
		if sname == "idle":
			continue
		_add_sm_transition(sm, "idle", sname, 0.12)
		_add_sm_transition(sm, sname, "idle", 0.12)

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
		_add_sm_transition(sm, str(pair[0]), str(pair[1]), 0.10)

	# Register fighter signature move clips in the state machine so travel_state plays them directly
	var signature_clips: Array[String] = []
	for anim_sn: StringName in anim_lib.get_animation_list():
		var cname: String = str(anim_sn)
		if cname.is_empty() or sm_nodes.has(cname) or cname == "hit_flinch_upper":
			continue
		signature_clips.append(cname)
	signature_clips.sort()

	for s_idx in range(signature_clips.size()):
		var cname: String = signature_clips[s_idx]
		var snode := AnimationNodeAnimation.new()
		snode.animation = cname
		sm.add_node(cname, snode, Vector2(float(s_idx % 4) * 140.0, 220.0 + float(s_idx / 4) * 90.0))
		sm_nodes[cname] = true
		_add_sm_transition(sm, "idle", cname, 0.08)
		_add_sm_transition(sm, cname, "idle", 0.10)
		_add_sm_transition(sm, "run", cname, 0.08)
		_add_sm_transition(sm, cname, "run", 0.10)
		_add_sm_transition(sm, "attack", cname, 0.08)
		_add_sm_transition(sm, cname, "attack", 0.08)
		_add_sm_transition(sm, "block", cname, 0.08)
		_add_sm_transition(sm, "jump", cname, 0.08)
		_add_sm_transition(sm, cname, "hit", 0.08)
		_add_sm_transition(sm, cname, "overdrive", 0.08)
		_add_sm_transition(sm, cname, "ko", 0.10)

	if signature_clips.size() <= 20:
		for a_clip: String in signature_clips:
			for b_clip: String in signature_clips:
				if a_clip != b_clip:
					_add_sm_transition(sm, a_clip, b_clip, 0.08)

	var start_tr := AnimationNodeStateMachineTransition.new()
	start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "idle", start_tr)

	var upper_anim := AnimationNodeAnimation.new()
	upper_anim.animation = "hit_flinch_upper" if anim_lib.has_animation("hit_flinch_upper") else "hit"

	var upper_add := AnimationNodeAdd2.new()
	upper_add.filter_enabled = true
	for track_path: String in get_upper_body_filter_tracks(bound_skel, get_shared_bone_map()):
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
		var on_entered: Callable = func() -> void:
			if is_instance_valid(tree):
				_bind_unique_skeleton_owner(rig)
				tree.active = true
		rig.tree_entered.connect(on_entered, CONNECT_ONE_SHOT)

	rig.set_meta("skeleton_profile", get_humanoid_profile())
	rig.set_meta("bone_map", get_shared_bone_map())
	rig.set_meta("anim_tree", tree)
	rig.set_meta("anim_pack_id", pack_id if not pack_id.is_empty() else "humanoid_combat_pack")
	rig.set_meta("anim_state_machine_nodes", sm_nodes)
	rig.set_meta("anim_state_machine_state", "idle")
	if bound_skel != null:
		rig.set_meta("retargeted_skeleton", bound_skel)
	return tree


static func map_combat_state_to_tree(state: String, available_nodes: Dictionary = {}) -> String:
	var s := state.to_lower()
	if s == "ko" or s == "dead" or s == "down":
		return "ko"
	if s == "overdrive_pose" or s == "super_art" or s == "jankie_link" or s == "overdrive":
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
	if available_nodes.has(s):
		return s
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
	var sm_nodes: Dictionary = {}
	if rig.has_meta("anim_state_machine_nodes"):
		var raw_nodes: Variant = rig.get_meta("anim_state_machine_nodes")
		if raw_nodes is Dictionary:
			sm_nodes = raw_nodes as Dictionary
	var target := map_combat_state_to_tree(combat_state, sm_nodes)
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
