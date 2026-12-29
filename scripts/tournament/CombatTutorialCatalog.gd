class_name CombatTutorialCatalog
extends RefCounted

## Data-driven 8-lesson Combat Tutorial curriculum covering all core combat systems
## defined in docs/GDD.md (movement/dash, light-heavy chain, L2 guard, Guard Break,
## close-range grab, L1 Substitution + cooldown, directional SP specials, 100 JP Jankie Link).

const LESSON_MOVEMENT_DASH: String = "movement_dash"
const LESSON_LIGHT_HEAVY_CHAIN: String = "light_heavy_chain"
const LESSON_GUARD_L2: String = "guard_l2"
const LESSON_GUARD_BREAK: String = "guard_break"
const LESSON_CLOSE_GRAB: String = "close_grab"
const LESSON_SUBSTITUTION_L1: String = "substitution_l1"
const LESSON_DIRECTIONAL_SP: String = "directional_sp"
const LESSON_JANKIE_LINK_JP: String = "jankie_link_jp"

const LESSONS: Array[Dictionary] = [
	{
		"id": LESSON_MOVEMENT_DASH,
		"index": 0,
		"title_en": "Movement & Dash",
		"title_it": "Movimento e Scatto",
		"objective_en": "Move with {MOVE} and execute quick dashes with {DASH} to control spacing.",
		"objective_it": "Muoviti con {MOVE} ed esegui scatti rapidi con {DASH} per controllare la distanza.",
		"prompt_tokens": "{MOVE}  +  {DASH}",
		"target_count": 2,
		"dummy_mode": "stand",
		"dummy_auto_attack": false,
		"spacing": 2.40,
		"refill_hp": true,
		"refill_sp": true,
		"refill_jp": true,
		"refill_sub": true,
		"grant_sp": false,
		"grant_jp": false,
		"reset_sub_cd": true,
	},
	{
		"id": LESSON_LIGHT_HEAVY_CHAIN,
		"index": 1,
		"title_en": "Light & Heavy Chain",
		"title_it": "Catena Leggero e Pesante",
		"objective_en": "Land a Light {LIGHT} into Heavy {HEAVY} attack chain on Mokujin-X.",
		"objective_it": "Colpisci Mokujin-X con una catena Leggero {LIGHT} seguito da Pesante {HEAVY}.",
		"prompt_tokens": "{LIGHT}  →  {HEAVY}",
		"target_count": 2,
		"dummy_mode": "stand",
		"dummy_auto_attack": false,
		"spacing": 1.50,
		"refill_hp": true,
		"refill_sp": true,
		"refill_jp": false,
		"refill_sub": true,
		"grant_sp": false,
		"grant_jp": false,
		"reset_sub_cd": true,
	},
	{
		"id": LESSON_GUARD_L2,
		"index": 2,
		"title_en": "Guard Defense (L2)",
		"title_it": "Parata Difensiva (L2)",
		"objective_en": "Hold {BLOCK} to guard Mokujin-X's incoming attacks.",
		"objective_it": "Tieni premuto {BLOCK} per parare gli attacchi in arrivo di Mokujin-X.",
		"prompt_tokens": "{HOLD} {BLOCK}",
		"target_count": 2,
		"dummy_mode": "counter",
		"dummy_auto_attack": true,
		"spacing": 1.55,
		"refill_hp": true,
		"refill_sp": true,
		"refill_jp": false,
		"refill_sub": true,
		"grant_sp": false,
		"grant_jp": false,
		"reset_sub_cd": true,
	},
	{
		"id": LESSON_GUARD_BREAK,
		"index": 3,
		"title_en": "Hold-Heavy Guard Break",
		"title_it": "Guard Break (Pesante Tenuto)",
		"objective_en": "Hold {HEAVY} to shatter Mokujin-X's guard.",
		"objective_it": "Tieni premuto {HEAVY} per spezzare la parata di Mokujin-X.",
		"prompt_tokens": "{HOLD} {HEAVY}",
		"target_count": 1,
		"dummy_mode": "block",
		"dummy_auto_attack": false,
		"spacing": 1.45,
		"refill_hp": true,
		"refill_sp": true,
		"refill_jp": false,
		"refill_sub": true,
		"grant_sp": false,
		"grant_jp": false,
		"reset_sub_cd": true,
	},
	{
		"id": LESSON_CLOSE_GRAB,
		"index": 4,
		"title_en": "Close-Range Grab",
		"title_it": "Presa Ravvicinata",
		"objective_en": "Break through a blocking opponent with a close-range Grab {GRAB}.",
		"objective_it": "Supera un avversario in parata con una Presa ravvicinata {GRAB}.",
		"prompt_tokens": "{GRAB}",
		"target_count": 2,
		"dummy_mode": "block",
		"dummy_auto_attack": false,
		"spacing": 1.40,
		"refill_hp": true,
		"refill_sp": true,
		"refill_jp": false,
		"refill_sub": true,
		"grant_sp": false,
		"grant_jp": false,
		"reset_sub_cd": true,
	},
	{
		"id": LESSON_SUBSTITUTION_L1,
		"index": 5,
		"title_en": "L1 Substitution & Cooldown",
		"title_it": "Sostituzione L1 e Cooldown",
		"objective_en":
		"Press {SUBSTITUTION} during enemy pressure to vanish behind Mokujin-X and watch cooldown recover.",
		"objective_it":
		(
			"Premi {SUBSTITUTION} sotto pressione per teletrasportarti dietro Mokujin-X e osserva "
			+ "il recupero del cooldown."
		),
		"prompt_tokens": "{SUBSTITUTION}",
		"target_count": 2,
		"dummy_mode": "counter",
		"dummy_auto_attack": true,
		"spacing": 1.70,
		"refill_hp": true,
		"refill_sp": true,
		"refill_jp": false,
		"refill_sub": true,
		"grant_sp": false,
		"grant_jp": false,
		"reset_sub_cd": true,
	},
	{
		"id": LESSON_DIRECTIONAL_SP,
		"index": 6,
		"title_en": "Directional SP Special",
		"title_it": "Mossa Speciale Direzionale SP",
		"objective_en": "Spend SP meter with {SPECIAL} (or {FWD}/{BACK} + {SPECIAL}) to land a special move.",
		"objective_it": "Spendi barra SP con {SPECIAL} (o {FWD}/{BACK} + {SPECIAL}) per mandare a segno una speciale.",
		"prompt_tokens": "{FWD} / {BACK} + {SPECIAL}",
		"target_count": 2,
		"dummy_mode": "stand",
		"dummy_auto_attack": false,
		"spacing": 2.10,
		"refill_hp": true,
		"refill_sp": true,
		"refill_jp": false,
		"refill_sub": true,
		"grant_sp": true,
		"grant_jp": false,
		"reset_sub_cd": true,
	},
	{
		"id": LESSON_JANKIE_LINK_JP,
		"index": 7,
		"title_en": "100 JP Jankie Link",
		"title_it": "Jankie Link (100 JP)",
		"objective_en": "With 100 JP charged, press {JANKIE_LINK} to unleash your Jankie Link ultimate.",
		"objective_it": "Con 100 JP carichi, premi {JANKIE_LINK} per scatenare la tecnica finale Jankie Link.",
		"prompt_tokens": "100 JP  →  {JANKIE_LINK}",
		"target_count": 1,
		"dummy_mode": "stand",
		"dummy_auto_attack": false,
		"spacing": 2.10,
		"refill_hp": true,
		"refill_sp": false,
		"refill_jp": true,
		"refill_sub": true,
		"grant_sp": false,
		"grant_jp": true,
		"reset_sub_cd": true,
	},
]


static func get_lesson_count() -> int:
	return LESSONS.size()


static func get_lesson(index: int) -> Dictionary:
	if index < 0 or index >= LESSONS.size():
		return {}
	return LESSONS[index]


static func get_lesson_by_id(lesson_id: String) -> Dictionary:
	for entry: Dictionary in LESSONS:
		if str(entry.get("id", "")) == lesson_id:
			return entry
	return {}


static func get_lesson_index_by_id(lesson_id: String) -> int:
	for i: int in range(LESSONS.size()):
		if str(LESSONS[i].get("id", "")) == lesson_id:
			return i
	return -1


static func get_all_lessons() -> Array[Dictionary]:
	return LESSONS


static func get_all_lesson_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in LESSONS:
		ids.append(str(entry.get("id", "")))
	return ids


static func _resolve_lang(locale_code: String = "") -> String:
	var raw: String = locale_code.strip_edges().to_lower()
	if raw.is_empty():
		raw = TranslationServer.get_locale().strip_edges().to_lower()
	if raw.begins_with("it"):
		return "it"
	return "en"


static func get_localized_title(lesson: Dictionary, locale_code: String = "") -> String:
	var lang: String = _resolve_lang(locale_code)
	if lang == "it":
		return str(lesson.get("title_it", lesson.get("title_en", "")))
	return str(lesson.get("title_en", lesson.get("title_it", "")))


static func get_localized_objective(lesson: Dictionary, locale_code: String = "") -> String:
	var lang: String = _resolve_lang(locale_code)
	if lang == "it":
		return str(lesson.get("objective_it", lesson.get("objective_en", "")))
	return str(lesson.get("objective_en", lesson.get("objective_it", "")))
