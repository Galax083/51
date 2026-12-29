class_name VsSplashBanner
extends Control

## Dynamic Round 1 VS splash banner compositing active P1, P2, names, and arena backdrop.
## Uses assets/ui/vs_owl_cave.png only for Sonny Sawjer vs Mokujin in Owl Cave.

const OWL_CAVE_SPLASH_PATH := "res://assets/ui/vs_owl_cave.png"
const DEFAULT_BACKDROP_PATH := "res://assets/ui/roster_backdrop.png"

var p1_fighter_id: String = ""
var p2_fighter_id: String = ""
var arena_id: String = ""
var uses_owl_cave_artwork: bool = false

var _backdrop_rect: TextureRect
var _tint_rect: ColorRect
var _p1_name_lbl: Label
var _p2_name_lbl: Label
var _arena_name_lbl: Label
var _arena_sub_lbl: Label
var _p1_portrait_host: Control
var _p2_portrait_host: Control


func _init() -> void:
	name = "VsSplashBanner"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and not gs.is_connected("locale_changed", cb):
			gs.connect("locale_changed", cb)


func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_locale_changed")
		if gs.has_signal("locale_changed") and gs.is_connected("locale_changed", cb):
			gs.disconnect("locale_changed", cb)


func _on_locale_changed(_locale: String) -> void:
	refresh_high_contrast()


static func is_owl_cave_canonical_matchup(p1_id: String, p2_id: String, p_arena_id: String) -> bool:
	if p_arena_id != "owl_cave_arena":
		return false
	var a := p1_id.strip_edges().to_lower()
	var b := p2_id.strip_edges().to_lower()
	return (a == "sonny_sawjer" and b == "mokujin") or (a == "mokujin" and b == "sonny_sawjer")


func setup(p1_id: String, p2_id: String, p_arena_id: String) -> void:
	p1_fighter_id = p1_id
	p2_fighter_id = p2_id
	arena_id = p_arena_id
	uses_owl_cave_artwork = is_owl_cave_canonical_matchup(p1_id, p2_id, p_arena_id)
	_build_banner()


func _build_banner() -> void:
	for c: Node in get_children():
		c.queue_free()

	var hc := UiThemeFactory.is_high_contrast()
	var p1_info: Dictionary = GameDatabase.get_fighter_profile(p1_fighter_id)
	var p2_info: Dictionary = GameDatabase.get_fighter_profile(p2_fighter_id)
	var arena_info: Dictionary = GameDatabase.get_arena(arena_id)

	var p1_name: String = str(p1_info.get("name", p1_fighter_id.to_upper())).to_upper()
	var p2_name: String = str(p2_info.get("name", p2_fighter_id.to_upper())).to_upper()
	var p1_role: String = str(p1_info.get("archetype", p1_info.get("role", "FIGHTER")))
	var p2_role: String = str(p2_info.get("archetype", p2_info.get("role", "FIGHTER")))
	var p1_accent: Color = p1_info.get("accent_color", UiThemeFactory.COL_ACCENT)
	var p2_accent: Color = p2_info.get("accent_color", UiThemeFactory.COL_DANGER)
	var arena_name: String = str(arena_info.get("name", arena_id.to_upper())).to_upper()
	var arena_sub: String = str(arena_info.get("subtitle", ""))
	var arena_accent: Color = arena_info.get("accent", UiThemeFactory.COL_CYAN)

	var bg_fill := ColorRect.new()
	bg_fill.name = "BackdropBase"
	bg_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_fill.color = UiThemeFactory.COL_HC_BG if hc else Color(0.025, 0.035, 0.048, 0.94)
	bg_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_fill)

	var backdrop_path := OWL_CAVE_SPLASH_PATH if uses_owl_cave_artwork else DEFAULT_BACKDROP_PATH
	var backdrop_tex := UiThemeFactory.get_cached_texture(backdrop_path)
	if backdrop_tex != null:
		_backdrop_rect = TextureRect.new()
		_backdrop_rect.name = "ArenaBackdropTexture"
		_backdrop_rect.texture = backdrop_tex
		_backdrop_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_backdrop_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_backdrop_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_backdrop_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if hc:
			_backdrop_rect.modulate = Color(0.28, 0.28, 0.28, 0.45)
		elif uses_owl_cave_artwork:
			_backdrop_rect.modulate = Color(1.0, 1.0, 1.0, 0.88)
		else:
			_backdrop_rect.modulate = arena_accent.lerp(Color.WHITE, 0.42)
			_backdrop_rect.modulate.a = 0.65
		add_child(_backdrop_rect)

	_tint_rect = ColorRect.new()
	_tint_rect.name = "ArenaAccentTint"
	_tint_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint_rect.color = (
		Color(0.02, 0.03, 0.04, 0.56)
		if hc
		else Color(
			arena_accent.r * 0.14,
			arena_accent.g * 0.14,
			arena_accent.b * 0.18,
			0.48 if not uses_owl_cave_artwork else 0.26
		)
	)
	add_child(_tint_rect)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 42)
	margin.add_theme_constant_override("margin_bottom", 42)
	add_child(margin)

	var outer := VBoxContainer.new()
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_theme_constant_override("separation", 22)
	margin.add_child(outer)

	# Top arena header
	var arena_panel := PanelContainer.new()
	arena_panel.name = "ArenaHeaderPanel"
	arena_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	arena_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_panel.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_dark_glass_panel_style(arena_accent, Color(0.03, 0.045, 0.06, 0.92), 2)
	)
	outer.add_child(arena_panel)

	var arena_vb := VBoxContainer.new()
	arena_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arena_vb.add_theme_constant_override("separation", 2)
	arena_panel.add_child(arena_vb)

	_arena_name_lbl = Label.new()
	_arena_name_lbl.name = "VsArenaNameLabel"
	_arena_name_lbl.text = arena_name
	_arena_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arena_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.style_outlined_label(
		_arena_name_lbl,
		20,
		UiThemeFactory.COL_HC_TEXT if hc else arena_accent.lightened(0.2),
		4,
		UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	arena_vb.add_child(_arena_name_lbl)

	if not arena_sub.is_empty():
		_arena_sub_lbl = Label.new()
		_arena_sub_lbl.name = "VsArenaSubtitleLabel"
		_arena_sub_lbl.text = arena_sub
		_arena_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_arena_sub_lbl.theme_type_variation = &"MutedLabel"
		_arena_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiThemeFactory.apply_caption(_arena_sub_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		arena_vb.add_child(_arena_sub_lbl)

	# Center matchup row: P1 Card  |  VS  |  P2 Card
	var row := HBoxContainer.new()
	row.name = "MatchupRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 28)
	outer.add_child(row)

	var p1_card := _make_fighter_card("P1", p1_fighter_id, p1_name, p1_role, p1_accent, true)
	row.add_child(p1_card)

	var vs_lbl := Label.new()
	vs_lbl.name = "VsEmblemLabel"
	vs_lbl.text = "VS"
	vs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vs_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.style_outlined_label(
		vs_lbl, 56, UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_WARN, 6, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	row.add_child(vs_lbl)

	var p2_card := _make_fighter_card("P2", p2_fighter_id, p2_name, p2_role, p2_accent, false)
	row.add_child(p2_card)


func _make_fighter_card(
	slot_tag: String, fid: String, display_name: String, role_str: String, accent: Color, is_p1: bool
) -> PanelContainer:
	var hc := UiThemeFactory.is_high_contrast()
	var card := PanelContainer.new()
	card.name = "%sSplashCard" % slot_tag
	card.custom_minimum_size = Vector2(340, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override(
		"panel", UiThemeFactory.make_dark_glass_panel_style(accent, Color(0.035, 0.048, 0.064, 0.92), 2)
	)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var tag_lbl := Label.new()
	tag_lbl.text = tr("VS_FIGHTER_TAG_FMT") % slot_tag
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_caption(tag_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	tag_lbl.add_theme_color_override("font_color", UiThemeFactory.COL_HC_TEXT if hc else accent.lightened(0.2))
	vb.add_child(tag_lbl)

	var portrait_badge := UiThemeFactory.make_portrait_badge(fid, accent, Vector2(156, 156))
	portrait_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(portrait_badge)
	if is_p1:
		_p1_portrait_host = portrait_badge
	else:
		_p2_portrait_host = portrait_badge

	var name_lbl := Label.new()
	name_lbl.name = "Vs%sNameLabel" % slot_tag
	name_lbl.text = display_name
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.style_outlined_label(name_lbl, 24, Color.WHITE, 4, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	vb.add_child(name_lbl)
	if is_p1:
		_p1_name_lbl = name_lbl
	else:
		_p2_name_lbl = name_lbl

	var role_lbl := Label.new()
	role_lbl.text = role_str
	role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role_lbl.theme_type_variation = &"MutedLabel"
	role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_caption(role_lbl, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	vb.add_child(role_lbl)

	return card


func refresh_high_contrast() -> void:
	if not p1_fighter_id.is_empty() or not p2_fighter_id.is_empty():
		_build_banner()
