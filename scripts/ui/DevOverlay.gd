class_name DevOverlay
extends CanvasLayer

## Pannello di debug F3 disattivabile (visibile solo in build debug / sviluppo).
## Zero overhead finché chiuso (set_process(false)).

var _panel: PanelContainer
var _metrics_lbl: Label
var _refresh_acc: float = 0.0
var _shadow_acc: float = 1.0
var _cached_shadow_lights: int = 0
var _last_snapshot: Dictionary = {}
var _enabled_build: bool = false

static func is_dev_build() -> bool:
	return OS.is_debug_build() or OS.has_feature("debug") or OS.has_feature("editor")

func _ready() -> void:
	name = "DevOverlay"
	layer = 120
	_enabled_build = is_dev_build()
	if not _enabled_build:
		set_process(false)
		set_process_unhandled_input(false)
		return
	_build_ui()
	_panel.visible = false
	set_process(false)
	set_process_unhandled_input(true)

func _build_ui() -> void:
	var root := Control.new()
	root.name = "DevOverlayRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.name = "DevMetricsPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -360
	_panel.offset_right = -16
	_panel.offset_top = 16
	_panel.offset_bottom = 220
	_panel.add_theme_stylebox_override(
		"panel",
		UiThemeFactory.make_panel_style(Color(0.22, 0.85, 0.56, 0.45), Color(0.04, 0.06, 0.09, 0.84), 1)
	)
	root.add_child(_panel)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	_panel.add_child(col)

	var hdr := Label.new()
	hdr.text = "DEV OVERLAY [F3]  //  ENGINE 2026"
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", UiThemeFactory.COL_ACCENT)
	col.add_child(hdr)

	_metrics_lbl = Label.new()
	_metrics_lbl.name = "DevMetricsText"
	_metrics_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_metrics_lbl.add_theme_font_size_override("font_size", 12)
	_metrics_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_TEXT)
	col.add_child(_metrics_lbl)

func _unhandled_input(event: InputEvent) -> void:
	if not _enabled_build:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.physical_keycode == KEY_F3 or ke.keycode == KEY_F3):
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
	var fx_flags := "SSAO:%s SSIL:%s SDFGI:%s FOG:%s" % [
		"ON" if GameState.ssao_enabled else "off",
		"ON" if GameState.ssil_enabled else "off",
		"ON" if GameState.sdfgi_enabled else "off",
		"ON" if GameState.volumetric_fog_enabled else "off",
	]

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
		var fps_col := UiThemeFactory.COL_ACCENT if fps >= 55 else (UiThemeFactory.COL_WARN if fps >= 30 else UiThemeFactory.COL_DANGER)
		_metrics_lbl.add_theme_color_override("font_color", fps_col)
		_metrics_lbl.text = (
			"FPS: %d  (%.2f ms)\n" % [fps, frame_ms]
			+ "DRAW CALLS: %d  |  PRIM: %d\n" % [draw_calls, primitives]
			+ "VRAM: %.1f MB (Tex %.1f / Buf %.1f)\n" % [vram_mb, tex_mb, buf_mb]
			+ "SCENA: %s\n" % scene_name
			+ "RENDER: %s  |  TM: %s\n" % [renderer, tmode]
			+ "%s\n" % fx_flags
			+ "SHADOW LIGHTS ATTIVE: %d" % _cached_shadow_lights
		)

func get_snapshot() -> Dictionary:
	if _last_snapshot.is_empty():
		refresh_metrics()
	return _last_snapshot.duplicate()
