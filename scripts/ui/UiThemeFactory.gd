class_name UiThemeFactory
extends RefCounted


const COL_BG := Color(0.045, 0.060, 0.088, 0.94)
const COL_BG_SOLID := Color(0.050, 0.068, 0.096, 0.98)
const COL_PANEL_ALT := Color(0.075, 0.096, 0.132, 0.95)
const COL_ACCENT := Color("#34d97b")
const COL_ACCENT_SOFT := Color("#2bc46e")
const COL_ACCENT_DIM := Color(0.56, 0.67, 0.78, 0.72)
const COL_DOSSIER := Color("#b8c9de")
const COL_DOSSIER_DARK := Color(0.11, 0.14, 0.20, 0.94)
const COL_TEXT := Color("#f5f8fc")
const COL_TEXT_DARK := Color("#081018")
const COL_MUTED := Color("#a8b8ce")
const COL_DANGER := Color("#ff5c77")
const COL_WARN := Color("#ffbe3b")
const COL_CYAN := Color("#4cc4ff")
const COL_GLASS_BG := Color(0.035, 0.048, 0.070, 0.94)
const COL_GLASS_RIM := Color(0.204, 0.851, 0.482, 0.78)
const COL_FOCUS_RING := Color("#149c5e")
const COL_FOCUS_BG := Color(0.06, 0.16, 0.13, 0.96)

const COL_BORDER_NEUTRAL := Color(0.54, 0.65, 0.77, 1.0)
const COL_HC_BG := Color(0.02, 0.025, 0.035, 1.0)
const COL_HC_PANEL := Color(0.035, 0.042, 0.058, 1.0)
const COL_HC_TEXT := Color("#ffffff")
const COL_HC_BORDER := Color("#ffffff")
const COL_HC_FOCUS := Color("#ffdf40")

const MIN_FONT_SIZE: int = 14
const FONT_CAPTION: int = 14
const FONT_LABEL: int = 14
const FONT_BODY: int = 15
const FONT_SUBHEADING: int = 16
const FONT_HEADING: int = 18
const FONT_TITLE: int = 22
const HUD_MAX_TEXT_SCALE: float = 1.5
const MAX_TEXT_SCALE: float = 2.0

static func get_text_scale(max_scale: float = MAX_TEXT_SCALE) -> float:
	var raw_scale: float = 1.0
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var gs := (ml as SceneTree).root.get_node_or_null("GameState")
		if gs != null:
			var val: Variant = gs.get("ui_text_scale")
			if val != null:
				raw_scale = float(val)
	var upper: float = maxf(1.0, max_scale)
	return clampf(raw_scale, 1.0, upper)

static func scaled_font_size(base_px: int, max_scale: float = MAX_TEXT_SCALE) -> int:
	var safe_base: int = maxi(MIN_FONT_SIZE, base_px)
	return maxi(MIN_FONT_SIZE, int(roundf(float(safe_base) * get_text_scale(max_scale))))

static func apply_font_size(ctrl: Control, base_px: int, max_scale: float = MAX_TEXT_SCALE) -> void:
	if ctrl == null:
		return
	var safe_base: int = maxi(MIN_FONT_SIZE, base_px)
	var safe_max: float = maxf(1.0, max_scale)
	ctrl.set_meta("ui_typo_base_px", safe_base)
	ctrl.set_meta("ui_typo_max_scale", safe_max)
	ctrl.add_theme_font_size_override("font_size", scaled_font_size(safe_base, safe_max))

static func apply_caption(ctrl: Control, max_scale: float = MAX_TEXT_SCALE) -> void:
	apply_font_size(ctrl, FONT_CAPTION, max_scale)

static func apply_label(ctrl: Control, max_scale: float = MAX_TEXT_SCALE) -> void:
	apply_font_size(ctrl, FONT_LABEL, max_scale)

static func apply_body(ctrl: Control, max_scale: float = MAX_TEXT_SCALE) -> void:
	apply_font_size(ctrl, FONT_BODY, max_scale)

static func apply_subheading(ctrl: Control, max_scale: float = MAX_TEXT_SCALE) -> void:
	apply_font_size(ctrl, FONT_SUBHEADING, max_scale)

static func apply_heading(ctrl: Control, max_scale: float = MAX_TEXT_SCALE) -> void:
	apply_font_size(ctrl, FONT_HEADING, max_scale)

static func apply_title(ctrl: Control, max_scale: float = MAX_TEXT_SCALE) -> void:
	apply_font_size(ctrl, FONT_TITLE, max_scale)

static func refresh_node_typography(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Control and n.has_meta("ui_typo_base_px"):
			var base_px: int = int(n.get_meta("ui_typo_base_px", MIN_FONT_SIZE))
			var max_sc: float = float(n.get_meta("ui_typo_max_scale", MAX_TEXT_SCALE))
			(n as Control).add_theme_font_size_override("font_size", scaled_font_size(base_px, max_sc))
		for ch: Node in n.get_children():
			stack.append(ch)

static func is_high_contrast() -> bool:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var gs := (ml as SceneTree).root.get_node_or_null("GameState")
		if gs != null:
			return bool(gs.get("high_contrast_enabled"))
	return false

static func refresh_node_high_contrast(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	var hc := is_high_contrast()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is ColorRect and n.name == "GlassBlurBackdrop" and n.material is ShaderMaterial:
			var mat := n.material as ShaderMaterial
			var base_tint: Color = n.get_meta("hc_base_tint", Color(0.032, 0.045, 0.065, 0.94))
			var base_blur: float = float(n.get_meta("hc_base_blur", 2.4))
			if hc:
				mat.set_shader_parameter("high_contrast", 1.0)
				mat.set_shader_parameter("blur_lod", 0.0)
				mat.set_shader_parameter("scanline_strength", 0.0)
				mat.set_shader_parameter("tint_color", COL_HC_BG)
			else:
				mat.set_shader_parameter("high_contrast", 0.0)
				mat.set_shader_parameter("blur_lod", base_blur)
				mat.set_shader_parameter("scanline_strength", 0.025)
				mat.set_shader_parameter("tint_color", base_tint)
		elif n is SegmentedBar:
			(n as SegmentedBar).queue_redraw()
		if n is Control and n.has_meta("ui_typo_base_px"):
			var base_px: int = int(n.get_meta("ui_typo_base_px", MIN_FONT_SIZE))
			var max_sc: float = float(n.get_meta("ui_typo_max_scale", MAX_TEXT_SCALE))
			(n as Control).add_theme_font_size_override("font_size", scaled_font_size(base_px, max_sc))
		for ch in n.get_children():
			stack.append(ch)

static func set_accessible_label(ctrl: Control, accessible_name: String, accessible_description: String = "", tooltip: String = "") -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if not accessible_name.is_empty():
		ctrl.accessibility_name = accessible_name
	if not accessible_description.is_empty():
		ctrl.accessibility_description = accessible_description
	if not tooltip.is_empty():
		ctrl.tooltip_text = tooltip

static func set_accessibility_live(ctrl: Control, live_mode: AccessibilityServer.AccessibilityLiveMode = AccessibilityServer.LIVE_POLITE) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.accessibility_live = live_mode

static func link_labeled_by(ctrl: Control, label_nodes: Array) -> void:
	_apply_node_relation(ctrl, label_nodes, true)

static func link_described_by(ctrl: Control, description_nodes: Array) -> void:
	_apply_node_relation(ctrl, description_nodes, false)

static func _apply_node_relation(ctrl: Control, targets: Array, is_labeled_by: bool) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var valid_targets: Array[Control] = []
	var pending_node: Node = null
	if not ctrl.is_inside_tree():
		pending_node = ctrl
	for item: Variant in targets:
		if item is Control and is_instance_valid(item):
			var target_ctrl: Control = item as Control
			valid_targets.append(target_ctrl)
			if pending_node == null and not target_ctrl.is_inside_tree():
				pending_node = target_ctrl
	if valid_targets.is_empty():
		return
	if pending_node != null:
		pending_node.tree_entered.connect(
			func() -> void:
				_apply_node_relation.call_deferred(ctrl, valid_targets, is_labeled_by),
			CONNECT_ONE_SHOT
		)
		return
	var tree: SceneTree = ctrl.get_tree()
	var paths: Array[NodePath] = []
	for target_ctrl: Control in valid_targets:
		if is_instance_valid(target_ctrl) and target_ctrl.is_inside_tree() and target_ctrl.get_tree() == tree:
			var rel_path: NodePath = ctrl.get_path_to(target_ctrl)
			if not rel_path.is_empty():
				paths.append(rel_path)
	if is_labeled_by:
		ctrl.accessibility_labeled_by_nodes = paths
	else:
		ctrl.accessibility_described_by_nodes = paths

static func apply_toggle_button_state(
	btn: Button,
	is_selected: bool,
	active_style: StyleBox = null,
	active_font_color: Variant = null,
	inactive_style: StyleBox = null,
	inactive_font_color: Variant = null
) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	btn.toggle_mode = true
	btn.set_pressed_no_signal(is_selected)
	if is_selected:
		if active_style != null:
			btn.add_theme_stylebox_override("normal", active_style)
			btn.add_theme_stylebox_override("pressed", active_style)
			btn.add_theme_stylebox_override("hover_pressed", active_style)
		else:
			btn.remove_theme_stylebox_override("normal")
			btn.remove_theme_stylebox_override("pressed")
			btn.remove_theme_stylebox_override("hover_pressed")
		if active_font_color is Color:
			var col: Color = active_font_color as Color
			btn.add_theme_color_override("font_color", col)
			btn.add_theme_color_override("font_pressed_color", col)
			btn.add_theme_color_override("font_hover_pressed_color", col)
		else:
			btn.remove_theme_color_override("font_color")
			btn.remove_theme_color_override("font_pressed_color")
			btn.remove_theme_color_override("font_hover_pressed_color")
	else:
		btn.remove_theme_stylebox_override("pressed")
		btn.remove_theme_stylebox_override("hover_pressed")
		btn.remove_theme_color_override("font_pressed_color")
		btn.remove_theme_color_override("font_hover_pressed_color")
		if inactive_style != null:
			btn.add_theme_stylebox_override("normal", inactive_style)
		else:
			btn.remove_theme_stylebox_override("normal")
		if inactive_font_color is Color:
			btn.add_theme_color_override("font_color", inactive_font_color as Color)
		else:
			btn.remove_theme_color_override("font_color")

class CornerBracketOverlay extends Control:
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
		var rim_tint := Color(1.0, 1.0, 1.0, 0.22).lerp(Color(bracket_color.r, bracket_color.g, bracket_color.b, 0.28), 0.25)
		draw_line(Vector2(pad_x, 1.5), Vector2(w - pad_x, 1.5), rim_tint, 1.2, true)
		if h > 16.0:
			draw_line(Vector2(pad_x, h - 1.5), Vector2(w - pad_x, h - 1.5), Color(0.0, 0.0, 0.0, 0.26), 1.0, true)

class SegmentedBar extends Control:
	## Smooth rounded capsule progress bar with opaque dark track, >= 3:1 border, and compliant fills.
	var segments: int = 16
	var accessible_label: String = "":
		set(v):
			if accessible_label != v:
				accessible_label = v
				_sync_accessibility()
	var accessible_value_text: String = "":
		set(v):
			if accessible_value_text != v:
				accessible_value_text = v
				_sync_accessibility()
	var ratio: float = 1.0:
		set(v):
			var clamped := clampf(v, 0.0, 1.0)
			if not is_equal_approx(ratio, clamped):
				ratio = clamped
				accessible_value_text = ""
				_sync_accessibility()
				queue_redraw()
	var fill_color: Color = Color("#34d97b")
	var empty_color: Color = Color(0.035, 0.048, 0.072, 0.98)
	var border_color: Color = Color(0.56, 0.67, 0.78, 1.0)
	var gap: float = 3.0
	var threshold_ratios: PackedFloat32Array = PackedFloat32Array():
		set(v):
			threshold_ratios = v
			queue_redraw()

	func _init(seg_count: int = 16, col: Color = Color("#34d97b"), min_sz: Vector2 = Vector2(180, 14), a11y_label: String = "") -> void:
		segments = maxi(4, seg_count)
		fill_color = Color(col.r, col.g, col.b, 1.0)
		empty_color = Color(0.035, 0.048, 0.072, 0.98)
		border_color = Color(0.56, 0.67, 0.78, 1.0)
		custom_minimum_size = min_sz
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessible_label = a11y_label
		_sync_accessibility()

	func set_accessible_value(label_text: String, value_text: String = "") -> void:
		accessible_label = label_text
		accessible_value_text = value_text
		_sync_accessibility()

	func _sync_accessibility() -> void:
		var pct: int = int(roundf(ratio * 100.0))
		var val_str: String = accessible_value_text if not accessible_value_text.is_empty() else ("%d%%" % pct)
		if not accessible_label.is_empty():
			accessibility_name = accessible_label
			accessibility_description = "%s: %s" % [accessible_label, val_str]
		else:
			accessibility_description = val_str

	var _track_sb: StyleBoxFlat = null
	var _fill_sb: StyleBoxFlat = null

	func _ensure_styleboxes() -> void:
		if _track_sb == null:
			_track_sb = StyleBoxFlat.new()
			_track_sb.border_color = border_color
			_track_sb.set_border_width_all(1)
			_track_sb.anti_aliasing = true
		if _fill_sb == null:
			_fill_sb = StyleBoxFlat.new()
			_fill_sb.anti_aliasing = true

	func _draw() -> void:
		_ensure_styleboxes()
		var hc := UiThemeFactory.is_high_contrast()
		var r := Rect2(Vector2.ZERO, size)
		var rad := int(maxf(4.0, floorf(size.y * 0.5)))
		_track_sb.bg_color = UiThemeFactory.COL_HC_BG if hc else empty_color
		_track_sb.border_color = UiThemeFactory.COL_HC_BORDER if hc else border_color
		_track_sb.set_border_width_all(2 if hc else 1)
		_track_sb.set_corner_radius_all(rad)
		draw_style_box(_track_sb, r)

		var pad := 2.0
		var fill_w := maxf(0.0, (size.x - pad * 2.0) * ratio)
		if fill_w >= 4.0:
			var frect := Rect2(Vector2(pad, pad), Vector2(fill_w, maxf(2.0, size.y - pad * 2.0)))
			var frad := int(maxf(3.0, floorf(frect.size.y * 0.5)))
			var safe_fill := Color(fill_color.r, fill_color.g, fill_color.b, 1.0)
			if hc:
				safe_fill = safe_fill.lightened(0.14)
			_fill_sb.bg_color = safe_fill
			_fill_sb.set_corner_radius_all(frad)
			draw_style_box(_fill_sb, frect)
			# Subtle top specular sheen (disabled in High Contrast for crisp edges)
			if not hc:
				var sheen_w := maxf(0.0, fill_w - float(frad))
				if sheen_w > 4.0:
					var sx := pad + float(frad) * 0.5
					draw_line(Vector2(sx, pad + 2.0), Vector2(sx + sheen_w, pad + 2.0), Color(1.0, 1.0, 1.0, 0.36), 1.5, true)

		if segments <= 6 and size.x > 30.0:
			var step_w := (size.x - pad * 2.0) / float(segments)
			var div_col := Color(0.02, 0.025, 0.035, 0.95) if hc else Color(0.03, 0.04, 0.06, 0.72)
			for i in range(1, segments):
				var lx := pad + float(i) * step_w
				draw_line(Vector2(lx, pad + 1.0), Vector2(lx, size.y - pad - 1.0), div_col, 1.5)

		if not threshold_ratios.is_empty() and size.x > 24.0:
			var inner_w: float = size.x - pad * 2.0
			for tr: float in threshold_ratios:
				var clamped_tr: float = clampf(tr, 0.02, 0.98)
				var tx: float = pad + inner_w * clamped_tr
				var reached: bool = ratio >= clamped_tr
				var tick_col: Color = Color(1.0, 1.0, 1.0, 0.96) if hc else (Color(1.0, 0.96, 0.78, 0.92) if reached else Color(0.75, 0.88, 1.0, 0.65))
				draw_line(Vector2(tx, 1.0), Vector2(tx, size.y - 1.0), tick_col, 1.8, true)

static func add_corner_brackets(target: Control, color: Color = COL_ACCENT, arm: float = 16.0, thick: float = 1.2) -> CornerBracketOverlay:
	var ov := CornerBracketOverlay.new(color, arm, thick, 1.0)
	target.add_child(ov)
	return ov

static func style_combo_label(lbl: Label, font_size: int = 32, color: Color = COL_DANGER, max_scale: float = HUD_MAX_TEXT_SCALE) -> void:
	apply_font_size(lbl, font_size, max_scale)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.9))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.52))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 4)

static func style_outlined_label(lbl: Label, font_size: int, color: Color, outline: int = 4, max_scale: float = MAX_TEXT_SCALE) -> void:
	apply_font_size(lbl, font_size, max_scale)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.07, 0.85))
	lbl.add_theme_constant_override("outline_size", mini(outline, 6))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)

static func make_dynamic_island_style(accent: Color = COL_ACCENT) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_HC_BG if hc else Color(0.028, 0.038, 0.056, 0.96)
	sb.border_color = COL_HC_BORDER if hc else Color(accent.r, accent.g, accent.b, 0.84)
	var bw := 2 if hc else 1
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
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
	var hc := is_high_contrast()
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_BG
		sb.border_color = COL_HC_BORDER
	else:
		sb.bg_color = Color(fill_col.r, fill_col.g, fill_col.b, maxf(fill_col.a, 0.92)) if fill_col.get_luminance() < 0.25 else fill_col
		sb.border_color = Color(border_col.r, border_col.g, border_col.b, maxf(border_col.a, 0.78))
	var bw := 2 if hc else 1
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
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
	var hc := is_high_contrast()
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var chip_bg := COL_HC_BG if hc else Color(0.045, 0.062, 0.090, 0.96).lerp(Color(color.r, color.g, color.b, 0.96), 0.14)
	var chip_border := COL_HC_BORDER if hc else Color(color.r, color.g, color.b, 0.90)
	var sb := make_capsule_chip_style(chip_bg, chip_border)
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
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	apply_caption(l, HUD_MAX_TEXT_SCALE)
	l.add_theme_color_override("font_color", COL_HC_TEXT if hc else color.lightened(0.24))
	p.add_child(l)
	return p

static func make_dossier_tag(text: String, accent: Color = COL_DOSSIER) -> PanelContainer:
	var hc := is_high_contrast()
	var p := PanelContainer.new()
	var chip_bg := COL_HC_BG if hc else Color(0.045, 0.062, 0.090, 0.96).lerp(Color(accent.r, accent.g, accent.b, 0.96), 0.14)
	var chip_border := COL_HC_BORDER if hc else Color(accent.r, accent.g, accent.b, 0.84)
	var sb := make_capsule_chip_style(chip_bg, chip_border)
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
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	apply_caption(l)
	l.add_theme_color_override("font_color", COL_HC_TEXT if hc else COL_TEXT)
	p.add_child(l)
	return p

static func make_panel_style(border_color: Color = COL_ACCENT, bg_color: Color = COL_BG, border_w: int = 1) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_BG
		sb.border_color = COL_HC_BORDER
	else:
		sb.bg_color = Color(bg_color.r, bg_color.g, bg_color.b, maxf(bg_color.a, 0.92))
		var glass_rim := border_color.lerp(Color(0.86, 0.92, 0.98, 1.0), 0.22)
		glass_rim.a = clampf(maxf(border_color.a, 0.72), 0.72, 1.0)
		sb.border_color = glass_rim
	var bw := maxi(2, border_w) if hc else maxi(1, mini(border_w, 2))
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
	sb.shadow_size = 0 if hc else 14
	sb.shadow_offset = Vector2.ZERO if hc else Vector2(0, 6)
	sb.anti_aliasing = true
	return sb

static func make_button_style(border_color: Color, bg_color: Color, border_w: int = 1) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = Color(bg_color.r, bg_color.g, bg_color.b, 1.0) if bg_color.a >= 0.85 else COL_HC_PANEL
		sb.border_color = COL_HC_FOCUS if border_color == COL_HC_FOCUS else COL_HC_BORDER
	else:
		sb.bg_color = bg_color
		var rim := border_color.lerp(Color(0.86, 0.92, 0.98, 1.0), 0.16)
		rim.a = clampf(maxf(border_color.a, 0.76), 0.76, 1.0)
		sb.border_color = rim
	var bw := maxi(2, border_w) if hc else maxi(1, mini(border_w, 2))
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
	border_color: Color = COL_FOCUS_RING,
	bg_color: Color = COL_FOCUS_BG,
	border_w: int = 2,
	corner_radius: int = 12
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_PANEL
		sb.border_color = COL_HC_FOCUS
	else:
		sb.bg_color = Color(bg_color.r, bg_color.g, bg_color.b, maxf(bg_color.a, 0.94))
		sb.border_color = Color(border_color.r, border_color.g, border_color.b, 1.0)
	var bw: int = maxi(3, border_w) if hc else maxi(2, border_w)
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
	var hc := is_high_contrast()
	var theme := Theme.new()
	theme.default_font_size = scaled_font_size(FONT_BODY)

	var btn_normal: StyleBoxFlat
	var btn_hover: StyleBoxFlat
	var btn_focus: StyleBoxFlat
	var btn_pressed: StyleBoxFlat
	var btn_disabled: StyleBoxFlat
	var chk_normal: StyleBoxFlat
	var chk_hover: StyleBoxFlat
	var chk_focus: StyleBoxFlat
	var chk_pressed: StyleBoxFlat
	var line_normal: StyleBoxFlat
	var line_focus: StyleBoxFlat
	var panel_sb: StyleBoxFlat
	var prog_bg: StyleBoxFlat
	var prog_fill: StyleBoxFlat

	if hc:
		btn_normal = make_button_style(COL_HC_BORDER, COL_HC_PANEL, 2)
		btn_hover = make_button_style(COL_HC_FOCUS, Color("#34d97b"), 2)
		btn_focus = make_focus_style(COL_HC_FOCUS, COL_HC_PANEL, 3, 12)
		btn_pressed = make_button_style(COL_HC_BORDER, Color("#8ff5b8"), 2)
		btn_disabled = make_button_style(Color(0.68, 0.74, 0.82, 1.0), COL_HC_BG, 2)
		chk_normal = make_button_style(COL_HC_BORDER, COL_HC_PANEL, 2)
		chk_hover = make_button_style(COL_HC_FOCUS, Color(0.08, 0.11, 0.15, 1.0), 2)
		chk_focus = make_focus_style(COL_HC_FOCUS, COL_HC_PANEL, 3, 12)
		chk_pressed = make_button_style(COL_ACCENT, Color(0.05, 0.18, 0.11, 1.0), 2)
		line_normal = make_button_style(COL_HC_BORDER, COL_HC_BG, 2)
		line_focus = make_focus_style(COL_HC_FOCUS, COL_HC_BG, 3, 12)
		panel_sb = make_panel_style(COL_HC_BORDER, COL_HC_BG, 2)
	else:
		btn_normal = make_button_style(COL_BORDER_NEUTRAL, Color(0.065, 0.088, 0.125, 0.95), 1)
		btn_hover = make_button_style(Color(0.85, 1.0, 0.92, 1.0), Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.96), 1)
		btn_focus = make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 12)
		btn_pressed = make_button_style(Color.WHITE, COL_ACCENT.lightened(0.22), 2)
		btn_disabled = make_button_style(Color(0.45, 0.54, 0.66, 0.76), Color(0.045, 0.058, 0.082, 0.90), 1)
		chk_normal = make_button_style(COL_BORDER_NEUTRAL, Color(0.065, 0.088, 0.125, 0.95), 1)
		chk_hover = make_button_style(COL_ACCENT, Color(0.095, 0.130, 0.180, 0.97), 1)
		chk_focus = make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 12)
		chk_pressed = make_button_style(COL_ACCENT, Color(0.065, 0.175, 0.125, 0.97), 1)
		line_normal = make_button_style(COL_BORDER_NEUTRAL, Color(0.04, 0.058, 0.088, 0.96), 1)
		line_focus = make_focus_style(COL_FOCUS_RING, Color(0.05, 0.08, 0.12, 0.98), 2, 12)
		panel_sb = make_panel_style(COL_BORDER_NEUTRAL, COL_BG, 1)

	var text_primary := COL_HC_TEXT if hc else COL_TEXT

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("focus", "Button", btn_focus)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_color("font_color", "Button", text_primary)
	theme.set_color("font_hover_color", "Button", COL_TEXT_DARK)
	theme.set_color("font_focus_color", "Button", text_primary)
	theme.set_color("font_pressed_color", "Button", COL_TEXT_DARK)
	theme.set_color("font_disabled_color", "Button", Color(0.76, 0.82, 0.90, 0.92) if hc else Color(0.68, 0.75, 0.84, 0.88))

	theme.set_stylebox("normal", "OptionButton", btn_normal)
	theme.set_stylebox("hover", "OptionButton", btn_hover)
	theme.set_stylebox("focus", "OptionButton", btn_focus)
	theme.set_stylebox("pressed", "OptionButton", btn_pressed)
	theme.set_color("font_color", "OptionButton", text_primary)
	theme.set_color("font_hover_color", "OptionButton", COL_TEXT_DARK)
	theme.set_color("font_focus_color", "OptionButton", text_primary)
	theme.set_color("font_pressed_color", "OptionButton", COL_TEXT_DARK)

	theme.set_stylebox("normal", "CheckButton", chk_normal)
	theme.set_stylebox("hover", "CheckButton", chk_hover)
	theme.set_stylebox("focus", "CheckButton", chk_focus)
	theme.set_stylebox("pressed", "CheckButton", chk_pressed)
	theme.set_color("font_color", "CheckButton", text_primary)
	theme.set_color("font_hover_color", "CheckButton", text_primary)
	theme.set_color("font_focus_color", "CheckButton", text_primary)
	theme.set_color("font_pressed_color", "CheckButton", text_primary)

	var slider_focus := make_focus_style(COL_FOCUS_RING, Color(0.05, 0.12, 0.10, 0.95), 2, 6)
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

	theme.set_stylebox("panel", "PanelContainer", panel_sb)
	theme.set_color("font_color", "Label", text_primary)

	line_normal.content_margin_top = 7
	line_normal.content_margin_bottom = 7
	line_focus.content_margin_top = 7
	line_focus.content_margin_bottom = 7
	theme.set_stylebox("normal", "LineEdit", line_normal)
	theme.set_stylebox("focus", "LineEdit", line_focus)
	theme.set_color("font_color", "LineEdit", text_primary)

	prog_bg = StyleBoxFlat.new()
	prog_bg.bg_color = COL_HC_BG if hc else Color(0.035, 0.048, 0.072, 0.98)
	prog_bg.border_color = COL_HC_BORDER if hc else Color(0.204, 0.851, 0.482, 0.82)
	prog_bg.set_border_width_all(2 if hc else 1)
	prog_bg.set_corner_radius_all(8)
	prog_bg.anti_aliasing = true

	prog_fill = StyleBoxFlat.new()
	prog_fill.bg_color = Color(0.204, 0.851, 0.482, 1.0) if hc else Color(0.204, 0.851, 0.482, 0.98)
	prog_fill.set_corner_radius_all(8)
	prog_fill.anti_aliasing = true

	theme.set_stylebox("background", "ProgressBar", prog_bg)
	theme.set_stylebox("fill", "ProgressBar", prog_fill)
	theme.set_color("font_color", "ProgressBar", COL_TEXT_DARK)

	return theme

const FIGHTER_PORTRAIT_PATHS: Dictionary = {
	"nastysean": "res://assets/ui/portrait_nastysean.jpg",
	"sansqlv": "res://assets/ui/portrait_sansqlv.jpg",
	"sansqlv_awakened": "res://assets/ui/portrait_sansqlv.jpg",
	"aledez": "res://assets/ui/card_aledez.jpg",
	"manuelito": "res://assets/ui/card_manuelito.jpg",
	"sonny_sawjer": "res://assets/ui/card_sonny_sawjer.jpg",
}

static func make_dark_glass_panel_style(accent: Color = COL_ACCENT, bg: Color = COL_GLASS_BG, border_w: int = 1) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_BG
		sb.border_color = COL_HC_BORDER
	else:
		sb.bg_color = Color(bg.r, bg.g, bg.b, maxf(bg.a, 0.94))
		var rim := accent.lerp(Color(0.90, 0.95, 1.0, 1.0), 0.18)
		rim.a = clampf(maxf(accent.a, 0.78), 0.78, 1.0)
		sb.border_color = rim
	var bw := maxi(2, border_w) if hc else maxi(1, mini(border_w, 2))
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
	sb.shadow_size = 0 if hc else 16
	sb.shadow_offset = Vector2.ZERO if hc else Vector2(0, 6)
	sb.anti_aliasing = true
	return sb

static func attach_glass_blur_backdrop(target: Control, tint: Color = Color(0.032, 0.045, 0.065, 0.94), blur_lod: float = 2.4) -> ColorRect:
	var shader_path := "res://shaders/dark_glass_blur.gdshader"
	if not ResourceLoader.exists(shader_path):
		return null
	var sh := load(shader_path)
	if not (sh is Shader):
		return null
	var hc := is_high_contrast()
	var safe_tint := Color(tint.r, tint.g, tint.b, maxf(tint.a, 0.92))
	var rect := ColorRect.new()
	rect.name = "GlassBlurBackdrop"
	rect.show_behind_parent = true
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_meta("hc_base_tint", safe_tint)
	rect.set_meta("hc_base_blur", blur_lod)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	if hc:
		mat.set_shader_parameter("high_contrast", 1.0)
		mat.set_shader_parameter("tint_color", COL_HC_BG)
		mat.set_shader_parameter("blur_lod", 0.0)
		mat.set_shader_parameter("scanline_strength", 0.0)
	else:
		mat.set_shader_parameter("high_contrast", 0.0)
		mat.set_shader_parameter("tint_color", safe_tint)
		mat.set_shader_parameter("blur_lod", blur_lod)
		mat.set_shader_parameter("scanline_strength", 0.025)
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
		apply_heading(lbl)
		lbl.add_theme_color_override("font_color", accent.lightened(0.25))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(lbl)
	return frame
