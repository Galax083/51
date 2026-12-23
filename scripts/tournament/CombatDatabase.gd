class_name CombatDatabase
extends RefCounted

## Database profondo del combat system differenziato per ogni personaggio.
## Ogni lottatore ha:
##  - 3 attacchi leggeri in combo (string 1 -> 2 -> 3 con danni/range/timing/animazioni diverse)
##  - 1 attacco pesante unico (con effetto secondario, knockback o lancio)
##  - 1 mossa speciale unica ([U] / Click Destro: dash, proiettile, onde d'urto, raggio, ecc.)
##  - Effetti di stato inflitti: BLEED, BURN, SHOCK, CURSE, ARMOR_BREAK, POISON, STUN

const STATUS_META: Dictionary = {
	"BLEED": {"label": "SANGUINAMENTO", "short": "BLEED", "color": Color("#ff2442"), "dur": 4.2, "tick_dmg": 3.2, "tick_int": 0.75},
	"BURN": {"label": "USTIONE PLASMA", "short": "BURN", "color": Color("#ff7b1c"), "dur": 3.5, "tick_dmg": 4.0, "tick_int": 0.68},
	"SHOCK": {"label": "SHOCK ELETTRICO", "short": "SHOCK", "color": Color("#5ce1ff"), "dur": 3.0, "slow": 0.62},
	"CURSE": {"label": "MALEDIZIONE", "short": "CURSE", "color": Color("#b466ff"), "dur": 4.8, "dmg_taken_mult": 1.30},
	"ARMOR_BREAK": {"label": "GUARDIA SPEZZATA", "short": "BREAK", "color": Color("#ffb833"), "dur": 2.6, "no_block": true},
	"POISON": {"label": "SPORE TOSSICHE", "short": "POISON", "color": Color("#52ff4d"), "dur": 4.5, "tick_dmg": 2.6, "tick_int": 0.8, "atk_mult": 0.78},
	"STUN": {"label": "STORDITO", "short": "STUN", "color": Color("#fff066"), "dur": 1.15, "locked": true},
}

static func get_moveset(fighter_id: String, form_id: String = "") -> Dictionary:
	var m: Dictionary
	match fighter_id:
		"nastysean":
			m = {
				"idle_style": "boxer",
				"accent": Color("#ff7b1c"),
				"light_combo": [
					{"name": "Jab Mishima", "dmg": 5.5, "reach": 2.35, "dur": 0.22, "hit_t": 0.10, "dash": 4.5, "knock": 3.6, "anim": "jab_l", "effect": "", "effect_chance": 0.0, "trail": Color("#ff9c42")},
					{"name": "Low Kick Rapido", "dmg": 6.8, "reach": 2.55, "dur": 0.26, "hit_t": 0.12, "dash": 5.2, "knock": 4.4, "anim": "kick_r", "effect": "", "effect_chance": 0.0, "trail": Color("#ff8a24")},
					{"name": "Splitter Kick", "dmg": 10.5, "reach": 2.85, "dur": 0.36, "hit_t": 0.16, "dash": 6.8, "knock": 8.4, "launch": 5.6, "anim": "spin_kick", "effect": "SHOCK", "effect_chance": 0.65, "trail": Color("#ffbe5c")},
				],
				"heavy": {"name": "Dragon Uppercut", "dmg": 15.0, "reach": 2.75, "dur": 0.44, "hit_t": 0.19, "dash": 7.5, "knock": 7.2, "launch": 8.8, "anim": "uppercut", "effect": "STUN", "effect_chance": 0.45, "trail": Color("#ffd075")},
				"special": {"name": "Mishima Flash Dash", "kind": "dash", "dmg": 13.5, "reach": 3.2, "dur": 0.40, "hit_t": 0.14, "dash": 18.0, "knock": 9.8, "cooldown": 2.6, "anim": "dash_knee", "effect": "SHOCK", "effect_chance": 1.0, "trail": Color("#5ce1ff")},
			}
			if form_id == "nasty_katana_grip":
				m["light_combo"][2]["effect"] = "BLEED"
				m["light_combo"][2]["name"] = "Katana Draw Cut"
				m["heavy"]["effect"] = "BLEED"
				m["heavy"]["dmg"] = 17.5
				m["special"]["effect"] = "BLEED"

		"sansqlv":
			m = {
				"idle_style": "grappler",
				"accent": Color("#6bff8a"),
				"light_combo": [
					{"name": "Gancio Pesante", "dmg": 8.5, "reach": 2.50, "dur": 0.32, "hit_t": 0.16, "dash": 3.2, "knock": 5.4, "anim": "hook_r", "effect": "", "effect_chance": 0.0, "trail": Color("#6bff8a")},
					{"name": "Gomitata Brutale", "dmg": 10.5, "reach": 2.60, "dur": 0.35, "hit_t": 0.17, "dash": 4.0, "knock": 6.2, "anim": "elbow_l", "effect": "ARMOR_BREAK", "effect_chance": 0.35, "trail": Color("#46e06b")},
					{"name": "Gut Crusher", "dmg": 15.5, "reach": 2.95, "dur": 0.46, "hit_t": 0.22, "dash": 5.4, "knock": 11.2, "anim": "slam_double", "effect": "STUN", "effect_chance": 0.55, "trail": Color("#a2ffbd")},
				],
				"heavy": {"name": "Kimimaro Bone Slam", "dmg": 20.0, "reach": 3.35, "dur": 0.56, "hit_t": 0.26, "dash": 5.8, "knock": 13.0, "launch": 6.4, "breaks_guard": true, "anim": "overhead_slam", "effect": "ARMOR_BREAK", "effect_chance": 1.0, "trail": Color("#39ff6d")},
				"special": {"name": "ShadowSlug Shockwave", "kind": "aoe", "dmg": 22.0, "reach": 4.8, "dur": 0.62, "hit_t": 0.28, "dash": 2.5, "knock": 14.5, "launch": 7.5, "breaks_guard": true, "cooldown": 3.4, "anim": "ground_pound", "effect": "ARMOR_BREAK", "effect_chance": 1.0, "trail": Color("#39ff6d")},
			}
			if form_id == "sansqlv_awakened":
				m["heavy"]["dmg"] = 24.0
				m["light_combo"][2]["effect"] = "BLEED"

		"aledez":
			m = {
				"idle_style": "gun_kata",
				"accent": Color("#d066ff"),
				"light_combo": [
					{"name": "Gun Snap", "dmg": 6.0, "reach": 2.65, "dur": 0.24, "hit_t": 0.11, "dash": 3.8, "knock": 3.8, "anim": "jab_r", "effect": "", "effect_chance": 0.0, "trail": Color("#d066ff")},
					{"name": "Capoeira Sweep", "dmg": 7.4, "reach": 2.85, "dur": 0.28, "hit_t": 0.13, "dash": 5.0, "knock": 5.0, "anim": "kick_l", "effect": "", "effect_chance": 0.0, "trail": Color("#e196ff")},
					{"name": "Point-Blank Shot", "dmg": 11.2, "reach": 3.60, "dur": 0.34, "hit_t": 0.15, "dash": -3.2, "knock": 7.4, "anim": "gun_blast", "effect": "BURN", "effect_chance": 0.72, "trail": Color("#ff9d2e")},
				],
				"heavy": {"name": "Acrobatic Flash Kick", "dmg": 14.0, "reach": 3.05, "dur": 0.42, "hit_t": 0.18, "dash": 6.5, "knock": 9.2, "launch": 6.8, "anim": "spin_kick", "effect": "SHOCK", "effect_chance": 0.65, "trail": Color("#5ce1ff")},
				"special": {"name": "Raffica Plasma", "kind": "projectile", "proj_color": Color("#d066ff"), "proj_speed": 23.0, "dmg": 14.5, "reach": 16.0, "dur": 0.36, "hit_t": 0.14, "dash": -2.4, "knock": 6.2, "cooldown": 2.0, "anim": "gun_blast", "effect": "BURN", "effect_chance": 0.85, "trail": Color("#d066ff")},
			}
			if form_id == "aledez_demon":
				m["special"]["proj_color"] = Color("#ff2442")
				m["special"]["dmg"] = 18.0
				m["heavy"]["effect"] = "BURN"

		"manuelito":
			m = {
				"idle_style": "occult",
				"accent": Color("#4da8ff"),
				"light_combo": [
					{"name": "Palmo Runico", "dmg": 6.2, "reach": 2.55, "dur": 0.27, "hit_t": 0.13, "dash": 3.0, "knock": 4.2, "anim": "palm_r", "effect": "", "effect_chance": 0.0, "trail": Color("#4da8ff")},
					{"name": "Frusta del Mantello", "dmg": 8.0, "reach": 3.10, "dur": 0.31, "hit_t": 0.15, "dash": 3.8, "knock": 5.4, "anim": "hook_l", "effect": "CURSE", "effect_chance": 0.42, "trail": Color("#80c4ff")},
					{"name": "Rune Snap", "dmg": 11.8, "reach": 3.30, "dur": 0.38, "hit_t": 0.18, "dash": 4.2, "knock": 7.8, "anim": "cast_wave", "effect": "CURSE", "effect_chance": 0.85, "trail": Color("#b466ff")},
				],
				"heavy": {"name": "Sigillo di Compressione", "dmg": 16.5, "reach": 4.20, "dur": 0.50, "hit_t": 0.24, "dash": 1.8, "knock": 10.0, "launch": 5.2, "anim": "ground_pound", "effect": "CURSE", "effect_chance": 1.0, "trail": Color("#4da8ff")},
				"special": {"name": "Rune Blast Demoniaco", "kind": "projectile", "proj_color": Color("#4da8ff"), "proj_speed": 17.5, "dmg": 13.5, "reach": 16.0, "dur": 0.42, "hit_t": 0.18, "dash": 0.0, "knock": 6.8, "cooldown": 2.4, "anim": "cast_wave", "effect": "CURSE", "effect_chance": 1.0, "trail": Color("#b466ff")},
			}
			if form_id == "manuelito_demon":
				m["special"]["proj_color"] = Color("#ff2b4a")
				m["special"]["dmg"] = 17.5
				m["heavy"]["effect"] = "STUN"

		"sonny_sawjer":
			m = {
				"idle_style": "chainsaw",
				"accent": Color("#ff2b4a"),
				"light_combo": [
					{"name": "Chainsaw Jab", "dmg": 7.8, "reach": 2.85, "dur": 0.27, "hit_t": 0.12, "dash": 5.2, "knock": 4.4, "anim": "slash_h", "effect": "BLEED", "effect_chance": 0.45, "trail": Color("#ff4726")},
					{"name": "Squarcio Diagonale", "dmg": 10.2, "reach": 3.05, "dur": 0.30, "hit_t": 0.14, "dash": 6.0, "knock": 5.6, "anim": "slash_v", "effect": "BLEED", "effect_chance": 0.65, "trail": Color("#ff1f3d")},
					{"name": "Sawjer Shred", "dmg": 14.5, "reach": 3.30, "dur": 0.40, "hit_t": 0.17, "dash": 7.2, "knock": 9.8, "anim": "spin_slash", "effect": "BLEED", "effect_chance": 1.0, "trail": Color("#ff1233")},
				],
				"heavy": {"name": "Mercer Tentacle Lunge", "dmg": 20.5, "reach": 3.90, "dur": 0.50, "hit_t": 0.22, "dash": 10.5, "knock": 11.8, "launch": 6.2, "anim": "overhead_slam", "effect": "BLEED", "effect_chance": 1.0, "trail": Color("#ff2b4a")},
				"special": {"name": "Chainsaw Rush", "kind": "dash", "dmg": 17.5, "reach": 3.60, "dur": 0.46, "hit_t": 0.16, "dash": 20.5, "knock": 11.0, "breaks_guard": true, "cooldown": 2.8, "anim": "dash_slash", "effect": "BLEED", "effect_chance": 1.0, "trail": Color("#ff5b14")},
			}
			if form_id == "sonny_final":
				m["heavy"]["dmg"] = 24.5
				m["special"]["effect"] = "STUN"

		"vecchio_mihay":
			m = {
				"idle_style": "occult",
				"accent": Color("#ff9b42"),
				"light_combo": [
					{"name": "Colpo di Bastone", "dmg": 7.0, "reach": 2.80, "dur": 0.28, "hit_t": 0.13, "dash": 3.4, "knock": 4.4, "anim": "slash_h", "effect": "", "effect_chance": 0.0, "trail": Color("#ff9b42")},
					{"name": "Spazzata Antica", "dmg": 8.6, "reach": 2.95, "dur": 0.32, "hit_t": 0.15, "dash": 4.0, "knock": 5.5, "anim": "kick_r", "effect": "", "effect_chance": 0.0, "trail": Color("#ffbe5c")},
					{"name": "Sigillo dei Gufi", "dmg": 12.2, "reach": 3.20, "dur": 0.40, "hit_t": 0.18, "dash": 4.6, "knock": 8.2, "anim": "cast_wave", "effect": "CURSE", "effect_chance": 0.78, "trail": Color("#ff9b42")},
				],
				"heavy": {"name": "Onda del Totem", "dmg": 16.5, "reach": 4.10, "dur": 0.50, "hit_t": 0.24, "dash": 2.0, "knock": 9.8, "anim": "ground_pound", "effect": "CURSE", "effect_chance": 0.90, "trail": Color("#ffaa33")},
				"special": {"name": "Maledizione del Gufo", "kind": "projectile", "proj_color": Color("#ff9b42"), "proj_speed": 17.0, "dmg": 12.5, "reach": 16.0, "dur": 0.42, "hit_t": 0.18, "dash": 0.0, "knock": 6.0, "cooldown": 2.8, "anim": "cast_wave", "effect": "CURSE", "effect_chance": 1.0, "trail": Color("#ffaa33")},
			}

		"scarecrow_fighter":
			m = {
				"idle_style": "chainsaw",
				"accent": Color("#39ff6d"),
				"light_combo": [
					{"name": "Artiglio Infetto", "dmg": 7.2, "reach": 2.75, "dur": 0.28, "hit_t": 0.13, "dash": 4.2, "knock": 4.6, "anim": "slash_h", "effect": "POISON", "effect_chance": 0.4, "trail": Color("#52ff4d")},
					{"name": "Taglio Incrociato", "dmg": 9.4, "reach": 2.95, "dur": 0.32, "hit_t": 0.15, "dash": 5.0, "knock": 6.0, "anim": "slash_v", "effect": "POISON", "effect_chance": 0.55, "trail": Color("#39ff6d")},
					{"name": "Falce della Slaughterhouse", "dmg": 13.8, "reach": 3.25, "dur": 0.42, "hit_t": 0.18, "dash": 6.2, "knock": 9.0, "anim": "spin_slash", "effect": "POISON", "effect_chance": 1.0, "trail": Color("#39ff6d")},
				],
				"heavy": {"name": "Esplosione Spore", "dmg": 16.2, "reach": 4.00, "dur": 0.50, "hit_t": 0.23, "dash": 2.5, "knock": 9.6, "anim": "ground_pound", "effect": "POISON", "effect_chance": 1.0, "trail": Color("#52ff4d")},
				"special": {"name": "Nube Tossica", "kind": "projectile", "proj_color": Color("#39ff6d"), "proj_speed": 15.5, "dmg": 11.5, "reach": 16.0, "dur": 0.42, "hit_t": 0.17, "dash": 0.0, "knock": 5.0, "cooldown": 2.7, "anim": "cast_wave", "effect": "POISON", "effect_chance": 1.0, "trail": Color("#52ff4d")},
			}

		"bat_samurai":
			m = {
				"idle_style": "boxer",
				"accent": Color("#a06bff"),
				"light_combo": [
					{"name": "Estrazione Rapida", "dmg": 8.0, "reach": 2.90, "dur": 0.26, "hit_t": 0.12, "dash": 5.2, "knock": 4.8, "anim": "slash_h", "effect": "BLEED", "effect_chance": 0.4, "trail": Color("#a06bff")},
					{"name": "Rovescio Oscuro", "dmg": 10.0, "reach": 3.05, "dur": 0.30, "hit_t": 0.14, "dash": 5.6, "knock": 6.0, "anim": "slash_v", "effect": "BLEED", "effect_chance": 0.6, "trail": Color("#c094ff")},
					{"name": "Taglio Celeste", "dmg": 14.5, "reach": 3.30, "dur": 0.40, "hit_t": 0.17, "dash": 6.8, "knock": 10.0, "anim": "spin_slash", "effect": "BLEED", "effect_chance": 0.9, "trail": Color("#d0b0ff")},
				],
				"heavy": {"name": "Schianto d'Ali", "dmg": 18.5, "reach": 3.60, "dur": 0.50, "hit_t": 0.22, "dash": 7.5, "knock": 11.5, "breaks_guard": true, "anim": "overhead_slam", "effect": "ARMOR_BREAK", "effect_chance": 1.0, "trail": Color("#a06bff")},
				"special": {"name": "Onda Lunare", "kind": "projectile", "proj_color": Color("#a06bff"), "proj_speed": 21.0, "dmg": 14.0, "reach": 16.0, "dur": 0.38, "hit_t": 0.15, "dash": 2.0, "knock": 7.2, "cooldown": 2.5, "anim": "slash_h", "effect": "BLEED", "effect_chance": 0.9, "trail": Color("#a06bff")},
			}

		_: # mokujin
			m = {
				"idle_style": "grappler",
				"accent": Color("#29a3ff"),
				"light_combo": [
					{"name": "Colpo Ligneo", "dmg": 6.5, "reach": 2.45, "dur": 0.27, "hit_t": 0.13, "dash": 3.8, "knock": 4.2, "anim": "jab_l", "effect": "", "effect_chance": 0.0, "trail": Color("#29a3ff")},
					{"name": "Calcio Mimic", "dmg": 8.0, "reach": 2.65, "dur": 0.31, "hit_t": 0.14, "dash": 4.6, "knock": 5.2, "anim": "kick_r", "effect": "", "effect_chance": 0.0, "trail": Color("#29a3ff")},
					{"name": "Slam Infetto", "dmg": 11.5, "reach": 2.90, "dur": 0.39, "hit_t": 0.18, "dash": 5.4, "knock": 8.0, "anim": "slam_double", "effect": "POISON", "effect_chance": 0.7, "trail": Color("#52ff4d")},
				],
				"heavy": {"name": "Frustata Tentacolare", "dmg": 15.5, "reach": 3.55, "dur": 0.48, "hit_t": 0.22, "dash": 4.5, "knock": 9.8, "anim": "overhead_slam", "effect": "POISON", "effect_chance": 0.8, "trail": Color("#ff2b4a")},
				"special": {"name": "Raggio Oculare", "kind": "projectile", "proj_color": Color("#ff2b4a"), "proj_speed": 20.0, "dmg": 13.0, "reach": 16.0, "dur": 0.40, "hit_t": 0.16, "dash": 0.0, "knock": 6.4, "cooldown": 2.9, "anim": "cast_wave", "effect": "POISON", "effect_chance": 0.9, "trail": Color("#ff2b4a")},
			}
	return m
