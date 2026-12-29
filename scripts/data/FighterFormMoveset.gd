class_name FighterFormMoveset
extends Resource

## Risorsa data-driven per gli override di forma alternativa di un lottatore:
## sostituisce metadati di stile/arma e mosse specifiche (MoveData) sopra il moveset base.

@export var form_id: String = ""
@export var fighter_id: String = ""
@export var archetype: String = ""
@export var idle_style: String = ""
@export var weapon_id: String = ""
@export var passive_label: String = ""
@export var move_overrides: Array[MoveData] = []


func get_override_map() -> Dictionary:
	var result: Dictionary = {}
	for mv in move_overrides:
		if mv != null and not mv.move_id.is_empty():
			result[mv.move_id] = mv
	return result
