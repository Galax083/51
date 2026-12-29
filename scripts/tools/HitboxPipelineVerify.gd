class_name HitboxPipelineVerify
extends RefCounted

## Headless verification checks for the data-driven 3D hitbox & hurtbox geometry pipeline.


static func run(host: Node, check_fn: Callable) -> void:
	var arena := Node3D.new()
	arena.name = "VerifyHitboxPipelineArena"
	host.add_child(arena)

	var all_ids: Array[String] = [
		"sonny_sawjer",
		"sansqlv_awakened",
		"manuelito",
		"aledez",
		"dazz",
		"nastysean",
		"sansqlv",
	]
	var capsule_keys: Dictionary = {}
	var capsules_match := true
	var weapons_equipped := true
	for fid: String in all_ids:
		var fa := FighterActor.new()
		fa.name = "HbCheck_%s" % fid
		arena.add_child(fa)
		fa.setup(fid, "", false, 8.6)
		var fd: FighterData = fa.fighter_data
		var bcol := fa.find_child("BodyCollision", true, false) as CollisionShape3D
		var bcap := bcol.shape as CapsuleShape3D if bcol != null else null
		var hcol := fa._hurtbox_col
		var hcap := hcol.shape as CapsuleShape3D if hcol != null else null
		if (
			fd == null
			or bcap == null
			or hcap == null
			or not is_equal_approx(bcap.radius, fd.body_radius)
			or not is_equal_approx(bcap.height, fd.body_height)
			or not is_equal_approx(hcap.radius, fd.hurtbox_radius)
			or not is_equal_approx(hcap.height, fd.hurtbox_height)
		):
			capsules_match = false
		else:
			var key := "%.3f_%.3f_%.3f_%.3f" % [bcap.radius, bcap.height, hcap.radius, hcap.height]
			capsule_keys[key] = true
		if fa.weapon_actor == null or not is_instance_valid(fa.weapon_actor) or not fa.weapon_actor.is_equipped():
			weapons_equipped = false
		arena.remove_child(fa)
		fa.free()

	check_fn.call(
		capsules_match and capsule_keys.size() == all_ids.size(),
		(
			"HitboxPipeline: all 7 fighters have distinct non-uniform BodyCollision & Hurtbox capsules (%d unique)"
			% capsule_keys.size()
		)
	)
	check_fn.call(weapons_equipped, "HitboxPipeline: all 7 playable fighters spawn with a valid equipped WeaponActor")

	# AC2: attach_weapon_hitbox builds CapsuleShape3D for goat_skull_totem and distinct BoxShape3D for others
	var cat: Dictionary = WeaponActor.load_catalog(true)
	var test_rig := Node3D.new()
	arena.add_child(test_rig)
	var sock := Marker3D.new()
	sock.name = "Socket_Hand_R"
	test_rig.add_child(sock)
	var totem_hb := CharacterModelBuilder.attach_weapon_hitbox(test_rig, false, cat.get("goat_skull_totem", {}))
	var totem_cs := totem_hb.get_node_or_null("WeaponHitboxShape") as CollisionShape3D if totem_hb else null
	var totem_is_capsule := totem_cs != null and totem_cs.shape is CapsuleShape3D
	var box_sigs: Dictionary = {}
	var box_weapons: Array[String] = ["chainsaw_sawjer", "bone_claws_awakened", "plasma_pistol", "brass_knuckles"]
	var boxes_ok := true
	for wid: String in box_weapons:
		var hb_area := CharacterModelBuilder.attach_weapon_hitbox(test_rig, false, cat.get(wid, {}))
		var cs := hb_area.get_node_or_null("WeaponHitboxShape") as CollisionShape3D if hb_area else null
		var bs := cs.shape as BoxShape3D if cs != null else null
		if bs == null:
			boxes_ok = false
		else:
			var sig := "%s_%s" % [str(bs.size), str(cs.position)]
			box_sigs[sig] = true
	arena.remove_child(test_rig)
	test_rig.free()
	check_fn.call(
		totem_is_capsule and boxes_ok and box_sigs.size() == box_weapons.size(),
		"HitboxPipeline: attach_weapon_hitbox builds CapsuleShape3D for goat_skull_totem and 4 distinct BoxShape3Ds"
	)

	# AC3, AC4, AC5: facing-arc behind-back rejection, chainsaw vs claws/knuckles reach, and damage_bonus + disarm
	var atk := FighterActor.new()
	var def := FighterActor.new()
	arena.add_child(atk)
	arena.add_child(def)
	atk.setup("sonny_sawjer", "", false, 8.6)
	def.setup("nastysean", "", true, 8.6)
	atk.opponent = def
	def.opponent = atk
	atk.global_position = Vector3.ZERO
	atk._rig_mount.rotation.y = 0.0  # Facing -Z

	# Debug mesh mirrors active weapon hitbox shape and offset
	atk.set_debug_boxes_visible(true)
	var dbg_hb := atk._debug_hitbox_mesh
	var active_cs := atk._get_hitbox_collision_shape()
	var dbg_mirrors := (
		dbg_hb != null
		and active_cs != null
		and dbg_hb.mesh is BoxMesh
		and active_cs.shape is BoxShape3D
		and (dbg_hb.mesh as BoxMesh).size.is_equal_approx((active_cs.shape as BoxShape3D).size)
		and dbg_hb.position.is_equal_approx(active_cs.position)
	)
	atk.set_debug_boxes_visible(false)
	check_fn.call(dbg_mirrors, "HitboxPipeline: _debug_hitbox_mesh mirrors active WeaponHitbox shape and offset")

	# AC3: opponent directly behind (+Z) -> zero melee hits across melee moves
	def.reset_for_round(Vector3(0.0, 0.0, 0.9))
	var behind_hp_start := def.hp
	for mid: String in ["m01_light_combo", "m02_heavy_combo", "m03_launcher", "m05_charged_heavy", "m06_low_sweep"]:
		var mv := atk.fighter_data.get_move_by_id(mid)
		if mv != null:
			atk._begin_move_data(mv, false)
			atk._resolve_active_move(1, 1)
	atk.perform_grab()
	atk._resolve_active_move(1, 1)
	atk._release_grab(false)
	check_fn.call(
		is_equal_approx(def.hp, behind_hp_start),
		"HitboxPipeline: attacking opponent directly behind produces zero melee hits (HP=%.1f)" % def.hp
	)

	# AC4: chainsaw tip distance hits with sonny_sawjer, whiffs with bone_claws_awakened & brass_knuckles
	var tip_pos := Vector3(0.38, 0.0, -1.36)
	def.reset_for_round(tip_pos)
	var hp_before_saw := def.hp
	var saw_mv := atk.fighter_data.get_move_by_id("m01_light_combo")
	atk._begin_move_data(saw_mv, false)
	atk._resolve_active_move(1, 1)
	var saw_hit := def.hp < hp_before_saw

	atk.setup("sansqlv_awakened", "", false, 8.6)
	atk.opponent = def
	atk.global_position = Vector3.ZERO
	atk._rig_mount.rotation.y = 0.0
	def.reset_for_round(tip_pos)
	var hp_before_claws := def.hp
	atk._begin_move_data(atk.fighter_data.get_move_by_id("m01_light_combo"), false)
	atk._resolve_active_move(1, 1)
	var claws_whiff := is_equal_approx(def.hp, hp_before_claws)

	atk.setup("nastysean", "", false, 8.6)
	atk.opponent = def
	atk.global_position = Vector3.ZERO
	atk._rig_mount.rotation.y = 0.0
	def.reset_for_round(tip_pos)
	var hp_before_knuckles := def.hp
	atk._begin_move_data(atk.fighter_data.get_move_by_id("m01_light_combo"), false)
	atk._resolve_active_move(1, 1)
	var knuckles_whiff := is_equal_approx(def.hp, hp_before_knuckles)

	check_fn.call(
		saw_hit and claws_whiff and knuckles_whiff,
		"HitboxPipeline: chainsaw_sawjer hits at tip while bone_claws_awakened & brass_knuckles whiff"
	)

	# AC5: damage_bonus applied when equipped, removed on disarm along with weapon hitbox extents
	atk.setup("sonny_sawjer", "", false, 8.6)
	atk.opponent = def
	atk.global_position = Vector3.ZERO
	atk._rig_mount.rotation.y = 0.0
	var armed_cs := atk._get_hitbox_collision_shape()
	var armed_z := (armed_cs.shape as BoxShape3D).size.z if (armed_cs and armed_cs.shape is BoxShape3D) else 0.0
	def.reset_for_round(Vector3(0.0, 0.0, -0.8))
	var dmg_mv := {"dmg": 100.0, "kind": "melee", "sp_gain": 0.0, "jp_gain": 0.0}
	atk.apply_move_to_victim(dmg_mv, def, 1.0, false)
	var armed_dmg := 1000.0 - def.hp

	atk.drop_weapon("guard_break")
	var unarmed_cs := atk._get_hitbox_collision_shape()
	var unarmed_z := (unarmed_cs.shape as BoxShape3D).size.z if (unarmed_cs and unarmed_cs.shape is BoxShape3D) else 0.0
	def.reset_for_round(Vector3(0.0, 0.0, -0.8))
	atk.apply_move_to_victim(dmg_mv, def, 1.0, false)
	var unarmed_dmg := 1000.0 - def.hp

	var ratio := armed_dmg / maxf(0.001, unarmed_dmg)
	var re_equipped := atk.try_pickup_weapon(true)
	var re_cs := atk._get_hitbox_collision_shape()
	var re_z := (re_cs.shape as BoxShape3D).size.z if (re_cs and re_cs.shape is BoxShape3D) else 0.0
	def.reset_for_round(Vector3(0.0, 0.0, -0.8))
	atk.apply_move_to_victim(dmg_mv, def, 1.0, false)
	var re_dmg := 1000.0 - def.hp
	check_fn.call(
		(
			is_equal_approx(ratio, atk.weapon_actor.damage_bonus)
			and unarmed_z < armed_z
			and re_equipped
			and is_equal_approx(re_z, armed_z)
			and is_equal_approx(re_dmg, armed_dmg)
		),
		(
			"HitboxPipeline: weapon damage_bonus (%.3fx vs %.3fx), disarm shrink (%.2f -> %.2f) & re-equip restore OK"
			% [ratio, atk.weapon_actor.damage_bonus, armed_z, unarmed_z]
		)
	)

	host.remove_child(arena)
	arena.queue_free()
	await host.get_tree().process_frame
	await host.get_tree().process_frame
