class_name UiThemeFactory
extends RefCounted

## Canonical UI Theme Factory — single source of truth for palette tokens,
## cached shared Theme / StyleBoxFlat resources, and semantic widget builders.
## Palette tokens match docs/VISUAL_REFERENCE_BIBLE.md (`ui_crt` and `bureau_dossier`).

# Canonical `ui_crt` palette (docs/VISUAL_REFERENCE_BIBLE.md)
const COL_CRT_BG := Color("#09140E")
const COL_CRT_PHOSPHOR_PRIMARY := Color("#39FF14")
const COL_CRT_PHOSPHOR_SOFT := Color("#5CE65C")
const COL_CRT_ACCENT_CYAN := Color("#2EC4E6")

# Canonical `bureau_dossier` palette (docs/VISUAL_REFERENCE_BIBLE.md)
const COL_DOSSIER_MANILA := Color("#D9C59A")
const COL_DOSSIER_PAPER := Color("#EFE7D3")
const COL_DOSSIER_STAMP_RED := Color("#B82525")
const COL_DOSSIER_POST_IT := Color("#F5E663")

# Semantic aliases derived from canonical `ui_crt` and `bureau_dossier` tokens
const COL_BG := Color(0.035294, 0.078431, 0.054902, 0.94)
const COL_BG_SOLID := Color(0.035294, 0.078431, 0.054902, 0.98)
const COL_PANEL_ALT := Color(0.059, 0.118, 0.086, 0.95)
const COL_ACCENT := COL_CRT_PHOSPHOR_PRIMARY
const COL_ACCENT_SOFT := COL_CRT_PHOSPHOR_SOFT
const COL_ACCENT_DIM := Color(0.361, 0.902, 0.361, 0.72)
const COL_DOSSIER := COL_DOSSIER_MANILA
const COL_DOSSIER_DARK := Color(0.125, 0.106, 0.078, 0.95)
const COL_TEXT := COL_DOSSIER_PAPER
const COL_TEXT_DARK := COL_CRT_BG
const COL_MUTED := Color("#9BB8A3")
const COL_DANGER := COL_DOSSIER_STAMP_RED
const COL_WARN := COL_DOSSIER_POST_IT
const COL_CYAN := COL_CRT_ACCENT_CYAN
const COL_GLASS_BG := Color(0.035294, 0.078431, 0.054902, 0.94)
const COL_GLASS_RIM := Color(0.224, 1.0, 0.078, 0.78)
const COL_FOCUS_RING := COL_CRT_PHOSPHOR_SOFT
const COL_FOCUS_BG := Color(0.06, 0.18, 0.11, 0.96)

const COL_BORDER_NEUTRAL := Color(0.361, 0.902, 0.361, 0.65)
const COL_HC_BG := Color(0.02, 0.025, 0.035, 1.0)
const COL_HC_PANEL := Color(0.035, 0.042, 0.058, 1.0)
const COL_HC_TEXT := Color("#ffffff")
const COL_HC_BORDER := Color("#ffffff")
const COL_HC_FOCUS := Color("#ffdf40")

const SEMANTIC_PALETTES: Dictionary = {
	"default": {
		"accent": Color("#39FF14"),
		"accent_soft": Color("#5CE65C"),
		"cyan": Color("#2EC4E6"),
		"warn": Color("#F5E663"),
		"danger": Color("#FF6B6B"),
		"danger_solid": Color("#CC2E2E"),
		"active": Color("#39FF6D"),
		"inactive": Color("#FF3044"),
		"beacon_active": Color("#66FF33"),
		"beacon_inactive": Color("#FF2B4A"),
		"plasma": Color("#D066FF"),
		"tape_idle": Color("#FF9D3B"),
		"tape_active": Color("#B466FF"),
		"muted": Color("#9FB8A8"),
	},
	"okabe_ito": {
		"accent": Color("#56B4E9"),
		"accent_soft": Color("#7CC8F2"),
		"cyan": Color("#00A8E8"),
		"warn": Color("#F0E442"),
		"danger": Color("#FF7A33"),
		"danger_solid": Color("#D55E00"),
		"active": Color("#56B4E9"),
		"inactive": Color("#E69F00"),
		"beacon_active": Color("#56B4E9"),
		"beacon_inactive": Color("#D55E00"),
		"plasma": Color("#CC79A7"),
		"tape_idle": Color("#E69F00"),
		"tape_active": Color("#56B4E9"),
		"muted": Color("#B8C7D4"),
	},
}

const OKABE_ITO_FIGHTER_ACCENTS: Dictionary = {
	"nastysean": Color("#E69F00"),
	"sansqlv": Color("#56B4E9"),
	"sansqlv_awakened": Color("#00A8E8"),
	"aledez": Color("#CC79A7"),
	"manuelito": Color("#F0E442"),
	"sonny_sawjer": Color("#FF7A33"),
	"dazz": Color("#009E73"),
}

# Flat zero-blur overlay / pause-surface palette tokens
const COL_SCRIM_DARK := Color(0.03, 0.05, 0.04, 0.72)
const COL_SCRIM_COUNTDOWN := Color(0.03, 0.05, 0.04, 0.42)
const COL_FLAT_PANEL_BG := Color(0.062, 0.090, 0.078, 0.94)
const COL_FLAT_RAIL_BG := Color(0.078, 0.110, 0.096, 0.92)
const COL_FLAT_STRIP_BG := Color(0.035, 0.058, 0.048, 0.94)
const COL_FLAT_ROW_BG := Color(0.088, 0.122, 0.106, 0.88)
const COL_FLAT_BORDER := Color(0.235, 0.294, 0.208, 0.85)
const COL_CRIMSON := Color("#cc003c")
const COL_CRIMSON_TEXT := Color("#ffb3b6")
const COL_SUBTEXT := Color("#baccb0")

# Typography scale
const MIN_FONT_SIZE: int = 14
const FONT_CAPTION: int = 14
const FONT_LABEL: int = 14
const FONT_BODY: int = 15
const FONT_SUBHEADING: int = 16
const FONT_HEADING: int = 18
const FONT_TITLE: int = 22
const HUD_MAX_TEXT_SCALE: float = 1.5
const MAX_TEXT_SCALE: float = 2.0

# Container spacing presets
const SPACE_XS: int = 4
const SPACE_SM: int = 6
const SPACE_MD: int = 10
const SPACE_LG: int = 14
const SPACE_XL: int = 20

const FIGHTER_HEAD_PORTRAIT_PATHS: Dictionary = {
	"nastysean": "res://assets/ui/portraits/head_nastysean.png",
	"sansqlv": "res://assets/ui/portraits/head_sansqlv.png",
	"sansqlv_awakened": "res://assets/ui/portraits/head_sansqlv_awakened.png",
	"aledez": "res://assets/ui/portraits/head_aledez.png",
	"manuelito": "res://assets/ui/portraits/head_manuelito.png",
	"sonny_sawjer": "res://assets/ui/portraits/head_sonny_sawjer.png",
	"dazz": "res://assets/ui/portraits/head_dazz.png",
}

const FIGHTER_PORTRAIT_HEAD_REGIONS: Dictionary = {
	"nastysean": Rect2(110.0, 70.0, 360.0, 360.0),
	"sansqlv": Rect2(202.0, 120.0, 460.0, 460.0),
	"sansqlv_awakened": Rect2(212.0, 90.0, 440.0, 440.0),
	"aledez": Rect2(212.0, 130.0, 440.0, 440.0),
	"manuelito": Rect2(212.0, 120.0, 440.0, 440.0),
	"sonny_sawjer": Rect2(212.0, 130.0, 440.0, 440.0),
	"dazz": Rect2(212.0, 120.0, 440.0, 440.0),
}

# Singleton caches (Theme + StyleBoxFlat)
static var _shared_theme: Theme = null
static var _shared_theme_key: String = ""
static var _stylebox_cache: Dictionary = {}
static var _source_texture_cache: Dictionary = {}
static var _head_portrait_cache: Dictionary = {}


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


static func apply_role(ctrl: Control, role: String, max_scale: float = MAX_TEXT_SCALE) -> void:
	if ctrl == null:
		return
	match role:
		"caption":
			apply_caption(ctrl, max_scale)
		"label":
			apply_label(ctrl, max_scale)
		"body":
			apply_body(ctrl, max_scale)
		"subheading":
			apply_subheading(ctrl, max_scale)
		"heading":
			apply_heading(ctrl, max_scale)
		"title":
			apply_title(ctrl, max_scale)
		_:
			if role.is_valid_int():
				apply_font_size(ctrl, int(role), max_scale)
			else:
				apply_body(ctrl, max_scale)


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


static func get_colorblind_palette() -> String:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var gs := (ml as SceneTree).root.get_node_or_null("GameState")
		if gs != null:
			var raw: String = str(gs.get("colorblind_palette")).strip_edges().to_lower()
			if SEMANTIC_PALETTES.has(raw):
				return raw
	return "default"


static func is_colorblind_palette_active() -> bool:
	return get_colorblind_palette() != "default"


static func resolve_semantic_color(role: String, palette_override: String = "") -> Color:
	var pal_id: String = palette_override.strip_edges().to_lower()
	if pal_id.is_empty() or not SEMANTIC_PALETTES.has(pal_id):
		pal_id = get_colorblind_palette()
	var table: Dictionary = SEMANTIC_PALETTES.get(pal_id, SEMANTIC_PALETTES["default"])
	if table.has(role):
		return table[role] as Color
	var def_table: Dictionary = SEMANTIC_PALETTES["default"]
	if def_table.has(role):
		return def_table[role] as Color
	return COL_ACCENT


static func resolve_fighter_accent(
	char_id: String, fallback: Color = COL_ACCENT, palette_override: String = ""
) -> Color:
	var pal_id: String = palette_override.strip_edges().to_lower()
	if pal_id.is_empty() or not SEMANTIC_PALETTES.has(pal_id):
		pal_id = get_colorblind_palette()
	if pal_id == "okabe_ito":
		var key: String = char_id.strip_edges().to_lower()
		if OKABE_ITO_FIGHTER_ACCENTS.has(key):
			return OKABE_ITO_FIGHTER_ACCENTS[key] as Color
		return resolve_semantic_color("accent", pal_id)
	return fallback


static func configure_world_badge_label(
	lbl: Label3D,
	text: String,
	accent_col: Color,
	max_dist: float = 38.0,
	font_px: int = 44,
	px_size: float = 0.011
) -> void:
	if lbl == null:
		return
	lbl.text = text
	lbl.modulate = accent_col.lightened(0.18)
	lbl.outline_modulate = Color("#080C12")
	lbl.outline_size = 10
	lbl.font_size = font_px
	lbl.pixel_size = px_size
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = false
	lbl.shaded = false
	lbl.visibility_range_begin = 0.0
	lbl.visibility_range_end = maxf(8.0, max_dist)
	lbl.visibility_range_end_margin = 4.0
	lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


static func refresh_node_high_contrast(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	refresh_shared_theme()
	var hc := is_high_contrast()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is ColorRect and n.name == "GlassBlurBackdrop" and n.material is ShaderMaterial:
			var mat := n.material as ShaderMaterial
			var base_tint: Color = n.get_meta("hc_base_tint", Color(COL_CRT_BG.r, COL_CRT_BG.g, COL_CRT_BG.b, 0.94))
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
		elif n is Label and n.has_meta("semantic_color_role"):
			var role: String = str(n.get_meta("semantic_color_role", ""))
			if not role.is_empty():
				var resolved := resolve_semantic_color(role)
				(n as Label).add_theme_color_override(
					"font_color",
					resolved.lightened(0.24) if hc else resolved.lightened(0.14)
				)
		elif n.has_method("refresh_high_contrast"):
			n.call("refresh_high_contrast")
		if n is Control and n.has_meta("ui_typo_base_px"):
			var base_px: int = int(n.get_meta("ui_typo_base_px", MIN_FONT_SIZE))
			var max_sc: float = float(n.get_meta("ui_typo_max_scale", MAX_TEXT_SCALE))
			(n as Control).add_theme_font_size_override("font_size", scaled_font_size(base_px, max_sc))
		for ch in n.get_children():
			stack.append(ch)

static func set_accessible_label(
	ctrl: Control, accessible_name: String, accessible_description: String = "", tooltip: String = ""
) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	if not accessible_name.is_empty():
		ctrl.accessibility_name = accessible_name
	if not accessible_description.is_empty():
		ctrl.accessibility_description = accessible_description
	if not tooltip.is_empty():
		ctrl.tooltip_text = tooltip


static func set_accessibility_live(
	ctrl: Control, live_mode: AccessibilityServer.AccessibilityLiveMode = AccessibilityServer.LIVE_POLITE
) -> void:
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
			func() -> void: _apply_node_relation.call_deferred(ctrl, valid_targets, is_labeled_by), CONNECT_ONE_SHOT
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


class CornerBracketOverlay:
	extends Control
	## CRT phosphor specular top-edge sheen + subtle bottom lip (preserves class name for compatibility).
	var bracket_color: Color = Color(1.0, 1.0, 1.0, 0.22)
	var arm_length: float = 18.0
	var thickness: float = 1.2
	var inset: float = 2.0

	func _init(col: Color = Color("#39FF14"), arm: float = 16.0, thick: float = 1.2, pad: float = 2.0) -> void:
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
	## Smooth rounded capsule progress bar with opaque dark CRT track, >= 3:1 border, and compliant fills.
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
	var fill_color: Color = Color("#39FF14"):
		set(v):
			if fill_color != v:
				fill_color = v
				queue_redraw()
	var empty_color: Color = Color(0.035294, 0.078431, 0.054902, 0.98)
	var border_color: Color = Color(0.361, 0.902, 0.361, 0.85)
	var gap: float = 3.0
	var threshold_ratios: PackedFloat32Array = PackedFloat32Array():
		set(v):
			threshold_ratios = v
			queue_redraw()
	var _track_sb: StyleBoxFlat = null
	var _fill_sb: StyleBoxFlat = null

	func _init(seg_count: int = 16, col: Color = Color("#39FF14"), min_sz: Vector2 = Vector2(180, 14), a11y_label: String = "") -> void:
		segments = maxi(4, seg_count)
		fill_color = Color(col.r, col.g, col.b, 1.0)
		empty_color = Color(0.035294, 0.078431, 0.054902, 0.98)
		border_color = Color(0.361, 0.902, 0.361, 0.85)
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
			if not hc:
				var sheen_w := maxf(0.0, fill_w - float(frad))
				if sheen_w > 4.0:
					var sx := pad + float(frad) * 0.5
					draw_line(
						Vector2(sx, pad + 2.0), Vector2(sx + sheen_w, pad + 2.0), Color(1.0, 1.0, 1.0, 0.36), 1.5, true
					)

		if segments <= 6 and size.x > 30.0:
			var step_w := (size.x - pad * 2.0) / float(segments)
			var div_col := Color(0.02, 0.025, 0.035, 0.95) if hc else Color(0.035, 0.078, 0.055, 0.78)
			for i in range(1, segments):
				var lx := pad + float(i) * step_w
				draw_line(Vector2(lx, pad + 1.0), Vector2(lx, size.y - pad - 1.0), div_col, 1.5)

		if not threshold_ratios.is_empty() and size.x > 24.0:
			var inner_w: float = size.x - pad * 2.0
			for tr: float in threshold_ratios:
				var clamped_tr: float = clampf(tr, 0.02, 0.98)
				var tx: float = pad + inner_w * clamped_tr
				var reached: bool = ratio >= clamped_tr
				var tick_col: Color = (
					Color(1.0, 1.0, 1.0, 0.96)
					if hc
					else (Color(0.96, 0.90, 0.39, 0.92) if reached else Color(0.85, 0.77, 0.60, 0.65))
				)
				draw_line(Vector2(tx, 1.0), Vector2(tx, size.y - 1.0), tick_col, 1.8, true)


static func _color_key(c: Color) -> String:
	return c.to_html(true)


static func _get_cached_stylebox(key: String) -> StyleBoxFlat:
	if _stylebox_cache.has(key):
		return _stylebox_cache[key] as StyleBoxFlat
	return null


static func _store_cached_stylebox(key: String, sb: StyleBoxFlat) -> StyleBoxFlat:
	_stylebox_cache[key] = sb
	return sb


static func clear_cache() -> void:
	_stylebox_cache.clear()
	_shared_theme_key = ""


static func add_corner_brackets(
	target: Control, color: Color = COL_ACCENT, arm: float = 16.0, thick: float = 1.2
) -> CornerBracketOverlay:
	var ov := CornerBracketOverlay.new(color, arm, thick, 1.0)
	target.add_child(ov)
	return ov


static func set_text_color(ctrl: Control, color: Color, key: String = "font_color") -> void:
	if ctrl == null:
		return
	ctrl.add_theme_color_override(key, color)


static func set_button_colors(
	btn: Button,
	normal: Color,
	hover: Color = Color(-1, -1, -1, -1),
	focus: Color = Color(-1, -1, -1, -1),
	pressed: Color = Color(-1, -1, -1, -1)
) -> void:
	if btn == null:
		return
	if normal.a >= 0.0:
		btn.add_theme_color_override("font_color", normal)
	if hover.a >= 0.0:
		btn.add_theme_color_override("font_hover_color", hover)
	if focus.a >= 0.0:
		btn.add_theme_color_override("font_focus_color", focus)
	if pressed.a >= 0.0:
		btn.add_theme_color_override("font_pressed_color", pressed)


static func get_scrim_color(countdown: bool = false) -> Color:
	if is_high_contrast():
		return Color(COL_HC_BG.r, COL_HC_BG.g, COL_HC_BG.b, 0.72 if countdown else 0.94)
	return COL_SCRIM_COUNTDOWN if countdown else COL_SCRIM_DARK


static func get_subtext_color() -> Color:
	return COL_HC_TEXT if is_high_contrast() else COL_SUBTEXT


static func get_accent_color() -> Color:
	return COL_HC_FOCUS if is_high_contrast() else COL_ACCENT


static func get_danger_text_color() -> Color:
	return COL_HC_TEXT if is_high_contrast() else COL_CRIMSON_TEXT


static func apply_label_stylebox(lbl: Label, sb: StyleBox, key: String = "normal") -> void:
	if lbl == null or sb == null:
		return
	lbl.add_theme_stylebox_override(key, sb)


static func make_flat_box_style(
	bg: Color,
	border: Color,
	bw_left: int = 1,
	bw_right: int = 1,
	bw_top: int = 1,
	bw_bottom: int = 1,
	pad_x: int = 12,
	pad_y: int = 8,
	radius: int = 3
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var key := (
		"flat|%s|%s|%s|%d|%d|%d|%d|%d|%d|%d"
		% [str(hc), _color_key(bg), _color_key(border), bw_left, bw_right, bw_top, bw_bottom, pad_x, pad_y, radius]
	)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_PANEL if bg.get_luminance() > 0.06 else COL_HC_BG
		sb.border_color = COL_HC_FOCUS if (border == COL_ACCENT or border == COL_HC_FOCUS) else COL_HC_BORDER
		sb.border_width_left = maxi(2, bw_left) if bw_left > 0 else 0
		sb.border_width_right = maxi(2, bw_right) if bw_right > 0 else 0
		sb.border_width_top = maxi(2, bw_top) if bw_top > 0 else 0
		sb.border_width_bottom = maxi(2, bw_bottom) if bw_bottom > 0 else 0
	else:
		sb.bg_color = bg
		sb.border_color = border
		sb.border_width_left = bw_left
		sb.border_width_right = bw_right
		sb.border_width_top = bw_top
		sb.border_width_bottom = bw_bottom
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func make_accent_border_box_style(
	bg: Color,
	border: Color,
	left_w: int = 4,
	other_w: int = 1,
	radius: int = 4,
	margin_h: int = 0,
	margin_v: int = 0
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var eff_other := maxi(2, other_w) if hc else other_w
	var eff_bg := COL_HC_BG if hc else bg
	var eff_border := border
	if hc and border != COL_HC_FOCUS and border != COL_WARN:
		eff_border = COL_HC_BORDER
	var key := (
		"accent_box|%s|%s|%s|%d|%d|%d|%d|%d"
		% [str(hc), _color_key(eff_bg), _color_key(eff_border), left_w, eff_other, radius, margin_h, margin_v]
	)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	sb.bg_color = eff_bg
	sb.border_color = eff_border
	sb.border_width_left = left_w
	sb.border_width_right = eff_other
	sb.border_width_top = eff_other
	sb.border_width_bottom = eff_other
	sb.set_corner_radius_all(radius)
	if margin_h > 0:
		sb.content_margin_left = margin_h
		sb.content_margin_right = margin_h
	if margin_v > 0:
		sb.content_margin_top = margin_v
		sb.content_margin_bottom = margin_v
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func make_mutable_panel_style(
	border_color: Color = COL_ACCENT,
	bg_color: Color = COL_BG_SOLID,
	border_w: int = 2,
	radius: int = 10,
	pad: int = 2
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_HC_BG if hc else bg_color
	sb.border_color = COL_HC_BORDER if hc else border_color
	sb.set_border_width_all(maxi(2, border_w) if hc else border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.anti_aliasing = true
	return sb


static func apply_flat_panel(
	panel: PanelContainer,
	variant: String = "row",
	accent: Color = COL_FLAT_BORDER,
	pad_x: int = -1,
	pad_y: int = -1
) -> PanelContainer:
	if panel == null:
		return null
	var sb: StyleBoxFlat
	match variant:
		"main":
			sb = make_flat_box_style(
				COL_FLAT_PANEL_BG, COL_FLAT_BORDER, 1, 1, 1, 1, 0 if pad_x < 0 else pad_x, 0 if pad_y < 0 else pad_y, 6
			)
		"strip_top":
			sb = make_flat_box_style(
				COL_FLAT_STRIP_BG,
				COL_FLAT_BORDER,
				0,
				0,
				0,
				1,
				18 if pad_x < 0 else pad_x,
				10 if pad_y < 0 else pad_y
			)
		"strip_bottom":
			sb = make_flat_box_style(
				COL_FLAT_STRIP_BG,
				COL_FLAT_BORDER,
				0,
				0,
				1,
				0,
				18 if pad_x < 0 else pad_x,
				9 if pad_y < 0 else pad_y
			)
		"rail":
			sb = make_flat_box_style(
				COL_FLAT_RAIL_BG,
				COL_FLAT_BORDER,
				0,
				1,
				0,
				0,
				16 if pad_x < 0 else pad_x,
				16 if pad_y < 0 else pad_y
			)
		"badge":
			sb = make_flat_box_style(
				COL_FLAT_RAIL_BG,
				accent,
				1,
				1,
				1,
				1,
				10 if pad_x < 0 else pad_x,
				4 if pad_y < 0 else pad_y
			)
		"pill":
			sb = make_flat_box_style(
				COL_FLAT_STRIP_BG,
				accent,
				1,
				1,
				1,
				1,
				7 if pad_x < 0 else pad_x,
				3 if pad_y < 0 else pad_y
			)
		"warn":
			sb = make_flat_box_style(
				Color(0.16, 0.04, 0.07, 0.82),
				COL_CRIMSON,
				2,
				1,
				1,
				1,
				16 if pad_x < 0 else pad_x,
				14 if pad_y < 0 else pad_y
			)
		"countdown":
			sb = make_flat_box_style(
				COL_FLAT_PANEL_BG,
				COL_ACCENT,
				2,
				2,
				2,
				2,
				24 if pad_x < 0 else pad_x,
				18 if pad_y < 0 else pad_y,
				12
			)
		_:
			sb = make_flat_box_style(
				COL_FLAT_ROW_BG,
				accent,
				1,
				1,
				1,
				1,
				12 if pad_x < 0 else pad_x,
				9 if pad_y < 0 else pad_y
			)
	apply_panel_style(panel, sb)
	return panel


static func style_nav_rail_button(btn: Button, is_active: bool, is_danger: bool = false) -> Button:
	if btn == null:
		return null
	var hc := is_high_contrast()
	if is_danger:
		if is_active:
			var sb_act := make_flat_box_style(
				COL_HC_PANEL if hc else Color(0.80, 0.0, 0.24, 0.24),
				COL_HC_FOCUS if hc else COL_CRIMSON,
				4,
				1,
				1,
				1,
				14,
				8
			)
			apply_button_states(btn, sb_act, sb_act, sb_act)
			var fg := COL_HC_FOCUS if hc else Color("#ffdcdc")
			set_button_colors(btn, fg, fg, fg)
		else:
			var sb_idle := make_flat_box_style(
				COL_HC_BG if hc else Color(0.06, 0.08, 0.07, 0.65),
				COL_HC_BORDER if hc else Color(0.80, 0.0, 0.24, 0.72),
				1,
				1,
				1,
				1,
				14,
				8
			)
			var sb_hov := make_flat_box_style(
				COL_HC_PANEL if hc else Color(0.80, 0.0, 0.24, 0.18),
				COL_HC_FOCUS if hc else COL_CRIMSON,
				2,
				1,
				1,
				1,
				14,
				8
			)
			apply_button_states(btn, sb_idle, sb_hov, sb_hov)
			set_button_colors(
				btn,
				COL_HC_TEXT if hc else COL_CRIMSON_TEXT,
				COL_HC_FOCUS if hc else Color("#ffdcdc"),
				COL_HC_FOCUS if hc else Color("#ffdcdc")
			)
	else:
		if is_active:
			var sb_act := make_flat_box_style(
				COL_HC_PANEL if hc else Color(0.22, 1.0, 0.08, 0.16),
				COL_HC_FOCUS if hc else COL_ACCENT,
				4,
				1,
				1,
				1,
				14,
				8
			)
			apply_button_states(btn, sb_act, sb_act, sb_act)
			var fg := COL_HC_FOCUS if hc else COL_ACCENT
			set_button_colors(btn, fg, fg, fg)
		else:
			var sb_idle := make_flat_box_style(
				COL_HC_BG if hc else Color(0.06, 0.08, 0.07, 0.65),
				COL_HC_BORDER if hc else COL_FLAT_BORDER,
				1,
				1,
				1,
				1,
				14,
				8
			)
			var sb_hov := make_flat_box_style(
				COL_HC_PANEL if hc else Color(0.22, 1.0, 0.08, 0.10),
				COL_HC_FOCUS if hc else COL_ACCENT,
				2,
				1,
				1,
				1,
				14,
				8
			)
			apply_button_states(btn, sb_idle, sb_hov, sb_hov)
			set_button_colors(
				btn,
				COL_HC_TEXT if hc else COL_SUBTEXT,
				COL_HC_FOCUS if hc else COL_TEXT,
				COL_HC_FOCUS if hc else COL_TEXT
			)
	return btn


static func style_flat_danger_button(btn: Button) -> Button:
	if btn == null:
		return null
	var hc := is_high_contrast()
	var sb_n := make_flat_box_style(
		COL_HC_PANEL if hc else Color(0.60, 0.0, 0.18, 0.78),
		COL_HC_BORDER if hc else COL_CRIMSON,
		1,
		1,
		1,
		1,
		14,
		8
	)
	var sb_h := make_flat_box_style(
		COL_HC_BG if hc else COL_CRIMSON,
		COL_HC_FOCUS if hc else Color("#ff6b8a"),
		2,
		2,
		2,
		2,
		14,
		8
	)
	apply_button_states(btn, sb_n, sb_h, sb_h, sb_h)
	var fg := COL_HC_TEXT if hc else COL_TEXT
	var hov_fg := COL_HC_FOCUS if hc else COL_TEXT
	set_button_colors(btn, fg, hov_fg, hov_fg)
	return btn


static func style_primary_action_button(btn: Button, col: Color = COL_ACCENT) -> Button:
	if btn == null:
		return null
	var hc := is_high_contrast()
	var normal_sb := make_button_style(
		COL_HC_BORDER if hc else col,
		COL_HC_PANEL if hc else Color(col.r, col.g, col.b, 0.22),
		2
	)
	var hover_sb := make_button_style(
		COL_HC_FOCUS if hc else col,
		COL_HC_FOCUS if hc else Color(col.r, col.g, col.b, 0.88),
		2
	)
	apply_button_states(btn, normal_sb, hover_sb)
	set_button_colors(btn, COL_HC_TEXT if hc else col.lightened(0.24), COL_TEXT_DARK)
	return btn


static func style_remap_slot_button(btn: Button, state: String = "normal") -> Button:
	if btn == null:
		return null
	var hc := is_high_contrast()
	match state:
		"listening":
			apply_button_states(
				btn,
				make_button_style(COL_HC_FOCUS if hc else COL_ACCENT, COL_HC_PANEL if hc else Color(0.06, 0.24, 0.14, 0.92), 2),
				null,
				make_focus_style(COL_HC_FOCUS if hc else COL_ACCENT, COL_HC_PANEL if hc else Color(0.06, 0.24, 0.14, 0.96), 2, 8)
			)
			set_text_color(btn, COL_HC_FOCUS if hc else COL_ACCENT)
		"updated":
			apply_button_states(
				btn,
				make_button_style(COL_HC_FOCUS if hc else COL_CYAN, COL_HC_PANEL if hc else Color(0.06, 0.22, 0.30, 0.90), 2),
				null,
				make_focus_style(COL_HC_FOCUS if hc else COL_CYAN, COL_HC_PANEL if hc else Color(0.06, 0.24, 0.34, 0.96), 2, 8)
			)
			set_text_color(btn, COL_HC_FOCUS if hc else COL_CYAN)
		"swapped":
			apply_button_states(
				btn,
				make_button_style(COL_HC_BORDER if hc else COL_ACCENT, COL_HC_PANEL if hc else Color(0.06, 0.20, 0.12, 0.88), 1),
				null,
				make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 8)
			)
			set_text_color(btn, COL_HC_TEXT if hc else COL_ACCENT)
		"unbind":
			apply_button_states(
				btn,
				make_button_style(
					COL_HC_BORDER if hc else Color(1.0, 1.0, 1.0, 0.14),
					COL_HC_BG if hc else Color(0.05, 0.04, 0.05, 0.88),
					1
				),
				null,
				make_focus_style(COL_HC_FOCUS if hc else COL_DANGER, COL_HC_PANEL if hc else Color(0.18, 0.05, 0.06, 0.96), 2, 8)
			)
			set_text_color(btn, COL_HC_TEXT if hc else COL_MUTED)
		"reset_all":
			apply_button_states(
				btn,
				make_button_style(COL_HC_BORDER if hc else COL_ACCENT, COL_HC_PANEL if hc else Color(0.06, 0.22, 0.12, 0.90), 2),
				null,
				make_focus_style(COL_FOCUS_RING, COL_HC_PANEL if hc else Color(0.08, 0.28, 0.16, 0.96), 2, 8)
			)
			set_text_color(btn, COL_HC_FOCUS if hc else COL_ACCENT)
		_:
			apply_button_states(
				btn,
				make_button_style(
					COL_HC_BORDER if hc else Color(1.0, 1.0, 1.0, 0.18),
					COL_HC_BG if hc else Color(0.032, 0.048, 0.068, 0.94),
					1
				),
				null,
				make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 8)
			)
			set_text_color(btn, COL_HC_TEXT if hc else COL_TEXT)
	return btn


static func style_combo_label(
	lbl: Label, font_size: int = 32, color: Color = COL_DANGER, max_scale: float = HUD_MAX_TEXT_SCALE
) -> void:
	apply_font_size(lbl, font_size, max_scale)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(COL_CRT_BG.r, COL_CRT_BG.g, COL_CRT_BG.b, 0.92))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.52))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 4)


static func style_outlined_label(
	lbl: Label, font_size: int, color: Color, outline: int = 4, max_scale: float = MAX_TEXT_SCALE
) -> void:
	apply_font_size(lbl, font_size, max_scale)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(COL_CRT_BG.r, COL_CRT_BG.g, COL_CRT_BG.b, 0.88))
	lbl.add_theme_constant_override("outline_size", mini(outline, 6))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func make_dynamic_island_style(
	accent: Color = COL_ACCENT, radius: int = 22, margin_h: int = 18, margin_v: int = 8
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var key := "island|%s|%s|%d|%d|%d" % [str(hc), _color_key(accent), radius, margin_h, margin_v]
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_HC_BG if hc else Color(COL_CRT_BG.r, COL_CRT_BG.g, COL_CRT_BG.b, 0.96)
	sb.border_color = COL_HC_BORDER if hc else Color(accent.r, accent.g, accent.b, 0.84)
	var bw := 2 if hc else 1
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 0 if hc else 12
	sb.shadow_offset = Vector2.ZERO if hc else Vector2(0, 5)
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func make_capsule_chip_style(
	fill_col: Color, border_col: Color, radius: int = 16, margin_h: int = 12, margin_v: int = 5
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var key := (
		"chip|%s|%s|%s|%d|%d|%d" % [str(hc), _color_key(fill_col), _color_key(border_col), radius, margin_h, margin_v]
	)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_BG
		sb.border_color = COL_HC_BORDER
	else:
		sb.bg_color = (
			Color(fill_col.r, fill_col.g, fill_col.b, maxf(fill_col.a, 0.92))
			if fill_col.get_luminance() < 0.25
			else fill_col
		)
		sb.border_color = Color(border_col.r, border_col.g, border_col.b, maxf(border_col.a, 0.78))
	var bw := 2 if hc else 1
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func make_status_pill(text: String, color: Color = COL_ACCENT, semantic_role: String = "") -> PanelContainer:
	var hc := is_high_contrast()
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var chip_bg := (
		COL_HC_BG
		if hc
		else Color(COL_CRT_BG.r, COL_CRT_BG.g, COL_CRT_BG.b, 0.96).lerp(Color(color.r, color.g, color.b, 0.96), 0.16)
	)
	var chip_border := COL_HC_BORDER if hc else Color(color.r, color.g, color.b, 0.90)
	var sb := make_capsule_chip_style(chip_bg, chip_border, 12, 10, 3)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	apply_caption(l, HUD_MAX_TEXT_SCALE)
	if not semantic_role.is_empty():
		l.set_meta("semantic_color_role", semantic_role)
		var eff_col: Color = resolve_semantic_color(semantic_role)
		l.add_theme_color_override("font_color", eff_col.lightened(0.24) if hc else eff_col.lightened(0.14))
	else:
		l.add_theme_color_override("font_color", COL_HC_TEXT if hc else color.lightened(0.24))
	p.add_child(l)
	return p


static func make_dossier_tag(text: String, accent: Color = COL_DOSSIER_MANILA) -> PanelContainer:
	var hc := is_high_contrast()
	var p := PanelContainer.new()
	var chip_bg := (
		COL_HC_BG
		if hc
		else Color(COL_DOSSIER_DARK.r, COL_DOSSIER_DARK.g, COL_DOSSIER_DARK.b, 0.96).lerp(
			Color(accent.r, accent.g, accent.b, 0.96), 0.18
		)
	)
	var chip_border := COL_HC_BORDER if hc else Color(accent.r, accent.g, accent.b, 0.86)
	var sb := make_capsule_chip_style(chip_bg, chip_border, 10, 11, 3)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	apply_caption(l)
	l.add_theme_color_override("font_color", COL_HC_TEXT if hc else COL_DOSSIER_PAPER)
	p.add_child(l)
	return p


static func make_dossier_stamp_badge(text: String, accent: Color = COL_DOSSIER_STAMP_RED) -> PanelContainer:
	var hc := is_high_contrast()
	var p := PanelContainer.new()
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bg := (
		COL_HC_BG
		if hc
		else Color(COL_DOSSIER_DARK.r, COL_DOSSIER_DARK.g, COL_DOSSIER_DARK.b, 0.96).lerp(
			Color(accent.r, accent.g, accent.b, 0.96), 0.24
		)
	)
	var border := COL_HC_BORDER if hc else Color(accent.r, accent.g, accent.b, 0.92)
	var sb := make_capsule_chip_style(bg, border, 8, 12, 4)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	apply_caption(l)
	l.add_theme_color_override(
		"font_color",
		COL_HC_TEXT if hc else (COL_DOSSIER_PAPER if accent == COL_DOSSIER_STAMP_RED else accent.lightened(0.20))
	)
	p.add_child(l)
	return p


static func make_panel_style(
	border_color: Color = COL_ACCENT,
	bg_color: Color = COL_BG,
	border_w: int = 1,
	radius: int = 14,
	margin_h: int = 16,
	margin_v: int = 12
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var key := (
		"panel|%s|%s|%s|%d|%d|%d|%d"
		% [str(hc), _color_key(border_color), _color_key(bg_color), border_w, radius, margin_h, margin_v]
	)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_BG
		sb.border_color = COL_HC_BORDER
	else:
		sb.bg_color = Color(bg_color.r, bg_color.g, bg_color.b, maxf(bg_color.a, 0.92))
		var rim := border_color.lerp(COL_DOSSIER_PAPER, 0.14)
		rim.a = clampf(maxf(border_color.a, 0.72), 0.72, 1.0)
		sb.border_color = rim
	var bw := maxi(2, border_w) if hc else maxi(1, mini(border_w, 2))
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 0 if hc else 14
	sb.shadow_offset = Vector2.ZERO if hc else Vector2(0, 6)
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func make_dossier_panel_style(
	accent: Color = COL_DOSSIER_MANILA, bg_color: Color = COL_DOSSIER_DARK, border_w: int = 1, radius: int = 12
) -> StyleBoxFlat:
	return make_panel_style(accent, bg_color, border_w, radius, 14, 10)


static func make_button_style(
	border_color: Color, bg_color: Color, border_w: int = 1, radius: int = 10, margin_h: int = 14, margin_v: int = 8
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var key := (
		"btn|%s|%s|%s|%d|%d|%d|%d"
		% [str(hc), _color_key(border_color), _color_key(bg_color), border_w, radius, margin_h, margin_v]
	)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = Color(bg_color.r, bg_color.g, bg_color.b, 1.0) if bg_color.a >= 0.85 else COL_HC_PANEL
		sb.border_color = COL_HC_FOCUS if border_color == COL_HC_FOCUS else COL_HC_BORDER
	else:
		sb.bg_color = bg_color
		var rim := border_color.lerp(COL_DOSSIER_PAPER, 0.12)
		rim.a = clampf(maxf(border_color.a, 0.76), 0.76, 1.0)
		sb.border_color = rim
	var bw := maxi(2, border_w) if hc else maxi(1, mini(border_w, 2))
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func make_focus_style(
	border_color: Color = COL_FOCUS_RING,
	bg_color: Color = COL_FOCUS_BG,
	border_w: int = 2,
	corner_radius: int = 10,
	margin_h: int = 14,
	margin_v: int = 8,
	expand: int = 0
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var key := (
		"focus|%s|%s|%s|%d|%d|%d|%d|%d"
		% [str(hc), _color_key(border_color), _color_key(bg_color), border_w, corner_radius, margin_h, margin_v, expand]
	)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_PANEL
		sb.border_color = COL_HC_FOCUS
	else:
		sb.bg_color = Color(bg_color.r, bg_color.g, bg_color.b, maxf(bg_color.a, 0.94))
		sb.border_color = Color(border_color.r, border_color.g, border_color.b, 1.0)
	var bw: int = maxi(3, border_w) if hc else maxi(2, border_w)
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(corner_radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	if expand > 0:
		sb.expand_margin_left = expand
		sb.expand_margin_right = expand
		sb.expand_margin_top = expand
		sb.expand_margin_bottom = expand
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func get_cached_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _source_texture_cache.has(res_path):
		return _source_texture_cache[res_path] as Texture2D
	if not ResourceLoader.exists(res_path):
		_source_texture_cache[res_path] = null
		return null
	var loaded := ResourceLoader.load(res_path)
	var tex: Texture2D = loaded as Texture2D
	_source_texture_cache[res_path] = tex
	return tex


static func _resolve_portrait_texture(fighter_id: String, form_id: String = "") -> Texture2D:
	var fd: FighterData = CombatDatabase.get_fighter_data(fighter_id)
	if fd != null:
		var tex: Texture2D = fd.get_portrait_for_form(form_id)
		if tex != null:
			return tex
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var gdb := (ml as SceneTree).root.get_node_or_null("GameDatabase")
		if gdb != null and gdb.has_method("get_portrait_texture"):
			var fallback_tex: Variant = gdb.call("get_portrait_texture", fighter_id, form_id)
			if fallback_tex is Texture2D:
				return fallback_tex as Texture2D
	return null


static func get_fighter_portrait_texture(fighter_id: String, form_id: String = "") -> Texture2D:
	var key := fighter_id.strip_edges().to_lower()
	if key.is_empty():
		return null
	return _resolve_portrait_texture(key, form_id)


static func get_fighter_head_portrait(fighter_id: String, form_id: String = "") -> Texture2D:
	var key := fighter_id.strip_edges().to_lower()
	if key.is_empty():
		return null
	var form_key := form_id.strip_edges().to_lower()
	var cache_key := key if form_key.is_empty() else "%s|%s" % [key, form_key]
	if _head_portrait_cache.has(cache_key):
		return _head_portrait_cache[cache_key] as Texture2D

	if form_key.is_empty():
		var dedicated_path := str(FIGHTER_HEAD_PORTRAIT_PATHS.get(key, ""))
		if not dedicated_path.is_empty():
			var dedicated_tex := get_cached_texture(dedicated_path)
			if dedicated_tex != null:
				_head_portrait_cache[cache_key] = dedicated_tex
				return dedicated_tex

	var base_tex := get_fighter_portrait_texture(key, form_id)
	if base_tex == null:
		_head_portrait_cache[cache_key] = null
		return null

	var tex_size := base_tex.get_size()
	var region: Rect2 = Rect2()
	if form_key.is_empty() and FIGHTER_PORTRAIT_HEAD_REGIONS.has(key):
		region = FIGHTER_PORTRAIT_HEAD_REGIONS[key] as Rect2
	if region.size.x <= 0.0 or region.size.y <= 0.0:
		if tex_size.y > tex_size.x:
			var side := minf(tex_size.x, tex_size.x * 0.56)
			region = Rect2((tex_size.x - side) * 0.5, tex_size.y * 0.09, side, side)
		else:
			var side := minf(tex_size.x, tex_size.y)
			region = Rect2((tex_size.x - side) * 0.5, 0.0, side, side)
	else:
		var rx := clampf(region.position.x, 0.0, maxf(0.0, tex_size.x - 1.0))
		var ry := clampf(region.position.y, 0.0, maxf(0.0, tex_size.y - 1.0))
		var rw := minf(region.size.x, tex_size.x - rx)
		var rh := minf(region.size.y, tex_size.y - ry)
		region = Rect2(rx, ry, maxf(1.0, rw), maxf(1.0, rh))

	var atlas := AtlasTexture.new()
	atlas.atlas = base_tex
	atlas.region = region
	atlas.filter_clip = true
	_head_portrait_cache[cache_key] = atlas
	return atlas


static func clear_portrait_cache() -> void:
	_head_portrait_cache.clear()
	_source_texture_cache.clear()


static func apply_button_portrait_icon(
	btn: Button, fighter_id: String, icon_px: int = 32, form_id: String = ""
) -> bool:
	if btn == null:
		return false
	var head_tex := get_fighter_head_portrait(fighter_id, form_id)
	if head_tex == null:
		btn.icon = null
		return false
	btn.icon = head_tex
	btn.expand_icon = true
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override("icon_max_width", maxi(16, icon_px))
	btn.add_theme_constant_override("h_separation", 8)
	return true


static func make_dark_glass_panel_style(
	accent: Color = COL_ACCENT,
	bg: Color = COL_GLASS_BG,
	border_w: int = 1,
	radius: int = 14,
	margin_h: int = 12,
	margin_v: int = 8
) -> StyleBoxFlat:
	var hc := is_high_contrast()
	var key := (
		"glass|%s|%s|%s|%d|%d|%d|%d"
		% [str(hc), _color_key(accent), _color_key(bg), border_w, radius, margin_h, margin_v]
	)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	if hc:
		sb.bg_color = COL_HC_BG
		sb.border_color = COL_HC_BORDER
	else:
		sb.bg_color = Color(bg.r, bg.g, bg.b, maxf(bg.a, 0.94))
		var rim := accent.lerp(COL_DOSSIER_PAPER, 0.14)
		rim.a = clampf(maxf(accent.a, 0.78), 0.78, 1.0)
		sb.border_color = rim
	var bw := maxi(2, border_w) if hc else maxi(1, mini(border_w, 2))
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 0 if hc else 16
	sb.shadow_offset = Vector2.ZERO if hc else Vector2(0, 6)
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func _make_progress_bg_style(hc: bool) -> StyleBoxFlat:
	var key := "prog_bg|%s" % str(hc)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_HC_BG if hc else COL_BG_SOLID
	sb.border_color = (
		COL_HC_BORDER if hc else Color(COL_CRT_PHOSPHOR_SOFT.r, COL_CRT_PHOSPHOR_SOFT.g, COL_CRT_PHOSPHOR_SOFT.b, 0.85)
	)
	sb.set_border_width_all(2 if hc else 1)
	sb.set_corner_radius_all(8)
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func _make_progress_fill_style(hc: bool) -> StyleBoxFlat:
	var key := "prog_fill|%s" % str(hc)
	var cached := _get_cached_stylebox(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	sb.bg_color = (
		COL_CRT_PHOSPHOR_PRIMARY
		if hc
		else Color(COL_CRT_PHOSPHOR_PRIMARY.r, COL_CRT_PHOSPHOR_PRIMARY.g, COL_CRT_PHOSPHOR_PRIMARY.b, 0.96)
	)
	sb.set_corner_radius_all(8)
	sb.anti_aliasing = true
	return _store_cached_stylebox(key, sb)


static func _populate_theme(theme: Theme, hc: bool, body_font_px: int) -> void:
	theme.default_font_size = body_font_px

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

	if hc:
		btn_normal = make_button_style(COL_HC_BORDER, COL_HC_PANEL, 2, 10)
		btn_hover = make_button_style(COL_HC_FOCUS, COL_CRT_PHOSPHOR_PRIMARY, 2, 10)
		btn_focus = make_focus_style(COL_HC_FOCUS, COL_HC_PANEL, 3, 10)
		btn_pressed = make_button_style(COL_HC_BORDER, COL_CRT_PHOSPHOR_SOFT.lightened(0.25), 2, 10)
		btn_disabled = make_button_style(Color(0.68, 0.74, 0.82, 1.0), COL_HC_BG, 2, 10)
		chk_normal = make_button_style(COL_HC_BORDER, COL_HC_PANEL, 2, 10)
		chk_hover = make_button_style(COL_HC_FOCUS, Color(0.08, 0.14, 0.10, 1.0), 2, 10)
		chk_focus = make_focus_style(COL_HC_FOCUS, COL_HC_PANEL, 3, 10)
		chk_pressed = make_button_style(COL_CRT_PHOSPHOR_PRIMARY, Color(0.05, 0.18, 0.10, 1.0), 2, 10)
		line_normal = make_button_style(COL_HC_BORDER, COL_HC_BG, 2, 10, 14, 7)
		line_focus = make_focus_style(COL_HC_FOCUS, COL_HC_BG, 3, 10, 14, 7)
		panel_sb = make_panel_style(COL_HC_BORDER, COL_HC_BG, 2, 14)
	else:
		btn_normal = make_button_style(COL_BORDER_NEUTRAL, Color(0.055, 0.115, 0.082, 0.95), 1, 10)
		btn_hover = make_button_style(
			COL_DOSSIER_PAPER,
			Color(COL_CRT_PHOSPHOR_PRIMARY.r, COL_CRT_PHOSPHOR_PRIMARY.g, COL_CRT_PHOSPHOR_PRIMARY.b, 0.94),
			1,
			10
		)
		btn_focus = make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 10)
		btn_pressed = make_button_style(COL_DOSSIER_PAPER, COL_CRT_PHOSPHOR_SOFT, 2, 10)
		btn_disabled = make_button_style(Color(0.32, 0.45, 0.37, 0.72), Color(0.04, 0.07, 0.055, 0.90), 1, 10)
		chk_normal = make_button_style(COL_BORDER_NEUTRAL, Color(0.055, 0.115, 0.082, 0.95), 1, 10)
		chk_hover = make_button_style(COL_CRT_PHOSPHOR_PRIMARY, Color(0.08, 0.17, 0.12, 0.97), 1, 10)
		chk_focus = make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 10)
		chk_pressed = make_button_style(COL_CRT_PHOSPHOR_PRIMARY, Color(0.06, 0.21, 0.12, 0.97), 1, 10)
		line_normal = make_button_style(COL_BORDER_NEUTRAL, Color(0.035, 0.078, 0.055, 0.96), 1, 10, 14, 7)
		line_focus = make_focus_style(COL_FOCUS_RING, Color(0.05, 0.12, 0.08, 0.98), 2, 10, 14, 7)
		panel_sb = make_panel_style(COL_BORDER_NEUTRAL, COL_BG, 1, 14)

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
	theme.set_color(
		"font_disabled_color", "Button", Color(0.76, 0.82, 0.90, 0.92) if hc else Color(0.60, 0.72, 0.64, 0.88)
	)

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

	var slider_focus := make_focus_style(COL_FOCUS_RING, Color(0.05, 0.14, 0.09, 0.95), 2, 6, 4, 4, 3)
	theme.set_stylebox("focus", "HSlider", slider_focus)
	theme.set_stylebox("grabber_area_highlight", "HSlider", slider_focus)

	theme.set_stylebox("panel", "PanelContainer", panel_sb)
	theme.set_color("font_color", "Label", text_primary)

	theme.set_stylebox("normal", "LineEdit", line_normal)
	theme.set_stylebox("focus", "LineEdit", line_focus)
	theme.set_color("font_color", "LineEdit", text_primary)

	theme.set_stylebox("background", "ProgressBar", _make_progress_bg_style(hc))
	theme.set_stylebox("fill", "ProgressBar", _make_progress_fill_style(hc))
	theme.set_color("font_color", "ProgressBar", COL_TEXT_DARK)


static func get_shared_theme() -> Theme:
	var hc := is_high_contrast()
	var body_px := scaled_font_size(FONT_BODY)
	var key := "%s:%d" % [str(hc), body_px]
	if _shared_theme != null and _shared_theme_key == key:
		return _shared_theme
	if _shared_theme == null:
		_shared_theme = Theme.new()
	_populate_theme(_shared_theme, hc, body_px)
	_shared_theme_key = key
	return _shared_theme


static func refresh_shared_theme() -> Theme:
	var hc := is_high_contrast()
	var body_px := scaled_font_size(FONT_BODY)
	var key := "%s:%d" % [str(hc), body_px]
	if _shared_theme == null:
		_shared_theme = Theme.new()
	if _shared_theme_key != key:
		_populate_theme(_shared_theme, hc, body_px)
		_shared_theme_key = key
	return _shared_theme


static func apply_shared_theme(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	ctrl.theme = get_shared_theme()


static func create_terminal_theme() -> Theme:
	return get_shared_theme()


# ---------------------------------------------------------------------------
# Semantic Widget Builders & Container Spacing Helpers
# ---------------------------------------------------------------------------


static func apply_spacing(container: Container, separation: int, v_sep: int = -1) -> void:
	if container == null:
		return
	if container is BoxContainer or container is SplitContainer:
		container.add_theme_constant_override("separation", separation)
	elif container is GridContainer or container is FlowContainer:
		container.add_theme_constant_override("h_separation", separation)
		container.add_theme_constant_override("v_separation", separation if v_sep < 0 else v_sep)
	else:
		container.add_theme_constant_override("separation", separation)


static func apply_margins(margin: MarginContainer, left: int, top: int = -1, right: int = -1, bottom: int = -1) -> void:
	if margin == null:
		return
	var m_left := left
	var m_top := left if top < 0 else top
	var m_right := left if right < 0 else right
	var m_bottom := m_top if bottom < 0 else bottom
	margin.add_theme_constant_override("margin_left", m_left)
	margin.add_theme_constant_override("margin_top", m_top)
	margin.add_theme_constant_override("margin_right", m_right)
	margin.add_theme_constant_override("margin_bottom", m_bottom)


static func make_vbox(separation: int = SPACE_MD) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", separation)
	return vb


static func make_hbox(separation: int = SPACE_MD) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", separation)
	return hb


static func make_grid(columns: int = 2, h_sep: int = SPACE_MD, v_sep: int = -1) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", h_sep)
	g.add_theme_constant_override("v_separation", h_sep if v_sep < 0 else v_sep)
	return g


static func make_hflow(h_sep: int = SPACE_SM, v_sep: int = -1) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", h_sep)
	f.add_theme_constant_override("v_separation", h_sep if v_sep < 0 else v_sep)
	return f


static func make_margin(left: int = 12, top: int = -1, right: int = -1, bottom: int = -1) -> MarginContainer:
	var m := MarginContainer.new()
	apply_margins(m, left, top, right, bottom)
	return m


static func style_label(
	lbl: Label, role: String = "body", color: Color = COL_TEXT, max_scale: float = MAX_TEXT_SCALE
) -> Label:
	if lbl == null:
		return null
	if not role.is_empty():
		apply_role(lbl, role, max_scale)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func make_label(
	text: String = "",
	role: String = "body",
	color: Color = COL_TEXT,
	max_scale: float = MAX_TEXT_SCALE,
	autowrap: bool = true
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	if autowrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	style_label(lbl, role, color, max_scale)
	return lbl


static func apply_panel_style(panel: PanelContainer, sb: StyleBox) -> void:
	if panel == null or sb == null:
		return
	panel.add_theme_stylebox_override("panel", sb)


static func style_panel(
	panel: PanelContainer,
	variant: String = "glass",
	accent: Color = COL_ACCENT,
	bg: Color = Color(0.0, 0.0, 0.0, 0.0),
	border_w: int = 1
) -> PanelContainer:
	if panel == null:
		return null
	var sb: StyleBoxFlat
	match variant:
		"glass", "dark_glass":
			var fill := COL_GLASS_BG if bg.a <= 0.0 else bg
			sb = make_dark_glass_panel_style(accent, fill, border_w)
		"card", "alt":
			var fill := COL_PANEL_ALT if bg.a <= 0.0 else bg
			sb = make_panel_style(accent, fill, border_w)
		"dossier", "dossier_manila":
			var fill := COL_DOSSIER_DARK if bg.a <= 0.0 else bg
			sb = make_dossier_panel_style(accent, fill, border_w)
		"dossier_paper":
			var fill := COL_DOSSIER_PAPER if bg.a <= 0.0 else bg
			sb = make_dossier_panel_style(accent, fill, border_w)
		"dossier_stamp":
			var fill := (
				Color(COL_DOSSIER_DARK.r, COL_DOSSIER_DARK.g, COL_DOSSIER_DARK.b, 0.96).lerp(
					Color(COL_DOSSIER_STAMP_RED.r, COL_DOSSIER_STAMP_RED.g, COL_DOSSIER_STAMP_RED.b, 0.96), 0.18
				)
				if bg.a <= 0.0
				else bg
			)
			sb = make_dossier_panel_style(COL_DOSSIER_STAMP_RED if accent == COL_ACCENT else accent, fill, border_w)
		"chip":
			var fill := COL_GLASS_BG if bg.a <= 0.0 else bg
			sb = make_capsule_chip_style(fill, accent)
		"island":
			sb = make_dynamic_island_style(accent)
		_:
			var fill := COL_BG if bg.a <= 0.0 else bg
			sb = make_panel_style(accent, fill, border_w)
	panel.add_theme_stylebox_override("panel", sb)
	return panel


static func make_panel(
	variant: String = "glass", accent: Color = COL_ACCENT, bg: Color = Color(0.0, 0.0, 0.0, 0.0), border_w: int = 1
) -> PanelContainer:
	var panel := PanelContainer.new()
	return style_panel(panel, variant, accent, bg, border_w)


static func make_styled_panel(sb: StyleBox) -> PanelContainer:
	var panel := PanelContainer.new()
	if sb != null:
		panel.add_theme_stylebox_override("panel", sb)
	return panel


static func make_dossier_panel(
	accent: Color = COL_DOSSIER_MANILA, variant: String = "dossier", border_w: int = 1
) -> PanelContainer:
	return make_panel(variant, accent, Color(0.0, 0.0, 0.0, 0.0), border_w)


static func apply_button_states(
	btn: Button,
	normal_sb: StyleBox,
	hover_sb: StyleBox = null,
	focus_sb: StyleBox = null,
	pressed_sb: StyleBox = null,
	disabled_sb: StyleBox = null
) -> void:
	if btn == null:
		return
	if normal_sb != null:
		btn.add_theme_stylebox_override("normal", normal_sb)
	if hover_sb != null:
		btn.add_theme_stylebox_override("hover", hover_sb)
	if focus_sb != null:
		btn.add_theme_stylebox_override("focus", focus_sb)
	if pressed_sb != null:
		btn.add_theme_stylebox_override("pressed", pressed_sb)
	if disabled_sb != null:
		btn.add_theme_stylebox_override("disabled", disabled_sb)


static func style_button(
	btn: Button,
	variant: String = "default",
	accent: Color = Color(0.0, 0.0, 0.0, 0.0),
	border_w: int = 0,
	bg_override: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> Button:
	if btn == null:
		return null
	match variant:
		"primary":
			var col := COL_ACCENT if accent.a <= 0.0 else accent
			var bg := Color(0.06, 0.22, 0.12, 0.94) if bg_override.a <= 0.0 else bg_override
			var bw := 2 if border_w <= 0 else border_w
			btn.add_theme_stylebox_override("normal", make_button_style(col, bg, bw))
		"cyan", "secondary":
			var col := COL_CYAN if accent.a <= 0.0 else accent
			var bg := Color(0.05, 0.18, 0.24, 0.92) if bg_override.a <= 0.0 else bg_override
			var bw := 1 if border_w <= 0 else border_w
			btn.add_theme_stylebox_override("normal", make_button_style(col, bg, bw))
		"danger", "stamp":
			var col := COL_DANGER if accent.a <= 0.0 else accent
			var bg := Color(0.18, 0.05, 0.05, 0.94) if bg_override.a <= 0.0 else bg_override
			var bw := 1 if border_w <= 0 else border_w
			btn.add_theme_stylebox_override("normal", make_button_style(col, bg, bw))
		"dossier":
			var col := COL_DOSSIER_MANILA if accent.a <= 0.0 else accent
			var bg := COL_DOSSIER_DARK if bg_override.a <= 0.0 else bg_override
			var bw := 1 if border_w <= 0 else border_w
			btn.add_theme_stylebox_override("normal", make_button_style(col, bg, bw))
		"ghost":
			var col := (
				Color(COL_DOSSIER_PAPER.r, COL_DOSSIER_PAPER.g, COL_DOSSIER_PAPER.b, 0.24)
				if accent.a <= 0.0
				else accent
			)
			var bg := COL_GLASS_BG if bg_override.a <= 0.0 else bg_override
			var bw := 1 if border_w <= 0 else border_w
			btn.add_theme_stylebox_override("normal", make_button_style(col, bg, bw))
		"custom":
			var col := COL_ACCENT if accent.a <= 0.0 else accent
			var bg := COL_PANEL_ALT if bg_override.a <= 0.0 else bg_override
			var bw := 1 if border_w <= 0 else border_w
			btn.add_theme_stylebox_override("normal", make_button_style(col, bg, bw))
		"default":
			if accent.a > 0.0 or bg_override.a > 0.0:
				var col := COL_BORDER_NEUTRAL if accent.a <= 0.0 else accent
				var bg := COL_PANEL_ALT if bg_override.a <= 0.0 else bg_override
				var bw := 1 if border_w <= 0 else border_w
				btn.add_theme_stylebox_override("normal", make_button_style(col, bg, bw))
	return btn


static func style_button_colors(
	btn: Button, border_col: Color, bg_col: Color, text_col: Color = Color(-1, -1, -1, -1), border_w: int = 1
) -> Button:
	if btn == null:
		return null
	btn.add_theme_stylebox_override("normal", make_button_style(border_col, bg_col, border_w))
	if text_col.a >= 0.0:
		btn.add_theme_color_override("font_color", text_col)
	return btn


static func style_tab_button(
	btn: Button, active: bool, accent: Color = COL_ACCENT, inactive_text_col: Color = COL_DOSSIER
) -> Button:
	if btn == null:
		return null
	if active:
		var active_bg := Color(COL_CRT_BG.r, COL_CRT_BG.g, COL_CRT_BG.b, 0.94).lerp(
			Color(accent.r, accent.g, accent.b, 0.94), 0.24
		)
		var hover_bg := Color(COL_CRT_BG.r, COL_CRT_BG.g, COL_CRT_BG.b, 0.96).lerp(
			Color(accent.r, accent.g, accent.b, 0.96), 0.34
		)
		btn.add_theme_stylebox_override("normal", make_button_style(accent, active_bg, 2))
		btn.add_theme_stylebox_override("hover", make_button_style(accent.lightened(0.15), hover_bg, 2))
		btn.add_theme_stylebox_override("focus", make_focus_style(COL_FOCUS_RING, active_bg, 2, 10))
		btn.add_theme_color_override("font_color", COL_TEXT)
	else:
		var hover_bg := Color(COL_CRT_BG.r, COL_CRT_BG.g, COL_CRT_BG.b, 0.92).lerp(
			Color(accent.r, accent.g, accent.b, 0.92), 0.14
		)
		btn.add_theme_stylebox_override(
			"normal",
			make_button_style(
				Color(COL_DOSSIER_PAPER.r, COL_DOSSIER_PAPER.g, COL_DOSSIER_PAPER.b, 0.22), COL_GLASS_BG, 1
			)
		)
		btn.add_theme_stylebox_override("hover", make_button_style(accent, hover_bg, 1))
		btn.add_theme_stylebox_override("focus", make_focus_style(COL_FOCUS_RING, COL_FOCUS_BG, 2, 10))
		btn.add_theme_color_override("font_color", inactive_text_col)
	return btn


static func make_button(
	text: String = "",
	variant: String = "default",
	accent: Color = Color(0.0, 0.0, 0.0, 0.0),
	min_size: Vector2 = Vector2.ZERO
) -> Button:
	var btn := Button.new()
	btn.text = text
	if min_size != Vector2.ZERO:
		btn.custom_minimum_size = min_size
	return style_button(btn, variant, accent)


static func make_progress_bar(
	min_val: float = 0.0, max_val: float = 100.0, initial_val: float = 0.0, min_size: Vector2 = Vector2(200, 20)
) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = min_val
	pb.max_value = max_val
	pb.value = initial_val
	if min_size != Vector2.ZERO:
		pb.custom_minimum_size = min_size
	return pb


static func attach_glass_blur_backdrop(
	target: Control, tint: Color = Color(0.035294, 0.078431, 0.054902, 0.94), blur_lod: float = 2.4
) -> ColorRect:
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


static func make_portrait_badge(
	fighter_id: String, accent: Color, sz: Vector2 = Vector2(54, 54), form_id: String = ""
) -> PanelContainer:
	var hc := is_high_contrast()
	var frame := PanelContainer.new()
	frame.custom_minimum_size = sz
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := make_panel_style(accent, COL_BG_SOLID, 2, 10, 2, 2)
	frame.add_theme_stylebox_override("panel", sb)

	var head_tex := get_fighter_head_portrait(fighter_id, form_id)
	if head_tex != null:
		var tr := TextureRect.new()
		tr.name = "PortraitTexture"
		tr.texture = head_tex
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = sz - Vector2(4, 4)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tr)
	else:
		var lbl := Label.new()
		lbl.name = "PortraitMonogram"
		var clean := fighter_id.strip_edges().to_upper()
		lbl.text = clean.substr(0, mini(2, clean.length())) if not clean.is_empty() else "??"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var mono_px := clampi(int(roundf(minf(sz.x, sz.y) * 0.34)), MIN_FONT_SIZE, 26)
		apply_font_size(lbl, mono_px, HUD_MAX_TEXT_SCALE)
		lbl.add_theme_color_override("font_color", COL_HC_TEXT if hc else accent.lightened(0.25))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(lbl)
	return frame
