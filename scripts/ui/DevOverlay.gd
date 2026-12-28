class_name DevOverlay
extends CanvasLayer

## Pannello Dev Op & Diagnostica [F3 / F9] — attivo anche in build release.
## Zero overhead per-frame finché chiuso; monitora eventuali frame spike via Timer a 0.5s.

var _root: Control = null
var _panel: PanelContainer
var _metrics_lbl: Label
var _log_lbl: Label
var _path_lbl: Label
var _toggle_btns: Dictionary = {}
var _refresh_acc: float = 0.0
var _shadow_acc: float = 1.0
var _cached_shadow_lights: int = 0
var _last_snapshot: Dictionary = {}
var _enabled_build: bool = true
var _spike_timer: Timer = null


static func is_dev_build() -> bool:
	return BuildCapabilities.are_dev_tools_enabled()


func _ready() -> void:
	name = "DevOverlay"
	layer = 120
	_enabled_build = is_dev_build()
	if not _enabled_build:
		visible = false
		set_process(false)
		set_process_unhandled_input(false)
		return
	_build_ui()
	_panel.visible = false
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb):
			gs.connect("settings_changed", cb)
	set_process(false)
	set_process_unhandled_input(true)
	if DisplayServer.get_name() != "headless":
		_spike_timer = Timer.new()
		_spike_timer.wait_time = 0.5
		_spike_timer.autostart = true
		_spike_timer.timeout.connect(_check_frame_spike)
		add_child(_spike_timer)


func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb):
			gs.disconnect("settings_changed", cb)


func _on_settings_changed() -> void:
	if _root != null and is_instance_valid(_root):
		_root.theme = UiThemeFactory.create_terminal_theme()
	if _panel != null and is_instance_valid(_panel):
		_panel.add_theme_stylebox_override(
			"panel", UiThemeFactory.make_panel_style(Color(0.22, 0.85, 0.56, 0.55), Color(0.04, 0.06, 0.09, 0.90), 1)
		)
	UiThemeFactory.refresh_node_high_contrast(self)


func _check_frame_spike() -> void:
	var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if frame_ms <= 33.4:
		return
	var fps := int(Performance.get_monitor(Performance.TIME_FPS))
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prim := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var cur := get_tree().current_scene if get_tree() != null else null
	var sc := str(cur.name) if cur != null else "none"
	var flags := (
		"preset=%s ssao=%s ssil=%s sdfgi=%s fog=%s"
		% [
			GameState.graphics_preset,
			str(GameState.ssao_enabled),
			str(GameState.ssil_enabled),
			str(GameState.sdfgi_enabled),
			str(GameState.volumetric_fog_enabled),
		]
	)
	PerfLogger.log_spike(fps, frame_ms, dc, prim, sc, flags)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "DevOverlayRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiThemeFactory.create_terminal_theme()
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.name = "DevMetricsPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.92
	_panel.offset_left = -460.0
	_panel.offset_right = -14.0
	_panel.offset_top = 14.0
	_panel.offset_bottom = 0.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.custom_minimum_size = Vector2(420, 0)
	_panel.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_panel_style(Color(0.22, 0.85, 0.56, 0.55), Color(0.04, 0.06, 0.09, 0.90), 1)
	)
	_root.add_child(_panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(scroll)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	scroll.add_child(col)

	var hdr_row := HBoxContainer.new()
	col.add_child(hdr_row)
	var hdr := Label.new()
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hdr.text = "DEV OP & LOG [F3 / F9]"
	UiThemeFactory.apply_label(hdr, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	hdr.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	hdr_row.add_child(hdr)

	var close_b := Button.new()
	close_b.name = "DevCloseButton"
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(28, 28)
	close_b.pressed.connect(func(): set_overlay_visible(false))
	hdr_row.add_child(close_b)

	_metrics_lbl = Label.new()
	_metrics_lbl.name = "DevMetricsText"
	_metrics_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_metrics_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_metrics_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	col.add_child(_metrics_lbl)

	var sep1 := HSeparator.new()
	col.add_child(sep1)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	col.add_child(preset_row)
	for pr in ["low", "medium", "high", "ultra"]:
		var pb := Button.new()
		pb.text = pr.to_upper()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.pressed.connect(
			func():
				GameState.apply_graphics_preset(pr)
				GameState.save_settings()
				PerfLogger.log_event("DEV_OP", "Preset -> %s" % pr)
				refresh_metrics()
		)
		preset_row.add_child(pb)

	var turbo_b := Button.new()
	turbo_b.name = "DevTurbo60Button"
	turbo_b.text = "TURBO 60 FPS (LOW + NO FX)"
	turbo_b.pressed.connect(
		func():
			GameState.apply_graphics_preset("low")
			GameState.vsync_enabled = false
			GameState.apply_video_settings()
			GameState.save_settings()
			PerfLogger.log_event("DEV_OP", "Turbo 60 FPS attivato")
			refresh_metrics()
	)
	col.add_child(turbo_b)

	var fx_grid := GridContainer.new()
	fx_grid.columns = 3
	fx_grid.add_theme_constant_override("h_separation", 4)
	fx_grid.add_theme_constant_override("v_separation", 4)
	col.add_child(fx_grid)
	for item in [
		{"key": "ssao_enabled", "label": "SSAO"},
		{"key": "ssil_enabled", "label": "SSIL"},
		{"key": "sdfgi_enabled", "label": "SDFGI"},
		{"key": "volumetric_fog_enabled", "label": "FOG"},
		{"key": "bloom_enabled", "label": "BLOOM"},
		{"key": "vsync_enabled", "label": "VSYNC"},
	]:
		var k: String = str(item["key"])
		var lbl: String = str(item["label"])
		var tb := Button.new()
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(
			func():
				var cur_val := bool(GameState.get(k))
				GameState.set_setting(k, not cur_val)
				PerfLogger.log_event("DEV_OP", "%s -> %s" % [k, str(not cur_val)])
				refresh_metrics()
		)
		fx_grid.add_child(tb)
		_toggle_btns[k] = {"btn": tb, "label": lbl}

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 4)
	col.add_child(scale_row)
	for sc in [0.70, 0.85, 1.0]:
		var sb := Button.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.text = "Scale %d%%" % int(roundf(sc * 100.0))
		sb.pressed.connect(
			func():
				GameState.set_setting("scaling_3d_scale", sc)
				PerfLogger.log_event("DEV_OP", "Scale 3D -> %d%%" % int(roundf(sc * 100.0)))
				refresh_metrics()
		)
		scale_row.add_child(sb)

	var snap_b := Button.new()
	snap_b.name = "DevSaveLogButton"
	snap_b.text = "SALVA LOG SNAPSHOT SU DISCO"
	snap_b.pressed.connect(
		func():
			var p := PerfLogger.dump_snapshot(get_snapshot())
			if _path_lbl != null:
				_path_lbl.text = "Log: %s" % p
			refresh_metrics()
	)
	col.add_child(snap_b)

	_path_lbl = Label.new()
	_path_lbl.text = "Log: %s" % PerfLogger.get_log_file_path()
	_path_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_path_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_path_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_CYAN)
	col.add_child(_path_lbl)

	_log_lbl = Label.new()
	_log_lbl.name = "DevLogTail"
	_log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.apply_caption(_log_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_log_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_MUTED)
	col.add_child(_log_lbl)


func _unhandled_input(event: InputEvent) -> void:
	if not _enabled_build:
		return
	var tree: SceneTree = get_tree()
	if tree != null and tree.root.has_node("DebugSuite"):
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		var is_key := (
			ke.physical_keycode == KEY_F3
			or ke.keycode == KEY_F3
			or ke.physical_keycode == KEY_F9
			or ke.keycode == KEY_F9
		)
		if ke.pressed and not ke.echo and is_key:
			toggle()
			var vp := get_viewport()
			if vp != null:
				vp.set_input_as_handled()


func _process(delta: float) -> void:
	if not _enabled_build or _panel == null or not _panel.visible:
		return
	_refresh_acc += delta
	_shadow_acc += delta
	if _refresh_acc >= 0.25:
		_refresh_acc = 0.0
		refresh_metrics()


func toggle() -> void:
	set_overlay_visible(not is_overlay_visible())


func set_overlay_visible(show: bool) -> void:
	if not _enabled_build or _panel == null:
		return
	_panel.visible = show
	set_process(show)
	if show:
		_refresh_acc = 0.0
		_shadow_acc = 1.0
		refresh_metrics()


func is_overlay_visible() -> bool:
	return _enabled_build and _panel != null and _panel.visible


func refresh_metrics() -> void:
	if not _enabled_build:
		return
	var fps := int(Performance.get_monitor(Performance.TIME_FPS))
	var frame_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram_mb := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var tex_mb := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	var buf_mb := Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0
	var cur_scene := get_tree().current_scene if get_tree() != null else null
	var scene_name := "none"
	if cur_scene != null:
		scene_name = cur_scene.scene_file_path if not cur_scene.scene_file_path.is_empty() else str(cur_scene.name)

	if _shadow_acc >= 1.0:
		_shadow_acc = 0.0
		_cached_shadow_lights = RenderPipeline2026.count_active_shadow_lights(cur_scene)

	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
	var tmode := str(GameState.tonemap_mode).to_upper()
	var fx_flags := (
		"PRESET:%s (%d%%) | SSAO:%s SSIL:%s SDFGI:%s FOG:%s"
		% [
			GameState.graphics_preset.to_upper(),
			int(roundf(GameState.scaling_3d_scale * 100.0)),
			"ON" if GameState.ssao_enabled else "off",
			"ON" if GameState.ssil_enabled else "off",
			"ON" if GameState.sdfgi_enabled else "off",
			"ON" if GameState.volumetric_fog_enabled else "off",
		]
	)

	_last_snapshot = {
		"fps": fps,
		"frame_time_ms": frame_ms,
		"draw_calls": draw_calls,
		"primitives": primitives,
		"vram_mb": vram_mb,
		"tex_mb": tex_mb,
		"buf_mb": buf_mb,
		"active_scene": scene_name,
		"renderer": renderer,
		"tonemap": tmode,
		"shadow_lights": _cached_shadow_lights,
	}

	if _metrics_lbl != null:
		var fps_col := (
			UiThemeFactory.COL_ACCENT
			if fps >= 55
			else (UiThemeFactory.COL_WARN if fps >= 30 else UiThemeFactory.COL_DANGER)
		)
		_metrics_lbl.add_theme_color_override("font_color", fps_col)
		_metrics_lbl.text = (
			"FPS: %d  (%.2f ms)  |  SHADOW LIGHTS: %d\n" % [fps, frame_ms, _cached_shadow_lights]
			+ "DRAW CALLS: %d  |  PRIM: %d\n" % [draw_calls, primitives]
			+ "VRAM: %.1f MB (Tex %.1f / Buf %.1f)\n" % [vram_mb, tex_mb, buf_mb]
			+ "SCENA: %s\n" % scene_name
			+ "%s" % fx_flags
		)

	for k in _toggle_btns.keys():
		var entry: Dictionary = _toggle_btns[k]
		var btn: Button = entry["btn"] as Button
		var on := bool(GameState.get(String(k)))
		btn.text = "%s: %s" % [str(entry["label"]), "ON" if on else "off"]

	if _log_lbl != null:
		var lines := PerfLogger.get_recent_lines(6)
		_log_lbl.text = "\n".join(lines) if not lines.is_empty() else "(nessun log)"


func get_snapshot() -> Dictionary:
	if _last_snapshot.is_empty():
		refresh_metrics()
	return _last_snapshot.duplicate()
