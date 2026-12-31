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


static func run_2p_joypad_and_prompt_checks(
	runner: Node,
	check_fn: Callable,
	remappable_ids: Array[String],
	scene_hub: String,
	input_mgr: Node,
	prompt_mgr: Node,
	game_state: Node,
) -> void:
	# 6) 2P PROFILE_JOYPAD_SLOT live gamepad remapping, axis hysteresis & grab_move 1P/2P parity
	input_mgr.reset_bindings_to_default()
	var grab_1p_rs_ok: bool = false
	for ev_gm in InputMap.action_get_events("grab_move"):
		if ev_gm is InputEventJoypadButton and (ev_gm as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_STICK:
			grab_1p_rs_ok = true
			break
	var pad_ids: Array[int] = [10, 11]
	input_mgr.set_connected_joypads_override(pad_ids)
	var ch_gp0: PlayerInputChannel = input_mgr.configure_channel_for_scheme(1, "pad_0")
	var ch_gp1: PlayerInputChannel = input_mgr.configure_channel_for_scheme(2, "pad_1")
	var ev_remap_light := InputEventJoypadButton.new()
	ev_remap_light.button_index = JOY_BUTTON_DPAD_DOWN
	var ev_remap_block := InputEventJoypadMotion.new()
	ev_remap_block.axis = JOY_AXIS_TRIGGER_LEFT
	ev_remap_block.axis_value = 1.0
	var ev_remap_grab := InputEventJoypadButton.new()
	ev_remap_grab.button_index = JOY_BUTTON_LEFT_SHOULDER
	var ev_remap_xform := InputEventJoypadButton.new()
	ev_remap_xform.button_index = JOY_BUTTON_DPAD_UP
	var gp_remaps_applied: bool = (
		input_mgr.remap_action("attack_light", ev_remap_light, input_mgr.BINDING_SCOPE_GAMEPAD, 0)
		and input_mgr.remap_action("block", ev_remap_block, input_mgr.BINDING_SCOPE_GAMEPAD, 0)
		and input_mgr.remap_action("grab_move", ev_remap_grab, input_mgr.BINDING_SCOPE_GAMEPAD, 0)
		and input_mgr.remap_action("transform_form", ev_remap_xform, input_mgr.BINDING_SCOPE_GAMEPAD, 0)
	)
	var ev_p0_light := InputEventJoypadButton.new()
	ev_p0_light.device = 10
	ev_p0_light.button_index = JOY_BUTTON_DPAD_DOWN
	ev_p0_light.pressed = true
	var ev_p1_light := InputEventJoypadButton.new()
	ev_p1_light.device = 11
	ev_p1_light.button_index = JOY_BUTTON_DPAD_DOWN
	ev_p1_light.pressed = true
	var ev_p0_old_light := InputEventJoypadButton.new()
	ev_p0_old_light.device = 10
	ev_p0_old_light.button_index = JOY_BUTTON_X
	ev_p0_old_light.pressed = true
	var ev_p1_grab := InputEventJoypadButton.new()
	ev_p1_grab.device = 11
	ev_p1_grab.button_index = JOY_BUTTON_LEFT_SHOULDER
	ev_p1_grab.pressed = true
	var ev_p0_xform := InputEventJoypadButton.new()
	ev_p0_xform.device = 10
	ev_p0_xform.button_index = JOY_BUTTON_DPAD_UP
	ev_p0_xform.pressed = true
	var ev_p0_blk_dn := InputEventJoypadMotion.new()
	ev_p0_blk_dn.device = 10
	ev_p0_blk_dn.axis = JOY_AXIS_TRIGGER_LEFT
	ev_p0_blk_dn.axis_value = 0.70
	var ev_p0_blk_mid := InputEventJoypadMotion.new()
	ev_p0_blk_mid.device = 10
	ev_p0_blk_mid.axis = JOY_AXIS_TRIGGER_LEFT
	ev_p0_blk_mid.axis_value = 0.42
	var ev_p0_blk_up := InputEventJoypadMotion.new()
	ev_p0_blk_up.device = 10
	ev_p0_blk_up.axis = JOY_AXIS_TRIGGER_LEFT
	ev_p0_blk_up.axis_value = 0.20
	ch_gp0.record_event(ev_p0_xform)
	ch_gp1.record_event(ev_p1_grab)
	ch_gp0.record_event(ev_p0_blk_dn)
	var blk_pressed_dn: bool = ch_gp0.is_block_pressed()
	ch_gp0.record_event(ev_p0_blk_mid)
	var blk_held_mid: bool = ch_gp0.is_block_pressed()
	ch_gp0.record_event(ev_p0_blk_up)
	var blk_released_up: bool = not ch_gp0.is_block_pressed()
	var gp_2p_remap_ok: bool = (
		grab_1p_rs_ok
		and gp_remaps_applied
		and ch_gp0.is_event_light_pressed(ev_p0_light)
		and ch_gp1.is_event_light_pressed(ev_p1_light)
		and not ch_gp0.is_event_light_pressed(ev_p0_old_light)
		and ch_gp0.consume_transform_just_pressed()
		and ch_gp1.consume_grab_just_pressed()
		and blk_pressed_dn
		and blk_held_mid
		and blk_released_up
	)
	input_mgr.reset_gamepad_bindings_to_default()
	var ev_p1_rs := InputEventJoypadButton.new()
	ev_p1_rs.device = 11
	ev_p1_rs.button_index = JOY_BUTTON_RIGHT_STICK
	ev_p1_rs.pressed = true
	ch_gp1.record_event(ev_p1_rs)
	var gp_reset_ok: bool = (
		ch_gp0.is_event_light_pressed(ev_p0_old_light)
		and not ch_gp0.is_event_light_pressed(ev_p0_light)
		and ch_gp1.consume_grab_just_pressed()
	)
	input_mgr.clear_connected_joypads_override()
	check_fn.call(
		gp_2p_remap_ok and gp_reset_ok,
		"2P joypad_slot: cache live InputMap, remap bottoni/trigger con isteresi, parità grab_move R3 e reset OK"
	)

	# 7) New remappable actions (training_dummy_record, training_dummy_playback, cam_orbit_hold)
	var extra_req: Array[String] = ["training_dummy_record", "training_dummy_playback", "cam_orbit_hold"]
	var extra_registered_ok: bool = (
		input_mgr.TOKEN_ACTION_MAP.get("TRAINING_REC", "") == "training_dummy_record"
		and input_mgr.TOKEN_ACTION_MAP.get("TRAINING_PLAY", "") == "training_dummy_playback"
		and input_mgr.TOKEN_ACTION_MAP.get("CAM_HOLD", "") == "cam_orbit_hold"
	)
	for ea_act: String in extra_req:
		if not remappable_ids.has(ea_act):
			extra_registered_ok = false
		var ea_entry: Dictionary = input_mgr._find_remap_entry(ea_act)
		if ea_entry.is_empty() or input_mgr.get_action_label(ea_entry).is_empty():
			extra_registered_ok = false
	var ev_rec_f6 := InputEventKey.new()
	ev_rec_f6.physical_keycode = KEY_F6
	var ev_play_f7 := InputEventKey.new()
	ev_play_f7.physical_keycode = KEY_F7
	var ev_cam_v := InputEventKey.new()
	ev_cam_v.physical_keycode = KEY_V
	var extra_remap_ok: bool = (
		input_mgr.remap_action("training_dummy_record", ev_rec_f6, input_mgr.BINDING_SCOPE_PC, 0)
		and input_mgr.remap_action("training_dummy_playback", ev_play_f7, input_mgr.BINDING_SCOPE_PC, 0)
		and input_mgr.remap_action("cam_orbit_hold", ev_cam_v, input_mgr.BINDING_SCOPE_PC, 0)
	)
	input_mgr.set_device(input_mgr.DEVICE_KBM)
	var extra_persist_ok: bool = (
		prompt_mgr.glyph("TRAINING_REC").contains("F6")
		and prompt_mgr.glyph("TRAINING_PLAY").contains("F7")
		and prompt_mgr.glyph("CAM_HOLD").contains("V")
		and (game_state.custom_bindings.get("pc", {}) as Dictionary).has("training_dummy_record")
		and (game_state.custom_bindings.get("pc", {}) as Dictionary).has("training_dummy_playback")
		and (game_state.custom_bindings.get("pc", {}) as Dictionary).has("cam_orbit_hold")
	)
	input_mgr.reset_bindings_to_default()
	var extra_reset_ok: bool = (
		prompt_mgr.glyph("TRAINING_REC").contains("F2") and prompt_mgr.glyph("TRAINING_PLAY").contains("F3")
	)
	check_fn.call(
		extra_registered_ok and extra_remap_ok and extra_persist_ok and extra_reset_ok,
		"REMAPPABLE_ACTIONS: training_dummy_record, training_dummy_playback e cam_orbit_hold remap/persist/reset OK"
	)

	# 8) Dynamic UI prompts (WeaponActor, SlugBunkerHub, MatchPauseOverlay) + UI_CONFIRM/UI_CANCEL/UI_NAV tokens
	input_mgr.set_device(input_mgr.DEVICE_KBM)
	var wa_prompt := WeaponActor.new()
	runner.add_child(wa_prompt)
	wa_prompt._ensure_pickup_prompt()
	var pause_ov := MatchPauseOverlay.new()
	runner.add_child(pause_ov)
	var hub_prompt_scene: PackedScene = load(scene_hub) as PackedScene
	var hub_prompt_node: SlugBunkerHub = null
	if hub_prompt_scene != null:
		hub_prompt_node = hub_prompt_scene.instantiate() as SlugBunkerHub
		if hub_prompt_node != null:
			runner.add_child(hub_prompt_node)
	await runner.get_tree().process_frame

	var dyn_kbm_ok: bool = (
		wa_prompt._pickup_prompt != null
		and wa_prompt._pickup_prompt.text == "[E] RACCOGLI"
		and pause_ov._footer_hint_lbl.text.contains("[Esc]")
		and pause_ov._countdown_sub_lbl.text.contains("[Esc]")
		and (
			hub_prompt_node == null
			or (
				hub_prompt_node._quick_menu_prompt_lbl != null
				and hub_prompt_node._quick_menu_prompt_lbl.text.contains("[Esc]")
				and hub_prompt_node._sealed_popup_close_btn != null
				and hub_prompt_node._sealed_popup_close_btn.text.contains("[E]")
			)
		)
	)
	input_mgr.set_device(input_mgr.DEVICE_PS)
	var dyn_ps_ok: bool = (
		wa_prompt._pickup_prompt.text == "[○] RACCOGLI"
		and pause_ov._footer_hint_lbl.text.contains("[×]")
		and pause_ov._footer_hint_lbl.text.contains("[Options]")
		and pause_ov._countdown_sub_lbl.text.contains("[Options]")
		and (
			hub_prompt_node == null
			or (
				hub_prompt_node._quick_menu_prompt_lbl.text.contains("[×]")
				and hub_prompt_node._quick_menu_prompt_lbl.text.contains("[○]")
				and hub_prompt_node._sealed_popup_close_btn.text.contains("[○]")
			)
		)
	)
	input_mgr.set_device(input_mgr.DEVICE_XBOX)
	var dyn_xbox_ok: bool = (
		wa_prompt._pickup_prompt.text == "[B] RACCOGLI"
		and pause_ov._footer_hint_lbl.text.contains("[A]")
		and pause_ov._footer_hint_lbl.text.contains("[Menu]")
	)
	input_mgr.set_device(input_mgr.DEVICE_SWITCH)
	var dyn_switch_ok: bool = (
		wa_prompt._pickup_prompt.text == "[A] RACCOGLI" and pause_ov._footer_hint_lbl.text.contains("[+]")
	)
	input_mgr.set_device(input_mgr.DEVICE_STEAM_DECK)
	var dyn_deck_ok: bool = (
		wa_prompt._pickup_prompt.text == "[B] RACCOGLI" and pause_ov._footer_hint_lbl.text.contains("[A]")
	)
	input_mgr.set_device(input_mgr.DEVICE_KBM)
	var ev_int_f := InputEventKey.new()
	ev_int_f.physical_keycode = KEY_F
	var ev_pause_p := InputEventKey.new()
	ev_pause_p.physical_keycode = KEY_P
	input_mgr.remap_action("interact", ev_int_f, input_mgr.BINDING_SCOPE_PC, 0)
	input_mgr.remap_action("pause", ev_pause_p, input_mgr.BINDING_SCOPE_PC, 0)
	var dyn_remap_ok: bool = (
		wa_prompt._pickup_prompt.text == "[F] RACCOGLI"
		and pause_ov._footer_hint_lbl.text.contains("[P]")
		and pause_ov._countdown_sub_lbl.text.contains("[P]")
		and (hub_prompt_node == null or hub_prompt_node._sealed_popup_close_btn.text.contains("[F]"))
	)
	if hub_prompt_node != null:
		runner.remove_child(hub_prompt_node)
		hub_prompt_node.free()
	runner.remove_child(pause_ov)
	var pause_disc_ok: bool = not prompt_mgr.input_device_changed.is_connected(pause_ov._on_input_device_changed)
	pause_ov.free()
	runner.remove_child(wa_prompt)
	var wa_disc_ok: bool = not prompt_mgr.input_device_changed.is_connected(wa_prompt._on_input_device_changed)
	wa_prompt.free()
	var dyn_all_ok: bool = (
		dyn_kbm_ok
		and dyn_ps_ok
		and dyn_xbox_ok
		and dyn_switch_ok
		and dyn_deck_ok
		and dyn_remap_ok
		and pause_disc_ok
		and wa_disc_ok
	)
	check_fn.call(
		dyn_all_ok,
		"Dynamic Input Prompts: WeaponActor, SlugBunkerHub e MatchPauseOverlay live-switch, remap e disconnect OK"
	)
