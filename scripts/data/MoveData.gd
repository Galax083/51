class_name MoveData
extends Resource

## Risorsa data-driven v1.5 per singola mossa/combo con frame data a 60 FPS,
## curva di velocità, costi/guadagni SP & JP, priorità e flag di bilanciamento.

enum AttackHeight {
	HIGH,
	MID,
	LOW,
	OVERHEAD,
}

const FRAME_RATE := 60.0

@export var move_id: String = ""
@export var slot_index: int = 1
@export var move_name: String = ""
@export var category: String = "base"
@export var input_notation: String = ""
@export_multiline var description: String = ""

# Frame Data (60 FPS)
@export var startup_frames: int = 8
@export var active_frames: int = 6
@export var recovery_frames: int = 14
@export var hit_stun_frames: int = 18
@export var block_stun_frames: int = 10

# Danno & Fisica
@export var damage: float = 100.0
@export var multi_hit: int = 1
@export var reach: float = 2.8
@export var hitbox_offset: Vector3 = Vector3.ZERO
@export var hitbox_extents: Vector3 = Vector3.ZERO
@export var facing_arc_deg: float = 110.0
@export var velocity_curve: PackedFloat32Array = PackedFloat32Array([0.0, 1.0, 0.3, 0.0])
@export var dash_speed: float = 6.0
@export var knockback: float = 6.0
@export var launch_velocity: float = 0.0
@export var hard_knockdown: bool = false

# Risorse v1.5 (SP 0-100, JP 0-100)
@export var sp_cost: float = 0.0
@export var jp_cost: float = 0.0
@export var sp_gain: float = 8.0
@export var jp_gain: float = 8.0
@export var cooldown: float = 0.0

# Combat & VFX
@export var kind: String = "melee"
@export var anim: String = "jab_r"
@export var trail_color: Color = Color.WHITE
@export var proj_color: Color = Color.WHITE
@export var proj_speed: float = 22.0
@export var burst_count: int = 1
@export var trap_radius: float = 2.9
@export var breaks_guard: bool = false
@export var attack_height: AttackHeight = AttackHeight.MID:
	set(value):
		attack_height = value
		_attack_height_explicit = true
		var should_be_low: bool = value == AttackHeight.LOW
		if hits_low != should_be_low:
			hits_low = should_be_low
@export var hits_low: bool = false:
	set(value):
		hits_low = value
		if value:
			_attack_height_explicit = true
			if attack_height != AttackHeight.LOW:
				attack_height = AttackHeight.LOW
		elif attack_height == AttackHeight.LOW:
			attack_height = AttackHeight.MID
@export var super_armor: bool = false
@export var pull_victim: bool = false
@export var heal_self: float = 0.0
@export var is_jankie_link: bool = false
@export var effect: String = ""
@export var effect_chance: float = 0.0

var _attack_height_explicit: bool = false


func get_total_frames() -> int:
	return maxi(1, startup_frames + active_frames + recovery_frames)


func get_total_duration() -> float:
	return float(get_total_frames()) / FRAME_RATE


func get_startup_duration() -> float:
	return float(maxi(0, startup_frames)) / FRAME_RATE


func get_active_end_duration() -> float:
	return float(maxi(1, startup_frames + active_frames)) / FRAME_RATE


func get_phase_ratios() -> Vector2:
	var total := float(get_total_frames())
	var start_ratio := clampf(float(maxi(0, startup_frames)) / total, 0.02, 0.90)
	var active_end_ratio := clampf(float(maxi(1, startup_frames + active_frames)) / total, start_ratio + 0.02, 0.98)
	return Vector2(start_ratio, active_end_ratio)


func get_hit_stun_sec() -> float:
	return maxf(0.10, float(maxi(1, hit_stun_frames)) / FRAME_RATE)


func get_block_stun_sec() -> float:
	return maxf(0.08, float(maxi(1, block_stun_frames)) / FRAME_RATE)


func get_advantage_on_hit() -> int:
	return hit_stun_frames - recovery_frames


func get_advantage_on_block() -> int:
	return block_stun_frames - recovery_frames


func get_attack_height() -> AttackHeight:
	if hits_low:
		return AttackHeight.LOW
	if _attack_height_explicit or attack_height != AttackHeight.MID:
		return attack_height
	if anim == "overhead_slam" or category == "aerea":
		return AttackHeight.OVERHEAD
	if anim == "kick_high" or anim == "jab_l" or anim == "jab_r":
		return AttackHeight.HIGH
	return AttackHeight.MID


func get_attack_height_label() -> String:
	match get_attack_height():
		AttackHeight.HIGH:
			return "HIGH"
		AttackHeight.LOW:
			return "LOW"
		AttackHeight.OVERHEAD:
			return "OVERHEAD"
		_:
			return "MID"


func sample_velocity_curve(t: float) -> float:
	var n := velocity_curve.size()
	if n == 0:
		return 0.0
	if n == 1:
		return velocity_curve[0] * dash_speed
	var ct := clampf(t, 0.0, 1.0)
	var scaled := ct * float(n - 1)
	var i0 := clampi(int(floor(scaled)), 0, n - 1)
	var i1 := clampi(i0 + 1, 0, n - 1)
	var frac := scaled - float(i0)
	return lerpf(velocity_curve[i0], velocity_curve[i1], frac) * dash_speed


func get_localized_name() -> String:
	return TranslationServer.translate(move_name) if not move_name.is_empty() else ""


func get_localized_description() -> String:
	return TranslationServer.translate(description) if not description.is_empty() else ""


func to_dict() -> Dictionary:
	return {
		"move_id": move_id,
		"slot_index": slot_index,
		"name": get_localized_name(),
		"category": category,
		"input_notation": input_notation,
		"description": get_localized_description(),
		"startup_frames": startup_frames,
		"active_frames": active_frames,
		"recovery_frames": recovery_frames,
		"hit_stun_frames": hit_stun_frames,
		"block_stun_frames": block_stun_frames,
		"dur": get_total_duration(),
		"hit_t": get_startup_duration(),
		"dmg": damage,
		"multi_hit": multi_hit,
		"reach": reach,
		"hitbox_offset": hitbox_offset,
		"hitbox_extents": hitbox_extents,
		"facing_arc_deg": facing_arc_deg,
		"velocity_curve": velocity_curve,
		"dash": dash_speed,
		"knock": knockback,
		"launch": launch_velocity,
		"hard_knockdown": hard_knockdown,
		"sp_cost": sp_cost,
		"jp_cost": jp_cost,
		"sp_gain": sp_gain,
		"jp_gain": jp_gain,
		"cooldown": cooldown,
		"kind": kind,
		"anim": anim,
		"trail": trail_color,
		"proj_color": proj_color,
		"proj_speed": proj_speed,
		"burst_count": burst_count,
		"trap_radius": trap_radius,
		"breaks_guard": breaks_guard,
		"attack_height": int(get_attack_height()),
		"attack_height_label": get_attack_height_label(),
		"hits_low": hits_low,
		"advantage_on_hit": get_advantage_on_hit(),
		"advantage_on_block": get_advantage_on_block(),
		"super_armor": super_armor,
		"pull_victim": pull_victim,
		"heal_self": heal_self,
		"is_jankie_link": is_jankie_link,
		"effect": effect,
		"effect_chance": effect_chance,
	}


static func from_dict(d: Dictionary) -> MoveData:
	var mv := MoveData.new()
	mv.move_id = str(d.get("move_id", ""))
	mv.slot_index = int(d.get("slot_index", 1))
	mv.move_name = str(d.get("name", d.get("move_name", "")))
	mv.category = str(d.get("category", "base"))
	mv.input_notation = str(d.get("input_notation", ""))
	mv.description = str(d.get("description", ""))
	var dur := maxf(0.18, float(d.get("dur", 0.35)))
	var hit_t := clampf(float(d.get("hit_t", dur * 0.35)), 0.03, dur * 0.75)
	mv.startup_frames = int(d.get("startup_frames", maxi(2, int(roundf(hit_t * FRAME_RATE)))))
	mv.active_frames = int(d.get("active_frames", maxi(4, int(roundf(dur * 0.22 * FRAME_RATE)))))
	var total_f := maxi(mv.startup_frames + mv.active_frames + 4, int(roundf(dur * FRAME_RATE)))
	mv.recovery_frames = int(d.get("recovery_frames", maxi(4, total_f - mv.startup_frames - mv.active_frames)))
	mv.hit_stun_frames = int(d.get("hit_stun_frames", 18))
	mv.block_stun_frames = int(d.get("block_stun_frames", 10))
	mv.damage = float(d.get("dmg", d.get("damage", 100.0)))
	mv.multi_hit = maxi(1, int(d.get("multi_hit", 1)))
	mv.reach = float(d.get("reach", 2.8))
	mv.hitbox_offset = _parse_vec3_field(d.get("hitbox_offset", Vector3.ZERO), Vector3.ZERO)
	mv.hitbox_extents = _parse_vec3_field(d.get("hitbox_extents", Vector3.ZERO), Vector3.ZERO)
	mv.facing_arc_deg = clampf(float(d.get("facing_arc_deg", 110.0)), 15.0, 360.0)
	var vc: Variant = d.get("velocity_curve", null)
	if vc is PackedFloat32Array:
		mv.velocity_curve = vc
	mv.dash_speed = float(d.get("dash", d.get("dash_speed", 6.0)))
	mv.knockback = float(d.get("knock", d.get("knockback", 6.0)))
	mv.launch_velocity = float(d.get("launch", d.get("launch_velocity", 0.0)))
	mv.hard_knockdown = bool(d.get("hard_knockdown", false))
	mv.sp_cost = float(d.get("sp_cost", 0.0))
	mv.jp_cost = float(d.get("jp_cost", 0.0))
	mv.sp_gain = float(d.get("sp_gain", 8.0))
	mv.jp_gain = float(d.get("jp_gain", 8.0))
	mv.cooldown = float(d.get("cooldown", 0.0))
	mv.kind = str(d.get("kind", "melee"))
	mv.anim = str(d.get("anim", "jab_r"))
	mv.trail_color = d.get("trail", d.get("trail_color", Color.WHITE))
	mv.proj_color = d.get("proj_color", mv.trail_color)
	mv.proj_speed = float(d.get("proj_speed", 22.0))
	mv.burst_count = maxi(1, int(d.get("burst_count", 1)))
	mv.trap_radius = float(d.get("trap_radius", 2.9))
	mv.breaks_guard = bool(d.get("breaks_guard", false))
	if d.has("attack_height"):
		var raw_height: Variant = d.get("attack_height")
		if raw_height is int:
			mv.attack_height = clampi(int(raw_height), AttackHeight.HIGH, AttackHeight.OVERHEAD) as AttackHeight
		elif raw_height is String:
			match str(raw_height).strip_edges().to_upper():
				"HIGH":
					mv.attack_height = AttackHeight.HIGH
				"LOW":
					mv.attack_height = AttackHeight.LOW
				"OVERHEAD":
					mv.attack_height = AttackHeight.OVERHEAD
				_:
					mv.attack_height = AttackHeight.MID
	if bool(d.get("hits_low", false)):
		mv.hits_low = true
	mv.super_armor = bool(d.get("super_armor", false))
	mv.pull_victim = bool(d.get("pull_victim", false))
	mv.heal_self = float(d.get("heal_self", 0.0))
	mv.is_jankie_link = bool(d.get("is_jankie_link", false))
	mv.effect = str(d.get("effect", ""))
	mv.effect_chance = float(d.get("effect_chance", 0.0))
	return mv


static func _parse_vec3_field(val: Variant, fallback: Vector3) -> Vector3:
	if val is Vector3:
		return val as Vector3
	if val is Array:
		var arr: Array = val as Array
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback
