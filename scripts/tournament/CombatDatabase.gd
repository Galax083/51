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


static func _build_moveset_from_fighter_data(fd: FighterData, form_id: String) -> Dictionary:
	var move_by_id: Dictionary = {}
	for mv in fd.moves:
		if mv != null:
			move_by_id[mv.move_id] = mv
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

	var grab_mv: Dictionary
	if fd.grab_move != null:
		grab_mv = fd.grab_move.to_dict()
		if str(grab_mv.get("move_id", "")).is_empty():
			grab_mv["move_id"] = "grab_base"
		grab_mv["kind"] = "grab"
		grab_mv["breaks_guard"] = true
	else:
		grab_mv = _mv(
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

	var m := {
		"fighter_data": fd,
		"moves_15": fd.moves,
		"move_by_id": move_by_id,
		"idle_style": fd.idle_style,
		"archetype": fd.archetype,
		"passive_label": passive,
		"weapon_id": fd.weapon_id,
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

	match form_id:
		"nasty_katana_grip":
			m["idle_style"] = "samurai"
			m["archetype"] = "SAMURAI BUSHIDO"
			m["weapon_id"] = "katana_shadow"
		"sansqlv_shadow_grip":
			m["idle_style"] = "boxer"
			m["archetype"] = "STANCE SHADOW"
		"sansqlv_katana_grip":
			m["idle_style"] = "samurai"
			m["archetype"] = "STANCE KATANA"
			m["weapon_id"] = "katana_shadow"
		"aledez_shadow_grip":
			m["archetype"] = "STANCE SHADOW"
		"aledez_katana_grip":
			m["idle_style"] = "samurai"
			m["archetype"] = "STANCE SAMURAI"
			m["weapon_id"] = "katana_shadow"
		"aledez_demon":
			m["archetype"] = "RISVEGLIO DEMONE"
		"manuelito_demon":
			m["archetype"] = "FORMA DEMONIACA"
		"sonny_risveglio":
			m["archetype"] = "RISVEGLIO TENTACOLARE"
		"sonny_final":
			m["archetype"] = "STADIO FINALE BIOMECCANICO"

	return m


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


static func get_moveset(fighter_id: String, form_id: String = "") -> Dictionary:
	var fd := get_fighter_data(fighter_id)
	if fd != null:
		return _build_moveset_from_fighter_data(fd, form_id)
	if fighter_id == "sansqlv_awakened":
		return get_moveset("sansqlv", "sansqlv_awakened" if form_id.is_empty() else form_id)
	var m: Dictionary
	match fighter_id:
		"nastysean":
			var c := Color("#ff7b1c")
			var e := Color("#5ce1ff")
			m = {
				"idle_style": "boxer",
				"archetype": "RUSHDOWN ELETTRICO",
				"passive_label": "Scatto Mishima: +Vel, scintille SHOCK sulle combo!",
				"weapon_id": "brass_knuckles",
				"accent": c,
				"buttons":
				{
					"1": _mv("Jab Mishima", 5.5, 2.45, 0.24, 0.10, 4.5, 3.6, "jab_l", Color("#ff9c42")),
					"2":
					_mv(
						"Hook Elettrico",
						7.8,
						2.65,
						0.30,
						0.13,
						5.2,
						5.0,
						"hook_r",
						e,
						{"effect": "SHOCK", "effect_chance": 0.35}
					),
					"3": _mv("Low Kick Rapido", 7.0, 2.75, 0.28, 0.12, 5.0, 4.8, "kick_low", c),
					"4":
					_mv(
						"Electric Dash Step",
						11.5,
						3.45,
						0.40,
						0.15,
						18.5,
						8.8,
						"dash_knee",
						e,
						{"kind": "dash", "effect": "SHOCK", "effect_chance": 0.85, "cooldown": 1.6}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Mishima Triple Snap",
						11.2,
						2.90,
						0.36,
						0.14,
						7.2,
						8.6,
						"jab_r",
						Color("#ffbe5c"),
						{"multi_hit": 2, "effect": "SHOCK", "effect_chance": 0.60}
					),
					"1-1-2":
					_mv(
						"Thunder Uppercut",
						15.8,
						2.95,
						0.44,
						0.18,
						7.8,
						7.5,
						"uppercut",
						e,
						{"launch": 9.2, "effect": "STUN", "effect_chance": 0.55}
					),
					"1-2-3":
					_mv(
						"Splitter Roundhouse",
						16.5,
						3.20,
						0.42,
						0.17,
						8.2,
						10.4,
						"spin_kick",
						Color("#ffd075"),
						{"launch": 6.4, "effect": "SHOCK", "effect_chance": 0.85}
					),
					"2-3":
					_mv(
						"Electric Heel Drop",
						13.8,
						3.00,
						0.40,
						0.17,
						6.2,
						9.2,
						"kick_high",
						e,
						{"breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 0.70}
					),
				},
				"grab":
				_mv(
					"Judo Shoulder Toss",
					14.0,
					2.65,
					0.48,
					0.18,
					4.5,
					12.2,
					"grab_throw",
					c,
					{"kind": "grab", "launch": 5.5, "breaks_guard": true}
				),
				"super":
				_mv(
					"HELLSWEEP VOLTAGE",
					26.5,
					4.80,
					0.68,
					0.24,
					14.0,
					14.5,
					"super_art",
					e,
					{
						"kind": "aoe",
						"launch": 8.8,
						"breaks_guard": true,
						"super_armor": true,
						"multi_hit": 3,
						"cooldown": 6.0,
						"effect": "STUN",
						"effect_chance": 1.0
					}
				),
			}
			if form_id == "nasty_katana_grip":
				m["idle_style"] = "samurai"
				m["archetype"] = "SAMURAI BUSHIDO"
				m["passive_label"] = "Katana Iai: fendenti rapidi che infliggono BLEED!"
				m["weapon_id"] = "katana_shadow"
				m["buttons"]["1"] = _mv(
					"Taglio Rapido",
					7.2,
					3.05,
					0.25,
					0.11,
					5.2,
					4.2,
					"slash_h",
					Color("#ff9c42"),
					{"effect": "BLEED", "effect_chance": 0.45}
				)
				m["buttons"]["2"] = _mv(
					"Iai Draw Cut",
					9.8,
					3.25,
					0.30,
					0.13,
					6.8,
					5.8,
					"iaido_draw",
					Color("#ff4726"),
					{"effect": "BLEED", "effect_chance": 0.78}
				)
				m["buttons"]["3"] = _mv(
					"Spazzata Katana",
					8.6,
					3.10,
					0.29,
					0.12,
					5.6,
					5.2,
					"slash_v",
					Color("#ff7b1c"),
					{"effect": "BLEED", "effect_chance": 0.55}
				)
				m["buttons"]["4"] = _mv(
					"Crimson Flash Dash",
					14.2,
					3.85,
					0.40,
					0.14,
					21.0,
					9.4,
					"dash_slash",
					Color("#ff2442"),
					{"kind": "dash", "effect": "BLEED", "effect_chance": 1.0, "cooldown": 1.5}
				)
				m["combos"]["1-1-1"] = _mv(
					"Triplo Fendente",
					14.2,
					3.25,
					0.38,
					0.15,
					7.6,
					8.8,
					"spin_slash",
					Color("#ff9c42"),
					{"multi_hit": 3, "effect": "BLEED", "effect_chance": 0.85}
				)
				m["combos"]["1-1-2"] = _mv(
					"Ronin Rising Blade",
					18.8,
					3.30,
					0.44,
					0.18,
					8.2,
					9.2,
					"uppercut",
					Color("#ff4726"),
					{"launch": 8.6, "effect": "BLEED", "effect_chance": 1.0}
				)
				m["combos"]["1-2-3"] = _mv(
					"Splitter Iaido",
					19.0,
					3.45,
					0.42,
					0.17,
					8.6,
					10.6,
					"spin_slash",
					Color("#ff2442"),
					{"launch": 6.4, "effect": "BLEED", "effect_chance": 1.0}
				)
				m["combos"]["2-3"] = _mv(
					"Taglio Spezza-Guardia",
					16.2,
					3.35,
					0.42,
					0.18,
					6.8,
					9.8,
					"overhead_slam",
					Color("#ff8e2b"),
					{"breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 0.85}
				)
				m["grab"]["name"] = "Pommel Throw"
				m["super"]["name"] = "BLADE OF THE SLUG"
				m["super"]["effect"] = "BLEED"

		"sansqlv":
			var c := Color("#6bff8a")
			var br := Color("#39ff6d")
			m = {
				"idle_style": "grappler",
				"archetype": "GRAPPLER BLINDATO",
				"passive_label": "Super-Armor su Pesante: assorbe colpi e spacca guardia!",
				"weapon_id": "brass_knuckles",
				"accent": c,
				"buttons":
				{
					"1": _mv("Gancio Pesante", 8.5, 2.55, 0.32, 0.16, 3.2, 5.4, "hook_l", c),
					"2":
					_mv(
						"Gomitata Sfondante",
						11.4,
						2.75,
						0.38,
						0.18,
						4.2,
						7.6,
						"sans_shoulder_ram",
						br,
						{"super_armor": true, "breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 0.65}
					),
					"3": _mv("Calcione d'Acciaio", 9.8, 2.90, 0.35, 0.16, 4.0, 8.2, "kick_high", Color("#46e06b")),
					"4":
					_mv(
						"Bone Spike Lunge",
						13.0,
						4.20,
						0.48,
						0.20,
						12.0,
						9.8,
						"sans_bone_upper",
						br,
						{
							"kind": "dash",
							"super_armor": true,
							"effect": "ARMOR_BREAK",
							"effect_chance": 0.85,
							"cooldown": 2.0
						}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Slug Brawler Flurry",
						15.2,
						2.95,
						0.44,
						0.18,
						5.2,
						10.6,
						"overhead_slam",
						c,
						{"multi_hit": 2, "super_armor": true}
					),
					"1-1-2":
					_mv(
						"Gut Crusher Breaker",
						18.5,
						3.15,
						0.48,
						0.22,
						5.8,
						12.4,
						"sans_quake_slam",
						br,
						{"breaks_guard": true, "super_armor": true, "effect": "STUN", "effect_chance": 0.72}
					),
					"1-2-3":
					_mv(
						"Kimimaro Spine Slam",
						20.5,
						3.60,
						0.54,
						0.24,
						6.2,
						13.8,
						"sans_quake_slam",
						Color("#a2ffbd"),
						{
							"launch": 7.6,
							"breaks_guard": true,
							"super_armor": true,
							"effect": "ARMOR_BREAK",
							"effect_chance": 1.0
						}
					),
					"1-4":
					_mv(
						"Earthshaker Stomp",
						15.5,
						4.40,
						0.50,
						0.22,
						2.5,
						11.5,
						"ground_pound",
						br,
						{"kind": "aoe", "launch": 6.2, "effect": "STUN", "effect_chance": 0.60}
					),
				},
				"grab":
				_mv(
					"Spinal Suplex",
					18.5,
					2.85,
					0.54,
					0.20,
					4.0,
					13.5,
					"grab_throw",
					br,
					{"kind": "grab", "launch": 6.8, "breaks_guard": true}
				),
				"super":
				_mv(
					"SHADOW SLUG CATACLYSM",
					29.0,
					5.60,
					0.74,
					0.28,
					3.0,
					15.5,
					"overdrive_pose",
					br,
					{
						"kind": "aoe",
						"launch": 9.4,
						"breaks_guard": true,
						"super_armor": true,
						"cooldown": 6.4,
						"effect": "ARMOR_BREAK",
						"effect_chance": 1.0
					}
				),
			}
			if form_id == "sansqlv_katana_grip":
				m["idle_style"] = "samurai"
				m["archetype"] = "SAMURAI PESANTE ODACHI"
				m["passive_label"] = "Odachi Bushido: portata ampia, ARMOR_BREAK e BLEED!"
				m["weapon_id"] = "katana_shadow"
				m["buttons"]["1"] = _mv(
					"Taglio Odachi",
					9.6,
					3.25,
					0.32,
					0.14,
					4.4,
					6.2,
					"slash_h",
					c,
					{"effect": "BLEED", "effect_chance": 0.45}
				)
				m["buttons"]["2"] = _mv(
					"Spacca-Elmi Verticale",
					13.4,
					3.35,
					0.40,
					0.18,
					4.8,
					8.8,
					"slash_v",
					br,
					{"super_armor": true, "breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 0.85}
				)
				m["buttons"]["3"] = _mv(
					"Affondo Iai Pesante",
					11.4,
					3.45,
					0.36,
					0.15,
					6.2,
					8.0,
					"iaido_draw",
					Color("#46e06b"),
					{"effect": "BLEED", "effect_chance": 0.75}
				)
				m["buttons"]["4"] = _mv(
					"Carica Samurai",
					14.8,
					4.10,
					0.44,
					0.17,
					15.5,
					10.6,
					"dash_slash",
					br,
					{"kind": "dash", "super_armor": true, "effect": "BLEED", "effect_chance": 0.90, "cooldown": 1.9}
				)
				m["combos"]["1-1-1"] = _mv(
					"Tempesta Odachi",
					17.5,
					3.40,
					0.42,
					0.17,
					6.0,
					11.0,
					"spin_slash",
					c,
					{"multi_hit": 2, "super_armor": true, "effect": "BLEED", "effect_chance": 0.85}
				)
				m["combos"]["1-1-2"] = _mv(
					"Fendente Sismico",
					20.4,
					3.55,
					0.48,
					0.22,
					6.2,
					12.6,
					"overhead_slam",
					br,
					{"breaks_guard": true, "super_armor": true, "effect": "STUN", "effect_chance": 0.75}
				)
				m["combos"]["1-2-3"] = _mv(
					"Ghigliottina Bushido",
					22.8,
					3.70,
					0.50,
					0.22,
					6.8,
					13.8,
					"slash_v",
					Color("#a2ffbd"),
					{"launch": 7.4, "breaks_guard": true, "super_armor": true, "effect": "BLEED", "effect_chance": 1.0}
				)
				m["combos"]["1-4"] = _mv(
					"Onda Katana",
					17.0,
					4.50,
					0.48,
					0.20,
					2.5,
					11.8,
					"ground_pound",
					br,
					{"kind": "aoe", "launch": 6.4, "effect": "ARMOR_BREAK", "effect_chance": 0.90}
				)
				m["super"]["name"] = "TAGLIO DEL COLOSSO SLUG"
				m["super"]["effect"] = "BLEED"
			elif form_id == "sansqlv_shadow_grip":
				m["idle_style"] = "boxer"
				m["archetype"] = "SHAOLIN SILENZIOSO"
				m["passive_label"] = "Stance Shaolin: frame rapidi, colpi silenziosi e STUN!"
				m["buttons"]["1"] = _mv("Palmo Shaolin", 7.8, 2.65, 0.26, 0.11, 4.8, 4.8, "jab_l", c)
				m["buttons"]["2"] = _mv(
					"Gomitata Fulminea",
					10.6,
					2.80,
					0.30,
					0.13,
					5.8,
					7.0,
					"elbow_l",
					br,
					{"super_armor": true, "breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 0.72}
				)
				m["buttons"]["3"] = _mv(
					"Spazzata d'Ombra", 9.0, 2.95, 0.29, 0.12, 5.2, 7.4, "sweep_low", Color("#46e06b")
				)
				m["buttons"]["4"] = _mv(
					"Scatto Fantasma",
					12.6,
					4.10,
					0.38,
					0.15,
					16.5,
					9.2,
					"dash_knee",
					br,
					{"kind": "dash", "effect": "STUN", "effect_chance": 0.68, "cooldown": 1.6}
				)
				m["combos"]["1-1-1"] = _mv(
					"Raffica del Loto",
					15.8,
					3.00,
					0.36,
					0.14,
					6.4,
					9.8,
					"jab_r",
					c,
					{"multi_hit": 3, "effect": "ARMOR_BREAK", "effect_chance": 0.65}
				)
				m["combos"]["1-1-2"] = _mv(
					"Pugno del Silenzio",
					18.8,
					3.15,
					0.40,
					0.17,
					7.0,
					11.4,
					"elbow_l",
					br,
					{"breaks_guard": true, "effect": "STUN", "effect_chance": 0.85}
				)
				m["combos"]["1-2-3"] = _mv(
					"Ciclone Shaolin",
					20.5,
					3.45,
					0.44,
					0.18,
					7.6,
					12.6,
					"spin_kick",
					Color("#a2ffbd"),
					{"launch": 7.4, "effect": "ARMOR_BREAK", "effect_chance": 0.90}
				)
				m["combos"]["1-4"] = _mv(
					"Colpo del Vuoto",
					16.0,
					4.20,
					0.42,
					0.18,
					3.5,
					11.0,
					"ground_pound",
					br,
					{"kind": "aoe", "effect": "STUN", "effect_chance": 0.80}
				)
				m["super"]["name"] = "TEMPESTA SHAOLIN SLUG"
				m["super"]["effect"] = "STUN"
			elif form_id == "sansqlv_awakened":
				m["idle_style"] = "samurai"
				m["archetype"] = "KIMIMARO RISVEGLIATO"
				m["passive_label"] = "Lama d'Osso: spine estensibili, BLEED e ARMOR_BREAK!"
				m["weapon_id"] = "bone_blade"
				m["buttons"]["1"] = _mv(
					"Fendente d'Osso",
					10.2,
					3.15,
					0.30,
					0.14,
					4.4,
					6.4,
					"slash_h",
					br,
					{"effect": "BLEED", "effect_chance": 0.60}
				)
				m["buttons"]["2"] = _mv(
					"Perforazione Spinale",
					14.2,
					3.30,
					0.38,
					0.17,
					5.2,
					8.8,
					"slash_v",
					br,
					{"super_armor": true, "breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 0.90}
				)
				m["combos"]["1-1-1"]["name"] = "Danza della Camelia"
				m["combos"]["1-1-1"]["effect"] = "BLEED"
				m["combos"]["1-2-3"]["name"] = "Bone Blade Forest"
				m["combos"]["1-2-3"]["effect"] = "BLEED"
				m["combos"]["1-2-3"]["dmg"] = 24.0
				m["super"]["name"] = "FORESTA DI OSSA SLUG"
				m["super"]["effect"] = "BLEED"

		"aledez":
			var c := Color("#d066ff")
			var f := Color("#ff8a24")
			m = {
				"idle_style": "gun_kata",
				"archetype": "GUN-KATA ZONER",
				"passive_label": "Raffica Plasma: mobilità acrobatica & BURN!",
				"weapon_id": "plasma_pistol",
				"accent": c,
				"buttons":
				{
					"1": _mv("Gun Snap", 6.0, 2.70, 0.24, 0.10, 3.6, 3.8, "gun_blast", c),
					"2":
					_mv(
						"Raffica Plasma",
						8.5,
						16.0,
						0.34,
						0.13,
						-1.8,
						5.4,
						"gun_blast",
						c,
						{
							"kind": "projectile",
							"proj_color": c,
							"proj_speed": 24.0,
							"burst_count": 2,
							"effect": "BURN",
							"effect_chance": 0.55
						}
					),
					"3": _mv("Capoeira Sweep", 7.8, 2.95, 0.30, 0.13, 5.2, 5.6, "sweep_low", Color("#e196ff")),
					"4":
					_mv(
						"Backflip Volley",
						11.2,
						16.0,
						0.42,
						0.16,
						-9.5,
						6.8,
						"gun_backflip",
						f,
						{
							"kind": "projectile",
							"proj_color": f,
							"proj_speed": 26.0,
							"burst_count": 3,
							"effect": "BURN",
							"effect_chance": 0.78,
							"cooldown": 1.9
						}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Point-Blank Triplet",
						12.6,
						3.65,
						0.36,
						0.14,
						-2.5,
						7.6,
						"gun_spin",
						f,
						{"multi_hit": 3, "effect": "BURN", "effect_chance": 0.75}
					),
					"1-1-2":
					_mv(
						"Rail Plasma Burst",
						15.8,
						12.0,
						0.44,
						0.18,
						-3.0,
						9.2,
						"gun_rail_beam",
						Color("#ff47c8"),
						{"kind": "beam", "effect": "BURN", "effect_chance": 0.90}
					),
					"1-2-3":
					_mv(
						"Acrobatic Flash Kick",
						15.4,
						3.20,
						0.42,
						0.17,
						7.0,
						9.8,
						"spin_kick",
						Color("#5ce1ff"),
						{"launch": 7.4, "effect": "SHOCK", "effect_chance": 0.80}
					),
					"2-3":
					_mv(
						"Ricochet Slide Shot",
						13.4,
						16.0,
						0.38,
						0.15,
						6.0,
						7.2,
						"gun_spin",
						c,
						{
							"kind": "projectile",
							"proj_color": c,
							"proj_speed": 28.0,
							"burst_count": 2,
							"effect": "SHOCK",
							"effect_chance": 0.75
						}
					),
				},
				"grab":
				_mv(
					"Tactical Pistol Whip",
					13.5,
					2.75,
					0.46,
					0.18,
					3.2,
					11.8,
					"grab_throw",
					c,
					{"kind": "grab", "effect": "BURN", "effect_chance": 0.85, "breaks_guard": true}
				),
				"super":
				_mv(
					"SUPERGLOCK ORBITAL BEAM",
					26.0,
					14.0,
					0.68,
					0.24,
					-4.0,
					13.8,
					"overdrive_pose",
					Color("#ff5b14"),
					{
						"kind": "beam",
						"breaks_guard": true,
						"super_armor": true,
						"cooldown": 6.0,
						"effect": "BURN",
						"effect_chance": 1.0
					}
				),
			}
			if form_id == "aledez_katana_grip":
				m["idle_style"] = "samurai"
				m["archetype"] = "RONIN GUN-BLADE"
				m["passive_label"] = "Ibrido Katana + Plasma: BLEED ravvicinato e BURN a distanza!"
				m["weapon_id"] = "katana_shadow"
				m["buttons"]["1"] = _mv(
					"Taglio Ronin",
					7.6,
					3.10,
					0.26,
					0.11,
					5.2,
					4.6,
					"slash_h",
					Color("#b46bff"),
					{"effect": "BLEED", "effect_chance": 0.55}
				)
				m["buttons"]["2"] = _mv(
					"Raffica Ronin",
					9.2,
					16.0,
					0.34,
					0.13,
					-1.6,
					5.8,
					"gun_blast",
					Color("#b46bff"),
					{
						"kind": "projectile",
						"proj_color": Color("#b46bff"),
						"proj_speed": 26.0,
						"burst_count": 2,
						"effect": "BURN",
						"effect_chance": 0.68
					}
				)
				m["buttons"]["3"] = _mv(
					"Fendente Basso",
					8.8,
					3.15,
					0.30,
					0.13,
					6.0,
					6.2,
					"iaido_draw",
					Color("#d066ff"),
					{"effect": "BLEED", "effect_chance": 0.72}
				)
				m["buttons"]["4"] = _mv(
					"Scatto Katana-Plasma",
					13.2,
					3.90,
					0.40,
					0.15,
					19.0,
					9.2,
					"dash_slash",
					Color("#b46bff"),
					{"kind": "dash", "effect": "BLEED", "effect_chance": 0.95, "cooldown": 1.7}
				)
				m["combos"]["1-1-1"] = _mv(
					"Danza Ronin",
					14.8,
					3.35,
					0.38,
					0.15,
					6.6,
					8.8,
					"spin_slash",
					Color("#b46bff"),
					{"multi_hit": 3, "effect": "BLEED", "effect_chance": 0.90}
				)
				m["combos"]["1-1-2"] = _mv(
					"Rail Blade Burst",
					17.5,
					13.0,
					0.44,
					0.18,
					-2.2,
					10.2,
					"gun_rail_beam",
					Color("#d066ff"),
					{"kind": "beam", "effect": "BURN", "effect_chance": 0.95}
				)
				m["combos"]["1-2-3"] = _mv(
					"Taglio Cremisi",
					17.8,
					3.45,
					0.42,
					0.17,
					7.6,
					10.6,
					"slash_v",
					Color("#ff47c8"),
					{"launch": 7.6, "effect": "BLEED", "effect_chance": 1.0}
				)
				m["combos"]["2-3"] = _mv(
					"Iai Plasma Shot",
					14.8,
					16.0,
					0.38,
					0.15,
					5.2,
					8.2,
					"gun_rail_beam",
					Color("#b46bff"),
					{
						"kind": "projectile",
						"proj_color": Color("#b46bff"),
						"proj_speed": 30.0,
						"burst_count": 2,
						"effect": "BURN",
						"effect_chance": 0.85
					}
				)
				m["super"]["name"] = "ECLIPSE RONIN BEAM"
			elif form_id == "aledez_shadow_grip":
				m["idle_style"] = "gun_kata"
				m["archetype"] = "OMBRA TATTICA"
				m["passive_label"] = "Gun-Kata Silenzioso: frame rapidi, SHOCK e CURSE!"
				m["buttons"]["1"] = _mv("Colpo Silenzioso", 6.8, 2.75, 0.21, 0.09, 4.4, 4.0, "jab_l", c)
				m["buttons"]["2"] = _mv(
					"Dardi Ombra",
					8.8,
					16.0,
					0.30,
					0.12,
					-1.4,
					5.6,
					"gun_blast",
					c,
					{
						"kind": "projectile",
						"proj_color": Color("#5ce1ff"),
						"proj_speed": 28.0,
						"burst_count": 2,
						"effect": "SHOCK",
						"effect_chance": 0.72
					}
				)
				m["buttons"]["3"] = _mv(
					"Spazzata Shaolin", 8.2, 3.00, 0.26, 0.11, 5.8, 6.0, "sweep_low", Color("#e196ff")
				)
				m["buttons"]["4"] = _mv(
					"Passo d'Ombra",
					12.0,
					3.85,
					0.36,
					0.14,
					18.0,
					8.4,
					"dash_knee",
					Color("#b466ff"),
					{"kind": "dash", "effect": "CURSE", "effect_chance": 0.88, "cooldown": 1.5}
				)
				m["combos"]["1-1-1"] = _mv(
					"Triplo Eco Tattico",
					13.8,
					3.55,
					0.32,
					0.13,
					-1.8,
					8.2,
					"gun_spin",
					Color("#5ce1ff"),
					{"multi_hit": 3, "effect": "SHOCK", "effect_chance": 0.80}
				)
				m["combos"]["1-1-2"] = _mv(
					"Raggio d'Ombra",
					16.8,
					13.0,
					0.40,
					0.16,
					-2.5,
					9.6,
					"gun_rail_beam",
					Color("#b466ff"),
					{"kind": "beam", "effect": "CURSE", "effect_chance": 0.95}
				)
				m["combos"]["1-2-3"] = _mv(
					"Calcio Eclisse",
					16.0,
					3.25,
					0.38,
					0.15,
					7.2,
					10.0,
					"spin_kick",
					Color("#5ce1ff"),
					{"launch": 7.4, "effect": "SHOCK", "effect_chance": 0.90}
				)
				m["combos"]["2-3"] = _mv(
					"Proiettile Silenzioso",
					14.2,
					16.0,
					0.34,
					0.14,
					5.4,
					7.8,
					"gun_blast",
					c,
					{
						"kind": "projectile",
						"proj_color": Color("#b466ff"),
						"proj_speed": 30.0,
						"burst_count": 3,
						"effect": "CURSE",
						"effect_chance": 0.85
					}
				)
				m["super"]["name"] = "RAIL SILENZIOSO SLUG"
				m["super"]["effect"] = "CURSE"
			elif form_id == "aledez_demon":
				m["buttons"]["2"]["proj_color"] = Color("#ff2442")
				m["buttons"]["4"]["proj_color"] = Color("#ff2442")
				m["combos"]["1-1-2"]["dmg"] = 18.8
				m["super"]["trail"] = Color("#ff2442")
				m["super"]["dmg"] = 29.5

		"manuelito":
			var c := Color("#4da8ff")
			var cu := Color("#b466ff")
			m = {
				"idle_style": "occult",
				"archetype": "OCCULTISTA RUNICO",
				"passive_label": "Sifone Runico: la Presa cura +6 HP e applica CURSE!",
				"weapon_id": "occult_grimoire",
				"accent": c,
				"buttons":
				{
					"1": _mv("Palmo Runico", 6.2, 2.65, 0.26, 0.12, 3.0, 4.2, "occult_palm_slash", c),
					"2":
					_mv(
						"Frusta del Mantello",
						8.4,
						3.35,
						0.32,
						0.14,
						3.8,
						5.8,
						"occult_whip_arc",
						cu,
						{"effect": "CURSE", "effect_chance": 0.60}
					),
					"3":
					_mv(
						"Sigillo a Terra",
						10.5,
						11.0,
						0.40,
						0.16,
						0.0,
						8.2,
						"cast_rune",
						cu,
						{"kind": "trap", "trap_radius": 3.0, "effect": "CURSE", "effect_chance": 0.90, "cooldown": 1.8}
					),
					"4":
					_mv(
						"Rune Orb",
						10.0,
						16.0,
						0.40,
						0.17,
						-1.0,
						6.4,
						"grimoire_beam",
						c,
						{
							"kind": "projectile",
							"proj_color": c,
							"proj_speed": 18.5,
							"effect": "CURSE",
							"effect_chance": 1.0
						}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Triplice Runa",
						12.2,
						3.30,
						0.38,
						0.15,
						3.5,
						7.6,
						"cast_wave",
						c,
						{"multi_hit": 2, "effect": "CURSE", "effect_chance": 0.85}
					),
					"1-1-2":
					_mv(
						"Vortice Runico",
						16.2,
						4.10,
						0.48,
						0.20,
						2.0,
						-4.5,
						"occult_nova",
						cu,
						{"kind": "pull", "pull_victim": true, "effect": "CURSE", "effect_chance": 1.0}
					),
					"1-2-3":
					_mv(
						"Compressione Totale",
						17.5,
						12.0,
						0.50,
						0.22,
						1.5,
						10.2,
						"occult_nova",
						cu,
						{"kind": "trap", "trap_radius": 3.6, "launch": 6.4, "effect": "STUN", "effect_chance": 0.78}
					),
					"1-4":
					_mv(
						"Doppio Glifo",
						14.2,
						16.0,
						0.42,
						0.17,
						0.0,
						7.4,
						"grimoire_beam",
						c,
						{
							"kind": "projectile",
							"proj_color": cu,
							"proj_speed": 21.0,
							"burst_count": 2,
							"effect": "CURSE",
							"effect_chance": 1.0
						}
					),
				},
				"grab":
				_mv(
					"Sifone d'Anima (+6 HP)",
					14.5,
					3.00,
					0.48,
					0.18,
					2.5,
					10.5,
					"cast_wave",
					cu,
					{"kind": "grab", "heal_self": 6.0, "effect": "CURSE", "effect_chance": 1.0, "breaks_guard": true}
				),
				"super":
				_mv(
					"ABISSO RUNICO DEMONIACO",
					27.5,
					13.0,
					0.72,
					0.26,
					0.0,
					13.5,
					"overdrive_pose",
					cu,
					{
						"kind": "beam",
						"heal_self": 12.0,
						"breaks_guard": true,
						"super_armor": true,
						"cooldown": 6.2,
						"effect": "CURSE",
						"effect_chance": 1.0
					}
				),
			}
			if form_id == "manuelito_demon":
				m["buttons"]["4"]["proj_color"] = Color("#ff2b4a")
				m["buttons"]["4"]["dmg"] = 13.0
				m["combos"]["1-2-3"]["effect"] = "STUN"
				m["super"]["trail"] = Color("#ff2b4a")

		"sonny_sawjer":
			var c := Color("#ff2b4a")
			var o := Color("#ff5b14")
			m = {
				"idle_style": "chainsaw",
				"archetype": "BERSERKER MOTOSEGA",
				"passive_label": "Motosega & Tentacoli: raffiche BLEED e trazione brutale!",
				"weapon_id": "chainsaw_sawjer",
				"accent": c,
				"buttons":
				{
					"1":
					_mv(
						"Chainsaw Jab",
						7.8,
						2.95,
						0.28,
						0.12,
						5.2,
						4.4,
						"slash_h",
						o,
						{"effect": "BLEED", "effect_chance": 0.50}
					),
					"2":
					_mv(
						"Squarcio Verticale",
						10.6,
						3.15,
						0.34,
						0.15,
						6.0,
						6.4,
						"chainsaw_rip",
						c,
						{"effect": "BLEED", "effect_chance": 0.78}
					),
					"3":
					_mv(
						"Mercer Whip Pull",
						9.6,
						6.20,
						0.42,
						0.16,
						2.5,
						-10.5,
						"tentacle_whip",
						c,
						{"kind": "pull", "pull_victim": true, "effect": "BLEED", "effect_chance": 0.75, "cooldown": 1.5}
					),
					"4":
					_mv(
						"Chainsaw Rush",
						13.8,
						3.70,
						0.44,
						0.16,
						21.0,
						10.5,
						"dash_slash",
						o,
						{
							"kind": "dash",
							"breaks_guard": true,
							"super_armor": true,
							"effect": "BLEED",
							"effect_chance": 1.0,
							"cooldown": 2.0
						}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Sawjer Tri-Shred",
						15.8,
						3.30,
						0.42,
						0.15,
						7.2,
						9.8,
						"spin_slash",
						c,
						{"multi_hit": 3, "effect": "BLEED", "effect_chance": 1.0}
					),
					"1-1-2":
					_mv(
						"Carnage Uppercut",
						18.0,
						3.40,
						0.48,
						0.20,
						8.2,
						10.8,
						"uppercut",
						Color("#ff1233"),
						{"launch": 8.0, "effect": "BLEED", "effect_chance": 1.0}
					),
					"1-2-3":
					_mv(
						"Bio-Tendril Guillotine",
						19.2,
						4.10,
						0.50,
						0.20,
						9.5,
						11.8,
						"overhead_slam",
						c,
						{"breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 0.90}
					),
					"3-2":
					_mv(
						"Reel & Decapitate",
						16.4,
						3.55,
						0.44,
						0.18,
						6.5,
						9.8,
						"chainsaw_rip",
						Color("#ff1233"),
						{"effect": "BLEED", "effect_chance": 1.0}
					),
				},
				"grab":
				_mv(
					"Tentacle Yank (ATTIRA!)",
					16.5,
					4.80,
					0.46,
					0.18,
					4.0,
					-9.0,
					"grab_throw",
					c,
					{"kind": "grab", "pull_victim": true, "effect": "BLEED", "effect_chance": 1.0, "breaks_guard": true}
				),
				"super":
				_mv(
					"BLACKLIGHT OVERDRIVE",
					29.0,
					5.40,
					0.72,
					0.24,
					15.0,
					15.0,
					"overdrive_pose",
					Color("#ff1233"),
					{
						"kind": "aoe",
						"launch": 8.6,
						"breaks_guard": true,
						"super_armor": true,
						"multi_hit": 3,
						"cooldown": 6.2,
						"effect": "BLEED",
						"effect_chance": 1.0
					}
				),
			}
			if form_id == "sonny_risveglio":
				m["idle_style"] = "chainsaw"
				m["archetype"] = "RISVEGLIO TENTACOLARE"
				m["passive_label"] = "Tentacoli Estensibili: frustate lunghe, Pull e 4-hit BLEED!"
				m["buttons"]["1"] = _mv(
					"Frustata Tentacolare",
					8.8,
					3.80,
					0.28,
					0.12,
					5.6,
					4.8,
					"tentacle_whip",
					c,
					{"effect": "BLEED", "effect_chance": 0.72}
				)
				m["buttons"]["3"] = _mv(
					"Mercer Mega-Pull",
					10.6,
					7.40,
					0.40,
					0.15,
					2.5,
					-12.0,
					"tentacle_whip",
					Color("#ff1233"),
					{"kind": "pull", "pull_victim": true, "effect": "BLEED", "effect_chance": 0.90, "cooldown": 1.4}
				)
				m["combos"]["1-1-1"] = _mv(
					"Sawjer Tentacle Flurry",
					17.6,
					3.90,
					0.46,
					0.15,
					7.6,
					10.4,
					"spin_slash",
					c,
					{"multi_hit": 4, "effect": "BLEED", "effect_chance": 1.0}
				)
				m["combos"]["1-2-3"] = _mv(
					"Morsa Tentacolare",
					20.8,
					4.40,
					0.50,
					0.20,
					9.8,
					12.2,
					"overhead_slam",
					Color("#ff1233"),
					{"breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 1.0}
				)
				m["super"] = _mv(
					"SAWJER COMBO 45-HIT",
					31.0,
					5.80,
					0.76,
					0.22,
					16.0,
					15.2,
					"overdrive_pose",
					Color("#ff1233"),
					{
						"kind": "aoe",
						"launch": 8.8,
						"breaks_guard": true,
						"super_armor": true,
						"multi_hit": 4,
						"cooldown": 6.2,
						"effect": "BLEED",
						"effect_chance": 1.0
					}
				)
			elif form_id == "sonny_final":
				m["idle_style"] = "chainsaw"
				m["archetype"] = "STADIO FINALE BIOMECCANICO"
				m["passive_label"] = "Fauci Toraciche + Motosega Cremisi: drenaggio HP e 5-hit!"
				m["buttons"]["2"] = _mv(
					"Squarcio Cremisi",
					13.5,
					3.45,
					0.34,
					0.15,
					6.8,
					7.6,
					"chainsaw_rip",
					Color("#ff1233"),
					{"super_armor": true, "effect": "BLEED", "effect_chance": 1.0}
				)
				m["buttons"]["4"] = _mv(
					"Carica Sventratrice",
					16.5,
					4.10,
					0.44,
					0.16,
					22.0,
					11.4,
					"dash_slash",
					Color("#ff1233"),
					{
						"kind": "dash",
						"breaks_guard": true,
						"super_armor": true,
						"effect": "ARMOR_BREAK",
						"effect_chance": 1.0,
						"cooldown": 1.9
					}
				)
				m["combos"]["1-2-3"] = _mv(
					"Ghigliottina Biomeccanica",
					23.5,
					4.40,
					0.50,
					0.20,
					10.2,
					12.8,
					"overhead_slam",
					Color("#ff1233"),
					{"breaks_guard": true, "super_armor": true, "effect": "ARMOR_BREAK", "effect_chance": 1.0}
				)
				m["grab"] = _mv(
					"Morso del Torace (+8 HP)",
					18.0,
					5.10,
					0.48,
					0.18,
					4.5,
					-10.5,
					"grab_throw",
					Color("#ff1233"),
					{
						"kind": "grab",
						"pull_victim": true,
						"heal_self": 8.0,
						"effect": "BLEED",
						"effect_chance": 1.0,
						"breaks_guard": true
					}
				)
				m["super"] = _mv(
					"APOCALISSE SAWJER 45-HIT",
					33.5,
					6.00,
					0.78,
					0.22,
					16.5,
					16.0,
					"overdrive_pose",
					Color("#ff1233"),
					{
						"kind": "aoe",
						"launch": 9.2,
						"breaks_guard": true,
						"super_armor": true,
						"multi_hit": 5,
						"cooldown": 6.4,
						"effect": "STUN",
						"effect_chance": 1.0
					}
				)

		"dazz":
			var c := Color("#ff4d8d")
			var w := Color("#ff9dc4")
			m = {
				"idle_style": "boxer",
				"archetype": "RUSHDOWN / CAOTICO ACROBATICO",
				"passive_label": "Stile Lupo & Vortice: scatti rapidi, schivata selvaggia e Morso Rotante!",
				"weapon_id": "brass_knuckles",
				"accent": c,
				"buttons":
				{
					"1":
					_mv(
						"Graffi di Strada",
						6.2,
						2.55,
						0.22,
						0.09,
						5.2,
						3.8,
						"jab_l",
						c,
						{"effect": "BLEED", "effect_chance": 0.40}
					),
					"2":
					_mv(
						"Zanna & Ruota",
						8.6,
						2.85,
						0.30,
						0.13,
						6.6,
						5.6,
						"spin_kick",
						w,
						{"multi_hit": 2, "effect": "BLEED", "effect_chance": 0.55}
					),
					"3":
					_mv(
						"Spazzata Ferale",
						7.8,
						2.95,
						0.29,
						0.12,
						5.8,
						5.4,
						"sweep_low",
						c,
						{"effect": "SHOCK", "effect_chance": 0.35}
					),
					"4":
					_mv(
						"Fionda del Lupo",
						12.2,
						3.80,
						0.38,
						0.14,
						21.5,
						9.2,
						"dash_knee",
						w,
						{"kind": "dash", "effect": "BLEED", "effect_chance": 0.85, "cooldown": 1.45}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Capriola del Branco",
						13.4,
						3.05,
						0.36,
						0.13,
						8.2,
						8.8,
						"spin_kick",
						c,
						{"multi_hit": 2, "effect": "BLEED", "effect_chance": 0.72}
					),
					"1-1-2":
					_mv(
						"Spaccamascella",
						16.0,
						3.05,
						0.42,
						0.16,
						8.0,
						9.4,
						"uppercut",
						w,
						{"launch": 8.8, "effect": "STUN", "effect_chance": 0.60}
					),
					"1-2-3":
					_mv(
						"Balzo del Diavolo",
						17.2,
						3.55,
						0.42,
						0.16,
						15.0,
						10.6,
						"dash_knee",
						c,
						{"kind": "dash", "launch": 6.2, "effect": "BLEED", "effect_chance": 0.90}
					),
					"2-3":
					_mv(
						"Morso Rotante",
						15.8,
						3.25,
						0.40,
						0.16,
						7.6,
						10.2,
						"spin_slash",
						w,
						{"breaks_guard": true, "multi_hit": 2, "effect": "ARMOR_BREAK", "effect_chance": 0.90}
					),
				},
				"grab":
				_mv(
					"Passo d'Ombra",
					14.2,
					2.85,
					0.42,
					0.16,
					6.2,
					11.4,
					"grab_throw",
					c,
					{"kind": "grab", "launch": 5.0, "breaks_guard": true, "effect": "BLEED", "effect_chance": 0.65}
				),
				"super":
				_mv(
					"FRENESIA ALPHA",
					27.5,
					5.10,
					0.66,
					0.22,
					17.0,
					14.8,
					"overdrive_pose",
					c,
					{
						"kind": "aoe",
						"launch": 8.4,
						"breaks_guard": true,
						"super_armor": true,
						"multi_hit": 4,
						"cooldown": 5.8,
						"effect": "BLEED",
						"effect_chance": 1.0
					}
				),
			}

		"vecchio_mihay":
			var c := Color("#ff9b42")
			m = {
				"idle_style": "occult",
				"archetype": "CUSTODE DEI GUFI",
				"passive_label": "Bastone Totem: portata lunga & maledizioni d'ambra!",
				"weapon_id": "owl_staff",
				"accent": c,
				"buttons":
				{
					"1": _mv("Colpo di Bastone", 7.0, 2.95, 0.28, 0.13, 3.4, 4.4, "slash_h", c),
					"2": _mv("Spazzata Antica", 8.8, 3.05, 0.32, 0.15, 4.0, 5.8, "sweep_low", Color("#ffbe5c")),
					"3":
					_mv(
						"Totem Sigil Trap",
						11.0,
						11.0,
						0.42,
						0.16,
						0.0,
						8.6,
						"cast_rune",
						c,
						{"kind": "trap", "trap_radius": 3.1, "effect": "CURSE", "effect_chance": 0.90, "cooldown": 1.9}
					),
					"4":
					_mv(
						"Maledizione del Gufo",
						10.5,
						16.0,
						0.42,
						0.17,
						0.0,
						6.2,
						"cast_wave",
						c,
						{
							"kind": "projectile",
							"proj_color": c,
							"proj_speed": 17.5,
							"effect": "CURSE",
							"effect_chance": 1.0
						}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Bastone della Sala",
						13.0,
						3.25,
						0.40,
						0.16,
						4.5,
						8.4,
						"staff_smash",
						c,
						{"effect": "CURSE", "effect_chance": 0.80}
					),
					"1-1-2":
					_mv(
						"Onda del Totem",
						16.2,
						4.20,
						0.50,
						0.22,
						2.2,
						10.4,
						"ground_pound",
						Color("#ffaa33"),
						{"kind": "aoe", "effect": "CURSE", "effect_chance": 1.0}
					),
					"1-2-3":
					_mv(
						"Giudizio dei Gufi",
						16.8,
						12.0,
						0.48,
						0.20,
						0.0,
						9.6,
						"grimoire_beam",
						c,
						{"kind": "beam", "effect": "CURSE", "effect_chance": 1.0}
					),
					"2-3":
					_mv(
						"Trappola Ancestrale",
						13.8,
						11.0,
						0.42,
						0.18,
						0.0,
						9.0,
						"cast_rune",
						Color("#ffbe5c"),
						{"kind": "trap", "trap_radius": 3.4, "effect": "STUN", "effect_chance": 0.65}
					),
				},
				"grab":
				_mv(
					"Vincolo d'Ambra",
					14.5,
					2.85,
					0.48,
					0.18,
					2.5,
					11.6,
					"cast_wave",
					c,
					{"kind": "grab", "effect": "CURSE", "effect_chance": 1.0, "breaks_guard": true}
				),
				"super":
				_mv(
					"TEMPESTA DELLA OWL CAVE",
					26.5,
					5.80,
					0.72,
					0.26,
					0.0,
					14.2,
					"overdrive_pose",
					c,
					{
						"kind": "aoe",
						"breaks_guard": true,
						"super_armor": true,
						"cooldown": 6.4,
						"effect": "CURSE",
						"effect_chance": 1.0
					}
				),
			}

		"scarecrow_fighter":
			var c := Color("#39ff6d")
			var p := Color("#52ff4d")
			m = {
				"idle_style": "chainsaw",
				"archetype": "MIETITORE TOSSICO",
				"passive_label": "Falce Infetta: portata estrema & nuvole POISON!",
				"weapon_id": "slaughter_scythe",
				"accent": c,
				"buttons":
				{
					"1":
					_mv(
						"Artiglio Infetto",
						7.2,
						2.95,
						0.28,
						0.13,
						4.2,
						4.6,
						"slash_h",
						p,
						{"effect": "POISON", "effect_chance": 0.50}
					),
					"2":
					_mv(
						"Taglio Incrociato",
						9.6,
						3.15,
						0.34,
						0.15,
						5.0,
						6.2,
						"scythe_reap",
						c,
						{"effect": "POISON", "effect_chance": 0.70}
					),
					"3":
					_mv(
						"Mina di Spore",
						10.2,
						11.0,
						0.42,
						0.17,
						0.0,
						7.6,
						"cast_rune",
						p,
						{"kind": "trap", "trap_radius": 3.2, "effect": "POISON", "effect_chance": 1.0, "cooldown": 1.8}
					),
					"4":
					_mv(
						"Nube Tossica",
						9.8,
						16.0,
						0.40,
						0.17,
						0.0,
						5.4,
						"cast_wave",
						c,
						{
							"kind": "projectile",
							"proj_color": c,
							"proj_speed": 16.5,
							"burst_count": 2,
							"effect": "POISON",
							"effect_chance": 1.0
						}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Falce della Slaughterhouse",
						14.4,
						3.40,
						0.42,
						0.18,
						6.2,
						9.2,
						"spin_slash",
						c,
						{"multi_hit": 2, "effect": "POISON", "effect_chance": 1.0}
					),
					"1-1-2":
					_mv(
						"Esplosione Spore",
						16.8,
						4.25,
						0.50,
						0.22,
						2.8,
						10.0,
						"ground_pound",
						p,
						{"kind": "aoe", "effect": "POISON", "effect_chance": 1.0}
					),
					"1-2-3":
					_mv(
						"Mietitura Virale",
						17.5,
						3.65,
						0.48,
						0.20,
						7.0,
						11.2,
						"scythe_reap",
						c,
						{"breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 0.80}
					),
					"1-4":
					_mv(
						"Sputo Acido",
						13.6,
						12.0,
						0.42,
						0.16,
						0.0,
						7.2,
						"grimoire_beam",
						p,
						{"kind": "beam", "effect": "POISON", "effect_chance": 1.0}
					),
				},
				"grab":
				_mv(
					"Uncino del Mietitore",
					15.0,
					3.80,
					0.48,
					0.19,
					3.0,
					-7.5,
					"scythe_reap",
					c,
					{
						"kind": "grab",
						"pull_victim": true,
						"effect": "POISON",
						"effect_chance": 1.0,
						"breaks_guard": true
					}
				),
				"super":
				_mv(
					"PESTILENZA DEL CAMPO",
					26.0,
					5.80,
					0.72,
					0.26,
					2.0,
					13.8,
					"overdrive_pose",
					p,
					{
						"kind": "aoe",
						"breaks_guard": true,
						"super_armor": true,
						"cooldown": 6.4,
						"effect": "POISON",
						"effect_chance": 1.0
					}
				),
			}

		"bat_samurai":
			var c := Color("#a06bff")
			m = {
				"idle_style": "samurai",
				"archetype": "RONIN LUNARE",
				"passive_label": "Estrazione Iaido: colpi critici BLEED & onde lunari!",
				"weapon_id": "katana_shadow",
				"accent": c,
				"buttons":
				{
					"1":
					_mv(
						"Estrazione Rapida",
						8.0,
						3.05,
						0.26,
						0.11,
						5.4,
						4.8,
						"iaido_draw",
						c,
						{"effect": "BLEED", "effect_chance": 0.45}
					),
					"2":
					_mv(
						"Rovescio Oscuro",
						10.2,
						3.15,
						0.30,
						0.14,
						5.8,
						6.2,
						"slash_v",
						Color("#c094ff"),
						{"effect": "BLEED", "effect_chance": 0.65}
					),
					"3":
					_mv(
						"Battito d'Ombra",
						10.8,
						3.80,
						0.38,
						0.15,
						19.5,
						8.0,
						"dash_slash",
						c,
						{"kind": "dash", "effect": "BLEED", "effect_chance": 0.85, "cooldown": 1.7}
					),
					"4":
					_mv(
						"Onda Lunare",
						11.2,
						16.0,
						0.38,
						0.16,
						1.5,
						7.2,
						"slash_h",
						Color("#d0b0ff"),
						{
							"kind": "projectile",
							"proj_color": c,
							"proj_speed": 22.0,
							"effect": "BLEED",
							"effect_chance": 0.90
						}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Taglio Celeste",
						15.2,
						3.40,
						0.40,
						0.16,
						7.2,
						10.2,
						"spin_slash",
						Color("#d0b0ff"),
						{"multi_hit": 2, "effect": "BLEED", "effect_chance": 1.0}
					),
					"1-1-2":
					_mv(
						"Schianto d'Ali",
						18.4,
						3.70,
						0.48,
						0.21,
						8.0,
						11.8,
						"overhead_slam",
						c,
						{"breaks_guard": true, "effect": "ARMOR_BREAK", "effect_chance": 1.0}
					),
					"1-2-3":
					_mv(
						"Zanna Notturna",
						18.0,
						4.10,
						0.44,
						0.17,
						16.5,
						11.2,
						"dash_slash",
						Color("#e0c4ff"),
						{"kind": "dash", "effect": "BLEED", "effect_chance": 1.0}
					),
					"2-4":
					_mv(
						"Crescente Gemello",
						15.5,
						16.0,
						0.42,
						0.17,
						2.0,
						8.0,
						"slash_h",
						c,
						{
							"kind": "projectile",
							"proj_color": c,
							"proj_speed": 25.0,
							"burst_count": 2,
							"effect": "BLEED",
							"effect_chance": 1.0
						}
					),
				},
				"grab":
				_mv(
					"Pommel Strike Disarm",
					15.8,
					2.85,
					0.48,
					0.18,
					4.2,
					12.6,
					"grab_throw",
					c,
					{"kind": "grab", "effect": "STUN", "effect_chance": 0.90, "breaks_guard": true}
				),
				"super":
				_mv(
					"ECLIPSE DI KATANAS",
					28.0,
					13.5,
					0.70,
					0.24,
					12.0,
					14.4,
					"overdrive_pose",
					Color("#c094ff"),
					{
						"kind": "beam",
						"breaks_guard": true,
						"super_armor": true,
						"cooldown": 6.0,
						"effect": "BLEED",
						"effect_chance": 1.0
					}
				),
			}

		_:  # mokujin
			var c := Color("#29a3ff")
			var r := Color("#ff2b4a")
			m = {
				"idle_style": "grappler",
				"archetype": "MIMIC INFETTO",
				"passive_label": "Mutazione Legno-Carne: raggio oculare & spore POISON!",
				"weapon_id": "",
				"accent": c,
				"buttons":
				{
					"1": _mv("Colpo Ligneo", 6.5, 2.55, 0.27, 0.12, 3.8, 4.2, "jab_l", c),
					"2": _mv("Calcio Mimic", 8.2, 2.80, 0.32, 0.14, 4.6, 5.4, "kick_high", c),
					"3":
					_mv(
						"Frustata Tentacolare",
						9.4,
						6.00,
						0.42,
						0.16,
						2.0,
						-9.8,
						"tentacle_whip",
						r,
						{
							"kind": "pull",
							"pull_victim": true,
							"effect": "POISON",
							"effect_chance": 0.80,
							"cooldown": 1.6
						}
					),
					"4":
					_mv(
						"Raggio Oculare",
						10.8,
						13.0,
						0.42,
						0.17,
						0.0,
						6.8,
						"grimoire_beam",
						r,
						{"kind": "beam", "effect": "POISON", "effect_chance": 0.95, "cooldown": 1.8}
					),
				},
				"combos":
				{
					"1-1-1":
					_mv(
						"Slam Infetto",
						13.0,
						3.00,
						0.40,
						0.18,
						5.4,
						8.8,
						"overhead_slam",
						Color("#52ff4d"),
						{"effect": "POISON", "effect_chance": 0.85}
					),
					"1-1-2":
					_mv(
						"Imitazione Furiosa",
						15.8,
						3.15,
						0.44,
						0.18,
						6.2,
						10.2,
						"spin_kick",
						c,
						{"multi_hit": 2, "effect": "SHOCK", "effect_chance": 0.75}
					),
					"1-2-3":
					_mv(
						"Artiglio Mimic",
						16.5,
						4.20,
						0.48,
						0.20,
						3.0,
						-8.5,
						"tentacle_whip",
						r,
						{"kind": "pull", "pull_victim": true, "effect": "POISON", "effect_chance": 1.0}
					),
					"2-4":
					_mv(
						"Occhio Cremisi",
						14.5,
						13.5,
						0.44,
						0.18,
						0.0,
						8.4,
						"grimoire_beam",
						r,
						{"kind": "beam", "effect": "BURN", "effect_chance": 0.85}
					),
				},
				"grab":
				_mv(
					"Stretta Mimic",
					15.0,
					2.80,
					0.50,
					0.20,
					3.0,
					12.2,
					"grab_throw",
					r,
					{"kind": "grab", "effect": "POISON", "effect_chance": 0.90, "breaks_guard": true}
				),
				"super":
				_mv(
					"MIMIC OVERLOAD BEAM",
					26.0,
					14.0,
					0.70,
					0.24,
					0.0,
					14.0,
					"overdrive_pose",
					r,
					{
						"kind": "beam",
						"breaks_guard": true,
						"super_armor": true,
						"cooldown": 6.2,
						"effect": "POISON",
						"effect_chance": 1.0
					}
				),
			}
	return m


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
