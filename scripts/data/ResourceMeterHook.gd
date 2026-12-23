class_name ResourceMeterHook
extends RefCounted

## Hook architetturale disaccoppiato per il futuro sistema risorsa combattimento
## (Barra del Fumo / Tacche Vibe — attualmente in fase di redesign).
## Permette al PlayerController e al futuro sistema combo di invocare la risorsa
## senza dipendere dall'implementazione definitiva.

var _value: float = 0.0
var _max_value: float = 100.0

func is_enabled() -> bool:
	return false

func get_value() -> float:
	return _value

func get_max_value() -> float:
	return _max_value

func get_ratio() -> float:
	if _max_value <= 0.0:
		return 0.0
	return clampf(_value / _max_value, 0.0, 1.0)

func add_value(_amount: float, _reason: String = "") -> void:
	# Stub: verrà abilitato quando il redesign di Fumo/Vibe sarà definito.
	pass

func consume(_amount: float, _reason: String = "") -> bool:
	# Stub: al momento non blocca nessuna abilità o mossa.
	return true

func reset() -> void:
	_value = 0.0
