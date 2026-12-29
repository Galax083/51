class_name CombatDatabase
extends RefCounted

## Database unificato v0.6 del combat system a 4 pulsanti + combo + Presa + Super/Rage.
## Unisce il moveset 4 pulsanti v0.6 (melee, dash, aoe, projectile burst, beam, trap, pull, grab)
## con metadati v5.1.4 (archetype, passive_label, weapon_id, heal_self, pull_victim) e la tabella
## UNLOCKABLE_COMBOS sbloccabile con Punti Combo in Story Mode e ~Nuovo Mondo~.

const STATUS_META: Dictionary = {
	"BLEED":
	{
		"label": "SANGUINAMENTO",
		"short": "BLEED",
		"color": Color("#ff2442"),
		"dur": 4.2,
		"tick_dmg": 28.0,
		"tick_int": 0.75
	},
	"BURN":
	{
		"label": "USTIONE PLASMA",
		"short": "BURN",
		"color": Color("#ff7b1c"),
		"dur": 3.5,
		"tick_dmg": 35.0,
		"tick_int": 0.68
	},
	"SHOCK": {"label": "SHOCK ELETTRICO", "short": "SHOCK", "color": Color("#5ce1ff"), "dur": 3.0, "slow": 0.62},
	"CURSE": {"label": "MALEDIZIONE", "short": "CURSE", "color": Color("#b466ff"), "dur": 4.8, "dmg_taken_mult": 1.30},
	"ARMOR_BREAK":
	{"label": "GUARDIA SPEZZATA", "short": "BREAK", "color": Color("#ffb833"), "dur": 2.6, "no_block": true},
	"POISON":
	{
		"label": "SPORE TOSSICHE",
		"short": "POISON",
		"color": Color("#52ff4d"),
		"dur": 4.5,
		"tick_dmg": 24.0,
		"tick_int": 0.8,
		"atk_mult": 0.78
	},
	"STUN": {"label": "STORDITO", "short": "STUN", "color": Color("#fff066"), "dur": 1.15, "locked": true},
}

const FIGHTER_RES_DIR := "res://resources/fighters/"
const FORM_RES_DIR := "res://resources/fighters/forms/"

# Tabella Combo sbloccabili (v1.1) — Progressione coerente a 4 livelli per tutti i 4 personaggi:
# BASE: L→L→L, H | TIER I (3 PT): L→H | TIER II (4 PT): DASH→L
# TIER III (5 PT): L→L→H | FINISHER (8 PT): L→L→L→H
const UNLOCKABLE_COMBOS: Dictionary = {
	"nasty_base_light":
	{
		"id": "nasty_base_light",
		"char_id": "nastysean",
		"name": "Catena Mishima",
		"tier": "BASE",
		"step_names": ["Jab Mishima", "Calcio Basso", "Splitter Kick"],
		"steps": ["LIGHT", "LIGHT", "LIGHT"],
		"anim_seq": ["jab_l", "kick_r", "spin_kick"],
		"kind": "light_chain",
		"vfx_kind": "melee",
		"dmg": 11.0,
		"default_unlocked": true,
		"cost": 0,
		"desc": "Serie rapida Jab → Calcio Basso → Splitter Electric Kick."
	},
	"nasty_base_heavy":
	{
		"id": "nasty_base_heavy",
		"char_id": "nastysean",
		"name": "Dragon Uppercut",
		"tier": "BASE",
		"steps": ["HEAVY"],
		"anim_seq": ["uppercut"],
		"kind": "heavy",
		"vfx_kind": "melee",
		"dmg": 15.5,
		"default_unlocked": true,
		"cost": 0,
		"desc": "Montante acrobatico ad alto impatto con possibile Stun."
	},
	"nasty_kazama_blitz":
	{
		"id": "nasty_kazama_blitz",
		"char_id": "nastysean",
		"name": "Kazama Hook Blitz",
		"tier": "TIER I • 3 PT",
		"steps": ["LIGHT", "HEAVY"],
		"anim_seq": ["hook_r"],
		"kind": "branch_fk",
		"vfx_kind": "melee",
		"dmg": 13.8,
		"default_unlocked": false,
		"cost": 3,
		"effect": "SHOCK",
		"desc": "Gancio fulmineo elettrificato che spezza il ritmo."
	},
	"nasty_flash_dash":
	{
		"id": "nasty_flash_dash",
		"char_id": "nastysean",
		"name": "Scatto Lampo Mishima",
		"tier": "TIER II • 4 PT",
		"steps": ["DASH", "LIGHT"],
		"anim_seq": ["dash_knee"],
		"kind": "dash_light",
		"vfx_kind": "melee",
		"dmg": 14.5,
		"default_unlocked": false,
		"cost": 4,
		"effect": "SHOCK",
		"desc": "Ginocchiata orizzontale esplosiva dopo lo scatto."
	},
	"nasty_hell_axle":
	{
		"id": "nasty_hell_axle",
		"char_id": "nastysean",
		"name": "Hell Axle Launcher",
		"tier": "TIER III • 5 PT",
		"steps": ["LIGHT", "LIGHT", "HEAVY"],
		"anim_seq": ["uppercut"],
		"kind": "branch_ffk",
		"vfx_kind": "melee",
		"dmg": 17.5,
		"default_unlocked": false,
		"cost": 5,
		"effect": "SHOCK",
		"desc": "Calcio rotante ascendente con scarica SHOCK garantita."
	},
	"nasty_thunder_drive":
	{
		"id": "nasty_thunder_drive",
		"char_id": "nastysean",
		"name": "Thunder God Finisher",
		"tier": "FINISHER • 8 PT",
		"steps": ["LIGHT", "LIGHT", "LIGHT", "HEAVY"],
		"anim_seq": ["overdrive_pose"],
		"kind": "finisher",
		"vfx_kind": "melee",
		"dmg": 24.0,
		"default_unlocked": false,
		"cost": 8,
		"effect": "STUN",
		"desc": "Scarica elettrica devastante in chiusura di combo."
	},
	"sans_base_light":
	{
		"id": "sans_base_light",
		"char_id": "sansqlv",
		"name": "Combo Grappler",
		"tier": "BASE",
		"step_names": ["Gancio Pesante", "Gomitata Brutale", "Gut Crusher"],
		"steps": ["LIGHT", "LIGHT", "LIGHT"],
		"anim_seq": ["hook_r", "elbow_l", "slam_double"],
		"kind": "light_chain",
		"vfx_kind": "melee",
		"dmg": 16.0,
		"default_unlocked": true,
		"cost": 0,
		"desc": "Gancio Pesante → Gomitata Brutale → Gut Crusher."
	},
	"sans_base_heavy":
	{
		"id": "sans_base_heavy",
		"char_id": "sansqlv",
		"name": "Frantuma-Ossa Sismico",
		"tier": "BASE",
		"steps": ["HEAVY"],
		"anim_seq": ["sans_quake_slam"],
		"kind": "heavy",
		"vfx_kind": "quake_slam",
		"dmg": 20.5,
		"default_unlocked": true,
		"cost": 0,
		"desc": "Schianto sismico a due pugni che fa eruttare spine d'osso e sfonda guardia e casse."
	},
	"sans_wrecking_shoulder":
	{
		"id": "sans_wrecking_shoulder",
		"char_id": "sansqlv",
		"name": "Wrecking Shoulder",
		"tier": "TIER I • 3 PT",
		"steps": ["LIGHT", "HEAVY"],
		"anim_seq": ["sans_shoulder_ram"],
		"kind": "branch_fk",
		"vfx_kind": "melee",
		"dmg": 16.5,
		"default_unlocked": false,
		"cost": 3,
		"effect": "ARMOR_BREAK",
		"desc": "Spallata blindata con iper-armatura che sfonda la difesa."
	},
	"sans_shadow_upper":
	{
		"id": "sans_shadow_upper",
		"char_id": "sansqlv",
		"name": "ShadowSlug Uppercut",
		"tier": "TIER II • 4 PT",
		"steps": ["DASH", "LIGHT"],
		"anim_seq": ["sans_bone_upper"],
		"kind": "dash_light",
		"vfx_kind": "quake_slam",
		"dmg": 19.0,
		"default_unlocked": false,
		"cost": 4,
		"effect": "STUN",
		"desc": "Montante osseo brutale lanciato in corsa dopo lo scatto."
	},
	"sans_bone_eruption":
	{
		"id": "sans_bone_eruption",
		"char_id": "sansqlv",
		"name": "Bone Spire Eruption",
		"tier": "TIER III • 5 PT",
		"steps": ["LIGHT", "LIGHT", "HEAVY"],
		"anim_seq": ["ground_pound"],
		"kind": "branch_ffk",
		"vfx_kind": "quake_slam",
		"dmg": 21.0,
		"default_unlocked": false,
		"cost": 5,
		"effect": "BLEED",
		"desc": "Schianto al suolo che fa eruttare spine d'osso ad area."
	},
	"sans_forest_bones":
	{
		"id": "sans_forest_bones",
		"char_id": "sansqlv",
		"name": "Forest of Bones",
		"tier": "FINISHER • 8 PT",
		"steps": ["LIGHT", "LIGHT", "LIGHT", "HEAVY"],
		"anim_seq": ["sans_quake_slam"],
		"kind": "finisher",
		"vfx_kind": "quake_slam",
		"dmg": 26.5,
		"default_unlocked": false,
		"cost": 8,
		"effect": "ARMOR_BREAK",
		"desc": "Onda d'urto sismica totale che devasta ogni ostacolo vicino."
	},
	"aledez_base_light":
	{
		"id": "aledez_base_light",
		"char_id": "aledez",
		"name": "Gun-Kata Precisione",
		"tier": "BASE",
		"step_names": ["Tiro Rapido I", "Doppio Scatto Plasma", "Colpo Critico Dritto"],
		"steps": ["LIGHT", "LIGHT", "LIGHT"],
		"anim_seq": ["gun_blast", "gun_blast", "gun_blast"],
		"kind": "light_chain",
		"vfx_kind": "bolt",
		"dmg": 11.8,
		"default_unlocked": true,
		"cost": 0,
		"desc": "Tre colpi dritti consecutivi con la pistola al plasma."
	},
	"aledez_base_heavy":
	{
		"id": "aledez_base_heavy",
		"char_id": "aledez",
		"name": "Cannone Rail al Plasma",
		"tier": "BASE",
		"steps": ["HEAVY"],
		"anim_seq": ["gun_rail_beam"],
		"kind": "heavy",
		"vfx_kind": "beam",
		"dmg": 16.5,
		"default_unlocked": true,
		"cost": 0,
		"effect": "BURN",
		"desc": "Raggio rail perforante a lunga gittata con postura a due mani e ustione BURN."
	},
	"aledez_recoil_double":
	{
		"id": "aledez_recoil_double",
		"char_id": "aledez",
		"name": "Doppio Scatto Rail",
		"tier": "TIER I • 3 PT",
		"steps": ["LIGHT", "HEAVY"],
		"anim_seq": ["gun_rail_beam"],
		"kind": "branch_fk",
		"vfx_kind": "beam",
		"dmg": 17.5,
		"default_unlocked": false,
		"cost": 3,
		"effect": "BURN",
		"desc": "Scarica rail ad alta energia dopo un colpo rapido dritto."
	},
	"aledez_plasma_burst":
	{
		"id": "aledez_plasma_burst",
		"char_id": "aledez",
		"name": "Raffica Plasma (3x)",
		"tier": "TIER II • 4 PT",
		"steps": ["DASH", "LIGHT"],
		"anim_seq": ["gun_blast"],
		"kind": "dash_light",
		"vfx_kind": "bolt",
		"dmg": 18.6,
		"default_unlocked": false,
		"cost": 4,
		"effect": "BURN",
		"desc": "Tre dardi plasma a ventaglio dopo uno scatto laterale."
	},
	"aledez_wall_flip":
	{
		"id": "aledez_wall_flip",
		"char_id": "aledez",
		"name": "Calcio Acrobatico Plasma",
		"tier": "TIER III • 5 PT",
		"steps": ["LIGHT", "LIGHT", "HEAVY"],
		"anim_seq": ["spin_kick"],
		"kind": "branch_ffk",
		"vfx_kind": "melee",
		"dmg": 17.2,
		"default_unlocked": false,
		"cost": 5,
		"effect": "SHOCK",
		"desc": "Chiusura acrobatica ravvicinata distinta dal raggio rail."
	},
	"aledez_eclipse_barrage":
	{
		"id": "aledez_eclipse_barrage",
		"char_id": "aledez",
		"name": "Eclipse Barrage",
		"tier": "FINISHER • 8 PT",
		"steps": ["LIGHT", "LIGHT", "LIGHT", "HEAVY"],
		"anim_seq": ["overdrive_pose"],
		"kind": "finisher",
		"vfx_kind": "bolt",
		"dmg": 26.0,
		"default_unlocked": false,
		"cost": 8,
		"effect": "BURN",
		"desc": "Scarica di 5 sfere al plasma incandescenti a ventaglio."
	},
	"man_base_light":
	{
		"id": "man_base_light",
		"char_id": "manuelito",
		"name": "Lame Runiche del Grimorio",
		"tier": "BASE",
		"step_names": ["Fendente Runico", "Arco del Grimorio", "Onda Occulta"],
		"steps": ["LIGHT", "LIGHT", "LIGHT"],
		"anim_seq": ["occult_palm_slash", "occult_whip_arc", "cast_wave"],
		"kind": "light_chain",
		"vfx_kind": "rune_dart",
		"dmg": 12.6,
		"default_unlocked": true,
		"cost": 0,
		"desc": "Fendente Runico → Arco del Grimorio → Onda Occulta in levitazione costante."
	},
	"man_base_heavy":
	{
		"id": "man_base_heavy",
		"char_id": "manuelito",
		"name": "Sigillo Gravitazionale",
		"tier": "BASE",
		"steps": ["HEAVY"],
		"anim_seq": ["occult_nova"],
		"kind": "heavy",
		"vfx_kind": "seal_implosion",
		"dmg": 17.5,
		"default_unlocked": true,
		"cost": 0,
		"effect": "CURSE",
		"desc":
		"Compressione runica in levitazione costante: genera un sigillo a terra che attira e fa implodere i bersagli."
	},
	"man_grimoire_vortex":
	{
		"id": "man_grimoire_vortex",
		"char_id": "manuelito",
		"name": "Grimorio Vortice",
		"tier": "TIER I • 3 PT",
		"steps": ["LIGHT", "HEAVY"],
		"anim_seq": ["occult_whip_arc"],
		"kind": "branch_fk",
		"vfx_kind": "seal_implosion",
		"dmg": 15.0,
		"default_unlocked": false,
		"cost": 3,
		"effect": "CURSE",
		"desc": "Vortice demoniaco lanciato dal grimorio che maledice l'area."
	},
	"man_rune_lance":
	{
		"id": "man_rune_lance",
		"char_id": "manuelito",
		"name": "Lancia Occulta",
		"tier": "TIER II • 4 PT",
		"steps": ["DASH", "LIGHT"],
		"anim_seq": ["occult_palm_slash"],
		"kind": "dash_light",
		"vfx_kind": "rune_dart",
		"dmg": 15.5,
		"default_unlocked": false,
		"cost": 4,
		"effect": "CURSE",
		"desc": "Affondo fluttuante seguito da dardi runici perforanti."
	},
	"man_astral_judgment":
	{
		"id": "man_astral_judgment",
		"char_id": "manuelito",
		"name": "Giudizio Astrale",
		"tier": "TIER III • 5 PT",
		"steps": ["LIGHT", "LIGHT", "HEAVY"],
		"anim_seq": ["grimoire_beam"],
		"kind": "branch_ffk",
		"vfx_kind": "beam",
		"dmg": 20.4,
		"default_unlocked": false,
		"cost": 5,
		"effect": "STUN",
		"desc": "Doppio raggio astrale che trafigge e stordisce il bersaglio."
	},
	"man_pact_baphomet":
	{
		"id": "man_pact_baphomet",
		"char_id": "manuelito",
		"name": "Pact of Baphomet",
		"tier": "FINISHER • 8 PT",
		"steps": ["LIGHT", "LIGHT", "LIGHT", "HEAVY"],
		"anim_seq": ["overdrive_pose"],
		"kind": "finisher",
		"vfx_kind": "seal_implosion",
		"dmg": 27.5,
		"default_unlocked": false,
		"cost": 8,
		"effect": "CURSE",
		"desc": "Implosione esagonale cremisi in levitazione con CURSE garantito."
	},
}


static var _fighter_data_cache: Dictionary = {}
static var _form_moveset_cache: Dictionary = {}


static func get_fighter_data(fighter_id: String) -> FighterData:
	if _fighter_data_cache.has(fighter_id):
		return _fighter_data_cache[fighter_id]
	var path := FIGHTER_RES_DIR + fighter_id + ".tres"
	if not ResourceLoader.exists(path):
		return null
	var res := load(path) as FighterData
	if res != null:
		_fighter_data_cache[fighter_id] = res
	return res


static func get_form_moveset(fd: FighterData, form_id: String) -> FighterFormMoveset:
	if form_id.is_empty():
		return null
	if fd != null:
		var linked := fd.get_form_moveset(form_id)
		if linked != null:
			return linked
	if _form_moveset_cache.has(form_id):
		return _form_moveset_cache[form_id]
	var path := FORM_RES_DIR + form_id + ".tres"
	if not ResourceLoader.exists(path):
		return null
	var res := load(path) as FighterFormMoveset
	if res != null:
		_form_moveset_cache[form_id] = res
	return res


static func _build_moveset_from_fighter_data(fd: FighterData, form_id: String) -> Dictionary:
	var form_res := get_form_moveset(fd, form_id)
	var override_map: Dictionary = form_res.get_override_map() if form_res != null else {}
	var merged_moves: Array[MoveData] = []
	var move_by_id: Dictionary = {}
	for base_mv in fd.moves:
		if base_mv == null:
			continue
		var active_mv: MoveData = override_map.get(base_mv.move_id, base_mv) as MoveData
		merged_moves.append(active_mv)
		move_by_id[active_mv.move_id] = active_mv
	for ov_id in override_map.keys():
		if not move_by_id.has(ov_id):
			var extra_mv: MoveData = override_map[ov_id] as MoveData
			if extra_mv != null:
				merged_moves.append(extra_mv)
				move_by_id[ov_id] = extra_mv

	var m1: Dictionary = (
		(move_by_id.get("m01_light_combo") as MoveData).to_dict() if move_by_id.has("m01_light_combo") else {}
	)
	var m2: Dictionary = (
		(move_by_id.get("m02_heavy_combo") as MoveData).to_dict() if move_by_id.has("m02_heavy_combo") else {}
	)
	var m3: Dictionary = (
		(move_by_id.get("m03_launcher") as MoveData).to_dict() if move_by_id.has("m03_launcher") else {}
	)
	var m4: Dictionary = (
		(move_by_id.get("m04_guard_breaker") as MoveData).to_dict() if move_by_id.has("m04_guard_breaker") else {}
	)
	var m11: Dictionary = (
		(move_by_id.get("m11_special_neutral") as MoveData).to_dict() if move_by_id.has("m11_special_neutral") else {}
	)
	var m12: Dictionary = (
		(move_by_id.get("m12_special_offensive") as MoveData).to_dict()
		if move_by_id.has("m12_special_offensive")
		else {}
	)
	var m13: Dictionary = (
		(move_by_id.get("m13_special_tactical") as MoveData).to_dict() if move_by_id.has("m13_special_tactical") else {}
	)
	var m14: Dictionary = (
		(move_by_id.get("m14_jankie_link") as MoveData).to_dict() if move_by_id.has("m14_jankie_link") else {}
	)

	var grab_mv := _mv(
		"Presa Ravvicinata",
		135.0,
		2.95,
		0.50,
		0.14,
		4.8,
		11.5,
		"grab_throw",
		fd.accent_color,
		{"kind": "grab", "launch": 4.2, "breaks_guard": true}
	)
	grab_mv["move_id"] = "grab_base"
	grab_mv["startup_frames"] = 7
	grab_mv["active_frames"] = 7
	grab_mv["recovery_frames"] = 16
	grab_mv["hit_stun_frames"] = 26
	grab_mv["block_stun_frames"] = 12
	grab_mv["sp_gain"] = 12.0
	grab_mv["jp_gain"] = 12.0

	var mod := fd.get_effective_modifier()
	var passive := mod.label if not mod.label.is_empty() else "1000 HP • Barre SP (25/35/30) & JP (100 Jankie Link)"
	var idle_style := fd.idle_style
	var archetype := fd.archetype
	var weapon_id := fd.weapon_id
	if form_res != null:
		if not form_res.idle_style.is_empty():
			idle_style = form_res.idle_style
		if not form_res.archetype.is_empty():
			archetype = form_res.archetype
		if not form_res.weapon_id.is_empty():
			weapon_id = form_res.weapon_id
		if not form_res.passive_label.is_empty():
			passive = form_res.passive_label

	return {
		"fighter_data": fd,
		"form_moveset": form_res,
		"moves_15": merged_moves,
		"move_by_id": move_by_id,
		"idle_style": idle_style,
		"archetype": archetype,
		"passive_label": passive,
		"weapon_id": weapon_id,
		"accent": fd.accent_color,
		"buttons":
		{
			"1": m1,
			"2": m2,
			"3": m13,
			"4": m11,
		},
		"combos":
		{
			"1-1-1": m1,
			"1-1-2": m3,
			"1-2-2": m4,
			"2-2-2": m2,
			"4-UP": m12,
		},
		"grab": grab_mv,
		"super": m14,
	}


static func _mv(
	move_name: String,
	dmg: float,
	reach: float,
	dur: float,
	hit_t: float,
	dash: float,
	knock: float,
	anim: String,
	trail: Color,
	opts: Dictionary = {}
) -> Dictionary:
	return {
		"name": move_name,
		"dmg": dmg,
		"reach": reach,
		"dur": dur,
		"hit_t": hit_t,
		"dash": dash,
		"knock": knock,
		"launch": float(opts.get("launch", 0.0)),
		"anim": anim,
		"kind": str(opts.get("kind", "melee")),
		"effect": str(opts.get("effect", "")),
		"effect_chance": float(opts.get("effect_chance", 0.0)),
		"breaks_guard": bool(opts.get("breaks_guard", false)),
		"super_armor": bool(opts.get("super_armor", false)),
		"multi_hit": int(opts.get("multi_hit", 1)),
		"cooldown": float(opts.get("cooldown", 0.0)),
		"trail": trail,
		"proj_color": opts.get("proj_color", trail),
		"proj_speed": float(opts.get("proj_speed", 20.0)),
		"burst_count": int(opts.get("burst_count", 1)),
		"trap_radius": float(opts.get("trap_radius", 2.9)),
		"heal_self": float(opts.get("heal_self", 0.0)),
		"pull_victim": bool(opts.get("pull_victim", false)),
	}


static func _build_fallback_moveset(fighter_id: String) -> Dictionary:
	var meta := {
		"idle_style": "grappler",
		"archetype": "MANICHINO TRAINING",
		"passive_label": "Manichino da allenamento: risposte bilanciate.",
		"weapon_id": "",
		"accent": Color("#d9a45b"),
		"effect": "POISON",
	}
	match fighter_id:
		"vecchio_mihay":
			meta = {
				"idle_style": "boxer",
				"archetype": "MAESTRO ANZIANO",
				"passive_label": "Tecnica del Dojo: contrattacchi precisi.",
				"weapon_id": "",
				"accent": Color("#d8c28a"),
				"effect": "STUN",
			}
		"scarecrow_fighter":
			meta = {
				"idle_style": "chainsaw",
				"archetype": "SPAVENTAPASSERI",
				"passive_label": "Falce di Paglia: portata ampia e BLEED.",
				"weapon_id": "scythe_cursed",
				"accent": Color("#d48c3b"),
				"effect": "BLEED",
			}
		"bat_samurai":
			meta = {
				"idle_style": "samurai",
				"archetype": "SAMURAI NOTTURNO",
				"passive_label": "Lama d'Ombra: tagli rapidi e BLEED.",
				"weapon_id": "katana_shadow",
				"accent": Color("#8b6dff"),
				"effect": "BLEED",
			}
	var c: Color = meta["accent"]
	var eff: String = str(meta["effect"])
	var b1 := _mv("Colpo Rapido", 85.0, 2.75, 0.36, 0.12, 5.0, 4.5, "jab_l", c, {"effect": eff, "effect_chance": 0.35})
	var b2 := _mv(
		"Colpo Pesante", 130.0, 3.05, 0.52, 0.20, 6.2, 7.8, "hook_r", c, {"effect": eff, "effect_chance": 0.55}
	)
	var b3 := _mv("Spazzata Base", 95.0, 2.95, 0.44, 0.15, 5.4, 6.0, "sweep_low", c, {"hits_low": true})
	var b4 := _mv(
		"Affondo Speciale", 120.0, 3.60, 0.52, 0.18, 13.0, 8.6, "dash_knee", c, {"kind": "dash", "effect": eff}
	)
	var c1 := _mv("Serie Base", 115.0, 2.85, 0.42, 0.14, 5.8, 6.2, "jab_r", c, {"multi_hit": 2})
	var c2 := _mv("Montante Base", 125.0, 3.00, 0.48, 0.17, 6.4, 5.0, "uppercut", c, {"launch": 9.2})
	var c3 := _mv("Sfondamento Base", 145.0, 3.15, 0.54, 0.20, 6.8, 9.2, "overhead_slam", c, {"breaks_guard": true})
	var c4 := _mv("Vortice Base", 135.0, 3.45, 0.50, 0.18, 7.2, 8.8, "spin_kick", c, {"multi_hit": 2, "effect": eff})
	var grab_mv := _mv(
		"Presa Base", 125.0, 2.90, 0.50, 0.14, 4.5, 10.5, "grab_throw", c, {"kind": "grab", "breaks_guard": true}
	)
	var super_mv := _mv(
		"Overdrive Base",
		230.0,
		4.80,
		0.72,
		0.20,
		12.0,
		13.0,
		"overdrive_pose",
		c,
		{"kind": "aoe", "breaks_guard": true, "super_armor": true, "is_jankie_link": true, "effect": eff}
	)
	return {
		"idle_style": meta["idle_style"],
		"archetype": meta["archetype"],
		"passive_label": meta["passive_label"],
		"weapon_id": meta["weapon_id"],
		"accent": c,
		"buttons": {"1": b1, "2": b2, "3": b3, "4": b4},
		"combos": {"1-1-1": c1, "1-1-2": c2, "1-2-2": c3, "2-2-2": c4},
		"grab": grab_mv,
		"super": super_mv,
	}


static func get_moveset(fighter_id: String, form_id: String = "") -> Dictionary:
	var fd := get_fighter_data(fighter_id)
	if fd != null:
		return _build_moveset_from_fighter_data(fd, form_id)
	return _build_fallback_moveset(fighter_id)


static func get_combo_info(combo_id: String) -> Dictionary:
	return UNLOCKABLE_COMBOS.get(combo_id, {})


static func get_combos_for_character(char_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cid in UNLOCKABLE_COMBOS.keys():
		var item: Dictionary = UNLOCKABLE_COMBOS[cid]
		if str(item.get("char_id", "")) == char_id:
			out.append(item)
	return out


static func get_branch_combo_id(char_id: String, branch_key: String) -> String:
	for cid in UNLOCKABLE_COMBOS.keys():
		var item: Dictionary = UNLOCKABLE_COMBOS[cid]
		if str(item.get("char_id", "")) == char_id and str(item.get("kind", "")) == branch_key:
			return str(cid)
	return ""
