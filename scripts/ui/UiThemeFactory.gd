class_name UiThemeFactory
extends RefCounted

const COL_BG := Color(0.068, 0.086, 0.118, 0.74)
const COL_BG_SOLID := Color(0.075, 0.096, 0.132, 0.90)
const COL_PANEL_ALT := Color(0.11, 0.135, 0.18, 0.80)
const COL_ACCENT := Color("#34d97b")
const COL_ACCENT_SOFT := Color("#2bc46e")
const COL_ACCENT_DIM := Color(1.0, 1.0, 1.0, 0.18)
const COL_DOSSIER := Color("#b8c9de")
const COL_DOSSIER_DARK := Color(0.20, 0.25, 0.34, 0.65)
const COL_TEXT := Color("#f5f8fc")
const COL_TEXT_DARK := Color("#081018")
const COL_MUTED := Color("#98a8be")
const COL_DANGER := Color("#ff3b5c")
const COL_WARN := Color("#ffbe3b")
const COL_CYAN := Color("#38b6ff")
const COL_GLASS_BG := Color(0.042, 0.056, 0.080, 0.82)
const COL_GLASS_RIM := Color(0.20, 0.85, 0.48, 0.34)
const COL_FOCUS_RING := Color("#149c5e")
const COL_FOCUS_BG := Color(0.06, 0.16, 0.13, 0.96)
const FIGHTER_PORTRAIT_PATHS: Dictionary = {
	"nastysean": "res://assets/ui/portrait_nastysean.jpg",
	"sansqlv": "res://assets/ui/portrait_sansqlv.jpg",
	"sansqlv_awakened": "res://assets/ui/portrait_sansqlv.jpg",
	"aledez": "res://assets/ui/card_aledez.jpg",
	"manuelito": "res://assets/ui/card_manuelito.jpg",
	"sonny_sawjer": "res://assets/ui/card_sonny_sawjer.jpg",
}


class CornerBracketOverlay:
	extends Control
	## iOS Liquid Glass specular top-edge sheen + subtle bottom lip (preserves class name for compatibility).
	var bracket_color: Color = Color(1.0, 1.0, 1.0, 0.22)
	var arm_length: float = 18.0
	var thickness: float = 1.2
	var inset: float = 2.0

	func _init(col: Color = Color("#34d97b"), arm: float = 16.0, thick: float = 1.2, pad: float = 2.0) -> void:
		bracket_color = col
		arm_length = arm
		thickness = thick
		inset = pad
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pad_x := clampf(arm_length, 12.0, minf(24.0, w * 0.2))
		if w <= pad_x * 2.0 + 4.0:
			return
		var rim_tint := Color(1.0, 1.0, 1.0, 0.22).lerp(
			Color(bracket_color.r, bracket_color.g, bracket_color.b, 0.28), 0.25
		)
		draw_line(Vector2(pad_x, 1.5), Vector2(w - pad_x, 1.5), rim_tint, 1.2, true)
		if h > 16.0:
			draw_line(Vector2(pad_x, h - 1.5), Vector2(w - pad_x, h - 1.5), Color(0.0, 0.0, 0.0, 0.26), 1.0, true)


class SegmentedBar:
	extends Control
	## iOS smooth rounded capsule progress bar with top specular gloss and optional dividers for stat bars.
	var segments: int = 16
	var ratio: float = 1.0:
		set(v):
			var clamped := clampf(v, 0.0, 1.0)
			if not is_equal_approx(ratio, clamped):
				ratio = clamped
				queue_redraw()
	var fill_color: Color = Color("#34d97b")
	var empty_color: Color = Color(1.0, 1.0, 1.0, 0.12)
	var border_color: Color = Color(1.0, 1.0, 1.0, 0.16)
	var gap: float = 3.0
	var _track_sb: StyleBoxFlat = null
	var _fill_sb: StyleBoxFlat = null

	func _init(seg_count: int = 16, col: Color = Color("#34d97b"), min_sz: Vector2 = Vector2(180, 14)) -> void:
		segments = maxi(4, seg_count)
		fill_color = col
		border_color = Color(1.0, 1.0, 1.0, 0.14)
		custom_minimum_size = min_sz
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ensure_styleboxes() -> void:
		if _track_sb == null:
			_track_sb = StyleBoxFlat.new()
			_track_sb.border_color = Color(1.0, 1.0, 1.0, 0.14)
			_track_sb.set_border_width_all(1)
			_track_sb.anti_aliasing = true
		if _fill_sb == null:
			_fill_sb = StyleBoxFlat.new()
			_fill_sb.anti_aliasing = true

	func _draw() -> void:
		_ensure_styleboxes()
		var r := Rect2(Vector2.ZERO, size)
		var rad := int(maxf(4.0, floorf(size.y * 0.5)))
		_track_sb.bg_color = empty_color
		_track_sb.set_corner_radius_all(rad)
		draw_style_box(_track_sb, r)

		var pad := 2.0
		var fill_w := maxf(0.0, (size.x - pad * 2.0) * ratio)
		if fill_w >= 4.0:
			var frect := Rect2(Vector2(pad, pad), Vector2(fill_w, maxf(2.0, size.y - pad * 2.0)))
			var frad := int(maxf(3.0, floorf(frect.size.y * 0.5)))
			_fill_sb.bg_color = fill_color
			_fill_sb.set_corner_radius_all(frad)
			draw_style_box(_fill_sb, frect)
			# Subtle top specular sheen
			var sheen_w := maxf(0.0, fill_w - float(frad))
			if sheen_w > 4.0:
				var sx := pad + float(frad) * 0.5
				draw_line(
					Vector2(sx, pad + 2.0), Vector2(sx + sheen_w, pad + 2.0), Color(1.0, 1.0, 1.0, 0.36), 1.5, true
				)

		if segments <= 6 and size.x > 30.0:
			var step_w := (size.x - pad * 2.0) / float(segments)
			for i in range(1, segments):
				var lx := pad + float(i) * step_w
				draw_line(Vector2(lx, pad + 1.0), Vector2(lx, size.y - pad - 1.0), Color(0.05, 0.07, 0.10, 0.45), 1.5)


static func add_corner_brackets(
	target: Control, color: Color = COL_ACCENT, arm: float = 16.0, thick: float = 1.2
) -> CornerBracketOverlay:
	var ov := CornerBracketOverlay.new(color, arm, thick, 1.0)
	target.add_child(ov)
	return ov


static func style_combo_label(lbl: Label, font_size: int = 32, color: Color = COL_DANGER) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.9))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.52))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 4)


static func style_outlined_label(lbl: Label, font_size: int, color: Color, outline: int = 4) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.85))
	lbl.add_theme_constant_override("outline_size", mini(outline, 6))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func make_dynamic_island_style(accent: Color = COL_ACCENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.028, 0.036, 0.050, 0.92)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.20).lerp(Color(accent.r, accent.g, accent.b, 0.40), 0.25)
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 22
	sb.corner_radius_top_right = 22
	sb.corner_radius_bottom_left = 22
	sb.corner_radius_bottom_right = 22
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 5)
	sb.anti_aliasing = true
	return sb


static func make_capsule_chip_style(fill_col: Color, border_col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 16
	sb.corner_radius_top_right = 16
	sb.corner_radius_bottom_left = 16
	sb.corner_radius_bottom_right = 16
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	sb.anti_aliasing = true
	return sb


static func make_status_pill(text: String, color: Color = COL_ACCENT) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := make_capsule_chip_style(Color(color.r, color.g, color.b, 0.16), Color(color.r, color.g, color.b, 0.48))
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", color.lightened(0.18))
	p.add_child(l)
	return p


static func make_dossier_tag(text: String, accent: Color = COL_DOSSIER) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := make_capsule_chip_style(Color(accent.r, accent.g, accent.b, 0.22), Color(1.0, 1.0, 1.0, 0.26))
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", COL_TEXT)
	p.add_child(l)
	return p


static func make_panel_style(
	border_color: Color = COL_ACCENT, bg_color: Color = COL_BG, border_w: int = 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	var glass_rim := border_color.lerp(Color(1.0, 1.0, 1.0, 0.26), 0.58)
	glass_rim.a = clampf(maxf(border_color.a * 0.65, 0.20), 0.16, 0.42)
	sb.border_color = glass_rim
	var bw := mini(border_w, 1) if border_w <= 2 else 1
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = 18
	sb.corner_radius_top_right = 18
	sb.corner_radius_bottom_left = 18
	sb.corner_radius_bottom_right = 18
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	sb.anti_aliasing = true
	return sb


static func make_button_style(border_color: Color, bg_color: Color, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	var rim := border_color.lerp(Color(1.0, 1.0, 1.0, 0.24), 0.50)
	rim.a = clampf(maxf(border_color.a * 0.7, 0.18), 0.14, 0.48)
	sb.border_color = rim
	var bw := maxi(1, mini(border_w, 2))
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.anti_aliasing = true
	return sb


static func make_focus_style(
	border_color: Color = COL_FOCUS_RING, bg_color: Color = COL_FOCUS_BG, border_w: int = 2, corner_radius: int = 12
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = Color(border_color.r, border_color.g, border_color.b, 1.0)
	var bw: int = maxi(2, border_w)
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = corner_radius
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_left = corner_radius
	sb.corner_radius_bottom_right = corner_radius
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.anti_aliasing = true
	return sb


static func create_terminal_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15

	var btn_normal := make_button_style(Color(1.0, 1.0, 1.0, 0.18), Color(1.0, 1.0, 1.0, 0.10), 1)
	var btn_hover := make_button_style(COL_ACCENT, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.88), 1)
	var btn_focus := make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 12)
	var btn_pressed := make_button_style(Color.WHITE, COL_ACCENT.lightened(0.22), 1)
	var btn_disabled := make_button_style(Color(1.0, 1.0, 1.0, 0.08), Color(1.0, 1.0, 1.0, 0.04), 1)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("focus", "Button", btn_focus)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_hover_color", "Button", COL_TEXT_DARK)
	theme.set_color("font_focus_color", "Button", COL_TEXT)
	theme.set_color("font_pressed_color", "Button", COL_TEXT_DARK)
	theme.set_color("font_disabled_color", "Button", Color(0.65, 0.72, 0.82, 0.45))

	theme.set_stylebox("normal", "OptionButton", btn_normal)
	theme.set_stylebox("hover", "OptionButton", btn_hover)
	theme.set_stylebox("focus", "OptionButton", btn_focus)
	theme.set_stylebox("pressed", "OptionButton", btn_pressed)
	theme.set_color("font_color", "OptionButton", COL_TEXT)
	theme.set_color("font_hover_color", "OptionButton", COL_TEXT_DARK)
	theme.set_color("font_focus_color", "OptionButton", COL_TEXT)

	var chk_focus := make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 12)
	theme.set_stylebox(
		"normal", "CheckButton", make_button_style(Color(1.0, 1.0, 1.0, 0.12), Color(1.0, 1.0, 1.0, 0.06), 1)
	)
	theme.set_stylebox(
		"hover", "CheckButton", make_button_style(Color(1.0, 1.0, 1.0, 0.24), Color(1.0, 1.0, 1.0, 0.12), 1)
	)
	theme.set_stylebox("focus", "CheckButton", chk_focus)
	theme.set_stylebox(
		"pressed",
		"CheckButton",
		make_button_style(COL_ACCENT, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.22), 1)
	)
	theme.set_color("font_color", "CheckButton", COL_TEXT)
	theme.set_color("font_focus_color", "CheckButton", COL_TEXT)

	var slider_focus := make_focus_style(COL_FOCUS_RING, Color(0.05, 0.12, 0.10, 0.92), 2, 6)
	slider_focus.content_margin_left = 4
	slider_focus.content_margin_right = 4
	slider_focus.content_margin_top = 4
	slider_focus.content_margin_bottom = 4
	slider_focus.expand_margin_left = 3
	slider_focus.expand_margin_right = 3
	slider_focus.expand_margin_top = 3
	slider_focus.expand_margin_bottom = 3
	theme.set_stylebox("focus", "HSlider", slider_focus)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_focus)

	theme.set_stylebox("panel", "PanelContainer", make_panel_style(Color(1.0, 1.0, 1.0, 0.20), COL_BG, 1))
	theme.set_color("font_color", "Label", COL_TEXT)

	var line_sb := make_button_style(Color(1.0, 1.0, 1.0, 0.20), Color(0.04, 0.06, 0.09, 0.84), 1)
	line_sb.content_margin_top = 7
	line_sb.content_margin_bottom = 7
	var line_focus := make_focus_style(COL_FOCUS_RING, Color(0.05, 0.08, 0.12, 0.96), 2, 12)
	line_focus.content_margin_top = 7
	line_focus.content_margin_bottom = 7
	theme.set_stylebox("normal", "LineEdit", line_sb)
	theme.set_stylebox("focus", "LineEdit", line_focus)
	theme.set_color("font_color", "LineEdit", COL_TEXT)

	return theme


static func make_dark_glass_panel_style(
	accent: Color = COL_ACCENT, bg: Color = COL_GLASS_BG, border_w: int = 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	var rim := accent.lerp(Color(1.0, 1.0, 1.0, 0.35), 0.25)
	rim.a = clampf(maxf(accent.a * 0.48, 0.28), 0.22, 0.62)
	sb.border_color = rim
	var bw := maxi(1, mini(border_w, 2))
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 6)
	sb.anti_aliasing = true
	return sb


static func attach_glass_blur_backdrop(
	target: Control, tint: Color = Color(0.035, 0.048, 0.068, 0.72), blur_lod: float = 2.4
) -> ColorRect:
	var shader_path := "res://shaders/dark_glass_blur.gdshader"
	if not ResourceLoader.exists(shader_path):
		return null
	var sh := load(shader_path)
	if not (sh is Shader):
		return null
	var rect := ColorRect.new()
	rect.name = "GlassBlurBackdrop"
	rect.show_behind_parent = true
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tint_color", tint)
	mat.set_shader_parameter("blur_lod", blur_lod)
	rect.material = mat
	target.add_child(rect)
	target.move_child(rect, 0)
	return rect


static func make_portrait_badge(fighter_id: String, accent: Color, sz: Vector2 = Vector2(54, 54)) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = sz
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.10, 0.92)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	sb.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", sb)

	var tex_path := str(FIGHTER_PORTRAIT_PATHS.get(fighter_id, ""))
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		var tr := TextureRect.new()
		tr.texture = load(tex_path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = sz - Vector2(4, 4)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tr)
	else:
		var lbl := Label.new()
		var clean := fighter_id.strip_edges().to_upper()
		lbl.text = clean.substr(0, mini(2, clean.length())) if not clean.is_empty() else "??"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", accent.lightened(0.25))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(lbl)
	return frame
