class_name StatModifier
extends Resource

## Modificatore dati per tradurre bonus/malus dal Database personaggi e dall'Armadio
## (es. malus stamina di Nastysean mappato sul cooldown L1/Dash, Trilly +15% Vel, Goccia di Mare +7% SP/JP).

const MAX_EQUIPPED_ACCESSORIES: int = 3
const MIN_MOVE_SPEED_MULT: float = 0.80
const MAX_MOVE_SPEED_MULT: float = 1.25
const MIN_ATK_MULT: float = 0.80
const MAX_ATK_MULT: float = 1.25
const MIN_DEF_MULT: float = 0.80
const MAX_DEF_MULT: float = 1.25
const MIN_SP_GAIN_MULT: float = 0.80
const MAX_SP_GAIN_MULT: float = 1.25
const MIN_JP_GAIN_MULT: float = 0.80
const MAX_JP_GAIN_MULT: float = 1.25
const MIN_SUB_COOLDOWN_MULT: float = 0.75
const MAX_SUB_COOLDOWN_MULT: float = 1.35
const MIN_DASH_COOLDOWN_MULT: float = 0.75
const MAX_DASH_COOLDOWN_MULT: float = 1.35
const MIN_TRANSFORM_DRAIN_MULT: float = 0.75
const MAX_TRANSFORM_DRAIN_MULT: float = 1.25

@export var modifier_id: String = ""
@export var label: String = ""
@export var source: String = "database"
@export var move_speed_mult: float = 1.0
@export var atk_mult: float = 1.0
@export var def_mult: float = 1.0
@export var sp_gain_mult: float = 1.0
@export var jp_gain_mult: float = 1.0
@export var sub_cooldown_mult: float = 1.0
@export var dash_cooldown_mult: float = 1.0
@export var transform_drain_mult: float = 1.0


func get_localized_label() -> String:
	return TranslationServer.translate(label) if not label.is_empty() else ""


static func compose(mods: Array[StatModifier]) -> StatModifier:
	var out := StatModifier.new()
	out.modifier_id = "composed"
	out.source = "composed"
	var labels: Array[String] = []
	for m in mods:
		if m == null:
			continue
		out.move_speed_mult *= m.move_speed_mult
		out.atk_mult *= m.atk_mult
		out.def_mult *= m.def_mult
		out.sp_gain_mult *= m.sp_gain_mult
		out.jp_gain_mult *= m.jp_gain_mult
		out.sub_cooldown_mult *= m.sub_cooldown_mult
		out.dash_cooldown_mult *= m.dash_cooldown_mult
		out.transform_drain_mult *= m.transform_drain_mult
		var loc_label := m.get_localized_label()
		if not loc_label.is_empty():
			labels.append(loc_label)
	out.move_speed_mult = clampf(out.move_speed_mult, MIN_MOVE_SPEED_MULT, MAX_MOVE_SPEED_MULT)
	out.atk_mult = clampf(out.atk_mult, MIN_ATK_MULT, MAX_ATK_MULT)
	out.def_mult = clampf(out.def_mult, MIN_DEF_MULT, MAX_DEF_MULT)
	out.sp_gain_mult = clampf(out.sp_gain_mult, MIN_SP_GAIN_MULT, MAX_SP_GAIN_MULT)
	out.jp_gain_mult = clampf(out.jp_gain_mult, MIN_JP_GAIN_MULT, MAX_JP_GAIN_MULT)
	out.sub_cooldown_mult = clampf(out.sub_cooldown_mult, MIN_SUB_COOLDOWN_MULT, MAX_SUB_COOLDOWN_MULT)
	out.dash_cooldown_mult = clampf(out.dash_cooldown_mult, MIN_DASH_COOLDOWN_MULT, MAX_DASH_COOLDOWN_MULT)
	out.transform_drain_mult = clampf(out.transform_drain_mult, MIN_TRANSFORM_DRAIN_MULT, MAX_TRANSFORM_DRAIN_MULT)
	out.label = " • ".join(labels)
	return out


static func make_nastysean_stamina_malus() -> StatModifier:
	var m := StatModifier.new()
	m.modifier_id = "nastysean_stamina_malus"
	m.label = "MOD_NASTYSEAN_STAMINA_MALUS"
	m.source = "database"
	m.sub_cooldown_mult = 1.25
	m.dash_cooldown_mult = 1.22
	return m


static func make_wardrobe_accessory(acc_id: String) -> StatModifier:
	var m := StatModifier.new()
	m.source = "wardrobe"
	match acc_id.to_lower():
		"trilly":
			m.modifier_id = "trilly"
			m.label = "MOD_ACC_TRILLY"
			m.move_speed_mult = 1.15
		"goccia_di_mare":
			m.modifier_id = "goccia_di_mare"
			m.label = "MOD_ACC_GOCCIA_DI_MARE"
			m.sp_gain_mult = 1.07
			m.jp_gain_mult = 1.07
		"jeff":
			m.modifier_id = "jeff"
			m.label = "MOD_ACC_JEFF"
			m.def_mult = 1.05
			m.transform_drain_mult = 0.85
		_:
			var acc: Dictionary = GameDatabase.get_wardrobe_accessory(acc_id)
			if acc.is_empty():
				m.modifier_id = "neutral"
				m.label = ""
			else:
				m.modifier_id = str(acc.get("id", acc_id))
				m.label = "%s (%s)" % [str(acc.get("name", acc_id)), str(acc.get("stat_label", ""))]
				var mods: Dictionary = acc.get("mods", {})
				m.move_speed_mult = float(mods.get("move_speed_mult", 1.0))
				m.atk_mult = float(mods.get("atk_mult", 1.0))
				m.def_mult = float(mods.get("def_mult", 1.0))
				m.sp_gain_mult = float(mods.get("sp_gain_mult", 1.0))
				m.jp_gain_mult = float(mods.get("jp_gain_mult", 1.0))
				m.sub_cooldown_mult = float(mods.get("sub_cooldown_mult", 1.0))
				m.dash_cooldown_mult = float(mods.get("dash_cooldown_mult", 1.0))
				m.transform_drain_mult = float(mods.get("transform_drain_mult", 1.0))
	return m
