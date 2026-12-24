class_name UiThemeFactory
extends RefCounted


const COL_BG := Color(0.024, 0.062, 0.032, 0.88)
const COL_BG_SOLID := Color(0.028, 0.072, 0.038, 0.96)
const COL_PANEL_ALT := Color(0.045, 0.115, 0.058, 0.92)
const COL_ACCENT := Color("#66ff33")
const COL_ACCENT_SOFT := Color("#42cc28")
const COL_ACCENT_DIM := Color(0.40, 1.0, 0.20, 0.42)
const COL_DOSSIER := Color("#aeb482")
const COL_DOSSIER_DARK := Color("#4f5737")
const COL_TEXT := Color("#e2ffda")
const COL_TEXT_DARK := Color("#071409")
const COL_MUTED := Color("#88c47a")
const COL_DANGER := Color("#ff2b4a")
const COL_WARN := Color("#ffc93c")
const COL_CYAN := Color("#5ce1ff")

class CornerBracketOverlay extends Control:
	var bracket_color: Color = Color("#66ff33")
	var arm_length: float = 16.0
	var thickness: float = 2.5
	var inset: float = 2.0

	func _init(col: Color = Color("#66ff33"), arm: float = 16.0, thick: float = 2.5, pad: float = 2.0) -> void:
		bracket_color = col
		arm_length = arm
		thickness = thick
		inset = pad
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var a := minf(arm_length, minf(w, h) * 0.35)
		var p := inset
		var c := bracket_color
		var t := thickness
		draw_line(Vector2(p, p), Vector2(p + a, p), c, t)
		draw_line(Vector2(p, p), Vector2(p, p + a), c, t)
		draw_line(Vector2(w - p, p), Vector2(w - p - a, p), c, t)
		draw_line(Vector2(w - p, p), Vector2(w - p, p + a), c, t)
		draw_line(Vector2(p, h - p), Vector2(p + a, h - p), c, t)
		draw_line(Vector2(p, h - p), Vector2(p, h - p - a), c, t)
		draw_line(Vector2(w - p, h - p), Vector2(w - p - a, h - p), c, t)
		draw_line(Vector2(w - p, h - p), Vector2(w - p, h - p - a), c, t)

class SegmentedBar extends Control:
	var segments: int = 16
	var ratio: float = 1.0:
		set(v):
			var clamped := clampf(v, 0.0, 1.0)
			if not is_equal_approx(ratio, clamped):
				ratio = clamped
				queue_redraw()
	var fill_color: Color = Color("#66ff33")
	var empty_color: Color = Color(0.08, 0.18, 0.09, 0.72)
	var border_color: Color = Color("#66ff33")
	var gap: float = 3.0

	func _init(seg_count: int = 16, col: Color = Color("#66ff33"), min_sz: Vector2 = Vector2(180, 18)) -> void:
		segments = maxi(4, seg_count)
		fill_color = col
		border_color = col
		custom_minimum_size = min_sz
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.02, 0.05, 0.025, 0.86), true)
		draw_rect(r, border_color, false, 1.6)
		var pad := 3.0
		var inner_w := maxf(4.0, size.x - pad * 2.0)
		var inner_h := maxf(4.0, size.y - pad * 2.0)
		var seg_w := maxf(2.0, (inner_w - gap * float(segments - 1)) / float(segments))
		var lit_count := int(ceilf(ratio * float(segments) - 0.001))
		for i in range(segments):
			var sx := pad + float(i) * (seg_w + gap)
			var sr := Rect2(Vector2(sx, pad), Vector2(seg_w, inner_h))
			if i < lit_count:
				draw_rect(sr, fill_color, true)
			else:
				draw_rect(sr, empty_color, true)

static func add_corner_brackets(target: Control, color: Color = COL_ACCENT, arm: float = 15.0, thick: float = 2.4) -> CornerBracketOverlay:
	var ov := CornerBracketOverlay.new(color, arm, thick, 1.0)
	target.add_child(ov)
	return ov

static func make_dossier_tag(text: String, accent: Color = COL_DOSSIER) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := make_panel_style(COL_DOSSIER_DARK, accent, 1)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color("#10170c"))
	p.add_child(l)
	return p

static func make_panel_style(border_color: Color = COL_ACCENT, bg_color: Color = COL_BG, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = 2
	sb.corner_radius_top_right = 2
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func make_button_style(border_color: Color, bg_color: Color, border_w: int = 1) -> StyleBoxFlat:
	var sb := make_panel_style(border_color, bg_color, border_w)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb

static func create_terminal_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15

	var btn_normal := make_button_style(COL_ACCENT_DIM, Color(0.032, 0.088, 0.044, 0.88), 1)
	var btn_hover := make_button_style(COL_ACCENT, COL_ACCENT, 2)
	var btn_pressed := make_button_style(Color.WHITE, Color("#99ff66"), 2)
	var btn_disabled := make_button_style(Color(0.24, 0.34, 0.25, 0.35), Color(0.03, 0.06, 0.035, 0.55), 1)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_color("font_color", "Button", COL_ACCENT)
	theme.set_color("font_hover_color", "Button", COL_TEXT_DARK)
	theme.set_color("font_focus_color", "Button", COL_TEXT_DARK)
	theme.set_color("font_pressed_color", "Button", COL_TEXT_DARK)
	theme.set_color("font_disabled_color", "Button", Color(0.42, 0.54, 0.43, 0.65))

	theme.set_stylebox("panel", "PanelContainer", make_panel_style(COL_ACCENT_SOFT, COL_BG, 2))
	theme.set_color("font_color", "Label", COL_TEXT)

	var line_sb := make_panel_style(COL_ACCENT_SOFT, Color(0.02, 0.05, 0.025, 0.96), 1)
	line_sb.content_margin_top = 6
	line_sb.content_margin_bottom = 6
	theme.set_stylebox("normal", "LineEdit", line_sb)
	theme.set_stylebox("focus", "LineEdit", make_panel_style(COL_ACCENT, Color(0.03, 0.08, 0.04, 0.98), 2))
	theme.set_color("font_color", "LineEdit", COL_ACCENT)

	return theme
