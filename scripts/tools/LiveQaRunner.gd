extends Node

## Live Playtest Runner per test E2E su Godot 4.8 Forward+ (`-- --live-qa=<suite>`).
## Inerte (zero allocazioni, _process/_physics_process spenti) durante il gioco normale.

const SANDBOX_DIR: String = "user://live_qa_sandbox"
const HUB_SCENE_PATH: String = "res://scenes/hub/SlugBunkerHub.tscn"
const ARENA_SCENE_PATH: String = "res://scenes/tournament/tournament_arena.tscn"
const STEP_TIMEOUT_SEC: float = 10.0

var _active: bool = false
var _suite: String = "full"
var _qa_out: String = "res://tmp/live_qa"
var _qa_res: String = "1280x720"
var _out_dir_abs: String = ""

var _current_step: String = "boot"
var _step_elapsed: float = 0.0
var _failed: bool = false
var _ui_issues_count: int = 0

func _ready() -> void:
	set_physics_process(false)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var found: bool = false
	for raw_arg: String in args:
		if raw_arg == "--live-qa":
			found = true
			_suite = "full"
		elif raw_arg.begins_with("--live-qa="):
			found = true
			_suite = raw_arg.substr("--live-qa=".length()).strip_edges().to_lower()
			if _suite.is_empty():
				_suite = "full"
		elif raw_arg.begins_with("--qa-out="):
			var val: String = raw_arg.substr("--qa-out=".length()).strip_edges()
			if not val.is_empty():
				_qa_out = val
		elif raw_arg.begins_with("--qa-res="):
			var val: String = raw_arg.substr("--qa-res=".length()).strip_edges()
			if not val.is_empty():
				_qa_res = val

	if not found:
		set_process(false)
		set_physics_process(false)
		return

	_active = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out_dir_abs = _resolve_out_dir(_qa_out, _qa_res)
	DirAccess.make_dir_recursive_absolute(_out_dir_abs)

	_clean_sandbox()
	if has_node("/root/GameState"):
		GameState.load_data()

	set_process(true)
	print("[LIVE_QA] Start suite=%s res=%s out=%s" % [_suite, _qa_res, _out_dir_abs])
	call_deferred("_run_selected_suite")

func _process(delta: float) -> void:
	if not _active or _failed:
		return
	_step_elapsed += delta
	if _step_elapsed >= STEP_TIMEOUT_SEC:
		_on_watchdog_timeout()

func _resolve_out_dir(base_out: String, res_tag: String) -> String:
	var normalized: String = base_out.rstrip("/\\")
	var abs_base: String = ""
	if normalized.begins_with("res://") or normalized.begins_with("user://"):
		abs_base = ProjectSettings.globalize_path(normalized)
	elif normalized.is_absolute_path():
		abs_base = normalized
	else:
		abs_base = ProjectSettings.globalize_path("res://" + normalized)
	return abs_base.path_join(res_tag)

func _clean_sandbox() -> void:
	var abs_sandbox: String = ProjectSettings.globalize_path(SANDBOX_DIR)
	if DirAccess.dir_exists_absolute(abs_sandbox):
		_remove_dir_recursive(abs_sandbox)
	DirAccess.make_dir_recursive_absolute(abs_sandbox)

func _remove_dir_recursive(abs_path: String) -> void:
	var dir: DirAccess = DirAccess.open(abs_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child_path: String = abs_path.path_join(entry)
			if dir.current_is_dir():
				_remove_dir_recursive(child_path)
			else:
				DirAccess.remove_absolute(child_path)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_path)

func _set_step(step_name: String) -> void:
	_current_step = step_name
	_step_elapsed = 0.0
	print("[LIVE_QA_STEP] %s" % step_name)

func _fail(reason: String) -> void:
	if _failed:
		return
	_failed = true
	set_process(false)
	var tree: SceneTree = get_tree()
	var scene_file: String = ""
	var focus_str: String = "null"
	var paused_val: bool = false
	if tree != null:
		paused_val = tree.paused
		if tree.current_scene != null:
			scene_file = tree.current_scene.scene_file_path
	var vp: Viewport = get_viewport()
	if vp != null:
		var fo: Control = vp.gui_get_focus_owner()
		if fo != null:
			focus_str = str(fo.get_path())
	print("[LIVE_QA_FAIL] %s step=%s scene=%s focus=%s time_scale=%s paused=%s" % [
		reason, _current_step, scene_file, focus_str, str(Engine.time_scale), str(paused_val)
	])
	_save_viewport_png("fail_" + _current_step)
	if tree != null:
		tree.quit(2)

func _on_watchdog_timeout() -> void:
	_fail("Timeout")

func _save_viewport_png(shot_name: String) -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var tex: ViewportTexture = vp.get_texture()
	if tex == null:
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_out_dir_abs)
	var out_path: String = _out_dir_abs.path_join(shot_name + ".png")
	var err: Error = img.save_png(out_path)
	if err != OK:
		print("[LIVE_QA_WARN] Failed saving PNG %s err=%d" % [out_path, err])

func _capture(shot_name: String) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or _failed:
		return
	await tree.process_frame
	if _failed:
		return
	await RenderingServer.frame_post_draw
	if _failed:
		return
	_save_viewport_png(shot_name)
	print("[LIVE_QA_SHOT] %s.png" % shot_name)
	_run_3d_sanity_check()
	if _failed:
		return
	_run_ui_sanity_check()

func _run_3d_sanity_check() -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	var scene: Node = tree.current_scene
	var player_node: Node3D = scene.get_node_or_null("Player") as Node3D
	if player_node != null:
		_assert_valid_node3d_pos(player_node, "Player")
		if _failed:
			return
	var p1_node: Node3D = scene.get_node_or_null("PlayerFighter") as Node3D
	if p1_node != null:
		_assert_valid_node3d_pos(p1_node, "PlayerFighter")
		if _failed:
			return
	var p2_node: Node3D = scene.get_node_or_null("EnemyFighter") as Node3D
	if p2_node != null:
		_assert_valid_node3d_pos(p2_node, "EnemyFighter")

func _assert_valid_node3d_pos(node: Node3D, label: String) -> void:
	var p: Vector3 = node.global_position
	if is_nan(p.x) or is_nan(p.y) or is_nan(p.z):
		_fail("NaN position on %s (%s)" % [label, str(p)])
		return
	if p.y < -2.0:
		_fail("Out-of-bounds Y on %s (y=%.3f)" % [label, p.y])

func _run_ui_sanity_check() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_rect: Rect2 = vp.get_visible_rect()
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	_audit_control_tree(tree.root, vp_rect, false)

func _is_fullscreen_bg(ctrl: Control, vp_rect: Rect2) -> bool:
	if not (ctrl is ColorRect or ctrl is TextureRect):
		return false
	var r: Rect2 = ctrl.get_global_rect()
	return r.size.x >= vp_rect.size.x - 8.0 and r.size.y >= vp_rect.size.y - 8.0

func _audit_control_tree(node: Node, vp_rect: Rect2, inside_clipped: bool) -> void:
	var next_clipped: bool = inside_clipped
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.is_visible_in_tree():
			return
		if ctrl.modulate.a <= 0.01:
			return
		if ctrl is ScrollContainer or ctrl.clip_contents:
			next_clipped = true
		if not inside_clipped and not _is_fullscreen_bg(ctrl, vp_rect):
			var r: Rect2 = ctrl.get_global_rect()
			if r.size.x > 0.5 and r.size.y > 0.5:
				var out_of_vp: bool = (
					r.position.x < vp_rect.position.x - 4.0
					or r.position.y < vp_rect.position.y - 4.0
					or r.end.x > vp_rect.end.x + 4.0
					or r.end.y > vp_rect.end.y + 4.0
				)
				if out_of_vp:
					_ui_issues_count += 1
					print("[LIVE_QA_UI_ISSUE] %s rect=%s viewport=%s" % [str(ctrl.get_path()), str(r), str(vp_rect)])
			if ctrl is Label:
				var lbl: Label = ctrl as Label
				if not lbl.text.strip_edges().is_empty():
					if r.size.x < 4.0 or r.size.y < 4.0:
						_ui_issues_count += 1
						print("[LIVE_QA_UI_ISSUE] %s rect=%s viewport=%s (collapsed label)" % [str(ctrl.get_path()), str(r), str(vp_rect)])
	for child: Node in node.get_children():
		_audit_control_tree(child, vp_rect, next_clipped)

func _wait_seconds(sec: float) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var elapsed: float = 0.0
	while elapsed < sec and not _failed:
		var dt: float = maxf(0.001, get_process_delta_time())
		await tree.process_frame
		elapsed += dt

func _wait_frames(count: int) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for _i: int in range(count):
		if _failed:
			return
		await tree.process_frame

func _wait_for_scene(expected_path: String, max_wait: float = 8.0) -> Node:
	var tree: SceneTree = get_tree()
	var elapsed: float = 0.0
	while elapsed < max_wait and not _failed:
		var router_busy: bool = false
		if has_node("/root/HubSceneRouter"):
			router_busy = bool(HubSceneRouter.call("is_transitioning"))
		var cur: Node = tree.current_scene
		if cur != null and cur.scene_file_path == expected_path and not router_busy:
			await _wait_frames(3)
			return cur
		var dt: float = maxf(0.001, get_process_delta_time())
		await tree.process_frame
		elapsed += dt
	_fail("Expected scene not loaded: %s" % expected_path)
	return null

func _send_action_tap(action_name: String) -> void:
	if not InputMap.has_action(action_name):
		print("[LIVE_QA_WARN] Missing InputMap action: %s" % action_name)
		return
	var ev_down := InputEventAction.new()
	ev_down.action = action_name
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	var ev_up := InputEventAction.new()
	ev_up.action = action_name
	ev_up.pressed = false
	Input.parse_input_event(ev_up)

func _hold_actions(actions: Array[String], duration: float) -> void:
	for act: String in actions:
		if InputMap.has_action(act):
			Input.action_press(act)
	await _wait_seconds(duration)
	for act: String in actions:
		if InputMap.has_action(act):
			Input.action_release(act)

func _capture_floor_closeup(shot_name: String, look_target: Vector3, cam_pos: Vector3) -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var prev_cam: Camera3D = vp.get_camera_3d()
	var temp_cam := Camera3D.new()
	temp_cam.name = "QaFloorCloseupCam"
	temp_cam.fov = 58.0
	temp_cam.near = 0.05
	temp_cam.far = 150.0
	scene.add_child(temp_cam)
	temp_cam.global_position = cam_pos
	temp_cam.look_at(look_target, Vector3.UP)
	temp_cam.current = true
	await _capture(shot_name)
	temp_cam.current = false
	if prev_cam != null and is_instance_valid(prev_cam):
		prev_cam.current = true
	temp_cam.queue_free()
	await _wait_frames(1)

func _run_selected_suite() -> void:
	match _suite:
		"hub":
			await _suite_hub()
		"ui":
			await _suite_ui()
		"versus":
			await _suite_versus()
		"tournament":
			await _suite_tournament()
		"training":
			await _suite_training()
		"arenas":
			await _suite_arenas()
		"full":
			await _suite_hub()
			if _failed: return
			await _suite_ui()
			if _failed: return
			await _suite_versus()
			if _failed: return
			await _suite_tournament()
			if _failed: return
			await _suite_training()
			if _failed: return
			await _suite_arenas()
		_:
			_fail("Unknown suite: %s" % _suite)
			return

	if _failed:
		return
	if _ui_issues_count > 0:
		_fail("UI overflow/clipping issues detected: %d" % _ui_issues_count)
		return
	print("[LIVE_QA_PASS] suite=%s res=%s ui_issues=%d" % [_suite, _qa_res, _ui_issues_count])
	get_tree().quit(0)

func _ensure_onboarded_in_hub(hub: Node) -> void:
	if bool(hub.call("is_id_me_open")):
		var term: Node = hub.call("get_id_me_terminal")
		if term != null:
			var tag_input: LineEdit = term.find_child("OnboardingTagInput", true, false) as LineEdit
			if tag_input != null:
				tag_input.text = "QA01"
				if term.has_method("_on_onboarding_tag_changed"):
					term.call("_on_onboarding_tag_changed", "QA01")
			var confirm_btn: Button = term.find_child("OnboardingConfirmBtn", true, false) as Button
			if confirm_btn != null:
				confirm_btn.emit_signal("pressed")
			elif term.has_method("_on_onboarding_confirm_pressed"):
				term.call("_on_onboarding_confirm_pressed")
			await _wait_frames(4)
		if bool(hub.call("is_id_me_open")):
			_fail("IdMe onboarding did not close after confirm")
			return
	elif not GameState.profile_registered:
		var res: Dictionary = GameState.create_profile("QA01", "fbi_shield", "nastysean")
		if not bool(res.get("ok", false)):
			_fail("Failed to create QA profile")
			return

func _return_to_hub_and_verify() -> Node:
	if has_node("/root/TimeScaleManager"):
		TimeScaleManager.clear_all()
	Engine.time_scale = 1.0
	get_tree().paused = false
	if has_node("/root/HubSceneRouter"):
		HubSceneRouter.call("return_to_hub")
	else:
		get_tree().change_scene_to_file(HUB_SCENE_PATH)
	var hub: Node = await _wait_for_scene(HUB_SCENE_PATH)
	if hub == null:
		return null
	if get_tree().paused:
		_fail("SceneTree still paused after returning to Hub")
		return null
	if not is_equal_approx(Engine.time_scale, 1.0):
		_fail("Engine.time_scale != 1.0 after returning to Hub (%s)" % str(Engine.time_scale))
		return null
	return hub

func _suite_hub() -> void:
	_set_step("hub_load")
	var hub: Node = await _wait_for_scene(HUB_SCENE_PATH)
	if hub == null:
		return

	_set_step("hub_onboarding")
	await _ensure_onboarded_in_hub(hub)
	if _failed:
		return

	_set_step("hub_movement")
	var player: Node3D = hub.call("get_player") as Node3D
	if player == null:
		_fail("Hub player missing")
		return
	var start_pos: Vector3 = player.global_position
	var move_actions: Array[String] = ["move_forward", "move_right"]
	await _hold_actions(move_actions, 0.42)
	await _wait_frames(2)
	var end_pos: Vector3 = player.global_position
	var moved_dist: float = Vector2(end_pos.x - start_pos.x, end_pos.z - start_pos.z).length()
	if moved_dist < 0.08:
		_fail("Hub player did not move (dist=%.3f start=%s end=%s)" % [moved_dist, str(start_pos), str(end_pos)])
		return
	if end_pos.y < -0.5:
		_fail("Hub player fell below floor (y=%.3f)" % end_pos.y)
		return

	_set_step("hub_capture")
	await _capture("hub_overview")
	if _failed:
		return
	await _capture_floor_closeup(
		"hub_floor_closeup",
		Vector3(end_pos.x, 0.0, end_pos.z - 2.0),
		Vector3(end_pos.x, 1.2, end_pos.z + 1.8)
	)

func _suite_ui() -> void:
	_set_step("ui_hub_ready")
	var hub: Node = get_tree().current_scene
	if hub == null or hub.scene_file_path != HUB_SCENE_PATH:
		hub = await _return_to_hub_and_verify()
		if hub == null:
			return
	await _ensure_onboarded_in_hub(hub)
	if _failed:
		return

	_set_step("ui_id_me")
	hub.call("open_id_me_dossier", "identity")
	await _wait_frames(3)
	await _capture("ui_id_me_identity")
	if _failed:
		return
	var term: Node = hub.call("get_id_me_terminal")
	if term != null:
		var tel_btn: Button = term.find_child("IdMeTab_telemetry", true, false) as Button
		if tel_btn != null:
			tel_btn.emit_signal("pressed")
		elif term.has_method("_on_dossier_tab_pressed"):
			term.call("_on_dossier_tab_pressed", "telemetry")
		await _wait_frames(3)
	await _capture("ui_id_me_telemetry")
	if _failed:
		return
	hub.call("close_id_me_terminal")
	await _wait_frames(3)

	_set_step("ui_combat_hub")
	hub.call("_open_title_overlay", "combat_hub")
	await _wait_frames(3)
	await _capture("ui_combat_hub")
	if _failed:
		return

	_set_step("ui_roster")
	var host: Node = hub.get("_overlay_host") as Node
	if host != null and host.has_method("open_character_select_overlay"):
		host.call("open_character_select_overlay")
		await _wait_frames(4)
	await _capture("ui_roster")
	if _failed:
		return

	_set_step("ui_accessories")
	if host != null and host.has_method("open_wardrobe_overlay"):
		host.call("open_wardrobe_overlay")
		await _wait_frames(3)
	elif host != null and host.has_method("open_combat_hub_overlay"):
		host.call("open_combat_hub_overlay", "wardrobe")
		await _wait_frames(3)
	await _capture("ui_accessories")
	if _failed:
		return

	_set_step("ui_tournament_setup")
	if host != null and host.has_method("open_tournament_bracket_overlay"):
		host.call("open_tournament_bracket_overlay")
		await _wait_frames(3)
	elif host != null and host.has_method("open_combat_hub_overlay"):
		host.call("open_combat_hub_overlay", "bracket")
		await _wait_frames(3)
	await _capture("ui_tournament_setup")
	if _failed:
		return

	_set_step("ui_arenas_list")
	if host != null and host.has_method("open_arena_select_overlay"):
		host.call("open_arena_select_overlay")
		await _wait_frames(3)
	elif host != null and host.has_method("open_combat_hub_overlay"):
		host.call("open_combat_hub_overlay", "arenas")
		await _wait_frames(3)
	await _capture("ui_arenas_list")
	if _failed:
		return

	_set_step("ui_settings")
	if host != null and host.has_method("open_settings_overlay"):
		host.call("open_settings_overlay", "video")
		await _wait_frames(3)
	else:
		hub.call("_open_title_overlay", "settings")
		await _wait_frames(3)
	await _capture("ui_settings")
	if _failed:
		return

	hub.call("_close_title_overlay")
	await _wait_frames(3)

func _suite_versus() -> void:
	_set_step("versus_load")
	GameState.pending_match = {
		"player_id": "nastysean",
		"form_id": "",
		"opponent_id": "sonny_sawjer",
		"arena_id": "owl_cave_arena",
		"mode": "match",
		"best_of": 3,
		"dummy_mode": "stand",
		"cage_enabled": false,
		"p2_control_mode": "cpu",
		"ai_difficulty": "normal",
	}
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)
	var match_scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if match_scene == null:
		return

	_set_step("versus_combat")
	await _wait_seconds(0.8)
	var p1: Node3D = match_scene.get_node_or_null("PlayerFighter") as Node3D
	var p2: Node3D = match_scene.get_node_or_null("EnemyFighter") as Node3D
	if p1 == null or p2 == null:
		_fail("Missing PlayerFighter or EnemyFighter in versus match")
		return
	_assert_valid_node3d_pos(p1, "PlayerFighter")
	_assert_valid_node3d_pos(p2, "EnemyFighter")
	if _failed:
		return

	var combat_move: Array[String] = ["move_right"]
	await _hold_actions(combat_move, 0.35)
	_send_action_tap("attack_light")
	await _wait_seconds(0.25)
	var block_acts: Array[String] = ["block"]
	await _hold_actions(block_acts, 0.25)
	await _capture("versus_match")
	if _failed:
		return

	_set_step("versus_pause")
	_send_action_tap("movelist")
	await _wait_frames(3)
	await _capture("versus_pause")
	if _failed:
		return
	_send_action_tap("movelist")
	await _wait_frames(2)

	_set_step("versus_return_hub")
	await _return_to_hub_and_verify()

func _suite_tournament() -> void:
	_set_step("tournament_load")
	var bracket: Dictionary = TournamentBracket.create_bracket(4, "nastysean", "", "normal")
	GameState.active_tournament = bracket
	var nxt: Dictionary = TournamentBracket.get_next_player_match(bracket)
	if nxt.is_empty():
		_fail("Tournament bracket returned empty next player match")
		return
	GameState.pending_match = {
		"player_id": str(nxt.get("player_id", "nastysean")),
		"form_id": "",
		"opponent_id": str(nxt.get("opponent_id", "sonny_sawjer")),
		"arena_id": str(nxt.get("arena_id", "owl_cave_arena")),
		"mode": "tournament_bracket",
		"best_of": 3,
		"dummy_mode": "stand",
		"cage_enabled": false,
		"p2_control_mode": "cpu",
		"ai_difficulty": "normal",
	}
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)
	var match_scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if match_scene == null:
		return
	await _wait_seconds(0.6)
	await _capture("tournament_match")
	if _failed:
		return

	_set_step("tournament_return_hub")
	await _return_to_hub_and_verify()

func _suite_training() -> void:
	_set_step("training_load")
	GameState.pending_match = {
		"player_id": "nastysean",
		"form_id": "",
		"opponent_id": "sonny_sawjer",
		"arena_id": "monastero_shadowslug",
		"mode": "training",
		"best_of": 3,
		"dummy_mode": "stand",
		"cage_enabled": false,
		"p2_control_mode": "cpu",
		"ai_difficulty": "normal",
	}
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)
	var match_scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if match_scene == null:
		return
	await _wait_seconds(0.4)
	var enemy_fighter: Node = match_scene.get_node_or_null("EnemyFighter")
	if enemy_fighter == null or str(enemy_fighter.get("fighter_id")) != "mokujin":
		_fail("Training room EnemyFighter must be mokujin (got %s)" % (str(enemy_fighter.get("fighter_id")) if enemy_fighter != null else "null"))
		return
	if match_scene.find_child("PedanaAllenamento", true, false) == null:
		_fail("Missing PedanaAllenamento node in training_room")
		return
	await _capture("training_room")
	if _failed:
		return

	_set_step("training_return_hub")
	await _return_to_hub_and_verify()

func _suite_arenas() -> void:
	var arenas: Array = GameDatabase.ARENAS
	for i: int in range(arenas.size()):
		var ar: Dictionary = arenas[i]
		var aid: String = str(ar.get("id", "owl_cave_arena"))
		var tag: String = "arena_%02d_%s" % [i + 1, aid]
		_set_step(tag)
		GameState.pending_match = {
			"player_id": "nastysean",
			"form_id": "",
			"opponent_id": "sonny_sawjer",
			"arena_id": aid,
			"mode": "training",
			"best_of": 3,
			"dummy_mode": "stand",
			"cage_enabled": false,
			"p2_control_mode": "cpu",
			"ai_difficulty": "normal",
		}
		get_tree().change_scene_to_file(ARENA_SCENE_PATH)
		var scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
		if scene == null:
			return
		await _wait_seconds(0.25)
		if tag == "arena_01_parcheggio_slug":
			for f_name: String in ["PlayerFighter", "EnemyFighter"]:
				var f_node: Node = scene.get_node_or_null(f_name)
				if f_node == null:
					_fail("Missing %s in %s" % [f_name, tag])
					return
				var b_rect_var: Variant = f_node.get("bounds_rect")
				var canopy_var: Variant = f_node.get("canopy_ceiling_zone")
				if not (b_rect_var is Vector2) or (b_rect_var as Vector2) == Vector2.ZERO:
					_fail("%s bounds_rect is ZERO or missing in %s" % [f_name, tag])
					return
				var canopy_empty: bool = true
				if canopy_var is Dictionary:
					canopy_empty = (canopy_var as Dictionary).is_empty()
				elif canopy_var is Array:
					canopy_empty = (canopy_var as Array).is_empty()
				if canopy_empty:
					_fail("%s canopy_ceiling_zone is empty or missing in %s" % [f_name, tag])
					return
		await _capture(tag)
		if _failed:
			return
		await _capture_floor_closeup(
			tag + "_floor",
			Vector3(0.0, 0.0, -1.5),
			Vector3(0.0, 1.25, 4.2)
		)
		if _failed:
			return

	_set_step("arenas_return_hub")
	await _return_to_hub_and_verify()
