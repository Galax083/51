extends CanvasLayer

## Shared closed-caption overlay (WCAG 2.2 SC 1.2.1 / 1.2.2, Techniques G87 / G158 / G159).
## Subscribes to AudioManager.caption_emitted and accepts diegetic video monitor captions.
## Non-blocking (MOUSE_FILTER_IGNORE), capped at 3 concurrent stacked entries,
## high-contrast dark backing, configurable caption_scale, and directional 3D SFX cues.

signal caption_displayed(entry: Dictionary)

const MAX_VISIBLE_CAPTIONS: int = 3
const BASE_FONT_SIZE: int = 17
const DEFAULT_DURATION: float = 2.4
const BASE_OFFSET_TOP: float = -240.0
const BASE_OFFSET_BOTTOM: float = -78.0

var _root: Control = null
var _anchor_margin: MarginContainer = null
var _stack: VBoxContainer = null
var _entries: Array[Dictionary] = []
var _bottom_clearances: Dictionary = {}


func _ready() -> void:
	name = "CaptionOverlay"
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_connect_signals()
	set_process(false)


func _exit_tree() -> void:
	_disconnect_signals()
	_bottom_clearances.clear()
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


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "CaptionRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_shared_theme(_root)
	add_child(_root)

	var anchor_box := UiThemeFactory.make_margin(64, 0, 64, 0)
	anchor_box.name = "CaptionAnchorMargin"
	anchor_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor_box.offset_top = BASE_OFFSET_TOP
	anchor_box.offset_bottom = BASE_OFFSET_BOTTOM
	anchor_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(anchor_box)
	_anchor_margin = anchor_box
	_apply_bottom_clearance()

	var center := CenterContainer.new()
	center.name = "CaptionCenter"
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_SHRINK_END
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_box.add_child(center)

	_stack = UiThemeFactory.make_vbox(UiThemeFactory.SPACE_SM)
	_stack.name = "CaptionStack"
	_stack.alignment = BoxContainer.ALIGNMENT_END
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_stack)


func set_bottom_clearance(source_id: String, pixels: float) -> void:
	if source_id.is_empty():
		return
	if pixels <= 0.0:
		clear_bottom_clearance(source_id)
		return
	_bottom_clearances[source_id] = pixels
	_apply_bottom_clearance()


func clear_bottom_clearance(source_id: String) -> void:
	if source_id.is_empty() or not _bottom_clearances.has(source_id):
		return
	_bottom_clearances.erase(source_id)
	_apply_bottom_clearance()


func get_active_bottom_clearance() -> float:
	var max_px: float = 0.0
	for val: Variant in _bottom_clearances.values():
		var px: float = float(val)
		if px > max_px:
			max_px = px
	return max_px


func _apply_bottom_clearance() -> void:
	if _anchor_margin == null or not is_instance_valid(_anchor_margin):
		return
	var clearance: float = get_active_bottom_clearance()
	_anchor_margin.offset_bottom = BASE_OFFSET_BOTTOM - clearance
	_anchor_margin.offset_top = BASE_OFFSET_TOP - clearance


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

	var card := PanelContainer.new()
	card.name = "CaptionCard_" + cue_id
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(260, 0)

	var margin := UiThemeFactory.make_margin(14, 6, 14, 6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(margin)

	var lbl := Label.new()
	lbl.name = "CaptionText"
	lbl.text = display_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(220, 0)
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
		var sb := UiThemeFactory.make_accent_border_box_style(
			Color(UiThemeFactory.COL_CRT_BG.r, UiThemeFactory.COL_CRT_BG.g, UiThemeFactory.COL_CRT_BG.b, 0.92),
			accent,
			4,
			1,
			4
		)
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
