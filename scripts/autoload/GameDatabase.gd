extends Node

## Database centrale di lore, personaggi, forme, sfidanti, arene, dossier e dialoghi.
## Nota di design: tutti i file multimediali esterni sono stati usati solo come ispirazione
## artistica; nessun percorso a foto o video esterni compare nel gioco.
## v0.6: notazioni adattative tramite InputPromptManager ({LIGHT}, {HEAVY}, {SPECIAL}, {DASH}, {INTERACT}).

const WARDROBE_ACCESSORIES: Array[Dictionary] = [
	{
		"id": "trilly",
		"name": "DB_WARDROBE_TRILLY_NAME",
		"slot": "compagno",
		"desc": "DB_WARDROBE_TRILLY_DESC",
		"stat_label": "DB_WARDROBE_TRILLY_STAT",
		"mods": {"move_speed_mult": 1.15},
		"model_path": "res://assets/models/accessories/trilly.glb"
	},
	{
		"id": "goccia_di_mare",
		"name": "DB_WARDROBE_GOCCIA_DI_MARE_NAME",
		"slot": "collana",
		"desc": "DB_WARDROBE_GOCCIA_DI_MARE_DESC",
		"stat_label": "DB_WARDROBE_GOCCIA_DI_MARE_STAT",
		"mods": {"sp_gain_mult": 1.07, "jp_gain_mult": 1.07},
		"model_path": "res://assets/models/accessories/goccia_di_mare.glb"
	},
	{
		"id": "jeff",
		"name": "DB_WARDROBE_JEFF_NAME",
		"slot": "cintura",
		"desc": "DB_WARDROBE_JEFF_DESC",
		"stat_label": "DB_WARDROBE_JEFF_STAT",
		"mods": {"def_mult": 1.05, "transform_drain_mult": 0.85},
		"model_path": "res://assets/models/accessories/jeff.glb"
	},
	{
		"id": "bandana_slug",
		"name": "DB_WARDROBE_BANDANA_SLUG_NAME",
		"slot": "testa",
		"desc": "DB_WARDROBE_BANDANA_SLUG_DESC",
		"stat_label": "DB_WARDROBE_BANDANA_SLUG_STAT",
		"mods": {"atk_mult": 1.04}
	},
	{
		"id": "guanti_saldatore",
		"name": "DB_WARDROBE_GUANTI_SALDATORE_NAME",
		"slot": "mani",
		"desc": "DB_WARDROBE_GUANTI_SALDATORE_DESC",
		"stat_label": "DB_WARDROBE_GUANTI_SALDATORE_STAT",
		"mods": {"atk_mult": 1.06, "move_speed_mult": 0.98}
	},
	{
		"id": "occhiali_crt",
		"name": "DB_WARDROBE_OCCHIALI_CRT_NAME",
		"slot": "viso",
		"desc": "DB_WARDROBE_OCCHIALI_CRT_DESC",
		"stat_label": "DB_WARDROBE_OCCHIALI_CRT_STAT",
		"mods": {"sp_gain_mult": 1.06}
	},
	{
		"id": "mantello_nebbia",
		"name": "DB_WARDROBE_MANTELLO_NEBBIA_NAME",
		"slot": "spalle",
		"desc": "DB_WARDROBE_MANTELLO_NEBBIA_DESC",
		"stat_label": "DB_WARDROBE_MANTELLO_NEBBIA_STAT",
		"mods": {"move_speed_mult": 1.06}
	},
	{
		"id": "catena_ruggine",
		"name": "DB_WARDROBE_CATENA_RUGGINE_NAME",
		"slot": "vita",
		"desc": "DB_WARDROBE_CATENA_RUGGINE_DESC",
		"stat_label": "DB_WARDROBE_CATENA_RUGGINE_STAT",
		"mods": {"def_mult": 1.08, "move_speed_mult": 0.96}
	},
	{
		"id": "talismano_gufo",
		"name": "DB_WARDROBE_TALISMANO_GUFO_NAME",
		"slot": "collana",
		"desc": "DB_WARDROBE_TALISMANO_GUFO_DESC",
		"stat_label": "DB_WARDROBE_TALISMANO_GUFO_STAT",
		"mods": {"jp_gain_mult": 1.08}
	},
	{
		"id": "fasce_monaco",
		"name": "DB_WARDROBE_FASCE_MONACO_NAME",
		"slot": "mani",
		"desc": "DB_WARDROBE_FASCE_MONACO_DESC",
		"stat_label": "DB_WARDROBE_FASCE_MONACO_STAT",
		"mods": {"sub_cooldown_mult": 0.90}
	},
	{
		"id": "stivali_bunker",
		"name": "DB_WARDROBE_STIVALI_BUNKER_NAME",
		"slot": "piedi",
		"desc": "DB_WARDROBE_STIVALI_BUNKER_DESC",
		"stat_label": "DB_WARDROBE_STIVALI_BUNKER_STAT",
		"mods": {"dash_cooldown_mult": 0.90}
	},
	{
		"id": "anello_patto",
		"name": "DB_WARDROBE_ANELLO_PATTO_NAME",
		"slot": "dita",
		"desc": "DB_WARDROBE_ANELLO_PATTO_DESC",
		"stat_label": "DB_WARDROBE_ANELLO_PATTO_STAT",
		"mods": {"atk_mult": 1.09, "def_mult": 0.96}
	},
	{
		"id": "giubba_kevlar",
		"name": "DB_WARDROBE_GIUBBA_KEVLAR_NAME",
		"slot": "busto",
		"desc": "DB_WARDROBE_GIUBBA_KEVLAR_DESC",
		"stat_label": "DB_WARDROBE_GIUBBA_KEVLAR_STAT",
		"mods": {"def_mult": 1.07}
	},
	{
		"id": "nastro_rosso",
		"name": "DB_WARDROBE_NASTRO_ROSSO_NAME",
		"slot": "testa",
		"desc": "DB_WARDROBE_NASTRO_ROSSO_DESC",
		"stat_label": "DB_WARDROBE_NASTRO_ROSSO_STAT",
		"mods": {"sp_gain_mult": 1.05, "jp_gain_mult": 1.05}
	},
	{
		"id": "fibbia_teschio",
		"name": "DB_WARDROBE_FIBBIA_TESCHIO_NAME",
		"slot": "cintura",
		"desc": "DB_WARDROBE_FIBBIA_TESCHIO_DESC",
		"stat_label": "DB_WARDROBE_FIBBIA_TESCHIO_STAT",
		"mods": {"atk_mult": 1.05}
	},
	{
		"id": "sciarpa_invernale",
		"name": "DB_WARDROBE_SCIARPA_INVERNALE_NAME",
		"slot": "collo",
		"desc": "DB_WARDROBE_SCIARPA_INVERNALE_DESC",
		"stat_label": "DB_WARDROBE_SCIARPA_INVERNALE_STAT",
		"mods": {"def_mult": 1.04, "sub_cooldown_mult": 0.94}
	},
	{
		"id": "orologio_fermo",
		"name": "DB_WARDROBE_OROLOGIO_FERMO_NAME",
		"slot": "polso",
		"desc": "DB_WARDROBE_OROLOGIO_FERMO_DESC",
		"stat_label": "DB_WARDROBE_OROLOGIO_FERMO_STAT",
		"mods": {"jp_gain_mult": 1.10},
		"model_path": "res://assets/models/accessories/silvio_orologio.glb"
	},
	{
		"id": "piastrina_04",
		"name": "DB_WARDROBE_PIASTRINA_04_NAME",
		"slot": "collana",
		"desc": "DB_WARDROBE_PIASTRINA_04_DESC",
		"stat_label": "DB_WARDROBE_PIASTRINA_04_STAT",
		"mods": {"atk_mult": 1.03, "def_mult": 1.03, "move_speed_mult": 1.03}
	},
	{
		"id": "maschera_neon",
		"name": "DB_WARDROBE_MASCHERA_NEON_NAME",
		"slot": "viso",
		"desc": "DB_WARDROBE_MASCHERA_NEON_DESC",
		"stat_label": "DB_WARDROBE_MASCHERA_NEON_STAT",
		"mods": {"move_speed_mult": 1.08, "dash_cooldown_mult": 0.92}
	},
	{
		"id": "spilla_madonnina",
		"name": "DB_WARDROBE_SPILLA_MADONNINA_NAME",
		"slot": "spalle",
		"desc": "DB_WARDROBE_SPILLA_MADONNINA_DESC",
		"stat_label": "DB_WARDROBE_SPILLA_MADONNINA_STAT",
		"mods": {"def_mult": 1.06, "sp_gain_mult": 1.04}
	},
	{
		"id": "chiave_chiusa",
		"name": "DB_WARDROBE_CHIAVE_CHIUSA_NAME",
		"slot": "cintura",
		"desc": "DB_WARDROBE_CHIAVE_CHIUSA_DESC",
		"stat_label": "DB_WARDROBE_CHIAVE_CHIUSA_STAT",
		"mods": {"atk_mult": 1.04, "jp_gain_mult": 1.06, "sub_cooldown_mult": 0.94}
	},
]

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
		"role": "DB_CHAR_NASTYSEAN_ROLE",
		"archetype": "DB_CHAR_NASTYSEAN_ARCHETYPE",
		"accent_color": Color("#ff7b1c"),
		"stats": {"atk": 4, "def": 4, "st": 4},
		"ability_name": "DB_CHAR_NASTYSEAN_ABILITY_NAME",
		"ability_hint": "DB_CHAR_NASTYSEAN_ABILITY_HINT",
		"signature_move": "DB_CHAR_NASTYSEAN_SIGNATURE_MOVE",
		"bio": "DB_CHAR_NASTYSEAN_BIO",
		"fighting_styles":
		[
			"DB_CHAR_NASTYSEAN_STYLE1",
			"DB_CHAR_NASTYSEAN_STYLE2",
			"DB_CHAR_NASTYSEAN_STYLE3",
			"DB_CHAR_NASTYSEAN_STYLE4",
			"DB_CHAR_NASTYSEAN_STYLE5",
			"DB_CHAR_NASTYSEAN_STYLE6",
			"DB_CHAR_NASTYSEAN_STYLE7",
			"DB_CHAR_NASTYSEAN_STYLE8",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "DB_CHAR_NASTYSEAN_MV1_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "DB_CHAR_NASTYSEAN_MV1_NOTE"
			},
			{
				"title": "DB_CHAR_NASTYSEAN_MV2_TITLE",
				"notation": "{LIGHT} → {HEAVY}",
				"note": "DB_CHAR_NASTYSEAN_MV2_NOTE"
			},
			{
				"title": "DB_CHAR_NASTYSEAN_MV3_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "DB_CHAR_NASTYSEAN_MV3_NOTE"
			},
		],
		"alternate_forms":
		[
			{
				"id": "nasty_katana_grip",
				"name": "DB_FORM_NASTY_KATANA_GRIP_NAME",
				"tag": "DB_FORM_NASTY_KATANA_GRIP_TAG",
				"portrait_path": "res://assets/ui/portrait_form_nasty_katana_grip.jpg",
				"styles":
				[
					"DB_FORM_NASTY_KATANA_GRIP_STYLE1",
					"DB_FORM_NASTY_KATANA_GRIP_STYLE2",
					"DB_FORM_NASTY_KATANA_GRIP_STYLE3"
				],
				"description": "DB_FORM_NASTY_KATANA_GRIP_DESCRIPTION",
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
		"role": "DB_CHAR_SANSQLV_ROLE",
		"archetype": "DB_CHAR_SANSQLV_ARCHETYPE",
		"accent_color": Color("#6bff8a"),
		"stats": {"atk": 5, "def": 5, "st": 3},
		"ability_name": "DB_CHAR_SANSQLV_ABILITY_NAME",
		"ability_hint": "DB_CHAR_SANSQLV_ABILITY_HINT",
		"signature_move": "DB_CHAR_SANSQLV_SIGNATURE_MOVE",
		"bio": "DB_CHAR_SANSQLV_BIO",
		"fighting_styles":
		[
			"DB_CHAR_SANSQLV_STYLE1",
			"DB_CHAR_SANSQLV_STYLE2",
			"DB_CHAR_SANSQLV_STYLE3",
			"DB_CHAR_SANSQLV_STYLE4",
			"DB_CHAR_SANSQLV_STYLE5",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "DB_CHAR_SANSQLV_MV1_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "DB_CHAR_SANSQLV_MV1_NOTE"
			},
			{"title": "DB_CHAR_SANSQLV_MV2_TITLE", "notation": "{LIGHT} → {HEAVY}", "note": "DB_CHAR_SANSQLV_MV2_NOTE"},
			{"title": "DB_CHAR_SANSQLV_MV3_TITLE", "notation": "{DASH} → {LIGHT}", "note": "DB_CHAR_SANSQLV_MV3_NOTE"},
			{
				"title": "DB_CHAR_SANSQLV_MV4_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "DB_CHAR_SANSQLV_MV4_NOTE"
			},
		],
		"alternate_forms":
		[
			{
				"id": "sansqlv_shadow_grip",
				"name": "DB_FORM_SANSQLV_SHADOW_GRIP_NAME",
				"tag": "DB_FORM_SANSQLV_SHADOW_GRIP_TAG",
				"portrait_path": "res://assets/ui/portrait_form_sansqlv_shadow_grip.jpg",
				"styles":
				[
					"DB_FORM_SANSQLV_SHADOW_GRIP_STYLE1",
					"DB_FORM_SANSQLV_SHADOW_GRIP_STYLE2",
					"DB_FORM_SANSQLV_SHADOW_GRIP_STYLE3",
					"DB_FORM_SANSQLV_SHADOW_GRIP_STYLE4",
					"DB_FORM_SANSQLV_SHADOW_GRIP_STYLE5"
				],
				"description": "DB_FORM_SANSQLV_SHADOW_GRIP_DESCRIPTION",
			},
			{
				"id": "sansqlv_katana_grip",
				"name": "DB_FORM_SANSQLV_KATANA_GRIP_NAME",
				"tag": "DB_FORM_SANSQLV_KATANA_GRIP_TAG",
				"portrait_path": "res://assets/ui/portrait_form_sansqlv_katana_grip.jpg",
				"styles":
				[
					"DB_FORM_SANSQLV_KATANA_GRIP_STYLE1",
					"DB_FORM_SANSQLV_KATANA_GRIP_STYLE2",
					"DB_FORM_SANSQLV_KATANA_GRIP_STYLE3",
					"DB_FORM_SANSQLV_KATANA_GRIP_STYLE4",
					"DB_FORM_SANSQLV_KATANA_GRIP_STYLE5"
				],
				"description": "DB_FORM_SANSQLV_KATANA_GRIP_DESCRIPTION",
			},
			{
				"id": "sansqlv_awakened",
				"character_uid": "29040073757",
				"name": "DB_FORM_SANSQLV_AWAKENED_NAME",
				"tag": "DB_FORM_SANSQLV_AWAKENED_TAG",
				"portrait_path": "res://assets/ui/portrait_sansqlv_awakened.jpg",
				"styles":
				[
					"DB_FORM_SANSQLV_AWAKENED_STYLE1",
					"DB_FORM_SANSQLV_AWAKENED_STYLE2",
					"DB_FORM_SANSQLV_AWAKENED_STYLE3",
					"DB_FORM_SANSQLV_AWAKENED_STYLE4"
				],
				"description": "DB_FORM_SANSQLV_AWAKENED_DESCRIPTION",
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
		"role": "DB_CHAR_ALEDEZ_ROLE",
		"archetype": "DB_CHAR_ALEDEZ_ARCHETYPE",
		"accent_color": Color("#d066ff"),
		"stats": {"atk": 3, "def": 3, "st": 2},
		"ability_name": "DB_CHAR_ALEDEZ_ABILITY_NAME",
		"ability_hint": "DB_CHAR_ALEDEZ_ABILITY_HINT",
		"signature_move": "DB_CHAR_ALEDEZ_SIGNATURE_MOVE",
		"bio": "DB_CHAR_ALEDEZ_BIO",
		"fighting_styles":
		[
			"DB_CHAR_ALEDEZ_STYLE1",
			"DB_CHAR_ALEDEZ_STYLE2",
			"DB_CHAR_ALEDEZ_STYLE3",
			"DB_CHAR_ALEDEZ_STYLE4",
			"DB_CHAR_ALEDEZ_STYLE5",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "DB_CHAR_ALEDEZ_MV1_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "DB_CHAR_ALEDEZ_MV1_NOTE"
			},
			{"title": "DB_CHAR_ALEDEZ_MV2_TITLE", "notation": "{LIGHT} → {HEAVY}", "note": "DB_CHAR_ALEDEZ_MV2_NOTE"},
			{"title": "DB_CHAR_ALEDEZ_MV3_TITLE", "notation": "{DASH} → {LIGHT}", "note": "DB_CHAR_ALEDEZ_MV3_NOTE"},
			{
				"title": "DB_CHAR_ALEDEZ_MV4_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "DB_CHAR_ALEDEZ_MV4_NOTE"
			},
		],
		"alternate_forms":
		[
			{
				"id": "aledez_shadow_grip",
				"name": "DB_FORM_ALEDEZ_SHADOW_GRIP_NAME",
				"tag": "DB_FORM_ALEDEZ_SHADOW_GRIP_TAG",
				"portrait_path": "res://assets/ui/portrait_form_aledez_shadow_grip.jpg",
				"styles":
				[
					"DB_FORM_ALEDEZ_SHADOW_GRIP_STYLE1",
					"DB_FORM_ALEDEZ_SHADOW_GRIP_STYLE2",
					"DB_FORM_ALEDEZ_SHADOW_GRIP_STYLE3",
					"DB_FORM_ALEDEZ_SHADOW_GRIP_STYLE4"
				],
				"description": "DB_FORM_ALEDEZ_SHADOW_GRIP_DESCRIPTION",
			},
			{
				"id": "aledez_katana_grip",
				"name": "DB_FORM_ALEDEZ_KATANA_GRIP_NAME",
				"tag": "DB_FORM_ALEDEZ_KATANA_GRIP_TAG",
				"portrait_path": "res://assets/ui/portrait_form_aledez_katana_grip.jpg",
				"styles":
				[
					"DB_FORM_ALEDEZ_KATANA_GRIP_STYLE1",
					"DB_FORM_ALEDEZ_KATANA_GRIP_STYLE2",
					"DB_FORM_ALEDEZ_KATANA_GRIP_STYLE3",
					"DB_FORM_ALEDEZ_KATANA_GRIP_STYLE4"
				],
				"description": "DB_FORM_ALEDEZ_KATANA_GRIP_DESCRIPTION",
			},
			{
				"id": "aledez_demon",
				"name": "DB_FORM_ALEDEZ_DEMON_NAME",
				"tag": "DB_FORM_ALEDEZ_DEMON_TAG",
				"portrait_path": "res://assets/ui/portrait_form_aledez_demon.jpg",
				"styles": ["DB_FORM_ALEDEZ_DEMON_STYLE1", "DB_FORM_ALEDEZ_DEMON_STYLE2", "DB_FORM_ALEDEZ_DEMON_STYLE3"],
				"description": "DB_FORM_ALEDEZ_DEMON_DESCRIPTION",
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
		"role": "DB_CHAR_MANUELITO_ROLE",
		"archetype": "DB_CHAR_MANUELITO_ARCHETYPE",
		"accent_color": Color("#4da8ff"),
		"stats": {"atk": 4, "def": 3, "st": 4},
		"ability_name": "DB_CHAR_MANUELITO_ABILITY_NAME",
		"ability_hint": "DB_CHAR_MANUELITO_ABILITY_HINT",
		"signature_move": "DB_CHAR_MANUELITO_SIGNATURE_MOVE",
		"bio": "DB_CHAR_MANUELITO_BIO",
		"fighting_styles":
		[
			"DB_CHAR_MANUELITO_STYLE1",
			"DB_CHAR_MANUELITO_STYLE2",
			"DB_CHAR_MANUELITO_STYLE3",
			"DB_CHAR_MANUELITO_STYLE4",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "DB_CHAR_MANUELITO_MV1_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "DB_CHAR_MANUELITO_MV1_NOTE"
			},
			{
				"title": "DB_CHAR_MANUELITO_MV2_TITLE",
				"notation": "{LIGHT} → {HEAVY}",
				"note": "DB_CHAR_MANUELITO_MV2_NOTE"
			},
			{
				"title": "DB_CHAR_MANUELITO_MV3_TITLE",
				"notation": "{DASH} → {LIGHT}",
				"note": "DB_CHAR_MANUELITO_MV3_NOTE"
			},
			{
				"title": "DB_CHAR_MANUELITO_MV4_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "DB_CHAR_MANUELITO_MV4_NOTE"
			},
		],
		"alternate_forms":
		[
			{
				"id": "manuelito_demon",
				"name": "DB_FORM_MANUELITO_DEMON_NAME",
				"tag": "DB_FORM_MANUELITO_DEMON_TAG",
				"portrait_path": "res://assets/ui/portrait_form_manuelito_demon.jpg",
				"styles":
				["DB_FORM_MANUELITO_DEMON_STYLE1", "DB_FORM_MANUELITO_DEMON_STYLE2", "DB_FORM_MANUELITO_DEMON_STYLE3"],
				"description": "DB_FORM_MANUELITO_DEMON_DESCRIPTION",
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
		"role": "DB_CHAR_SONNY_SAWJER_ROLE",
		"archetype": "DB_CHAR_SONNY_SAWJER_ARCHETYPE",
		"accent_color": Color("#ff2b4a"),
		"stats": {"atk": 5, "def": 3, "st": 4},
		"ability_name": "DB_CHAR_SONNY_SAWJER_ABILITY_NAME",
		"ability_hint": "DB_CHAR_SONNY_SAWJER_ABILITY_HINT",
		"signature_move": "DB_CHAR_SONNY_SAWJER_SIGNATURE_MOVE",
		"bio": "DB_CHAR_SONNY_SAWJER_BIO",
		"fighting_styles":
		[
			"DB_CHAR_SONNY_SAWJER_STYLE1",
			"DB_CHAR_SONNY_SAWJER_STYLE2",
			"DB_CHAR_SONNY_SAWJER_STYLE3",
			"DB_CHAR_SONNY_SAWJER_STYLE4",
			"DB_CHAR_SONNY_SAWJER_STYLE5",
			"DB_CHAR_SONNY_SAWJER_STYLE6",
		],
		"combo_notation": "{SPECIAL} Chainsaw Rush → Sawjer Combo (45 HIT)",
		"movelist":
		[
			{
				"title": "DB_CHAR_SONNY_SAWJER_MV1_TITLE",
				"notation": "{SPECIAL} → {LIGHT} → {HEAVY}",
				"note": "DB_CHAR_SONNY_SAWJER_MV1_NOTE"
			},
			{
				"title": "DB_CHAR_SONNY_SAWJER_MV2_TITLE",
				"notation": "{SUPER} → Tentacle Finisher",
				"note": "DB_CHAR_SONNY_SAWJER_MV2_NOTE"
			},
		],
		"alternate_forms":
		[
			{
				"id": "sonny_risveglio",
				"name": "DB_FORM_SONNY_RISVEGLIO_NAME",
				"tag": "DB_FORM_SONNY_RISVEGLIO_TAG",
				"portrait_path": "res://assets/ui/portrait_form_sonny_risveglio.jpg",
				"styles": ["DB_FORM_SONNY_RISVEGLIO_STYLE1", "DB_FORM_SONNY_RISVEGLIO_STYLE2"],
				"description": "DB_FORM_SONNY_RISVEGLIO_DESCRIPTION",
			},
			{
				"id": "sonny_final",
				"name": "DB_FORM_SONNY_FINAL_NAME",
				"tag": "DB_FORM_SONNY_FINAL_TAG",
				"portrait_path": "res://assets/ui/portrait_form_sonny_final.jpg",
				"styles": ["DB_FORM_SONNY_FINAL_STYLE1", "DB_FORM_SONNY_FINAL_STYLE2", "DB_FORM_SONNY_FINAL_STYLE3"],
				"description": "DB_FORM_SONNY_FINAL_DESCRIPTION",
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
		"name": "DB_CHAR_SANSQLV_AWAKENED_NAME",
		"slot_key": "",
		"role": "DB_CHAR_SANSQLV_AWAKENED_ROLE",
		"archetype": "DB_CHAR_SANSQLV_AWAKENED_ARCHETYPE",
		"accent_color": Color("#39ff6d"),
		"stats": {"atk": 5, "def": 5, "st": 4},
		"ability_name": "DB_CHAR_SANSQLV_AWAKENED_ABILITY_NAME",
		"ability_hint": "DB_CHAR_SANSQLV_AWAKENED_ABILITY_HINT",
		"signature_move": "DB_CHAR_SANSQLV_AWAKENED_SIGNATURE_MOVE",
		"bio": "DB_CHAR_SANSQLV_AWAKENED_BIO",
		"fighting_styles":
		[
			"DB_CHAR_SANSQLV_AWAKENED_STYLE1",
			"DB_CHAR_SANSQLV_AWAKENED_STYLE2",
			"DB_CHAR_SANSQLV_AWAKENED_STYLE3",
			"DB_CHAR_SANSQLV_AWAKENED_STYLE4",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {LIGHT} → {HEAVY}",
		"movelist":
		[
			{
				"title": "DB_CHAR_SANSQLV_AWAKENED_MV1_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "DB_CHAR_SANSQLV_AWAKENED_MV1_NOTE"
			},
			{
				"title": "DB_CHAR_SANSQLV_AWAKENED_MV2_TITLE",
				"notation": "{DASH} → {LIGHT}",
				"note": "DB_CHAR_SANSQLV_AWAKENED_MV2_NOTE"
			},
			{
				"title": "DB_CHAR_SANSQLV_AWAKENED_MV3_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {HEAVY}",
				"note": "DB_CHAR_SANSQLV_AWAKENED_MV3_NOTE"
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
		"role": "DB_CHAR_DAZZ_ROLE",
		"archetype": "DB_CHAR_DAZZ_ARCHETYPE",
		"accent_color": Color("#ff4d8d"),
		"stats": {"atk": 4, "def": 3, "st": 5},
		"ability_name": "DB_CHAR_DAZZ_ABILITY_NAME",
		"ability_hint": "DB_CHAR_DAZZ_ABILITY_HINT",
		"signature_move": "DB_CHAR_DAZZ_SIGNATURE_MOVE",
		"bio": "DB_CHAR_DAZZ_BIO",
		"fighting_styles":
		[
			"DB_CHAR_DAZZ_STYLE1",
			"DB_CHAR_DAZZ_STYLE2",
			"DB_CHAR_DAZZ_STYLE3",
		],
		"combo_notation": "{LIGHT} → {LIGHT} → {HEAVY} → Morso Rotante",
		"movelist":
		[
			{"title": "DB_CHAR_DAZZ_MV1_TITLE", "notation": "{LIGHT} → {LIGHT}", "note": "DB_CHAR_DAZZ_MV1_NOTE"},
			{
				"title": "DB_CHAR_DAZZ_MV2_TITLE",
				"notation": "{LIGHT} → {LIGHT} → {LIGHT}",
				"note": "DB_CHAR_DAZZ_MV2_NOTE"
			},
			{"title": "DB_CHAR_DAZZ_MV3_TITLE", "notation": "{LIGHT} → {HEAVY}", "note": "DB_CHAR_DAZZ_MV3_NOTE"},
			{"title": "DB_CHAR_DAZZ_MV4_TITLE", "notation": "{DASH} → {LIGHT}", "note": "DB_CHAR_DAZZ_MV4_NOTE"},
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
		"name": "DB_GUEST_VECCHIO_MIHAY_NAME",
		"role": "DB_GUEST_VECCHIO_MIHAY_ROLE",
		"portrait_path": "res://assets/ui/portrait_guest_vecchio_mihay.jpg",
		"description": "DB_GUEST_VECCHIO_MIHAY_DESCRIPTION",
	},
	{
		"id": "dog_brawler",
		"name": "DB_GUEST_DOG_BRAWLER_NAME",
		"role": "DB_GUEST_DOG_BRAWLER_ROLE",
		"portrait_path": "res://assets/ui/portrait_guest_dog_brawler.jpg",
		"description": "DB_GUEST_DOG_BRAWLER_DESCRIPTION",
	},
	{
		"id": "bat_samurai",
		"name": "DB_GUEST_BAT_SAMURAI_NAME",
		"role": "DB_GUEST_BAT_SAMURAI_ROLE",
		"portrait_path": "res://assets/ui/portrait_guest_bat_samurai.jpg",
		"description": "DB_GUEST_BAT_SAMURAI_DESCRIPTION",
	},
	{
		"id": "scarecrow_fighter",
		"name": "DB_GUEST_SCARECROW_FIGHTER_NAME",
		"role": "DB_GUEST_SCARECROW_FIGHTER_ROLE",
		"portrait_path": "res://assets/ui/portrait_guest_scarecrow_fighter.jpg",
		"description": "DB_GUEST_SCARECROW_FIGHTER_DESCRIPTION",
	},
	{
		"id": "street_white",
		"name": "DB_GUEST_STREET_WHITE_NAME",
		"role": "DB_GUEST_STREET_WHITE_ROLE",
		"portrait_path": "res://assets/ui/portrait_guest_street_white.jpg",
		"description": "DB_GUEST_STREET_WHITE_DESCRIPTION",
	},
]

const ARENAS: Array[Dictionary] = [
	{
		"id": "parcheggio_slug",
		"name": "DB_ARENA_PARCHEGGIO_SLUG_NAME",
		"subtitle": "DB_ARENA_PARCHEGGIO_SLUG_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_parcheggio_slug.jpg",
		"accent": Color("#d8b068"),
		"ground_fx_color": Color("#8a867c"),
		"lore": "DB_ARENA_PARCHEGGIO_SLUG_LORE",
		"stage_feature": "DB_ARENA_PARCHEGGIO_SLUG_STAGE_FEATURE",
	},
	{
		"id": "waiting_room",
		"name": "02. WAITING ROOM",
		"subtitle": "DB_ARENA_WAITING_ROOM_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_waiting_room.jpg",
		"accent": Color("#7ad98c"),
		"ground_fx_color": Color("#6f8a52"),
		"lore": "DB_ARENA_WAITING_ROOM_LORE",
		"stage_feature": "DB_ARENA_WAITING_ROOM_STAGE_FEATURE",
	},
	{
		"id": "sparkwood_esterna",
		"name": "DB_ARENA_SPARKWOOD_ESTERNA_NAME",
		"subtitle": "DB_ARENA_SPARKWOOD_ESTERNA_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_sparkwood_esterna.jpg",
		"accent": Color("#88b8ff"),
		"ground_fx_color": Color("#a8926a"),
		"lore": "DB_ARENA_SPARKWOOD_ESTERNA_LORE",
		"stage_feature": "DB_ARENA_SPARKWOOD_ESTERNA_STAGE_FEATURE",
	},
	{
		"id": "silence_forest",
		"name": "DB_ARENA_SILENCE_FOREST_NAME",
		"subtitle": "DB_ARENA_SILENCE_FOREST_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_silence_forest.jpg",
		"accent": Color("#4fb8ff"),
		"ground_fx_color": Color("#5e7848"),
		"lore": "DB_ARENA_SILENCE_FOREST_LORE",
		"stage_feature": "DB_ARENA_SILENCE_FOREST_STAGE_FEATURE",
	},
	{
		"id": "sala_attesa",
		"name": "DB_ARENA_SALA_ATTESA_NAME",
		"subtitle": "DB_ARENA_SALA_ATTESA_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_sala_attesa.jpg",
		"accent": Color("#e04343"),
		"ground_fx_color": Color("#d4c4b8"),
		"lore": "DB_ARENA_SALA_ATTESA_LORE",
		"stage_feature": "DB_ARENA_SALA_ATTESA_STAGE_FEATURE",
	},
	{
		"id": "owl_cave_arena",
		"name": "DB_ARENA_OWL_CAVE_ARENA_NAME",
		"subtitle": "DB_ARENA_OWL_CAVE_ARENA_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_owl_cave_arena.jpg",
		"accent": Color("#ff9b42"),
		"ground_fx_color": Color("#c88d52"),
		"lore": "DB_ARENA_OWL_CAVE_ARENA_LORE",
		"stage_feature": "DB_ARENA_OWL_CAVE_ARENA_STAGE_FEATURE",
		"supports_cage_toggle": true,
	},
	{
		"id": "monastero_shadowslug",
		"name": "DB_ARENA_MONASTERO_SHADOWSLUG_NAME",
		"subtitle": "DB_ARENA_MONASTERO_SHADOWSLUG_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_monastero_shadowslug.jpg",
		"accent": Color("#e8c37e"),
		"ground_fx_color": Color("#b5a68e"),
		"lore": "DB_ARENA_MONASTERO_SHADOWSLUG_LORE",
		"stage_feature": "DB_ARENA_MONASTERO_SHADOWSLUG_STAGE_FEATURE",
	},
	{
		"id": "ny_piazza_centrale",
		"name": "DB_ARENA_NY_PIAZZA_CENTRALE_NAME",
		"subtitle": "DB_ARENA_NY_PIAZZA_CENTRALE_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_ny_piazza_centrale.jpg",
		"accent": Color("#e6b07a"),
		"ground_fx_color": Color("#b8afa2"),
		"lore": "DB_ARENA_NY_PIAZZA_CENTRALE_LORE",
		"stage_feature": "DB_ARENA_NY_PIAZZA_CENTRALE_STAGE_FEATURE",
	},
	{
		"id": "ny_cimitero",
		"name": "DB_ARENA_NY_CIMITERO_NAME",
		"subtitle": "DB_ARENA_NY_CIMITERO_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_ny_cimitero.jpg",
		"accent": Color("#d8c27a"),
		"ground_fx_color": Color("#a8a294"),
		"lore": "DB_ARENA_NY_CIMITERO_LORE",
		"stage_feature": "DB_ARENA_NY_CIMITERO_STAGE_FEATURE",
	},
	{
		"id": "ny_madonnina",
		"name": "DB_ARENA_NY_MADONNINA_NAME",
		"subtitle": "DB_ARENA_NY_MADONNINA_SUBTITLE",
		"thumbnail_path": "res://assets/ui/arena_ny_madonnina.jpg",
		"accent": Color("#ffb968"),
		"ground_fx_color": Color("#787e86"),
		"lore": "DB_ARENA_NY_MADONNINA_LORE",
		"stage_feature": "DB_ARENA_NY_MADONNINA_STAGE_FEATURE",
	},
]

const DOSSIERS: Array[Dictionary] = [
	{
		"id": "slug_bunker_protocol",
		"code": "FILE #00-A",
		"title": "DB_DOSSIER_SLUG_BUNKER_PROTOCOL_TITLE",
		"classification": "TOP SECRET",
		"sector": "DB_DOSSIER_SLUG_BUNKER_PROTOCOL_SECTOR",
		"summary": "DB_DOSSIER_SLUG_BUNKER_PROTOCOL_SUMMARY",
		"body":
		[
			"DB_DOSSIER_SLUG_BUNKER_PROTOCOL_BODY1",
			"DB_DOSSIER_SLUG_BUNKER_PROTOCOL_BODY2",
			"DB_DOSSIER_SLUG_BUNKER_PROTOCOL_BODY3",
			"DB_DOSSIER_SLUG_BUNKER_PROTOCOL_BODY4",
		],
	},
	{
		"id": "slaughterhouse_research",
		"code": "FILE #00-B",
		"title": "DB_DOSSIER_SLAUGHTERHOUSE_RESEARCH_TITLE",
		"classification": "CLASSIFIED",
		"sector": "DB_DOSSIER_SLAUGHTERHOUSE_RESEARCH_SECTOR",
		"summary": "DB_DOSSIER_SLAUGHTERHOUSE_RESEARCH_SUMMARY",
		"body":
		[
			"DB_DOSSIER_SLAUGHTERHOUSE_RESEARCH_BODY1",
			"DB_DOSSIER_SLAUGHTERHOUSE_RESEARCH_BODY2",
			"DB_DOSSIER_SLAUGHTERHOUSE_RESEARCH_BODY3",
		],
	},
	{
		"id": "project_shadow_slug",
		"code": "FILE #00-C",
		"title": "DB_DOSSIER_PROJECT_SHADOW_SLUG_TITLE",
		"classification": "EYES ONLY",
		"sector": "DB_DOSSIER_PROJECT_SHADOW_SLUG_SECTOR",
		"summary": "DB_DOSSIER_PROJECT_SHADOW_SLUG_SUMMARY",
		"body":
		[
			"DB_DOSSIER_PROJECT_SHADOW_SLUG_BODY1",
			"DB_DOSSIER_PROJECT_SHADOW_SLUG_BODY2",
			"DB_DOSSIER_PROJECT_SHADOW_SLUG_BODY3",
		],
	},
	{
		"id": "mokujin_x",
		"code": "FILE #00-D",
		"title": "DB_DOSSIER_MOKUJIN_X_TITLE",
		"classification": "TOP SECRET",
		"sector": "DB_DOSSIER_MOKUJIN_X_SECTOR",
		"summary": "DB_DOSSIER_MOKUJIN_X_SUMMARY",
		"body":
		[
			"DB_DOSSIER_MOKUJIN_X_BODY1",
			"DB_DOSSIER_MOKUJIN_X_BODY2",
			"DB_DOSSIER_MOKUJIN_X_BODY3",
		],
	},
	{
		"id": "shadowslug_owl_cave",
		"code": "FILE #00-E",
		"title": "DB_DOSSIER_SHADOWSLUG_OWL_CAVE_TITLE",
		"classification": "TOP SECRET",
		"sector": "DB_DOSSIER_SHADOWSLUG_OWL_CAVE_SECTOR",
		"summary": "DB_DOSSIER_SHADOWSLUG_OWL_CAVE_SUMMARY",
		"body":
		[
			"DB_DOSSIER_SHADOWSLUG_OWL_CAVE_BODY1",
			"DB_DOSSIER_SHADOWSLUG_OWL_CAVE_BODY2",
			"DB_DOSSIER_SHADOWSLUG_OWL_CAVE_BODY3",
		],
	},
]

const INTRO_DIALOGUE: Array[Dictionary] = [
	{
		"speaker": "Nastysean",
		"tone": "normal",
		"text": "DB_INTRO_DIALOGUE_L1",
	},
	{
		"speaker": "SansQlv",
		"tone": "normal",
		"text": "DB_INTRO_DIALOGUE_L2",
	},
	{
		"speaker": "Aledez",
		"tone": "normal",
		"text": "DB_INTRO_DIALOGUE_L3",
	},
	{
		"speaker": "DB_SPEAKER_TERMINALE_SLUG",
		"tone": "system",
		"text": "DB_INTRO_DIALOGUE_L4",
	},
]

const STANZA_CHIUSA_WHISPER: Array[Dictionary] = [
	{
		"speaker": "DB_SPEAKER_STANZA_CHIUSA",
		"tone": "dreamcore",
		"text": "DB_STANZA_CHIUSA_WHISPER_L1",
	},
	{
		"speaker": "Manuelito El Cabron",
		"tone": "dreamcore",
		"text": "DB_STANZA_CHIUSA_WHISPER_L2",
	},
]

const CRATE_CLEARED_LINE: Array[Dictionary] = [
	{
		"speaker": "SansQlv",
		"tone": "normal",
		"text": "DB_CRATE_CLEARED_LINE_L1",
	},
]

const RELAY_COMPLETE_LINE: Array[Dictionary] = [
	{
		"speaker": "DB_SPEAKER_TERMINALE_SLUG",
		"tone": "alert",
		"text": "DB_RELAY_COMPLETE_LINE_L1",
	},
]

const KARMA_CHOICES: Array[Dictionary] = [
	{
		"id": "pure",
		"label": "DB_KARMA_PURE_LABEL",
		"delta": 1,
		"karma_label": "Pure",
		"subtitle": "DB_KARMA_PURE_SUBTITLE",
		"outcome": "DB_KARMA_PURE_OUTCOME",
	},
	{
		"id": "normal",
		"label": "DB_KARMA_NORMAL_LABEL",
		"delta": 0,
		"karma_label": "Normal",
		"subtitle": "DB_KARMA_NORMAL_SUBTITLE",
		"outcome": "DB_KARMA_NORMAL_OUTCOME",
	},
	{
		"id": "slaughter",
		"label": "DB_KARMA_SLAUGHTER_LABEL",
		"delta": -1,
		"karma_label": "Slaughter",
		"subtitle": "DB_KARMA_SLAUGHTER_SUBTITLE",
		"outcome": "DB_KARMA_SLAUGHTER_OUTCOME",
	},
]

const TROPHIES: Array[Dictionary] = [
	{"id": "first_step", "name": "DB_TROPHY_FIRST_STEP_NAME", "desc": "DB_TROPHY_FIRST_STEP_DESC"},
	{"id": "crate_smash", "name": "DB_TROPHY_CRATE_SMASH_NAME", "desc": "DB_TROPHY_CRATE_SMASH_DESC"},
	{"id": "red_room_whisper", "name": "DB_TROPHY_RED_ROOM_WHISPER_NAME", "desc": "DB_TROPHY_RED_ROOM_WHISPER_DESC"},
	{"id": "fatality_mokujin", "name": "DB_TROPHY_FATALITY_MOKUJIN_NAME", "desc": "DB_TROPHY_FATALITY_MOKUJIN_DESC"},
	{"id": "all_relays", "name": "DB_TROPHY_ALL_RELAYS_NAME", "desc": "DB_TROPHY_ALL_RELAYS_DESC"},
	{"id": "all_dossiers", "name": "DB_TROPHY_ALL_DOSSIERS_NAME", "desc": "DB_TROPHY_ALL_DOSSIERS_DESC"},
	{"id": "prologue_clear", "name": "DB_TROPHY_PROLOGUE_CLEAR_NAME", "desc": "DB_TROPHY_PROLOGUE_CLEAR_DESC"},
	{"id": "tournament_win", "name": "DB_TROPHY_TOURNAMENT_WIN_NAME", "desc": "DB_TROPHY_TOURNAMENT_WIN_DESC"},
	{"id": "sonny_unleashed", "name": "DB_TROPHY_SONNY_UNLEASHED_NAME", "desc": "DB_TROPHY_SONNY_UNLEASHED_DESC"},
	{"id": "wasteland_driver", "name": "DB_TROPHY_WASTELAND_DRIVER_NAME", "desc": "DB_TROPHY_WASTELAND_DRIVER_DESC"},
	{"id": "beacons_online", "name": "DB_TROPHY_BEACONS_ONLINE_NAME", "desc": "DB_TROPHY_BEACONS_ONLINE_DESC"},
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
		"role": "DB_CHAR_NASTYSEAN_ROLE",
		"stats": {"atk": 4, "def": 4, "st": 4},
		"accent_color": Color("#ff7b1c")
	},
	{
		"id": "sonny_sawjer",
		"name": "Sonny Sawjer",
		"role": "DB_CHAR_SONNY_SAWJER_ROLE",
		"stats": {"atk": 5, "def": 3, "st": 4},
		"accent_color": Color("#ff2b4a")
	},
	{
		"id": "sansqlv",
		"name": "SansQlv",
		"role": "DB_CHAR_SANSQLV_ROLE",
		"stats": {"atk": 5, "def": 5, "st": 3},
		"accent_color": Color("#6bff8a")
	},
	{
		"id": "sansqlv_awakened",
		"name": "DB_CHAR_SANSQLV_AWAKENED_NAME",
		"role": "DB_CHAR_SANSQLV_AWAKENED_ROLE",
		"stats": {"atk": 5, "def": 5, "st": 4},
		"accent_color": Color("#39ff6d")
	},
	{
		"id": "aledez",
		"name": "Aledez",
		"role": "DB_CHAR_ALEDEZ_ROLE",
		"stats": {"atk": 3, "def": 3, "st": 2},
		"accent_color": Color("#d066ff")
	},
	{
		"id": "dazz",
		"name": "DazZ",
		"role": "DB_CHAR_DAZZ_ROLE",
		"stats": {"atk": 4, "def": 3, "st": 5},
		"accent_color": Color("#ff4d8d")
	},
	{
		"id": "manuelito",
		"name": "Manuelito El Cabron",
		"role": "DB_CHAR_MANUELITO_ROLE",
		"stats": {"atk": 4, "def": 3, "st": 4},
		"accent_color": Color("#4da8ff")
	},
]

const _LOCALIZABLE_FIELDS: Array[String] = [
	"name",
	"role",
	"archetype",
	"ability_name",
	"ability_hint",
	"signature_move",
	"bio",
	"title",
	"subtitle",
	"lore",
	"stage_feature",
	"sector",
	"summary",
	"note",
	"tag",
	"description",
	"desc",
	"stat_label",
	"label",
	"outcome",
	"text",
	"speaker",
]


func _tr_value(val: String) -> String:
	if val.is_empty():
		return val
	return TranslationServer.translate(val)


func localize_entry(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var out: Dictionary = raw.duplicate(true)
	for field in _LOCALIZABLE_FIELDS:
		if out.has(field) and out[field] is String:
			out[field] = _tr_value(str(out[field]))
	for arr_field in ["body", "fighting_styles", "styles"]:
		if out.has(arr_field) and out[arr_field] is Array:
			var src: Array = out[arr_field]
			var dst: Array = []
			for item in src:
				dst.append(_tr_value(str(item)) if item is String else item)
			out[arr_field] = dst
	for nested_field in ["movelist", "alternate_forms"]:
		if out.has(nested_field) and out[nested_field] is Array:
			var src_n: Array = out[nested_field]
			var dst_n: Array = []
			for item in src_n:
				dst_n.append(localize_entry(item) if item is Dictionary else item)
			out[nested_field] = dst_n
	return out


func localize_list(items: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in items:
		out.append(localize_entry(item))
	return out


func get_character(id: String) -> Dictionary:
	return localize_entry(CHARACTERS.get(id, {}))


func get_fighter_profile(id: String) -> Dictionary:
	if CHARACTERS.has(id):
		return localize_entry(CHARACTERS[id])
	for op in TOURNAMENT_OPPONENTS:
		if str(op.get("id", "")) == id:
			return localize_entry(op)
	return {}


func get_arena(id: String) -> Dictionary:
	for a in ARENAS:
		if str(a.get("id", "")) == id:
			return localize_entry(a)
	return localize_entry(ARENAS[0])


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
			return localize_entry(d)
	return {}


func get_trophy(id: String) -> Dictionary:
	for t in TROPHIES:
		if t.get("id", "") == id:
			return localize_entry(t)
	return {}


func get_wardrobe_accessory(acc_id: String) -> Dictionary:
	var target := acc_id.to_lower()
	for a in WARDROBE_ACCESSORIES:
		if str(a.get("id", "")).to_lower() == target:
			return localize_entry(a)
	return {}
