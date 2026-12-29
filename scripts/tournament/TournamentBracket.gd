class_name TournamentBracket
extends RefCounted

## Gestore tabelloni a eliminazione diretta per l'Antico Torneo ShadowSlug (4 / 8 / 12 / 16).

const SUPPORTED_SIZES: Array[int] = [4, 8, 12, 16]

static var _seed_nonce: int = 0


static func generate_run_seed() -> int:
	_seed_nonce += 1
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var mixed: int = (int(Time.get_ticks_usec()) ^ (_seed_nonce * 2654435761) ^ int(rng.randi())) & 0x7FFFFFFF
	if mixed == 0:
		mixed = _seed_nonce + 1
	return mixed


static func _make_match_rng(base_seed: int, salt_a: int, salt_b: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var h: int = (base_seed ^ ((salt_a + 1) * 73856093) ^ ((salt_b + 1) * 19349663)) & 0x7FFFFFFF
	if h == 0:
		h = 1
	rng.seed = h
	return rng


static func _shuffle_string_array(items: Array[String], rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = items.duplicate()
	for i: int in range(out.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: String = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


static func create_bracket(
	size: int,
	player_id: String,
	player_form: String = "",
	difficulty: String = "normal",
	rng_seed: int = 0,
	randomize_bracket: bool = false
) -> Dictionary:
	var n: int = size if SUPPORTED_SIZES.has(size) else 8
	var roster: Array[String] = []
	for rid in GameDatabase.TOURNAMENT_PLAYABLE_IDS:
		roster.append(str(rid))
	if roster.is_empty():
		roster = ["nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"]

	var effective_seed: int = rng_seed
	if randomize_bracket and effective_seed == 0:
		effective_seed = generate_run_seed()
	var use_random: bool = effective_seed != 0
	var rng: RandomNumberGenerator = null
	if use_random:
		rng = RandomNumberGenerator.new()
		rng.seed = effective_seed

	var p_id: String = player_id if roster.has(player_id) else roster[0]
	var participants: Array[String] = [p_id]
	var pool: Array[String] = []
	for rid in roster:
		if rid != p_id:
			pool.append(rid)
	if use_random and not pool.is_empty():
		pool = _shuffle_string_array(pool, rng)
	var cursor := 0
	var active_pool: Array[String] = pool
	while participants.size() < n:
		if use_random and cursor > 0 and (cursor % active_pool.size()) == 0:
			active_pool = _shuffle_string_array(pool, rng)
			if active_pool.size() > 1 and active_pool[0] == participants[participants.size() - 1]:
				var swap_tmp: String = active_pool[0]
				active_pool[0] = active_pool[1]
				active_pool[1] = swap_tmp
		participants.append(active_pool[cursor % active_pool.size()])
		cursor += 1

	var arena_offset: int = 0
	if use_random and not GameDatabase.ARENAS.is_empty():
		arena_offset = rng.randi_range(0, GameDatabase.ARENAS.size() - 1)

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

	var bracket := {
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
	if use_random:
		bracket["rng_seed"] = effective_seed
		bracket["arena_offset"] = arena_offset
	return bracket


static func sanitize_bracket(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var src: Dictionary = raw as Dictionary
	if src.is_empty():
		return {}
	var raw_rounds: Variant = src.get("rounds", [])
	if not (raw_rounds is Array) or (raw_rounds as Array).is_empty():
		return {}
	var sz: int = int(src.get("size", 8))
	if not SUPPORTED_SIZES.has(sz):
		return {}
	var clean_rounds: Array = []
	for r_item: Variant in raw_rounds as Array:
		if not (r_item is Dictionary):
			continue
		var rd: Dictionary = r_item as Dictionary
		var clean_matches: Array = []
		var raw_matches: Variant = rd.get("matches", [])
		if raw_matches is Array:
			for m_item: Variant in raw_matches as Array:
				if not (m_item is Dictionary):
					continue
				var md: Dictionary = m_item as Dictionary
				(
					clean_matches
					. append(
						{
							"a": str(md.get("a", "")),
							"b": str(md.get("b", "")),
							"winner": str(md.get("winner", "")),
						}
					)
				)
		var clean_byes: Array[String] = []
		var raw_byes: Variant = rd.get("byes", [])
		if raw_byes is Array:
			for b_item: Variant in raw_byes as Array:
				clean_byes.append(str(b_item))
		(
			clean_rounds
			. append(
				{
					"label": str(rd.get("label", get_round_label(clean_matches.size()))),
					"matches": clean_matches,
					"byes": clean_byes,
				}
			)
		)
	if clean_rounds.is_empty():
		return {}
	var r_idx: int = clampi(int(src.get("round_index", 0)), 0, clean_rounds.size() - 1)
	var out := {
		"active": bool(src.get("active", false)),
		"completed": bool(src.get("completed", false)),
		"size": sz,
		"player_id": str(src.get("player_id", "nastysean")),
		"player_form": str(src.get("player_form", "")),
		"difficulty": str(src.get("difficulty", "normal")),
		"round_index": r_idx,
		"rounds": clean_rounds,
		"champion": str(src.get("champion", "")),
		"player_eliminated": bool(src.get("player_eliminated", false)),
	}
	var saved_seed: int = int(src.get("rng_seed", 0))
	if saved_seed != 0:
		out["rng_seed"] = saved_seed
	var saved_offset: int = int(src.get("arena_offset", 0))
	if saved_offset != 0:
		out["arena_offset"] = saved_offset
	return out


static func get_round_label(match_count: int) -> String:
	if match_count <= 1:
		return "FINALE"
	if match_count == 2:
		return "SEMIFINALI"
	if match_count == 4:
		return "QUARTI DI FINALE"
	return "OTTAVI / TURNO 1"


static func _pick_arena_for_round(round_index: int, arena_offset: int = 0) -> String:
	if GameDatabase.ARENAS.is_empty():
		return "owl_cave_arena"
	var idx := posmod(round_index + arena_offset, GameDatabase.ARENAS.size())
	return str(GameDatabase.ARENAS[idx].get("id", "owl_cave_arena"))


static func get_next_player_match(bracket: Dictionary) -> Dictionary:
	if bracket.is_empty() or not bool(bracket.get("active", false)):
		return {}
	var r_idx: int = int(bracket.get("round_index", 0))
	var rounds: Array = bracket.get("rounds", [])
	if r_idx < 0 or r_idx >= rounds.size():
		return {}
	var p_id: String = str(bracket.get("player_id", "nastysean"))
	var arena_offset: int = int(bracket.get("arena_offset", 0))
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
				"arena_id": _pick_arena_for_round(r_idx + m_idx, arena_offset),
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
	var run_seed: int = int(bracket.get("rng_seed", 0))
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
			elif run_seed != 0:
				var cpu_rng: RandomNumberGenerator = _make_match_rng(run_seed, r_idx, m_idx)
				w = a if (cpu_rng.randi() % 2 == 0) else b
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
		var sim_round: int = r_idx + 1
		while cur.size() > 1:
			var next_m: Array = []
			var next_w: Array[String] = []
			for i in range(0, cur.size(), 2):
				var ca: String = cur[i]
				var cb: String = cur[i + 1] if (i + 1) < cur.size() else cur[i]
				var cw: String = ca
				if run_seed != 0 and ca != cb:
					var sim_rng: RandomNumberGenerator = _make_match_rng(run_seed, sim_round, i)
					cw = ca if (sim_rng.randi() % 2 == 0) else cb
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
			sim_round += 1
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
