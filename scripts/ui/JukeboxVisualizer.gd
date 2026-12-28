class_name JukeboxVisualizer
extends PanelContainer

## Live audio visualizer and real playback telemetry panel driven by AudioManager.
## Replaces the static jukebox_audio_terminal.png banner.

const BAR_COUNT: int = 24

var _track_lbl: Label
var _state_lbl: Label
var _telemetry_lbl: Label
var _canvas: _SpectrumCanvas
var _bars: PackedFloat32Array = PackedFloat32Array()
var _peaks: PackedFloat32Array = PackedFloat32Array()
var _is_active: bool = false
var _is_muted: bool = false


class _SpectrumCanvas:
	extends Control
	var bars: PackedFloat32Array = PackedFloat32Array()
	var peaks: PackedFloat32Array = PackedFloat32Array()
	var is_active: bool = false
	var is_muted: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(0, 96)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var hc := UiThemeFactory.is_high_contrast()
		var w := size.x
		var h := size.y
		if w <= 8.0 or h <= 8.0:
			return
		var bg := UiThemeFactory.COL_HC_BG if hc else Color(0.025, 0.048, 0.036, 0.96)
		draw_rect(Rect2(Vector2.ZERO, size), bg, true)

		# Subtle horizontal grid lines
		var grid_col := Color(1.0, 1.0, 1.0, 0.16) if hc else Color(0.22, 0.95, 0.35, 0.10)
		for row_i in range(1, 4):
			var gy := h * (float(row_i) / 4.0)
			draw_line(Vector2(4.0, gy), Vector2(w - 4.0, gy), grid_col, 1.0)

		var n := bars.size()
		if n <= 0:
			return
		var pad_x := 8.0
		var pad_y := 8.0
		var gap := 4.0
		var usable_w := maxf(8.0, w - pad_x * 2.0 - gap * float(n - 1))
		var bar_w := maxf(2.0, usable_w / float(n))
		var usable_h := maxf(8.0, h - pad_y * 2.0)

		for i in range(n):
			var v := clampf(bars[i], 0.0, 1.0)
			var p := clampf(peaks[i], 0.0, 1.0) if i < peaks.size() else v
			var x := pad_x + float(i) * (bar_w + gap)
			var bh := maxf(3.0, usable_h * v)
			var y := h - pad_y - bh
			var t := float(i) / maxf(1.0, float(n - 1))
			var col: Color
			if not is_active:
				col = Color(0.32, 0.36, 0.34, 0.55) if not is_muted else Color(0.62, 0.48, 0.18, 0.52)
			elif hc:
				col = UiThemeFactory.COL_HC_FOCUS if v > 0.65 else UiThemeFactory.COL_HC_TEXT
			else:
				col = UiThemeFactory.COL_ACCENT.lerp(UiThemeFactory.COL_CYAN, t)
				if v > 0.78:
					col = col.lerp(UiThemeFactory.COL_WARN, (v - 0.78) * 2.5)
			draw_rect(Rect2(Vector2(x, y), Vector2(bar_w, bh)), col, true)

			if is_active and p > 0.06:
				var py := h - pad_y - maxf(3.0, usable_h * p)
				var cap_col := Color.WHITE if hc else UiThemeFactory.COL_WARN
				draw_rect(Rect2(Vector2(x, py - 2.0), Vector2(bar_w, 2.0)), cap_col, true)

		var rim := UiThemeFactory.COL_HC_BORDER if hc else Color(0.36, 0.90, 0.36, 0.42)
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1.0, 1.0)), rim, false, 1.5 if hc else 1.0)


func _init() -> void:
	name = "JukeboxTerminalBanner"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	theme_type_variation = &"DarkGlassPanel"
	_bars.resize(BAR_COUNT)
	_peaks.resize(BAR_COUNT)
	_build_ui()


func _ready() -> void:
	if has_node("/root/AudioManager"):
		if not AudioManager.music_track_changed.is_connected(_on_music_track_changed):
			AudioManager.music_track_changed.connect(_on_music_track_changed)
		if not AudioManager.music_mute_changed.is_connected(_on_music_mute_changed):
			AudioManager.music_mute_changed.connect(_on_music_mute_changed)
	refresh_telemetry()


func _exit_tree() -> void:
	if has_node("/root/AudioManager"):
		if AudioManager.music_track_changed.is_connected(_on_music_track_changed):
			AudioManager.music_track_changed.disconnect(_on_music_track_changed)
		if AudioManager.music_mute_changed.is_connected(_on_music_mute_changed):
			AudioManager.music_mute_changed.disconnect(_on_music_mute_changed)


func _build_ui() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vb.add_child(top_row)

	_track_lbl = Label.new()
	_track_lbl.name = "JukeboxLiveTrackLabel"
	_track_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_track_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_track_lbl.theme_type_variation = &"AccentLabel"
	UiThemeFactory.apply_subheading(_track_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	top_row.add_child(_track_lbl)

	_state_lbl = Label.new()
	_state_lbl.name = "JukeboxLiveStateLabel"
	_state_lbl.theme_type_variation = &"BadgeLabel"
	UiThemeFactory.apply_caption(_state_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	top_row.add_child(_state_lbl)

	_canvas = _SpectrumCanvas.new()
	_canvas.name = "JukeboxSpectrumCanvas"
	_canvas.bars = _bars
	_canvas.peaks = _peaks
	vb.add_child(_canvas)

	_telemetry_lbl = Label.new()
	_telemetry_lbl.name = "JukeboxTelemetryLabel"
	_telemetry_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_telemetry_lbl.theme_type_variation = &"MutedLabel"
	UiThemeFactory.apply_caption(_telemetry_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	vb.add_child(_telemetry_lbl)


func _on_music_track_changed(_track_id: String, _is_playing: bool) -> void:
	if not is_inside_tree():
		return
	refresh_telemetry()


func _on_music_mute_changed(_muted: bool) -> void:
	if not is_inside_tree():
		return
	refresh_telemetry()


func refresh_telemetry() -> void:
	var has_am: bool = is_inside_tree() and has_node("/root/AudioManager")
	var tel: Dictionary = AudioManager.get_music_telemetry() if has_am else {}
	var track_title: String = str(tel.get("track_title", ""))
	_is_active = bool(tel.get("is_playing", false))
	_is_muted = bool(tel.get("is_muted", false))
	var sr: int = int(tel.get("sample_rate", AudioManager.SAMPLE_RATE if has_am else 22050))
	var ch: int = int(tel.get("channels", 1))
	var bits: int = int(tel.get("bit_depth", 16))
	var dur: float = float(tel.get("duration_sec", 0.0))
	var pos: float = float(tel.get("playback_pos_sec", 0.0))
	var bus_name: String = str(tel.get("bus_name", "BGM"))
	var peak_db: float = float(tel.get("peak_db", -80.0))

	if _track_lbl != null:
		_track_lbl.text = "AUDIO TERMINAL // %s" % (track_title if not track_title.is_empty() else "STANDBY")
		_track_lbl.theme_type_variation = (
			&"AccentLabel" if _is_active else (&"WarnLabel" if _is_muted else &"MutedLabel")
		)

	if _state_lbl != null:
		if _is_active:
			_state_lbl.text = "● LIVE"
			_state_lbl.theme_type_variation = &"AccentLabel"
		elif _is_muted:
			_state_lbl.text = "◐ MUTED"
			_state_lbl.theme_type_variation = &"WarnLabel"
		else:
			_state_lbl.text = "■ STOPPED"
			_state_lbl.theme_type_variation = &"MutedLabel"

	var ch_str := "STEREO" if ch >= 2 else "MONO"
	var peak_str := "%.1f dB" % peak_db if (_is_active and peak_db > -79.0) else "-- dB"
	if _telemetry_lbl != null:
		_telemetry_lbl.text = (
			"%d Hz  •  %d-BIT %s  •  DUR %.2fs  •  POS %.1fs  •  BUS %s  •  PEAK %s"
			% [sr, bits, ch_str, dur, pos, bus_name, peak_str]
		)

	if _canvas != null:
		_canvas.is_active = _is_active
		_canvas.is_muted = _is_muted
		_canvas.queue_redraw()
	set_process(_is_active or _has_residual_energy())


func _has_residual_energy() -> bool:
	for v in _bars:
		if v > 0.02:
			return true
	return false


func _process(delta: float) -> void:
	if not has_node("/root/AudioManager"):
		set_process(false)
		return
	var tel: Dictionary = AudioManager.get_music_telemetry()
	_is_active = bool(tel.get("is_playing", false))
	_is_muted = bool(tel.get("is_muted", false))

	if _is_active:
		var sampled := AudioManager.sample_music_waveform_bands(BAR_COUNT)
		for i in range(BAR_COUNT):
			var target := sampled[i] if i < sampled.size() else 0.0
			_bars[i] = lerpf(_bars[i], target, clampf(delta * 16.0, 0.0, 1.0))
			_peaks[i] = maxf(_bars[i], _peaks[i] - delta * 0.65)
	else:
		for i in range(BAR_COUNT):
			_bars[i] = maxf(0.0, _bars[i] - delta * 3.5)
			_peaks[i] = maxf(0.0, _peaks[i] - delta * 2.5)

	var sr: int = int(tel.get("sample_rate", AudioManager.SAMPLE_RATE))
	var ch: int = int(tel.get("channels", 1))
	var bits: int = int(tel.get("bit_depth", 16))
	var dur: float = float(tel.get("duration_sec", 0.0))
	var pos: float = float(tel.get("playback_pos_sec", 0.0))
	var bus_name: String = str(tel.get("bus_name", "BGM"))
	var peak_db: float = float(tel.get("peak_db", -80.0))
	var ch_str := "STEREO" if ch >= 2 else "MONO"
	var peak_str := "%.1f dB" % peak_db if (_is_active and peak_db > -79.0) else "-- dB"
	if _telemetry_lbl != null:
		_telemetry_lbl.text = (
			"%d Hz  •  %d-BIT %s  •  DUR %.2fs  •  POS %.1fs  •  BUS %s  •  PEAK %s"
			% [sr, bits, ch_str, dur, pos, bus_name, peak_str]
		)

	if _canvas != null:
		_canvas.is_active = _is_active
		_canvas.is_muted = _is_muted
		_canvas.bars = _bars
		_canvas.peaks = _peaks
		_canvas.queue_redraw()

	if not _is_active and not _has_residual_energy():
		set_process(false)


func refresh_high_contrast() -> void:
	if _canvas != null:
		_canvas.queue_redraw()
