extends CanvasLayer

## Shared closed-caption overlay (WCAG 2.2 SC 1.2.1 / 1.2.2, Techniques G87 / G158 / G159).
## Subscribes to AudioManager.caption_emitted and accepts diegetic video monitor captions.
## Non-blocking (MOUSE_FILTER_IGNORE), capped at 3 concurrent stacked entries,
## high-contrast dark backing, configurable caption_scale, and directional 3D SFX cues.

signal caption_displayed(entry: Dictionary)

const MAX_VISIBLE_CAPTIONS: int = 3
const BASE_FONT_SIZE: int = 17
const DEFAULT_DURATION: float = 2.4
const DEFAULT_BOTTOM_INSET: float = 78.0
const DEFAULT_BAND_HEIGHT: float = 162.0
const TOP_SAFE_FALLBACK_MARGIN: float = 20.0
const VIEWPORT_EDGE_MARGIN: float = 16.0

var _root: Control = null
var _anchor_box: MarginContainer = null
var _center: CenterContainer = null
var _stack: VBoxContainer = null
var _entries: Array[Dictionary] = []
var _bottom_blockers: Array[Control] = []
var _using_top_fallback: bool = false
var _layout_refresh_queued: bool = false


func _ready() -> void:
	name = "CaptionOverlay"
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_connect_signals()
	refresh_safe_band()
	set_process(false)


func _exit_tree() -> void:
	_disconnect_signals()
	_clear_bottom_blockers()
	clear_captions()


func _connect_signals() -> void:
	if has_node("/root/AudioManager"):
		var am: Node = get_node("/root/AudioManager")
		var cb_cap := Callable(self, "_on_audio_caption_emitted")
		if am.has_signal("caption_emitted") and not am.is_connected("caption_emitted", cb_cap):
			am.connect("caption_emitted", cb_cap)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb_set):
			gs.connect("settings_changed", cb_set)
	var vp: Viewport = get_viewport()
	if vp != null:
		var cb_vp := Callable(self, "_on_blocker_changed")
		if vp.has_signal("size_changed") and not vp.is_connected("size_changed", cb_vp):
			vp.connect("size_changed", cb_vp)


func _disconnect_signals() -> void:
	if has_node("/root/AudioManager"):
		var am: Node = get_node("/root/AudioManager")
		var cb_cap := Callable(self, "_on_audio_caption_emitted")
		if am.has_signal("caption_emitted") and am.is_connected("caption_emitted", cb_cap):
			am.disconnect("caption_emitted", cb_cap)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_set):
			gs.disconnect("settings_changed", cb_set)
	var vp: Viewport = get_viewport()
	if vp != null:
		var cb_vp := Callable(self, "_on_blocker_changed")
		if vp.has_signal("size_changed") and vp.is_connected("size_changed", cb_vp):
			vp.disconnect("size_changed", cb_vp)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "CaptionRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_shared_theme(_root)
	add_child(_root)

	_anchor_box = UiThemeFactory.make_margin(64, 0, 64, 0)
	_anchor_box.name = "CaptionAnchorMargin"
	_anchor_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_anchor_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_anchor_box.offset_top = -(DEFAULT_BOTTOM_INSET + DEFAULT_BAND_HEIGHT)
	_anchor_box.offset_bottom = -DEFAULT_BOTTOM_INSET
	_anchor_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_anchor_box)

	_center = CenterContainer.new()
	_center.name = "CaptionCenter"
	_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center.size_flags_vertical = Control.SIZE_SHRINK_END
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_box.add_child(_center)

	_stack = UiThemeFactory.make_vbox(UiThemeFactory.SPACE_SM)
	_stack.name = "CaptionStack"
	_stack.alignment = BoxContainer.ALIGNMENT_END
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.add_child(_stack)


func register_bottom_blocker(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	_prune_invalid_blockers()
	if _bottom_blockers.has(ctrl):
		_schedule_safe_band_refresh()
		return
	_bottom_blockers.append(ctrl)
	var cb_changed := Callable(self, "_on_blocker_changed")
	if not ctrl.is_connected("visibility_changed", cb_changed):
		ctrl.connect("visibility_changed", cb_changed)
	if not ctrl.is_connected("resized", cb_changed):
		ctrl.connect("resized", cb_changed)
	var cb_exit := Callable(self, "_on_blocker_tree_exiting").bind(ctrl)
	if not ctrl.is_connected("tree_exiting", cb_exit):
		ctrl.connect("tree_exiting", cb_exit)
	refresh_safe_band()
	_schedule_safe_band_refresh()


func unregister_bottom_blocker(ctrl: Control) -> void:
	if ctrl != null and is_instance_valid(ctrl):
		var cb_changed := Callable(self, "_on_blocker_changed")
		if ctrl.is_connected("visibility_changed", cb_changed):
			ctrl.disconnect("visibility_changed", cb_changed)
		if ctrl.is_connected("resized", cb_changed):
			ctrl.disconnect("resized", cb_changed)
		var cb_exit := Callable(self, "_on_blocker_tree_exiting").bind(ctrl)
		if ctrl.is_connected("tree_exiting", cb_exit):
			ctrl.disconnect("tree_exiting", cb_exit)
	var idx: int = _bottom_blockers.find(ctrl)
	if idx >= 0:
		_bottom_blockers.remove_at(idx)
	_prune_invalid_blockers()
	refresh_safe_band()
	_schedule_safe_band_refresh()


func _clear_bottom_blockers() -> void:
	var copy: Array[Control] = _bottom_blockers.duplicate()
	for ctrl: Control in copy:
		unregister_bottom_blocker(ctrl)
	_bottom_blockers.clear()


func _prune_invalid_blockers() -> void:
	for i in range(_bottom_blockers.size() - 1, -1, -1):
		var ctrl: Control = _bottom_blockers[i]
		if ctrl == null or not is_instance_valid(ctrl):
			_bottom_blockers.remove_at(i)


func _on_blocker_changed() -> void:
	refresh_safe_band()
	_schedule_safe_band_refresh()


func _on_blocker_tree_exiting(ctrl: Control) -> void:
	unregister_bottom_blocker(ctrl)


func _schedule_safe_band_refresh() -> void:
	if _layout_refresh_queued:
		return
	_layout_refresh_queued = true
	call_deferred("_run_deferred_safe_band_refresh")


func _run_deferred_safe_band_refresh() -> void:
	_layout_refresh_queued = false
	refresh_safe_band()


func is_using_top_fallback() -> bool:
	return _using_top_fallback


func _get_viewport_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp != null:
		var sz: Vector2 = vp.get_visible_rect().size
		if sz.x > 0.0 and sz.y > 0.0:
			return sz
	return Vector2(1280.0, 720.0)


func _get_viewport_height() -> float:
	return _get_viewport_size().y


func _get_caption_card_width() -> float:
	var vp_w: float = _get_viewport_size().x
	return clampf(vp_w - 180.0, 260.0, 740.0)


func _estimate_caption_capacity_height() -> float:
	var font_px: float = float(_get_caption_font_size())
	var per_card_h: float = font_px * 1.6 + 20.0
	return (
		per_card_h * float(MAX_VISIBLE_CAPTIONS)
		+ float(UiThemeFactory.SPACE_SM) * float(MAX_VISIBLE_CAPTIONS - 1)
	)


func _estimate_required_caption_height() -> float:
	var stack_h: float = 0.0
	if _stack != null and is_instance_valid(_stack):
		stack_h = _stack.get_combined_minimum_size().y
	var font_px: float = float(_get_caption_font_size())
	var per_card_h: float = font_px * 1.45 + 18.0
	var count: int = maxi(1, _entries.size())
	var est_h: float = per_card_h * float(count) + float(UiThemeFactory.SPACE_SM) * float(maxi(0, count - 1))
	return maxf(stack_h, est_h)


func refresh_safe_band() -> void:
	if _anchor_box == null or not is_instance_valid(_anchor_box):
		return
	_prune_invalid_blockers()
	var card_w: float = _get_caption_card_width()
	for entry: Dictionary in _entries:
		var card: PanelContainer = entry.get("panel", null) as PanelContainer
		var lbl: Label = entry.get("label", null) as Label
		if card != null and is_instance_valid(card):
			card.custom_minimum_size = Vector2(card_w, 0.0)
		if lbl != null and is_instance_valid(lbl):
			lbl.custom_minimum_size = Vector2(maxf(220.0, card_w - 36.0), 0.0)
	var vp_h: float = _get_viewport_height()
	var clearance: float = float(UiThemeFactory.SPACE_MD)
	var max_blocker_bottom_occupied: float = 0.0
	for ctrl: Control in _bottom_blockers:
		if ctrl == null or not is_instance_valid(ctrl):
			continue
		if not ctrl.is_inside_tree() or not ctrl.is_visible_in_tree():
			continue
		var rect: Rect2 = ctrl.get_global_rect()
		var occupied: float = 0.0
		if rect.size.y > 0.0:
			occupied = clampf(vp_h - rect.position.y, 0.0, vp_h)
		else:
			var min_h: float = ctrl.get_combined_minimum_size().y
			var bottom_gap: float = maxf(0.0, -ctrl.offset_bottom)
			occupied = clampf(bottom_gap + min_h, 0.0, vp_h)
		if occupied > max_blocker_bottom_occupied:
			max_blocker_bottom_occupied = occupied

	var target_bottom_inset: float = DEFAULT_BOTTOM_INSET
	if max_blocker_bottom_occupied > 0.0:
		target_bottom_inset = maxf(DEFAULT_BOTTOM_INSET, max_blocker_bottom_occupied + clearance)

	var needed_h: float = _estimate_required_caption_height()
	var capacity_h: float = maxf(needed_h, _estimate_caption_capacity_height())
	var available_above: float = vp_h - target_bottom_inset - TOP_SAFE_FALLBACK_MARGIN
	var use_top: bool = max_blocker_bottom_occupied > 0.0 and available_above < capacity_h
	_using_top_fallback = use_top

	if use_top:
		while _entries.size() > 1 and _estimate_required_caption_height() > available_above:
			_remove_entry_at(0)
		needed_h = _estimate_required_caption_height()
		_anchor_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
		_anchor_box.grow_vertical = Control.GROW_DIRECTION_END
		_anchor_box.offset_left = 0.0
		_anchor_box.offset_right = 0.0
		_anchor_box.offset_top = TOP_SAFE_FALLBACK_MARGIN
		var max_top_bottom: float = maxf(
			TOP_SAFE_FALLBACK_MARGIN + 40.0, vp_h - target_bottom_inset
		)
		_anchor_box.offset_bottom = minf(max_top_bottom, TOP_SAFE_FALLBACK_MARGIN + needed_h)
		if _center != null and is_instance_valid(_center):
			_center.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if _stack != null and is_instance_valid(_stack):
			_stack.alignment = BoxContainer.ALIGNMENT_BEGIN
		return

	var band_h: float = minf(
		maxf(DEFAULT_BAND_HEIGHT, needed_h),
		maxf(40.0, vp_h - target_bottom_inset - VIEWPORT_EDGE_MARGIN)
	)
	_anchor_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_anchor_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_anchor_box.offset_left = 0.0
	_anchor_box.offset_right = 0.0
	_anchor_box.offset_bottom = -target_bottom_inset
	_anchor_box.offset_top = -(target_bottom_inset + band_h)
	if _center != null and is_instance_valid(_center):
		_center.size_flags_vertical = Control.SIZE_SHRINK_END
	if _stack != null and is_instance_valid(_stack):
		_stack.alignment = BoxContainer.ALIGNMENT_END


func _on_audio_caption_emitted(
	cue_id: String, text: String, category: String, world_pos: Variant, duration: float
) -> void:
	push_caption(cue_id, text, category, world_pos, duration)


func _on_settings_changed() -> void:
	if not _is_captions_enabled():
		clear_captions()
		return
	var sfx_allowed: bool = _is_sfx_captions_enabled()
	for i in range(_entries.size() - 1, -1, -1):
		var cat: String = str(_entries[i].get("category", ""))
		if (cat == "sfx_3d" or cat == "sfx" or cat == "ambient") and not sfx_allowed:
			_remove_entry_at(i)
		else:
			_style_entry(_entries[i])
	refresh_safe_band()
	_schedule_safe_band_refresh()


func _is_captions_enabled() -> bool:
	if has_node("/root/GameState"):
		return bool(get_node("/root/GameState").get("captions_enabled"))
	return false


func _is_sfx_captions_enabled() -> bool:
	if has_node("/root/GameState"):
		return bool(get_node("/root/GameState").get("sfx_captions_enabled"))
	return true


func _get_caption_font_size() -> int:
	var scale_val: float = 1.0
	if has_node("/root/GameState"):
		scale_val = clampf(
			float(get_node("/root/GameState").get("caption_scale")),
			GameState.CAPTION_SCALE_MIN,
			GameState.CAPTION_SCALE_MAX
		)
	return maxi(UiThemeFactory.MIN_FONT_SIZE, int(roundf(float(BASE_FONT_SIZE) * scale_val)))


func _category_color(category: String) -> Color:
	if UiThemeFactory.is_high_contrast():
		match category:
			"voice":
				return UiThemeFactory.COL_HC_FOCUS
			"ambient":
				return UiThemeFactory.COL_WARN
			_:
				return UiThemeFactory.COL_HC_BORDER
	match category:
		"voice":
			return UiThemeFactory.COL_ACCENT
		"sfx_3d", "sfx":
			return UiThemeFactory.COL_CYAN
		"ambient":
			return UiThemeFactory.COL_WARN
		"video":
			return UiThemeFactory.COL_DOSSIER
		_:
			return UiThemeFactory.COL_TEXT


func _format_direction_prefix(world_pos: Variant) -> String:
	if not (world_pos is Vector3):
		return ""
	var vp: Viewport = get_viewport()
	if vp == null:
		return "● "
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null or not is_instance_valid(cam):
		return "● "
	var to_sound: Vector3 = (world_pos as Vector3) - cam.global_position
	var horiz := Vector3(to_sound.x, 0.0, to_sound.z)
	if horiz.length_squared() < 0.01:
		return "● "
	horiz = horiz.normalized()
	var cam_right: Vector3 = cam.global_transform.basis.x
	cam_right.y = 0.0
	if cam_right.length_squared() > 0.0001:
		cam_right = cam_right.normalized()
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() > 0.0001:
		cam_fwd = cam_fwd.normalized()
	var right_dot: float = horiz.dot(cam_right)
	var fwd_dot: float = horiz.dot(cam_fwd)
	if fwd_dot < -0.35:
		if right_dot < -0.35:
			return "◄ DIETRO SX  "
		if right_dot > 0.35:
			return "DIETRO DX ►  "
		return "▼ DIETRO  "
	if right_dot < -0.25:
		return "◄ SX  "
	if right_dot > 0.25:
		return "DX ►  "
	return "● "


func push_caption(
	cue_id: String,
	text: String,
	category: String = "voice",
	world_pos: Variant = null,
	duration: float = DEFAULT_DURATION
) -> bool:
	var clean_text: String = text.strip_edges()
	if clean_text.is_empty():
		return false
	if not _is_captions_enabled():
		return false
	if (category == "sfx_3d" or category == "sfx" or category == "ambient") and not _is_sfx_captions_enabled():
		return false

	var dir_prefix: String = _format_direction_prefix(world_pos) if category == "sfx_3d" else ""
	var display_text: String = dir_prefix + clean_text
	var eff_dur: float = maxf(0.5, duration)

	# Deduplicate active entry with same cue_id + category by refreshing timer and text
	for entry: Dictionary in _entries:
		if str(entry.get("cue_id", "")) == cue_id and str(entry.get("category", "")) == category:
			entry["text"] = display_text
			entry["raw_text"] = clean_text
			entry["remaining"] = eff_dur
			var lbl: Label = entry.get("label", null) as Label
			if lbl != null and is_instance_valid(lbl):
				lbl.text = display_text
			_style_entry(entry)
			(
				caption_displayed
				. emit(
					{
						"cue_id": cue_id,
						"text": display_text,
						"category": category,
						"duration": eff_dur,
					}
				)
			)
			return true

	while _entries.size() >= MAX_VISIBLE_CAPTIONS:
		_remove_entry_at(0)

	var card_w: float = _get_caption_card_width()
	var card := PanelContainer.new()
	card.name = "CaptionCard_" + cue_id
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(card_w, 0)

	var margin := UiThemeFactory.make_margin(14, 6, 14, 6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)

	var lbl := Label.new()
	lbl.name = "CaptionText"
	lbl.text = display_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(maxf(220.0, card_w - 36.0), 0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(lbl)

	if _stack != null and is_instance_valid(_stack):
		_stack.add_child(card)

	var entry: Dictionary = {
		"cue_id": cue_id,
		"category": category,
		"text": display_text,
		"raw_text": clean_text,
		"remaining": eff_dur,
		"panel": card,
		"label": lbl,
	}
	_style_entry(entry)
	_entries.append(entry)
	refresh_safe_band()
	_schedule_safe_band_refresh()
	set_process(true)
	(
		caption_displayed
		. emit(
			{
				"cue_id": cue_id,
				"text": display_text,
				"category": category,
				"duration": eff_dur,
			}
		)
	)
	return true


func _style_entry(entry: Dictionary) -> void:
	var card: PanelContainer = entry.get("panel", null) as PanelContainer
	var lbl: Label = entry.get("label", null) as Label
	var category: String = str(entry.get("category", "voice"))
	var accent: Color = _category_color(category)
	var hc: bool = UiThemeFactory.is_high_contrast()

	if card != null and is_instance_valid(card):
		var sb := StyleBoxFlat.new()
		sb.bg_color = (
			UiThemeFactory.COL_HC_BG
			if hc
			else Color(UiThemeFactory.COL_CRT_BG.r, UiThemeFactory.COL_CRT_BG.g, UiThemeFactory.COL_CRT_BG.b, 0.92)
		)
		sb.border_color = accent
		sb.border_width_left = 4
		sb.border_width_right = 2 if hc else 1
		sb.border_width_top = 2 if hc else 1
		sb.border_width_bottom = 2 if hc else 1
		sb.set_corner_radius_all(4)
		UiThemeFactory.apply_panel_style(card, sb)

	if lbl != null and is_instance_valid(lbl):
		var font_px: int = _get_caption_font_size()
		UiThemeFactory.style_outlined_label(
			lbl, font_px, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT, 2, 1.0
		)


func _remove_entry_at(idx: int) -> void:
	if idx < 0 or idx >= _entries.size():
		return
	var entry: Dictionary = _entries[idx]
	_entries.remove_at(idx)
	var card: PanelContainer = entry.get("panel", null) as PanelContainer
	if card != null and is_instance_valid(card):
		if card.get_parent() != null:
			card.get_parent().remove_child(card)
		card.queue_free()
	if _entries.is_empty():
		set_process(false)
	_schedule_safe_band_refresh()


func clear_captions() -> void:
	while not _entries.is_empty():
		_remove_entry_at(_entries.size() - 1)


func get_active_captions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		(
			out
			. append(
				{
					"cue_id": str(entry.get("cue_id", "")),
					"category": str(entry.get("category", "")),
					"text": str(entry.get("text", "")),
					"remaining": float(entry.get("remaining", 0.0)),
				}
			)
		)
	return out


func get_visible_entry_count() -> int:
	return _entries.size()


func _process(delta: float) -> void:
	if _entries.is_empty():
		set_process(false)
		return
	for i in range(_entries.size() - 1, -1, -1):
		var rem: float = float(_entries[i].get("remaining", 0.0)) - delta
		_entries[i]["remaining"] = rem
		if rem <= 0.0:
			_remove_entry_at(i)
