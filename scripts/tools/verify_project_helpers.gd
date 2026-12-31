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


static func verify_arena_pause_and_hud_settings(
	host: Node, pm_match_ps: PackedScene, game_state: Node, time_scale_mgr: Node
) -> bool:
	var pause_movelist_ok: bool = false
	var pause_2p_hold_ok: bool = false
	var pause_ext_settings_ok: bool = false
	var hud_ext_settings_ok: bool = false
	var prev_master: float = float(game_state.get("master_volume"))
	var prev_music: float = float(game_state.get("music_volume"))
	var prev_sfx: float = float(game_state.get("sfx_volume"))
	var prev_flash: bool = bool(game_state.get("reduce_flash_enabled"))
	var prev_shake: float = float(game_state.get("screen_shake_percent"))
	var prev_hc_p: bool = bool(game_state.get("high_contrast_enabled"))
	var prev_scale_p: float = float(game_state.get("ui_text_scale"))
	var prev_cap: bool = bool(game_state.get("captions_enabled"))
	var prev_loc: String = str(game_state.get("locale"))
	if pm_match_ps != null:
		(
			game_state
			. set(
				"pending_match",
				{
					"player_id": "nastysean",
					"opponent_id": "sonny_sawjer",
					"arena_id": "owl_cave_arena",
					"mode": "match",
					"best_of": 3,
					"p2_control_mode": "cpu",
				}
			)
		)
		var mv_m: Node = pm_match_ps.instantiate()
		host.add_child(mv_m)
		await host.get_tree().process_frame
		mv_m.set("_phase", "fight")
		var mv_pause_ev := InputEventAction.new()
		mv_pause_ev.action = "pause"
		mv_pause_ev.pressed = true
		var mv_cancel_ev := InputEventAction.new()
		mv_cancel_ev.action = "ui_cancel"
		mv_cancel_ev.pressed = true
		mv_m.call("_unhandled_input", mv_pause_ev)
		var mv_modal: ArenaPauseModal = mv_m.call("get_pause_modal") as ArenaPauseModal
		var mv_overlay: TournamentMovelistOverlay = mv_m.call("get_movelist_overlay") as TournamentMovelistOverlay
		if mv_modal != null and mv_modal.visible and mv_overlay != null:
			var mv_btn: Button = mv_modal.find_child("MovelistButton", true, false) as Button
			if mv_btn != null:
				mv_btn.emit_signal("pressed")
				var cards_box: Node = mv_overlay.find_child("MovelistCardsContainer", true, false)
				var cards_opened: bool = (
					mv_overlay.visible
					and (not mv_modal.visible)
					and host.get_tree().paused
					and cards_box != null
					and cards_box.get_child_count() > 0
				)
				mv_overlay._input(mv_cancel_ev)
				var returned_to_pause: bool = (not mv_overlay.visible) and mv_modal.visible and host.get_tree().paused
				pause_movelist_ok = cards_opened and returned_to_pause

			# Verify audio, accessibility & locale controls in ArenaPauseModal
			var s_master: HSlider = mv_modal.find_child("SettingSlider_master_volume", true, false) as HSlider
			var s_music: HSlider = mv_modal.find_child("SettingSlider_music_volume", true, false) as HSlider
			var s_sfx: HSlider = mv_modal.find_child("SettingSlider_sfx_volume", true, false) as HSlider
			var c_flash: CheckButton = (
				mv_modal.find_child("SettingToggle_reduce_flash_enabled", true, false) as CheckButton
			)
			var s_shake: HSlider = mv_modal.find_child("SettingSlider_screen_shake_percent", true, false) as HSlider
			var c_hc: CheckButton = (
				mv_modal.find_child("SettingToggle_high_contrast_enabled", true, false) as CheckButton
			)
			var s_scale: HSlider = mv_modal.find_child("SettingSlider_ui_text_scale", true, false) as HSlider
			var c_cap: CheckButton = mv_modal.find_child("SettingToggle_captions_enabled", true, false) as CheckButton
			var opt_loc: OptionButton = mv_modal.find_child("SettingOption_locale", true, false) as OptionButton
			if (
				s_master != null
				and s_music != null
				and s_sfx != null
				and c_flash != null
				and s_shake != null
				and c_hc != null
				and s_scale != null
				and c_cap != null
				and opt_loc != null
			):
				s_master.value = 0.45
				s_music.value = 0.35
				s_sfx.value = 0.55
				c_flash.button_pressed = not prev_flash
				s_shake.value = 0.25
				c_hc.button_pressed = not prev_hc_p
				s_scale.value = 1.5
				c_cap.button_pressed = not prev_cap
				var title_before_loc: String = (mv_modal.find_child("PauseModalTitle", true, false) as Label).text
				var alt_loc_idx: int = 1 if opt_loc.selected == 0 else 0
				opt_loc.select(alt_loc_idx)
				opt_loc.item_selected.emit(alt_loc_idx)
				var title_after_loc: String = (mv_modal.find_child("PauseModalTitle", true, false) as Label).text
				pause_ext_settings_ok = (
					is_equal_approx(float(game_state.get("master_volume")), 0.45)
					and is_equal_approx(float(game_state.get("music_volume")), 0.35)
					and is_equal_approx(float(game_state.get("sfx_volume")), 0.55)
					and bool(game_state.get("reduce_flash_enabled")) == (not prev_flash)
					and is_equal_approx(float(game_state.get("screen_shake_percent")), 0.25)
					and bool(game_state.get("high_contrast_enabled")) == (not prev_hc_p)
					and is_equal_approx(float(game_state.get("ui_text_scale")), 1.5)
					and bool(game_state.get("captions_enabled")) == (not prev_cap)
					and title_after_loc != title_before_loc
				)
			mv_modal._input(mv_pause_ev)
		time_scale_mgr.call("clear_all")
		host.remove_child(mv_m)
		mv_m.free()

		# Verify local 2P hold-to-pause requires PAUSE_HOLD_DURATION (0.6s)
		(
			game_state
			. set(
				"pending_match",
				{
					"player_id": "nastysean",
					"opponent_id": "sonny_sawjer",
					"arena_id": "owl_cave_arena",
					"mode": "match",
					"best_of": 3,
					"p2_control_mode": "shared_kb",
				}
			)
		)
		var p2_m: Node = pm_match_ps.instantiate()
		host.add_child(p2_m)
		await host.get_tree().process_frame
		p2_m.set("_phase", "fight")
		var p2_modal: ArenaPauseModal = p2_m.call("get_pause_modal") as ArenaPauseModal
		var hold_panel: Control = p2_m.get("_pause_hold_panel") as Control
		Input.action_press("pause")
		p2_m.call("_unhandled_input", mv_pause_ev)
		var hold_started_not_paused: bool = (
			bool(p2_m.get("_pause_hold_active"))
			and hold_panel != null
			and hold_panel.visible
			and (not host.get_tree().paused)
			and (p2_modal != null and not p2_modal.visible)
		)
		p2_m.call("_update_pause_hold", 0.3)
		var hold_mid_not_paused: bool = (
			bool(p2_m.get("_pause_hold_active"))
			and (not host.get_tree().paused)
			and (p2_modal != null and not p2_modal.visible)
		)
		p2_m.call("_update_pause_hold", 0.35)
		Input.action_release("pause")
		var hold_completed_paused: bool = (
			(not bool(p2_m.get("_pause_hold_active")))
			and host.get_tree().paused
			and (p2_modal != null and p2_modal.visible)
		)
		if p2_modal != null and p2_modal.visible:
			p2_modal._input(mv_pause_ev)
		pause_2p_hold_ok = hold_started_not_paused and hold_mid_not_paused and hold_completed_paused
		time_scale_mgr.call("clear_all")
		host.remove_child(p2_m)
		p2_m.free()

	# Verify GameHud.show_pause() audio & accessibility controls
	var hud_p := GameHud.new()
	host.add_child(hud_p)
	hud_p.show_pause()
	var hs_master: HSlider = hud_p.find_child("PauseSlider_master_volume", true, false) as HSlider
	var hs_music: HSlider = hud_p.find_child("PauseSlider_music_volume", true, false) as HSlider
	var hs_sfx: HSlider = hud_p.find_child("PauseSlider_sfx_volume", true, false) as HSlider
	var hs_shake: HSlider = hud_p.find_child("PauseSlider_screen_shake_percent", true, false) as HSlider
	var hs_scale: HSlider = hud_p.find_child("PauseSlider_ui_text_scale", true, false) as HSlider
	var hc_hc: CheckButton = hud_p.find_child("PauseToggle_high_contrast_enabled", true, false) as CheckButton
	var hc_cap: CheckButton = hud_p.find_child("PauseToggle_captions_enabled", true, false) as CheckButton
	if (
		hs_master != null
		and hs_music != null
		and hs_sfx != null
		and hs_shake != null
		and hs_scale != null
		and hc_hc != null
		and hc_cap != null
	):
		hs_master.value = 0.65
		hs_music.value = 0.40
		hs_sfx.value = 0.75
		hs_shake.value = 0.50
		hs_scale.value = 1.25
		hc_hc.button_pressed = prev_hc_p
		hc_cap.button_pressed = prev_cap
		hud_ext_settings_ok = (
			is_equal_approx(float(game_state.get("master_volume")), 0.65)
			and is_equal_approx(float(game_state.get("music_volume")), 0.40)
			and is_equal_approx(float(game_state.get("sfx_volume")), 0.75)
			and is_equal_approx(float(game_state.get("screen_shake_percent")), 0.50)
			and is_equal_approx(float(game_state.get("ui_text_scale")), 1.25)
			and bool(game_state.get("high_contrast_enabled")) == prev_hc_p
			and bool(game_state.get("captions_enabled")) == prev_cap
		)
	hud_p.close_overlay()
	host.remove_child(hud_p)
	hud_p.free()

	# Restore previous GameState settings & locale
	game_state.call("set_setting", "master_volume", prev_master)
	game_state.call("set_setting", "music_volume", prev_music)
	game_state.call("set_setting", "sfx_volume", prev_sfx)
	game_state.call("set_setting", "reduce_flash_enabled", prev_flash)
	game_state.call("set_setting", "screen_shake_percent", prev_shake)
	game_state.call("set_setting", "high_contrast_enabled", prev_hc_p)
	game_state.call("set_setting", "ui_text_scale", prev_scale_p)
	game_state.call("set_setting", "captions_enabled", prev_cap)
	game_state.call("set_locale", prev_loc, false)

	return pause_movelist_ok and pause_2p_hold_ok and pause_ext_settings_ok and hud_ext_settings_ok
