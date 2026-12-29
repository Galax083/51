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


static func verify_tournament_bracket_ux_and_persistence(
	host: Node, check_fn: Callable, scene_title_screen: String
) -> void:
	var prev_state: Dictionary = GameState._build_state_dict()
	var prev_bracket: Dictionary = GameState.active_tournament.duplicate(true)

	# 1. Persistence round-trip via _build_state_dict -> JSON -> _apply_progress_dict + legacy v3 fallback
	var active_br: Dictionary = TournamentBracket.create_bracket(8, "nastysean", "", "normal", 424242, true)
	active_br = TournamentBracket.report_player_result(active_br, true)
	var expected_next: Dictionary = TournamentBracket.get_next_player_match(active_br)
	GameState.active_tournament = active_br
	var built: Dictionary = GameState._build_state_dict()
	var json_str: String = JSON.stringify(built)
	var parsed: Variant = JSON.parse_string(json_str)
	GameState.active_tournament = {}
	if parsed is Dictionary:
		GameState._apply_progress_dict(parsed as Dictionary)
	var restored_next: Dictionary = TournamentBracket.get_next_player_match(GameState.active_tournament)
	var persist_ok: bool = (
		not GameState.active_tournament.is_empty()
		and int(GameState.active_tournament.get("size", 0)) == 8
		and int(GameState.active_tournament.get("round_index", -1)) == 1
		and int(GameState.active_tournament.get("rng_seed", 0)) == 424242
		and str(restored_next.get("opponent_id", "")) == str(expected_next.get("opponent_id", ""))
		and str(restored_next.get("arena_id", "")) == str(expected_next.get("arena_id", ""))
	)
	# Legacy v3 save without active_tournament key must default cleanly to {}
	var legacy_dict: Dictionary = built.duplicate(true)
	legacy_dict.erase("active_tournament")
	GameState._apply_progress_dict(legacy_dict)
	var legacy_ok: bool = GameState.active_tournament.is_empty()
	check_fn.call(
		persist_ok and legacy_ok, "Antico Torneo: persistenza active_tournament round-trip JSON e fallback v3 legacy OK"
	)

	# 2. Seeded randomization varies runs while default deterministic calls remain identical
	var det_a: Dictionary = TournamentBracket.create_bracket(8, "nastysean", "", "normal")
	var det_b: Dictionary = TournamentBracket.create_bracket(8, "nastysean", "", "normal")
	var det_same: bool = JSON.stringify(det_a) == JSON.stringify(det_b)
	var varied_seeding: bool = false
	var varied_cpu: bool = false
	var base_rand: Dictionary = TournamentBracket.create_bracket(
		8, "nastysean", "", "normal", TournamentBracket.generate_run_seed(), true
	)
	var base_after: Dictionary = TournamentBracket.report_player_result(base_rand.duplicate(true), true)
	var base_rounds_json: String = JSON.stringify(base_rand.get("rounds", []))
	var base_after_json: String = JSON.stringify(base_after.get("rounds", []))
	for _attempt: int in range(6):
		var other_rand: Dictionary = TournamentBracket.create_bracket(
			8, "nastysean", "", "normal", TournamentBracket.generate_run_seed(), true
		)
		var other_after: Dictionary = TournamentBracket.report_player_result(other_rand.duplicate(true), true)
		if JSON.stringify(other_rand.get("rounds", [])) != base_rounds_json:
			varied_seeding = true
		if JSON.stringify(other_after.get("rounds", [])) != base_after_json:
			varied_cpu = true
		if varied_seeding and varied_cpu:
			break
	check_fn.call(
		det_same and varied_seeding and varied_cpu,
		"Antico Torneo: randomizzazione con seed varia tabellone/CPU mantenendo compatibilita deterministica"
	)

	# 3. TournamentBracketTree renders 4/8/12(bye)/16 with zero overlapping cards
	var tree_ok: bool = true
	for b_sz: int in [4, 8, 12, 16]:
		var sample_br: Dictionary = TournamentBracket.create_bracket(b_sz, "nastysean", "", "normal", 1000 + b_sz, true)
		sample_br = TournamentBracket.report_player_result(sample_br, true)
		var tree := TournamentBracketTree.new()
		host.add_child(tree)
		tree.set_bracket(sample_br)
		var rects: Array[Rect2] = tree.get_card_rects()
		if rects.is_empty():
			tree_ok = false
		for i: int in range(rects.size()):
			for j: int in range(i + 1, rects.size()):
				if rects[i].intersects(rects[j]):
					tree_ok = false
		if b_sz == 12:
			var bye_nodes: int = 0
			for ch: Node in tree.get_children():
				if ch.name.begins_with("BracketBye_"):
					bye_nodes += 1
			if bye_nodes != 4:
				tree_ok = false
		tree.free()
	check_fn.call(tree_ok, "Antico Torneo: TournamentBracketTree 4/8/12(bye)/16 senza sovrapposizioni")

	# 4. TitleScreen Bracket tab: Resume button, default focus, inline overwrite confirm & cancel preserves run
	var ts_ps: PackedScene = load(scene_title_screen)
	var ts_node := ts_ps.instantiate()
	host.add_child(ts_node)
	var run_br: Dictionary = TournamentBracket.create_bracket(12, "nastysean", "", "normal", 77777, true)
	GameState.active_tournament = run_br.duplicate(true)
	var snapshot_before: String = JSON.stringify(GameState.active_tournament)
	ts_node._open_tournament_modal("bracket")
	await host.get_tree().process_frame
	var resume_btn: Button = ts_node.find_child("ResumeBracketButton", true, false) as Button
	var start_btn: Button = ts_node.find_child("StartBracketButton", true, false) as Button
	var tree_ctrl: Node = ts_node.find_child("TournamentBracketTree", true, false)
	var has_resume_and_tree: bool = resume_btn != null and start_btn != null and tree_ctrl != null
	var focused_resume: bool = resume_btn != null and resume_btn.has_focus()
	var confirm_ok: bool = false
	if start_btn != null:
		start_btn.pressed.emit()
		await host.get_tree().process_frame
		var confirm_panel: Control = ts_node.find_child("BracketOverwriteConfirmPanel", true, false) as Control
		var cancel_btn: Button = ts_node.find_child("CancelOverwriteBracketButton", true, false) as Button
		if confirm_panel != null and cancel_btn != null:
			cancel_btn.pressed.emit()
			await host.get_tree().process_frame
			var panel_gone: bool = ts_node.find_child("BracketOverwriteConfirmPanel", true, false) == null
			var preserved: bool = JSON.stringify(GameState.active_tournament) == snapshot_before
			confirm_ok = panel_gone and preserved
	ts_node.free()
	check_fn.call(
		has_resume_and_tree and focused_resume and confirm_ok,
		"Antico Torneo: tab Bracket con Resume focus default, albero visivo e conferma sovrascrittura OK"
	)

	GameState._apply_progress_dict(prev_state)
	GameState.active_tournament = prev_bracket


static func verify_match_history_and_telemetry(host: Node, check_fn: Callable) -> void:
	var prev_state: Dictionary = GameState._build_state_dict().duplicate(true)
	var prev_guest: bool = GameState.is_guest_session
	var prev_registered: bool = GameState.profile_registered
	var prev_locale: String = GameState.locale

	GameState.is_guest_session = false
	GameState.profile_registered = false
	GameState.matches_played = 0
	GameState.matches_won = 0
	GameState.fighter_usage.clear()
	GameState.fighter_records.clear()
	GameState.match_history.clear()

	# 1. Training mode and guest session must NOT persist match history or fighter records
	(
		EventBus
		. emit_match_finished(
			"nastysean",
			"mokujin",
			"training",
			true,
			1,
			0,
			{
				"player_id": "nastysean",
				"opponent_id": "mokujin",
				"p2_is_local": false,
				"best_of": 1,
				"p1_max_combo": 9,
				"p2_max_combo": 0,
				"p1_damage_dealt": 500,
				"p2_damage_dealt": 0,
				"duration_sec": 30,
				"arena_id": "owl_cave_arena",
			}
		)
	)
	var training_skip_ok: bool = (
		GameState.match_history.is_empty() and GameState.fighter_records.is_empty() and GameState.matches_played == 0
	)

	GameState.is_guest_session = true
	(
		EventBus
		. emit_match_finished(
			"nastysean",
			"sonny_sawjer",
			"match",
			true,
			2,
			1,
			{
				"player_id": "nastysean",
				"opponent_id": "sonny_sawjer",
				"p2_is_local": false,
				"best_of": 3,
				"p1_max_combo": 7,
				"p2_max_combo": 4,
				"p1_damage_dealt": 620,
				"p2_damage_dealt": 410,
				"duration_sec": 72,
				"arena_id": "owl_cave_arena",
			}
		)
	)
	var guest_skip_ok: bool = GameState.match_history.is_empty() and GameState.fighter_records.is_empty()
	GameState.is_guest_session = false
	GameState.matches_played = 0
	GameState.matches_won = 0
	GameState.fighter_usage.clear()

	check_fn.call(
		training_skip_ok and guest_skip_ok,
		"MatchHistory: training mode & guest session skip persisting match_history and fighter_records OK"
	)

	# 2. CPU, local P2, and tournament bracket matches record structured entries & per-fighter stats
	(
		EventBus
		. emit_match_finished(
			"nastysean",
			"sonny_sawjer",
			"match",
			true,
			2,
			1,
			{
				"player_id": "nastysean",
				"opponent_id": "sonny_sawjer",
				"p2_is_local": false,
				"best_of": 3,
				"p1_max_combo": 8,
				"p2_max_combo": 5,
				"p1_damage_dealt": 740,
				"p2_damage_dealt": 520,
				"duration_sec": 64,
				"arena_id": "owl_cave_arena",
			}
		)
	)
	(
		EventBus
		. emit_match_finished(
			"aledez",
			"nastysean",
			"match",
			false,
			1,
			2,
			{
				"player_id": "nastysean",
				"opponent_id": "aledez",
				"p2_is_local": true,
				"best_of": 3,
				"p1_max_combo": 11,
				"p2_max_combo": 9,
				"p1_damage_dealt": 680,
				"p2_damage_dealt": 810,
				"duration_sec": 95,
				"arena_id": "owl_cave_arena",
			}
		)
	)
	(
		EventBus
		. emit_match_finished(
			"sonny_sawjer",
			"dazz",
			"tournament_bracket",
			true,
			2,
			0,
			{
				"player_id": "sonny_sawjer",
				"opponent_id": "dazz",
				"p2_is_local": false,
				"best_of": 3,
				"p1_max_combo": 14,
				"p2_max_combo": 3,
				"p1_damage_dealt": 920,
				"p2_damage_dealt": 310,
				"duration_sec": 51,
				"arena_id": "owl_cave_arena",
			}
		)
	)

	var ns_rec: Dictionary = GameState.fighter_records.get("nastysean", {}) as Dictionary
	var ss_rec: Dictionary = GameState.fighter_records.get("sonny_sawjer", {}) as Dictionary
	var sorted_recs: Array[Dictionary] = GameState.get_sorted_fighter_records()
	var recent_all: Array[Dictionary] = GameState.get_recent_match_history("all")
	var recent_vs: Array[Dictionary] = GameState.get_recent_match_history("versus")
	var recent_tourn: Array[Dictionary] = GameState.get_recent_match_history("tournament")
	var records_ok: bool = (
		GameState.match_history.size() == 3
		and GameState.matches_played == 3
		and GameState.matches_won == 2
		and int(GameState.fighter_usage.get("nastysean", 0)) == 2
		and GameState.get_primary_fighter() == "nastysean"
		and int(ns_rec.get("played", 0)) == 2
		and int(ns_rec.get("won", 0)) == 1
		and int(ns_rec.get("lost", 0)) == 1
		and int(ns_rec.get("max_combo", 0)) == 11
		and int(ns_rec.get("max_damage_dealt", 0)) == 740
		and int(ss_rec.get("played", 0)) == 1
		and int(ss_rec.get("won", 0)) == 1
		and sorted_recs.size() == 2
		and str(sorted_recs[0].get("fighter_id", "")) == "nastysean"
		and recent_all.size() == 3
		and str(recent_all[0].get("mode", "")) == "tournament_bracket"
		and not str(recent_all[0].get("timestamp_utc", "")).is_empty()
		and recent_vs.size() == 2
		and recent_tourn.size() == 1
	)
	check_fn.call(
		records_ok, "MatchHistory: CPU, local P2 & tournament matches persist history, fighter_records & filters OK"
	)

	# 3. Telemetry UI rendering (populated + filter + EN/IT locale + focus wiring + empty state)
	var idme_t := IdMeTerminalOverlay.new()
	host.add_child(idme_t)
	GameState.set_locale("en", false)
	idme_t.open_dossier("telemetry")
	await host.get_tree().process_frame

	var title_en: Label = idme_t.find_child("IdMeFighterRecordsTitle", true, false) as Label
	var hist_title_en: Label = idme_t.find_child("IdMeMatchHistoryTitle", true, false) as Label
	var f_tourn_btn: Button = idme_t.find_child("IdMeTelemetryFilter_tournament", true, false) as Button
	var f_all_btn: Button = idme_t.find_child("IdMeTelemetryFilter_all", true, false) as Button
	var list_all: Node = idme_t.find_child("IdMeMatchHistoryList", true, false)
	var ui_en_ok: bool = (
		title_en != null
		and title_en.text == "PER-FIGHTER PERFORMANCE"
		and hist_title_en != null
		and hist_title_en.text == "RECENT MATCH HISTORY"
		and list_all != null
		and list_all.get_child_count() == 3
		and f_all_btn != null
		and f_tourn_btn != null
		and not f_all_btn.focus_neighbor_right.is_empty()
		and not f_all_btn.focus_neighbor_bottom.is_empty()
	)

	if f_tourn_btn != null:
		f_tourn_btn.emit_signal("pressed")
		await host.get_tree().process_frame
	var list_tourn: Node = idme_t.find_child("IdMeMatchHistoryList", true, false)
	var filter_ui_ok: bool = list_tourn != null and list_tourn.get_child_count() == 1

	GameState.set_locale("it", false)
	await host.get_tree().process_frame
	var title_it: Label = idme_t.find_child("IdMeFighterRecordsTitle", true, false) as Label
	var f_tourn_it: Button = idme_t.find_child("IdMeTelemetryFilter_tournament", true, false) as Button
	var ui_it_ok: bool = (
		title_it != null
		and title_it.text == "PRESTAZIONI PER FIGHTER"
		and f_tourn_it != null
		and f_tourn_it.text == "TORNEO"
	)

	# Empty state check
	GameState.match_history.clear()
	GameState.fighter_records.clear()
	idme_t.open_dossier("telemetry")
	await host.get_tree().process_frame
	var empty_rec_lbl: Label = idme_t.find_child("IdMeFighterRecordsEmpty", true, false) as Label
	var empty_hist_lbl: Label = idme_t.find_child("IdMeMatchHistoryEmpty", true, false) as Label
	var empty_ui_ok: bool = empty_rec_lbl != null and empty_hist_lbl != null

	idme_t.close_terminal()
	host.remove_child(idme_t)
	idme_t.free()
	check_fn.call(
		ui_en_ok and filter_ui_ok and ui_it_ok and empty_ui_ok,
		"MatchHistory UI: IdMeTerminalOverlay telemetry table, mode filters, EN/IT locale, focus & empty states OK"
	)

	# 4. Eviction cap at 50 entries
	for idx: int in range(55):
		(
			EventBus
			. emit_match_finished(
				"nastysean",
				"sonny_sawjer",
				"match",
				(idx % 2) == 0,
				2,
				0,
				{
					"player_id": "nastysean",
					"opponent_id": "sonny_sawjer",
					"duration_sec": idx + 1,
				}
			)
		)
	var cap_ok: bool = (
		GameState.match_history.size() == GameState.MAX_MATCH_HISTORY
		and int(GameState.match_history[0].get("duration_sec", 0)) == 6
		and int(GameState.match_history[49].get("duration_sec", 0)) == 55
	)
	check_fn.call(cap_ok, "MatchHistory: 50-entry cap evicts oldest entries cleanly OK")

	# 5. Backwards-compatible SAVE_VERSION := 3 load without match_history / fighter_records
	var legacy_v3: Dictionary = {
		"save_version": GameState.SAVE_VERSION,
		"slug_uid": "SLG-AAAA-BBBB",
		"agent_tag": "LEGACY-V3",
		"matches_played": 12,
		"matches_won": 7,
		"fighter_usage": {"nastysean": 9, "sonny_sawjer": 3},
	}
	legacy_v3["last_checksum_sha256"] = JSON.stringify(legacy_v3).sha256_text()
	var legacy_path: String = "user://verify_legacy_v3_match_history.json"
	var lf: FileAccess = FileAccess.open(legacy_path, FileAccess.WRITE)
	if lf != null:
		lf.store_string(JSON.stringify(legacy_v3, "\t"))
		lf.flush()
		lf.close()
	var parsed_res: Dictionary = GameState._read_profile_json_with_status(legacy_path)
	var legacy_ok: bool = false
	if str(parsed_res.get("status", "")) == "ok":
		GameState._reset_profile_state()
		GameState._apply_progress_dict(parsed_res.get("data", {}) as Dictionary)
		legacy_ok = (
			GameState.matches_played == 12
			and GameState.matches_won == 7
			and int(GameState.fighter_usage.get("nastysean", 0)) == 9
			and GameState.match_history.is_empty()
			and GameState.fighter_records.is_empty()
		)
	var abs_legacy: String = ProjectSettings.globalize_path(legacy_path)
	if FileAccess.file_exists(legacy_path):
		DirAccess.remove_absolute(abs_legacy)
	(
		check_fn
		. call(
			legacy_ok,
			"MatchHistory: legacy SAVE_VERSION := 3 save without match_history/fighter_records passes checksum & hydrates OK"
		)
	)

	# Restore GameState
	GameState._reset_profile_state()
	GameState._apply_progress_dict(prev_state)
	GameState.is_guest_session = prev_guest
	GameState.profile_registered = prev_registered
	GameState.set_locale(prev_locale, false)
	UiFocusManager.clear_scope_stack()


static func verify_ui_theme_centralization_and_overlays(
	host: Node, check_fn: Callable, new_recovery_fn: Callable
) -> void:
	var old_hc: bool = GameState.high_contrast_enabled
	var old_scale: float = GameState.ui_text_scale

	GameState.set_setting("high_contrast_enabled", false)
	GameState.set_setting("ui_text_scale", 1.0)

	# 1. MatchPauseOverlay
	var pause_ov := MatchPauseOverlay.new()
	host.add_child(pause_ov)
	var pause_min_ok: bool = true
	var pause_stack: Array[Node] = [pause_ov]
	var pause_sample_lbl: Label = null
	while not pause_stack.is_empty():
		var n: Node = pause_stack.pop_back()
		if n is Label or n is Button:
			var ctrl := n as Control
			var fsz: int = ctrl.get_theme_font_size("font_size")
			if n is Label and fsz < UiThemeFactory.MIN_FONT_SIZE:
				pause_min_ok = false
			if ctrl.has_meta("ui_typo_base_px"):
				if fsz < UiThemeFactory.MIN_FONT_SIZE:
					pause_min_ok = false
				if (
					pause_sample_lbl == null
					and n is Label
					and int(ctrl.get_meta("ui_typo_base_px", 0)) == UiThemeFactory.MIN_FONT_SIZE
				):
					pause_sample_lbl = n as Label
		for ch: Node in n.get_children():
			pause_stack.append(ch)
	var pause_panel_before: StyleBoxFlat = pause_ov._main_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var pause_bg_before: Color = pause_panel_before.bg_color if pause_panel_before != null else Color.TRANSPARENT
	var pause_sz_before: int = pause_sample_lbl.get_theme_font_size("font_size") if pause_sample_lbl != null else 0

	# 2. GamepadReconnectModal
	var reconnect_ov := GamepadReconnectModal.new()
	host.add_child(reconnect_ov)
	var rec_panel_before: StyleBoxFlat = reconnect_ov._modal_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var rec_bg_before: Color = rec_panel_before.bg_color if rec_panel_before != null else Color.TRANSPARENT
	var rec_sz_before: int = reconnect_ov._subtitle_lbl.get_theme_font_size("font_size")

	# 3. RuntimeRecoveryOverlay (autoload)
	var recovery_ov: Node = host.get_tree().root.get_node_or_null("RuntimeRecoveryOverlay")
	var recov_card: PanelContainer = recovery_ov.get("_card") as PanelContainer if recovery_ov != null else null
	var recov_msg: Label = recovery_ov.get("_message_lbl") as Label if recovery_ov != null else null
	var recov_backdrop: ColorRect = recovery_ov.get("_backdrop") as ColorRect if recovery_ov != null else null
	var recov_panel_before: StyleBoxFlat = (
		recov_card.get_theme_stylebox("panel") as StyleBoxFlat if recov_card != null else null
	)
	var recov_bg_before: Color = recov_panel_before.bg_color if recov_panel_before != null else Color.TRANSPARENT
	var recov_sz_before: int = recov_msg.get_theme_font_size("font_size") if recov_msg != null else 0

	# 4. TournamentMovelistOverlay
	var movelist_ov := TournamentMovelistOverlay.new()
	movelist_ov.setup(false)
	host.add_child(movelist_ov)
	var mv_panel_before: StyleBoxFlat = movelist_ov.panel.get_theme_stylebox("panel") as StyleBoxFlat
	var mv_bg_before: Color = mv_panel_before.bg_color if mv_panel_before != null else Color.TRANSPARENT
	var mv_sz_before: int = movelist_ov.summary_label.get_theme_font_size("font_size")

	# Toggle High Contrast ON and scale up typography to 1.5x via live GameState.settings_changed
	GameState.set_setting("high_contrast_enabled", true)
	GameState.set_setting("ui_text_scale", 1.5)

	var pause_panel_hc: StyleBoxFlat = pause_ov._main_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var pause_sz_after: int = pause_sample_lbl.get_theme_font_size("font_size") if pause_sample_lbl != null else 0
	var pause_hc_ok: bool = (
		pause_min_ok
		and pause_panel_hc != null
		and pause_panel_hc.bg_color != pause_bg_before
		and pause_panel_hc.border_color == UiThemeFactory.COL_HC_BORDER
		and pause_sz_before >= UiThemeFactory.MIN_FONT_SIZE
		and pause_sz_after > pause_sz_before
	)
	check_fn.call(
		pause_hc_ok, "UiThemeFactory: MatchPauseOverlay >= 14px floor, live High Contrast & ui_text_scale refresh OK"
	)

	var rec_panel_hc: StyleBoxFlat = reconnect_ov._modal_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var rec_sz_after: int = reconnect_ov._subtitle_lbl.get_theme_font_size("font_size")
	var rec_hc_ok: bool = (
		rec_panel_hc != null
		and rec_panel_hc.bg_color == UiThemeFactory.COL_HC_BG
		and rec_panel_hc.bg_color != rec_bg_before
		and reconnect_ov._scrim != null
		and reconnect_ov._scrim.color == UiThemeFactory.COL_HC_BG
		and rec_sz_after > rec_sz_before
	)
	check_fn.call(rec_hc_ok, "UiThemeFactory: GamepadReconnectModal live High Contrast & ui_text_scale refresh OK")

	var recov_panel_hc: StyleBoxFlat = (
		recov_card.get_theme_stylebox("panel") as StyleBoxFlat if recov_card != null else null
	)
	var recov_sz_after: int = recov_msg.get_theme_font_size("font_size") if recov_msg != null else 0
	var recov_hc_ok: bool = (
		recov_panel_hc != null
		and recov_panel_hc.bg_color == UiThemeFactory.COL_HC_BG
		and recov_panel_hc.bg_color != recov_bg_before
		and recov_backdrop != null
		and recov_backdrop.color == UiThemeFactory.COL_HC_BG
		and recov_sz_after > recov_sz_before
	)
	check_fn.call(recov_hc_ok, "UiThemeFactory: RuntimeRecoveryOverlay live High Contrast & ui_text_scale refresh OK")

	var mv_panel_hc: StyleBoxFlat = movelist_ov.panel.get_theme_stylebox("panel") as StyleBoxFlat
	var mv_sz_after: int = movelist_ov.summary_label.get_theme_font_size("font_size")
	var mv_hc_ok: bool = (
		mv_panel_hc != null
		and mv_panel_hc.bg_color == UiThemeFactory.COL_HC_BG
		and mv_panel_hc.bg_color != mv_bg_before
		and movelist_ov._backdrop != null
		and movelist_ov._backdrop.color == UiThemeFactory.COL_HC_BG
		and mv_sz_after > mv_sz_before
	)
	check_fn.call(mv_hc_ok, "UiThemeFactory: TournamentMovelistOverlay live High Contrast & ui_text_scale refresh OK")

	# Verify initial _build_ui() respects High Contrast when already enabled before instantiation
	var recov_init_hc: CanvasLayer = new_recovery_fn.call() as CanvasLayer
	host.add_child(recov_init_hc)
	var recov_init_bg: ColorRect = recov_init_hc.get("_backdrop") as ColorRect
	var recov_init_msg: Label = recov_init_hc.get("_message_lbl") as Label
	var mv_init_hc := TournamentMovelistOverlay.new()
	mv_init_hc.setup(false)
	host.add_child(mv_init_hc)
	var init_hc_ok: bool = (
		recov_init_bg != null
		and recov_init_bg.color == UiThemeFactory.COL_HC_BG
		and recov_init_msg != null
		and recov_init_msg.get_theme_color("font_color") == UiThemeFactory.COL_HC_TEXT
		and mv_init_hc._backdrop != null
		and mv_init_hc._backdrop.color == UiThemeFactory.COL_HC_BG
		and mv_init_hc.summary_label.get_theme_color("font_color") == UiThemeFactory.COL_HC_TEXT
		and mv_init_hc._footer_lbl.get_theme_color("font_color") == UiThemeFactory.COL_HC_TEXT
	)
	check_fn.call(
		init_hc_ok, "UiThemeFactory: Overlays built with High Contrast active initialize COL_HC_* surfaces/labels OK"
	)
	host.remove_child(recov_init_hc)
	recov_init_hc.free()
	host.remove_child(mv_init_hc)
	mv_init_hc.free()

	# Clean up temporary overlays and restore settings
	host.remove_child(pause_ov)
	pause_ov.free()
	host.remove_child(reconnect_ov)
	reconnect_ov.free()
	host.remove_child(movelist_ov)
	movelist_ov.free()

	GameState.set_setting("high_contrast_enabled", old_hc)
	GameState.set_setting("ui_text_scale", old_scale)
	await host.get_tree().process_frame
