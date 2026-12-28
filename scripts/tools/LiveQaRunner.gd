extends Node

## Live Playtest Runner per test E2E su Godot 4.8 Forward+ (`-- --live-qa=<suite>`).
## Inerte (zero allocazioni, _process/_physics_process spenti) durante il gioco normale.

const SANDBOX_DIR: String = "user://live_qa_sandbox"
const HUB_SCENE_PATH: String = "res://scenes/hub/SlugBunkerHub.tscn"
const ARENA_SCENE_PATH: String = "res://scenes/tournament/tournament_arena.tscn"
const DOSSIER_SCENE_PATH: String = "res://scenes/dossier/TopSecretBunkerFile.tscn"
const BUILD_VERSION: String = "Alpha 0.6.2"
const STEP_TIMEOUT_SEC: float = 20.0

var _active: bool = false
var _suite: String = "full"
var _qa_out: String = ""
var _qa_res: String = "1280x720"
var _qa_debug_hud: bool = false
var _qa_debug_gizmos: bool = false
var _out_dir_abs: String = ""

var _current_step: String = "boot"
var _step_elapsed: float = 0.0
var _failed: bool = false
var _ui_issues_count: int = 0
var _camera_issues_count: int = 0
var _camera_issues: Array[String] = []
var _capture_manifest: Array[Dictionary] = []


func _ready() -> void:
	set_physics_process(false)
	if not BuildCapabilities.are_dev_tools_enabled():
		_active = false
		set_process(false)
		return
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
		elif raw_arg == "--qa-debug-hud":
			_qa_debug_hud = true
		elif raw_arg == "--qa-debug-gizmos":
			_qa_debug_gizmos = true

	if not found:
		set_process(false)
		set_physics_process(false)
		return

	_out_dir_abs = _resolve_out_dir(_qa_out, _qa_res)
	if _out_dir_abs.is_empty():
		printerr("[LIVE_QA_FAIL] Rejected unsafe QA output path (out=%s res=%s)" % [_qa_out, _qa_res])
		_active = false
		set_process(false)
		set_physics_process(false)
		return

	_active = true
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	return resolve_safe_out_dir(base_out, res_tag, OS.has_feature("editor"))


static func _is_safe_path_segment(segment: String) -> bool:
	if segment.is_empty() or segment == "." or segment == "..":
		return false
	if segment.contains("..") or segment.contains("/") or segment.contains("\\") or segment.contains(":"):
		return false
	return true


static func _validate_relative_subpath(rel_path: String, allow_empty: bool = false) -> bool:
	if rel_path.is_empty():
		return allow_empty
	if rel_path.begins_with("/") or rel_path.ends_with("/"):
		return false
	var parts: PackedStringArray = rel_path.split("/", true)
	for part: String in parts:
		if not _is_safe_path_segment(part):
			return false
	return true


static func resolve_safe_out_dir(base_out: String, res_tag: String, is_editor: bool) -> String:
	var clean_res: String = res_tag.strip_edges()
	if not _is_safe_path_segment(clean_res):
		return ""

	var raw_base: String = base_out.strip_edges()
	if raw_base.is_empty():
		raw_base = "res://tmp/live_qa" if is_editor else "user://live_qa"

	var normalized: String = raw_base.replace("\\", "/")
	while normalized.ends_with("/") and normalized != "user://" and normalized != "res://":
		normalized = normalized.left(normalized.length() - 1)

	var target_virtual: String = ""
	var allowed_root_virtual: String = ""

	if normalized.begins_with("user://"):
		var rel_user: String = normalized.substr("user://".length())
		if not _validate_relative_subpath(rel_user, true):
			return ""
		target_virtual = "user://" + (rel_user if not rel_user.is_empty() else "live_qa")
		allowed_root_virtual = "user://"
	elif normalized.begins_with("res://"):
		if not is_editor:
			return ""
		var rel_res: String = normalized.substr("res://".length())
		if not _validate_relative_subpath(rel_res, false):
			return ""
		if rel_res != "tmp" and not rel_res.begins_with("tmp/"):
			return ""
		target_virtual = "res://" + rel_res
		allowed_root_virtual = "res://tmp"
	else:
		if normalized.begins_with("/") or normalized.is_absolute_path() or normalized.contains(":"):
			return ""
		if not _validate_relative_subpath(normalized, false):
			return ""
		if is_editor and (normalized == "tmp" or normalized.begins_with("tmp/")):
			target_virtual = "res://" + normalized
			allowed_root_virtual = "res://tmp"
		else:
			target_virtual = "user://" + normalized
			allowed_root_virtual = "user://"

	var abs_root: String = ProjectSettings.globalize_path(allowed_root_virtual).replace("\\", "/").rstrip("/")
	var abs_base: String = ProjectSettings.globalize_path(target_virtual)
	var final_abs: String = abs_base.path_join(clean_res)
	var norm_final: String = final_abs.replace("\\", "/")
	if abs_root.is_empty() or not norm_final.begins_with(abs_root + "/"):
		return ""
	if norm_final.contains("/../") or norm_final.ends_with("/.."):
		return ""
	return final_abs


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
	print(
		(
			"[LIVE_QA_FAIL] %s step=%s scene=%s focus=%s time_scale=%s paused=%s"
			% [reason, _current_step, scene_file, focus_str, str(Engine.time_scale), str(paused_val)]
		)
	)
	_save_viewport_png("fail_" + _current_step)
	if has_node("/root/DebugSuite"):
		var dbg: Node = get_node("/root/DebugSuite")
		if dbg != null and dbg.has_method("trigger_repro_snapshot"):
			(
				dbg
				. call(
					"trigger_repro_snapshot",
					{
						"fail_reason": reason,
						"step": _current_step,
						"suite": _suite,
					}
				)
			)
	if tree != null:
		tree.quit(2)


func _emit_camera_issue(context: String, detail: String) -> void:
	var msg: String = "%s: %s" % [context, detail]
	_camera_issues.append(msg)
	_camera_issues_count += 1
	print("[LIVE_QA_CAMERA_ISSUE] %s" % msg)


func _is_finite_vec3(v: Vector3) -> bool:
	return not (is_nan(v.x) or is_inf(v.x) or is_nan(v.y) or is_inf(v.y) or is_nan(v.z) or is_inf(v.z))


func _verify_arena_camera_frame(match_node: Node, tag: String) -> void:
	if match_node == null or not is_instance_valid(match_node):
		_emit_camera_issue(tag, "match_node null or invalid")
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		_emit_camera_issue(tag, "viewport is null")
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null or not is_instance_valid(cam):
		_emit_camera_issue(tag, "active Camera3D is null")
		return
	if not cam.current:
		_emit_camera_issue(tag, "Camera3D.current is false")
	var cam_pos: Vector3 = cam.global_position
	var cam_rot: Vector3 = cam.global_rotation
	if not _is_finite_vec3(cam_pos) or not _is_finite_vec3(cam_rot):
		_emit_camera_issue(tag, "NaN/INF on camera transform pos=%s rot=%s" % [str(cam_pos), str(cam_rot)])
		return
	if cam_pos.y < 0.55:
		_emit_camera_issue(tag, "Camera below floor safety height (y=%.3f < 0.55)" % cam_pos.y)

	var p1: Node3D = match_node.get_node_or_null("PlayerFighter") as Node3D
	var p2: Node3D = match_node.get_node_or_null("EnemyFighter") as Node3D

	var bounds_tol: float = 0.6
	var bounds_rect_var: Variant = p1.get("bounds_rect") if p1 != null else null
	var bounds_rect: Vector2 = bounds_rect_var as Vector2 if bounds_rect_var is Vector2 else Vector2.ZERO
	if bounds_rect.x > 0.5 and bounds_rect.y > 0.5:
		if absf(cam_pos.x) > bounds_rect.x + bounds_tol or absf(cam_pos.z) > bounds_rect.y + bounds_tol:
			_emit_camera_issue(
				tag,
				"Camera clipped outside bounds_rect=%s pos=%s (tol=%.2f)" % [str(bounds_rect), str(cam_pos), bounds_tol]
			)
	else:
		var bounds_rad_var: Variant = match_node.get("_bounds_radius")
		var bounds_rad: float = float(bounds_rad_var) if bounds_rad_var != null else 8.8
		var r_xz: float = Vector2(cam_pos.x, cam_pos.z).length()
		if r_xz > bounds_rad + bounds_tol:
			_emit_camera_issue(
				tag,
				(
					"Camera clipped outside bounds_radius=%.2f r=%.3f pos=%s (tol=%.2f)"
					% [bounds_rad, r_xz, str(cam_pos), bounds_tol]
				)
			)

	var vp_rect: Rect2 = vp.get_visible_rect()
	if vp_rect.size.x <= 1.0 or vp_rect.size.y <= 1.0:
		_emit_camera_issue(tag, "Invalid viewport size=%s" % str(vp_rect.size))
		return
	var targets: Array[Array] = [["PlayerFighter", p1], ["EnemyFighter", p2]]
	for entry: Array in targets:
		var label: String = str(entry[0])
		var fighter: Node3D = entry[1] as Node3D
		if fighter == null or not is_instance_valid(fighter):
			continue
		var chest: Vector3 = fighter.global_position + Vector3(0.0, 1.1, 0.0)
		if cam.is_position_behind(chest):
			_emit_camera_issue(tag, "%s chest behind camera pos=%s cam=%s" % [label, str(chest), str(cam_pos)])
			continue
		var scr: Vector2 = cam.unproject_position(chest)
		var nx: float = scr.x / vp_rect.size.x
		var ny: float = scr.y / vp_rect.size.y
		if nx < 0.02 or nx > 0.98 or ny < 0.02 or ny > 0.98:
			_emit_camera_issue(
				tag,
				(
					"%s chest clipped outside viewport safe zone norm=(%.3f, %.3f) scr=%s vp=%s"
					% [label, nx, ny, str(scr), str(vp_rect.size)]
				)
			)


func _on_watchdog_timeout() -> void:
	_fail("Timeout")


func _save_viewport_png(shot_name: String) -> void:
	if _out_dir_abs.is_empty():
		return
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
						print(
							(
								"[LIVE_QA_UI_ISSUE] %s rect=%s viewport=%s (collapsed label)"
								% [str(ctrl.get_path()), str(r), str(vp_rect)]
							)
						)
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
		"gameplay":
			await _suite_gameplay()
		"scene-capture":
			await _suite_scene_capture()
		"full":
			await _suite_hub()
			if _failed:
				return
			await _suite_ui()
			if _failed:
				return
			await _suite_versus()
			if _failed:
				return
			await _suite_tournament()
			if _failed:
				return
			await _suite_training()
			if _failed:
				return
			await _suite_arenas()
			if _failed:
				return
			await _suite_gameplay()
		_:
			_fail("Unknown suite: %s" % _suite)
			return

	if _failed:
		return
	if _ui_issues_count > 0:
		_fail("UI overflow/clipping issues detected: %d" % _ui_issues_count)
		return
	if _camera_issues_count > 0:
		_fail("Camera regression issues detected: %d (first=%s)" % [_camera_issues_count, _camera_issues[0]])
		return
	print(
		(
			"[LIVE_QA_PASS] suite=%s res=%s ui_issues=%d camera_issues=%d"
			% [_suite, _qa_res, _ui_issues_count, _camera_issues_count]
		)
	)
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
				confirm_btn.pressed.emit()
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
	var hub_cam: Camera3D = (
		player.call("get_camera") as Camera3D if player.has_method("get_camera") else get_viewport().get_camera_3d()
	)
	if hub_cam == null or not is_instance_valid(hub_cam):
		_emit_camera_issue("hub_initial", "Hub camera missing")
		return
	if not hub_cam.current:
		_emit_camera_issue("hub_initial", "Hub camera is not current")
	var cam_pos_0: Vector3 = hub_cam.global_position
	var cam_rot_0: Vector3 = hub_cam.global_rotation
	if not _is_finite_vec3(cam_pos_0) or not _is_finite_vec3(cam_rot_0):
		_emit_camera_issue("hub_initial", "NaN/INF on hub camera pos=%s rot=%s" % [str(cam_pos_0), str(cam_rot_0)])
		return
	var player_pos_0: Vector3 = player.global_position
	await _capture("hub_camera_before")
	if _failed:
		return

	var move_actions: Array[String] = ["move_forward", "move_right"]
	await _hold_actions(move_actions, 0.70)
	await _wait_frames(3)
	var player_pos_1: Vector3 = player.global_position
	var cam_pos_1: Vector3 = hub_cam.global_position
	var cam_rot_1: Vector3 = hub_cam.global_rotation
	await _capture("hub_camera_after")
	if _failed:
		return

	if not hub_cam.current:
		_emit_camera_issue("hub_after_move", "Hub camera lost current after movement")
	if not _is_finite_vec3(cam_pos_1) or not _is_finite_vec3(cam_rot_1):
		_emit_camera_issue(
			"hub_after_move", "NaN/INF on hub camera after move pos=%s rot=%s" % [str(cam_pos_1), str(cam_rot_1)]
		)
	else:
		var player_vec := Vector3(player_pos_1.x - player_pos_0.x, 0.0, player_pos_1.z - player_pos_0.z)
		var cam_vec := Vector3(cam_pos_1.x - cam_pos_0.x, 0.0, cam_pos_1.z - cam_pos_0.z)
		var player_delta: float = player_vec.length()
		var cam_delta: float = cam_vec.length()
		if player_delta <= 0.4:
			_emit_camera_issue("hub_after_move", "Hub player moved too little (delta=%.3f <= 0.4)" % player_delta)
		if cam_delta <= 0.25:
			_emit_camera_issue(
				"hub_after_move",
				(
					"Hub camera did not follow player (cam_delta=%.3f <= 0.25 player_delta=%.3f)"
					% [cam_delta, player_delta]
				)
			)
		if cam_vec.dot(player_vec) <= 0.0:
			_emit_camera_issue(
				"hub_after_move",
				(
					"Hub camera moved opposite to player (dot=%.3f cam_vec=%s player_vec=%s)"
					% [cam_vec.dot(player_vec), str(cam_vec), str(player_vec)]
				)
			)
		var cam_dist: float = cam_pos_1.distance_to(player_pos_1)
		if cam_dist < 1.2 or cam_dist > 7.5:
			_emit_camera_issue("hub_after_move", "Hub camera distance out of [1.2, 7.5] (dist=%.3f)" % cam_dist)
		if cam_pos_1.y < 0.40:
			_emit_camera_issue("hub_after_move", "Hub camera too low (y=%.3f < 0.40)" % cam_pos_1.y)
		var torso: Vector3 = player_pos_1 + Vector3(0.0, 1.15, 0.0)
		var hub_vp: Viewport = get_viewport()
		if hub_cam.is_position_behind(torso):
			_emit_camera_issue("hub_after_move", "Hub player torso behind camera")
		elif hub_vp != null:
			var scr_torso: Vector2 = hub_cam.unproject_position(torso)
			var vp_rect_hub: Rect2 = hub_vp.get_visible_rect()
			if not vp_rect_hub.has_point(scr_torso):
				_emit_camera_issue(
					"hub_after_move",
					"Hub player torso outside viewport scr=%s vp=%s" % [str(scr_torso), str(vp_rect_hub)]
				)

	var end_pos: Vector3 = player_pos_1
	if end_pos.y < -0.5:
		_fail("Hub player fell below floor (y=%.3f)" % end_pos.y)
		return

	_set_step("hub_overlays_camera")
	hub.call("open_id_me_dossier", "identity")
	await _wait_frames(3)
	hub.call("close_id_me_terminal")
	await _wait_frames(3)
	if not is_instance_valid(hub_cam) or not hub_cam.current:
		_emit_camera_issue("hub_id_me_close", "Hub camera is not current after closing ID | ME")
	hub.call("_open_title_overlay", "bunker_files")
	await _wait_frames(4)
	hub.call("_close_title_overlay")
	await _wait_frames(3)
	if not is_instance_valid(hub_cam) or not hub_cam.current:
		_emit_camera_issue("hub_bunker_file_close", "Hub camera is not current after closing Top Secret Bunker File")

	_set_step("hub_capture")
	await _capture("hub_overview")
	if _failed:
		return
	await _capture_floor_closeup(
		"hub_floor_closeup", Vector3(end_pos.x, 0.0, end_pos.z - 2.0), Vector3(end_pos.x, 1.2, end_pos.z + 1.8)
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
			tel_btn.pressed.emit()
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

	_set_step("ui_bunker_file")
	hub.call("_open_title_overlay", "bunker_files")
	await _wait_frames(4)
	await _capture("ui_bunker_file_lore")
	if _failed:
		return
	var bunker_file: Node = hub.find_child("TopSecretBunkerFile", true, false)
	if bunker_file == null:
		_fail("TopSecretBunkerFile node not found in hub overlay")
		return
	bunker_file.call("select_tab", 2)
	await _wait_frames(3)
	await _capture("ui_bunker_file_moves")
	if _failed:
		return
	hub.call("_close_title_overlay")
	await _wait_frames(3)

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
	await _wait_frames(5)

	_set_step("versus_combat")
	await _wait_seconds(1.8)
	var p1: Node3D = match_scene.get_node_or_null("PlayerFighter") as Node3D
	var p2: Node3D = match_scene.get_node_or_null("EnemyFighter") as Node3D
	if p1 == null or p2 == null:
		_fail("Missing PlayerFighter or EnemyFighter in versus match")
		return
	_assert_valid_node3d_pos(p1, "PlayerFighter")
	_assert_valid_node3d_pos(p2, "EnemyFighter")
	if _failed:
		return
	_verify_arena_camera_frame(match_scene, "versus_start")

	var combat_move: Array[String] = ["move_right"]
	await _hold_actions(combat_move, 0.35)
	_verify_arena_camera_frame(match_scene, "versus_move")
	var jump_acts: Array[String] = ["jump"]
	await _hold_actions(jump_acts, 0.16)
	await _wait_seconds(0.14)
	_verify_arena_camera_frame(match_scene, "versus_jump")
	var crossup_acts: Array[String] = ["move_left"]
	await _hold_actions(crossup_acts, 0.25)
	_send_action_tap("attack_light")
	await _wait_seconds(0.25)
	_verify_arena_camera_frame(match_scene, "versus_crossup_attack")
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
	await _wait_frames(5)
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
	await _wait_frames(5)
	await _wait_seconds(0.4)
	var enemy_fighter: Node = match_scene.get_node_or_null("EnemyFighter")
	if enemy_fighter == null or str(enemy_fighter.get("fighter_id")) != "mokujin":
		_fail(
			(
				"Training room EnemyFighter must be mokujin (got %s)"
				% (str(enemy_fighter.get("fighter_id")) if enemy_fighter != null else "null")
			)
		)
		return
	if match_scene.find_child("PedanaAllenamento", true, false) == null:
		_fail("Missing PedanaAllenamento node in training_room")
		return
	_verify_arena_camera_frame(match_scene, "training_idle")
	var tr_move: Array[String] = ["move_right"]
	await _hold_actions(tr_move, 0.30)
	_verify_arena_camera_frame(match_scene, "training_move")
	var tr_jump: Array[String] = ["jump"]
	await _hold_actions(tr_jump, 0.16)
	await _wait_seconds(0.14)
	_verify_arena_camera_frame(match_scene, "training_jump")
	var tr_cross: Array[String] = ["move_left"]
	await _hold_actions(tr_cross, 0.20)
	_send_action_tap("attack_light")
	await _wait_seconds(0.20)
	_verify_arena_camera_frame(match_scene, "training_attack")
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
		if _qa_debug_hud or _qa_debug_gizmos:
			_apply_requested_debug_overlays()
			await _wait_frames(2)
			if i == 0:
				if _qa_debug_hud:
					await _capture("live_qa_debug_hud")
					if _failed:
						return
				if _qa_debug_gizmos:
					await _capture("live_qa_debug_gizmos")
					if _failed:
						return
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
		_verify_arena_camera_frame(scene, tag + "_idle")
		var ar_move: Array[String] = ["move_right"]
		await _hold_actions(ar_move, 0.20)
		_verify_arena_camera_frame(scene, tag + "_move")
		var ar_jump: Array[String] = ["jump"]
		await _hold_actions(ar_jump, 0.14)
		await _wait_seconds(0.10)
		_verify_arena_camera_frame(scene, tag + "_jump")
		_send_action_tap("attack_light")
		await _wait_seconds(0.12)
		_verify_arena_camera_frame(scene, tag + "_attack")
		await _capture(tag)
		if _failed:
			return
		await _capture_floor_closeup(tag + "_floor", Vector3(0.0, 0.0, -1.5), Vector3(0.0, 1.25, 4.2))
		if _failed:
			return

	_set_step("arenas_return_hub")
	var dbg_arenas: Node = get_node_or_null("/root/DebugSuite")
	if (_qa_debug_hud or _qa_debug_gizmos) and dbg_arenas != null:
		dbg_arenas.call("close_all")
	await _return_to_hub_and_verify()


func _apply_requested_debug_overlays() -> void:
	var dbg: Node = get_node_or_null("/root/DebugSuite")
	if dbg == null:
		return
	if _qa_debug_hud:
		dbg.call("set_telemetry_visible", true)
	if _qa_debug_gizmos:
		dbg.call("set_gizmos_enabled", true)


func _reset_qa_time_scale() -> void:
	if has_node("/root/TimeScaleManager"):
		TimeScaleManager.clear_all()
	Engine.time_scale = 1.0


func _is_valid_vec3(v: Vector3) -> bool:
	return not (is_nan(v.x) or is_nan(v.y) or is_nan(v.z))


func _suite_gameplay() -> void:
	var saved_accessories: Array[String] = GameState.equipped_accessories.duplicate()
	var saved_tournament: Dictionary = GameState.active_tournament.duplicate(true)
	var saved_trials: Dictionary = GameState.combo_trials_completed.duplicate(true)
	var saved_dossier_state: Dictionary = GameState.pending_dossier_state.duplicate(true)
	var saved_bunker_examined: Array[String] = GameState.bunker_files_examined.duplicate()

	_apply_requested_debug_overlays()

	await _gameplay_arena01_bounds_bounce()
	_reset_qa_time_scale()
	if _failed:
		_restore_gameplay_sandbox(
			saved_accessories, saved_tournament, saved_trials, saved_dossier_state, saved_bunker_examined
		)
		return

	await _gameplay_ai_vs_props()
	_reset_qa_time_scale()
	if _failed:
		_restore_gameplay_sandbox(
			saved_accessories, saved_tournament, saved_trials, saved_dossier_state, saved_bunker_examined
		)
		return

	await _gameplay_alpha05_data_merge()
	_reset_qa_time_scale()
	if _failed:
		_restore_gameplay_sandbox(
			saved_accessories, saved_tournament, saved_trials, saved_dossier_state, saved_bunker_examined
		)
		return

	await _gameplay_tournament_4slot_multimatch()
	_reset_qa_time_scale()
	if _failed:
		_restore_gameplay_sandbox(
			saved_accessories, saved_tournament, saved_trials, saved_dossier_state, saved_bunker_examined
		)
		return

	await _gameplay_training04_mokujin_reset()
	_reset_qa_time_scale()
	if _failed:
		_restore_gameplay_sandbox(
			saved_accessories, saved_tournament, saved_trials, saved_dossier_state, saved_bunker_examined
		)
		return

	await _gameplay_alpha06_dossier_and_drills()
	_reset_qa_time_scale()
	if _failed:
		_restore_gameplay_sandbox(
			saved_accessories, saved_tournament, saved_trials, saved_dossier_state, saved_bunker_examined
		)
		return

	await _gameplay_alpha065_weapon_and_debug_suite()
	_reset_qa_time_scale()
	_restore_gameplay_sandbox(
		saved_accessories, saved_tournament, saved_trials, saved_dossier_state, saved_bunker_examined
	)


func _restore_gameplay_sandbox(
	saved_accessories: Array[String],
	saved_tournament: Dictionary,
	saved_trials: Dictionary,
	saved_dossier_state: Dictionary,
	saved_bunker_examined: Array[String]
) -> void:
	GameState.equipped_accessories = saved_accessories
	GameState.active_tournament = saved_tournament
	GameState.combo_trials_completed = saved_trials
	GameState.pending_dossier_state = saved_dossier_state
	GameState.bunker_files_examined = saved_bunker_examined
	GameState.save_progress()


func _gameplay_arena01_bounds_bounce() -> void:
	_set_step("gameplay_arena01_bounds_bounce")
	GameState.pending_match = {
		"player_id": "nastysean",
		"form_id": "",
		"opponent_id": "sonny_sawjer",
		"arena_id": "parcheggio_slug",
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

	var p1: FighterActor = scene.get_node_or_null("PlayerFighter") as FighterActor
	var p2: FighterActor = scene.get_node_or_null("EnemyFighter") as FighterActor
	if p1 == null or p2 == null:
		_fail("Missing fighters in gameplay_arena01_bounds_bounce")
		return

	if p1.bounds_rect != Vector2(7.5, 5.0):
		_fail("Expected parcheggio_slug bounds_rect (7.5, 5.0), got %s" % str(p1.bounds_rect))
		return
	if p1.canopy_ceiling_zone.is_empty():
		_fail("Expected non-empty canopy_ceiling_zone on parcheggio_slug")
		return

	# Move opponent away to avoid fighter-fighter collision interference
	p2.global_position = Vector3(-1.5, 0.2, -3.6)
	p2.velocity = Vector3.ZERO
	p1.match_active = true
	await _wait_frames(2)

	# 1) Wall bounce (+X boundary)
	p1.global_position = Vector3(6.8, 1.2, 0.0)
	p1.velocity = Vector3(11.0, 1.8, 0.0)
	var wall_elapsed: float = 0.0
	var wall_max_x: float = -999.0
	var wall_min_y: float = 999.0
	var wall_last_pos: Vector3 = p1.global_position
	var wall_bounced: bool = false
	while wall_elapsed < 0.35 and not _failed:
		await get_tree().physics_frame
		if _failed:
			return
		var dt: float = maxf(0.001, get_physics_process_delta_time())
		wall_elapsed += dt
		var wp: Vector3 = p1.global_position
		if not _is_valid_vec3(wp) or wp.y < -2.0:
			_fail("Wall bounce invalid position: %s" % str(wp))
			return
		wall_max_x = maxf(wall_max_x, wp.x)
		wall_min_y = minf(wall_min_y, wp.y)
		if wp.x > 7.5 - 0.64:
			_fail("Wall bounce exceeded +X bound: x=%.4f (limit=%.4f)" % [wp.x, 7.5 - 0.64])
			return
		if p1.velocity.x < 0.0:
			wall_bounced = true
		wall_last_pos = wp
	if wall_last_pos.x > 7.5 - 0.64 or wall_min_y < -2.0:
		_fail("Wall bounce failed final check: pos=%s" % str(wall_last_pos))
		return
	print(
		(
			"[LIVE_QA] Arena01 wall bounce OK max_x=%.3f min_y=%.3f bounced=%s"
			% [wall_max_x, wall_min_y, str(wall_bounced)]
		)
	)

	# 2) Ceiling bounce (left canopy zone)
	var ceiling_y: float = float(p1.canopy_ceiling_zone.get("ceiling_y", 3.45))
	var head_limit: float = ceiling_y - 1.70
	p1.global_position = Vector3(-5.8, 1.1, 0.0)
	p1.velocity = Vector3(0.0, 12.5, 0.0)
	var ceil_elapsed: float = 0.0
	var ceil_peak_y: float = -999.0
	var ceil_saw_downward: bool = false
	while ceil_elapsed < 0.45 and not _failed:
		await get_tree().physics_frame
		if _failed:
			return
		var dt_c: float = maxf(0.001, get_physics_process_delta_time())
		ceil_elapsed += dt_c
		var cp: Vector3 = p1.global_position
		if not _is_valid_vec3(cp) or cp.y < -2.0:
			_fail("Ceiling bounce invalid position: %s" % str(cp))
			return
		ceil_peak_y = maxf(ceil_peak_y, cp.y)
		if cp.y > head_limit + 0.08:
			_fail("Ceiling bounce exceeded canopy limit: y=%.4f > %.4f" % [cp.y, head_limit + 0.08])
			return
		if p1.velocity.y < 0.0:
			ceil_saw_downward = true
	if not ceil_saw_downward or p1.global_position.y > head_limit + 0.08:
		_fail(
			(
				"Ceiling bounce did not rebound downward: peak_y=%.3f end_y=%.3f vel_y=%.3f"
				% [ceil_peak_y, p1.global_position.y, p1.velocity.y]
			)
		)
		return
	print(
		(
			"[LIVE_QA] Arena01 ceiling bounce OK peak_y=%.3f end_y=%.3f limit=%.3f"
			% [ceil_peak_y, p1.global_position.y, head_limit]
		)
	)

	# 3) Visual pothole decal pass-through check (no fall / no block)
	var pothole: Node3D = scene.find_child("GroundPotholeDecal", true, false) as Node3D
	if pothole == null:
		_fail("Missing GroundPotholeDecal in parcheggio_slug")
		return
	var ph_pos: Vector3 = pothole.global_position
	p1.global_position = Vector3(ph_pos.x - 2.0, 0.05, ph_pos.z)
	p1.velocity = Vector3(7.0, 0.0, 0.0)
	p2.global_position = Vector3(-5.8, 0.2, -3.5)
	var ph_elapsed: float = 0.0
	var ph_min_y: float = 999.0
	var ph_max_x: float = -999.0
	while ph_elapsed < 0.70 and not _failed:
		p1.velocity.x = 7.0
		p1.velocity.z = 0.0
		await get_tree().physics_frame
		if _failed:
			return
		var dt_p: float = maxf(0.001, get_physics_process_delta_time())
		ph_elapsed += dt_p
		var pp: Vector3 = p1.global_position
		if not _is_valid_vec3(pp):
			_fail("Pothole pass NaN position: %s" % str(pp))
			return
		ph_min_y = minf(ph_min_y, pp.y)
		ph_max_x = maxf(ph_max_x, pp.x)
		if pp.y < -0.25:
			_fail("Player fell into visual GroundPotholeDecal: y=%.3f" % pp.y)
			return
	if ph_max_x < ph_pos.x + 0.55:
		_fail("Player blocked by GroundPotholeDecal: max_x=%.3f target>=%.3f" % [ph_max_x, ph_pos.x + 0.55])
		return
	print("[LIVE_QA] Arena01 pothole pass-through OK max_x=%.3f ph_x=%.3f min_y=%.3f" % [ph_max_x, ph_pos.x, ph_min_y])

	await _capture("gameplay_arena01_stress")


func _gameplay_ai_vs_props() -> void:
	var main_arenas: Array[String] = [
		"parcheggio_slug",
		"sala_attesa",
		"owl_cave_arena",
		"ny_piazza_centrale",
		"ny_madonnina",
	]
	var quick_arenas: Array[String] = [
		"silence_forest",
		"ny_cimitero",
	]
	var all_arenas: Array[String] = []
	for a: String in main_arenas:
		all_arenas.append(a)
	for q: String in quick_arenas:
		all_arenas.append(q)

	for aid: String in all_arenas:
		var is_quick: bool = quick_arenas.has(aid)
		var sim_target_sec: float = 3.5 if is_quick else 5.5
		_set_step("gameplay_ai_vs_props_%s" % aid)
		GameState.pending_match = {
			"player_id": "nastysean",
			"form_id": "",
			"opponent_id": "sonny_sawjer",
			"arena_id": aid,
			"mode": "match",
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

		var p1: FighterActor = scene.get_node_or_null("PlayerFighter") as FighterActor
		var p2: FighterActor = scene.get_node_or_null("EnemyFighter") as FighterActor
		if p1 == null or p2 == null:
			_fail("Missing fighters in gameplay_ai_vs_props_%s" % aid)
			return

		p1.configure_control(1, "cpu")
		p1.set_ai_difficulty("normal")
		p2.configure_control(2, "cpu")
		p2.set_ai_difficulty("normal")
		scene.set("_phase", "fight")
		scene.set("_phase_timer", 0.0)
		var banner: Label = scene.get("_banner_lbl") as Label
		if banner != null:
			banner.visible = false
		p1.match_active = true
		p2.match_active = true

		_reset_qa_time_scale()
		Engine.time_scale = 2.5
		var sim_elapsed: float = 0.0
		var real_elapsed: float = 0.0
		var sample_accum: float = 0.0
		var p1_prev: Vector3 = p1.global_position
		var p2_prev: Vector3 = p2.global_position
		var p1_stall: float = 0.0
		var p2_stall: float = 0.0
		var max_p1_stall: float = 0.0
		var max_p2_stall: float = 0.0

		while sim_elapsed < sim_target_sec and real_elapsed < 4.5 and not _failed:
			var real_dt: float = maxf(0.001, get_process_delta_time())
			await get_tree().process_frame
			if _failed:
				_reset_qa_time_scale()
				return
			# Keep simulation brisk even if a quick KO triggered ko_slowmo
			if str(scene.get("_phase")) == "ko_slowmo":
				Engine.time_scale = 2.5
			var sim_dt: float = real_dt * maxf(0.1, Engine.time_scale)
			real_elapsed += real_dt
			sim_elapsed += sim_dt
			sample_accum += sim_dt

			if sample_accum >= 0.2:
				var dt_s: float = sample_accum
				sample_accum = 0.0
				var cam: Camera3D = get_viewport().get_camera_3d()
				if cam != null:
					_assert_valid_node3d_pos(cam, "MatchCamera@" + aid)
					if _failed:
						_reset_qa_time_scale()
						return
				_assert_valid_node3d_pos(p1, "PlayerFighter@" + aid)
				if _failed:
					_reset_qa_time_scale()
					return
				_assert_valid_node3d_pos(p2, "EnemyFighter@" + aid)
				if _failed:
					_reset_qa_time_scale()
					return

				var p1_pos: Vector3 = p1.global_position
				var p2_pos: Vector3 = p2.global_position
				var opp_dist: float = Vector2(p1_pos.x - p2_pos.x, p1_pos.z - p2_pos.z).length()
				var p1_moved: float = Vector2(p1_pos.x - p1_prev.x, p1_pos.z - p1_prev.z).length()
				var p2_moved: float = Vector2(p2_pos.x - p2_prev.x, p2_pos.z - p2_prev.z).length()

				if p1.sim.state == FighterSimulation.State.IDLE_MOVE and opp_dist > 2.2 and p1_moved < 0.06:
					p1_stall += dt_s
				else:
					p1_stall = 0.0
				if p2.sim.state == FighterSimulation.State.IDLE_MOVE and opp_dist > 2.2 and p2_moved < 0.06:
					p2_stall += dt_s
				else:
					p2_stall = 0.0

				max_p1_stall = maxf(max_p1_stall, p1_stall)
				max_p2_stall = maxf(max_p2_stall, p2_stall)
				if p1_stall > 2.2:
					print(
						(
							"[LIVE_QA_WARN] AI stall P1 arena=%s stall=%.2fs dist=%.2f pos=%s"
							% [aid, p1_stall, opp_dist, str(p1_pos)]
						)
					)
				if p2_stall > 2.2:
					print(
						(
							"[LIVE_QA_WARN] AI stall P2 arena=%s stall=%.2fs dist=%.2f pos=%s"
							% [aid, p2_stall, opp_dist, str(p2_pos)]
						)
					)
				if p1_stall > 3.8 or p2_stall > 3.8:
					_reset_qa_time_scale()
					_fail("AI permanently stalled against prop in %s (p1=%.2fs p2=%.2fs)" % [aid, p1_stall, p2_stall])
					return

				p1_prev = p1_pos
				p2_prev = p2_pos

		_reset_qa_time_scale()
		print(
			(
				"[LIVE_QA] AI vs props OK arena=%s sim=%.2fs max_stall=(%.2f, %.2f)"
				% [aid, sim_elapsed, max_p1_stall, max_p2_stall]
			)
		)
		if aid == "parcheggio_slug":
			await _capture("gameplay_ai_arena_01")
		elif aid == "ny_madonnina":
			await _capture("gameplay_ai_arena_10")
		if _failed:
			return


func _gameplay_alpha05_data_merge() -> void:
	_set_step("gameplay_alpha05_data_merge")

	# 1) DazZ move 11 ("Mossa firma")
	var dazz_ms: Dictionary = CombatDatabase.get_moveset("dazz", "")
	var dazz_mbid: Dictionary = dazz_ms.get("move_by_id", {})
	if not dazz_mbid.has("m11_special_neutral"):
		_fail("DazZ moveset missing m11_special_neutral")
		return
	var dazz_m11: MoveData = dazz_mbid["m11_special_neutral"] as MoveData
	if dazz_m11 == null or dazz_m11.move_name != "Mossa firma":
		_fail("DazZ move 11 expected 'Mossa firma', got '%s'" % (dazz_m11.move_name if dazz_m11 != null else "null"))
		return
	var dazz_fd: FighterData = CombatDatabase.get_fighter_data("dazz")
	if (
		dazz_fd == null
		or dazz_fd.get_move_by_id("m11_special_neutral") == null
		or dazz_fd.get_move_by_id("m11_special_neutral").move_name != "Mossa firma"
	):
		_fail("DazZ FighterData move 11 verification failed")
		return

	GameState.equipped_accessories = []
	GameState.pending_match = {
		"player_id": "dazz",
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
	var dazz_scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if dazz_scene == null:
		return
	var dazz_p1: FighterActor = dazz_scene.get_node_or_null("PlayerFighter") as FighterActor
	if dazz_p1 == null:
		_fail("Missing PlayerFighter for DazZ test")
		return
	dazz_p1.sim.jp = 0.0
	dazz_p1.jp = 0.0
	dazz_p1.sim.sp = 100.0
	dazz_p1.sp = 100.0
	var exec_mv: MoveData = dazz_p1.perform_special("neutral")
	if exec_mv == null or exec_mv.move_id != "m11_special_neutral" or exec_mv.move_name != "Mossa firma":
		_fail("DazZ perform_special('neutral') did not execute m11_special_neutral 'Mossa firma'")
		return
	await _wait_frames(3)
	if _failed:
		return

	# 2) Jeff (-15% transform drain) on SansQlv (Risvegliato)
	GameState.equipped_accessories = []
	GameState.pending_match = {
		"player_id": "sansqlv",
		"form_id": "sansqlv_awakened",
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
	var sans_scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if sans_scene == null:
		return
	var sans_p1: FighterActor = sans_scene.get_node_or_null("PlayerFighter") as FighterActor
	if sans_p1 == null:
		_fail("Missing PlayerFighter for SansQlv Jeff test")
		return
	var base_drain_mult: float = sans_p1.get_effective_stat_modifier().transform_drain_mult
	if not is_equal_approx(base_drain_mult, 1.0):
		_fail("Expected SansQlv base transform_drain_mult == 1.0, got %.4f" % base_drain_mult)
		return
	var direct_jeff: StatModifier = StatModifier.make_wardrobe_accessory("jeff")
	if absf(direct_jeff.transform_drain_mult - 0.85) > 0.001:
		_fail("Expected Jeff StatModifier transform_drain_mult == 0.85, got %.4f" % direct_jeff.transform_drain_mult)
		return
	GameState.equipped_accessories = ["jeff"]
	sans_p1.clear_extra_modifiers()
	for mod: StatModifier in GameState.get_active_wardrobe_modifiers():
		sans_p1.apply_stat_modifier(mod)
	var jeff_drain_mult: float = sans_p1.get_effective_stat_modifier().transform_drain_mult
	if absf(jeff_drain_mult - 0.85) > 0.001 or not is_equal_approx(jeff_drain_mult / base_drain_mult, 0.85):
		_fail("Jeff drain mult mismatch on SansQlv: base=%.4f jeff=%.4f" % [base_drain_mult, jeff_drain_mult])
		return
	print("[LIVE_QA] Jeff transform_drain_mult OK base=%.2f jeff=%.2f" % [base_drain_mult, jeff_drain_mult])

	# 3) Canonical accessories check
	var canonical_ids: Array[String] = ["trilly", "goccia_di_mare", "orologio_fermo", "jeff"]
	for acc_id: String in canonical_ids:
		var acc_dict: Dictionary = GameDatabase.get_wardrobe_accessory(acc_id)
		if acc_dict.is_empty():
			_fail("Missing canonical accessory in GameDatabase: %s" % acc_id)
			return
		var acc_node: Node3D = CharacterModelBuilder.instantiate_accessory(acc_id)
		if acc_node == null or acc_node.name.begins_with("MissingAccessory_"):
			if acc_node != null:
				acc_node.queue_free()
			_fail("Failed to instantiate canonical accessory GLB: %s" % acc_id)
			return
		acc_node.queue_free()
		var acc_mod: StatModifier = StatModifier.make_wardrobe_accessory(acc_id)
		if acc_mod == null or acc_mod.modifier_id != acc_id:
			_fail("Invalid StatModifier for canonical accessory: %s" % acc_id)
			return
		if acc_id == "orologio_fermo":
			if acc_mod.jp_gain_mult < 1.10:
				_fail("orologio_fermo jp_gain_mult expected >= 1.10, got %.3f" % acc_mod.jp_gain_mult)
				return
			if str(acc_dict.get("name", "")) != "Silvio come il gatto (Orologio)":
				_fail("orologio_fermo unexpected name: %s" % str(acc_dict.get("name", "")))
				return

	# 4) Always-active anti-stack cap check (Alpha 0.7 Step 7A.4)
	GameState.equipped_accessories = ["trilly", "maschera_neon", "mantello_nebbia"]
	var speed_stack_mod: StatModifier = StatModifier.compose(GameState.get_active_wardrobe_modifiers())
	if speed_stack_mod.move_speed_mult > StatModifier.MAX_MOVE_SPEED_MULT + 0.001:
		_fail(
			(
				"Anti-stack cap violated on move_speed_mult: %.4f > %.4f"
				% [speed_stack_mod.move_speed_mult, StatModifier.MAX_MOVE_SPEED_MULT]
			)
		)
		return
	var arena_shadows: int = RenderPipeline2026.count_active_shadow_lights(sans_scene)
	if arena_shadows > RenderPipeline2026.MAX_SHADOW_LIGHTS_ARENA:
		_fail(
			"Arena shadow lights exceed budget: %d > %d" % [arena_shadows, RenderPipeline2026.MAX_SHADOW_LIGHTS_ARENA]
		)
		return
	await _wait_frames(5)
	var live_dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if live_dc > 250:
		_fail("Draw call budget exceeded: %d > 250" % live_dc)
		return
	var qa_svp_stack: Array[Node] = [sans_scene]
	while not qa_svp_stack.is_empty():
		var qa_n: Node = qa_svp_stack.pop_back()
		if qa_n is SubViewport:
			var qa_svp: SubViewport = qa_n as SubViewport
			if qa_svp.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
				_fail("SubViewport '%s' must not use UPDATE_ALWAYS" % str(qa_svp.name))
				return
		for qa_ch: Node in qa_n.get_children():
			qa_svp_stack.append(qa_ch)
	await _wait_frames(2)
	print(
		(
			"[LIVE_QA] Alpha 0.5 + 0.7 Step 7A.4 checks OK (DazZ m11, Jeff -15%%, caps OK, shadows=%d dc=%d)"
			% [arena_shadows, live_dc]
		)
	)


func _gameplay_tournament_4slot_multimatch() -> void:
	_set_step("gameplay_tournament_4slot_multimatch")
	await _return_to_hub_and_verify()
	if _failed:
		return
	await _wait_frames(3)
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var objects_before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))

	var bracket: Dictionary = TournamentBracket.create_bracket(4, "nastysean", "", "normal")
	GameState.active_tournament = bracket
	GameState.equipped_accessories = ["jeff", "orologio_fermo"]
	for match_idx: int in range(2):
		var nxt: Dictionary = TournamentBracket.get_next_player_match(GameState.active_tournament)
		if nxt.is_empty():
			_fail("Tournament bracket empty before match %d" % (match_idx + 1))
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
		var scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
		if scene == null:
			return
		var p1: FighterActor = scene.get_node_or_null("PlayerFighter") as FighterActor
		var p2: FighterActor = scene.get_node_or_null("EnemyFighter") as FighterActor
		if p1 == null or p2 == null:
			_fail("Missing fighters in tournament match %d" % (match_idx + 1))
			return

		if not is_equal_approx(p1.hp, 1000.0) or not is_equal_approx(p2.hp, 1000.0):
			_fail("Tournament match %d HP not reset to 1000 (p1=%.1f p2=%.1f)" % [match_idx + 1, p1.hp, p2.hp])
			return
		if not is_equal_approx(p1.sp, 0.0) or not is_equal_approx(p1.jp, 0.0):
			_fail("Tournament match %d SP/JP not reset to 0 (sp=%.1f jp=%.1f)" % [match_idx + 1, p1.sp, p1.jp])
			return
		var round_timer: float = float(scene.get("_round_timer"))
		if round_timer < 98.5:
			_fail("Tournament match %d _round_timer not reset (%.2f)" % [match_idx + 1, round_timer])
			return
		var eff_mod: StatModifier = p1.get_effective_stat_modifier()
		if absf(eff_mod.transform_drain_mult - 0.85) > 0.001:
			_fail(
				(
					"Tournament match %d Jeff transform_drain_mult lost (%.4f)"
					% [match_idx + 1, eff_mod.transform_drain_mult]
				)
			)
			return
		if eff_mod.jp_gain_mult < 1.10:
			_fail("Tournament match %d Orologio jp_gain_mult lost (%.4f)" % [match_idx + 1, eff_mod.jp_gain_mult])
			return

		# Simulate quick exchange
		scene.set("_phase", "fight")
		p1.match_active = true
		p2.match_active = true
		p2.receive_damage(250.0, p1.global_position, 4.0, 0.0, false, false, 0.25, 0.12, false)
		await _wait_seconds(0.25)
		if _failed:
			return

		GameState.active_tournament = TournamentBracket.report_player_result(GameState.active_tournament, true)
		if match_idx == 0 and bool(GameState.active_tournament.get("completed", false)):
			_fail("4-slot tournament completed prematurely after semifinal")
			return
		if match_idx == 1 and not bool(GameState.active_tournament.get("completed", false)):
			_fail("4-slot tournament did not complete after final")
			return

	if str(GameState.active_tournament.get("champion", "")) != "nastysean":
		_fail(
			(
				"Expected nastysean as 4-slot tournament champion, got '%s'"
				% str(GameState.active_tournament.get("champion", ""))
			)
		)
		return

	await _return_to_hub_and_verify()
	if _failed:
		return
	await _wait_frames(4)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var objects_after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	print(
		(
			"[LIVE_QA] Tournament 4-slot OK orphans %d->%d objects %d->%d"
			% [orphans_before, orphans_after, objects_before, objects_after]
		)
	)
	if orphans_after != 0:
		_fail("Orphan nodes detected after 4-slot tournament: %d" % orphans_after)


func _gameplay_training04_mokujin_reset() -> void:
	_set_step("gameplay_training04_mokujin_reset")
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
	var scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if scene == null:
		return
	var p1: FighterActor = scene.get_node_or_null("PlayerFighter") as FighterActor
	var p2: FighterActor = scene.get_node_or_null("EnemyFighter") as FighterActor
	if p1 == null or p2 == null:
		_fail("Missing fighters in gameplay_training04_mokujin_reset")
		return
	if p2.fighter_id != "mokujin":
		_fail("Expected mokujin in training04, got %s" % p2.fighter_id)
		return
	if scene.find_child("PedanaAllenamento", true, false) == null:
		_fail("Missing PedanaAllenamento in training04")
		return

	await _wait_frames(4)
	var init_pos: Vector3 = p2.global_position

	for cycle: int in range(2):
		p1.global_position = Vector3(p2.global_position.x - 1.35, p2.global_position.y, p2.global_position.z)
		p1.velocity = Vector3.ZERO
		var hit_observed: bool = false
		var cycle_hits: int = 5 if cycle == 0 else 4
		for h: int in range(cycle_hits):
			if h % 2 == 0:
				p1.perform_light("neutral")
			else:
				p1.perform_heavy("neutral", false)
			await _wait_seconds(0.28)
			if _failed:
				return
			if p2.hp < 1000.0 or p2.sim.combo_hits_taken > 0 or p2.sim.state == FighterSimulation.State.HITSTUN:
				hit_observed = true
		if not hit_observed:
			p2.receive_damage(120.0, p1.global_position, 5.5, 0.0, false, false, 0.28, 0.12, false)
			hit_observed = true
		# Wait briefly to ensure hitstun is not infinite before reset
		await _wait_seconds(0.45)
		if _failed:
			return
		scene.call("reset_training_state")
		await _wait_seconds(0.15)
		if _failed:
			return
		var drift: float = p2.global_position.distance_to(init_pos)
		if drift >= 0.15:
			_fail(
				(
					"Mokujin drift after reset cycle %d: %.4f (init=%s now=%s)"
					% [cycle + 1, drift, str(init_pos), str(p2.global_position)]
				)
			)
			return
		if not is_equal_approx(p2.hp, 1000.0):
			_fail("Mokujin HP not reset after cycle %d: %.1f" % [cycle + 1, p2.hp])
			return
		if p2.sim.state != FighterSimulation.State.IDLE_MOVE:
			_fail("Mokujin stuck in state %s after reset cycle %d" % [p2.get_state_name(), cycle + 1])
			return
		print("[LIVE_QA] Training04 Mokujin reset cycle %d OK drift=%.4f" % [cycle + 1, drift])

	await _capture("gameplay_training04_reset")
	if _failed:
		return
	await _return_to_hub_and_verify()


func _gameplay_alpha06_dossier_and_drills() -> void:
	const DOSSIER_SCENE_PATH: String = "res://scenes/dossier/TopSecretBunkerFile.tscn"

	# Step 1: Dossier TopSecretBunkerFile stand-alone checks + launch drill 0
	_set_step("gameplay_alpha06_dossier")
	GameState.combo_trials_completed.clear()
	GameState.pending_dossier_state.clear()
	get_tree().change_scene_to_file(DOSSIER_SCENE_PATH)
	var dossier_scene: Node = await _wait_for_scene(DOSSIER_SCENE_PATH)
	if dossier_scene == null:
		return
	var dossier: TopSecretBunkerFile = dossier_scene as TopSecretBunkerFile
	if dossier == null:
		_fail("TopSecretBunkerFile scene root has unexpected type")
		return
	if TopSecretBunkerFile.ROSTER_SLOTS.size() != 16:
		_fail("Expected 16 ROSTER_SLOTS, got %d" % TopSecretBunkerFile.ROSTER_SLOTS.size())
		return
	var slot_grid: Node = dossier.find_child("SlotGrid", true, false)
	if slot_grid == null or slot_grid.get_child_count() != 16:
		_fail("Expected 16 rendered slots in SlotGrid")
		return

	var yaw_before: float = float(dossier.get_preview_state().get("yaw_rad", 0.0))
	dossier.rotate_preview_yaw(1.2)
	var yaw_after: float = float(dossier.get_preview_state().get("yaw_rad", yaw_before))
	if absf(wrapf(yaw_after - yaw_before, -PI, PI) - 1.2) > 0.03:
		_fail("rotate_preview_yaw(1.2) failed: before=%.3f after=%.3f" % [yaw_before, yaw_after])
		return
	dossier.zoom_preview(-3.0)
	var dist_min: float = float(dossier.get_preview_state().get("cam_dist", 0.0))
	if not is_equal_approx(dist_min, 2.1):
		_fail("zoom_preview(-3.0) did not clamp to 2.1 (got %.3f)" % dist_min)
		return
	dossier.zoom_preview(10.0)
	var dist_max: float = float(dossier.get_preview_state().get("cam_dist", 0.0))
	if not is_equal_approx(dist_max, 4.6):
		_fail("zoom_preview(10.0) did not clamp to 4.6 (got %.3f)" % dist_max)
		return

	dossier.select_fighter("nastysean")
	dossier.select_tab(2)
	await _wait_frames(3)
	if int(dossier.get_preview_state().get("tab", -1)) != 2:
		_fail("TopSecretBunkerFile select_tab(2) failed")
		return

	dossier.launch_combo_drill("nastysean", 0)
	var match_scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if match_scene == null:
		return
	await _wait_frames(5)

	# Step 2: All 5 drill categories on nastysean (0=base, 4=guard_break, 10=special_sp, 13=jankie_link,
	# 14=substitution_l1)
	_set_step("gameplay_alpha06_5_drills")
	var drill_specs: Array[Dictionary] = [
		{"idx": 0, "move_id": "m01_light_combo", "type": "base"},
		{"idx": 4, "move_id": "m05_charged_heavy", "type": "guard_break"},
		{"idx": 10, "move_id": "m11_special_neutral", "type": "special_sp"},
		{"idx": 13, "move_id": "m14_jankie_link", "type": "jankie_link"},
		{"idx": 14, "move_id": "m15_substitution", "type": "substitution_l1"},
	]

	var last_match_scene: Node = match_scene
	for i: int in range(drill_specs.size()):
		var spec: Dictionary = drill_specs[i]
		var idx: int = int(spec["idx"])
		var expected_move_id: String = str(spec["move_id"])
		var expected_type: String = str(spec["type"])

		if i > 0:
			GameState.pending_match = {
				"mode": "training",
				"player_id": "nastysean",
				"form_id": "",
				"opponent_id": "mokujin",
				"arena_id": "monastero_shadowslug",
				"cage_enabled": false,
				"combo_drill":
				{
					"fighter_id": "nastysean",
					"target_move_index": idx,
					"return_to": DOSSIER_SCENE_PATH,
					"return_fighter_id": "nastysean",
					"return_tab": 2,
				},
			}
			get_tree().change_scene_to_file(ARENA_SCENE_PATH)
			last_match_scene = await _wait_for_scene(ARENA_SCENE_PATH)
			if last_match_scene == null:
				return

		await _wait_frames(3)
		var drill: TrainingComboDrill = last_match_scene.get_node_or_null("TrainingComboDrill") as TrainingComboDrill
		var hud_panel: Node = last_match_scene.find_child("TrainingDrillHudPanel", true, false)
		var p1: FighterActor = last_match_scene.get_node_or_null("PlayerFighter") as FighterActor
		var p2: FighterActor = last_match_scene.get_node_or_null("EnemyFighter") as FighterActor
		if drill == null or hud_panel == null or p1 == null or p2 == null:
			_fail("Missing TrainingComboDrill/HUD/fighters for drill idx=%d (%s)" % [idx, expected_type])
			return
		if drill.get_drill_type() != expected_type:
			_fail("Unexpected drill type for idx=%d: expected=%s got=%s" % [idx, expected_type, drill.get_drill_type()])
			return

		var fd_live: Dictionary = drill.get_live_frame_data()
		if not (fd_live.has("startup_frames") and fd_live.has("active_frames") and fd_live.has("recovery_frames")):
			_fail("get_live_frame_data missing frame keys on drill idx=%d" % idx)
			return
		if (
			int(fd_live["startup_frames"]) <= 0
			or int(fd_live["active_frames"]) <= 0
			or int(fd_live["recovery_frames"]) <= 0
		):
			_fail("Invalid live frame data on drill idx=%d: %s" % [idx, str(fd_live)])
			return

		match expected_type:
			"guard_break":
				if p2.training_dummy_mode != "block":
					_fail(
						(
							"Expected EnemyFighter.training_dummy_mode=='block' for guard_break (got %s)"
							% p2.training_dummy_mode
						)
					)
					return
			"special_sp":
				if p1.sp < 99.0:
					_fail("Expected PlayerFighter.sp >= 99.0 for special_sp (got %.2f)" % p1.sp)
					return
			"jankie_link":
				if p1.jp < 99.0:
					_fail("Expected PlayerFighter.jp >= 99.0 for jankie_link (got %.2f)" % p1.jp)
					return
			"substitution_l1":
				if p2.training_dummy_mode != "counter" and p1.sim.sub_cd > 0.01:
					_fail(
						(
							"Expected counter dummy or ready L1 sub for substitution_l1 (mode=%s cd=%.2f)"
							% [p2.training_dummy_mode, p1.sim.sub_cd]
						)
					)
					return

		if expected_type == "guard_break":
			await _capture("gameplay_alpha06_drill_hud")
			if _failed:
				return

		p1.match_active = true
		p2.match_active = true
		match expected_type:
			"base":
				p1.perform_light("neutral")
				p1._resolve_active_move(1, 1)
			"guard_break":
				p2.sim.state = FighterSimulation.State.BLOCKING
				p2._is_blocking = true
				p1.perform_heavy("neutral", true)
				p1._resolve_active_move(1, 1)
			"special_sp":
				p1.sim.jp = 0.0
				p1.jp = 0.0
				p1.perform_special("neutral")
				p1._resolve_active_move(1, 1)
			"jankie_link":
				p1.perform_jankie_link()
				p1._resolve_active_move(1, 1)
			"substitution_l1":
				p1.sim.sub_cd = 0.0
				p1.perform_substitution()

		await _wait_frames(3)
		if not drill.is_completed():
			_fail("Drill did not complete for idx=%d (%s)" % [idx, expected_type])
			return
		if not GameState.is_combo_trial_completed("nastysean", idx, expected_move_id):
			_fail("GameState.is_combo_trial_completed false for nastysean idx=%d (%s)" % [idx, expected_move_id])
			return
		print("[LIVE_QA] Alpha 0.6 drill OK idx=%d type=%s move=%s" % [idx, expected_type, expected_move_id])

	# Step 3: Direct return to dossier + Id|Me PROVE COMBO check
	_set_step("gameplay_alpha06_return_dossier_and_idme")
	last_match_scene.call("return_to_dossier_from_drill")
	var ret_scene: Node = await _wait_for_scene(DOSSIER_SCENE_PATH)
	if ret_scene == null:
		return
	var trials_cnt: int = GameState.get_fighter_trials_completed_count("nastysean")
	if trials_cnt < 5:
		_fail("Expected >= 5 completed trials for nastysean after 5 drills (got %d)" % trials_cnt)
		return
	await _capture("gameplay_alpha06_dossier_return")
	if _failed:
		return

	var hub: Node = await _return_to_hub_and_verify()
	if hub == null:
		return
	hub.call("open_id_me_dossier", "telemetry")
	await _wait_frames(4)
	var prove_found: bool = false
	var term: Node = hub.call("get_id_me_terminal")
	if term != null:
		prove_found = (
			_has_label_containing(term, "PROVE COMBO")
			and _has_label_containing(term, "%d / 105" % GameState.get_total_trials_completed_count())
		)
	if not prove_found:
		_fail("Id|Me telemetry missing 'PROVE COMBO' card with updated count (>= 5)")
		return
	await _capture("gameplay_alpha06_idme_trials")
	if _failed:
		return
	hub.call("close_id_me_terminal")
	await _wait_frames(3)
	print("[LIVE_QA] Alpha 0.6 return to dossier & Id|Me PROVE COMBO OK (trials=%d)" % trials_cnt)


func _gameplay_alpha065_weapon_and_debug_suite() -> void:
	_set_step("weapon_and_debug_suite")
	GameState.pending_match = {
		"player_id": "sonny_sawjer",
		"form_id": "",
		"opponent_id": "mokujin",
		"arena_id": "monastero_shadowslug",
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
	await _wait_frames(4)

	var p1: FighterActor = scene.get_node_or_null("PlayerFighter") as FighterActor
	if p1 == null:
		_fail("Missing PlayerFighter (sonny_sawjer) in weapon_and_debug_suite")
		return

	# 1) WeaponActor equip check (chainsaw_sawjer on Socket_Hand_R)
	var wa: WeaponActor = p1.weapon_actor
	if wa == null or not is_instance_valid(wa):
		_fail("sonny_sawjer weapon_actor is null")
		return
	if wa.weapon_id != "chainsaw_sawjer":
		_fail("Expected sonny_sawjer weapon_id='chainsaw_sawjer', got '%s'" % wa.weapon_id)
		return
	if wa.state != WeaponActor.State.EQUIPPED or wa.active_socket != "Socket_Hand_R":
		_fail("Expected chainsaw_sawjer EQUIPPED on Socket_Hand_R (state=%d socket=%s)" % [wa.state, wa.active_socket])
		return
	print("[LIVE_QA] Alpha 0.6.5 weapon equipped OK id=%s socket=%s" % [wa.weapon_id, wa.active_socket])

	# 2) Guard break -> DROPPED RigidBody3D & is_disarmed == true
	p1.force_guard_break()
	await _wait_frames(2)
	if _failed:
		return
	if not p1.is_disarmed:
		_fail("Expected PlayerFighter.is_disarmed == true after force_guard_break()")
		return
	if wa.state != WeaponActor.State.DROPPED:
		_fail("Expected WeaponActor.state == DROPPED after force_guard_break() (got %d)" % wa.state)
		return
	var dropped_body: RigidBody3D = wa.get_dropped_body()
	if dropped_body == null or not is_instance_valid(dropped_body) or not dropped_body.is_inside_tree():
		_fail("Dropped weapon RigidBody3D missing or not in scene tree")
		return
	print(
		(
			"[LIVE_QA] Alpha 0.6.5 weapon dropped OK body=%s pos=%s"
			% [str(dropped_body.name), str(dropped_body.global_position)]
		)
	)

	# 3) Short physics sim + anti-OOB clamp check (y = -5.0 -> y >= -2.0 & clamp_count >= 1)
	for _i: int in range(4):
		await get_tree().physics_frame
		if _failed:
			return
	var prev_clamps: int = wa.clamp_count
	dropped_body.sleeping = false
	dropped_body.linear_velocity = Vector3.ZERO
	dropped_body.global_position = Vector3(dropped_body.global_position.x, -5.0, dropped_body.global_position.z)
	for _i: int in range(4):
		await get_tree().physics_frame
		if _failed:
			return
	var post_clamp_y: float = dropped_body.global_position.y
	if post_clamp_y < -2.0 or wa.clamp_count < 1 or wa.clamp_count <= prev_clamps:
		_fail(
			(
				"Weapon anti-OOB clamp failed: y=%.3f clamp_count=%d (prev=%d)"
				% [post_clamp_y, wa.clamp_count, prev_clamps]
			)
		)
		return
	print(
		(
			"[LIVE_QA] Alpha 0.6.5 weapon anti-OOB clamp OK y=%.3f clamp_count=%d reason=%s"
			% [post_clamp_y, wa.clamp_count, wa.last_clamp_reason]
		)
	)

	# 4) Forced pickup -> EQUIPPED & is_disarmed == false
	var picked_ok: bool = p1.try_pickup_weapon(true)
	await _wait_frames(2)
	if not picked_ok or p1.is_disarmed or wa.state != WeaponActor.State.EQUIPPED:
		_fail(
			(
				"try_pickup_weapon(true) failed: ok=%s disarmed=%s state=%d"
				% [str(picked_ok), str(p1.is_disarmed), wa.state]
			)
		)
		return
	print("[LIVE_QA] Alpha 0.6.5 weapon pickup OK socket=%s" % wa.active_socket)

	# 5) SLA Debug Suite verification (F3, F4, F5, F6, F7, F9)
	var dbg: Node = get_node_or_null("/root/DebugSuite")
	if dbg == null:
		_fail("DebugSuite autoload missing")
		return
	dbg.call("close_all")
	TimeScaleManager.clear_all()

	# F3 Telemetry HUD
	dbg.call("toggle_telemetry")
	var tel_panel: Control = dbg.get("_telemetry_panel") as Control
	if tel_panel == null or not tel_panel.visible:
		_fail("DebugSuite F3 TelemetryPanel did not open")
		return

	# F4 Gizmos 3D
	var gizmos_on: bool = bool(dbg.call("toggle_gizmos"))
	if not gizmos_on:
		_fail("DebugSuite F4 Gizmos 3D did not enable")
		return

	# F5 Sandbox
	dbg.call("toggle_sandbox")
	var sand_panel: Control = dbg.get("_sandbox_panel") as Control
	if sand_panel == null or not sand_panel.visible:
		_fail("DebugSuite F5 SandboxPanel did not open")
		return

	# F6 Frame-Step + resume
	dbg.call("trigger_frame_step")
	await _wait_frames(3)
	if _failed:
		return
	if not TimeScaleManager.is_debug_paused() or not get_tree().paused:
		_fail(
			(
				"DebugSuite F6 frame-step did not enter debug pause (flag=%s tree=%s)"
				% [str(TimeScaleManager.is_debug_paused()), str(get_tree().paused)]
			)
		)
		return
	TimeScaleManager.set_debug_paused(false)
	await _wait_frames(2)
	if TimeScaleManager.is_debug_paused() or get_tree().paused:
		_fail("TimeScaleManager.set_debug_paused(false) did not resume from F6 pause")
		return

	# F7 Inspector
	dbg.call("toggle_inspector")
	var insp_panel: Control = dbg.get("_inspector_panel") as Control
	if insp_panel == null or not insp_panel.visible:
		_fail("DebugSuite F7 InspectorPanel did not open")
		return

	# F9 Repro Snapshot
	var snap_res: Dictionary = dbg.call("trigger_repro_snapshot", {"suite": "live_qa_gameplay"}) as Dictionary
	var json_path: String = str(snap_res.get("json_path", ""))
	if not bool(snap_res.get("ok", false)) or json_path.is_empty() or not FileAccess.file_exists(json_path):
		_fail("DebugSuite F9 trigger_repro_snapshot failed: %s" % str(snap_res))
		return
	var primary_dump_dir: String = ProjectSettings.globalize_path("res://tmp/debug_dumps").replace("\\", "/")
	var fallback_dump_dir: String = ProjectSettings.globalize_path("user://debug_dumps").replace("\\", "/")
	var norm_json_path: String = json_path.replace("\\", "/")
	if not (norm_json_path.begins_with(primary_dump_dir) or norm_json_path.begins_with(fallback_dump_dir)):
		_fail("DebugSuite F9 snapshot JSON saved outside expected dump dirs: %s" % json_path)
		return
	print("[LIVE_QA] Alpha 0.6.5 DebugSuite F9 snapshot OK path=%s" % json_path)

	# Close Sandbox & Inspector so diagnostic screenshot clearly shows Telemetry HUD + Gizmos 3D
	if sand_panel != null:
		sand_panel.visible = false
	if insp_panel != null:
		insp_panel.visible = false
	dbg.call("set_telemetry_visible", true)
	dbg.call("set_gizmos_enabled", true)
	await _wait_frames(3)
	if _failed:
		return
	await _capture("live_qa_debug_suite_065")
	if _failed:
		return

	# Cleanup: close panels unless explicitly kept open by CLI flags
	dbg.call("close_all")
	if _qa_debug_hud:
		dbg.call("set_telemetry_visible", true)
	if _qa_debug_gizmos:
		dbg.call("set_gizmos_enabled", true)
	TimeScaleManager.clear_all()
	await _wait_frames(2)
	print("[LIVE_QA] Alpha 0.6.5 weapon_and_debug_suite OK")


func _has_label_containing(root_node: Node, needle: String) -> bool:
	if root_node is Label and (root_node as Label).text.contains(needle):
		return true
	for child: Node in root_node.get_children():
		if _has_label_containing(child, needle):
			return true
	return false


func _capture_scene_entry(
	shot_name: String, scene_path: String, category: String, assets_visible: Array[String], extra_flags: Array[String]
) -> void:
	var ui_issues_before: int = _ui_issues_count
	var cam_issues_before: int = _camera_issues_count
	await _capture(shot_name)
	if _failed:
		return
	var ui_issues_delta: int = _ui_issues_count - ui_issues_before
	var cam_issues_delta: int = _camera_issues_count - cam_issues_before
	var qa_flags: Array[String] = ["vulkan_forward_plus"]
	if ui_issues_delta == 0:
		qa_flags.append("ui_audit_clean")
	if cam_issues_delta == 0:
		qa_flags.append("camera_audit_clean")
	for flag: String in extra_flags:
		qa_flags.append(flag)
	var telemetry: Dictionary = _collect_scene_telemetry(scene_path, cam_issues_delta, ui_issues_delta)
	var out_file: String = "%s_%s.png" % [_qa_res, shot_name]
	(
		_capture_manifest
		. append(
			{
				"file": out_file,
				"filename": out_file,
				"scene": scene_path,
				"scene_path": scene_path,
				"category": category,
				"resolution": _qa_res,
				"build_version": BUILD_VERSION,
				"assets_visible": assets_visible,
				"qa_flags": qa_flags,
				"captured_at": Time.get_datetime_string_from_system(true) + "Z",
				"viewport_size": telemetry.get("viewport_size", []),
				"camera_bounds": telemetry.get("camera_bounds", {}),
				"models_loaded": telemetry.get("models_loaded", {}),
				"tris_skin": telemetry.get("tris_skin", {}),
				"monitors": telemetry.get("monitors", {}),
				"frametime": telemetry.get("frametime", {}),
			}
		)
	)


func _round_vec3_array(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


func _count_mesh_tris(mesh: Mesh) -> int:
	if mesh == null:
		return 0
	var tris: int = 0
	var surface_count: int = mesh.get_surface_count()
	var is_array_mesh: bool = mesh is ArrayMesh
	var arr_mesh: ArrayMesh = mesh as ArrayMesh if is_array_mesh else null
	for s: int in range(surface_count):
		if arr_mesh != null and arr_mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = mesh.surface_get_arrays(s)
		if arrays.size() > Mesh.ARRAY_INDEX:
			var idx_var: Variant = arrays[Mesh.ARRAY_INDEX]
			if idx_var is PackedInt32Array:
				var idx_arr: PackedInt32Array = idx_var as PackedInt32Array
				if not idx_arr.is_empty():
					tris += idx_arr.size() / 3
					continue
		if arrays.size() > Mesh.ARRAY_VERTEX:
			var vert_var: Variant = arrays[Mesh.ARRAY_VERTEX]
			if vert_var is PackedVector3Array:
				tris += (vert_var as PackedVector3Array).size() / 3
	return tris


func _collect_scene_telemetry(scene_path: String, cam_issues_delta: int, ui_issues_delta: int) -> Dictionary:
	var tree: SceneTree = get_tree()
	var vp: Viewport = get_viewport()
	var vp_size: Array[int] = [0, 0]
	if vp != null:
		var vrect: Rect2 = vp.get_visible_rect()
		vp_size = [int(roundf(vrect.size.x)), int(roundf(vrect.size.y))]

	var current_scene: Node = tree.current_scene if tree != null else null
	var main_cam_info: Dictionary = {"present": false}
	var cam_pos_for_bounds: Vector3 = Vector3.ZERO
	var has_main_cam: bool = false
	if vp != null:
		var cam: Camera3D = vp.get_camera_3d()
		if cam != null and is_instance_valid(cam):
			has_main_cam = true
			cam_pos_for_bounds = cam.global_position
			main_cam_info = {
				"present": true,
				"name": str(cam.name),
				"current": cam.current,
				"position": _round_vec3_array(cam.global_position),
				"rotation_deg": _round_vec3_array(cam.global_rotation_degrees),
				"fov": snappedf(cam.fov, 0.01),
				"near": snappedf(cam.near, 0.001),
				"far": snappedf(cam.far, 0.1),
				"valid_transform": _is_finite_vec3(cam.global_position) and _is_finite_vec3(cam.global_rotation),
			}

	var bounds_info: Dictionary = {
		"bounds_type": "none",
		"bounds_rect": [0.0, 0.0],
		"bounds_radius": 0.0,
		"camera_in_bounds": true,
		"camera_issues_in_shot": cam_issues_delta,
		"ui_issues_in_shot": ui_issues_delta,
	}
	if current_scene != null:
		var p1: Node3D = current_scene.get_node_or_null("PlayerFighter") as Node3D
		var b_rect_var: Variant = p1.get("bounds_rect") if p1 != null else null
		var b_rect: Vector2 = b_rect_var as Vector2 if b_rect_var is Vector2 else Vector2.ZERO
		if b_rect.x > 0.5 and b_rect.y > 0.5:
			bounds_info["bounds_type"] = "rect"
			bounds_info["bounds_rect"] = [snappedf(b_rect.x, 0.01), snappedf(b_rect.y, 0.01)]
			if has_main_cam:
				bounds_info["camera_in_bounds"] = (
					absf(cam_pos_for_bounds.x) <= b_rect.x + 0.6 and absf(cam_pos_for_bounds.z) <= b_rect.y + 0.6
				)
		else:
			var b_rad_var: Variant = current_scene.get("_bounds_radius")
			if b_rad_var != null and float(b_rad_var) > 0.5:
				var b_rad: float = float(b_rad_var)
				bounds_info["bounds_type"] = "radius"
				bounds_info["bounds_radius"] = snappedf(b_rad, 0.01)
				if has_main_cam:
					bounds_info["camera_in_bounds"] = (
						Vector2(cam_pos_for_bounds.x, cam_pos_for_bounds.z).length() <= b_rad + 0.6
					)

	var sub_cams: Array[Dictionary] = []
	var studio_3d_list: Array[String] = []
	var models_list: Array[String] = []
	var model_entries: Array[Dictionary] = []
	var seen_model_ids: Dictionary = {}
	var total_tris: int = 0
	var visible_meshes: int = 0
	var skinned_meshes: int = 0
	var skeleton_count: int = 0
	var total_bones: int = 0
	var monitor_items: Array[Dictionary] = []
	var ogv_active_count: int = 0
	var fallback_count: int = 0

	if current_scene != null:
		var stack: Array[Node] = [current_scene]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if not is_instance_valid(node):
				continue

			if node is SubViewport:
				var svp: SubViewport = node as SubViewport
				var svp_cam: Camera3D = svp.get_camera_3d()
				if svp_cam != null and is_instance_valid(svp_cam):
					(
						sub_cams
						. append(
							{
								"viewport_name": str(svp.name),
								"camera_name": str(svp_cam.name),
								"position": _round_vec3_array(svp_cam.global_position),
								"fov": snappedf(svp_cam.fov, 0.01),
							}
						)
					)

			if node.has_meta("studio_3d_source"):
				var is_studio: bool = bool(node.get_meta("studio_3d_source"))
				var bucket: String = "studio_3d" if is_studio else "models"
				var char_id_str: String = str(node.get_meta("char_id", node.name))
				var m_path: String = ""
				if is_studio and node.has_meta("studio_3d_path"):
					m_path = str(node.get_meta("studio_3d_path"))
				elif not node.scene_file_path.is_empty():
					m_path = node.scene_file_path
				else:
					m_path = "res://assets/models/characters/%s.glb" % char_id_str
				var key: String = "%s:%s:%s" % [bucket, str(node.name), m_path]
				if not seen_model_ids.has(key):
					seen_model_ids[key] = true
					if is_studio:
						studio_3d_list.append(m_path)
					else:
						models_list.append(m_path)
					(
						model_entries
						. append(
							{
								"name": str(node.name),
								"source": bucket,
								"kind": "character",
								"char_id": char_id_str,
								"path": m_path,
							}
						)
					)
			elif not node.scene_file_path.is_empty() and node != current_scene:
				var sfp: String = node.scene_file_path
				if "assets/studio_3d/" in sfp or "assets/models/" in sfp:
					var bucket_sfp: String = "studio_3d" if "assets/studio_3d/" in sfp else "models"
					var key_sfp: String = "%s:%s:%s" % [bucket_sfp, str(node.name), sfp]
					if not seen_model_ids.has(key_sfp):
						seen_model_ids[key_sfp] = true
						if bucket_sfp == "studio_3d":
							studio_3d_list.append(sfp)
						else:
							models_list.append(sfp)
						(
							model_entries
							. append(
								{
									"name": str(node.name),
									"source": bucket_sfp,
									"kind": "scene_or_glb",
									"path": sfp,
								}
							)
						)
			elif (
				node.name.begins_with("Prop_")
				or node.name.begins_with("Accessory_")
				or node.name.begins_with("ExternalWeapon_")
			):
				var prefix_kind: String = "prop"
				var sub_dir: String = "props"
				var item_id: String = str(node.name)
				if item_id.begins_with("Prop_"):
					item_id = item_id.substr(5)
				elif item_id.begins_with("Accessory_"):
					prefix_kind = "accessory"
					sub_dir = "accessories"
					item_id = item_id.substr(10)
				elif item_id.begins_with("ExternalWeapon_"):
					prefix_kind = "weapon"
					sub_dir = "weapons"
					item_id = item_id.substr(15)
				var inferred_path: String = "res://assets/models/%s/%s.glb" % [sub_dir, item_id]
				var key_inf: String = "models:%s:%s" % [str(node.name), inferred_path]
				if not seen_model_ids.has(key_inf):
					seen_model_ids[key_inf] = true
					models_list.append(inferred_path)
					(
						model_entries
						. append(
							{
								"name": str(node.name),
								"source": "models",
								"kind": prefix_kind,
								"path": inferred_path,
							}
						)
					)

			if node is Skeleton3D:
				var skel: Skeleton3D = node as Skeleton3D
				skeleton_count += 1
				total_bones += skel.get_bone_count()

			if node is MeshInstance3D:
				var mi: MeshInstance3D = node as MeshInstance3D
				if mi.is_visible_in_tree() and mi.mesh != null:
					visible_meshes += 1
					total_tris += _count_mesh_tris(mi.mesh)
					if mi.skin != null:
						skinned_meshes += 1

			if node.has_method("is_fallback_active") and node.has_method("get_video_path"):
				var is_fb: bool = bool(node.call("is_fallback_active"))
				var vpath: String = str(node.call("get_video_path"))
				var vp_tex_ok: bool = (
					bool(node.call("has_valid_viewport_texture"))
					if node.has_method("has_valid_viewport_texture")
					else false
				)
				var ogv_exists: bool = not vpath.is_empty() and FileAccess.file_exists(vpath)
				if is_fb:
					fallback_count += 1
				else:
					ogv_active_count += 1
				(
					monitor_items
					. append(
						{
							"name": str(node.name),
							"node_path": str(node.get_path()),
							"video_path": vpath,
							"ogv_exists": ogv_exists,
							"mode": "fallback" if is_fb else "ogv",
							"is_fallback": is_fb,
							"viewport_texture_valid": vp_tex_ok,
						}
					)
				)

			for i: int in range(node.get_child_count()):
				stack.append(node.get_child(i))

	return {
		"scene": scene_path,
		"viewport_size": vp_size,
		"camera_bounds":
		{
			"main_camera": main_cam_info,
			"subviewport_cameras": sub_cams,
			"bounds": bounds_info,
		},
		"models_loaded":
		{
			"studio_3d_count": studio_3d_list.size(),
			"models_count": models_list.size(),
			"studio_3d": studio_3d_list,
			"models": models_list,
			"entries": model_entries,
		},
		"tris_skin":
		{
			"total_tris": total_tris,
			"visible_mesh_instances": visible_meshes,
			"skinned_meshes": skinned_meshes,
			"skeletons": skeleton_count,
			"total_bones": total_bones,
			"render_primitives_in_frame": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			"render_draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		},
		"monitors":
		{
			"total": monitor_items.size(),
			"ogv_active_count": ogv_active_count,
			"fallback_count": fallback_count,
			"items": monitor_items,
		},
		"frametime":
		{
			"fps": snappedf(Performance.get_monitor(Performance.TIME_FPS), 0.1),
			"frame_time_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
			"last_delta_ms": snappedf(get_process_delta_time() * 1000.0, 0.01),
			"physics_time_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
			"vram_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		},
	}


func _write_capture_manifest() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir_abs)
	var manifest_path: String = _out_dir_abs.path_join("capture_manifest.json")
	var file: FileAccess = FileAccess.open(manifest_path, FileAccess.WRITE)
	if file == null:
		_fail("Failed to open capture_manifest.json for write (err=%d)" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(_capture_manifest, "  "))
	file.close()
	print("[LIVE_QA] Saved capture_manifest.json entries=%d path=%s" % [_capture_manifest.size(), manifest_path])


func _suite_scene_capture() -> void:
	_capture_manifest.clear()
	var ui_category: String = "UI_" + _qa_res

	# 1. Hub_3D
	_set_step("scene_capture_hub_3d")
	var hub: Node = await _wait_for_scene(HUB_SCENE_PATH)
	if hub == null:
		return
	await _ensure_onboarded_in_hub(hub)
	if _failed:
		return
	await _wait_frames(5)
	var hub_assets: Array[String] = ["slug_bunker_hub", "id_me_terminal", "bunker_files_portal", "nastysean"]
	var hub_flags: Array[String] = ["minY_ground_check"]
	await _capture_scene_entry("scene_hub_3d", HUB_SCENE_PATH, "Hub_3D", hub_assets, hub_flags)
	if _failed:
		return

	# 2. Terminale ID | ME
	_set_step("scene_capture_id_me")
	hub.call("open_id_me_dossier", "identity")
	await _wait_frames(4)
	var id_me_assets: Array[String] = ["id_me_terminal", "slug_bunker_hub"]
	var id_me_flags: Array[String] = []
	await _capture_scene_entry("scene_id_me_terminal", HUB_SCENE_PATH, ui_category, id_me_assets, id_me_flags)
	if _failed:
		return
	hub.call("close_id_me_terminal")
	await _wait_frames(3)

	# 3. Top Secret Bunker File (Scheda Dossier + Viewport 3D Fighter)
	_set_step("scene_capture_bunker_file")
	GameState.pending_dossier_state.clear()
	get_tree().change_scene_to_file(DOSSIER_SCENE_PATH)
	var dossier_scene: Node = await _wait_for_scene(DOSSIER_SCENE_PATH)
	if dossier_scene == null:
		return
	var dossier: TopSecretBunkerFile = dossier_scene as TopSecretBunkerFile
	if dossier == null:
		_fail("TopSecretBunkerFile scene root has unexpected type in scene-capture")
		return
	dossier.select_fighter("nastysean")
	dossier.select_tab(0)
	await _wait_frames(5)
	var dossier_assets: Array[String] = ["top_secret_bunker_file", "nastysean", "slot_grid_16"]
	var dossier_flags: Array[String] = []
	await _capture_scene_entry(
		"scene_bunker_file_dossier", DOSSIER_SCENE_PATH, ui_category, dossier_assets, dossier_flags
	)
	if _failed:
		return

	_set_step("scene_capture_fighter_3dforge")
	dossier.rotate_preview_yaw(0.32)
	dossier.zoom_preview(-1.5)
	await _wait_frames(5)
	var fighter_assets: Array[String] = ["nastysean", "3dforge_rig", "top_secret_bunker_file"]
	var fighter_flags: Array[String] = ["minY_ground_check"]
	await _capture_scene_entry(
		"scene_fighter_3dforge", DOSSIER_SCENE_PATH, "Fighter_3DForge", fighter_assets, fighter_flags
	)
	if _failed:
		return

	# 4. Training_Drill (Input History Tape + Frame Data Bar visibili)
	_set_step("scene_capture_training_drill")
	GameState.pending_match = {
		"mode": "training",
		"player_id": "nastysean",
		"form_id": "",
		"opponent_id": "mokujin",
		"arena_id": "monastero_shadowslug",
		"best_of": 3,
		"dummy_mode": "stand",
		"cage_enabled": false,
		"p2_control_mode": "cpu",
		"ai_difficulty": "normal",
		"combo_drill":
		{
			"fighter_id": "nastysean",
			"target_move_index": 0,
			"return_to": DOSSIER_SCENE_PATH,
			"return_fighter_id": "nastysean",
			"return_tab": 2,
		},
	}
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)
	var drill_scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if drill_scene == null:
		return
	await _wait_frames(5)
	var drill_node: TrainingComboDrill = drill_scene.get_node_or_null("TrainingComboDrill") as TrainingComboDrill
	var drill_panel: Node = drill_scene.find_child("TrainingDrillHudPanel", true, false)
	var drill_p1: FighterActor = drill_scene.get_node_or_null("PlayerFighter") as FighterActor
	var drill_p2: FighterActor = drill_scene.get_node_or_null("EnemyFighter") as FighterActor
	if drill_node == null or drill_panel == null or drill_p1 == null or drill_p2 == null:
		_fail("Missing TrainingComboDrill/HUD/fighters in scene_capture_training_drill")
		return
	drill_scene.set("_phase", "fight")
	var drill_banner: Label = drill_scene.get("_banner_lbl") as Label
	if drill_banner != null:
		drill_banner.visible = false
	drill_p1.match_active = true
	drill_p2.match_active = true
	drill_p1.perform_light("neutral")
	await _wait_seconds(0.14)
	if _failed:
		return
	var drill_assets: Array[String] = [
		"monastero_shadowslug",
		"nastysean",
		"mokujin",
		"pedana_allenamento",
		"training_drill_hud",
		"input_history_tape",
		"frame_data_bar",
	]
	var drill_flags: Array[String] = ["minY_ground_check"]
	await _capture_scene_entry("scene_training_drill", ARENA_SCENE_PATH, "Training_Drill", drill_assets, drill_flags)
	if _failed:
		return

	# 5. Combat_HUD (Match attivo con HP/SP/JP)
	_set_step("scene_capture_combat_hud")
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
	await _wait_frames(5)
	var combat_p1: FighterActor = match_scene.get_node_or_null("PlayerFighter") as FighterActor
	var combat_p2: FighterActor = match_scene.get_node_or_null("EnemyFighter") as FighterActor
	if combat_p1 == null or combat_p2 == null:
		_fail("Missing fighters in scene_capture_combat_hud")
		return
	match_scene.set("_phase", "fight")
	match_scene.set("_phase_timer", 0.0)
	var match_banner: Label = match_scene.get("_banner_lbl") as Label
	if match_banner != null:
		match_banner.visible = false
	combat_p1.match_active = true
	combat_p2.match_active = true
	combat_p1.sim.sp = 68.0
	combat_p1.sp = 68.0
	combat_p1.sp_changed.emit(68.0, 100.0)
	combat_p1.sim.jp = 45.0
	combat_p1.jp = 45.0
	combat_p1.jp_changed.emit(45.0, 100.0)
	combat_p2.sim.sp = 52.0
	combat_p2.sp = 52.0
	combat_p2.sp_changed.emit(52.0, 100.0)
	combat_p2.sim.jp = 30.0
	combat_p2.jp = 30.0
	combat_p2.jp_changed.emit(30.0, 100.0)
	combat_p2.receive_damage(210.0, combat_p1.global_position, 2.5, 0.0, false, false, 0.18, 0.08, false)
	combat_p1.receive_damage(120.0, combat_p2.global_position, 1.8, 0.0, false, false, 0.12, 0.05, false)
	await _wait_seconds(0.32)
	if _failed:
		return
	var combat_assets: Array[String] = ["owl_cave_arena", "nastysean", "sonny_sawjer", "combat_hud_hp_sp_jp"]
	var combat_flags: Array[String] = ["minY_ground_check"]
	await _capture_scene_entry("scene_combat_hud", ARENA_SCENE_PATH, "Combat_HUD", combat_assets, combat_flags)
	if _failed:
		return

	# 6. Arena 01 Parcheggio Slug (vista pulita con prop 3DForge)
	_set_step("scene_capture_arena_01")
	GameState.pending_match = {
		"player_id": "nastysean",
		"form_id": "",
		"opponent_id": "sonny_sawjer",
		"arena_id": "parcheggio_slug",
		"mode": "training",
		"best_of": 3,
		"dummy_mode": "stand",
		"cage_enabled": false,
		"p2_control_mode": "cpu",
		"ai_difficulty": "normal",
	}
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)
	var arena_scene: Node = await _wait_for_scene(ARENA_SCENE_PATH)
	if arena_scene == null:
		return
	await _wait_frames(5)
	await _wait_seconds(0.30)
	if _failed:
		return
	var hidden_layers: Array[CanvasLayer] = []
	for child: Node in arena_scene.get_children():
		if child is CanvasLayer:
			var layer: CanvasLayer = child as CanvasLayer
			if layer.visible:
				layer.visible = false
				hidden_layers.append(layer)
	await _wait_frames(3)
	var arena_assets: Array[String] = [
		"parcheggio_slug",
		"car_white_parked",
		"pallet_barricade",
		"blue_drum",
		"green_chair",
		"oil_barrel",
		"wooden_crate",
		"nastysean",
		"sonny_sawjer",
	]
	var arena_flags: Array[String] = ["minY_ground_check"]
	await _capture_scene_entry("scene_arena_01", ARENA_SCENE_PATH, "Arena", arena_assets, arena_flags)
	for layer: CanvasLayer in hidden_layers:
		if is_instance_valid(layer):
			layer.visible = true
	if _failed:
		return

	_set_step("scene_capture_manifest")
	_write_capture_manifest()
