extends RefCounted

## Suite modulare estratta da verify_project.gd per mantenere il file principale entro max-file-lines.
## Copre Match History / Replay Library / Telemetry UI e Focus Coordinator / Joypad Remapping.

const SCENE_TITLE_SCREEN := "res://scenes/title/title_screen.tscn"
const SCENE_TOP_SECRET := "res://scenes/dossier/TopSecretBunkerFile.tscn"

var _runner: Node = null


func _init(runner: Node) -> void:
	_runner = runner


func run_match_history_and_telemetry() -> void:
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

	_runner._check(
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
	_runner._check(
		records_ok, "MatchHistory: CPU, local P2 & tournament matches persist history, fighter_records & filters OK"
	)

	# 3. Telemetry UI rendering (populated + filter + EN/IT locale + focus wiring + empty state)
	var idme_t := IdMeTerminalOverlay.new()
	_runner.add_child(idme_t)
	GameState.set_locale("en", false)
	idme_t.open_dossier("telemetry")
	await _runner.get_tree().process_frame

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
		await _runner.get_tree().process_frame
	var list_tourn: Node = idme_t.find_child("IdMeMatchHistoryList", true, false)
	var filter_ui_ok: bool = list_tourn != null and list_tourn.get_child_count() == 1

	GameState.set_locale("it", false)
	await _runner.get_tree().process_frame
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
	await _runner.get_tree().process_frame
	var empty_rec_lbl: Label = idme_t.find_child("IdMeFighterRecordsEmpty", true, false) as Label
	var empty_hist_lbl: Label = idme_t.find_child("IdMeMatchHistoryEmpty", true, false) as Label
	var empty_ui_ok: bool = empty_rec_lbl != null and empty_hist_lbl != null

	idme_t.close_terminal()
	_runner.remove_child(idme_t)
	idme_t.free()
	_runner._check(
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
	_runner._check(cap_ok, "MatchHistory: 50-entry cap evicts oldest entries cleanly OK")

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
		_runner
		. _check(
			legacy_ok,
			"MatchHistory: legacy SAVE_VERSION := 3 save without match_history/fighter_records passes checksum & hydrates OK"
		)
	)

	# 6. MatchReplayRecorder zero-allocation round-trip, atomic sidecar I/O & round markers
	var rp_rec := MatchReplayRecorder.new(256)
	(
		rp_rec
		. start_recording(
			{
				"match_id": "M-VERIFY-001",
				"build_version": GameState.get_build_version(),
				"rng_seed": 4242,
				"player_id": "nastysean",
				"player_form_id": "",
				"opponent_id": "sonny_sawjer",
				"opponent_form_id": "",
				"arena_id": "owl_cave_arena",
				"cage_enabled": false,
				"mode": "match",
				"p2_is_local": false,
				"ai_difficulty": "normal",
				"best_of": 3,
			}
		)
	)
	rp_rec.mark_round_start(0, 0)
	for f_i: int in range(30):
		rp_rec.push_frame(
			0.5,
			0.0,
			MatchReplayRecorder.REL_NEUTRAL,
			MatchReplayRecorder.BTN_LIGHT if f_i == 5 else 0,
			-0.4,
			0.2,
			MatchReplayRecorder.REL_UP,
			MatchReplayRecorder.BTN_BLOCK if f_i == 10 else 0
		)
	rp_rec.mark_round_start(1, 0)
	for f_j: int in range(30):
		rp_rec.push_frame(
			0.0,
			0.5,
			MatchReplayRecorder.REL_DOWN,
			MatchReplayRecorder.BTN_SPECIAL if f_j == 3 else 0,
			0.25,
			-0.25,
			MatchReplayRecorder.REL_NEUTRAL,
			MatchReplayRecorder.BTN_HEAVY if f_j == 8 else 0
		)
	rp_rec.stop_recording({"p1_won": true, "p1_rounds": 2, "p2_rounds": 0, "duration_sec": 12})

	var test_uid: String = "SLG-CAFE-BEEF"
	GameState._reset_profile_state()
	GameState.slug_uid = test_uid
	GameState.profile_registered = true
	GameState.is_guest_session = false

	var save_res: Dictionary = MatchReplayLibrary.save_match_replay(GameState, rp_rec, "M-VERIFY-001")
	var saved_path: String = str(save_res.get("path", ""))
	var peek_hdr: Dictionary = MatchReplayRecorder.peek_header(saved_path)
	var loaded_rec: MatchReplayRecorder = MatchReplayRecorder.load_from_file(saved_path)
	var replay_io_ok: bool = (
		bool(save_res.get("ok", false))
		and not saved_path.is_empty()
		and FileAccess.file_exists(saved_path)
		and str(peek_hdr.get("build_version", "")) == GameState.get_build_version()
		and loaded_rec != null
		and loaded_rec.get_frame_count() == 60
		and loaded_rec.get_round_count() == 2
		and loaded_rec.get_round_start_frame(1) == 30
		and loaded_rec.get_round_scores(1) == Vector2i(1, 0)
		and loaded_rec.start_playback()
	)
	if replay_io_ok:
		var stepped_ok: bool = true
		for f_k: int in range(6):
			if not loaded_rec.step_playback():
				stepped_ok = false
				break
		replay_io_ok = (
			stepped_ok
			and is_equal_approx(loaded_rec.cur_p1_move_x, 0.5)
			and (loaded_rec.cur_p1_buttons & MatchReplayRecorder.BTN_LIGHT) != 0
		)
	_runner._check(
		replay_io_ok, "MatchReplay: MatchReplayRecorder atomic sidecar save/load, header peek & round markers OK"
	)

	# 7. Rolling 20-replay auto-eviction preserves favorited replays + build version mismatch guard
	GameState.match_history.clear()
	var fav_match_id: String = "M-VERIFY-FAV-00"
	var fav_res: Dictionary = MatchReplayLibrary.save_match_replay(GameState, rp_rec, fav_match_id)
	(
		GameState
		. match_history
		. append(
			{
				"match_id": fav_match_id,
				"replay_file": str(fav_res.get("replay_file", "")),
				"build_version": GameState.get_build_version(),
				"is_favorite": false,
				"player_id": "nastysean",
				"opponent_id": "sonny_sawjer",
				"mode": "match",
				"p2_is_local": false,
				"best_of": 3,
				"p1_won": true,
				"p1_rounds": 2,
				"p2_rounds": 1,
				"duration_sec": 45,
				"arena_id": "owl_cave_arena",
				"timestamp_utc": "2026-01-01T00:00:00Z",
			}
		)
	)
	var fav_toggled: bool = MatchReplayLibrary.toggle_match_favorite(GameState, fav_match_id)
	for r_idx: int in range(24):
		var mid: String = "M-VERIFY-AUTO-%02d" % r_idx
		var r_save: Dictionary = MatchReplayLibrary.save_match_replay(GameState, rp_rec, mid)
		(
			GameState
			. match_history
			. append(
				{
					"match_id": mid,
					"replay_file": str(r_save.get("replay_file", "")),
					"build_version": GameState.get_build_version(),
					"is_favorite": false,
					"player_id": "sonny_sawjer" if (r_idx % 2 == 0) else "nastysean",
					"opponent_id": "dazz",
					"mode": "match",
					"p2_is_local": false,
					"best_of": 3,
					"p1_won": true,
					"p1_rounds": 2,
					"p2_rounds": 0,
					"duration_sec": 30 + r_idx,
					"arena_id": "owl_cave_arena",
					"timestamp_utc": "2026-01-01T00:01:00Z",
				}
			)
		)
	var pruned_cnt: int = MatchReplayLibrary.prune_auto_saved_replays(GameState)
	var fav_path: String = MatchReplayLibrary.get_replay_file_path(GameState, str(fav_res.get("replay_file", "")))
	var remaining_non_fav: int = 0
	var rdir_abs: String = ProjectSettings.globalize_path(MatchReplayLibrary.get_profile_replays_dir(GameState))
	var rdir_acc: DirAccess = DirAccess.open(rdir_abs)
	if rdir_acc != null:
		rdir_acc.list_dir_begin()
		var rf_name: String = rdir_acc.get_next()
		while not rf_name.is_empty():
			if not rdir_acc.current_is_dir() and rf_name.ends_with(".replay"):
				if rf_name != str(fav_res.get("replay_file", "")):
					remaining_non_fav += 1
			rf_name = rdir_acc.get_next()
		rdir_acc.list_dir_end()
	var eviction_ok: bool = (
		fav_toggled
		and pruned_cnt >= 4
		and remaining_non_fav == GameState.MAX_AUTO_REPLAYS
		and FileAccess.file_exists(fav_path)
	)
	_runner._check(
		eviction_ok, "MatchReplay: 20-replay auto-eviction keeps <=20 non-favorite files & preserves favorites OK"
	)

	# 8. Build-version mismatch detection & IdMeTerminalOverlay fighter filter / Favorite / Watch Replay UI
	var old_entry_mid: String = "M-VERIFY-OLD-BUILD"
	var old_rec := MatchReplayRecorder.new(64)
	old_rec.start_recording({"match_id": old_entry_mid, "build_version": "0.1.0-legacy"})
	old_rec.push_frame(0.0, 0.0, 0, 0, 0.0, 0.0, 0, 0)
	old_rec.stop_recording()
	var old_rf: String = "%s.replay" % old_entry_mid
	var old_path: String = MatchReplayLibrary.get_replay_file_path(GameState, old_rf)
	old_rec.save_to_file_atomic(old_path)
	var old_entry: Dictionary = {
		"match_id": old_entry_mid,
		"replay_file": old_rf,
		"build_version": "0.1.0-legacy",
		"is_favorite": false,
		"player_id": "aledez",
		"opponent_id": "dazz",
		"mode": "match",
		"p2_is_local": false,
		"best_of": 3,
		"p1_won": false,
		"p1_rounds": 1,
		"p2_rounds": 2,
		"duration_sec": 88,
		"arena_id": "owl_cave_arena",
		"timestamp_utc": "2025-12-01T00:00:00Z",
	}
	GameState.match_history.append(old_entry)
	var status_incompat: String = MatchReplayLibrary.get_replay_status(GameState, old_entry)
	var status_ready: String = MatchReplayLibrary.get_replay_status(GameState, GameState.match_history[0])

	var idme_rp := IdMeTerminalOverlay.new()
	_runner.add_child(idme_rp)
	GameState.set_locale("en", false)
	idme_rp.open_dossier("telemetry")
	await _runner.get_tree().process_frame
	var incompat_badge: Node = idme_rp.find_child("MatchIncompatibleBadge_0", true, false)
	var watch_btn_0: Button = idme_rp.find_child("MatchWatchReplayBtn_0", true, false) as Button
	var watch_btn_1: Button = idme_rp.find_child("MatchWatchReplayBtn_1", true, false) as Button
	var fav_btn_0: Button = idme_rp.find_child("MatchFavoriteBtn_0", true, false) as Button
	var ff_aledez: Button = idme_rp.find_child("IdMeTelemetryFighterFilter_aledez", true, false) as Button
	var replay_ui_ok: bool = (
		status_incompat == "incompatible"
		and status_ready == "ready"
		and incompat_badge != null
		and watch_btn_0 != null
		and watch_btn_0.disabled
		and watch_btn_1 != null
		and not watch_btn_1.disabled
		and fav_btn_0 != null
		and ff_aledez != null
		and not idme_rp.launch_match_replay(old_entry)
	)
	if ff_aledez != null:
		ff_aledez.emit_signal("pressed")
		await _runner.get_tree().process_frame
		var filtered_list: Node = idme_rp.find_child("IdMeMatchHistoryList", true, false)
		replay_ui_ok = replay_ui_ok and filtered_list != null and filtered_list.get_child_count() == 1
	idme_rp.close_terminal()
	_runner.remove_child(idme_rp)
	idme_rp.free()
	_runner._check(
		replay_ui_ok,
		"MatchReplay UI: incompatible build badge/disabled playback, ready Watch Replay, Favorite & fighter filter OK"
	)

	# 9. TournamentMatch read-only replay playback mode: controls work & zero career stat mutation
	var prev_pending: Dictionary = GameState.pending_match.duplicate(true)
	var stats_before_played: int = GameState.matches_played
	var stats_before_won: int = GameState.matches_won
	var stats_before_hist: int = GameState.match_history.size()
	var stats_before_trophies: int = GameState.trophies_unlocked.size()
	GameState.pending_match = {
		"mode": "replay",
		"replay_path": fav_path,
		"return_overlay": "id_me_telemetry",
		"player_id": "nastysean",
		"opponent_id": "sonny_sawjer",
		"arena_id": "owl_cave_arena",
		"best_of": 3,
	}
	var arena_ps: PackedScene = load("res://scenes/tournament/tournament_arena.tscn") as PackedScene
	var replay_match_ok: bool = false
	if arena_ps != null:
		var tm_node: Node = arena_ps.instantiate()
		_runner.add_child(tm_node)
		await _runner.get_tree().process_frame
		await _runner.get_tree().physics_frame
		var is_rp_mode: bool = bool(tm_node.call("is_replay_mode"))
		var spd1: float = float(tm_node.call("cycle_replay_speed"))
		var spd2: float = float(tm_node.call("cycle_replay_speed"))
		var spd3: float = float(tm_node.call("cycle_replay_speed"))
		tm_node.call("toggle_replay_pause")
		var paused_on: bool = bool(tm_node.call("is_replay_paused"))
		tm_node.call("toggle_replay_pause")
		var paused_off: bool = not bool(tm_node.call("is_replay_paused"))
		var skipped_r: int = int(tm_node.call("skip_replay_round", 1))
		tm_node.call("_finish_match")
		await _runner.get_tree().process_frame
		replay_match_ok = (
			is_rp_mode
			and is_equal_approx(spd1, 2.0)
			and is_equal_approx(spd2, 0.5)
			and is_equal_approx(spd3, 1.0)
			and paused_on
			and paused_off
			and skipped_r == 2
			and GameState.matches_played == stats_before_played
			and GameState.matches_won == stats_before_won
			and GameState.match_history.size() == stats_before_hist
			and GameState.trophies_unlocked.size() == stats_before_trophies
		)
		_runner.remove_child(tm_node)
		tm_node.free()
		if _runner.has_node("/root/TimeScaleManager"):
			_runner.get_node("/root/TimeScaleManager").call("clear_all")
	GameState.pending_match = prev_pending
	_runner._check(
		replay_match_ok,
		"MatchReplay Playback: TournamentMatch read-only mode, pause/speed/round-skip & zero stat mutation OK"
	)

	# Cleanup temporary test profile replays dir
	var test_prof_abs: String = ProjectSettings.globalize_path("%s/%s" % [GameState._p_profiles_dir(), test_uid])
	if DirAccess.dir_exists_absolute(test_prof_abs):
		var cleanup_rdir: String = test_prof_abs.path_join(GameState.REPLAYS_SUBDIR)
		if DirAccess.dir_exists_absolute(cleanup_rdir):
			var cd_acc: DirAccess = DirAccess.open(cleanup_rdir)
			if cd_acc != null:
				cd_acc.list_dir_begin()
				var cf: String = cd_acc.get_next()
				while not cf.is_empty():
					if not cd_acc.current_is_dir():
						DirAccess.remove_absolute(cleanup_rdir.path_join(cf))
					cf = cd_acc.get_next()
				cd_acc.list_dir_end()
			DirAccess.remove_absolute(cleanup_rdir)
		var cd_prof: DirAccess = DirAccess.open(test_prof_abs)
		if cd_prof != null:
			cd_prof.list_dir_begin()
			var pf: String = cd_prof.get_next()
			while not pf.is_empty():
				if not cd_prof.current_is_dir():
					DirAccess.remove_absolute(test_prof_abs.path_join(pf))
				pf = cd_prof.get_next()
			cd_prof.list_dir_end()
		DirAccess.remove_absolute(test_prof_abs)

	# Restore GameState
	GameState._reset_profile_state()
	GameState._apply_progress_dict(prev_state)
	GameState.is_guest_session = prev_guest
	GameState.profile_registered = prev_registered
	GameState.set_locale(prev_locale, false)
	UiFocusManager.clear_scope_stack()


func run_focus_coordinator_and_joypad_remapping() -> void:
	# 1. InputManager: Steam Deck classification & glyphs
	var prev_dev: String = InputManager.current_device
	var prev_joy_id: int = InputManager.last_joy_id
	var prev_preset: String = GameState.input_preset
	var prev_dz: float = GameState.stick_deadzone
	var prev_bindings: Dictionary = GameState.custom_bindings.duplicate(true)

	var sd_cls_ok: bool = (
		InputManager.classify_joypad_name("Steam Deck") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("Valve Steam Virtual Gamepad") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("Generic USB Pad") == InputManager.DEVICE_GAMEPAD
	)
	InputManager.set_device(InputManager.DEVICE_STEAM_DECK)
	var sd_glyph_ok: bool = (
		InputManager.get_glyph_set(InputManager.DEVICE_STEAM_DECK) != null
		and InputManager.get_device_label() == "STEAM DECK"
	)
	_runner._check(sd_cls_ok and sd_glyph_ok, "Focus/Input: Steam Deck classification & glyph set OK")

	# 2. InputManager: joypad button + trigger serialization, apply, persist, format, PC coexistence & reset
	InputManager.reset_bindings_to_default()
	var key_p := InputEventKey.new()
	key_p.physical_keycode = KEY_P
	var joy_y := InputEventJoypadButton.new()
	joy_y.button_index = JOY_BUTTON_Y
	joy_y.pressed = true
	var joy_lt := InputEventJoypadMotion.new()
	joy_lt.axis = JOY_AXIS_TRIGGER_LEFT
	joy_lt.axis_value = 1.0

	var pc_bind_ok: bool = InputManager.remap_action("attack_light", key_p)
	var joy_btn_ok: bool = InputManager.remap_action("attack_light", joy_y)
	var joy_axis_ok: bool = InputManager.remap_action("special_move", joy_lt)
	InputManager.set_device(InputManager.DEVICE_STEAM_DECK)
	var sd_labels_ok: bool = (
		InputManager.get_action_pc_binding_label("attack_light").contains("P")
		and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_STEAM_DECK) == "[Y]"
		and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_PS) == "[△]"
		and InputManager.get_action_joypad_binding_label("special_move", InputManager.DEVICE_STEAM_DECK) == "[L2]"
		and InputManager.get_action_joypad_binding_label("special_move", InputManager.DEVICE_XBOX) == "[LT]"
		and InputManager.glyph("LIGHT") == "[Y]"
	)
	var saved_cb: Dictionary = InputManager.custom_bindings.duplicate(true)
	InputManager.reset_bindings_to_default()
	var reset_joy_ok: bool = (
		InputManager.custom_bindings.is_empty()
		and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_STEAM_DECK) != "[Y]"
	)
	InputManager.apply_custom_bindings(saved_cb)
	var reapply_ok: bool = (
		InputManager.get_action_pc_binding_label("attack_light").contains("P")
		and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_STEAM_DECK) == "[Y]"
		and InputManager.get_action_joypad_binding_label("special_move", InputManager.DEVICE_STEAM_DECK) == "[L2]"
	)
	InputManager.reset_bindings_to_default()
	_runner._check(
		pc_bind_ok and joy_btn_ok and joy_axis_ok and sd_labels_ok and reset_joy_ok and reapply_ok,
		"Focus/Input: Joypad button/trigger remap, persist, format, PC coexistence & reset OK"
	)

	# 3. TopSecretBunkerFile: first-frame focus, 7 active vs 9 CLASSIFIED FOCUS_NONE, neighbors & non-
	# zero last_joy_id rotation
	var bf_ps: PackedScene = load(SCENE_TOP_SECRET) as PackedScene
	if bf_ps != null:
		var bf: TopSecretBunkerFile = bf_ps.instantiate() as TopSecretBunkerFile
		_runner.add_child(bf)
		var vp: Viewport = _runner.get_viewport()
		var first_owner: Control = vp.gui_get_focus_owner()
		var bf_first_focus_ok: bool = (
			first_owner != null and is_instance_valid(first_owner) and str(first_owner.name) == "SlotBtn_01_nastysean"
		)
		var active_focusable_cnt: int = 0
		var classified_excluded_cnt: int = 0
		for slot_d: Dictionary in TopSecretBunkerFile.ROSTER_SLOTS:
			var sid: String = str(slot_d.get("id", ""))
			var sbtn: Button = bf._slot_buttons.get(sid, null) as Button
			if sbtn == null:
				continue
			if bool(slot_d.get("classified", false)):
				if sbtn.focus_mode == Control.FOCUS_NONE and sbtn.disabled:
					classified_excluded_cnt += 1
			else:
				if sbtn.focus_mode == Control.FOCUS_ALL and not sbtn.disabled:
					active_focusable_cnt += 1
		var slot1: Button = bf._slot_buttons.get("nastysean", null) as Button
		var slot2: Button = bf._slot_buttons.get("sonny_sawjer", null) as Button
		var tab0: Button = bf._tab_buttons[0] if not bf._tab_buttons.is_empty() else null
		var bf_neighbors_ok: bool = (
			slot1 != null
			and slot2 != null
			and tab0 != null
			and not slot1.focus_neighbor_bottom.is_empty()
			and not slot2.focus_neighbor_right.is_empty()
			and not tab0.focus_neighbor_right.is_empty()
			and not tab0.focus_neighbor_left.is_empty()
		)
		# Non-zero joypad ID right-stick rotation (ignores device 0 when last_joy_id == 2)
		InputManager.last_joy_id = 2
		var yaw_before: float = float(bf.get_preview_state().get("yaw_rad", 0.0))
		var rx_dev0 := InputEventJoypadMotion.new()
		rx_dev0.device = 0
		rx_dev0.axis = JOY_AXIS_RIGHT_X
		rx_dev0.axis_value = 0.85
		bf._input(rx_dev0)
		bf._process(0.25)
		var yaw_after_dev0: float = float(bf.get_preview_state().get("yaw_rad", yaw_before))
		var rx_ev := InputEventJoypadMotion.new()
		rx_ev.device = 2
		rx_ev.axis = JOY_AXIS_RIGHT_X
		rx_ev.axis_value = 0.85
		bf._input(rx_ev)
		bf._process(0.25)
		var yaw_after: float = float(bf.get_preview_state().get("yaw_rad", yaw_before))
		var rx_zero := InputEventJoypadMotion.new()
		rx_zero.device = 2
		rx_zero.axis = JOY_AXIS_RIGHT_X
		rx_zero.axis_value = 0.0
		bf._input(rx_zero)
		var bf_rot_ok: bool = (
			bf._get_active_joy_id() == 2
			and is_equal_approx(yaw_before, yaw_after_dev0)
			and not is_equal_approx(yaw_before, yaw_after)
		)
		_runner._check(
			(
				bf_first_focus_ok
				and active_focusable_cnt == 7
				and classified_excluded_cnt == 9
				and bf_neighbors_ok
				and bf_rot_ok
			),
			(
				"Focus/Input: TopSecretBunkerFile first-frame focus, 7 active/9 CLASSIFIED excluded, "
				+ "neighbors & non-zero joypad rotation OK"
			)
		)
		_runner.remove_child(bf)
		bf.free()

	# 4. GameHud: first-frame focus & neighbors on show_pause() and show_karma_choice()
	var hud_f := GameHud.new()
	_runner.add_child(hud_f)
	hud_f.show_pause()
	var pause_owner: Control = _runner.get_viewport().gui_get_focus_owner()
	var pause_ok: bool = (
		pause_owner != null
		and is_instance_valid(pause_owner)
		and str(pause_owner.name) == "PauseToggle_auto_camera"
		and not pause_owner.focus_neighbor_bottom.is_empty()
		and UiFocusManager.get_scope_depth() >= 1
	)
	hud_f.close_overlay()
	hud_f.show_karma_choice()
	var karma_owner: Control = _runner.get_viewport().gui_get_focus_owner()
	var karma_ok: bool = (
		karma_owner != null
		and is_instance_valid(karma_owner)
		and str(karma_owner.name) == "KarmaChoiceBtn_0"
		and not karma_owner.focus_neighbor_bottom.is_empty()
		and not hud_f._overlay_close_btn.visible
	)
	_runner.remove_child(hud_f)
	hud_f.free()
	_runner._check(
		pause_ok and karma_ok,
		"Focus/Input: GameHud show_pause() & show_karma_choice() first-frame focus & neighbors OK"
	)

	# 5. IdMeTerminalOverlay: onboarding focuses _tag_input first, non-dismissible when
	# allow_cancel=false, dismissible on ui_cancel otherwise
	var idme_f := IdMeTerminalOverlay.new()
	_runner.add_child(idme_f)
	idme_f.open_onboarding(false)
	var onb_owner: Control = _runner.get_viewport().gui_get_focus_owner()
	var onb_focus_ok: bool = (
		onb_owner != null
		and is_instance_valid(onb_owner)
		and str(onb_owner.name) == "OnboardingTagInput"
		and not onb_owner.focus_neighbor_right.is_empty()
		and not onb_owner.focus_neighbor_bottom.is_empty()
	)
	var cancel_ev := InputEventAction.new()
	cancel_ev.action = "ui_cancel"
	cancel_ev.pressed = true
	idme_f._input(cancel_ev)
	var non_dismiss_ok: bool = idme_f.visible and idme_f.current_mode == IdMeTerminalOverlay.Mode.ONBOARDING
	var idme_f_prev_reg: bool = GameState.profile_registered
	GameState.profile_registered = true
	idme_f.open_onboarding(true)
	idme_f._input(cancel_ev)
	var dismiss_onb_ok: bool = idme_f.visible and idme_f.current_mode == IdMeTerminalOverlay.Mode.DOSSIER
	idme_f._input(cancel_ev)
	var dismiss_dossier_ok: bool = not idme_f.visible
	GameState.profile_registered = idme_f_prev_reg
	_runner.remove_child(idme_f)
	idme_f.free()
	_runner._check(
		onb_focus_ok and non_dismiss_ok and dismiss_onb_ok and dismiss_dossier_ok,
		"Focus/Input: IdMeTerminalOverlay tag focus, allow_cancel guard & ui_cancel dismiss OK"
	)

	# 6. TitleScreen: settings rebuild focus preservation, joypad remap, ui_cancel remap cancel & modal close focus restore
	var ts_ps: PackedScene = load(SCENE_TITLE_SCREEN) as PackedScene
	if ts_ps != null:
		var ts: Control = ts_ps.instantiate() as Control
		_runner.add_child(ts)
		var btn_settings: Control = ts.find_child("BtnSettings", true, false) as Control
		if btn_settings != null:
			btn_settings.grab_focus()
		ts.call("_open_settings_modal", "controls")
		var depth_open: int = UiFocusManager.get_scope_depth()
		var preset_chk: Control = ts.find_child("ControlsPresetCheck", true, false) as Control
		if preset_chk != null:
			preset_chk.grab_focus()
		ts.call("_refresh_settings_tab", "controls")
		var after_rebuild_owner: Control = _runner.get_viewport().gui_get_focus_owner()
		var rebuild_focus_ok: bool = (
			after_rebuild_owner != null
			and is_instance_valid(after_rebuild_owner)
			and str(after_rebuild_owner.name) == "ControlsPresetCheck"
		)
		# Joypad button remap in TitleScreen._input (dual-column gamepad scope)
		ts.set("_awaiting_remap_action", "attack_light")
		ts.set("_awaiting_remap_scope", InputManager.BINDING_SCOPE_GAMEPAD)
		var jb_ev := InputEventJoypadButton.new()
		jb_ev.button_index = JOY_BUTTON_Y
		jb_ev.pressed = true
		ts._input(jb_ev)
		var ts_remap_owner: Control = _runner.get_viewport().gui_get_focus_owner()
		var ts_joy_remap_ok: bool = (
			str(ts.get("_awaiting_remap_action")).is_empty()
			and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_STEAM_DECK) == "[Y]"
			and ts_remap_owner != null
			and str(ts_remap_owner.name) == "RemapBtn_gamepad_attack_light"
		)
		# Cancel remap with ui_cancel
		ts.set("_awaiting_remap_action", "jump")
		ts.set("_awaiting_remap_scope", InputManager.BINDING_SCOPE_GAMEPAD)
		ts._input(cancel_ev)
		var ts_cancel_remap_owner: Control = _runner.get_viewport().gui_get_focus_owner()
		var ts_cancel_remap_ok: bool = (
			str(ts.get("_awaiting_remap_action")).is_empty()
			and bool(ts.get("_modal_layer").visible)
			and ts_cancel_remap_owner != null
			and str(ts_cancel_remap_owner.name) == "RemapBtn_gamepad_jump"
		)
		# Close modal with ui_cancel and restore focus to BtnSettings
		ts._unhandled_input(cancel_ev)
		var restored_owner: Control = _runner.get_viewport().gui_get_focus_owner()
		var ts_close_restore_ok: bool = (
			not bool(ts.get("_modal_layer").visible)
			and restored_owner != null
			and str(restored_owner.name) == "BtnSettings"
		)
		_runner.remove_child(ts)
		ts.free()
		_runner._check(
			depth_open >= 1 and rebuild_focus_ok and ts_joy_remap_ok and ts_cancel_remap_ok and ts_close_restore_ok,
			"Focus/Input: TitleScreen rebuild focus preservation, joypad remap, ui_cancel cancel & focus restore OK"
		)

	# Restore InputManager & GameState cleanly
	InputManager.reset_bindings_to_default()
	GameState.set_setting("input_preset", prev_preset)
	GameState.set_setting("stick_deadzone", prev_dz)
	GameState.set_setting("custom_bindings", prev_bindings)
	InputManager.apply_pc_preset(prev_preset)
	if not prev_bindings.is_empty():
		InputManager.apply_custom_bindings(prev_bindings)
	InputManager.last_joy_id = prev_joy_id
	InputManager.set_device(prev_dev)
	UiFocusManager.clear_scope_stack()
