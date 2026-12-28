class_name TournamentBracket
extends RefCounted

## Gestore tabelloni a eliminazione diretta per l'Antico Torneo ShadowSlug (4 / 8 / 12 / 16).

const SUPPORTED_SIZES: Array[int] = [4, 8, 12, 16]


static func create_bracket(
	size: int, player_id: String, player_form: String = "", difficulty: String = "normal"
) -> Dictionary:
	var n: int = size if SUPPORTED_SIZES.has(size) else 8
	var roster: Array[String] = []
	for rid in GameDatabase.TOURNAMENT_PLAYABLE_IDS:
		roster.append(str(rid))
	if roster.is_empty():
		roster = ["nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"]

	var p_id: String = player_id if roster.has(player_id) else roster[0]
	var participants: Array[String] = [p_id]
	var pool: Array[String] = []
	for rid in roster:
		if rid != p_id:
			pool.append(rid)
	var cursor := 0
	while participants.size() < n:
		participants.append(pool[cursor % pool.size()])
		cursor += 1

	var rounds: Array = []
	if n == 12:
		# 4 bye (incluso il player allo slot 0) + 4 match preliminari = 8 ai Quarti
		var byes: Array[String] = []
		for i in range(4):
			byes.append(participants[i])
		var prelim_matches: Array = []
		for i in range(4, 12, 2):
			(
				prelim_matches
				. append(
					{
						"a": participants[i],
						"b": participants[i + 1],
						"winner": "",
					}
				)
			)
		# Mettiamo il player in un match del Turno 1 così gioca subito: scambia slot 0 con slot 4
		var swapped_b: String = str(prelim_matches[0]["b"])
		byes[0] = str(prelim_matches[0]["a"])
		prelim_matches[0]["a"] = p_id
		prelim_matches[0]["b"] = swapped_b
		(
			rounds
			. append(
				{
					"label": "TURNO PRELIMINARE (12)",
					"matches": prelim_matches,
					"byes": byes,
				}
			)
		)
	else:
		var m_list: Array = []
		for i in range(0, n, 2):
			(
				m_list
				. append(
					{
						"a": participants[i],
						"b": participants[i + 1],
						"winner": "",
					}
				)
			)
		(
			rounds
			. append(
				{
					"label": get_round_label(m_list.size()),
					"matches": m_list,
					"byes": [],
				}
			)
		)

	return {
		"active": true,
		"completed": false,
		"size": n,
		"player_id": p_id,
		"player_form": player_form,
		"difficulty": difficulty,
		"round_index": 0,
		"rounds": rounds,
		"champion": "",
		"player_eliminated": false,
	}


static func get_round_label(match_count: int) -> String:
	if match_count <= 1:
		return "FINALE"
	if match_count == 2:
		return "SEMIFINALI"
	if match_count == 4:
		return "QUARTI DI FINALE"
	return "OTTAVI / TURNO 1"


static func _pick_arena_for_round(round_index: int) -> String:
	if GameDatabase.ARENAS.is_empty():
		return "owl_cave_arena"
	var idx := round_index % GameDatabase.ARENAS.size()
	return str(GameDatabase.ARENAS[idx].get("id", "owl_cave_arena"))


static func get_next_player_match(bracket: Dictionary) -> Dictionary:
	if bracket.is_empty() or not bool(bracket.get("active", false)):
		return {}
	var r_idx: int = int(bracket.get("round_index", 0))
	var rounds: Array = bracket.get("rounds", [])
	if r_idx < 0 or r_idx >= rounds.size():
		return {}
	var p_id: String = str(bracket.get("player_id", "nastysean"))
	var round_data: Dictionary = rounds[r_idx]
	var matches: Array = round_data.get("matches", [])
	for m_idx in range(matches.size()):
		var m: Dictionary = matches[m_idx]
		if str(m.get("winner", "")) != "":
			continue
		var a: String = str(m.get("a", ""))
		var b: String = str(m.get("b", ""))
		if a == p_id or b == p_id:
			var opp: String = b if a == p_id else a
			return {
				"round_index": r_idx,
				"match_index": m_idx,
				"player_id": p_id,
				"opponent_id": opp,
				"arena_id": _pick_arena_for_round(r_idx + m_idx),
				"round_label": str(round_data.get("label", get_round_label(matches.size()))),
			}
	return {}


static func report_player_result(bracket: Dictionary, player_won: bool) -> Dictionary:
	if bracket.is_empty() or not bool(bracket.get("active", false)):
		return bracket
	var r_idx: int = int(bracket.get("round_index", 0))
	var rounds: Array = bracket.get("rounds", [])
	if r_idx < 0 or r_idx >= rounds.size():
		return bracket
	var p_id: String = str(bracket.get("player_id", "nastysean"))
	var round_data: Dictionary = rounds[r_idx]
	var matches: Array = round_data.get("matches", [])
	var winners: Array[String] = []

	for m_idx in range(matches.size()):
		var m: Dictionary = matches[m_idx]
		var a: String = str(m.get("a", ""))
		var b: String = str(m.get("b", ""))
		var w: String = str(m.get("winner", ""))
		if w.is_empty():
			if a == p_id or b == p_id:
				var opp: String = b if a == p_id else a
				w = p_id if player_won else opp
				if not player_won:
					bracket["player_eliminated"] = true
			else:
				w = a if ((r_idx + m_idx) % 2 == 0) else b
			m["winner"] = w
			matches[m_idx] = m
		winners.append(w)

	var byes: Array = round_data.get("byes", [])
	for bid in byes:
		winners.append(str(bid))

	round_data["matches"] = matches
	rounds[r_idx] = round_data

	if winners.size() <= 1:
		bracket["champion"] = winners[0] if not winners.is_empty() else ""
		bracket["completed"] = true
		bracket["active"] = false
	elif bool(bracket.get("player_eliminated", false)):
		# Simula i turni restanti fino al campione così la schermata mostra il vincitore finale
		var cur: Array[String] = winners
		while cur.size() > 1:
			var next_m: Array = []
			var next_w: Array[String] = []
			for i in range(0, cur.size(), 2):
				var ca: String = cur[i]
				var cb: String = cur[i + 1] if (i + 1) < cur.size() else cur[i]
				var cw: String = ca
				next_m.append({"a": ca, "b": cb, "winner": cw})
				next_w.append(cw)
			(
				rounds
				. append(
					{
						"label": get_round_label(next_m.size()),
						"matches": next_m,
						"byes": [],
					}
				)
			)
			cur = next_w
		bracket["champion"] = cur[0] if not cur.is_empty() else ""
		bracket["completed"] = true
		bracket["active"] = false
	else:
		var next_matches: Array = []
		for i in range(0, winners.size(), 2):
			var na: String = winners[i]
			var nb: String = winners[i + 1] if (i + 1) < winners.size() else winners[0]
			next_matches.append({"a": na, "b": nb, "winner": ""})
		(
			rounds
			. append(
				{
					"label": get_round_label(next_matches.size()),
					"matches": next_matches,
					"byes": [],
				}
			)
		)
		bracket["round_index"] = r_idx + 1

	bracket["rounds"] = rounds
	return bracket
