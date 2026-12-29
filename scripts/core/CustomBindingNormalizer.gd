class_name CustomBindingNormalizer
extends RefCounted

## Shared stateless normalizer for serialized custom input bindings.
## Used by both GameState (during early settings load and runtime updates)
## and InputManager without introducing scene-tree or autoload dependencies.

const BINDING_SCOPE_PC: String = "pc"
const BINDING_SCOPE_GAMEPAD: String = "gamepad"
const BINDING_SLOT_COUNT: int = 2


static func serialized_scope(data: Dictionary) -> String:
	var t: String = str(data.get("type", ""))
	if t == "key" or t == "mouse":
		return BINDING_SCOPE_PC
	if t == "joy_button" or t == "joy_axis":
		return BINDING_SCOPE_GAMEPAD
	return ""


static func normalize_serialized_event(raw_ev: Variant) -> Dictionary:
	if not (raw_ev is Dictionary):
		return {}
	var d: Dictionary = raw_ev as Dictionary
	if d.is_empty():
		return {}
	var t: String = str(d.get("type", ""))
	match t:
		"key":
			var code: int = int(d.get("code", 0))
			if code == 0:
				return {}
			return {
				"type": "key",
				"code": code,
				"ctrl_pressed": bool(d.get("ctrl_pressed", false)),
				"alt_pressed": bool(d.get("alt_pressed", false)),
				"shift_pressed": bool(d.get("shift_pressed", false)),
			}
		"mouse":
			var btn: int = int(d.get("button", 0))
			if btn == 0:
				return {}
			return {
				"type": "mouse",
				"button": btn,
				"ctrl_pressed": bool(d.get("ctrl_pressed", false)),
				"alt_pressed": bool(d.get("alt_pressed", false)),
				"shift_pressed": bool(d.get("shift_pressed", false)),
			}
		"joy_button":
			var jbtn: int = int(d.get("button", -1))
			if jbtn < 0:
				return {}
			return {"type": "joy_button", "button": jbtn}
		"joy_axis":
			var axis: int = int(d.get("axis", -1))
			if axis < 0:
				return {}
			return {"type": "joy_axis", "axis": axis, "dir": 1 if int(d.get("dir", 1)) >= 0 else -1}
	return {}


static func normalize_binding_slots(raw_val: Variant, expected_scope: String) -> Array:
	var slots: Array = [{}, {}]
	if raw_val is Array:
		var arr: Array = raw_val as Array
		for i in range(mini(arr.size(), BINDING_SLOT_COUNT)):
			var norm_ev: Dictionary = normalize_serialized_event(arr[i])
			if norm_ev.is_empty():
				continue
			if serialized_scope(norm_ev) == expected_scope:
				slots[i] = norm_ev
		return slots
	if raw_val is Dictionary:
		var d: Dictionary = raw_val as Dictionary
		if bool(d.get("unbound", false)) or d.is_empty():
			return slots
		var norm_single: Dictionary = normalize_serialized_event(d)
		if not norm_single.is_empty() and serialized_scope(norm_single) == expected_scope:
			slots[0] = norm_single
	return slots


static func normalize_custom_bindings(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var src: Dictionary = raw as Dictionary
	if src.is_empty():
		return {}
	var pc_map: Dictionary = {}
	var gp_map: Dictionary = {}
	var is_scoped: bool = (
		(src.has(BINDING_SCOPE_PC) and src[BINDING_SCOPE_PC] is Dictionary)
		or (src.has(BINDING_SCOPE_GAMEPAD) and src[BINDING_SCOPE_GAMEPAD] is Dictionary)
	)
	if is_scoped:
		var raw_pc: Variant = src.get(BINDING_SCOPE_PC, {})
		if raw_pc is Dictionary:
			for k_v: Variant in (raw_pc as Dictionary).keys():
				var ev_v: Variant = (raw_pc as Dictionary)[k_v]
				if ev_v is Array or ev_v is Dictionary:
					pc_map[str(k_v)] = normalize_binding_slots(ev_v, BINDING_SCOPE_PC)
		var raw_gp: Variant = src.get(BINDING_SCOPE_GAMEPAD, {})
		if raw_gp is Dictionary:
			for k_v: Variant in (raw_gp as Dictionary).keys():
				var ev_v: Variant = (raw_gp as Dictionary)[k_v]
				if ev_v is Array or ev_v is Dictionary:
					gp_map[str(k_v)] = normalize_binding_slots(ev_v, BINDING_SCOPE_GAMEPAD)
	else:
		for k_v: Variant in src.keys():
			var act_key: String = str(k_v)
			if act_key == BINDING_SCOPE_PC or act_key == BINDING_SCOPE_GAMEPAD:
				continue
			var ev_v: Variant = src[k_v]
			if ev_v is Array:
				var pc_slots: Array = normalize_binding_slots(ev_v, BINDING_SCOPE_PC)
				var gp_slots: Array = normalize_binding_slots(ev_v, BINDING_SCOPE_GAMEPAD)
				if not (pc_slots[0] as Dictionary).is_empty() or not (pc_slots[1] as Dictionary).is_empty():
					pc_map[act_key] = pc_slots
				if not (gp_slots[0] as Dictionary).is_empty() or not (gp_slots[1] as Dictionary).is_empty():
					gp_map[act_key] = gp_slots
				continue
			if not (ev_v is Dictionary):
				continue
			var ev_dict: Dictionary = ev_v as Dictionary
			if bool(ev_dict.get("unbound", false)):
				pc_map[act_key] = [{}, {}]
				continue
			if ev_dict.has("pc") or ev_dict.has("joy"):
				if ev_dict.has("pc") and ev_dict["pc"] is Dictionary:
					var pc_norm: Dictionary = normalize_serialized_event(ev_dict["pc"] as Dictionary)
					if not pc_norm.is_empty():
						pc_map[act_key] = [pc_norm, {}]
				if ev_dict.has("joy") and ev_dict["joy"] is Dictionary:
					var gp_norm: Dictionary = normalize_serialized_event(ev_dict["joy"] as Dictionary)
					if not gp_norm.is_empty():
						gp_map[act_key] = [gp_norm, {}]
				continue
			var norm_ev: Dictionary = normalize_serialized_event(ev_dict)
			if norm_ev.is_empty():
				continue
			var sc: String = serialized_scope(norm_ev)
			if sc == BINDING_SCOPE_GAMEPAD:
				gp_map[act_key] = [norm_ev, {}]
			elif sc == BINDING_SCOPE_PC:
				pc_map[act_key] = [norm_ev, {}]
	var out: Dictionary = {}
	if not pc_map.is_empty():
		out[BINDING_SCOPE_PC] = pc_map
	if not gp_map.is_empty():
		out[BINDING_SCOPE_GAMEPAD] = gp_map
	return out
