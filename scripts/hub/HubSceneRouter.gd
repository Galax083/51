extends Node

## Scene Router Asincrono & Persistenza Posizione Giocatore (`Alpha 0.3`).
## Gestisce in modo centralizzato le transizioni Hub 3D <-> Sotto-stanze <-> Match/Arena
## tramite ResourceLoader.load_threaded_request(), con dissolvenza Dark Glass (~0.35s)
## e ripristino esatto del varco d'uscita (`last_hub_portal_id`).

signal transition_started(target_path: String)
signal transition_finished(target_path: String)
signal transition_failed(target_path: String, reason: String)

const HUB_SCENE_PATH: String = "res://scenes/hub/SlugBunkerHub.tscn"
const FADE_DURATION: float = 0.35
const ERROR_REASON_KEYS: Array[String] = [
	"ROUTER_ERROR_REASON_GENERIC",
	"ROUTER_ERROR_REASON_INVALID_SCENE",
	"ROUTER_ERROR_REASON_LOAD_FAILED",
	"ROUTER_ERROR_REASON_RETRY_FAILED",
]
const SCENE_TITLES: Dictionary = {
	"res://scenes/hub/SlugBunkerHub.tscn": "SLUG BUNKER VOID HUB",
	"res://scenes/tournament/tournament_arena.tscn": "ARENA SHADOWSLUG",
	"res://scenes/open_world/nuovo_mondo.tscn": "01 ~NUOVO MONDO~",
	"res://scenes/story/bunker_prologue.tscn": "02 STORY MODE — WINTER PROTOCOL",
	"res://scenes/dossier/TopSecretBunkerFile.tscn": "TOP SECRET BUNKER FILE",
	"res://scenes/title/title_screen.tscn": "TERMINALE CENTRALE",
}

var last_hub_portal_id: String = ""
var pending_hub_overlay: String = ""

var _layer: CanvasLayer = null
var _root: Control = null
var _bg_rect: ColorRect = null
var _scan_rect: ColorRect = null
var _card: PanelContainer = null
var _title_lbl: Label = null
var _status_lbl: Label = null
var _progress_bar: ProgressBar = null
var _error_card: PanelContainer = null
var _error_title_lbl: Label = null
var _error_msg_lbl: Label = null
var _error_retry_btn: Button = null
var _error_hub_btn: Button = null
var _error_close_btn: Button = null

var _is_transitioning: bool = false
var _loading_active: bool = false
var _loading_path: String = ""
var _loading_title: String = ""
var _show_progress: bool = true
var _loading_progress: Array = []
var _fade_tween: Tween = null
var _error_visible: bool = false
var _failed_scene_path: String = ""
var _failed_show_progress: bool = true
var _failed_title: String = ""
var _failed_reason_key: String = "ROUTER_ERROR_REASON_GENERIC"

var _last_progress_pct: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_transition_ui()
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_signal("locale_changed") and not gs.is_connected("locale_changed", _on_locale_changed):
			gs.connect("locale_changed", _on_locale_changed)
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb):
			gs.connect("settings_changed", cb)
	set_process(false)


func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_signal("locale_changed") and gs.is_connected("locale_changed", _on_locale_changed):
			gs.disconnect("locale_changed", _on_locale_changed)
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb):
			gs.disconnect("settings_changed", cb)


func _on_locale_changed(_new_locale: String) -> void:
	if _title_lbl != null:
		if _loading_active:
			_title_lbl.text = (
				(tr("ROUTER_LOADING_DEST_FMT") % _loading_title)
				if _show_progress
				else (tr("ROUTER_CONNECTING_DEST_FMT") % _loading_title)
			)
		else:
			_title_lbl.text = tr("ROUTER_CONNECTING")
	if _status_lbl != null:
		if _loading_active and _last_progress_pct > 0:
			_status_lbl.text = tr("ROUTER_LOADING_3D_PCT") % _last_progress_pct
		elif _loading_active:
			_status_lbl.text = tr("ROUTER_INIT_STREAMING") % 0
		else:
			_status_lbl.text = tr("ROUTER_LOADING_RESOURCES") % 0
	_refresh_error_modal_texts()


func _on_settings_changed() -> void:
	UiThemeFactory.refresh_shared_theme()
	if _root != null and is_instance_valid(_root):
		UiThemeFactory.apply_shared_theme(_root)
	if _card != null and is_instance_valid(_card):
		UiThemeFactory.style_panel(_card, "glass", UiThemeFactory.COL_ACCENT)
	if _error_card != null and is_instance_valid(_error_card):
		UiThemeFactory.style_panel(_error_card, "glass", UiThemeFactory.COL_DANGER)
	UiThemeFactory.refresh_node_high_contrast(self)


func _build_transition_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "HubSceneRouterLayer"
	_layer.layer = 100
	_layer.visible = false
	add_child(_layer)

	_root = Control.new()
	_root.name = "RouterRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	UiThemeFactory.apply_shared_theme(_root)
	_layer.add_child(_root)

	_bg_rect = ColorRect.new()
	_bg_rect.name = "DarkGlassFade"
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(0.02, 0.03, 0.05, 0.0)
	_root.add_child(_bg_rect)

	_scan_rect = ColorRect.new()
	_scan_rect.name = "TerminalScanOverlay"
	_scan_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scan_rect.color = Color(0.18, 0.85, 0.52, 0.0)
	_scan_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_scan_rect)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_card = UiThemeFactory.make_panel("glass", UiThemeFactory.COL_ACCENT)
	_card.name = "RouterProgressCard"
	_card.custom_minimum_size = Vector2(460, 0)
	_card.visible = false
	center.add_child(_card)

	var vb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_MD)
	_card.add_child(vb)

	_title_lbl = UiThemeFactory.make_label(tr("ROUTER_CONNECTING"), "subheading", UiThemeFactory.COL_ACCENT)
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_title_lbl)

	_progress_bar = UiThemeFactory.make_progress_bar(0.0, 100.0, 0.0, Vector2(400, 20))
	vb.add_child(_progress_bar)

	_status_lbl = UiThemeFactory.make_label(tr("ROUTER_LOADING_RESOURCES") % 0, "label", UiThemeFactory.COL_TEXT)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_status_lbl)

	_error_card = UiThemeFactory.make_panel("glass", UiThemeFactory.COL_DANGER)
	_error_card.name = "RouterErrorCard"
	_error_card.custom_minimum_size = Vector2(520, 0)
	_error_card.visible = false
	center.add_child(_error_card)

	var evb := UiThemeFactory.make_vbox(UiThemeFactory.SPACE_MD)
	_error_card.add_child(evb)

	_error_title_lbl = UiThemeFactory.make_label(tr("ROUTER_ERROR_TITLE"), "17", UiThemeFactory.COL_DANGER)
	_error_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	evb.add_child(_error_title_lbl)

	_error_msg_lbl = UiThemeFactory.make_label("", "label", UiThemeFactory.COL_TEXT)
	_error_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	evb.add_child(_error_msg_lbl)

	var erow := UiThemeFactory.make_hbox(12)
	evb.add_child(erow)

	_error_retry_btn = Button.new()
	_error_retry_btn.name = "RouterErrorRetryBtn"
	_error_retry_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_error_retry_btn.text = tr("ROUTER_ERROR_RETRY")
	_error_retry_btn.pressed.connect(_on_error_retry_pressed)
	erow.add_child(_error_retry_btn)

	_error_hub_btn = Button.new()
	_error_hub_btn.name = "RouterErrorHubBtn"
	_error_hub_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_error_hub_btn.text = tr("ROUTER_ERROR_RETURN_HUB")
	_error_hub_btn.pressed.connect(_on_error_return_hub_pressed)
	erow.add_child(_error_hub_btn)

	_error_close_btn = Button.new()
	_error_close_btn.name = "RouterErrorCloseBtn"
	_error_close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_error_close_btn.text = tr("ROUTER_ERROR_CLOSE")
	_error_close_btn.visible = false
	_error_close_btn.pressed.connect(dismiss_load_error)
	erow.add_child(_error_close_btn)
	_refresh_error_modal_texts()


func resolve_destination_title(scene_path: String, destination_title: String = "") -> String:
	var explicit: String = destination_title.strip_edges()
	if not explicit.is_empty():
		return explicit.to_upper()
	if SCENE_TITLES.has(scene_path):
		return str(SCENE_TITLES[scene_path])
	var fallback: String = scene_path.get_file().get_basename().replace("_", " ").strip_edges().to_upper()
	return fallback if not fallback.is_empty() else "SETTORE BUNKER"


func set_last_portal(portal_id: String) -> void:
	last_hub_portal_id = portal_id


func consume_last_portal() -> String:
	var pid: String = last_hub_portal_id
	return pid


func clear_last_portal() -> void:
	last_hub_portal_id = ""


func set_pending_hub_overlay(overlay_id: String) -> void:
	pending_hub_overlay = overlay_id.strip_edges()


func consume_pending_hub_overlay() -> String:
	var ov: String = pending_hub_overlay
	pending_hub_overlay = ""
	return ov


func clear_pending_hub_overlay() -> void:
	pending_hub_overlay = ""


func is_transitioning() -> bool:
	return _is_transitioning


func has_load_error() -> bool:
	return _error_visible and _error_card != null and _error_card.visible


func dismiss_load_error() -> void:
	_hide_error_panel()
	_run_fade_out()


func _emit_scene_load_failure(
	scene_path: String, reason: String, show_progress: bool, from_portal_id: String, err_code: int = OK
) -> void:
	var details: Dictionary = {
		"show_progress": show_progress,
		"from_portal_id": from_portal_id,
		"source": "HubSceneRouter",
	}
	if err_code != OK:
		details["error_code"] = err_code
	if has_node("/root/EventBus"):
		get_node("/root/EventBus").call("emit_scene_load_failed", scene_path, reason, details)


func _cancel_transition_ui() -> void:
	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_hide_error_panel()
	if _bg_rect != null:
		_bg_rect.color.a = 0.0
	if _scan_rect != null:
		_scan_rect.color.a = 0.0
	if _card != null:
		_card.visible = false
	if _layer != null:
		_layer.visible = false
	_is_transitioning = false
	_loading_active = false
	_loading_path = ""
	_loading_title = ""
	set_process(false)
	_ensure_current_scene_camera()


func go_to_scene_async(
	scene_path: String, show_progress: bool = true, from_portal_id: String = "", destination_title: String = ""
) -> Error:
	if _is_transitioning or _loading_active:
		_emit_scene_load_failure(scene_path, "busy", show_progress, from_portal_id, ERR_BUSY)
		return ERR_BUSY
	if not ResourceLoader.exists(scene_path):
		printerr("[HubSceneRouter] Scena non trovata: ", scene_path)
		_emit_scene_load_failure(scene_path, "not_found", show_progress, from_portal_id, ERR_FILE_NOT_FOUND)
		return ERR_FILE_NOT_FOUND
	if not from_portal_id.is_empty():
		last_hub_portal_id = from_portal_id

	var err: Error = ResourceLoader.load_threaded_request(scene_path)
	if err != OK:
		printerr("[HubSceneRouter] Errore avvio caricamento asincrono (%d): %s" % [int(err), scene_path])
		_emit_scene_load_failure(scene_path, "request_failed", show_progress, from_portal_id, err)
		return err

	_hide_error_panel()
	_is_transitioning = true
	_loading_active = true
	_loading_path = scene_path
	_loading_title = resolve_destination_title(scene_path, destination_title)
	_show_progress = show_progress
	_loading_progress.clear()
	transition_started.emit(scene_path)

	if has_node("/root/TimeScaleManager"):
		get_node("/root/TimeScaleManager").call("clear_all")
	if get_tree() != null:
		get_tree().paused = false

	_layer.visible = true
	_card.visible = show_progress
	_last_progress_pct = 0
	if _progress_bar != null:
		_progress_bar.value = 0.0
	if _status_lbl != null:
		_status_lbl.text = tr("ROUTER_INIT_STREAMING") % 0
	if _title_lbl != null:
		_title_lbl.text = (
			(tr("ROUTER_LOADING_DEST_FMT") % _loading_title)
			if show_progress
			else (tr("ROUTER_CONNECTING_DEST_FMT") % _loading_title)
		)

	_run_fade_in()
	set_process(true)
	return OK


func return_to_hub(portal_id: String = "", overlay_id: String = "") -> Error:
	if not portal_id.is_empty():
		last_hub_portal_id = portal_id
	if not overlay_id.is_empty():
		pending_hub_overlay = overlay_id.strip_edges()
	return go_to_scene_async(HUB_SCENE_PATH, false)


func _hide_error_panel() -> void:
	_error_visible = false
	if _error_card != null:
		_error_card.visible = false


func _resolve_error_reason_key(reason: String) -> String:
	if ERROR_REASON_KEYS.has(reason):
		return reason
	return "ROUTER_ERROR_REASON_GENERIC"


func _refresh_error_modal_texts() -> void:
	if _error_title_lbl != null:
		if _failed_title.is_empty():
			_error_title_lbl.text = tr("ROUTER_ERROR_TITLE")
		else:
			_error_title_lbl.text = tr("ROUTER_ERROR_TITLE_FMT") % _failed_title
	if _error_msg_lbl != null:
		if _failed_title.is_empty():
			_error_msg_lbl.text = ""
		else:
			var reason_key: String = _resolve_error_reason_key(_failed_reason_key)
			_error_msg_lbl.text = tr("ROUTER_ERROR_BODY_FMT") % [_failed_title, tr(reason_key)]
	if _error_retry_btn != null:
		_error_retry_btn.text = tr("ROUTER_ERROR_RETRY")
	if _error_hub_btn != null:
		_error_hub_btn.text = tr("ROUTER_ERROR_RETURN_HUB")
	if _error_close_btn != null:
		_error_close_btn.text = tr("ROUTER_ERROR_CLOSE")


func _handle_load_failure(failed_path: String, reason: String = "") -> void:
	_failed_scene_path = failed_path
	_failed_show_progress = _show_progress
	_failed_title = resolve_destination_title(failed_path, _loading_title)
	_failed_reason_key = _resolve_error_reason_key(reason)
	_loading_active = false
	_loading_path = ""
	_loading_title = ""
	_is_transitioning = false
	_error_visible = true
	set_process(false)

	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()

	var detail: String = tr(_failed_reason_key)
	if _layer != null:
		_layer.visible = true
	if _bg_rect != null:
		_bg_rect.color.a = 0.94
	if _scan_rect != null:
		_scan_rect.color.a = 0.0
	if _card != null:
		_card.visible = false
	_refresh_error_modal_texts()
	var is_hub_target: bool = failed_path == HUB_SCENE_PATH
	if _error_hub_btn != null:
		_error_hub_btn.visible = not is_hub_target
		_error_hub_btn.disabled = is_hub_target
	if _error_close_btn != null:
		_error_close_btn.visible = is_hub_target
	if _error_card != null:
		_error_card.visible = true

	transition_failed.emit(failed_path, detail)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if _error_retry_btn != null and is_instance_valid(_error_retry_btn):
			_error_retry_btn.call_deferred("grab_focus")


func _on_error_retry_pressed() -> void:
	var retry_path: String = _failed_scene_path
	var retry_progress: bool = _failed_show_progress
	var retry_title: String = _failed_title
	_hide_error_panel()
	if retry_path.is_empty():
		_run_fade_out()
		return
	var err: Error = go_to_scene_async(retry_path, retry_progress, "", retry_title)
	if err != OK:
		printerr("[HubSceneRouter] Nuovo tentativo fallito (%d): %s" % [int(err), retry_path])
		_handle_load_failure(retry_path, "ROUTER_ERROR_REASON_RETRY_FAILED")


func _on_error_return_hub_pressed() -> void:
	_hide_error_panel()
	if get_tree() != null and get_tree().current_scene is SlugBunkerHub:
		_run_fade_out()
		return
	var err: Error = return_to_hub()
	if err != OK:
		_run_fade_out()


func _run_fade_in() -> void:
	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()
	if DisplayServer.get_name() == "headless":
		_bg_rect.color.a = 0.94
		_scan_rect.color.a = 0.0
		return
	_bg_rect.color.a = 0.0
	_scan_rect.color.a = 0.14
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(_bg_rect, "color:a", 0.94, FADE_DURATION)
	_fade_tween.tween_property(_scan_rect, "color:a", 0.02, FADE_DURATION)


func _run_fade_out() -> void:
	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_hide_error_panel()
	if DisplayServer.get_name() == "headless":
		_layer.visible = false
		_card.visible = false
		_is_transitioning = false
		_ensure_current_scene_camera()
		return
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(_bg_rect, "color:a", 0.0, FADE_DURATION)
	_fade_tween.tween_property(_scan_rect, "color:a", 0.0, FADE_DURATION)
	_fade_tween.chain().tween_callback(
		func() -> void:
			_layer.visible = false
			_card.visible = false
			_is_transitioning = false
			_ensure_current_scene_camera()
	)


func _ensure_current_scene_camera() -> void:
	if get_tree() == null:
		return
	var cur: Node = get_tree().current_scene
	if cur != null and is_instance_valid(cur) and cur.has_method("ensure_camera_active"):
		cur.call("ensure_camera_active")


func _process(_delta: float) -> void:
	if not _loading_active:
		set_process(false)
		return
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(
		_loading_path, _loading_progress
	)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if _show_progress and not _loading_progress.is_empty():
				var pct: float = clampf(float(_loading_progress[0]), 0.0, 1.0)
				if _progress_bar != null:
					_progress_bar.value = pct * 100.0
				if _status_lbl != null:
					_last_progress_pct = int(roundf(pct * 100.0))
					_status_lbl.text = tr("ROUTER_LOADING_3D_PCT") % _last_progress_pct
		ResourceLoader.THREAD_LOAD_LOADED:
			var done_path: String = _loading_path
			_loading_active = false
			_loading_path = ""
			set_process(false)
			if _progress_bar != null:
				_progress_bar.value = 100.0
			var packed: PackedScene = ResourceLoader.load_threaded_get(done_path) as PackedScene
			if packed == null or get_tree() == null:
				printerr("[HubSceneRouter] Risorsa scena non valida: ", done_path)
				if has_node("/root/RuntimeRecoveryOverlay") and has_node("/root/EventBus"):
					_cancel_transition_ui()
					transition_failed.emit(done_path, tr("ROUTER_ERROR_REASON_INVALID_SCENE"))
					_emit_scene_load_failure(done_path, "invalid_scene", _show_progress, last_hub_portal_id)
				else:
					_handle_load_failure(done_path, "ROUTER_ERROR_REASON_INVALID_SCENE")
				return
			if has_node("/root/GameState"):
				get_node("/root/GameState").call("flush_progress_if_dirty")
			get_tree().change_scene_to_packed(packed)
			call_deferred("_ensure_current_scene_camera")
			transition_finished.emit(done_path)
			_run_fade_out()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var failed_path: String = _loading_path
			var failed_show_progress: bool = _show_progress
			printerr("[HubSceneRouter] Errore caricamento asincrono (%d): %s" % [int(status), failed_path])
			if has_node("/root/RuntimeRecoveryOverlay") and has_node("/root/EventBus"):
				_cancel_transition_ui()
				transition_failed.emit(failed_path, tr("ROUTER_ERROR_REASON_LOAD_FAILED"))
				_emit_scene_load_failure(failed_path, "load_failed", failed_show_progress, last_hub_portal_id)
			else:
				_handle_load_failure(failed_path, "ROUTER_ERROR_REASON_LOAD_FAILED")
