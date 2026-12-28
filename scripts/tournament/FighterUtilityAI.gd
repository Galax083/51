class_name FighterUtilityAI
extends RefCounted

## Helper decisionale Utility AI estratto da FighterActor.gd (`Alpha 0.1`).
## Esegue la valutazione utilità a frequenza controllata (10–15 Hz, tick 0.075 s)
## evitando allocazioni di Dictionary per-frame nei loop fisici.

const TICK_INTERVAL: float = 0.075  # ~13.3 Hz

const DIFFICULTY_PROFILES: Dictionary = {
	"easy":
	{
		"reaction_min": 0.42,
		"reaction_max": 0.68,
		"block_chance": 0.14,
		"combo_chance": 0.25,
		"jankie_chance": 0.30,
		"sub_chance": 0.0,
		"aggression": 0.45
	},
	"normal":
	{
		"reaction_min": 0.26,
		"reaction_max": 0.44,
		"block_chance": 0.24,
		"combo_chance": 0.42,
		"jankie_chance": 0.55,
		"sub_chance": 0.08,
		"aggression": 0.65
	},
	"hard":
	{
		"reaction_min": 0.18,
		"reaction_max": 0.30,
		"block_chance": 0.34,
		"combo_chance": 0.62,
		"jankie_chance": 0.78,
		"sub_chance": 0.22,
		"aggression": 0.82
	},
	"master":
	{
		"reaction_min": 0.14,
		"reaction_max": 0.22,
		"block_chance": 0.44,
		"combo_chance": 0.78,
		"jankie_chance": 0.92,
		"sub_chance": 0.38,
		"aggression": 0.94
	},
}

const ARCHETYPE_WEIGHTS: Dictionary = {
	"nastysean": {"rush": 1.25, "zone": 0.75, "heavy": 1.0, "grab": 0.95},
	"dazz": {"rush": 1.35, "zone": 0.80, "heavy": 0.85, "grab": 0.90},
	"aledez": {"rush": 0.75, "zone": 1.40, "heavy": 0.85, "grab": 0.70},
	"manuelito": {"rush": 0.85, "zone": 1.30, "heavy": 0.95, "grab": 1.05},
	"sonny_sawjer": {"rush": 0.90, "zone": 0.70, "heavy": 1.30, "grab": 1.35},
	"sansqlv": {"rush": 0.95, "zone": 0.85, "heavy": 1.25, "grab": 1.15},
	"sansqlv_awakened": {"rush": 1.10, "zone": 1.05, "heavy": 1.35, "grab": 1.10},
}

const DEFAULT_ARCHETYPE: Dictionary = {"rush": 1.0, "zone": 1.0, "heavy": 1.0, "grab": 1.0}

var current_action: String = "approach"
var combo_queue: Array[String] = []
var _tick_accum: float = 0.0
var _decision_timer: float = 0.30


func reset() -> void:
	_tick_accum = 0.0
	_decision_timer = 0.30
	current_action = "approach"
	combo_queue.clear()


static func get_profile(difficulty: String) -> Dictionary:
	return DIFFICULTY_PROFILES.get(difficulty, DIFFICULTY_PROFILES["normal"])


static func get_archetype(fighter_id: String) -> Dictionary:
	return ARCHETYPE_WEIGHTS.get(fighter_id, DEFAULT_ARCHETYPE)


func step(
	delta: float,
	difficulty: String,
	fighter_id: String,
	dist: float,
	sp: float,
	jp: float,
	max_jp: float,
	armor_broken: bool,
	opp_blocking: bool
) -> bool:
	_tick_accum += delta
	if _tick_accum < TICK_INTERVAL:
		return false
	var step_dt: float = _tick_accum
	_tick_accum = 0.0
	_decision_timer -= step_dt
	if _decision_timer > 0.0:
		return false
	var prof: Dictionary = get_profile(difficulty)
	_decision_timer = randf_range(float(prof["reaction_min"]), float(prof["reaction_max"]))
	current_action = select_utility_action(difficulty, fighter_id, dist, sp, jp, max_jp, armor_broken, opp_blocking)
	return true


static func select_utility_action(
	difficulty: String,
	fighter_id: String,
	dist: float,
	sp: float,
	jp: float,
	max_jp: float,
	armor_broken: bool,
	opp_blocking: bool
) -> String:
	var prof: Dictionary = get_profile(difficulty)
	var arch: Dictionary = get_archetype(fighter_id)
	var agg: float = float(prof["aggression"])
	var w_rush: float = float(arch["rush"])
	var w_zone: float = float(arch["zone"])
	var w_heavy: float = float(arch["heavy"])
	var w_grab: float = float(arch["grab"])

	var best_action: String = "strafe"
	var best_score: float = -1.0

	var s_approach: float = (0.85 if dist > 2.8 else 0.15) * w_rush * agg * randf_range(0.72, 1.28)
	if s_approach > best_score:
		best_score = s_approach
		best_action = "approach"

	var s_strafe: float = (0.35 + (0.25 if dist > 3.2 else 0.10) * w_zone) * randf_range(0.72, 1.28)
	if s_strafe > best_score:
		best_score = s_strafe
		best_action = "strafe"

	var s_light: float = (0.55 if dist <= 3.1 else 0.05) * w_rush * agg * randf_range(0.72, 1.28)
	if s_light > best_score:
		best_score = s_light
		best_action = "light"

	var s_combo: float = (
		(0.65 * float(prof["combo_chance"]) if dist <= 3.0 else 0.02) * w_rush * randf_range(0.72, 1.28)
	)
	if s_combo > best_score:
		best_score = s_combo
		best_action = "combo"

	var s_block: float = (
		(0.65 * float(prof["block_chance"]) if (dist <= 3.6 and not armor_broken) else 0.0) * randf_range(0.72, 1.28)
	)
	if s_block > best_score:
		best_score = s_block
		best_action = "block"

	var s_special: float = (0.60 if (sp >= 25.0 and dist < 4.8) else 0.0) * w_zone * randf_range(0.72, 1.28)
	if s_special > best_score:
		best_score = s_special
		best_action = "special"

	var s_special_up: float = (0.72 if (sp >= 35.0 and dist > 4.2) else 0.0) * w_zone * randf_range(0.72, 1.28)
	if s_special_up > best_score:
		best_score = s_special_up
		best_action = "special_up"

	var s_guard_break: float = (0.78 if (opp_blocking and dist < 3.4) else 0.0) * w_grab * randf_range(0.72, 1.28)
	if s_guard_break > best_score:
		best_score = s_guard_break
		best_action = "guard_break"

	var s_jankie: float = (
		(1.15 * float(prof["jankie_chance"]) if (jp >= max_jp and dist < 5.6) else 0.0)
		* w_heavy
		* randf_range(0.72, 1.28)
	)
	if s_jankie > best_score:
		best_action = "jankie"

	return best_action
