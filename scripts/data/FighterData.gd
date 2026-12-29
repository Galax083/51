class_name FighterData
extends Resource

## Risorsa data-driven v1.5 per ogni lottatore ufficiale Beta:
## 1000 HP base, barre SP/JP (0-100), Final Bar (FP) disabilitata in Beta,
## modificatori innati (StatModifier) e lista completa delle 15 mosse ufficiali.

@export var fighter_id: String = ""
@export var character_uid: String = ""
@export var display_name: String = ""
@export var archetype: String = ""
@export var idle_style: String = "boxer"
@export var weapon_id: String = ""
@export var accent_color: Color = Color("#ff7b1c")

@export var max_hp: float = 1000.0
@export var max_sp: float = 100.0
@export var max_jp: float = 100.0
@export var max_fp: float = 100.0
@export var final_bar_enabled: bool = false

@export var atk_stat: int = 4
@export var def_stat: int = 4
@export var vel_stat: int = 4
@export var base_move_speed: float = 6.6
@export var jump_velocity: float = 10.4
@export var base_sub_cooldown: float = 4.0
@export var base_dash_cooldown: float = 0.58

@export var innate_modifiers: Array[StatModifier] = []
@export var moves: Array[MoveData] = []
@export var form_overrides: Dictionary = {}

@export_group("Collision & Hurtbox")
@export var body_radius: float = 0.38
@export var body_height: float = 1.72
@export var hurtbox_radius: float = 0.44
@export var hurtbox_height: float = 1.76

@export_group("2D Art & Portraits")
@export var portrait_texture: Texture2D = null
@export var card_texture: Texture2D = null
@export var vs_bust_texture: Texture2D = null
@export var form_portraits: Dictionary = {}


func get_portrait_for_form(form_id: String = "") -> Texture2D:
	if not form_id.is_empty() and form_portraits.has(form_id):
		var entry: Variant = form_portraits[form_id]
		if entry is Texture2D:
			return entry as Texture2D
		if entry is String:
			var p: String = str(entry)
			if not p.is_empty() and ResourceLoader.exists(p):
				return load(p) as Texture2D
	return portrait_texture


func get_card_for_form(form_id: String = "") -> Texture2D:
	if not form_id.is_empty() and form_portraits.has(form_id):
		var form_tex: Texture2D = get_portrait_for_form(form_id)
		if form_tex != null:
			return form_tex
	if card_texture != null:
		return card_texture
	return portrait_texture


func get_move_by_slot(slot: int) -> MoveData:
	for mv in moves:
		if mv != null and mv.slot_index == slot:
			return mv
	return null


func get_move_by_id(mid: String) -> MoveData:
	for mv in moves:
		if mv != null and mv.move_id == mid:
			return mv
	return null


func get_form_moveset(form_id: String) -> FighterFormMoveset:
	if form_id.is_empty() or not form_overrides.has(form_id):
		return null
	var entry: Variant = form_overrides[form_id]
	if entry is FighterFormMoveset:
		return entry as FighterFormMoveset
	if entry is String:
		var p: String = str(entry)
		if not p.is_empty() and ResourceLoader.exists(p):
			return load(p) as FighterFormMoveset
	return null


func get_effective_modifier(extra_mods: Array[StatModifier] = []) -> StatModifier:
	var all_mods: Array[StatModifier] = []
	for im in innate_modifiers:
		if im != null:
			all_mods.append(im)
	for em in extra_mods:
		if em != null:
			all_mods.append(em)
	return StatModifier.compose(all_mods)
