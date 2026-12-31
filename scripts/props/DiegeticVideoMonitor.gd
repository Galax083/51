class_name DiegeticVideoMonitor
extends Node3D

## Monitor video diegetico Dark Glass Industrial (Alpha 0.6.3).
## Riproduce un file .ogv in loop dentro un SubViewport dedicato (640x360)
## proiettato su una mesh QuadMesh unshaded tramite ViewportTexture.
## Se il file video non esiste o fallisce il caricamento, attiva senza alcun
## errore né warning un fallback procedurale Dark Glass con scanline animate.

signal caption_updated(monitor_title: String, caption_text: String, world_pos: Vector3)
signal pause_state_changed(is_paused: bool)

const SCENE_PATH: String = "res://scenes/props/DiegeticVideoMonitor.tscn"
const VIEWPORT_SIZE: Vector2i = Vector2i(640, 360)
const CAPTION_POLL_INTERVAL: float = 0.5
const CAPTION_REEMIT_COOLDOWN: float = 4.5
const CAPTION_VIEW_MAX_DIST: float = 20.0
const SCANLINE_PRIMARY_HEIGHT: float = 42.0
const SCANLINE_SECONDARY_HEIGHT: float = 14.0
const SCANLINE_TERTIARY_HEIGHT: float = 3.0
const BEZEL_PAD_X: float = 0.14
const BEZEL_PAD_Y: float = 0.14
const BEZEL_DEPTH: float = 0.10
const SCREEN_Z_OFFSET: float = 0.058
const FALLBACK_BG_COLOR: Color = Color("#060A0E")
const FALLBACK_SUBTITLE: String = "SIGNAL STANDBY // NO FEED"

@export var video_path: String = ""
@export var monitor_title: String = "SIAG // FEED"
@export var caption_text: String = ""
@export var caption_enabled: bool = true
@export var screen_size: Vector2 = Vector2(1.92, 1.08)
@export var accent_color: Color = Color(0.18, 0.78, 0.92, 1.0)

var _sub_viewport: SubViewport = null
var _bezel_mesh: MeshInstance3D = null
var _screen_mesh: MeshInstance3D = null
var _screen_material: StandardMaterial3D = null
var _video_player: VideoStreamPlayer = null
var _fallback_root: Control = null
var _scanline_primary: ColorRect = null
var _scanline_secondary: ColorRect = null
var _scanline_tertiary: ColorRect = null
var _signal_fill: ColorRect = null
var _status_label: Label = null
var _rec_dot: ColorRect = null
var _caption_bar: PanelContainer = null
var _caption_label: Label = null

var _is_using_fallback: bool = false
var _anim_time: float = 0.0
var _monitor_active: bool = true
var _is_paused: bool = false
var _caption_poll_acc: float = 0.0
var _caption_cooldown_acc: float = 0.0


static func mount(
	parent: Node,
	node_name: String,
	feed_video_path: String,
	title: String,
	size: Vector2,
	accent: Color,
	pos: Vector3,
	rot: Vector3 = Vector3.ZERO,
	caption: String = "",
	enable_caption: bool = true
) -> DiegeticVideoMonitor:
	if parent == null or not is_instance_valid(parent):
		return null
	if not ResourceLoader.exists(SCENE_PATH):
		return null
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var monitor_node: Node = packed.instantiate()
	var monitor: DiegeticVideoMonitor = monitor_node as DiegeticVideoMonitor
	if monitor == null:
		if monitor_node != null:
			monitor_node.queue_free()
		return null
	monitor.name = node_name
	monitor.video_path = feed_video_path
	monitor.monitor_title = title
	monitor.caption_text = caption
	monitor.caption_enabled = enable_caption
	monitor.screen_size = size
	monitor.accent_color = accent
	monitor.position = pos
	monitor.rotation = rot
	parent.add_child(monitor)
	return monitor


func _ready() -> void:
	_ensure_structure()
	_configure_media_feed()
	_ensure_caption_bar()
	if not visibility_changed.is_connected(_sync_viewport_update_mode):
		visibility_changed.connect(_sync_viewport_update_mode)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", _on_settings_changed):
			gs.connect("settings_changed", _on_settings_changed)
	_sync_caption_visibility()
	_sync_viewport_update_mode()


func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", _on_settings_changed):
			gs.disconnect("settings_changed", _on_settings_changed)


func _is_reduce_motion_enabled() -> bool:
	return has_node("/root/GameState") and bool(get_node("/root/GameState").get("reduce_motion_enabled"))


func _on_settings_changed() -> void:
	_sync_caption_visibility()
	_sync_viewport_update_mode()


func set_monitor_active(active: bool) -> void:
	_monitor_active = active
	_sync_viewport_update_mode()


func is_feed_paused() -> bool:
	return _is_paused


func set_paused(paused: bool) -> void:
	if _is_paused == paused:
		return
	_is_paused = paused
	if _video_player != null and is_instance_valid(_video_player):
		_video_player.paused = _is_paused or _is_reduce_motion_enabled()
	_sync_viewport_update_mode()
	pause_state_changed.emit(_is_paused)


func toggle_paused() -> bool:
	set_paused(not _is_paused)
	return _is_paused


func _sync_viewport_update_mode() -> void:
	var live: bool = _monitor_active and is_visible_in_tree()
	var reduce_motion: bool = _is_reduce_motion_enabled()
	var anim_live: bool = live and not _is_paused
	var need_caption_poll: bool = anim_live and caption_enabled and not caption_text.strip_edges().is_empty()
	set_process((anim_live and _is_using_fallback and not reduce_motion) or need_caption_poll)
	if _video_player != null and is_instance_valid(_video_player):
		if _is_paused or reduce_motion or not live:
			_video_player.paused = true
		else:
			_video_player.paused = false
			if not _video_player.is_playing():
				_video_player.play()
	if _is_using_fallback and reduce_motion:
		_apply_static_fallback_frame()
	if _sub_viewport != null and is_instance_valid(_sub_viewport):
		if not live:
			_sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		elif reduce_motion or _is_paused:
			_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		else:
			_sub_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func _apply_static_fallback_frame() -> void:
	if _signal_fill != null:
		_signal_fill.scale.x = 0.65
		var c: Color = _signal_fill.color
		c.a = 0.90
		_signal_fill.color = c
	if _status_label != null:
		var lbl_mod: Color = _status_label.modulate
		lbl_mod.a = 0.92
		_status_label.modulate = lbl_mod
	if _rec_dot != null:
		var dot_mod: Color = _rec_dot.modulate
		dot_mod.a = 0.95
		_rec_dot.modulate = dot_mod


func _process(delta: float) -> void:
	if _is_paused:
		return
	if caption_enabled and not caption_text.strip_edges().is_empty():
		_tick_caption_overlay(delta)
	if not _is_using_fallback or _is_reduce_motion_enabled():
		return
	_anim_time += delta
	if _anim_time > 1000.0:
		_anim_time -= 1000.0

	var vp_h: float = float(VIEWPORT_SIZE.y)
	if _scanline_primary != null:
		var max_y1: float = vp_h - SCANLINE_PRIMARY_HEIGHT
		var y1: float = fposmod(_anim_time * 48.0, max_y1)
		_scanline_primary.position.y = y1
		var edge1: float = minf(y1, max_y1 - y1)
		var p_mod: Color = _scanline_primary.modulate
		p_mod.a = clampf(edge1 / 28.0, 0.0, 1.0)
		_scanline_primary.modulate = p_mod
	if _scanline_secondary != null:
		var max_y2: float = vp_h - SCANLINE_SECONDARY_HEIGHT
		var y2: float = fposmod(_anim_time * 82.0 + 180.0, max_y2)
		_scanline_secondary.position.y = y2
		var edge2: float = minf(y2, max_y2 - y2)
		var s_mod: Color = _scanline_secondary.modulate
		s_mod.a = clampf(edge2 / 20.0, 0.0, 1.0)
		_scanline_secondary.modulate = s_mod
	if _scanline_tertiary != null:
		var max_y3: float = vp_h - SCANLINE_TERTIARY_HEIGHT
		var y3: float = fposmod(_anim_time * 27.0 + 95.0, max_y3)
		_scanline_tertiary.position.y = y3
		var edge3: float = minf(y3, max_y3 - y3)
		var t_mod: Color = _scanline_tertiary.modulate
		t_mod.a = clampf(edge3 / 16.0, 0.0, 1.0)
		_scanline_tertiary.modulate = t_mod

	if _signal_fill != null:
		var wave: float = 0.5 + 0.5 * sin(_anim_time * 2.6)
		var jitter: float = 0.06 * sin(_anim_time * 11.3)
		_signal_fill.scale.x = clampf(0.18 + 0.72 * wave + jitter, 0.08, 1.0)
		var c: Color = _signal_fill.color
		c.a = 0.78 + 0.22 * wave
		_signal_fill.color = c

	if _status_label != null:
		var lbl_mod: Color = _status_label.modulate
		lbl_mod.a = 0.72 + 0.28 * (0.5 + 0.5 * sin(_anim_time * 3.1))
		_status_label.modulate = lbl_mod

	if _rec_dot != null:
		var dot_mod: Color = _rec_dot.modulate
		dot_mod.a = 0.25 if sin(_anim_time * 4.2) < 0.0 else 0.95
		_rec_dot.modulate = dot_mod


func get_video_path() -> String:
	return video_path


func get_caption_text() -> String:
	return caption_text


func is_caption_enabled() -> bool:
	return caption_enabled


func emit_caption_to_overlay(duration: float = 3.5) -> bool:
	var clean: String = caption_text.strip_edges()
	if not caption_enabled or clean.is_empty():
		return false
	var formatted: String = "[VIDEO — %s] %s" % [monitor_title, clean]
	caption_updated.emit(monitor_title, clean, global_position)
	if has_node("/root/CaptionOverlay"):
		var co: Node = get_node("/root/CaptionOverlay")
		var cue_id: String = "video_" + str(name).to_lower()
		return bool(co.call("push_caption", cue_id, formatted, "video", global_position, duration))
	return false


func _tick_caption_overlay(delta: float) -> void:
	if _caption_cooldown_acc > 0.0:
		_caption_cooldown_acc = maxf(0.0, _caption_cooldown_acc - delta)
	_caption_poll_acc += delta
	if _caption_poll_acc < CAPTION_POLL_INTERVAL:
		return
	_caption_poll_acc = 0.0
	if _caption_cooldown_acc > 0.0:
		return
	if not has_node("/root/GameState") or not bool(get_node("/root/GameState").get("captions_enabled")):
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null or not is_instance_valid(cam):
		return
	var to_mon: Vector3 = global_position - cam.global_position
	var dist: float = to_mon.length()
	if dist > CAPTION_VIEW_MAX_DIST or dist < 0.01:
		return
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	if cam_fwd.dot(to_mon / dist) >= 0.45:
		if emit_caption_to_overlay(3.8):
			_caption_cooldown_acc = CAPTION_REEMIT_COOLDOWN


func _ensure_caption_bar() -> void:
	if _sub_viewport == null or not is_instance_valid(_sub_viewport):
		return
	_caption_bar = _sub_viewport.get_node_or_null("MonitorCaptionBar") as PanelContainer
	if _caption_bar == null:
		_caption_bar = PanelContainer.new()
		_caption_bar.name = "MonitorCaptionBar"
		_caption_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption_bar.position = Vector2(18.0, float(VIEWPORT_SIZE.y) - 62.0)
		_caption_bar.size = Vector2(float(VIEWPORT_SIZE.x) - 36.0, 48.0)
		var sb := UiThemeFactory.make_accent_border_box_style(
			Color(UiThemeFactory.COL_CRT_BG.r, UiThemeFactory.COL_CRT_BG.g, UiThemeFactory.COL_CRT_BG.b, 0.92),
			accent_color,
			4,
			1,
			0
		)
		UiThemeFactory.apply_panel_style(_caption_bar, sb)
		var m := UiThemeFactory.make_margin(10, 4, 10, 4)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption_bar.add_child(m)
		_caption_label = UiThemeFactory.make_label("", "body", UiThemeFactory.COL_TEXT, 1.0)
		_caption_label.name = "MonitorCaptionLabel"
		_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		m.add_child(_caption_label)
		_sub_viewport.add_child(_caption_bar)
	if _caption_label != null and is_instance_valid(_caption_label):
		_caption_label.text = caption_text.strip_edges()


func _sync_caption_visibility() -> void:
	if _caption_bar == null or not is_instance_valid(_caption_bar):
		return
	var cc_on: bool = false
	if has_node("/root/GameState"):
		cc_on = bool(get_node("/root/GameState").get("captions_enabled"))
	var clean: String = caption_text.strip_edges()
	if _caption_label != null and is_instance_valid(_caption_label):
		_caption_label.text = clean
	_caption_bar.visible = cc_on and caption_enabled and not clean.is_empty()


func is_fallback_active() -> bool:
	return _is_using_fallback


func has_valid_viewport_texture() -> bool:
	if _sub_viewport == null or not is_instance_valid(_sub_viewport):
		return false
	var vp_tex: ViewportTexture = _sub_viewport.get_texture()
	if vp_tex == null:
		return false
	if _screen_material == null:
		return false
	return _screen_material.albedo_texture == vp_tex


func _ensure_structure() -> void:
	_sub_viewport = get_node_or_null("MonitorViewport") as SubViewport
	if _sub_viewport == null:
		_sub_viewport = SubViewport.new()
		_sub_viewport.name = "MonitorViewport"
		_sub_viewport.size = VIEWPORT_SIZE
		_sub_viewport.transparent_bg = false
		_sub_viewport.own_world_3d = false
		_sub_viewport.disable_3d = true
		_sub_viewport.handle_input_locally = false
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		add_child(_sub_viewport)
	else:
		_sub_viewport.size = VIEWPORT_SIZE
		_sub_viewport.transparent_bg = false
		_sub_viewport.own_world_3d = false
		_sub_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

	_bezel_mesh = get_node_or_null("MonitorBezel") as MeshInstance3D
	if _bezel_mesh == null:
		_bezel_mesh = MeshInstance3D.new()
		_bezel_mesh.name = "MonitorBezel"
		add_child(_bezel_mesh)

	var bezel_box := BoxMesh.new()
	bezel_box.size = Vector3(screen_size.x + BEZEL_PAD_X, screen_size.y + BEZEL_PAD_Y, BEZEL_DEPTH)
	_bezel_mesh.mesh = bezel_box
	_bezel_mesh.position = Vector3.ZERO
	_bezel_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var bezel_mat := StandardMaterial3D.new()
	bezel_mat.albedo_color = Color(0.045, 0.055, 0.072, 1.0)
	bezel_mat.metallic = 0.72
	bezel_mat.roughness = 0.34
	_bezel_mesh.material_override = bezel_mat

	var accent_strip: MeshInstance3D = get_node_or_null("MonitorAccentStrip") as MeshInstance3D
	if accent_strip == null:
		accent_strip = MeshInstance3D.new()
		accent_strip.name = "MonitorAccentStrip"
		add_child(accent_strip)

	var strip_box := BoxMesh.new()
	strip_box.size = Vector3(screen_size.x * 0.96, 0.022, 0.024)
	accent_strip.mesh = strip_box
	accent_strip.position = Vector3(0.0, -(screen_size.y * 0.5 + BEZEL_PAD_Y * 0.34), SCREEN_Z_OFFSET)
	accent_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = accent_color
	strip_mat.emission_enabled = true
	strip_mat.emission = accent_color
	strip_mat.emission_energy_multiplier = 1.4
	accent_strip.material_override = strip_mat

	_screen_mesh = get_node_or_null("MonitorScreen") as MeshInstance3D
	if _screen_mesh == null:
		_screen_mesh = MeshInstance3D.new()
		_screen_mesh.name = "MonitorScreen"
		add_child(_screen_mesh)

	var quad := QuadMesh.new()
	quad.size = screen_size
	_screen_mesh.mesh = quad
	_screen_mesh.position = Vector3(0.0, 0.0, SCREEN_Z_OFFSET)
	_screen_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var vp_tex: ViewportTexture = _sub_viewport.get_texture()
	_screen_material = StandardMaterial3D.new()
	_screen_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_screen_material.albedo_color = Color(0.92, 0.96, 1.0, 1.0)
	_screen_material.albedo_texture = vp_tex
	_screen_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_screen_mesh.material_override = _screen_material


func _configure_media_feed() -> void:
	var stream: VideoStream = _try_load_video_stream(video_path)
	if stream != null:
		_is_using_fallback = false
		_mount_video_player(stream)
	else:
		_is_using_fallback = true
		_mount_procedural_fallback()


func _try_load_video_stream(path: String) -> VideoStream:
	var trimmed: String = path.strip_edges()
	if trimmed.is_empty():
		return null
	if ResourceLoader.exists(trimmed):
		var res: Resource = load(trimmed)
		if res is VideoStream:
			return res as VideoStream
	if FileAccess.file_exists(trimmed):
		var theora := VideoStreamTheora.new()
		theora.file = trimmed
		return theora
	return null


func _mount_video_player(stream: VideoStream) -> void:
	if _sub_viewport == null:
		return
	_clear_fallback_nodes()

	_video_player = VideoStreamPlayer.new()
	_video_player.name = "VideoFeedPlayer"
	_video_player.stream = stream
	_video_player.loop = true
	_video_player.autoplay = true
	_video_player.expand = true
	_video_player.volume_db = -80.0
	_video_player.paused = _is_paused or _is_reduce_motion_enabled()
	_video_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sub_viewport.add_child(_video_player)


func _mount_procedural_fallback() -> void:
	if _sub_viewport == null:
		return
	_clear_video_node()

	_fallback_root = Control.new()
	_fallback_root.name = "DarkGlassFallback"
	_fallback_root.clip_contents = true
	_fallback_root.position = Vector2.ZERO
	_fallback_root.size = Vector2(float(VIEWPORT_SIZE.x), float(VIEWPORT_SIZE.y))
	_fallback_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sub_viewport.add_child(_fallback_root)

	var bg := ColorRect.new()
	bg.name = "FallbackBg"
	bg.color = Color(FALLBACK_BG_COLOR.r, FALLBACK_BG_COLOR.g, FALLBACK_BG_COLOR.b, 1.0)
	bg.position = Vector2.ZERO
	bg.size = Vector2(float(VIEWPORT_SIZE.x), float(VIEWPORT_SIZE.y))
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fallback_root.add_child(bg)

	var grid_rect := TextureRect.new()
	grid_rect.name = "StaticScanlines"
	grid_rect.texture = _create_scanline_texture()
	grid_rect.stretch_mode = TextureRect.STRETCH_TILE
	grid_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fallback_root.add_child(grid_rect)

	var border_color := Color(accent_color.r, accent_color.g, accent_color.b, 0.78)
	_add_frame_bar(_fallback_root, "BorderTop", Vector2(12.0, 12.0), Vector2(616.0, 2.0), border_color)
	_add_frame_bar(_fallback_root, "BorderBottom", Vector2(12.0, 346.0), Vector2(616.0, 2.0), border_color)
	_add_frame_bar(_fallback_root, "BorderLeft", Vector2(12.0, 12.0), Vector2(2.0, 336.0), border_color)
	_add_frame_bar(_fallback_root, "BorderRight", Vector2(626.0, 12.0), Vector2(2.0, 336.0), border_color)

	var header_bar := ColorRect.new()
	header_bar.name = "HeaderBar"
	header_bar.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.18)
	header_bar.position = Vector2(24.0, 24.0)
	header_bar.size = Vector2(592.0, 42.0)
	_fallback_root.add_child(header_bar)

	_rec_dot = ColorRect.new()
	_rec_dot.name = "RecIndicator"
	_rec_dot.color = accent_color.lightened(0.28)
	_rec_dot.position = Vector2(40.0, 39.0)
	_rec_dot.size = Vector2(12.0, 12.0)
	_fallback_root.add_child(_rec_dot)

	var title_lbl := UiThemeFactory.make_label(monitor_title, "title", accent_color.lightened(0.35), 1.0, false)
	title_lbl.name = "MonitorTitleLabel"
	title_lbl.position = Vector2(64.0, 27.0)
	title_lbl.size = Vector2(460.0, 36.0)
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fallback_root.add_child(title_lbl)

	var ch_lbl := UiThemeFactory.make_label("CH-01", "subheading", UiThemeFactory.COL_CYAN, 1.0, false)
	ch_lbl.name = "ChannelTagLabel"
	ch_lbl.position = Vector2(510.0, 27.0)
	ch_lbl.size = Vector2(92.0, 36.0)
	ch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ch_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fallback_root.add_child(ch_lbl)

	_status_label = UiThemeFactory.make_label(FALLBACK_SUBTITLE, "28", UiThemeFactory.COL_TEXT, 1.0, false)
	_status_label.name = "StandbyLabel"
	_status_label.position = Vector2(36.0, 146.0)
	_status_label.size = Vector2(568.0, 52.0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fallback_root.add_child(_status_label)

	var signal_track := ColorRect.new()
	signal_track.name = "SignalTrack"
	signal_track.color = Color(0.06, 0.12, 0.16, 1.0)
	signal_track.position = Vector2(110.0, 224.0)
	signal_track.size = Vector2(420.0, 16.0)
	_fallback_root.add_child(signal_track)

	_signal_fill = ColorRect.new()
	_signal_fill.name = "SignalFill"
	var fill_col: Color = accent_color.lightened(0.18)
	fill_col.a = 1.0
	_signal_fill.color = fill_col
	_signal_fill.position = Vector2(112.0, 226.0)
	_signal_fill.size = Vector2(416.0, 12.0)
	_signal_fill.pivot_offset = Vector2.ZERO
	_fallback_root.add_child(_signal_fill)

	var foot_lbl := UiThemeFactory.make_label(
		"DARK GLASS MONITOR // LINK READY", "label", UiThemeFactory.COL_MUTED, 1.0, false
	)
	foot_lbl.name = "FooterLabel"
	foot_lbl.position = Vector2(36.0, 294.0)
	foot_lbl.size = Vector2(568.0, 28.0)
	foot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fallback_root.add_child(foot_lbl)

	# Animated horizontal scanline sweeps (moved in _process without allocations)
	_scanline_primary = ColorRect.new()
	_scanline_primary.name = "ScanlineSweepPrimary"
	_scanline_primary.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.08)
	_scanline_primary.position = Vector2(0.0, 0.0)
	_scanline_primary.size = Vector2(float(VIEWPORT_SIZE.x), SCANLINE_PRIMARY_HEIGHT)
	_fallback_root.add_child(_scanline_primary)

	_scanline_secondary = ColorRect.new()
	_scanline_secondary.name = "ScanlineSweepSecondary"
	_scanline_secondary.color = Color(0.82, 0.92, 0.98, 0.07)
	_scanline_secondary.position = Vector2(0.0, 120.0)
	_scanline_secondary.size = Vector2(float(VIEWPORT_SIZE.x), SCANLINE_SECONDARY_HEIGHT)
	_fallback_root.add_child(_scanline_secondary)

	_scanline_tertiary = ColorRect.new()
	_scanline_tertiary.name = "ScanlineSweepTertiary"
	_scanline_tertiary.color = Color(accent_color.r, accent_color.g, accent_color.b, 0.16)
	_scanline_tertiary.position = Vector2(0.0, 240.0)
	_scanline_tertiary.size = Vector2(float(VIEWPORT_SIZE.x), SCANLINE_TERTIARY_HEIGHT)
	_fallback_root.add_child(_scanline_tertiary)


func _create_scanline_texture() -> ImageTexture:
	var img := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	for y: int in range(4):
		var alpha: float = 0.22 if y == 0 else (0.08 if y == 2 else 0.0)
		var col := Color(0.0, 0.0, 0.0, alpha)
		for x: int in range(4):
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _add_frame_bar(parent: Control, node_name: String, pos: Vector2, bar_size: Vector2, col: Color) -> void:
	var bar := ColorRect.new()
	bar.name = node_name
	bar.color = col
	bar.position = pos
	bar.size = bar_size
	parent.add_child(bar)


func _clear_video_node() -> void:
	if _video_player != null and is_instance_valid(_video_player):
		_video_player.queue_free()
	_video_player = null


func _clear_fallback_nodes() -> void:
	if _fallback_root != null and is_instance_valid(_fallback_root):
		_fallback_root.queue_free()
	_fallback_root = null
	_scanline_primary = null
	_scanline_secondary = null
	_scanline_tertiary = null
	_signal_fill = null
	_status_label = null
	_rec_dot = null
