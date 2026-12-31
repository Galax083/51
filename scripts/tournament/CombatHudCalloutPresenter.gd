class_name CombatHudCalloutPresenter
extends RefCounted

## Reusable combat HUD presenter owning P1 and P2/CPU combo panels, live damage
## scaling readouts, preallocated side-lane callout feeds (FIRST ATTACK,
## COUNTER HIT, PUNISH, GUARD BREAK, CLASH), round first-attack tracking, and
## PERFECT K.O.! banner evaluation with zero per-frame allocations.

const CALLOUT_POOL_SIZE: int = 4
const COMPACT_CALLOUT_POOL_SIZE: int = 2
const COMBO_DISPLAY_DURATION: float = 2.4
const CALLOUT_BASE_DURATION: float = 1.15
const POP_SCALE_COMBO: Vector2 = Vector2(1.14, 1.14)
const POP_SCALE_CALLOUT: Vector2 = Vector2(1.12, 1.12)
const POP_TWEEN_DURATION: float = 0.14

var _compact_mode: bool = false
var _round_first_attack_awarded: bool = false

var _callout_styles: Dictionary = {}
var _callout_colors: Dictionary = {}

var _p1_combo_panel: PanelContainer = null
var _p1_combo_lbl: Label = null
var _p1_combo_dmg_lbl: Label = null
var _p1_combo_scaling_lbl: Label = null
var _p1_combo_tween: Tween = null
var _p1_combo_hits: int = 0
var _p1_combo_damage: float = 0.0
var _p1_combo_timer: float = 0.0
var _p1_callout_lane: VBoxContainer = null
var _p1_callout_pool: Array[Dictionary] = []

var _p2_combo_panel: PanelContainer = null
var _p2_combo_lbl: Label = null
var _p2_combo_dmg_lbl: Label = null
var _p2_combo_scaling_lbl: Label = null
var _p2_combo_tween: Tween = null
var _p2_combo_hits: int = 0
var _p2_combo_damage: float = 0.0
var _p2_combo_timer: float = 0.0
var _p2_callout_lane: VBoxContainer = null
var _p2_callout_pool: Array[Dictionary] = []

var _p1_has_pending_telemetry: bool = false
var _p1_pending_scaling: float = 1.0
var _p1_pending_hit_state: FighterSimulation.HitState = FighterSimulation.HitState.NORMAL
var _p1_pending_blocked: bool = false

var _p2_has_pending_telemetry: bool = false
var _p2_pending_scaling: float = 1.0
var _p2_pending_hit_state: FighterSimulation.HitState = FighterSimulation.HitState.NORMAL
var _p2_pending_blocked: bool = false


func setup(left_col: VBoxContainer, right_col: VBoxContainer, compact_mode: bool = false) -> void:
	_compact_mode = compact_mode
	_round_first_attack_awarded = false
	_init_callout_styles()
	var pool_size: int = COMPACT_CALLOUT_POOL_SIZE if _compact_mode else CALLOUT_POOL_SIZE
	var combo_font_size: int = 20 if _compact_mode else 26

	if left_col != null:
		var p1_bundle: Dictionary = _build_combo_panel(
			left_col,
			"ComboDamagePanel",
			"ComboScalingLabel",
			UiThemeFactory.COL_WARN,
			Color(0.06, 0.045, 0.025, 0.84),
			combo_font_size,
			false
		)
		_p1_combo_panel = p1_bundle["panel"] as PanelContainer
		_p1_combo_lbl = p1_bundle["combo_lbl"] as Label
		_p1_combo_dmg_lbl = p1_bundle["dmg_lbl"] as Label
		_p1_combo_scaling_lbl = p1_bundle["scaling_lbl"] as Label
		_p1_callout_pool = _build_callout_lane(left_col, "P1CalloutLane", false, pool_size)

	if right_col != null:
		var p2_bundle: Dictionary = _build_combo_panel(
			right_col,
			"P2ComboDamagePanel",
			"P2ComboScalingLabel",
			UiThemeFactory.COL_DANGER,
			Color(0.06, 0.025, 0.035, 0.84),
			combo_font_size,
			true
		)
		_p2_combo_panel = p2_bundle["panel"] as PanelContainer
		_p2_combo_lbl = p2_bundle["combo_lbl"] as Label
		_p2_combo_dmg_lbl = p2_bundle["dmg_lbl"] as Label
		_p2_combo_scaling_lbl = p2_bundle["scaling_lbl"] as Label
		_p2_callout_pool = _build_callout_lane(right_col, "P2CalloutLane", true, pool_size)


func record_hit_telemetry(
	is_enemy_attacker: bool, combo_scaling: float, hit_state: FighterSimulation.HitState, is_blocked: bool
) -> void:
	if is_enemy_attacker:
		_p2_has_pending_telemetry = true
		_p2_pending_scaling = combo_scaling
		_p2_pending_hit_state = hit_state
		_p2_pending_blocked = is_blocked
	else:
		_p1_has_pending_telemetry = true
		_p1_pending_scaling = combo_scaling
		_p1_pending_hit_state = hit_state
		_p1_pending_blocked = is_blocked


func record_hit(
	is_enemy_attacker: bool,
	combo_hits: int,
	dmg: float,
	fallback_scaling: float,
	fallback_hit_state: FighterSimulation.HitState,
	is_blocked: bool
) -> Dictionary:
	var scaling_val: float = fallback_scaling
	var hit_state: FighterSimulation.HitState = fallback_hit_state
	var effective_blocked: bool = is_blocked

	if is_enemy_attacker:
		if _p2_has_pending_telemetry:
			scaling_val = _p2_pending_scaling
			hit_state = _p2_pending_hit_state
			effective_blocked = _p2_pending_blocked
			_p2_has_pending_telemetry = false
	else:
		if _p1_has_pending_telemetry:
			scaling_val = _p1_pending_scaling
			hit_state = _p1_pending_hit_state
			effective_blocked = _p1_pending_blocked
			_p1_has_pending_telemetry = false

	var scaling_pct: int = int(roundf(clampf(scaling_val, 0.0, 1.0) * 100.0))
	if effective_blocked:
		return {
			"hits": _p2_combo_hits if is_enemy_attacker else _p1_combo_hits,
			"damage": _p2_combo_damage if is_enemy_attacker else _p1_combo_damage,
			"scaling_pct": scaling_pct,
		}

	var updated_hits: int = combo_hits
	var updated_dmg: float = dmg
	if is_enemy_attacker:
		if combo_hits <= 1:
			_p2_combo_damage = dmg
		else:
			_p2_combo_damage += dmg
		_p2_combo_hits = combo_hits
		_p2_combo_timer = COMBO_DISPLAY_DURATION
		updated_hits = _p2_combo_hits
		updated_dmg = _p2_combo_damage
		_apply_combo_panel_update(
			_p2_combo_panel,
			_p2_combo_lbl,
			_p2_combo_dmg_lbl,
			_p2_combo_scaling_lbl,
			true,
			_p2_combo_hits,
			_p2_combo_damage,
			scaling_pct
		)
	else:
		if combo_hits <= 1:
			_p1_combo_damage = dmg
		else:
			_p1_combo_damage += dmg
		_p1_combo_hits = combo_hits
		_p1_combo_timer = COMBO_DISPLAY_DURATION
		updated_hits = _p1_combo_hits
		updated_dmg = _p1_combo_damage
		_apply_combo_panel_update(
			_p1_combo_panel,
			_p1_combo_lbl,
			_p1_combo_dmg_lbl,
			_p1_combo_scaling_lbl,
			false,
			_p1_combo_hits,
			_p1_combo_damage,
			scaling_pct
		)

	var play_accent_cue: bool = false
	if not _round_first_attack_awarded:
		_round_first_attack_awarded = true
		push_callout(is_enemy_attacker, "first_attack", "FIRST ATTACK")
		play_accent_cue = true
	if hit_state == FighterSimulation.HitState.COUNTER:
		push_callout(is_enemy_attacker, "counter", "COUNTER HIT")
		play_accent_cue = true
	elif hit_state == FighterSimulation.HitState.PUNISH:
		push_callout(is_enemy_attacker, "punish", "PUNISH")
		play_accent_cue = true

	if play_accent_cue:
		AudioManager.play_sfx("ui_beep")

	return {
		"hits": updated_hits,
		"damage": updated_dmg,
		"scaling_pct": scaling_pct,
	}


func push_guard_break(is_enemy_attacker: bool) -> void:
	push_callout(is_enemy_attacker, "guard_break", "GUARD BREAK!")


func push_clash() -> void:
	push_callout(false, "clash", "CLASH!")
	if not _p2_callout_pool.is_empty():
		push_callout(true, "clash", "CLASH!")


func push_callout(is_enemy: bool, callout_id: String, text: String) -> void:
	var pool: Array[Dictionary] = _p2_callout_pool if is_enemy else _p1_callout_pool
	if pool.is_empty():
		return
	var target_idx: int = -1
	var min_timer: float = INF
	for i: int in range(pool.size()):
		var entry: Dictionary = pool[i]
		var panel: PanelContainer = entry["panel"] as PanelContainer
		var rem: float = float(entry["timer"])
		if panel != null and (not panel.visible or rem <= 0.0):
			target_idx = i
			break
		if rem < min_timer:
			min_timer = rem
			target_idx = i
	if target_idx < 0:
		return
	var slot: Dictionary = pool[target_idx]
	var badge: PanelContainer = slot["panel"] as PanelContainer
	var lbl: Label = slot["label"] as Label
	if badge == null or not is_instance_valid(badge) or lbl == null or not is_instance_valid(lbl):
		return
	var style: StyleBox = _callout_styles.get(callout_id, _callout_styles.get("first_attack")) as StyleBox
	var col: Color = _callout_colors.get(callout_id, UiThemeFactory.COL_WARN)
	UiThemeFactory.apply_panel_style(badge, style)
	UiThemeFactory.set_text_color(lbl, col)
	lbl.text = text
	badge.visible = true
	badge.modulate = Color.WHITE
	badge.scale = Vector2.ONE
	var dur: float = GameState.get_banner_duration(CALLOUT_BASE_DURATION)
	slot["timer"] = dur
	slot["duration"] = dur
	var prev_tw: Tween = slot["tween"] as Tween
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()
	slot["tween"] = null
	if badge.is_inside_tree() and not GameState.reduce_flash_enabled:
		badge.pivot_offset = badge.size * 0.5
		badge.scale = POP_SCALE_CALLOUT
		var tw: Tween = badge.create_tween()
		tw.tween_property(badge, "scale", Vector2.ONE, POP_TWEEN_DURATION)
		slot["tween"] = tw


func tick(delta: float) -> int:
	var expired_mask: int = 0
	if _p1_combo_timer > 0.0:
		_p1_combo_timer -= delta
		if _p1_combo_timer <= 0.0:
			_p1_combo_timer = 0.0
			_p1_combo_damage = 0.0
			_p1_combo_hits = 0
			_hide_combo_panel(_p1_combo_panel, _p1_combo_scaling_lbl, false)
			expired_mask |= 1

	if _p2_combo_timer > 0.0:
		_p2_combo_timer -= delta
		if _p2_combo_timer <= 0.0:
			_p2_combo_timer = 0.0
			_p2_combo_damage = 0.0
			_p2_combo_hits = 0
			_hide_combo_panel(_p2_combo_panel, _p2_combo_scaling_lbl, true)
			expired_mask |= 2

	_tick_callout_lane(_p1_callout_pool, delta)
	_tick_callout_lane(_p2_callout_pool, delta)
	return expired_mask


func reset_round() -> void:
	_round_first_attack_awarded = false
	_p1_combo_hits = 0
	_p1_combo_damage = 0.0
	_p1_combo_timer = 0.0
	_p2_combo_hits = 0
	_p2_combo_damage = 0.0
	_p2_combo_timer = 0.0
	_p1_has_pending_telemetry = false
	_p1_pending_scaling = 1.0
	_p1_pending_hit_state = FighterSimulation.HitState.NORMAL
	_p1_pending_blocked = false
	_p2_has_pending_telemetry = false
	_p2_pending_scaling = 1.0
	_p2_pending_hit_state = FighterSimulation.HitState.NORMAL
	_p2_pending_blocked = false
	_hide_combo_panel(_p1_combo_panel, _p1_combo_scaling_lbl, false)
	_hide_combo_panel(_p2_combo_panel, _p2_combo_scaling_lbl, true)
	_clear_callout_pool(_p1_callout_pool)
	_clear_callout_pool(_p2_callout_pool)


func is_fighter_full_hp(f: FighterActor) -> bool:
	if f == null or not is_instance_valid(f) or f.sim == null:
		return false
	var max_hp_v: float = maxf(1.0, f.sim.max_hp)
	return f.sim.hp >= max_hp_v - 0.01 and f.hp >= max_hp_v - 0.01


func apply_ko_banner(banner_lbl: Label, winner: FighterActor, winner_label: String, is_double_ko: bool) -> bool:
	if banner_lbl == null or not is_instance_valid(banner_lbl):
		return false
	if is_double_ko:
		reset_banner_style(banner_lbl)
		banner_lbl.text = "DOUBLE K.O.!"
		banner_lbl.visible = true
		return false
	var is_perfect: bool = is_fighter_full_hp(winner)
	if is_perfect:
		UiThemeFactory.style_outlined_label(banner_lbl, 52, UiThemeFactory.COL_WARN, 7)
		banner_lbl.text = "PERFECT K.O.! — PUNTO %s" % winner_label
	else:
		reset_banner_style(banner_lbl)
		banner_lbl.text = "K.O.! — PUNTO %s" % winner_label
	banner_lbl.visible = true
	return is_perfect


func reset_banner_style(banner_lbl: Label) -> void:
	if banner_lbl == null or not is_instance_valid(banner_lbl):
		return
	UiThemeFactory.style_outlined_label(banner_lbl, 48, UiThemeFactory.COL_ACCENT, 6)


func get_p1_combo_panel() -> PanelContainer:
	return _p1_combo_panel


func get_p1_combo_label() -> Label:
	return _p1_combo_lbl


func get_p1_combo_damage_label() -> Label:
	return _p1_combo_dmg_lbl


func get_p1_combo_scaling_label() -> Label:
	return _p1_combo_scaling_lbl


func get_p2_combo_panel() -> PanelContainer:
	return _p2_combo_panel


func get_p2_combo_label() -> Label:
	return _p2_combo_lbl


func get_p2_combo_damage_label() -> Label:
	return _p2_combo_dmg_lbl


func get_p2_combo_scaling_label() -> Label:
	return _p2_combo_scaling_lbl


func get_p1_combo_hits() -> int:
	return _p1_combo_hits


func get_p2_combo_hits() -> int:
	return _p2_combo_hits


func is_compact_mode() -> bool:
	return _compact_mode


func is_first_attack_awarded() -> bool:
	return _round_first_attack_awarded


func get_callout_pool_size(is_enemy: bool) -> int:
	return _p2_callout_pool.size() if is_enemy else _p1_callout_pool.size()


func _init_callout_styles() -> void:
	var pad_x: int = 8 if _compact_mode else 10
	var pad_y: int = 2 if _compact_mode else 4
	_callout_colors = {
		"first_attack": UiThemeFactory.COL_WARN,
		"counter": UiThemeFactory.COL_DANGER,
		"punish": UiThemeFactory.COL_ACCENT,
		"guard_break": UiThemeFactory.COL_WARN,
		"clash": UiThemeFactory.COL_CYAN,
	}
	_callout_styles = {
		"first_attack":
		UiThemeFactory.make_accent_border_box_style(
			Color(0.08, 0.06, 0.02, 0.88), UiThemeFactory.COL_WARN, 4, 2, 4, pad_x, pad_y
		),
		"counter":
		UiThemeFactory.make_accent_border_box_style(
			Color(0.09, 0.025, 0.035, 0.88), UiThemeFactory.COL_DANGER, 4, 2, 4, pad_x, pad_y
		),
		"punish":
		UiThemeFactory.make_accent_border_box_style(
			Color(0.025, 0.065, 0.09, 0.88), UiThemeFactory.COL_ACCENT, 4, 2, 4, pad_x, pad_y
		),
		"guard_break":
		UiThemeFactory.make_accent_border_box_style(
			Color(0.10, 0.055, 0.015, 0.90), UiThemeFactory.COL_WARN, 4, 2, 4, pad_x, pad_y
		),
		"clash":
		UiThemeFactory.make_accent_border_box_style(
			Color(0.02, 0.075, 0.10, 0.90), UiThemeFactory.COL_CYAN, 4, 2, 4, pad_x, pad_y
		),
	}


func _build_combo_panel(
	parent: VBoxContainer,
	panel_name: String,
	scaling_label_name: String,
	accent_col: Color,
	bg_col: Color,
	combo_font_size: int,
	align_right: bool
) -> Dictionary:
	var panel: PanelContainer = UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_dark_glass_panel_style(accent_col, bg_col, 1)
	)
	panel.name = panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	parent.add_child(panel)

	var vb: VBoxContainer = UiThemeFactory.make_vbox(0 if _compact_mode else 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)

	var combo_lbl := Label.new()
	if align_right:
		combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiThemeFactory.style_combo_label(combo_lbl, combo_font_size, accent_col)
	vb.add_child(combo_lbl)

	var dmg_lbl: Label = UiThemeFactory.make_label(
		"", "caption" if _compact_mode else "label", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	if align_right:
		dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(dmg_lbl)

	var scaling_lbl: Label = UiThemeFactory.make_label(
		"", "caption", accent_col, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
	)
	scaling_lbl.name = scaling_label_name
	if align_right:
		scaling_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(scaling_lbl)

	return {
		"panel": panel,
		"combo_lbl": combo_lbl,
		"dmg_lbl": dmg_lbl,
		"scaling_lbl": scaling_lbl,
	}


func _build_callout_lane(
	parent: VBoxContainer, lane_name: String, align_right: bool, pool_size: int
) -> Array[Dictionary]:
	var lane: VBoxContainer = UiThemeFactory.make_vbox(2 if _compact_mode else 4)
	lane.name = lane_name
	lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lane.size_flags_horizontal = Control.SIZE_SHRINK_END if align_right else Control.SIZE_SHRINK_BEGIN
	parent.add_child(lane)
	if align_right:
		_p2_callout_lane = lane
	else:
		_p1_callout_lane = lane

	var default_style: StyleBox = _callout_styles.get("first_attack") as StyleBox
	var lbl_role: String = "caption" if _compact_mode else "label"
	var pool: Array[Dictionary] = []
	for idx: int in range(pool_size):
		var badge: PanelContainer = UiThemeFactory.make_styled_panel(default_style)
		badge.name = "%sBadge%d" % [lane_name, idx]
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_horizontal = Control.SIZE_SHRINK_END if align_right else Control.SIZE_SHRINK_BEGIN
		badge.visible = false

		var lbl: Label = UiThemeFactory.make_label(
			"", lbl_role, UiThemeFactory.COL_WARN, UiThemeFactory.HUD_MAX_TEXT_SCALE, false
		)
		lbl.name = "%sLabel%d" % [lane_name, idx]
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if align_right else HORIZONTAL_ALIGNMENT_LEFT
		badge.add_child(lbl)
		lane.add_child(badge)

		(
			pool
			. append(
				{
					"panel": badge,
					"label": lbl,
					"timer": 0.0,
					"duration": 0.0,
					"tween": null,
				}
			)
		)
	return pool


func _apply_combo_panel_update(
	panel: PanelContainer,
	combo_lbl: Label,
	dmg_lbl: Label,
	scaling_lbl: Label,
	is_enemy: bool,
	hits: int,
	damage: float,
	scaling_pct: int
) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	if combo_lbl != null and is_instance_valid(combo_lbl):
		combo_lbl.text = "%d HIT COMBO" % hits if hits >= 2 else "COLPO!"
	if dmg_lbl != null and is_instance_valid(dmg_lbl):
		dmg_lbl.text = "DAMAGE: %d HP" % int(roundf(damage))
	if scaling_lbl != null and is_instance_valid(scaling_lbl):
		scaling_lbl.text = "SCALING: %d%%" % scaling_pct
	panel.visible = true
	panel.scale = Vector2.ONE
	var prev_tw: Tween = _p2_combo_tween if is_enemy else _p1_combo_tween
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()
	if is_enemy:
		_p2_combo_tween = null
	else:
		_p1_combo_tween = null
	if panel.is_inside_tree() and not GameState.reduce_flash_enabled:
		panel.pivot_offset = panel.size * 0.5
		panel.scale = POP_SCALE_COMBO
		var tw: Tween = panel.create_tween()
		tw.tween_property(panel, "scale", Vector2.ONE, POP_TWEEN_DURATION)
		if is_enemy:
			_p2_combo_tween = tw
		else:
			_p1_combo_tween = tw


func _hide_combo_panel(panel: PanelContainer, scaling_lbl: Label, is_enemy: bool) -> void:
	var prev_tw: Tween = _p2_combo_tween if is_enemy else _p1_combo_tween
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()
	if is_enemy:
		_p2_combo_tween = null
	else:
		_p1_combo_tween = null
	if panel != null and is_instance_valid(panel):
		panel.visible = false
		panel.scale = Vector2.ONE
	if scaling_lbl != null and is_instance_valid(scaling_lbl):
		scaling_lbl.text = ""


func _tick_callout_lane(pool: Array[Dictionary], delta: float) -> void:
	for entry: Dictionary in pool:
		var rem: float = float(entry["timer"])
		if rem <= 0.0:
			continue
		rem -= delta
		if rem <= 0.0:
			entry["timer"] = 0.0
			entry["duration"] = 0.0
			var tw: Tween = entry["tween"] as Tween
			if tw != null and tw.is_valid():
				tw.kill()
			entry["tween"] = null
			var badge: PanelContainer = entry["panel"] as PanelContainer
			var lbl: Label = entry["label"] as Label
			if badge != null and is_instance_valid(badge):
				badge.visible = false
				badge.scale = Vector2.ONE
				badge.modulate = Color.WHITE
			if lbl != null and is_instance_valid(lbl):
				lbl.text = ""
		else:
			entry["timer"] = rem


func _clear_callout_pool(pool: Array[Dictionary]) -> void:
	for entry: Dictionary in pool:
		entry["timer"] = 0.0
		entry["duration"] = 0.0
		var tw: Tween = entry["tween"] as Tween
		if tw != null and tw.is_valid():
			tw.kill()
		entry["tween"] = null
		var badge: PanelContainer = entry["panel"] as PanelContainer
		var lbl: Label = entry["label"] as Label
		if badge != null and is_instance_valid(badge):
			badge.visible = false
			badge.scale = Vector2.ONE
			badge.modulate = Color.WHITE
		if lbl != null and is_instance_valid(lbl):
			lbl.text = ""
