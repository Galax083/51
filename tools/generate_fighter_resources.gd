extends SceneTree

## Generatore headless delle 7 risorse ufficiali FighterData (.tres) per The Slaughter~out!? v1.5.
## Eseguire dopo --import --quit:
##   ~/tools/godot/godot --headless --path . --script res://tools/generate_fighter_resources.gd

const OUT_DIR := "res://resources/fighters/"


func _init() -> void:
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var fighters := _build_all_fighters()
	var ok_count := 0
	for fd in fighters:
		var path := OUT_DIR + fd.fighter_id + ".tres"
		var err := ResourceSaver.save(fd, path)
		if err != OK:
			printerr("[FAIL] Errore salvataggio ", path, " err=", err)
			quit(1)
			return
		ok_count += 1
		print("[OK] Generato: ", path, " (", fd.moves.size(), " mosse, UID=", fd.character_uid, ")")
	print("=== GENERATI %d FILE .tres IN %s ===" % [ok_count, OUT_DIR])
	quit(0)


func _mv(
	slot: int,
	mid: String,
	mname: String,
	cat: String,
	notation: String,
	desc: String,
	dmg: float,
	s_f: int,
	a_f: int,
	r_f: int,
	hs_f: int,
	bs_f: int,
	reach: float,
	dash_spd: float,
	knock: float,
	launch_v: float,
	anim_name: String,
	trail: Color,
	opts: Dictionary = {}
) -> MoveData:
	var m := MoveData.new()
	m.slot_index = slot
	m.move_id = mid
	m.move_name = mname
	m.category = cat
	m.input_notation = notation
	m.description = desc
	m.damage = dmg
	m.startup_frames = s_f
	m.active_frames = a_f
	m.recovery_frames = r_f
	m.hit_stun_frames = hs_f
	m.block_stun_frames = bs_f
	m.reach = reach
	m.dash_speed = dash_spd
	m.knockback = knock
	m.launch_velocity = launch_v
	m.anim = anim_name
	m.trail_color = trail
	m.proj_color = opts.get("proj_color", trail)
	m.proj_speed = float(opts.get("proj_speed", 22.0))
	m.burst_count = int(opts.get("burst_count", 1))
	m.trap_radius = float(opts.get("trap_radius", 2.9))
	m.multi_hit = int(opts.get("multi_hit", 1))
	m.sp_cost = float(opts.get("sp_cost", 0.0))
	m.jp_cost = float(opts.get("jp_cost", 0.0))
	m.sp_gain = float(opts.get("sp_gain", 8.0))
	m.jp_gain = float(opts.get("jp_gain", 8.0))
	m.cooldown = float(opts.get("cooldown", 0.0))
	m.kind = str(opts.get("kind", "melee"))
	m.breaks_guard = bool(opts.get("breaks_guard", false))
	m.hits_low = bool(opts.get("hits_low", false))
	m.super_armor = bool(opts.get("super_armor", false))
	m.pull_victim = bool(opts.get("pull_victim", false))
	m.hard_knockdown = bool(opts.get("hard_knockdown", false))
	m.heal_self = float(opts.get("heal_self", 0.0))
	m.is_jankie_link = bool(opts.get("is_jankie_link", false))
	m.effect = str(opts.get("effect", ""))
	m.effect_chance = float(opts.get("effect_chance", 0.0))
	if opts.has("curve"):
		m.velocity_curve = opts["curve"]
	elif m.kind == "dash":
		m.velocity_curve = PackedFloat32Array([0.2, 1.0, 0.85, 0.15])
	else:
		m.velocity_curve = PackedFloat32Array([0.0, 0.9, 0.3, 0.0])
	return m


func _build_15(cfg: Dictionary) -> FighterData:
	var fd := FighterData.new()
	fd.fighter_id = str(cfg["id"])
	fd.character_uid = str(cfg["uid"])
	fd.display_name = str(cfg["name"])
	fd.archetype = str(cfg["archetype"])
	fd.idle_style = str(cfg["idle_style"])
	fd.weapon_id = str(cfg["weapon_id"])
	fd.accent_color = cfg["accent"]
	fd.max_hp = 1000.0
	fd.max_sp = 100.0
	fd.max_jp = 100.0
	fd.max_fp = 100.0
	fd.final_bar_enabled = false
	fd.atk_stat = int(cfg["atk"])
	fd.def_stat = int(cfg["def"])
	fd.vel_stat = int(cfg["vel"])
	fd.base_move_speed = float(cfg["speed"])
	fd.jump_velocity = float(cfg["jump"])
	fd.base_sub_cooldown = float(cfg.get("sub_cd", 4.0))
	fd.base_dash_cooldown = float(cfg.get("dash_cd", 0.58))

	var mods: Array[StatModifier] = []
	for im in cfg.get("innate_mods", []):
		mods.append(im)
	fd.innate_modifiers = mods

	var c: Color = cfg["accent"]
	var c2: Color = cfg["accent2"]
	var names: Array = cfg["names"]
	var descs: Array = cfg["descs"]
	var anims: Dictionary = cfg.get("anims", {})
	var eff: String = str(cfg.get("effect", ""))
	var m11_opts: Dictionary = cfg.get("m11_opts", {})
	var m12_opts: Dictionary = cfg.get("m12_opts", {})
	var m13_opts: Dictionary = cfg.get("m13_opts", {})

	var mv_arr: Array[MoveData] = []
	mv_arr.append(
		_mv(
			1,
			"m01_light_combo",
			names[0],
			"base",
			"{LIGHT}→{LIGHT}→{LIGHT}→{LIGHT}",
			descs[0],
			100.0,
			6,
			5,
			11,
			18,
			9,
			2.75,
			5.2,
			4.2,
			0.0,
			str(anims.get("1", "jab_l")),
			c,
			{"sp_gain": 6.0, "jp_gain": 18.0, "multi_hit": 2, "effect": eff, "effect_chance": 0.35}
		)
	)
	mv_arr.append(
		_mv(
			2,
			"m02_heavy_combo",
			names[1],
			"base",
			"{HEAVY}→{HEAVY}→{HEAVY}",
			descs[1],
			160.0,
			12,
			7,
			16,
			24,
			13,
			3.05,
			6.2,
			7.6,
			0.0,
			str(anims.get("2", "hook_r")),
			c2,
			{"sp_gain": 20.0, "jp_gain": 8.0, "effect": eff, "effect_chance": 0.55}
		)
	)
	mv_arr.append(
		_mv(
			3,
			"m03_launcher",
			names[2],
			"mista",
			"{LIGHT}→{LIGHT}→{HEAVY}",
			descs[2],
			120.0,
			10,
			6,
			15,
			28,
			12,
			3.00,
			6.8,
			4.6,
			10.6,
			str(anims.get("3", "uppercut")),
			c2,
			{"sp_gain": 12.0, "jp_gain": 12.0}
		)
	)
	mv_arr.append(
		_mv(
			4,
			"m04_guard_breaker",
			names[3],
			"mista",
			"{LIGHT}→{HEAVY}→{HEAVY}",
			descs[3],
			150.0,
			12,
			7,
			17,
			26,
			16,
			3.15,
			7.0,
			9.2,
			0.0,
			str(anims.get("4", "overhead_slam")),
			c2,
			{"breaks_guard": true, "sp_gain": 12.0, "jp_gain": 10.0, "effect": "ARMOR_BREAK", "effect_chance": 0.90}
		)
	)
	mv_arr.append(
		_mv(
			5,
			"m05_charged_heavy",
			names[4],
			"caricata",
			"{HEAVY} (tenuto)",
			descs[4],
			130.0,
			14,
			8,
			18,
			30,
			18,
			3.25,
			8.2,
			10.5,
			0.0,
			str(anims.get("5", "overhead_slam")),
			c2,
			{
				"breaks_guard": true,
				"super_armor": true,
				"sp_gain": 14.0,
				"jp_gain": 10.0,
				"effect": "ARMOR_BREAK",
				"effect_chance": 1.0
			}
		)
	)
	mv_arr.append(
		_mv(
			6,
			"m06_low_sweep",
			names[5],
			"direzionale",
			"{BACK}+{LIGHT}",
			descs[5],
			70.0,
			8,
			6,
			13,
			20,
			10,
			2.95,
			6.2,
			5.4,
			0.0,
			"sweep_low",
			c,
			{"hits_low": true, "sp_gain": 8.0, "jp_gain": 10.0}
		)
	)
	mv_arr.append(
		_mv(
			7,
			"m07_advancing_heavy",
			names[6],
			"direzionale",
			"{FWD}+{HEAVY}",
			descs[6],
			110.0,
			10,
			7,
			14,
			22,
			12,
			3.60,
			14.5,
			8.0,
			0.0,
			str(anims.get("7", "dash_knee")),
			c2,
			{"kind": "dash", "sp_gain": 12.0, "jp_gain": 8.0}
		)
	)
	mv_arr.append(
		_mv(
			8,
			"m08_dash_attack",
			names[7],
			"mobilita",
			"{DASH}+{LIGHT}",
			descs[7],
			60.0,
			6,
			6,
			11,
			16,
			8,
			3.30,
			16.0,
			5.8,
			0.0,
			str(anims.get("8", "dash_knee")),
			c,
			{"kind": "dash", "sp_gain": 8.0, "jp_gain": 10.0}
		)
	)
	mv_arr.append(
		_mv(
			9,
			"m09_air_combo",
			names[8],
			"aerea",
			"{JUMP}+{LIGHT}→{LIGHT}",
			descs[8],
			90.0,
			6,
			6,
			10,
			20,
			8,
			2.90,
			5.5,
			4.2,
			4.6,
			str(anims.get("9", "kick_high")),
			c,
			{"multi_hit": 2, "sp_gain": 8.0, "jp_gain": 12.0}
		)
	)
	mv_arr.append(
		_mv(
			10,
			"m10_air_slam",
			names[9],
			"aerea",
			"{JUMP}+{HEAVY}",
			descs[9],
			100.0,
			10,
			7,
			15,
			24,
			12,
			3.10,
			6.0,
			8.8,
			0.0,
			str(anims.get("10", "overhead_slam")),
			c2,
			{"hard_knockdown": true, "sp_gain": 10.0, "jp_gain": 10.0}
		)
	)

	var o11 := {"sp_cost": 25.0, "sp_gain": 0.0, "jp_gain": 14.0, "effect": eff, "effect_chance": 0.75}
	for k in m11_opts.keys():
		o11[k] = m11_opts[k]
	mv_arr.append(
		_mv(
			11,
			"m11_special_neutral",
			names[10],
			"speciale",
			"{SPECIAL} (25 SP)",
			descs[10],
			130.0,
			10,
			8,
			16,
			24,
			14,
			float(o11.get("reach", 3.45)),
			float(o11.get("dash", 8.5)),
			float(o11.get("knock", 8.8)),
			float(o11.get("launch", 0.0)),
			str(anims.get("11", "spin_kick")),
			c2,
			o11
		)
	)

	var o12 := {"sp_cost": 35.0, "sp_gain": 0.0, "jp_gain": 16.0, "kind": "dash", "effect": eff, "effect_chance": 0.85}
	for k in m12_opts.keys():
		o12[k] = m12_opts[k]
	mv_arr.append(
		_mv(
			12,
			"m12_special_offensive",
			names[11],
			"speciale",
			"{FWD}+{SPECIAL} (35 SP)",
			descs[11],
			150.0,
			12,
			9,
			18,
			28,
			15,
			float(o12.get("reach", 4.10)),
			float(o12.get("dash", 16.5)),
			float(o12.get("knock", 10.2)),
			float(o12.get("launch", 0.0)),
			str(anims.get("12", "dash_knee")),
			c2,
			o12
		)
	)

	var o13 := {
		"sp_cost": 30.0, "sp_gain": 0.0, "jp_gain": 14.0, "kind": "counter", "effect": eff, "effect_chance": 0.70
	}
	for k in m13_opts.keys():
		o13[k] = m13_opts[k]
	mv_arr.append(
		_mv(
			13,
			"m13_special_tactical",
			names[12],
			"speciale",
			"{BACK}+{SPECIAL} (30 SP)",
			descs[12],
			110.0,
			8,
			8,
			15,
			24,
			12,
			float(o13.get("reach", 3.20)),
			float(o13.get("dash", 5.0)),
			float(o13.get("knock", 9.6)),
			float(o13.get("launch", 0.0)),
			str(anims.get("13", "grab_throw")),
			c,
			o13
		)
	)

	mv_arr.append(
		_mv(
			14,
			"m14_jankie_link",
			names[13],
			"jankie",
			"Combo+{SPECIAL} (100 JP)",
			descs[13],
			260.0,
			11,
			12,
			20,
			34,
			20,
			5.20,
			14.0,
			14.5,
			8.2,
			"overdrive_pose",
			c2,
			{
				"kind": "aoe",
				"jp_cost": 100.0,
				"sp_gain": 0.0,
				"jp_gain": 0.0,
				"breaks_guard": true,
				"super_armor": true,
				"hard_knockdown": true,
				"multi_hit": 3,
				"is_jankie_link": true,
				"effect": "STUN",
				"effect_chance": 1.0
			}
		)
	)
	mv_arr.append(
		_mv(
			15,
			"m15_substitution",
			names[14],
			"difesa",
			"{SUBSTITUTION} (CD)",
			descs[14],
			0.0,
			2,
			6,
			8,
			0,
			0,
			2.0,
			0.0,
			0.0,
			0.0,
			"dash_step",
			c,
			{"kind": "substitution", "cooldown": fd.base_sub_cooldown, "sp_gain": 0.0, "jp_gain": 0.0}
		)
	)

	fd.moves = mv_arr

	var portrait_path: String = str(cfg.get("portrait_path", "res://assets/ui/portrait_%s.jpg" % fd.fighter_id))
	var card_path: String = str(cfg.get("card_path", portrait_path))
	var vs_bust_path: String = str(cfg.get("vs_bust_path", portrait_path))
	if ResourceLoader.exists(portrait_path):
		fd.portrait_texture = load(portrait_path) as Texture2D
	if ResourceLoader.exists(card_path):
		fd.card_texture = load(card_path) as Texture2D
	if ResourceLoader.exists(vs_bust_path):
		fd.vs_bust_texture = load(vs_bust_path) as Texture2D
	var form_map: Dictionary = {}
	var raw_forms: Dictionary = cfg.get("form_portraits", {})
	for fk in raw_forms.keys():
		var fp: String = str(raw_forms[fk])
		if ResourceLoader.exists(fp):
			form_map[fk] = load(fp) as Texture2D
	fd.form_portraits = form_map
	return fd


func _build_all_fighters() -> Array[FighterData]:
	var out: Array[FighterData] = []
	(
		out
		. append(
			_build_15(
				{
					"id": "nastysean",
					"uid": "15120031570",
					"name": "Nastysean",
					"archetype": "Hybrid Rushdown / Counter-Striker",
					"idle_style": "boxer",
					"weapon_id": "brass_knuckles",
					"accent": Color("#ff7b1c"),
					"accent2": Color("#5ce1ff"),
					"atk": 4,
					"def": 4,
					"vel": 4,
					"speed": 7.4,
					"jump": 10.6,
					"effect": "SHOCK",
					"innate_mods": [StatModifier.make_nastysean_stamina_malus()],
					"names":
					[
						"Sequenza del Cortile",
						"Distruzione Primaverile",
						"Rampa d'Aria",
						"Spacca-Guardia Ns",
						"Pugno del Marinaio",
						"Spazzata Rasoterra Ns",
						"Affondo Esplosivo Ns",
						"Scatto di Spiga",
						"Raffica Sospesa",
						"Caduta del Martello",
						"Ruggito Kyokushin",
						"Furia del Mare",
						"Presa & Ribaltamento Ns",
						"L'Eco di Nastysean",
						"Ombra Dietro le Spalle",
					],
					"descs":
					[
						"Jab-cross di boxe, low kick e gancio secco; genera JP.",
						"Jab-cross, gomito Muay Thai, calcio circolare e dritto pesante; genera SP.",
						"Montante e calcio ascendente che solleva l'avversario.",
						"Diretto ginocchiata Muay Thai e percussione pesante spezza-parata.",
						"Colpo d'impeto caricato con guard break istantaneo.",
						"Low kick rapido che colpisce sotto la guardia alta.",
						"Passo esplosivo in avanti per chiudere la distanza.",
						"Entrata fulminea in corsa per riprendere pressione.",
						"Doppia percussione in volo dopo il lancio.",
						"Schiacciata discendente che riporta a terra il bersaglio.",
						"Calcio Kyokushin firma a corta-media distanza (25 SP).",
						"Ginocchiata Muay Thai ad alta priorità (35 SP).",
						"Sbilanciamento e contromossa tecnica (30 SP).",
						"Jankie Link: catena gatling di arti marziali (100 JP).",
						"Sostituzione: schiva a tempo e riappare alle spalle.",
					],
					"anims":
					{
						"1": "jab_l",
						"2": "hook_r",
						"3": "uppercut",
						"4": "dash_knee",
						"5": "overhead_slam",
						"11": "kick_high",
						"12": "dash_knee",
						"13": "grab_throw"
					},
					"portrait_path": "res://assets/ui/portrait_nastysean.jpg",
					"form_portraits":
					{
						"nasty_katana_grip": "res://assets/ui/portrait_form_nasty_katana_grip.jpg",
					},
				}
			)
		)
	)
	(
		out
		. append(
			_build_15(
				{
					"id": "sonny_sawjer",
					"uid": "17120031570",
					"name": "Sonny Sawjer",
					"archetype": "Rushdown Caotico / Brawler Tecnico",
					"idle_style": "chainsaw",
					"weapon_id": "chainsaw_sawjer",
					"accent": Color("#ff2b4a"),
					"accent2": Color("#ff5b14"),
					"atk": 5,
					"def": 3,
					"vel": 4,
					"speed": 7.2,
					"jump": 10.2,
					"effect": "BLEED",
					"names":
					[
						"Sangue & Resina",
						"Rabbia Kyokushin",
						"Slancio Sawjer",
						"Sgasata Sawjer",
						"Pugno del Demone",
						"Taglio dell'Erba",
						"Testata Meteora",
						"Pressione da Strada",
						"Trottola SS",
						"Ascia Sawjer",
						"Ruggito Sawjer",
						"Electric Sawjer Fist",
						"Sorriso nel Vuoto",
						"Incubo nel Bianco",
						"Ombra di Paglia",
					],
					"descs":
					[
						"Jab rapidi, calcio basso e spallata caotica; genera JP.",
						"Calcio circolare alto, ginocchiata e montante Mishima; genera SP.",
						"Doppio colpo e calcio ascendente Kazama launcher.",
						"Motosega accesa con scintille che sfonda L2.",
						"Diretto Mishima elettrico caricato: guard break istantaneo.",
						"Spazzata di Judo radente sotto la guardia alta.",
						"Gomitata volante di Muay Thai gap closer.",
						"Calcio volante laterale in piena corsa.",
						"Doppia giravolta aerea stile Kid Buu.",
						"Calcio d'ascia verticale hard knockdown.",
						"Cono sonoro della motosega a corto-medio raggio (25 SP).",
						"Affondo cremisi elettrificato / pull (35 SP).",
						"Posa Kazama di contromossa e proiezione Judo (30 SP).",
						"Jankie Link: raffica forsennata + onda motosega (100 JP).",
						"Sostituzione: si dissolve in paglia e fumo alle spalle.",
					],
					"anims":
					{
						"1": "slash_h",
						"2": "chainsaw_rip",
						"3": "uppercut",
						"4": "chainsaw_rip",
						"5": "overhead_slam",
						"11": "spin_slash",
						"12": "tentacle_whip",
						"13": "grab_throw"
					},
					"m11_opts": {"kind": "aoe", "reach": 3.8, "multi_hit": 2},
					"m12_opts": {"kind": "pull", "pull_victim": true, "reach": 6.4, "dash": 4.0, "knock": -10.0},
					"portrait_path": "res://assets/ui/portrait_sonny_sawjer.jpg",
					"form_portraits":
					{
						"sonny_risveglio": "res://assets/ui/portrait_form_sonny_risveglio.jpg",
						"sonny_final": "res://assets/ui/portrait_form_sonny_final.jpg",
					},
				}
			)
		)
	)
	(
		out
		. append(
			_build_15(
				{
					"id": "sansqlv",
					"uid": "29040073754",
					"name": "SansQlv",
					"archetype": "Street All-Rounder / Brawler Tecnico",
					"idle_style": "grappler",
					"weapon_id": "brass_knuckles",
					"accent": Color("#6bff8a"),
					"accent2": Color("#39ff6d"),
					"atk": 5,
					"def": 5,
					"vel": 3,
					"speed": 6.0,
					"jump": 8.8,
					"effect": "ARMOR_BREAK",
					"names":
					[
						"Sequenza del Vicolo",
						"Peso Morto",
						"Spinta & Montante",
						"Rompi-Guardia del Lampione",
						"Colpo Secco Caricato",
						"Spazzata a Terra",
						"Chiusura Sotto Guardia",
						"Pressing Notturno",
						"Colpi in Quota",
						"Caduta Pesante",
						"Colpo d'Oggetto",
						"Carica d'Impatto",
						"Ribaltamento",
						"Notte Chiusa",
						"Schiva d'Ombra",
					],
					"descs":
					[
						"Boxe/CQC asciutta per accumulare JP.",
						"Montante pesante e spallata da Wrestling; genera SP.",
						"Due colpi rapidi e montante launcher.",
						"Mazzata discendente che sfonda la parata L2.",
						"Impatto frontale caricato: guard break istantaneo.",
						"Sgambetto basso da Judo sotto la guardia alta.",
						"Passo deciso con spalla/avambraccio CQC.",
						"Scatto in avanti con spallata d'impatto.",
						"Doppio colpo aereo per estendere il juggle.",
						"Gomito discendente hard knockdown.",
						"Colpo secco con arma contundente (25 SP).",
						"Carica pesante da Wrestling/Judo (35 SP).",
						"Ribaltamento difensivo Judo/CQC (30 SP).",
						"Jankie Link: Boxe, Judo e colpo contundente finale (100 JP).",
						"Sostituzione: schiva e riappare alle spalle.",
					],
					"anims":
					{
						"1": "hook_l",
						"2": "sans_shoulder_ram",
						"3": "sans_bone_upper",
						"4": "sans_quake_slam",
						"5": "sans_quake_slam",
						"11": "overhead_slam",
						"12": "sans_shoulder_ram",
						"13": "grab_throw"
					},
					"portrait_path": "res://assets/ui/portrait_sansqlv.jpg",
					"form_portraits":
					{
						"sansqlv_shadow_grip": "res://assets/ui/portrait_form_sansqlv_shadow_grip.jpg",
						"sansqlv_katana_grip": "res://assets/ui/portrait_form_sansqlv_katana_grip.jpg",
						"sansqlv_awakened": "res://assets/ui/portrait_sansqlv_awakened.jpg",
					},
				}
			)
		)
	)
	(
		out
		. append(
			_build_15(
				{
					"id": "sansqlv_awakened",
					"uid": "29040073757",
					"name": "SansQlv (Risvegliato)",
					"archetype": "Hybrid Rushdown / Bone-Blade Bruiser",
					"idle_style": "samurai",
					"weapon_id": "bone_blade",
					"accent": Color("#39ff6d"),
					"accent2": Color("#a2ffbd"),
					"atk": 5,
					"def": 5,
					"vel": 4,
					"speed": 6.4,
					"jump": 9.2,
					"effect": "BLEED",
					"names":
					[
						"Sequenza del Lampione",
						"Danza delle Ossa Spezzate",
						"Spinta Ossea Ascendente",
						"Schianto del Vicolo",
						"Spina Dorsale del Risveglio",
						"Spazzata di Judo",
						"Affondo del Bushido",
						"Carica del Notturno",
						"Raffiche d'Aculei in Quota",
						"Caduta del Predatore",
						"Ventaglio di Spine",
						"Presa e Proiezione d'Ombra",
						"Posizione della Maschera",
						"Tempesta d'Ossa di SansQlv",
						"Sostituzione Ossea",
					],
					"descs":
					[
						"Jab, gancio e stoccata con lama ossea; genera JP.",
						"Sporgenze ossee e fendente ampio bushido; genera SP.",
						"Montante con lame ossee launcher.",
						"Doppia mazzata pesante che spezza L2.",
						"Fendente spinale caricato: guard break istantaneo.",
						"Sgambetto radente sotto la guardia alta.",
						"Passo lungo con lama ossea protesa.",
						"Spallata/gomitata ossea in corsa.",
						"Doppio colpo aereo con lame ossee.",
						"Schiacciata del predatore hard knockdown.",
						"Rilascio di aculei in stile Kimimaro (25 SP).",
						"Affondo e proiezione d'ombra (35 SP).",
						"Postura della maschera con contrattacco (30 SP).",
						"Jankie Link: Tempesta d'Ossa esplosiva (100 JP).",
						"Sostituzione: lascia un guscio osseo e riappare dietro.",
					],
					"anims":
					{
						"1": "slash_h",
						"2": "spin_slash",
						"3": "sans_bone_upper",
						"4": "sans_quake_slam",
						"5": "sans_quake_slam",
						"11": "spin_slash",
						"12": "dash_slash",
						"13": "grab_throw"
					},
					"m11_opts": {"kind": "aoe", "reach": 4.0, "multi_hit": 2},
					"portrait_path": "res://assets/ui/portrait_sansqlv_awakened.jpg",
				}
			)
		)
	)
	(
		out
		. append(
			_build_15(
				{
					"id": "aledez",
					"uid": "16070030333",
					"name": "Aledez",
					"archetype": "Zoner Acrobatico / Gun Kata",
					"idle_style": "gun_kata",
					"weapon_id": "plasma_pistol",
					"accent": Color("#d066ff"),
					"accent2": Color("#ff7b1c"),
					"atk": 3,
					"def": 3,
					"vel": 4,
					"speed": 6.8,
					"jump": 9.6,
					"effect": "BURN",
					"names":
					[
						"Ritmo di Strada",
						"Cadenza di Fuoco",
						"Capoeira Lift",
						"Breccia Tattica",
						"Colpo Perforante",
						"Spazzata a Terra",
						"Affondo Balistico",
						"Inseguimento Rapido",
						"Volo e Raffiche",
						"Caduta Energetica",
						"Colpo Firma: Doppio Scatto",
						"Raggio di Precisione",
						"Spostamento Cieco",
						"Esecuzione Gun Kata",
						"Ribaltamento d'Angolo",
					],
					"descs":
					[
						"Serie agile di street brawl e colpo di pistola; genera JP.",
						"Kickboxing acrobatica e detonazione fucile; genera SP.",
						"Rotazione capoeira e calcio ascendente launcher.",
						"Finta e sfondamento pesante che infrange L2.",
						"Impulso energetico concentrato: guard break istantaneo.",
						"Scivolata acrobatica bassa sotto la guardia.",
						"Affondo balistico a bruciapelo.",
						"Corsa con colpo rapido di pistola.",
						"Calci e spari aerei per estendere il juggle.",
						"Picchiata energetica hard knockdown.",
						"Piroetta con doppio sparo al plasma (25 SP).",
						"Raggio rail perforante a lungo raggio (35 SP).",
						"Scivolata evasiva con fuoco di copertura (30 SP).",
						"Jankie Link: coreografia Gun Kata ad alto danno (100 JP).",
						"Sostituzione: evoluzione acrobatica alle spalle.",
					],
					"anims":
					{
						"1": "gun_shot",
						"2": "gun_blast",
						"3": "spin_kick",
						"4": "gun_blast",
						"5": "gun_rail_beam",
						"11": "gun_blast",
						"12": "gun_rail_beam",
						"13": "gun_spin"
					},
					"m11_opts":
					{"kind": "projectile", "burst_count": 2, "reach": 16.0, "proj_speed": 24.0, "dash": 1.0},
					"m12_opts": {"kind": "beam", "reach": 14.0, "dash": 0.0, "knock": 9.8},
					"portrait_path": "res://assets/ui/portrait_aledez.jpg",
					"form_portraits":
					{
						"aledez_shadow_grip": "res://assets/ui/portrait_form_aledez_shadow_grip.jpg",
						"aledez_katana_grip": "res://assets/ui/portrait_form_aledez_katana_grip.jpg",
						"aledez_demon": "res://assets/ui/portrait_form_aledez_demon.jpg",
					},
				}
			)
		)
	)
	(
		out
		. append(
			_build_15(
				{
					"id": "dazz",
					"uid": "16070060666",
					"name": "DazZ",
					"archetype": "Rushdown / Caotico Acrobatico",
					"idle_style": "boxer",
					"weapon_id": "brass_knuckles",
					"accent": Color("#ff4d8d"),
					"accent2": Color("#ff9dc4"),
					"atk": 4,
					"def": 3,
					"vel": 5,
					"speed": 7.8,
					"jump": 10.6,
					"effect": "BLEED",
					"names":
					[
						"Graffi di Strada",
						"Zanna & Ruota",
						"Capriola del Branco",
						"Spaccamascella",
						"Morso Rotante",
						"Spazzata Ferale",
						"Balzo del Diavolo",
						"Rissa in Volata",
						"Artigli nel Vuoto",
						"Meteorite di Strada",
						"Trottola Selvaggia",
						"Fionda del Lupo",
						"Schivata Selvaggia",
						"Frenesia Alpha",
						"Passo d'Ombra",
					],
					"descs":
					[
						"Jab sporchi, gomitata bassa e calcetto agile; genera JP.",
						"Calcio circolare, ginocchiata volante e roundhouse; genera SP.",
						"Doppio pugno e flash kick launcher.",
						"Jab di distrazione e axe kick che spezza L2.",
						"Spallata/calcio a vite stile lupo: guard break istantaneo.",
						"Scivolata acrobatica bassa alle caviglie.",
						"Ginocchiata volante in rotazione gap closer.",
						"Pugno largo in corsa per mantenere la pressione.",
						"Due calci volanti incrociati in aria.",
						"Capriola verticale in picchiata hard knockdown.",
						"Trottola selvaggia di calci e graffi attorno a sé (25 SP).",
						"Affondo acrobatico a spirale rasoterra (35 SP).",
						"Backflip rotante con scivolata di punizione (30 SP).",
						"Jankie Link: vortice stile diavolo della Tasmania (100 JP).",
						"Sostituzione: rotolata fulminea alle spalle.",
					],
					"anims":
					{
						"1": "jab_l",
						"2": "spin_kick",
						"3": "uppercut",
						"4": "overhead_slam",
						"5": "spin_slash",
						"11": "spin_kick",
						"12": "dash_knee",
						"13": "spin_kick"
					},
					"m11_opts": {"kind": "aoe", "reach": 3.8, "multi_hit": 3},
					"portrait_path": "res://assets/ui/portrait_dazz.jpg",
				}
			)
		)
	)
	(
		out
		. append(
			_build_15(
				{
					"id": "manuelito",
					"uid": "08050097132",
					"name": "Manuelito El Cabron",
					"archetype": "Bruiser Occulto / Grappler d'Ombra",
					"idle_style": "occult",
					"weapon_id": "occult_grimoire",
					"accent": Color("#4da8ff"),
					"accent2": Color("#b466ff"),
					"atk": 4,
					"def": 3,
					"vel": 4,
					"speed": 6.5,
					"jump": 9.4,
					"effect": "CURSE",
					"names":
					[
						"Raffica dal Vicolo Maledetto",
						"Marchio dell'Abisso",
						"Ascesa Necrotica",
						"Stretta dell'Ombra",
						"Artiglio della Fossa",
						"Falciata delle Tenebre",
						"Spallata Maledetta",
						"Assalto del Segugio",
						"Graffi Spettrali",
						"Caduta del Rituale",
						"Eco di Black",
						"Proiezione Cremisi",
						"Cerchio di Invocazione",
						"Patto col Diavolo",
						"Sostituzione d'Ombra",
					],
					"descs":
					[
						"Quattro colpi rapidi con graffio d'ombra; genera JP.",
						"Gancio caricato, spalla e schiaccione d'ombra; genera SP.",
						"Due jab e montante con colonna d'ombra launcher.",
						"Presa rapida di Judo cremisi che spezza L2.",
						"Artiglio gigante caricato: guard break istantaneo.",
						"Spazzata bassa con scia d'ombra sotto la guardia.",
						"Avanzata con sigillo cremisi davanti al petto.",
						"Scatto in avanti con artiglio proteso.",
						"Doppio colpo aereo con artigli d'ombra.",
						"Presa aerea con onda d'urto hard knockdown.",
						"Evoca uno spettro frontale dal pavimento (25 SP).",
						"Affondo presa/pull con sigillo scuro (35 SP).",
						"Trappola sigillo sotto i piedi (30 SP).",
						"Jankie Link: catene d'ombra e proiezione potenziata (100 JP).",
						"Sostituzione: cenere e fumo nero alle spalle.",
					],
					"anims":
					{
						"1": "occult_palm_slash",
						"2": "occult_whip_arc",
						"3": "cast_wave",
						"4": "grab_throw",
						"5": "occult_palm_slash",
						"11": "cast_wave",
						"12": "tentacle_whip",
						"13": "cast_rune"
					},
					"m12_opts": {"kind": "pull", "pull_victim": true, "reach": 6.4, "dash": 3.5, "knock": -9.5},
					"m13_opts": {"kind": "trap", "reach": 10.0, "trap_radius": 3.0, "dash": 0.0},
					"portrait_path": "res://assets/ui/portrait_manuelito.jpg",
					"form_portraits":
					{
						"manuelito_demon": "res://assets/ui/portrait_form_manuelito_demon.jpg",
					},
				}
			)
		)
	)
	return out
