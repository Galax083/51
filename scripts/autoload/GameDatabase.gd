extends Node

## Database centrale di lore, personaggi, forme, sfidanti, arene, dossier e dialoghi.
## Nota di design: tutti i file multimediali esterni sono stati usati solo come ispirazione
## artistica; nessun percorso a foto o video esterni compare nel gioco.
## v0.6: notazioni adattative tramite InputPromptManager ({LIGHT}, {HEAVY}, {SPECIAL}, {DASH}, {INTERACT}).

const PLAYABLE_PROLOGUE_IDS: Array[String] = [
	"nastysean",
	"sansqlv",
	"aledez",
	"manuelito",
]

const BETA_ROSTER_IDS: Array[String] = [
	"nastysean",
	"sonny_sawjer",
	"sansqlv",
	"sansqlv_awakened",
	"aledez",
	"dazz",
	"manuelito",
]

const ROSTER_ORDER: Array[String] = [
	"nastysean",
	"sonny_sawjer",
	"sansqlv",
	"sansqlv_awakened",
	"aledez",
	"dazz",
	"manuelito",
]

const CHARACTERS: Dictionary = {
	"nastysean":
	{
		"id": "nastysean",
		"character_uid": "15120031570",
		"name": "Nastysean",
		"slot_key": "1",
		"role": "Rushdown / Agile",
		"archetype": "All-Rounder Acrobatico",
		"accent_color": Color("#ff7b1c"),
		"stats": {"atk": 4, "def": 4, "st": 4},
		"ability_name": "Scatto & Salto Acrobatico",
		"ability_hint": "{JUMP} Salto • {LIGHT} Combo • {HEAVY} Heavy",
		"signature_move": "Splitter Kick / Dragon Uppercut",
		"bio":
		"Rapper agile in cargo arancioni con spiga di grano in bocca. Nel Bunker Slug copre le piattaforme più alte.",
		"fighting_styles":
		[
			"Rufy (One Piece)",
			"Karate Stile Mishima (Mishima-ryu Karate)",
			"Karate Stile Kyokushin",
			"Arti Marziali Tradizionali stile Kazama",
			"Judo",
			"Muay Thai",
			"Boxe",
			"Kick boxing",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "Catena Mishima",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "Sequenza rapida frontale: Jab, Calcio Basso e Splitter Electric Kick."
			},
			{
				"title": "Kazama Hook Blitz",
				"notation": "{LIGHT} → {HEAVY}",
				"note": "Proiezione fulminea elettrificata ideale per rompere il ritmo."
			},
			{
				"title": "Hell Axle Launcher",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "Affondo ascendente con scarica SHOCK garantita."
			},
		],
		"alternate_forms":
		[
			{
				"id": "nasty_katana_grip",
				"name": "Nastysean Katana-grip",
				"tag": "STANCE SAMURAI",
				"portrait_path": "res://assets/ui/portrait_form_nasty_katana_grip.jpg",
				"styles": ["Stile Samurai Bushido", "Mishima-ryu Karate", "Kick boxing"],
				"description": "Variante armata con cappello di paglia e kimono arancione-rosso decorato.",
			},
		],
		"status": "ACTIVE",
		"selectable_in_prologue": true,
		"unlocked_in_roster": true,
		"is_alternate_form_of": "",
		"move_speed": 7.6,
		"jump_velocity": 10.6,
	},
	"sansqlv":
	{
		"id": "sansqlv",
		"character_uid": "29040073754",
		"name": "SansQlv",
		"slot_key": "2",
		"role": "Heavy Grappler / Tank",
		"archetype": "Forza Pesante & Spine d'Osso",
		"accent_color": Color("#6bff8a"),
		"stats": {"atk": 5, "def": 5, "st": 3},
		"ability_name": "Sfondamento Pesante",
		"ability_hint": "{LIGHT} Catena Grappler • {HEAVY} Frantuma-Ossa Sismico",
		"signature_move": "Frantuma-Ossa Sismico",
		"bio":
		(
			"Antico Albero delle arti marziali della dinastia ShadowSlug. Presa, corpo a corpo pesante e proiezioni: "
			+ "assorbe i colpi diretti per travolgere la guardia e abbatte le barriere del bunker."
		),
		"fighting_styles":
		[
			"Street Brawling & CQC",
			"Armi Contundenti / Street Weapons",
			"Wrestling di Strada",
			"Judo",
			"Boxe",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "Combo Grappler",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "Gancio Pesante, Gomitata Brutale e Gut Crusher finale."
			},
			{
				"title": "Wrecking Shoulder",
				"notation": "{LIGHT} → {HEAVY}",
				"note": "Spallata blindata con iper-armatura che spacca la guardia."
			},
			{
				"title": "ShadowSlug Uppercut",
				"notation": "{DASH} → {LIGHT}",
				"note": "Montante osseo brutale lanciato in corsa."
			},
			{
				"title": "Bone Spire Eruption",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "Schianto al suolo con spine d'osso ad area."
			},
		],
		"alternate_forms":
		[
			{
				"id": "sansqlv_shadow_grip",
				"name": "SansQlv Shadow-grip",
				"tag": "STANCE SHADOW",
				"portrait_path": "res://assets/ui/portrait_form_sansqlv_shadow_grip.jpg",
				"styles":
				["Street Brawling & CQC", "Kung fu shaolin veloce e silenzioso", "Armi Contundenti", "Judo", "Boxe"],
				"description":
				"Tunica nera con stemma della lumaca Slug: attacchi rapidi e silenziosi in stile Shaolin.",
			},
			{
				"id": "sansqlv_katana_grip",
				"name": "SansQlv Katana-grip",
				"tag": "STANCE KATANA",
				"portrait_path": "res://assets/ui/portrait_form_sansqlv_katana_grip.jpg",
				"styles": ["Stile Samurai Bushido", "Street Brawling & CQC", "Wrestling di Strada", "Judo", "Boxe"],
				"description": "Hakama scuro, cappello conico e katana per fendenti lenti e letali.",
			},
			{
				"id": "sansqlv_awakened",
				"character_uid": "29040073757",
				"name": "SansQlv (Risvegliato / Marchiato)",
				"tag": "RISVEGLIO",
				"portrait_path": "res://assets/ui/portrait_sansqlv_awakened.jpg",
				"styles": ["Stile Kimimaro (Naruto)", "Stile Demone", "Street Brawling & CQC", "Stile Samurai Bushido"],
				"description":
				"Mezza maschera d'osso e lame scheletriche con aura verde acido per il Kimimaro Style Finisher.",
			},
		],
		"status": "ACTIVE",
		"selectable_in_prologue": true,
		"unlocked_in_roster": true,
		"is_alternate_form_of": "",
		"move_speed": 5.8,
		"jump_velocity": 8.4,
	},
	"aledez":
	{
		"id": "aledez",
		"character_uid": "16070030333",
		"name": "Aledez",
		"slot_key": "3",
		"role": "Zoner / Acrobata",
		"archetype": "Armi al Plasma & Wall Trick",
		"accent_color": Color("#d066ff"),
		"stats": {"atk": 3, "def": 3, "st": 2},
		"ability_name": "Colpo Plasma",
		"ability_hint": "{LIGHT} Tiro Dritto • {HEAVY} Cannone Rail al Plasma",
		"signature_move": "Cannone Rail al Plasma / Raffica Plasma",
		"bio":
		(
			"Occhiali pixelati e stile freddo. Combina Gun Kata a bruciapelo, acrobazie a muro e raggi energetici. "
			+ "Dispone delle varianti Shadow-grip, Katana-grip (Ronin) e Risveglio dal Coma."
		),
		"fighting_styles":
		[
			"Gun Kata / Tattico a Bruciapelo",
			"Arti Marziali Acrobatiche / Capoeira",
			"Kickboxing Acrobatica",
			"Street Brawling Agile",
			"Tiro di Precisione & Raggio energetico",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "Gun-Kata Precisione",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "Tre colpi dritti consecutivi con la pistola al plasma."
			},
			{
				"title": "Doppio Scatto Rail",
				"notation": "{LIGHT} → {HEAVY}",
				"note": "Scarica rail perforante in linea retta con BURN."
			},
			{
				"title": "Raffica Plasma (3x)",
				"notation": "{DASH} → {LIGHT}",
				"note": "Pressione dalla media distanza con tre dardi energetici."
			},
			{
				"title": "Calcio Acrobatico Plasma",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "Chiusura acrobatica ravvicinata con scarica infuocata."
			},
		],
		"alternate_forms":
		[
			{
				"id": "aledez_shadow_grip",
				"name": "Aledez Shadow-grip",
				"tag": "STANCE SHADOW",
				"portrait_path": "res://assets/ui/portrait_form_aledez_shadow_grip.jpg",
				"styles":
				[
					"Gun Kata / Tattico a Bruciapelo",
					"Kung fu shaolin veloce e silenzioso",
					"Capoeira",
					"Kickboxing Acrobatica"
				],
				"description": "Tunica cremisi con fascia Slug: fonde Kung Fu silenzioso e colpi tattici.",
			},
			{
				"id": "aledez_katana_grip",
				"name": "Aledez Katana-grip (Ronin)",
				"tag": "STANCE SAMURAI",
				"portrait_path": "res://assets/ui/portrait_form_aledez_katana_grip.jpg",
				"styles":
				["Gun Kata / Tattico a Bruciapelo", "Stile Samurai Bushido", "Capoeira", "Tiro di Precisione"],
				"description": "Versione Ronin armata di katana e kimono blu notte.",
			},
			{
				"id": "aledez_demon",
				"name": "Aledez (Risveglio dal Coma)",
				"tag": "RISVEGLIO 10s",
				"portrait_path": "res://assets/ui/portrait_form_aledez_demon.jpg",
				"styles": ["Stile Demone", "Gun Kata / Tattico a Bruciapelo", "Kickboxing Acrobatica"],
				"description": "Corna oscure, aura cremisi e scariche incandescenti per Fatality devastanti.",
			},
		],
		"status": "ACTIVE",
		"selectable_in_prologue": true,
		"unlocked_in_roster": true,
		"is_alternate_form_of": "",
		"move_speed": 6.6,
		"jump_velocity": 9.3,
	},
	"manuelito":
	{
		"id": "manuelito",
		"character_uid": "08050097132",
		"name": "Manuelito El Cabron",
		"slot_key": "4",
		"role": "Occultista / Control",
		"archetype": "Sigilli & Rune Demoniache",
		"accent_color": Color("#4da8ff"),
		"stats": {"atk": 4, "def": 3, "st": 4},
		"ability_name": "Sigillo Occulto",
		"ability_hint": "{LIGHT} Lame Runiche • {HEAVY} Sigillo Gravitazionale",
		"signature_move": "Sigillo Gravitazionale / Rune Blast",
		"bio":
		(
			"Cappa nera, occhi bianchi e teschio di capra alla cintura. Fluttua sopra il terreno percependo le "
			+ "anomalie Dreamcore e attiva i terminali corrotti della SlaughterHouse con rune blu e demoniache."
		),
		"fighting_styles":
		[
			"Sigillo di Compressione (Occultismo Runico)",
			"Rune Blast & Controllo Area",
			"Satanic Finisher / Mosse Demoniache",
			"Axe Swing & Proiezioni Ambientali",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "Lame Runiche del Grimorio",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "Fendente Runico, Arco del Grimorio e Onda Occulta in levitazione costante."
			},
			{
				"title": "Grimorio Vortice",
				"notation": "{LIGHT} → {HEAVY}",
				"note": "Vortice demoniaco dal grimorio che applica CURSE ad area."
			},
			{
				"title": "Lancia Occulta",
				"notation": "{DASH} → {LIGHT}",
				"note": "Affondo fluttuante seguito da un proiettile runico perforante."
			},
			{
				"title": "Giudizio Astrale",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "Doppio raggio astrale dal grimorio fluttuante."
			},
		],
		"alternate_forms":
		[
			{
				"id": "manuelito_demon",
				"name": "Manuelito (Forma Demoniaca)",
				"tag": "RISVEGLIO",
				"portrait_path": "res://assets/ui/portrait_form_manuelito_demon.jpg",
				"styles": ["Arti Demoniache", "Grimorio Rosso", "Sigillo di Compressione"],
				"description": "Spiega ali nere, occhi cremisi e grimorio fluttuante per scatenare i sigilli proibiti.",
			},
		],
		"status": "ACTIVE",
		"selectable_in_prologue": true,
		"unlocked_in_roster": true,
		"is_alternate_form_of": "",
		"move_speed": 6.3,
		"jump_velocity": 9.0,
	},
	"sonny_sawjer":
	{
		"id": "sonny_sawjer",
		"character_uid": "17120031570",
		"name": "Sonny Sawjer",
		"slot_key": "",
		"role": "Forma Alternativa (Nastysean)",
		"archetype": "Horror / Splatter Chainsaw",
		"accent_color": Color("#ff2b4a"),
		"stats": {"atk": 5, "def": 3, "st": 4},
		"ability_name": "Sawjer Combo",
		"ability_hint": "Selezionabile fuori partita come personaggio separato",
		"signature_move": "Chainsaw Fatality / Sawjer Combo",
		"bio":
		(
			"Alter-ego oscuro e feroce di Nastysean. Sorriso seghettato, occhi rossi, motosega arancione e combo "
			+ "body-horror. Nel gioco è un vero slot separato del roster fuori dal Prologo."
		),
		"fighting_styles":
		[
			"Stile Sawjer / Chainsawman",
			"Kid Buu (Elasticità Horror)",
			"Alex Mercer (Prototype — Tentacoli)",
			"Rufy (One Piece)",
			"Karate Stile Mishima & Kyokushin",
			"Judo / Muay Thai / Boxe / Kick boxing",
		],
		"combo_notation": "{SPECIAL} Chainsaw Rush → Sawjer Combo (45 HIT)",
		"movelist":
		[
			{
				"title": "Chainsaw Rush",
				"notation": "{SPECIAL} → {LIGHT} → {HEAVY}",
				"note": "Carica frontale con lama rotante arancione."
			},
			{
				"title": "Sawjer Combo (45 HIT)",
				"notation": "{SUPER} → Tentacle Finisher",
				"note": "Raffica body-horror ispirata allo Stadio Finale."
			},
		],
		"alternate_forms":
		[
			{
				"id": "sonny_risveglio",
				"name": "Sonny Sawjer (Risveglio)",
				"tag": "TENTACOLI",
				"portrait_path": "res://assets/ui/portrait_form_sonny_risveglio.jpg",
				"styles": ["Stile Sawjer / Chainsawman", "Kid Buu / Tentacoli"],
				"description": "Fauci estensibili e lingue tentacolari body-horror con Sawjer Combo da 45 colpi.",
			},
			{
				"id": "sonny_final",
				"name": "Sonny Sawjer (Stadio Finale)",
				"tag": "STADIO FINALE",
				"portrait_path": "res://assets/ui/portrait_form_sonny_final.jpg",
				"styles": ["Alex Mercer (Prototype)", "Stile Sawjer / Chainsawman", "Tentacoli Biomeccanici"],
				"description":
				"Torace squarciato da fauci viventi e motosega insanguinata: il picco horror del personaggio.",
			},
		],
		"status": "ALT_FORM",
		"selectable_in_prologue": false,
		"unlocked_in_roster": true,
		"is_alternate_form_of": "nastysean",
		"move_speed": 7.2,
		"jump_velocity": 10.0,
	},
	"sansqlv_awakened":
	{
		"id": "sansqlv_awakened",
		"name": "SansQlv (Risvegliato)",
		"slot_key": "",
		"role": "Forma Risvegliata (SansQlv)",
		"archetype": "Stile Kimimaro & Lame d'Osso",
		"accent_color": Color("#39ff6d"),
		"stats": {"atk": 5, "def": 5, "st": 4},
		"ability_name": "Spine d'Osso & Kimimaro Finisher",
		"ability_hint": "Slot autonomo Beta • {LIGHT}/{HEAVY} Lame d'Osso",
		"signature_move": "Kimimaro Style Finisher",
		"bio":
		(
			"Stadio risvegliato/marchiato di SansQlv: mezza maschera d'osso, spine scheletriche e aura verde acido. "
			+ "Slot autonomo nel roster ufficiale Beta dell'Antico Torneo ShadowSlug."
		),
		"fighting_styles":
		[
			"Stile Kimimaro (Naruto)",
			"Stile Demone",
			"Street Brawling & CQC",
			"Stile Samurai Bushido",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "Lame Scheletriche",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "Raffica di fendenti ossei con BLEED e ARMOR_BREAK."
			},
			{
				"title": "Bone Spike Lunge",
				"notation": "{DASH} → {LIGHT}",
				"note": "Affondo con super-armor e spine d'osso."
			},
			{
				"title": "Forest of Bones",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "Eruzione sismica verde acido ad area."
			},
		],
		"alternate_forms": [],
		"base_fighter_id": "sansqlv",
		"default_form_id": "sansqlv_awakened",
		"status": "ACTIVE",
		"selectable_in_prologue": false,
		"unlocked_in_roster": true,
		"is_alternate_form_of": "sansqlv",
		"move_speed": 6.2,
		"jump_velocity": 8.9,
	},
	"dazz":
	{
		"id": "dazz",
		"character_uid": "16070060666",
		"name": "DazZ",
		"slot_key": "",
		"role": "Rushdown / Caotico Acrobatico",
		"archetype": "Stile Lupo & Vortice Acrobatico",
		"accent_color": Color("#ff4d8d"),
		"stats": {"atk": 4, "def": 3, "st": 5},
		"ability_name": "Fionda del Lupo / Frenesia Alpha",
		"ability_hint": "Scatti rapidi, schivata selvaggia e vortici rotanti",
		"signature_move": "FRENESIA ALPHA / Morso Rotante",
		"bio":
		(
			"Lottatore agile e imprevedibile: fonde Kickboxing Acrobatica, Street Brawling Agile e stile animale lupo "
			+ "(vortice rotante). Rig provvisorio su base Nastysean senza spiga in attesa del GLB dedicato."
		),
		"fighting_styles":
		[
			"Kickboxing Acrobatica",
			"Street Brawling Agile",
			"Stile Animale Lupo (Vortice)",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {HEAVY} → Morso Rotante",
		"movelist":
		[
			{
				"title": "Graffi di Strada",
				"notation": "{LIGHT} → {LIGHT}",
				"note": "Aperture rapide e imprevedibili con BLEED."
			},
			{
				"title": "Capriola del Branco",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "Raffica acrobatica a doppio impatto."
			},
			{
				"title": "Morso Rotante",
				"notation": "{LIGHT} → {HEAVY}",
				"note": "Vortice stile lupo che spezza la guardia."
			},
			{
				"title": "Fionda del Lupo",
				"notation": "{DASH} → {LIGHT}",
				"note": "Balzo del diavolo in avanti con rissa in volata."
			},
		],
		"alternate_forms": [],
		"status": "ACTIVE",
		"selectable_in_prologue": false,
		"unlocked_in_roster": true,
		"is_alternate_form_of": "",
		"move_speed": 7.8,
		"jump_velocity": 10.4,
	},
}

const TOURNAMENT_GUESTS: Array[Dictionary] = [
	{
		"id": "vecchio_mihay",
		"name": "Vecchio Mihay",
		"role": "Guardiano — Owl Cave Arena",
		"portrait_path": "res://assets/ui/portrait_guest_vecchio_mihay.jpg",
		"description":
		"Maestro anziano armato di bastone nella caverna dei gufi: avvistato in scontro diretto contro Sonny Sawjer.",
	},
	{
		"id": "dog_brawler",
		"name": "Brawler & Mastino",
		"role": "Coppia Pesante da Strada",
		"portrait_path": "res://assets/ui/portrait_guest_dog_brawler.jpg",
		"description":
		"Combattente fasciato con sigaro in bocca accompagnato da un mastino mutato dalle spore della SlaughterHouse.",
	},
	{
		"id": "bat_samurai",
		"name": "Samurai Oscuro (Bat-Ronin)",
		"role": "Guerriero Corazzato",
		"portrait_path": "res://assets/ui/portrait_guest_bat_samurai.jpg",
		"description": "Armatura scura, ali di pipistrello e teschio sotto il cappello conico da samurai.",
	},
	{
		"id": "scarecrow_fighter",
		"name": "Spaventapasseri Slaughterhouse",
		"role": "Icona / Boss del Roster",
		"portrait_path": "res://assets/ui/portrait_guest_scarecrow_fighter.jpg",
		"description": "Aura verde radioattiva e sorriso demoniaco ispirato al ciondolo Slaughterhouse Records Empire.",
	},
	{
		"id": "street_white",
		"name": "Street Fighter #01",
		"role": "Sfidante Urbano",
		"portrait_path": "res://assets/ui/portrait_guest_street_white.jpg",
		"description": "Brawler in canotta bianca e jeans larghi con pettine afro, agile nelle combo ravvicinate.",
	},
]

const ARENAS: Array[Dictionary] = [
	{
		"id": "parcheggio_slug",
		"name": "01. PARCHEGGIO SLUG",
		"subtitle": "Parcheggio Notturno — Piazzale & Serra Slug",
		"thumbnail_path": "res://assets/ui/arena_parcheggio_slug.jpg",
		"accent": Color("#d8b068"),
		"ground_fx_color": Color("#8a867c"),
		"lore":
		(
			"Il piazzale esterno della zona Slug sotto la luna piena: asfalto crepato, tettoia in lamiera "
			+ "arrugginita, serra improvvisata e una casa illuminata in lontananza."
		),
		"stage_feature": "Piazzale in ghiaia/asfalto sotto la luna piena con tettoia in lamiera e orto recintato.",
	},
	{
		"id": "waiting_room",
		"name": "02. WAITING ROOM",
		"subtitle": "Radura Notturna — Panchina & Faretto",
		"thumbnail_path": "res://assets/ui/arena_waiting_room.jpg",
		"accent": Color("#7ad98c"),
		"ground_fx_color": Color("#6f8a52"),
		"lore":
		(
			"Una radura boschiva solitaria (Ny: Waiting Room) illuminata da un solo faretto su palo: panchina "
			+ "metallica, flora selvatica, cactus e attrezzatura abbandonata."
		),
		"stage_feature":
		"Collina boschiva notturna (Ny: Waiting Room) con panchina solitaria, faretto e flora selvatica.",
	},
	{
		"id": "sparkwood_esterna",
		"name": "03. SPARKWOOD ~ESTERNA",
		"subtitle": "Radura Recintata — Pali & Luna Piena",
		"thumbnail_path": "res://assets/ui/arena_sparkwood_esterna.jpg",
		"accent": Color("#88b8ff"),
		"ground_fx_color": Color("#a8926a"),
		"lore":
		(
			"Radura sterrata ai margini della foresta di Sparkwood, delimitata da pali di legno appuntiti e fili "
			+ "metallici sotto una luna piena monumentale."
		),
		"stage_feature": "Radura sterrata recintata con pali di legno, canneti al vento e barili fisici spostabili.",
	},
	{
		"id": "silence_forest",
		"name": "04. SILENCE FOREST",
		"subtitle": "Foresta Antica — Albero Millenario & Fuochi Blu",
		"thumbnail_path": "res://assets/ui/arena_silence_forest.jpg",
		"accent": Color("#4fb8ff"),
		"ground_fx_color": Color("#5e7848"),
		"lore":
		(
			"Un'antica radura avvolta nella nebbia dove due totem di pietra e bracieri dalla fiamma blu custodiscono "
			+ "l'albero millenario."
		),
		"stage_feature": "Radura boschiva avvolta nella nebbia con totem in pietra, felci al vento e bracieri blu.",
	},
	{
		"id": "sala_attesa",
		"name": "05. SALA D'ATTESA BUNKER",
		"subtitle": "Loggia Sospesa — Tende Cremisi & Pavimento Chevron",
		"thumbnail_path": "res://assets/ui/arena_sala_attesa.jpg",
		"accent": Color("#e04343"),
		"ground_fx_color": Color("#d4c4b8"),
		"lore":
		(
			"Piattaforma circolare sospesa nell'oscurità e nella nebbia: pavimento a zig-zag bianco e nero, pesanti "
			+ "tende rosse cremisi, torre ascensore in pietra e sguardi rossi nel vuoto."
		),
		"stage_feature":
		"Piattaforma circolare fluttuante nella nebbia con pavimento a zig-zag, tende rosse e torre ascensore.",
	},
	{
		"id": "owl_cave_arena",
		"name": "06. OWL CAVE: ARENA",
		"subtitle": "Caverna dei Gufi — Ring Runico (Gabbia / Aperta)",
		"thumbnail_path": "res://assets/ui/arena_owl_cave_arena.jpg",
		"accent": Color("#ff9b42"),
		"ground_fx_color": Color("#c88d52"),
		"lore":
		(
			"Antico ring circolare inciso di rune sotto due statue di gufi giganti illuminate da bracieri. Teatro "
			+ "dello scontro tra Sonny Sawjer e Vecchio Mihay."
		),
		"stage_feature":
		"Ring ottagonale scolpito tra due statue di gufi giganti con gabbia metallica modulare attivabile.",
		"supports_cage_toggle": true,
	},
	{
		"id": "monastero_shadowslug",
		"name": "07. ANTICO MONASTERO SHADOWSLUG ~SALA ADDESTRAMENTO",
		"subtitle": "Sala Addestramento — Colonnato & Manichino Legno",
		"thumbnail_path": "res://assets/ui/arena_monastero_shadowslug.jpg",
		"accent": Color("#e8c37e"),
		"ground_fx_color": Color("#b5a68e"),
		"lore":
		(
			"L'antica sala marziale del Monastero ShadowSlug: pavimento in lastroni di pietra, colonne in legno scuro "
			+ "drappeggiate di rosso, statue guardiane, sacchi e Mook Yan Jong."
		),
		"stage_feature":
		"Sala marziale in pietra e legno antico con colonne drappeggiate, rastrelliere armi e Mook Yan Jong.",
	},
	{
		"id": "ny_piazza_centrale",
		"name": "08. NY: ~PIAZZA CENTRALE",
		"subtitle": "Piazza Notturna — Gradinate & Lampioni",
		"thumbnail_path": "res://assets/ui/arena_ny_piazza_centrale.jpg",
		"accent": Color("#e6b07a"),
		"ground_fx_color": Color("#b8afa2"),
		"lore":
		(
			"Il cuore lastricato del quartiere notturno: ampia piazza circondata da gradinate in terracotta, lampioni "
			+ "a globo e palazzi illuminati."
		),
		"stage_feature": "Ampia piazza lastricata con gradinate in terracotta, lampioni a globo e casse distruttibili.",
	},
	{
		"id": "ny_cimitero",
		"name": "09. NY: ~CIMITERO",
		"subtitle": "Ingresso Cimitero — Cancello & Cipressi",
		"thumbnail_path": "res://assets/ui/arena_ny_cimitero.jpg",
		"accent": Color("#d8c27a"),
		"ground_fx_color": Color("#a8a294"),
		"lore":
		(
			"Il piazzale silenzioso davanti al cancello aperto del cimitero, vegliato da un alto faro notturno, "
			+ "lapidi antiche e cipressi piegati dal vento."
		),
		"stage_feature":
		"Piazzale in pietra davanti al cancello del cimitero con faro volumetrico, lapidi e cipressi al vento.",
	},
	{
		"id": "ny_madonnina",
		"name": "10. NY: ~MADONNINA",
		"subtitle": "Curva Montana — Edicola Votiva & Guardrail",
		"thumbnail_path": "res://assets/ui/arena_ny_madonnina.jpg",
		"accent": Color("#ffb968"),
		"ground_fx_color": Color("#787e86"),
		"lore":
		(
			"Una curva asfaltata sospesa sulla valle notturna accanto all'edicola votiva della Madonnina illuminata "
			+ "da lanterne dorate."
		),
		"stage_feature":
		"Curva asfaltata notturna con edicola della Madonnina, lampione solitario e cespugli sul pendio.",
	},
]

const DOSSIERS: Array[Dictionary] = [
	{
		"id": "slug_bunker_protocol",
		"code": "FILE #00-A",
		"title": "SLUG BUNKER PROTOCOL",
		"classification": "TOP SECRET",
		"sector": "Settore 1 — Studio Slaughterhouse Records",
		"summary": "Direttiva d'emergenza che ha isolato i 7 rapper sotto la valle innevata.",
		"body":
		[
			"DATA: [REDATTO] — Livello di radiazione in superficie: CRITICO.",
			(
				"Il Bunker Slug non è un rifugio civile: le fondamenta risultano precedenti all'inverno nucleare e "
				+ 'recano il sigillo dello spaventapasseri "Slaughterhouse Records Empire".'
			),
			(
				"Solo quattro segnali biometrici risultano svegli al piano -2: Nastysean, SansQlv, Aledez e Manuelito El "
				+ "Cabron. Gli altri tre loculi risultano ancora in stasi."
			),
			"NOTA DI CAMPO: Evitare la porta rossa nel corridoio Ovest finché l'autorizzazione non viene sbloccata.",
		],
	},
	{
		"id": "slaughterhouse_research",
		"code": "FILE #00-B",
		"title": "SLAUGHTERHOUSE RESEARCH FILES",
		"classification": "CLASSIFIED",
		"sector": "Settore 2 — Passerella Generatori Est",
		"summary": "Registrazione parziale sugli accordi tra Corporazioni e strutture sotterranee.",
		"body":
		[
			(
				"Le Corporazioni hanno sfruttato il blackout post-nucleare per testare organismi ibridi nei sotterranei "
				+ "della SlaughterHouse."
			),
			(
				"Un testimone segnala la presenza di una figura identica a Nastysean armata di motosega: nome in codice "
				+ '"SONNY SAWJER".'
			),
			(
				"Se vedete un lampione arancione acceso in mezzo alla bufera, non spegnetelo: funge da faro di "
				+ "sintonizzazione per l'Airlock."
			),
		],
	},
	{
		"id": "project_shadow_slug",
		"code": "FILE #00-C",
		"title": "PROJECT SHADOW SLUG",
		"classification": "EYES ONLY",
		"sector": "Settore 2 — Console Occulta",
		"summary": "Frammento recuperato tramite Sigillo di Compressione.",
		"body":
		[
			'TRASCRIZIONE AUDIO DISTORTA: "...i gufi non sono ciò che sembrano, e nemmeno il torneo lo è..."',
			"L'Antico Torneo Shadow Slug non mette in palio la libertà, ma il diritto di aprire la [Stanza Chiusa].",
			"Le rune tracciate sul cemento rispondono solo alla frequenza del sangue o della magia di Manuelito.",
		],
	},
	{
		"id": "mokujin_x",
		"code": "FILE #00-D",
		"title": "TOP SECRET: MOKUJIN-X",
		"classification": "TOP SECRET",
		"sector": "Settore 3 — Sala Simulazione Griglia Blu",
		"summary": "Rapporto sull'unità da addestramento infetta.",
		"body":
		[
			"Modello originale: manichino ligneo arcade per simulazioni 1v1.",
			(
				"ANOMALIA: esposto alle spore della SlaughterHouse, il legno ha sviluppato tessuto organico e un occhio "
				+ "senziente sulla spalla sinistra."
			),
			"Ricorda ogni combo subita. Non smette mai di fissare il giocatore attraverso lo schermo.",
		],
	},
	{
		"id": "shadowslug_owl_cave",
		"code": "FILE #00-E",
		"title": "DINASTIA SHADOWSLUG & OWL CAVE",
		"classification": "TOP SECRET",
		"sector": "Ingresso Settore 3 — Archivio Torneo",
		"summary": "Appunti sulle forme Shadow-grip, Katana-grip e sullo scontro nella caverna dei gufi.",
		"body":
		[
			(
				"L'Antico Albero delle arti marziali della dinastia ShadowSlug si dirama in stance distinte: Shadow-grip "
				+ "(Shaolin silenzioso) e Katana-grip (Samurai Bushido)."
			),
			(
				'Avvistamento confermato presso la OWL CAVE ARENA: il guardiano anziano "Vecchio Mihay" affronta Sonny '
				+ "Sawjer su una pedana circondata da statue di gufi."
			),
			(
				"Le sequenze tecniche catalogate per ciascun lottatore sono consultabili nel Terminale della Griglia Blu "
				+ "[V] e nella scheda Torneo."
			),
		],
	},
]

const INTRO_DIALOGUE: Array[Dictionary] = [
	{
		"speaker": "Nastysean",
		"tone": "normal",
		"text": "Yo... che botta. Il generatore principale è giù e fuori c'è ancora l'inverno nucleare.",
	},
	{
		"speaker": "SansQlv",
		"tone": "normal",
		"text": "La porta Nord è bloccata da una cassa rinforzata. Passami davanti [2] e la sfondo io [F].",
	},
	{
		"speaker": "Aledez",
		"tone": "normal",
		"text":
		"Ottimo. Io copro la distanza con il colpo al plasma [3]+[F], e Manuelito [4] legge quella roba strana sui muri.",
	},
	{
		"speaker": "TERMINALE SLUG",
		"tone": "system",
		"text":
		(
			"OBIETTIVO: Attiva i 3 Relay nel Settore Generatori per sbloccare l'Airlock. Visita la Sala Griglia Blu "
			+ "per testare Mokujin-X."
		),
	},
]

const STANZA_CHIUSA_WHISPER: Array[Dictionary] = [
	{
		"speaker": "[STANZA CHIUSA]",
		"tone": "dreamcore",
		"text": "...Non è ancora il momento di entrare. Il nastro gira al contrario...",
	},
	{
		"speaker": "Manuelito El Cabron",
		"tone": "dreamcore",
		"text": "Questa porta non è fatta di acciaio. Respira.",
	},
]

const CRATE_CLEARED_LINE: Array[Dictionary] = [
	{
		"speaker": "SansQlv",
		"tone": "normal",
		"text": "Pulito. Cassa sbriciolata — il Settore Generatori è aperto.",
	},
]

const RELAY_COMPLETE_LINE: Array[Dictionary] = [
	{
		"speaker": "TERMINALE SLUG",
		"tone": "alert",
		"text": "3/3 RELAY ATTIVI. Sblocco idraulico dell'Airlock Nord completato. Superficie accessibile.",
	},
]

const KARMA_CHOICES: Array[Dictionary] = [
	{
		"id": "pure",
		"label": "Accendi il segnale di soccorso",
		"delta": 1,
		"karma_label": "Pure",
		"subtitle": "Karma +1 (Puro) • Condividi le coordinate del Bunker con eventuali sopravvissuti.",
		"outcome":
		"Il lampione arancione pulsa più forte nella neve. In lontananza una finestra della SlaughterHouse si spegne.",
	},
	{
		"id": "normal",
		"label": "Osserva in silenzio e registra",
		"delta": 0,
		"karma_label": "Normal",
		"subtitle": "Karma Neutro (Normal) • Compila il Dossier FBI e mantieni il protocollo segreto.",
		"outcome":
		"Il vento copre le impronte mentre annoti le coordinate nel terminale Id|me. La neve non smette di cadere.",
	},
	{
		"id": "slaughter",
		"label": "Sovraccarica il faro verso la SlaughterHouse",
		"delta": -1,
		"karma_label": "Slaughter",
		"subtitle": "Karma -1 (Slaughter) • Attira i mostri allo scoperto: lascia che il caos cominci.",
		"outcome":
		(
			"Una scarica cremisi lacera la nebbia. Qualcosa di antico si muove dentro la SlaughterHouse... e "
			+ "Nastysean sorride nel buio."
		),
	},
]

const TROPHIES: Array[Dictionary] = [
	{"id": "first_step", "name": "PROTOCOL: AWAKE", "desc": "Avvia il Prologo FILE #00 nel Bunker Slug."},
	{"id": "crate_smash", "name": "BONE BREAKER", "desc": "Sfonda la cassa rinforzata del Settore 1 con SansQlv."},
	{
		"id": "red_room_whisper",
		"name": "THE OWLS LISTEN",
		"desc": "Ispeziona la porta [Stanza Chiusa] nell'alcova rossa."
	},
	{
		"id": "fatality_mokujin",
		"name": "BRUTAL // MOKUJIN-X",
		"desc": "Infliggi una combo da 5+ colpi o una Fatality a Mokujin-X."
	},
	{"id": "all_relays", "name": "GRID ONLINE", "desc": "Attiva tutti e 3 i Relay del Settore Generatori."},
	{"id": "all_dossiers", "name": "FBI ARCHIVIST", "desc": "Recupera tutti i 5 Dossier classificati del Bunker."},
	{"id": "prologue_clear", "name": "WINTER PROTOCOL", "desc": "Completa il Prologo e ottieni RANK: LV. 1."},
	{
		"id": "tournament_win",
		"name": "CAMPIONE SHADOW SLUG",
		"desc": "Vinci il tuo primo scontro 1v1 nell'Antico Torneo Shadow Slug."
	},
	{
		"id": "sonny_unleashed",
		"name": "SONNY SAWJER UNLEASHED",
		"desc": "Vinci un incontro nel Torneo utilizzando Sonny Sawjer."
	},
	{
		"id": "wasteland_driver",
		"name": "SLUG INTERCEPTOR",
		"desc": "Metti alla guida il buggy corazzato in ~Nuovo Mondo~."
	},
	{
		"id": "beacons_online",
		"name": "SEGNALI NEL GELO",
		"desc": "Attiva tutti e 3 i Radio-Fari nella valle di ~Nuovo Mondo~."
	},
]

const TOURNAMENT_PLAYABLE_IDS: Array[String] = [
	"nastysean",
	"sonny_sawjer",
	"sansqlv",
	"sansqlv_awakened",
	"aledez",
	"dazz",
	"manuelito",
]

const TOURNAMENT_OPPONENTS: Array[Dictionary] = [
	{
		"id": "nastysean",
		"name": "Nastysean",
		"role": "Rushdown / Agile",
		"stats": {"atk": 4, "def": 4, "st": 4},
		"accent_color": Color("#ff7b1c")
	},
	{
		"id": "sonny_sawjer",
		"name": "Sonny Sawjer",
		"role": "Forma Alternativa (Nastysean)",
		"stats": {"atk": 5, "def": 3, "st": 4},
		"accent_color": Color("#ff2b4a")
	},
	{
		"id": "sansqlv",
		"name": "SansQlv",
		"role": "Heavy Grappler / Tank",
		"stats": {"atk": 5, "def": 5, "st": 3},
		"accent_color": Color("#6bff8a")
	},
	{
		"id": "sansqlv_awakened",
		"name": "SansQlv (Risvegliato)",
		"role": "Forma Risvegliata (SansQlv)",
		"stats": {"atk": 5, "def": 5, "st": 4},
		"accent_color": Color("#39ff6d")
	},
	{
		"id": "aledez",
		"name": "Aledez",
		"role": "Zoner / Acrobata",
		"stats": {"atk": 3, "def": 3, "st": 2},
		"accent_color": Color("#d066ff")
	},
	{
		"id": "dazz",
		"name": "DazZ",
		"role": "Rushdown / Caotico Acrobatico",
		"stats": {"atk": 4, "def": 3, "st": 5},
		"accent_color": Color("#ff4d8d")
	},
	{
		"id": "manuelito",
		"name": "Manuelito El Cabron",
		"role": "Occultista / Control",
		"stats": {"atk": 4, "def": 3, "st": 4},
		"accent_color": Color("#4da8ff")
	},
]

const WARDROBE_ACCESSORIES: Array[Dictionary] = [
	{
		"id": "trilly",
		"name": "Trilly",
		"slot": "compagno",
		"desc": "Mazzo di chiavi / talismano alato ultra-leggero (+15% velocità).",
		"stat_label": "+15% Vel",
		"mods": {"move_speed_mult": 1.15},
		"model_path": "res://assets/models/accessories/trilly.glb"
	},
	{
		"id": "goccia_di_mare",
		"name": "Goccia di Mare",
		"slot": "collana",
		"desc": "Collana abissale (+7% recupero barre SP/JP per colpo a segno).",
		"stat_label": "+7% SP/JP",
		"mods": {"sp_gain_mult": 1.07, "jp_gain_mult": 1.07},
		"model_path": "res://assets/models/accessories/goccia_di_mare.glb"
	},
	{
		"id": "jeff",
		"name": "Jeff (Borraccia)",
		"slot": "cintura",
		"desc": "Borraccia da battaglia (-15% dreno continuo trasformazione, +5% DEF).",
		"stat_label": "-15% Dreno / +5% DEF",
		"mods": {"def_mult": 1.05, "transform_drain_mult": 0.85},
		"model_path": "res://assets/models/accessories/jeff.glb"
	},
	{
		"id": "bandana_slug",
		"name": "Bandana Slug",
		"slot": "testa",
		"desc": "Fascia consunta del Parcheggio Slug.",
		"stat_label": "+4% ATK",
		"mods": {"atk_mult": 1.04}
	},
	{
		"id": "guanti_saldatore",
		"name": "Guanti da Saldatore",
		"slot": "mani",
		"desc": "Presa solida e nocche rinforzate.",
		"stat_label": "+6% ATK / -2% Vel",
		"mods": {"atk_mult": 1.06, "move_speed_mult": 0.98}
	},
	{
		"id": "occhiali_crt",
		"name": "Occhiali CRT",
		"slot": "viso",
		"desc": "Lenti verdi anti-glitch della Waiting Room.",
		"stat_label": "+6% SP",
		"mods": {"sp_gain_mult": 1.06}
	},
	{
		"id": "mantello_nebbia",
		"name": "Mantello di Nebbia",
		"slot": "spalle",
		"desc": "Tessuto idrorepellente della Silence Forest.",
		"stat_label": "+6% Vel",
		"mods": {"move_speed_mult": 1.06}
	},
	{
		"id": "catena_ruggine",
		"name": "Catena di Ruggine",
		"slot": "vita",
		"desc": "Maglia pesante del cimitero di NY.",
		"stat_label": "+8% DEF / -4% Vel",
		"mods": {"def_mult": 1.08, "move_speed_mult": 0.96}
	},
	{
		"id": "talismano_gufo",
		"name": "Talismano del Gufo",
		"slot": "collana",
		"desc": "Sigillo scolpito nella Owl Cave.",
		"stat_label": "+8% JP",
		"mods": {"jp_gain_mult": 1.08}
	},
	{
		"id": "fasce_monaco",
		"name": "Fasce del Monastero",
		"slot": "mani",
		"desc": "Bende tradizionali ShadowSlug.",
		"stat_label": "-10% CD L1",
		"mods": {"sub_cooldown_mult": 0.90}
	},
	{
		"id": "stivali_bunker",
		"name": "Stivali del Bunker",
		"slot": "piedi",
		"desc": "Suola antiscivolo da scatto rapido.",
		"stat_label": "-10% CD Dash",
		"mods": {"dash_cooldown_mult": 0.90}
	},
	{
		"id": "anello_patto",
		"name": "Anello del Patto",
		"slot": "dita",
		"desc": "Fede scarlatta ad alto rischio.",
		"stat_label": "+9% ATK / -4% DEF",
		"mods": {"atk_mult": 1.09, "def_mult": 0.96}
	},
	{
		"id": "giubba_kevlar",
		"name": "Giubba Kevlar Lite",
		"slot": "busto",
		"desc": "Protezione tattica leggera.",
		"stat_label": "+7% DEF",
		"mods": {"def_mult": 1.07}
	},
	{
		"id": "nastro_rosso",
		"name": "Nastro Rosso Tape #01",
		"slot": "testa",
		"desc": "Nastro VHS annodato come fascia.",
		"stat_label": "+5% SP / +5% JP",
		"mods": {"sp_gain_mult": 1.05, "jp_gain_mult": 1.05}
	},
	{
		"id": "fibbia_teschio",
		"name": "Fibbia Teschio",
		"slot": "cintura",
		"desc": "Placca d'ottone da rissa di strada.",
		"stat_label": "+5% ATK",
		"mods": {"atk_mult": 1.05}
	},
	{
		"id": "sciarpa_invernale",
		"name": "Sciarpa -22°C",
		"slot": "collo",
		"desc": "Lana pesante contro il gelo nucleare.",
		"stat_label": "+4% DEF / -6% CD L1",
		"mods": {"def_mult": 1.04, "sub_cooldown_mult": 0.94}
	},
	{
		"id": "orologio_fermo",
		"name": "Silvio come il gatto (Orologio)",
		"slot": "polso",
		"desc": "Orologio da polso fermo alla mezzanotte della sala d'attesa.",
		"stat_label": "+10% JP",
		"mods": {"jp_gain_mult": 1.10},
		"model_path": "res://assets/models/accessories/silvio_orologio.glb"
	},
	{
		"id": "piastrina_04",
		"name": "Piastrina Stanza 04",
		"slot": "collana",
		"desc": "Medaglietta dell'allenamento intensivo.",
		"stat_label": "+3% ATK / +3% DEF / +3% Vel",
		"mods": {"atk_mult": 1.03, "def_mult": 1.03, "move_speed_mult": 1.03}
	},
	{
		"id": "maschera_neon",
		"name": "Maschera Neon",
		"slot": "viso",
		"desc": "Visiera fluorescente ispirata a DazZ.",
		"stat_label": "+8% Vel / -8% CD Dash",
		"mods": {"move_speed_mult": 1.08, "dash_cooldown_mult": 0.92}
	},
	{
		"id": "spilla_madonnina",
		"name": "Spilla Madonnina",
		"slot": "spalle",
		"desc": "Ex-voto metallico del quartiere nord.",
		"stat_label": "+6% DEF / +4% SP",
		"mods": {"def_mult": 1.06, "sp_gain_mult": 1.04}
	},
	{
		"id": "chiave_chiusa",
		"name": "Chiave Stanza Chiusa",
		"slot": "cintura",
		"desc": "Reliquia enigmatica che pulsa debolmente.",
		"stat_label": "+4% ATK / +6% JP / -6% CD L1",
		"mods": {"atk_mult": 1.04, "jp_gain_mult": 1.06, "sub_cooldown_mult": 0.94}
	},
]


func get_character(id: String) -> Dictionary:
	return CHARACTERS.get(id, {})


func get_fighter_profile(id: String) -> Dictionary:
	if CHARACTERS.has(id):
		return CHARACTERS[id]
	for op in TOURNAMENT_OPPONENTS:
		if str(op.get("id", "")) == id:
			return op
	return {}


func get_arena(id: String) -> Dictionary:
	for a in ARENAS:
		if str(a.get("id", "")) == id:
			return a
	return ARENAS[0]


func get_guest(id: String) -> Dictionary:
	for g in TOURNAMENT_GUESTS:
		if str(g.get("id", "")) == id:
			return g
	return {}


func get_portrait_path(entity_id: String, form_id: String = "") -> String:
	var fd: FighterData = CombatDatabase.get_fighter_data(entity_id)
	if fd != null:
		if not form_id.is_empty():
			var form_tex: Texture2D = fd.get_portrait_for_form(form_id)
			if form_tex != null and not form_tex.resource_path.is_empty():
				return form_tex.resource_path
		if fd.portrait_texture != null and not fd.portrait_texture.resource_path.is_empty():
			return fd.portrait_texture.resource_path

	var lookup_form: String = form_id if not form_id.is_empty() else entity_id
	for cid in CHARACTERS.keys():
		var ch: Dictionary = CHARACTERS[cid]
		var forms: Array = ch.get("alternate_forms", [])
		for f in forms:
			if str(f.get("id", "")) == lookup_form:
				var fp: String = str(f.get("portrait_path", ""))
				if not fp.is_empty():
					return fp

	var guest: Dictionary = get_guest(entity_id)
	if not guest.is_empty():
		return str(guest.get("portrait_path", ""))

	return ""


func get_portrait_texture(entity_id: String, form_id: String = "") -> Texture2D:
	var fd: FighterData = CombatDatabase.get_fighter_data(entity_id)
	if fd != null:
		var tex: Texture2D = fd.get_portrait_for_form(form_id)
		if tex != null:
			return tex
	var path: String = get_portrait_path(entity_id, form_id)
	if not path.is_empty() and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func get_card_texture(entity_id: String, form_id: String = "") -> Texture2D:
	var fd: FighterData = CombatDatabase.get_fighter_data(entity_id)
	if fd != null:
		var tex: Texture2D = fd.get_card_for_form(form_id)
		if tex != null:
			return tex
	return get_portrait_texture(entity_id, form_id)


func get_arena_thumbnail_path(arena_id: String) -> String:
	var ar: Dictionary = get_arena(arena_id)
	return str(ar.get("thumbnail_path", ""))


func get_arena_thumbnail_texture(arena_id: String) -> Texture2D:
	var path: String = get_arena_thumbnail_path(arena_id)
	if not path.is_empty() and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func get_dossier(id: String) -> Dictionary:
	for d in DOSSIERS:
		if d.get("id", "") == id:
			return d
	return {}


func get_trophy(id: String) -> Dictionary:
	for t in TROPHIES:
		if t.get("id", "") == id:
			return t
	return {}


func get_wardrobe_accessory(acc_id: String) -> Dictionary:
	var target := acc_id.to_lower()
	for a in WARDROBE_ACCESSORIES:
		if str(a.get("id", "")).to_lower() == target:
			return a
	return {}
