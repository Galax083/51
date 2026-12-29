extends RefCounted

## Static filesystem and asset-import audit helpers shared by verify_project.gd.


static func read_png_ihdr_size(path: String) -> Vector2i:
	if not FileAccess.file_exists(path):
		return Vector2i(-1, -1)
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return Vector2i(-1, -1)
	var hdr: PackedByteArray = f.get_buffer(24)
	f.close()
	if hdr.size() < 24:
		return Vector2i(-1, -1)
	if (
		hdr[0] != 0x89
		or hdr[1] != 0x50
		or hdr[2] != 0x4E
		or hdr[3] != 0x47
		or hdr[4] != 0x0D
		or hdr[5] != 0x0A
		or hdr[6] != 0x1A
		or hdr[7] != 0x0A
	):
		return Vector2i(-1, -1)
	if hdr[12] != 0x49 or hdr[13] != 0x48 or hdr[14] != 0x44 or hdr[15] != 0x52:
		return Vector2i(-1, -1)
	var w: int = (int(hdr[16]) << 24) | (int(hdr[17]) << 16) | (int(hdr[18]) << 8) | int(hdr[19])
	var h: int = (int(hdr[20]) << 24) | (int(hdr[21]) << 16) | (int(hdr[22]) << 8) | int(hdr[23])
	return Vector2i(w, h)


static func scan_dir(path: String, forbidden: Array, out_found: Array[String]) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if not entry_name.begins_with("."):
			var full := path.path_join(entry_name)
			if dir.current_is_dir():
				scan_dir(full, forbidden, out_found)
			else:
				if forbidden.has(entry_name.get_extension().to_lower()):
					out_found.append(full)
		entry_name = dir.get_next()
	dir.list_dir_end()


static func audit_texture_imports_recursive(path: String, stats: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full := path.path_join(entry)
			if dir.current_is_dir():
				audit_texture_imports_recursive(full, stats)
			else:
				var lower := entry.to_lower()
				if (
					lower.ends_with(".png.import")
					or lower.ends_with(".jpg.import")
					or lower.ends_with(".jpeg.import")
					or lower.ends_with(".webp.import")
				):
					var cfg := ConfigFile.new()
					var err := cfg.load(full)
					var is_ui := full.begins_with("res://assets/ui/")
					if is_ui:
						stats["checked_ui"] = int(stats["checked_ui"]) + 1
						if err != OK:
							(stats["bad_ui"] as Array).append("%s (parse_err=%d)" % [full, err])
						else:
							var ui_mode := int(cfg.get_value("params", "compress/mode", -1))
							var ui_mip := bool(cfg.get_value("params", "mipmaps/generate", false))
							var ui_meta: Variant = cfg.get_value("remap", "metadata", {})
							var ui_vram_ok := (
								(ui_meta is Dictionary) and bool((ui_meta as Dictionary).get("vram_texture", false))
							)
							if ui_mode != 2 or not ui_mip or not ui_vram_ok:
								(stats["bad_ui"] as Array).append(
									"%s (mode=%d mip=%s vram=%s)" % [full, ui_mode, str(ui_mip), str(ui_vram_ok)]
								)
					else:
						stats["checked_3d"] = int(stats["checked_3d"]) + 1
						if err != OK:
							(stats["bad_3d"] as Array).append("%s (parse_err=%d)" % [full, err])
						else:
							var mode := int(cfg.get_value("params", "compress/mode", -1))
							var mip := bool(cfg.get_value("params", "mipmaps/generate", false))
							var norm := int(cfg.get_value("params", "compress/normal_map", 0))
							var meta_var: Variant = cfg.get_value("remap", "metadata", {})
							var vram_ok := (
								(meta_var is Dictionary) and bool((meta_var as Dictionary).get("vram_texture", false))
							)
							var is_normal := (
								("_normal" in lower) or lower.begins_with("normal_") or lower.begins_with("normal.")
							)
							var norm_ok := (not is_normal) or norm == 1
							if mode != 2 or not mip or not vram_ok or not norm_ok:
								(stats["bad_3d"] as Array).append(
									"%s (mode=%d mip=%s vram=%s norm=%d)" % [full, mode, str(mip), str(vram_ok), norm]
								)
		entry = dir.get_next()
	dir.list_dir_end()


static func verify_oneshot_moves_and_stance_overlay(host: Node, check_cb: Callable) -> void:
	var probe_rig: Node3D = CharacterModelBuilder.build_character("aledez")
	host.add_child(probe_rig)
	var tree: AnimationTree = probe_rig.get_node_or_null("FighterAnimationTree") as AnimationTree
	var ap: AnimationPlayer = probe_rig.get_node_or_null("FighterAnimationPlayer") as AnimationPlayer
	var bt: AnimationNodeBlendTree = tree.tree_root as AnimationNodeBlendTree if tree != null else null
	var sm: AnimationNodeStateMachine = (
		bt.get_node("state_machine") as AnimationNodeStateMachine if bt != null else null
	)
	var move_clip_node: AnimationNodeAnimation = (
		bt.get_node("move_clip") as AnimationNodeAnimation if bt != null else null
	)
	var move_scale_node: AnimationNodeTimeScale = (
		bt.get_node("move_scale") as AnimationNodeTimeScale if bt != null else null
	)
	var move_oneshot_node: AnimationNodeOneShot = (
		bt.get_node("move_oneshot") as AnimationNodeOneShot if bt != null else null
	)
	var upper_add_node: AnimationNodeAdd2 = bt.get_node("upper_add") as AnimationNodeAdd2 if bt != null else null

	var graph_ok: bool = (
		tree != null
		and ap != null
		and sm != null
		and not sm.has_node("attack")
		and sm.has_node("idle")
		and sm.has_node("run")
		and sm.has_node("block")
		and sm.has_node("hit")
		and sm.has_node("jump")
		and sm.has_node("overdrive")
		and sm.has_node("ko")
		and move_clip_node != null
		and move_scale_node != null
		and move_oneshot_node != null
		and upper_add_node != null
	)
	check_cb.call(
		graph_ok, "OneShot Rig: AnimationTree wires 7-state SM -> move_oneshot(move_clip+move_scale) -> upper_add"
	)

	# 1. All 9 baked attack clips resolve and play through AnimationNodeOneShot
	var all_9_play_ok: bool = graph_ok
	if graph_ok:
		tree.active = true
		for cname: String in CharacterRigProfile.ATTACK_CLIP_NAMES:
			CharacterRigProfile.travel_state(probe_rig, "idle")
			tree.advance(0.15)
			var res_clip: String = CharacterRigProfile.travel_state(probe_rig, cname, 0.0, 0.45)
			tree.advance(0.05)
			var active_now: bool = bool(tree.get("parameters/move_oneshot/active"))
			if res_clip != cname or move_clip_node.animation != StringName(cname) or not active_now:
				printerr(
					(
						"  [ONESHOT] Clip '%s' failed: res='%s' node='%s' active=%s"
						% [cname, res_clip, str(move_clip_node.animation), str(active_now)]
					)
				)
				all_9_play_ok = false
	check_cb.call(all_9_play_ok, "OneShot Rig: all 9 baked attack clips resolve and play via AnimationNodeOneShot")

	# 2. All 7 official fighter .tres moves: 22 exact matches + 69 mapped attack moves, zero 'attack' fallback
	var exact_matches: int = 0
	var mapped_attacks: int = 0
	var bad_fallback: int = 0
	var used_clips: Dictionary = {}
	for fid: String in GameDatabase.BETA_ROSTER_IDS:
		var fd: FighterData = CombatDatabase.get_fighter_data(fid)
		if fd == null:
			bad_fallback += 1
			continue
		for mv: MoveData in fd.moves:
			if mv == null:
				continue
			if CharacterRigProfile.map_combat_state_to_tree(mv.anim) != "attack":
				continue
			var resolved: String = CharacterRigProfile.resolve_attack_clip(probe_rig, mv.anim)
			if resolved == "attack" or not CharacterRigProfile.ATTACK_CLIP_NAMES.has(resolved):
				printerr("  [ONESHOT] Bad clip resolution for %s/%s (%s) -> %s" % [fid, mv.move_id, mv.anim, resolved])
				bad_fallback += 1
			else:
				used_clips[resolved] = true
				if resolved == mv.anim.to_lower():
					exact_matches += 1
				else:
					mapped_attacks += 1
	check_cb.call(
		(
			bad_fallback == 0
			and exact_matches == 22
			and mapped_attacks == 69
			and used_clips.size() == CharacterRigProfile.ATTACK_CLIP_NAMES.size()
		),
		(
			"OneShot Coverage: 22 exact + 69 mapped moves across 9 clips (exact=%d mapped=%d clips=%d/9 bad=%d)"
			% [exact_matches, mapped_attacks, used_clips.size(), bad_fallback]
		)
	)

	# 3. Auto-discovery of custom AnimationLibrary clips
	var custom_lib := AnimationLibrary.new()
	var custom_anim := Animation.new()
	custom_anim.length = 0.4
	custom_lib.add_animation("custom_finisher", custom_anim)
	ap.add_animation_library("custom_pack", custom_lib)
	var custom_resolved: String = CharacterRigProfile.resolve_attack_clip(probe_rig, "custom_finisher")
	ap.remove_animation_library("custom_pack")
	check_cb.call(
		custom_resolved == "custom_pack/custom_finisher",
		"OneShot Resolver: auto-discovers newly attached AnimationLibrary clips (%s)" % custom_resolved
	)

	# 4. Consecutive same-clip attack retriggering on move_progress reset
	var retrigger_ok: bool = false
	if graph_ok:
		CharacterRigProfile.travel_state(probe_rig, "idle")
		tree.advance(0.15)
		CharacterRigProfile.travel_state(probe_rig, "jab_l", 0.05, 0.35)
		tree.advance(0.05)
		CharacterRigProfile.travel_state(probe_rig, "jab_l", 0.85, 0.35)
		tree.advance(0.35)
		# Chain second identical attack with move_progress reset
		CharacterRigProfile.travel_state(probe_rig, "jab_l", 0.02, 0.35)
		tree.advance(0.05)
		retrigger_ok = bool(tree.get("parameters/move_oneshot/active"))
	check_cb.call(
		retrigger_ok,
		"OneShot Retrigger: consecutive same-clip attacks retrigger cleanly from start on move_progress reset"
	)

	# 5. Mid-attack fade-out into hit/block/jump/ko completes within 0.12s
	var fadeout_ok: bool = graph_ok
	if graph_ok:
		for interrupt_st: String in ["hit", "block", "jump", "ko"]:
			CharacterRigProfile.travel_state(probe_rig, "idle")
			tree.advance(0.15)
			CharacterRigProfile.travel_state(probe_rig, "sans_quake_slam", 0.0, 0.70)
			tree.advance(0.08)
			var was_playing: bool = bool(tree.get("parameters/move_oneshot/active"))
			CharacterRigProfile.travel_state(probe_rig, interrupt_st)
			for _step: int in range(3):
				tree.advance(0.04)
			var still_playing: bool = bool(tree.get("parameters/move_oneshot/active"))
			var hit_add_ok: bool = true
			if interrupt_st == "hit":
				hit_add_ok = is_equal_approx(float(tree.get("parameters/upper_add/add_amount")), 0.35)
			if not was_playing or still_playing or not hit_add_ok:
				printerr(
					(
						"  [ONESHOT] Fade-out failed for '%s': was=%s still=%s hit_add=%s"
						% [interrupt_st, str(was_playing), str(still_playing), str(hit_add_ok)]
					)
				)
				fadeout_ok = false
	check_cb.call(
		fadeout_ok,
		"OneShot Fade-out: hit/block/jump/ko fade out active one-shot within 0.12s while preserving upper_add"
	)
	probe_rig.free()

	# 6. Additive idle_style upper-body posture offsets on all 7 official studio 3D fighters + TipAnchor check
	var stance_all_ok: bool = true
	var style_sigs: Dictionary = {}
	for fid: String in GameDatabase.BETA_ROSTER_IDS:
		var fd: FighterData = CombatDatabase.get_fighter_data(fid)
		var st_style: String = fd.idle_style if fd != null else "boxer"
		var frig: Node3D = CharacterModelBuilder.build_character(fid)
		host.add_child(frig)
		CharacterModelBuilder.animate_rig(frig, "idle", 0.4, st_style, 0.5, 0.0)
		var smod: StudioStanceModifier = frig.get_meta("studio_stance_modifier", null) as StudioStanceModifier
		var mag: float = smod.get_current_stance_magnitude() if smod != null else 0.0
		if smod == null or not smod.active or mag < 0.15:
			printerr("  [STANCE] Missing/zero stance overlay on %s (%s): mag=%.3f" % [fid, st_style, mag])
			stance_all_ok = false
		else:
			style_sigs[st_style] = smod.get_current_offsets_signature()
		if fid == "aledez":
			CharacterModelBuilder.animate_rig(frig, "gun_shot", 0.5, "gunner", 0.45, 0.0)
			var tip_rel: Vector3 = CharacterModelBuilder.get_weapon_tip_global(frig) - frig.global_position
			if tip_rel.z >= -0.25:
				printerr("  [STANCE] AleDez gun_shot TipAnchor misaligned: z=%.2f" % tip_rel.z)
				stance_all_ok = false
		frig.free()
	var distinct_styles_ok: bool = true
	var sig_list: Array[Vector3] = []
	for s_key in style_sigs.keys():
		var sig: Vector3 = style_sigs[s_key] as Vector3
		for prev_sig: Vector3 in sig_list:
			if sig.distance_to(prev_sig) < 0.02:
				distinct_styles_ok = false
		sig_list.append(sig)
	(
		check_cb
		. call(
			stance_all_ok and distinct_styles_ok and style_sigs.size() >= 5,
			(
				"Studio Stance Overlay: all 7 studio 3D fighters show distinct idle_style offsets (%d styles) & valid TipAnchor"
				% style_sigs.size()
			)
		)
	)
