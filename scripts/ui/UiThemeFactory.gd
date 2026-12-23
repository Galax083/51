class_name UiThemeFactory
extends RefCounted

## Stile UI moderno ad alta leggibilità (dark-glass opaco + bordi netti verde fosforo).
## Nessuna sfocatura CRT né pixelazione: grafica pulita per Steam / 1080p / 4K.

const COL_BG := Color(0.03, 0.055, 0.04, 0.88)
const COL_BG_SOLID := Color(0.035, 0.06, 0.045, 0.96)
const COL_PANEL_ALT := Color(0.06, 0.11, 0.08, 0.92)
const COL_ACCENT := Color("#39ff6d")
const COL_ACCENT_DIM := Color(0.22, 1.0, 0.43, 0.35)
const COL_TEXT := Color("#e8f8ed")
const COL_MUTED := Color("#8db39a")
const COL_DANGER := Color("#ff2b4a")
const COL_WARN := Color("#ff9d2e")

static func make_panel_style(border_color: Color = COL_ACCENT, bg_color: Color = COL_BG, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func make_button_style(border_color: Color, bg_color: Color, border_w: int = 1) -> StyleBoxFlat:
	var sb := make_panel_style(border_color, bg_color, border_w)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

static func create_terminal_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15

	var btn_normal := make_button_style(Color(0.22, 1.0, 0.43, 0.55), Color(0.04, 0.085, 0.06, 0.86), 1)
	var btn_hover := make_button_style(COL_ACCENT, Color(0.09, 0.22, 0.14, 0.94), 2)
	var btn_pressed := make_button_style(Color("#ffffff"), Color(0.18, 0.42, 0.25, 0.96), 2)
	var btn_disabled := make_button_style(Color(0.25, 0.32, 0.28, 0.35), Color(0.04, 0.06, 0.05, 0.55), 1)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_hover_color", "Button", COL_ACCENT)
	theme.set_color("font_focus_color", "Button", COL_ACCENT)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color(0.45, 0.55, 0.48, 0.7))

	theme.set_stylebox("panel", "PanelContainer", make_panel_style(COL_ACCENT_DIM, COL_BG, 2))
	theme.set_color("font_color", "Label", COL_TEXT)

	var line_sb := make_panel_style(COL_ACCENT_DIM, Color(0.02, 0.04, 0.03, 0.95), 1)
	line_sb.content_margin_top = 6
	line_sb.content_margin_bottom = 6
	theme.set_stylebox("normal", "LineEdit", line_sb)
	theme.set_stylebox("focus", "LineEdit", make_panel_style(COL_ACCENT, Color(0.03, 0.07, 0.05, 0.98), 2))
	theme.set_color("font_color", "LineEdit", COL_ACCENT)

	return theme
