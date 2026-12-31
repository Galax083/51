class_name TournamentBracketTree
extends Control

## Lightweight 2D visual elimination bracket tree for Antico Torneo (4 / 8 / 12 / 16).
## Built exclusively with Godot 4.8 Control nodes + UiThemeFactory styles and _draw() connectors.

const COL_WIDTH: float = 214.0
const COL_GAP: float = 34.0
const PAD_X: float = 12.0
const PAD_Y: float = 10.0
const HEADER_H: float = 26.0
const HEADER_GAP: float = 8.0
const MATCH_H: float = 58.0
const BYE_H: float = 42.0
const ROW_PITCH: float = 70.0

var _bracket: Dictionary = {}
var _connectors: Array[Dictionary] = []


func _init() -> void:
	name = "TournamentBracketTree"
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS


func set_bracket(bracket: Dictionary) -> void:
	_bracket = bracket.duplicate(true)
	_rebuild()


func get_card_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for child: Node in get_children():
		if (
			child is PanelContainer
			and (child.name.begins_with("BracketMatch_") or child.name.begins_with("BracketBye_"))
		):
			var ctrl: Control = child as Control
			rects.append(Rect2(ctrl.position, ctrl.size))
	return rects


func _clear_children() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	_connectors.clear()


func _fighter_display_name(fid: String) -> String:
	if fid.is_empty():
		return tr("TOURNAMENT_BRACKET_TBD")
	var ch: Dictionary = GameDatabase.get_character(fid)
	var nm: String = str(ch.get("name", "")).strip_edges()
	if nm.is_empty():
		return fid.to_upper()
	return nm.to_upper()


func _localized_round_header(bracket_size: int, round_idx: int, match_count: int) -> String:
	if bracket_size == 12 and round_idx == 0:
		return tr("TOURNAMENT_BRACKET_ROUND_PRELIM")
	if match_count <= 1:
		return tr("TOURNAMENT_BRACKET_ROUND_FINAL")
	if match_count == 2:
		return tr("TOURNAMENT_BRACKET_ROUND_SF")
	if match_count == 4:
		return tr("TOURNAMENT_BRACKET_ROUND_QF")
	return tr("TOURNAMENT_BRACKET_ROUND_R16")


func _expected_slot_counts(bracket_size: int) -> Array[int]:
	match bracket_size:
		4:
			return [2, 1]
		8:
			return [4, 2, 1]
		12:
			return [8, 4, 2, 1]
		16:
			return [8, 4, 2, 1]
		_:
			return [4, 2, 1]


func _rebuild() -> void:
	_clear_children()
	if _bracket.is_empty():
		custom_minimum_size = Vector2(320.0, 64.0)
		queue_redraw()
		return

	var bracket_size: int = int(_bracket.get("size", 8))
	var player_id: String = str(_bracket.get("player_id", ""))
	var completed: bool = bool(_bracket.get("completed", false))
	var champion: String = str(_bracket.get("champion", ""))
	var rounds: Array = _bracket.get("rounds", [])
	var next_match: Dictionary = TournamentBracket.get_next_player_match(_bracket)
	var next_r: int = int(next_match.get("round_index", -1)) if not next_match.is_empty() else -1
	var next_m: int = int(next_match.get("match_index", -1)) if not next_match.is_empty() else -1

	var slot_counts: Array[int] = _expected_slot_counts(bracket_size)
	var col_count: int = slot_counts.size()
	var col_centers: Array = []
	var col_decided: Array = []
	var col_is_bye: Array = []
	var max_y: float = PAD_Y + HEADER_H + HEADER_GAP

	for r: int in range(col_count):
		var x_left: float = PAD_X + float(r) * (COL_WIDTH + COL_GAP)
		var count: int = slot_counts[r]
		var round_data: Dictionary = rounds[r] if r < rounds.size() and rounds[r] is Dictionary else {}
		var matches: Array = round_data.get("matches", [])
		var byes: Array = round_data.get("byes", [])

		var hdr_text: String = _localized_round_header(bracket_size, r, 4 if (bracket_size == 12 and r == 0) else count)
		var hdr_lbl := UiThemeFactory.make_label(hdr_text, "caption", UiThemeFactory.COL_CYAN, 1.15, false)
		hdr_lbl.name = "BracketRoundHdr_%d" % r
		hdr_lbl.position = Vector2(x_left, PAD_Y)
		hdr_lbl.size = Vector2(COL_WIDTH, HEADER_H)
		hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hdr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hdr_lbl.clip_text = true
		hdr_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(hdr_lbl)

		var centers: Array[float] = []
		var decided_flags: Array[bool] = []
		var bye_flags: Array[bool] = []

		for slot_i: int in range(count):
			var cy: float = 0.0
			if r == 0:
				cy = PAD_Y + HEADER_H + HEADER_GAP + float(slot_i) * ROW_PITCH + MATCH_H * 0.5
			else:
				var prev_centers: Array = col_centers[r - 1]
				var idx_a: int = slot_i * 2
				var idx_b: int = idx_a + 1
				var ya: float = float(prev_centers[idx_a]) if idx_a < prev_centers.size() else 0.0
				var yb: float = float(prev_centers[idx_b]) if idx_b < prev_centers.size() else ya
				cy = (ya + yb) * 0.5
			centers.append(cy)

			var is_bye_slot: bool = bracket_size == 12 and r == 0 and slot_i >= 4
			if is_bye_slot:
				var bye_idx: int = slot_i - 4
				var fighter_id: String = str(byes[bye_idx]) if bye_idx < byes.size() else ""
				var card_y: float = cy - BYE_H * 0.5
				var bye_card: PanelContainer = _build_bye_card(r, bye_idx, fighter_id, player_id)
				bye_card.position = Vector2(x_left, card_y)
				bye_card.size = Vector2(COL_WIDTH, BYE_H)
				add_child(bye_card)
				decided_flags.append(not fighter_id.is_empty())
				bye_flags.append(true)
				max_y = maxf(max_y, card_y + BYE_H)
			else:
				var m_dict: Dictionary = (
					matches[slot_i] if slot_i < matches.size() and matches[slot_i] is Dictionary else {}
				)
				var is_next: bool = r == next_r and slot_i == next_m
				var card_y: float = cy - MATCH_H * 0.5
				var match_card: PanelContainer = _build_match_card(r, slot_i, m_dict, player_id, is_next)
				match_card.position = Vector2(x_left, card_y)
				match_card.size = Vector2(COL_WIDTH, MATCH_H)
				add_child(match_card)
				var w_id: String = str(m_dict.get("winner", ""))
				decided_flags.append(not w_id.is_empty())
				bye_flags.append(false)
				max_y = maxf(max_y, card_y + MATCH_H)

		col_centers.append(centers)
		col_decided.append(decided_flags)
		col_is_bye.append(bye_flags)

	# Build connector geometry between consecutive columns
	for r: int in range(col_count - 1):
		var x1: float = PAD_X + float(r) * (COL_WIDTH + COL_GAP) + COL_WIDTH
		var x2: float = PAD_X + float(r + 1) * (COL_WIDTH + COL_GAP)
		var x_mid: float = (x1 + x2) * 0.5
		var prev_c: Array = col_centers[r]
		var next_c: Array = col_centers[r + 1]
		var prev_d: Array = col_decided[r]
		var prev_b: Array = col_is_bye[r]
		for j: int in range(next_c.size()):
			var idx_a: int = j * 2
			var idx_b: int = idx_a + 1
			if idx_b >= prev_c.size():
				continue
			(
				_connectors
				. append(
					{
						"x1": x1,
						"x_mid": x_mid,
						"x2": x2,
						"y_top": float(prev_c[idx_a]),
						"y_bot": float(prev_c[idx_b]),
						"y_dst": float(next_c[j]),
						"top_decided": bool(prev_d[idx_a]),
						"bot_decided": bool(prev_d[idx_b]),
						"top_bye": bool(prev_b[idx_a]),
						"bot_bye": bool(prev_b[idx_b]),
					}
				)
			)

	# Champion callout directly beneath the Final match card when completed
	if completed and not champion.is_empty() and not col_centers.is_empty():
		var final_col: int = col_count - 1
		var final_x: float = PAD_X + float(final_col) * (COL_WIDTH + COL_GAP)
		var final_centers: Array = col_centers[final_col]
		var final_bottom: float = (float(final_centers[0]) + MATCH_H * 0.5) if not final_centers.is_empty() else max_y
		var champ_y: float = final_bottom + 10.0
		var champ_h: float = 34.0
		var champ_panel: PanelContainer = UiThemeFactory.make_styled_panel(
			UiThemeFactory.make_panel_style(UiThemeFactory.COL_WARN, Color(0.14, 0.12, 0.04, 0.94), 2, 8, 8, 4)
		)
		champ_panel.name = "BracketChampionBadge"
		champ_panel.focus_mode = Control.FOCUS_NONE
		champ_panel.position = Vector2(final_x, champ_y)
		champ_panel.size = Vector2(COL_WIDTH, champ_h)
		var champ_lbl := UiThemeFactory.make_label(
			"★ %s: %s" % [tr("TOURNAMENT_BRACKET_CHAMPION_HEADER"), _fighter_display_name(champion)],
			"caption",
			UiThemeFactory.COL_WARN,
			1.1,
			false
		)
		champ_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		champ_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		champ_lbl.clip_text = true
		champ_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		champ_panel.add_child(champ_lbl)
		add_child(champ_panel)
		max_y = maxf(max_y, champ_y + champ_h)

	var total_w: float = PAD_X * 2.0 + float(col_count) * COL_WIDTH + float(maxi(0, col_count - 1)) * COL_GAP
	var total_h: float = max_y + PAD_Y
	custom_minimum_size = Vector2(total_w, total_h)
	size = custom_minimum_size
	queue_redraw()


func _build_bye_card(round_idx: int, bye_idx: int, fighter_id: String, player_id: String) -> PanelContainer:
	var is_player: bool = not fighter_id.is_empty() and fighter_id == player_id
	var border_col: Color = UiThemeFactory.COL_ACCENT if is_player else UiThemeFactory.COL_CYAN
	var bg_col: Color = Color(0.05, 0.14, 0.16, 0.92)
	var card := UiThemeFactory.make_styled_panel(UiThemeFactory.make_panel_style(border_col, bg_col, 1, 8, 8, 4))
	card.name = "BracketBye_r%d_b%d" % [round_idx, bye_idx]
	card.focus_mode = Control.FOCUS_NONE

	var hb := UiThemeFactory.make_hbox(6)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(hb)

	var name_col: Color = UiThemeFactory.COL_ACCENT if is_player else UiThemeFactory.COL_TEXT
	var nm_lbl := UiThemeFactory.make_label(_fighter_display_name(fighter_id), "caption", name_col, 1.1, false)
	nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm_lbl.clip_text = true
	nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hb.add_child(nm_lbl)

	var badge := UiThemeFactory.make_label(
		"[%s]" % tr("TOURNAMENT_BRACKET_BYE_BADGE"), "caption", UiThemeFactory.COL_CYAN, 1.0, false
	)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	hb.add_child(badge)

	return card


func _build_match_card(
	round_idx: int, match_idx: int, m_dict: Dictionary, player_id: String, is_next_match: bool
) -> PanelContainer:
	var a_id: String = str(m_dict.get("a", ""))
	var b_id: String = str(m_dict.get("b", ""))
	var winner_id: String = str(m_dict.get("winner", ""))
	var has_winner: bool = not winner_id.is_empty()

	var border_col: Color = UiThemeFactory.COL_BORDER_NEUTRAL
	var bg_col: Color = UiThemeFactory.COL_FLAT_PANEL_BG
	var border_w: int = 1
	if is_next_match:
		border_col = UiThemeFactory.COL_ACCENT
		bg_col = Color(0.06, 0.20, 0.12, 0.96)
		border_w = 2
	elif has_winner:
		border_col = UiThemeFactory.COL_ACCENT_DIM
		bg_col = Color(0.04, 0.11, 0.08, 0.94)

	var card := UiThemeFactory.make_styled_panel(UiThemeFactory.make_panel_style(border_col, bg_col, border_w, 8, 8, 4))
	card.name = "BracketMatch_r%d_m%d" % [round_idx, match_idx]
	card.focus_mode = Control.FOCUS_NONE

	var vb := UiThemeFactory.make_vbox(2)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	vb.add_child(_build_fighter_row(a_id, winner_id, player_id, is_next_match and a_id == player_id))
	vb.add_child(_build_fighter_row(b_id, winner_id, player_id, is_next_match and b_id == player_id))
	return card


func _build_fighter_row(
	fighter_id: String, winner_id: String, player_id: String, show_next_badge: bool
) -> HBoxContainer:
	var hb := UiThemeFactory.make_hbox(4)
	var is_winner: bool = not winner_id.is_empty() and fighter_id == winner_id
	var is_loser: bool = not winner_id.is_empty() and fighter_id != winner_id
	var is_player: bool = not fighter_id.is_empty() and fighter_id == player_id

	var txt_col: Color = UiThemeFactory.COL_TEXT
	var prefix: String = ""
	if fighter_id.is_empty():
		txt_col = UiThemeFactory.COL_MUTED
	elif is_winner:
		txt_col = UiThemeFactory.COL_ACCENT
		prefix = "✓ "
	elif is_loser:
		txt_col = UiThemeFactory.COL_MUTED
	elif is_player:
		txt_col = UiThemeFactory.COL_CYAN

	var nm_lbl := UiThemeFactory.make_label(prefix + _fighter_display_name(fighter_id), "caption", txt_col, 1.05, false)
	nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm_lbl.clip_text = true
	nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hb.add_child(nm_lbl)

	if show_next_badge:
		var nxt_lbl := UiThemeFactory.make_label(
			"▶ %s" % tr("TOURNAMENT_BRACKET_NEXT_BADGE"), "caption", UiThemeFactory.COL_ACCENT, 1.0, false
		)
		nxt_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
		hb.add_child(nxt_lbl)
	elif is_winner:
		var win_lbl := UiThemeFactory.make_label(
			tr("TOURNAMENT_BRACKET_WINNER_BADGE"), "caption", UiThemeFactory.COL_ACCENT_SOFT, 1.0, false
		)
		win_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
		hb.add_child(win_lbl)

	return hb


func _draw() -> void:
	if _connectors.is_empty():
		return
	var hc: bool = UiThemeFactory.is_high_contrast()
	var col_idle: Color = UiThemeFactory.COL_HC_BORDER if hc else Color(0.361, 0.902, 0.361, 0.34)
	var col_win: Color = UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_ACCENT
	var col_bye: Color = UiThemeFactory.COL_HC_BORDER if hc else UiThemeFactory.COL_CYAN
	var col_partial: Color = UiThemeFactory.COL_HC_FOCUS if hc else Color(0.361, 0.902, 0.361, 0.68)

	for c: Dictionary in _connectors:
		var x1: float = float(c["x1"])
		var x_mid: float = float(c["x_mid"])
		var x2: float = float(c["x2"])
		var y_top: float = float(c["y_top"])
		var y_bot: float = float(c["y_bot"])
		var y_dst: float = float(c["y_dst"])
		var top_d: bool = bool(c["top_decided"])
		var bot_d: bool = bool(c["bot_decided"])
		var top_b: bool = bool(c["top_bye"])
		var bot_b: bool = bool(c["bot_bye"])

		var top_col: Color = col_bye if top_b else (col_win if top_d else col_idle)
		var bot_col: Color = col_bye if bot_b else (col_win if bot_d else col_idle)
		var mid_col: Color = col_win if (top_d and bot_d) else (col_partial if (top_d or bot_d) else col_idle)

		draw_line(Vector2(x1, y_top), Vector2(x_mid, y_top), top_col, 2.0, true)
		draw_line(Vector2(x1, y_bot), Vector2(x_mid, y_bot), bot_col, 2.0, true)
		draw_line(Vector2(x_mid, y_top), Vector2(x_mid, y_bot), mid_col, 2.0, true)
		draw_line(Vector2(x_mid, y_dst), Vector2(x2, y_dst), mid_col, 2.0, true)
