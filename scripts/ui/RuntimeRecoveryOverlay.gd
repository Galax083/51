extends CanvasLayer

## Shared Dark Glass runtime recovery overlay subscribed to EventBus.
## Displays plain-language Italian recovery prompts with Retry and Return to Hub / New Profile
## actions, never exposing raw res:// paths, stack traces, or Godot integer error codes.
## Non-blocking in headless mode (logs recovery events without modal waits).

signal recovery_opened(category: String, details: Dictionary)
signal recovery_dismissed(action: String)

const BACKDROP_COLOR := Color(0.015, 0.02, 0.035, 0.86)
const HUB_SCENE_PATH := "res://scenes/hub/SlugBunkerHub.tscn"
const FOCUS_SCOPE_PRIORITY: int = 140

var last_recovery_event: Dictionary = {}

var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()

var _root: Control = null
var _backdrop: ColorRect = null
var _card: PanelContainer = null
var _pill_container: HBoxContainer = null
var _title_lbl: Label = null
var _message_lbl: Label = null
var _feedback_lbl: Label = null
var _retry_btn: Button = null
var _secondary_btn: Button = null

var _active_category: String = ""
var _active_details: Dictionary = {}
var _active_accent: Color = UiThemeFactory.COL_WARN
var _active_pill_text: String = ""
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _saved_mouse_mode: bool = false
var _refreshing_hc: bool = false


func _ready() -> void:
	name = "RuntimeRecoveryOverlay"
	layer = 140
	process_mode = Node.PROCESS_MODE_ALWAYS
	_focus_scope.priority = FOCUS_SCOPE_PRIORITY
	_focus_scope.set_cancel_callback(Callable(self, "_on_cancel_blocked"))
	_build_ui()
	visible = false
	_connect_event_bus()
	_connect_settings_signal()


func _exit_tree() -> void:
	_focus_scope.close(false)
	_disconnect_event_bus()
	_disconnect_settings_signal()


func _connect_settings_signal() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb_set):
			gs.connect("settings_changed", cb_set)


func _disconnect_settings_signal() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_set):
			gs.disconnect("settings_changed", cb_set)


func _on_settings_changed() -> void:
	refresh_high_contrast()


func refresh_high_contrast() -> void:
	if _refreshing_hc:
		return
	_refreshing_hc = true
	var hc: bool = UiThemeFactory.is_high_contrast()
	if _root != null and is_instance_valid(_root):
		UiThemeFactory.apply_shared_theme(_root)
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.color = UiThemeFactory.COL_HC_BG if hc else BACKDROP_COLOR
	if _card != null and is_instance_valid(_card):
		UiThemeFactory.style_panel(_card, "glass", _active_accent)
	if not _active_pill_text.is_empty():
		_set_status_pill(_active_pill_text, _active_accent)
	if _title_lbl != null and is_instance_valid(_title_lbl):
		UiThemeFactory.style_outlined_label(_title_lbl, 20, UiThemeFactory.COL_HC_FOCUS if hc else _active_accent, 4)
	if _message_lbl != null and is_instance_valid(_message_lbl):
		UiThemeFactory.set_text_color(_message_lbl, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT)
	if _feedback_lbl != null and is_instance_valid(_feedback_lbl):
		UiThemeFactory.set_text_color(_feedback_lbl, UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_DANGER)
	if _root != null and is_instance_valid(_root):
		UiThemeFactory.refresh_node_high_contrast(_root)
	_refreshing_hc = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _focus_scope.handle_input(event):
		return


func _on_cancel_blocked() -> void:
	pass


func _open_recovery_focus_scope() -> void:
	UiFocusManager.wire_horizontal_chain([_secondary_btn, _retry_btn], true)
	var initial_btn: Control = _retry_btn if (_retry_btn != null and _retry_btn.visible) else _secondary_btn
	var fallback_btn: Control = _secondary_btn if (_secondary_btn != null and _secondary_btn.visible) else _retry_btn
	_focus_scope.open(
		_root, initial_btn, fallback_btn, [], _card, FOCUS_SCOPE_PRIORITY, Callable(self, "_on_cancel_blocked")
	)


func _connect_event_bus() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_loc := Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and not gs.is_connected("locale_changed", cb_loc):
			gs.connect("locale_changed", cb_loc)
	if not has_node("/root/EventBus"):
		return
	var bus: Node = get_node("/root/EventBus")
	var cb_load := Callable(self, "_on_save_load_failed")
	if bus.has_signal("save_load_failed") and not bus.is_connected("save_load_failed", cb_load):
		bus.connect("save_load_failed", cb_load)
	var cb_write := Callable(self, "_on_save_write_failed")
	if bus.has_signal("save_write_failed") and not bus.is_connected("save_write_failed", cb_write):
		bus.connect("save_write_failed", cb_write)
	var cb_scene := Callable(self, "_on_scene_load_failed")
	if bus.has_signal("scene_load_failed") and not bus.is_connected("scene_load_failed", cb_scene):
		bus.connect("scene_load_failed", cb_scene)


func _disconnect_event_bus() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_loc := Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and gs.is_connected("locale_changed", cb_loc):
			gs.disconnect("locale_changed", cb_loc)
	if not has_node("/root/EventBus"):
		return
	var bus: Node = get_node("/root/EventBus")
	var cb_load := Callable(self, "_on_save_load_failed")
	if bus.has_signal("save_load_failed") and bus.is_connected("save_load_failed", cb_load):
		bus.disconnect("save_load_failed", cb_load)
	var cb_write := Callable(self, "_on_save_write_failed")
	if bus.has_signal("save_write_failed") and bus.is_connected("save_write_failed", cb_write):
		bus.disconnect("save_write_failed", cb_write)
	var cb_scene := Callable(self, "_on_scene_load_failed")
	if bus.has_signal("scene_load_failed") and bus.is_connected("scene_load_failed", cb_scene):
		bus.disconnect("scene_load_failed", cb_scene)


func _on_locale_changed(_locale: String) -> void:
	if not visible or _active_category.is_empty():
		return
	match _active_category:
		"save_load":
			_on_save_load_failed(str(_active_details.get("reason", "")), _active_details)
		"save_write":
			_on_save_write_failed(
				str(_active_details.get("scope", "progress")), str(_active_details.get("reason", "")), _active_details
			)
		"scene_load":
			_on_scene_load_failed(
				str(_active_details.get("scene_path", "")), str(_active_details.get("reason", "")), _active_details
			)


func _build_ui() -> void:
	var hc: bool = UiThemeFactory.is_high_contrast()
	_root = Control.new()
	_root.name = "RecoveryRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	UiThemeFactory.apply_shared_theme(_root)
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.name = "RecoveryBackdrop"
	_backdrop.color = UiThemeFactory.COL_HC_BG if hc else BACKDROP_COLOR
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_backdrop)

	var center := CenterContainer.new()
	center.name = "RecoveryCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_card = UiThemeFactory.make_panel("glass", UiThemeFactory.COL_WARN)
	_card.name = "RecoveryCard"
	_card.custom_minimum_size = Vector2(540, 0)
	center.add_child(_card)
	UiThemeFactory.attach_glass_blur_backdrop(_card)
	UiThemeFactory.add_corner_brackets(_card, UiThemeFactory.COL_WARN)

	var margin := UiThemeFactory.make_margin(18, 16, 18, 16)
	_card.add_child(margin)

	var vbox := UiThemeFactory.make_vbox(12)
	margin.add_child(vbox)

	_pill_container = UiThemeFactory.make_hbox(8)
	vbox.add_child(_pill_container)

	_title_lbl = Label.new()
	_title_lbl.name = "RecoveryTitleLabel"
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(
		_title_lbl, 20, UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_WARN, 4
	)
	vbox.add_child(_title_lbl)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_message_lbl = UiThemeFactory.make_label("", "label", UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT)
	_message_lbl.name = "RecoveryMessageLabel"
	vbox.add_child(_message_lbl)

	_feedback_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_DANGER
	)
	_feedback_lbl.name = "RecoveryFeedbackLabel"
	_feedback_lbl.visible = false
	vbox.add_child(_feedback_lbl)

	var actions := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
	actions.name = "RecoveryActionsRow"
	actions.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(actions)

	_secondary_btn = Button.new()
	_secondary_btn.name = "RecoverySecondaryBtn"
	_secondary_btn.custom_minimum_size = Vector2(180, 38)
	_secondary_btn.text = tr("RECOVERY_BTN_RETURN_HUB")
	_secondary_btn.pressed.connect(_on_secondary_pressed)
	actions.add_child(_secondary_btn)

	_retry_btn = Button.new()
	_retry_btn.name = "RecoveryRetryBtn"
	_retry_btn.custom_minimum_size = Vector2(150, 38)
	_retry_btn.text = tr("RECOVERY_BTN_RETRY")
	_retry_btn.pressed.connect(_on_retry_pressed)
	actions.add_child(_retry_btn)


func _set_status_pill(text: String, color: Color) -> void:
	if _pill_container == null:
		return
	for child: Node in _pill_container.get_children():
		_pill_container.remove_child(child)
		child.queue_free()
	_pill_container.add_child(UiThemeFactory.make_status_pill(text, color))


static func _sanitize_player_text(raw: String) -> String:
	var clean: String = raw
	if clean.contains("res://") or clean.contains("user://") or clean.contains("BLOCCATO IN BETA"):
		return TranslationServer.translate("RECOVERY_FALLBACK_GENERIC")
	return clean


func _present_recovery(
	category: String,
	pill_text: String,
	accent_color: Color,
	title_text: String,
	body_text: String,
	retry_label: String,
	secondary_label: String,
	details: Dictionary
) -> void:
	var safe_title: String = _sanitize_player_text(title_text)
	var safe_body: String = _sanitize_player_text(body_text)

	_active_category = category
	_active_details = details.duplicate(true)
	_active_accent = accent_color
	_active_pill_text = pill_text

	last_recovery_event = {
		"category": category,
		"title": safe_title,
		"message": safe_body,
		"retry_label": retry_label,
		"secondary_label": secondary_label,
		"details": _active_details,
		"headless": DisplayServer.get_name() == "headless",
	}

	if _card != null:
		UiThemeFactory.style_panel(_card, "glass", accent_color)
	_set_status_pill(pill_text, accent_color)
	if _title_lbl != null:
		_title_lbl.text = safe_title
		UiThemeFactory.style_outlined_label(
			_title_lbl, 20, UiThemeFactory.COL_HC_FOCUS if UiThemeFactory.is_high_contrast() else accent_color, 4
		)
	if _message_lbl != null:
		_message_lbl.text = safe_body
	if _feedback_lbl != null:
		_feedback_lbl.text = ""
		_feedback_lbl.visible = false
	if _retry_btn != null:
		_retry_btn.text = retry_label
		_retry_btn.visible = not retry_label.is_empty()
	if _secondary_btn != null:
		_secondary_btn.text = secondary_label
		_secondary_btn.visible = not secondary_label.is_empty()

	recovery_opened.emit(category, _active_details)

	if DisplayServer.get_name() == "headless":
		printerr("[RuntimeRecoveryOverlay] [%s] %s — %s" % [category, safe_title, safe_body])
		visible = false
		return

	if not _saved_mouse_mode:
		_prev_mouse_mode = Input.get_mouse_mode()
		_saved_mouse_mode = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	visible = true
	_open_recovery_focus_scope()


func dismiss(action: String = "dismiss") -> void:
	visible = false
	_focus_scope.close(true)
	if _feedback_lbl != null:
		_feedback_lbl.text = ""
		_feedback_lbl.visible = false
	if _saved_mouse_mode and DisplayServer.get_name() != "headless":
		if action != "new_profile" and action != "return_to_hub":
			Input.set_mouse_mode(_prev_mouse_mode)
		_saved_mouse_mode = false
	recovery_dismissed.emit(action)


func is_recovery_visible() -> bool:
	return visible


func get_current_title_text() -> String:
	return _title_lbl.text if _title_lbl != null else ""


func get_current_message_text() -> String:
	return _message_lbl.text if _message_lbl != null else ""


func _on_save_load_failed(reason: String, details: Dictionary) -> void:
	var ctx: Dictionary = details.duplicate(true)
	ctx["reason"] = reason
	_present_recovery(
		"save_load",
		tr("RECOVERY_PILL_SAVE_LOAD"),
		UiThemeFactory.COL_DANGER,
		tr("RECOVERY_TITLE_SAVE_CORRUPT"),
		tr("RECOVERY_BODY_SAVE_CORRUPT"),
		tr("RECOVERY_BTN_RETRY"),
		tr("RECOVERY_BTN_NEW_PROFILE"),
		ctx
	)


func _on_save_write_failed(scope: String, reason: String, details: Dictionary) -> void:
	var ctx: Dictionary = details.duplicate(true)
	ctx["scope"] = scope
	ctx["reason"] = reason
	var title_txt: String = tr("RECOVERY_TITLE_SAVE_PROGRESS")
	var body_txt: String = tr("RECOVERY_BODY_SAVE_PROGRESS")
	if scope == "profile":
		title_txt = tr("RECOVERY_TITLE_SAVE_PROFILE")
		body_txt = tr("RECOVERY_BODY_SAVE_PROFILE")
	elif scope == "settings":
		title_txt = tr("RECOVERY_TITLE_SAVE_SETTINGS")
		body_txt = tr("RECOVERY_BODY_SAVE_SETTINGS")
	_present_recovery(
		"save_write",
		tr("RECOVERY_PILL_SAVE_WRITE"),
		UiThemeFactory.COL_WARN,
		title_txt,
		body_txt,
		tr("RECOVERY_BTN_RETRY"),
		tr("RECOVERY_BTN_CLOSE"),
		ctx
	)


func _on_scene_load_failed(scene_path: String, reason: String, details: Dictionary) -> void:
	var ctx: Dictionary = details.duplicate(true)
	ctx["scene_path"] = scene_path
	ctx["reason"] = reason
	var is_hub_target: bool = scene_path == HUB_SCENE_PATH
	var body_txt: String = tr("RECOVERY_BODY_SCENE_GENERIC")
	if is_hub_target:
		body_txt = tr("RECOVERY_BODY_SCENE_HUB")
	elif reason == "busy":
		body_txt = tr("RECOVERY_BODY_SCENE_BUSY")
	_present_recovery(
		"scene_load",
		tr("RECOVERY_PILL_SCENE_LOAD"),
		UiThemeFactory.COL_WARN,
		tr("RECOVERY_TITLE_SCENE_LOAD"),
		body_txt,
		tr("RECOVERY_BTN_RETRY"),
		tr("RECOVERY_BTN_CLOSE") if is_hub_target else tr("RECOVERY_BTN_RETURN_HUB"),
		ctx
	)


func _on_retry_pressed() -> void:
	match _active_category:
		"save_load":
			if has_node("/root/GameState"):
				var ok: bool = bool(get_node("/root/GameState").call("retry_save_load"))
				if ok:
					dismiss("retry_ok")
				elif _feedback_lbl != null:
					_feedback_lbl.text = tr("RECOVERY_FEEDBACK_LOAD_RETRY")
					_feedback_lbl.visible = true
		"save_write":
			var scope: String = str(_active_details.get("scope", "progress"))
			if has_node("/root/GameState"):
				var err: Error = get_node("/root/GameState").call("retry_failed_write", scope) as Error
				if err == OK:
					dismiss("retry_ok")
				elif _feedback_lbl != null:
					_feedback_lbl.text = tr("RECOVERY_FEEDBACK_WRITE_RETRY")
					_feedback_lbl.visible = true
		"scene_load":
			var target_path: String = str(_active_details.get("scene_path", ""))
			var show_prog: bool = bool(_active_details.get("show_progress", true))
			var portal_id: String = str(_active_details.get("from_portal_id", ""))
			dismiss("retry_scene")
			if not target_path.is_empty() and has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("go_to_scene_async", target_path, show_prog, portal_id)
		_:
			dismiss("retry")


func _on_secondary_pressed() -> void:
	match _active_category:
		"save_load":
			dismiss("new_profile")
			if has_node("/root/GameState"):
				get_node("/root/GameState").call("confirm_new_profile_after_corruption")
		"scene_load":
			var target_path: String = str(_active_details.get("scene_path", ""))
			if target_path == HUB_SCENE_PATH:
				dismiss("close")
				return
			dismiss("return_to_hub")
			var cur_scene: Node = get_tree().current_scene if get_tree() != null else null
			var already_in_hub: bool = cur_scene != null and cur_scene.scene_file_path == HUB_SCENE_PATH
			if already_in_hub:
				return
			if has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("return_to_hub")
		_:
			dismiss("close")
