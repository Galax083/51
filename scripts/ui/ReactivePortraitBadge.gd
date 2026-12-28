class_name ReactivePortraitBadge
extends PanelContainer

## Reusable reactive combat portrait badge using cached 1:1 head-crop portraits.
## Updates border, tint, shake, and overlay visuals for hit flash, low HP, rage, and KO states.

const LOW_HP_THRESHOLD: float = 0.30
const COL_LOW_HP := Color("#ff3b4f")
const COL_RAGE := Color("#ffe14d")
const COL_KO_BORDER := Color("#7a1f28")
const COL_KO_TINT := Color(0.36, 0.36, 0.40, 0.92)

var fighter_id: String = ""
var base_accent: Color = UiThemeFactory.COL_ACCENT
var badge_size: Vector2 = Vector2(54, 54)

var hp_ratio: float = 1.0
var is_low_hp: bool = false
var is_rage: bool = false
var is_ko: bool = false

var _stylebox: StyleBoxFlat
var _inner: Control
var _portrait_rect: TextureRect
var _monogram_lbl: Label
var _flash_overlay: ColorRect
var _state_overlay: ColorRect
var _state_badge_lbl: Label

var _hit_flash_timer: float = 0.0
var _hit_flash_duration: float = 0.16
var _hit_flash_color: Color = Color(1.0, 0.35, 0.35, 0.72)
var _shake_timer: float = 0.0
var _shake_duration: float = 0.18
var _shake_strength: float = 0.0
var _pulse_time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	set_process(false)


func setup(p_fighter_id: String, p_accent: Color, p_size: Vector2 = Vector2(54, 54)) -> void:
	fighter_id = p_fighter_id
	base_accent = p_accent
	badge_size = p_size
	custom_minimum_size = badge_size
	_rebuild_visuals()
	reset_combat_state()


func _rebuild_visuals() -> void:
	for c: Node in get_children():
		c.queue_free()

	_stylebox = StyleBoxFlat.new()
	_stylebox.set_border_width_all(2)
	_stylebox.set_corner_radius_all(10)
	_stylebox.content_margin_left = 2
	_stylebox.content_margin_right = 2
	_stylebox.content_margin_top = 2
	_stylebox.content_margin_bottom = 2
	_stylebox.anti_aliasing = true
	add_theme_stylebox_override("panel", _stylebox)

	var inner_sz := Vector2(maxf(8.0, badge_size.x - 4.0), maxf(8.0, badge_size.y - 4.0))
	_inner = Control.new()
	_inner.name = "PortraitInner"
	_inner.custom_minimum_size = inner_sz
	_inner.clip_contents = true
	_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_inner)

	_portrait_rect = null
	_monogram_lbl = null
	var head_tex := UiThemeFactory.get_fighter_head_portrait(fighter_id)
	if head_tex != null:
		_portrait_rect = TextureRect.new()
		_portrait_rect.name = "PortraitTexture"
		_portrait_rect.texture = head_tex
		_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_portrait_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_inner.add_child(_portrait_rect)
	else:
		_monogram_lbl = Label.new()
		_monogram_lbl.name = "PortraitMonogram"
		var clean := fighter_id.strip_edges().to_upper()
		_monogram_lbl.text = clean.substr(0, mini(2, clean.length())) if not clean.is_empty() else "??"
		_monogram_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_monogram_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_monogram_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		var mono_px := clampi(int(roundf(minf(badge_size.x, badge_size.y) * 0.34)), UiThemeFactory.MIN_FONT_SIZE, 24)
		UiThemeFactory.apply_font_size(_monogram_lbl, mono_px, UiThemeFactory.HUD_MAX_TEXT_SCALE)
		_monogram_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_inner.add_child(_monogram_lbl)

	_state_overlay = ColorRect.new()
	_state_overlay.name = "StateOverlay"
	_state_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_state_overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	_state_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner.add_child(_state_overlay)

	_flash_overlay = ColorRect.new()
	_flash_overlay.name = "HitFlashOverlay"
	_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_overlay.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner.add_child(_flash_overlay)

	_state_badge_lbl = Label.new()
	_state_badge_lbl.name = "StateBadgeLabel"
	_state_badge_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_state_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state_badge_lbl.visible = false
	_state_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.style_outlined_label(_state_badge_lbl, 14, Color.WHITE, 4, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_inner.add_child(_state_badge_lbl)

	_apply_visual_state()


func set_hp_ratio(ratio: float) -> void:
	hp_ratio = clampf(ratio, 0.0, 1.0)
	is_low_hp = hp_ratio > 0.0 and hp_ratio <= LOW_HP_THRESHOLD and not is_ko
	if hp_ratio <= 0.0:
		is_ko = true
		is_low_hp = false
	_apply_visual_state()
	_sync_process()


func set_rage_active(active: bool) -> void:
	if is_rage == active:
		return
	is_rage = active
	_apply_visual_state()
	_sync_process()


func set_ko(ko: bool) -> void:
	is_ko = ko
	if is_ko:
		is_low_hp = false
		_shake_timer = 0.0
		_hit_flash_timer = 0.0
		_reset_inner_offset()
	_apply_visual_state()
	_sync_process()


func trigger_hit_flash(is_heavy: bool = false, is_blocked: bool = false) -> void:
	if is_ko:
		return
	var reduce_flash: bool = false
	if is_inside_tree() and has_node("/root/GameState"):
		reduce_flash = bool(get_node("/root/GameState").get("reduce_flash_enabled"))
	if is_blocked:
		_hit_flash_color = Color(0.55, 0.80, 1.0, 0.28 if reduce_flash else 0.45)
		_hit_flash_duration = 0.12
		_shake_strength = 0.0 if reduce_flash else 2.0
		_shake_duration = 0.10
	elif is_heavy:
		_hit_flash_color = Color(1.0, 0.22, 0.26, 0.36 if reduce_flash else 0.72)
		_hit_flash_duration = 0.20
		_shake_strength = 1.5 if reduce_flash else 5.0
		_shake_duration = 0.20
	else:
		_hit_flash_color = Color(1.0, 0.88, 0.84, 0.28 if reduce_flash else 0.56)
		_hit_flash_duration = 0.14
		_shake_strength = 1.0 if reduce_flash else 3.0
		_shake_duration = 0.14
	_hit_flash_timer = _hit_flash_duration
	_shake_timer = _shake_duration
	if _flash_overlay != null:
		_flash_overlay.color = _hit_flash_color
	_sync_process()


func reset_combat_state() -> void:
	hp_ratio = 1.0
	is_low_hp = false
	is_rage = false
	is_ko = false
	_hit_flash_timer = 0.0
	_shake_timer = 0.0
	_pulse_time = 0.0
	_reset_inner_offset()
	if _flash_overlay != null:
		_flash_overlay.color = Color(1.0, 1.0, 1.0, 0.0)
	_apply_visual_state()
	_sync_process()


func refresh_high_contrast() -> void:
	_apply_visual_state()


func get_visual_state() -> Dictionary:
	return {
		"fighter_id": fighter_id,
		"hp_ratio": hp_ratio,
		"is_low_hp": is_low_hp,
		"is_rage": is_rage,
		"is_ko": is_ko,
		"hit_flash_active": _hit_flash_timer > 0.0,
		"shake_active": _shake_timer > 0.0,
	}


func _sync_process() -> void:
	var active: bool = (_hit_flash_timer > 0.0) or (_shake_timer > 0.0) or (not is_ko and (is_low_hp or is_rage))
	set_process(active)


func _reset_inner_offset() -> void:
	if _portrait_rect != null:
		_portrait_rect.position = Vector2.ZERO
	if _monogram_lbl != null:
		_monogram_lbl.position = Vector2.ZERO


func _process(delta: float) -> void:
	_pulse_time += delta
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if _flash_overlay != null:
			var a := (_hit_flash_timer / maxf(0.01, _hit_flash_duration)) * _hit_flash_color.a
			_flash_overlay.color = Color(_hit_flash_color.r, _hit_flash_color.g, _hit_flash_color.b, a)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay := _shake_timer / maxf(0.01, _shake_duration)
		var off := Vector2(
			sin(_pulse_time * 75.0) * _shake_strength * decay, cos(_pulse_time * 58.0) * _shake_strength * 0.4 * decay
		)
		if _portrait_rect != null:
			_portrait_rect.position = off
		if _monogram_lbl != null:
			_monogram_lbl.position = off
		if _shake_timer <= 0.0:
			_reset_inner_offset()
	if not is_ko and (is_low_hp or is_rage):
		_apply_visual_state()
	_sync_process()


func _apply_visual_state() -> void:
	if _stylebox == null:
		return
	var hc := UiThemeFactory.is_high_contrast()
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 7.5)

	_stylebox.bg_color = UiThemeFactory.COL_HC_BG if hc else Color(0.05, 0.07, 0.10, 0.92)

	var target_border := (
		UiThemeFactory.COL_HC_BORDER if hc else Color(base_accent.r, base_accent.g, base_accent.b, 0.80)
	)
	var border_w := 2
	var target_tint := Color.WHITE
	var overlay_col := Color(0.0, 0.0, 0.0, 0.0)
	var show_badge := false
	var badge_text := ""
	var badge_col := Color.WHITE

	if is_ko:
		target_border = UiThemeFactory.COL_HC_BORDER if hc else COL_KO_BORDER
		border_w = 2
		target_tint = COL_KO_TINT
		overlay_col = Color(0.18, 0.03, 0.05, 0.42)
		show_badge = true
		badge_text = "K.O."
		badge_col = Color("#ff5b6b")
	elif is_rage:
		target_border = UiThemeFactory.COL_HC_FOCUS if hc else COL_RAGE.lerp(Color.WHITE, pulse * 0.35)
		border_w = 3
		target_tint = Color(1.0, 0.96, 0.82, 1.0)
		overlay_col = Color(1.0, 0.82, 0.18, 0.10 + pulse * 0.12)
		if is_low_hp:
			overlay_col = Color(1.0, 0.38, 0.16, 0.16 + pulse * 0.14)
	elif is_low_hp:
		target_border = UiThemeFactory.COL_HC_FOCUS if hc else COL_LOW_HP.lerp(Color("#ff9b54"), pulse * 0.4)
		border_w = 3
		target_tint = Color(1.0, 0.86, 0.86, 1.0)
		overlay_col = Color(0.95, 0.10, 0.18, 0.14 + pulse * 0.18)

	_stylebox.border_color = target_border
	_stylebox.set_border_width_all(border_w)

	if _portrait_rect != null:
		_portrait_rect.modulate = target_tint
	if _monogram_lbl != null:
		_monogram_lbl.add_theme_color_override(
			"font_color", UiThemeFactory.COL_HC_TEXT if hc else base_accent.lightened(0.25)
		)
		_monogram_lbl.modulate = target_tint
	if _state_overlay != null:
		_state_overlay.color = overlay_col
	if _state_badge_lbl != null:
		_state_badge_lbl.visible = show_badge
		if show_badge:
			_state_badge_lbl.text = badge_text
			_state_badge_lbl.add_theme_color_override("font_color", badge_col)
