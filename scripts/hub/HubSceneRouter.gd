extends Node

## Scene Router Asincrono & Persistenza Posizione Giocatore (`Alpha 0.3`).
## Gestisce in modo centralizzato le transizioni Hub 3D <-> Sotto-stanze <-> Match/Arena
## tramite ResourceLoader.load_threaded_request(), con dissolvenza Dark Glass (~0.35s)
## e ripristino esatto del varco d'uscita (`last_hub_portal_id`).

signal transition_started(target_path: String)
signal transition_finished(target_path: String)

const HUB_SCENE_PATH: String = "res://scenes/hub/SlugBunkerHub.tscn"
const FADE_DURATION: float = 0.35

var last_hub_portal_id: String = ""

var _layer: CanvasLayer = null
var _root: Control = null
var _bg_rect: ColorRect = null
var _scan_rect: ColorRect = null
var _card: PanelContainer = null
var _title_lbl: Label = null
var _status_lbl: Label = null
var _progress_bar: ProgressBar = null

var _is_transitioning: bool = false
var _loading_active: bool = false
var _loading_path: String = ""
var _show_progress: bool = true
var _loading_progress: Array = []
var _fade_tween: Tween = null

var _last_progress_pct: int = 0

func _ready() -> void:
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
			_title_lbl.text = tr("ROUTER_LOADING_ARENA") if _show_progress else tr("ROUTER_DISCONNECTING")
		else:
			_title_lbl.text = tr("ROUTER_CONNECTING")
	if _status_lbl != null:
		if _loading_active and _last_progress_pct > 0:
			_status_lbl.text = tr("ROUTER_LOADING_3D_PCT") % _last_progress_pct
		elif _loading_active:
			_status_lbl.text = tr("ROUTER_INIT_STREAMING") % 0
		else:
			_status_lbl.text = tr("ROUTER_LOADING_RESOURCES") % 0

func _on_settings_changed() -> void:
	if _root != null and is_instance_valid(_root):
		_root.theme = UiThemeFactory.create_terminal_theme()
	if _card != null and is_instance_valid(_card):
		_card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT))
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
	_root.theme = UiThemeFactory.create_terminal_theme()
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

	_card = PanelContainer.new()
	_card.name = "RouterProgressCard"
	_card.custom_minimum_size = Vector2(460, 0)
	_card.visible = false
	_card.add_theme_stylebox_override("panel", UiThemeFactory.make_dark_glass_panel_style(UiThemeFactory.COL_ACCENT))
	center.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_card.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.text = tr("ROUTER_CONNECTING")
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_subheading(_title_lbl)
	_title_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	vb.add_child(_title_lbl)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(400, 20)
	vb.add_child(_progress_bar)

	_status_lbl = Label.new()
	_status_lbl.text = tr("ROUTER_LOADING_RESOURCES") % 0
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_label(_status_lbl)
	_status_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	vb.add_child(_status_lbl)

func set_last_portal(portal_id: String) -> void:
	last_hub_portal_id = portal_id

func consume_last_portal() -> String:
	var pid: String = last_hub_portal_id
	return pid

func clear_last_portal() -> void:
	last_hub_portal_id = ""

func is_transitioning() -> bool:
	return _is_transitioning

func _emit_scene_load_failure(scene_path: String, reason: String, show_progress: bool, from_portal_id: String, err_code: int = OK) -> void:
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
	set_process(false)
	_ensure_current_scene_camera()

func go_to_scene_async(scene_path: String, show_progress: bool = true, from_portal_id: String = "") -> Error:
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

	_is_transitioning = true
	_loading_active = true
	_loading_path = scene_path
	_show_progress = show_progress
	_loading_progress.clear()
	transition_started.emit(scene_path)

	if has_node("/root/TimeScaleManager"):
		get_node("/root/TimeScaleManager").call("clear_all")

	_layer.visible = true
	_card.visible = show_progress
	_last_progress_pct = 0
	if _progress_bar != null:
		_progress_bar.value = 0.0
	if _status_lbl != null:
		_status_lbl.text = tr("ROUTER_INIT_STREAMING") % 0
	if _title_lbl != null:
		_title_lbl.text = tr("ROUTER_LOADING_ARENA") if show_progress else tr("ROUTER_DISCONNECTING")

	_run_fade_in()
	set_process(true)
	return OK

func return_to_hub(portal_id: String = "") -> Error:
	if not portal_id.is_empty():
		last_hub_portal_id = portal_id
	return go_to_scene_async(HUB_SCENE_PATH, false)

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
	if DisplayServer.get_name() == "headless":
		_layer.visible = false
		_is_transitioning = false
		_ensure_current_scene_camera()
		return
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(_bg_rect, "color:a", 0.0, FADE_DURATION)
	_fade_tween.tween_property(_scan_rect, "color:a", 0.0, FADE_DURATION)
	_fade_tween.chain().tween_callback(func() -> void:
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
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_loading_path, _loading_progress)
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
			if packed == null:
				printerr("[HubSceneRouter] Risorsa scena non valida: ", done_path)
				_cancel_transition_ui()
				_emit_scene_load_failure(done_path, "invalid_scene", _show_progress, last_hub_portal_id)
				return
			if get_tree() != null:
				if has_node("/root/GameState"):
					get_node("/root/GameState").call("flush_progress_if_dirty")
				get_tree().change_scene_to_packed(packed)
				call_deferred("_ensure_current_scene_camera")
			transition_finished.emit(done_path)
			_run_fade_out()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var failed_path: String = _loading_path
			var failed_show_progress: bool = _show_progress
			printerr("[HubSceneRouter] Errore caricamento asincrono: ", failed_path)
			_cancel_transition_ui()
			_emit_scene_load_failure(failed_path, "load_failed", failed_show_progress, last_hub_portal_id)
