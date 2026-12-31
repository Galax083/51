class_name FighterActor
extends CharacterBody3D

## Combattente 3D v1.5 Core Combat Engine:
##  - 1000 HP base, SP (0-100) speciali direzionali (25/35/30), JP (0-100) Jankie Link (100 JP ~260 HP)
##  - Final Bar (FP) predisposta con enabled = false per la Beta
##  - Simulazione separata in FighterSimulation (macchina a 10 stati ufficiali, snapshot, scaling, clash/trade)
##  - Input Buffer, Hold Heavy (RMB/△ tenuto → Guard Break), GrabSocket + collision exception, Wakeup i-frames
##  - StatModifier da Database/Armadio (es. malus stamina Nastysean su cooldown L1/Dash)

signal hp_changed(hp: float, max_hp: float)
signal sp_changed(sp: float, max_sp: float)
signal jp_changed(jp: float, max_jp: float)
signal fp_changed(fp: float, max_fp: float)
signal guard_changed(guard: float, max_guard: float)
signal sub_cd_changed(ratio: float)
signal combat_state_changed(state_name: String)
signal guard_broken(victim: FighterActor)
signal clash_occurred(actor_a: FighterActor, actor_b: FighterActor, midpoint: Vector3)
signal form_changed(form_label: String)
signal combo_sequence_changed(seq_text: String)
signal statuses_changed(active_statuses: Array)
signal move_triggered(attacker: FighterActor, move_data: Dictionary)
signal projectile_requested(attacker: FighterActor, move_data: Dictionary, origin: Vector3, forward: Vector3)
signal beam_requested(attacker: FighterActor, move_data: Dictionary, origin: Vector3, end_pos: Vector3)
signal trap_requested(attacker: FighterActor, move_data: Dictionary, target_pos: Vector3)
signal pull_requested(attacker: FighterActor, move_data: Dictionary, origin: Vector3, target_pos: Vector3)
signal attack_landed(
	attacker: FighterActor,
	victim: FighterActor,
	dmg: float,
	move_data: Dictionary,
	is_blocked: bool,
	is_finisher: bool,
	applied_status: String
)
signal status_tick_damaged(victim: FighterActor, dmg: float, status_id: String)
signal knocked_out(victim: FighterActor)
signal weapon_dropped(victim: FighterActor, weapon_node: Node3D)
signal substitution_triggered(actor: FighterActor)
signal action_denied(action_id: String, reason: String, detail: Dictionary)
signal hit_telemetry_recorded(
	attacker: FighterActor, victim: FighterActor, combo_scaling: float, hit_classification: String, is_blocked: bool
)

const GRAVITY := 25.0
const MAX_HP := 1000.0
const MAX_SP := 100.0
const MAX_JP := 100.0
const MAX_FP := 100.0
const MAX_GUARD := 100.0
const GUARD_PASSIVE_REGEN_PER_SEC := 14.0
const COMBO_WINDOW := 0.92
const SUB_COOLDOWN := 4.0
const SUB_INVULN_TIME := 0.40

# Calibrated exponential damping lambdas matching exact 60 FPS decay rates: -60 * ln(1 - K / 60)
const DAMP_LAMBDA_DASH := 4.677416  # K = 4.5
const DAMP_LAMBDA_HITSTUN := 6.544369  # K = 6.2
const DAMP_LAMBDA_AIR_DRAG := 9.167426  # K = 8.5
const DAMP_LAMBDA_GROUNDED := 9.751135  # K = 9.0
const DAMP_LAMBDA_MOVE_SLOW := 10.939293  # K = 10.0
const DAMP_LAMBDA_IDLE_BRAKE := 13.388613  # K = 12.0
const DAMP_LAMBDA_MOVE := 15.942186  # K = 14.0
const DAMP_LAMBDA_FACING := 17.260924  # K = 15.0
const GRAB_CHORD_WINDOW_FRAMES: int = 4
const WEAPON_ACTOR_SCENE_PATH: String = "res://scenes/weapons/WeaponActor.tscn"
const P1_RING_COLOR := Color("#2f9bff")
const P2_RING_COLOR := Color("#ff3b4e")
const GROUND_RING_Y_OFFSET := 0.025
const UNARMED_HITBOX_EXTENTS := Vector3(0.22, 0.22, 0.32)
const UNARMED_HITBOX_OFFSET := Vector3(0.0, 0.0, -0.22)
const GRAB_HITBOX_EXTENTS := Vector3(0.70, 0.95, 1.10)
const GRAB_HITBOX_OFFSET := Vector3(-0.35, 0.05, -0.68)
const GRAB_FACING_ARC_DEG := 100.0

static var _weapon_actor_scene: PackedScene = null
static var _weapon_actor_scene_loaded: bool = false

var fighter_id: String = "nastysean"
var active_form_id: String = ""
var is_ai: bool = false
var opponent: FighterActor = null
var bounds_radius: float = 8.6
var bounds_rect: Vector2 = Vector2.ZERO
var canopy_ceiling_zone: Dictionary = {}
var match_active: bool = false

var fighter_data: FighterData = null
var extra_modifiers: Array[StatModifier] = []
var sim: FighterSimulation = FighterSimulation.new()

# Mirror sincronizzati da sim per retrocompatibilità / HUD / test
var hp: float = MAX_HP
var sp: float = 0.0
var jp: float = 0.0
var fp: float = 0.0
var final_bar_enabled: bool = false
var combo_hits: int = 0
var last_hit_combo_scaling: float = 1.0
var last_hit_classification: String = ""

var atk_stat: float = 4.0
var def_stat: float = 4.0
var speed: float = 6.6
var base_sub_cooldown: float = SUB_COOLDOWN
var base_dash_cooldown: float = 0.58
var jump_velocity: float = 10.4

var moveset: Dictionary = {}
var idle_style: String = "boxer"
var active_statuses: Dictionary = {}
var weapon_actor: WeaponActor = null
var is_disarmed: bool = false
var ai_difficulty: String = "normal"
var player_slot: int = 1
var is_mirror_match: bool = false
var control_scheme: String = "p1_default"
var input_channel: PlayerInputChannel = null

# Training Room (v1.6 / Free Training Suite)
var training_mode: bool = false
var training_dummy_mode: String = "cpu"  # stand | block | guard_after_first | counter | record_playback | cpu
var training_auto_regen: bool = false:
	set(val):
		training_auto_regen = val
		training_regen_hp = val
		training_regen_sp = val
		training_regen_jp = val
		training_regen_sub = val
var training_regen_hp: bool = true
var training_regen_sp: bool = true
var training_regen_jp: bool = true
var training_regen_sub: bool = true
var training_input_suspended: bool = false
var training_recording_input: bool = false
var training_remote_channel: PlayerInputChannel = null
var training_recorder: TrainingDummyRecorder = null
var training_reversal_mode: String = "continuous"  # continuous | wakeup | guard_recovery | hit_recovery
var match_replay_recording: bool = false
var match_replay_playback: bool = false
var _replay_frame_move_x: float = 0.0
var _replay_frame_move_z: float = 0.0
var _replay_frame_rel_dir: int = MatchReplayRecorder.REL_NEUTRAL
var _replay_frame_buttons: int = MatchReplayRecorder.BTN_NONE
var _replay_in_move_x: float = 0.0
var _replay_in_move_z: float = 0.0
var _replay_in_rel_dir: int = MatchReplayRecorder.REL_NEUTRAL
var _replay_in_buttons: int = MatchReplayRecorder.BTN_NONE
var _replay_in_active: bool = false

var _rig_mount: Node3D
var _grab_socket: Node3D
var _rig: Node3D
var _built_fighter_id: String = ""
var _built_form_id: String = ""
var _rig_dirty: bool = false
var _hurtbox: Area3D
var _body_col: CollisionShape3D = null
var _hurtbox_col: CollisionShape3D = null
var _weapon_hitbox: Area3D
var _standard_sockets: Dictionary = {}
var _custom_weapon_override_id: String = ""
var _weapon_prev_attack_active: bool = false
var _weapon_prev_attacking_state: bool = false
var _pickup_e_was_down: bool = false
var _chord_light_frames: int = 0
var _chord_heavy_frames: int = 0
var _chord_light_dir: String = InputManager.DIR_NEUTRAL
var _chord_consumed_heavy: bool = false
var _forms_list: Array[Dictionary] = []
var _form_index: int = 0

var _state: String = "idle"
var _anim_override: String = ""
var _active_move: Dictionary = {}
var _grabbed_victim: FighterActor = null
var _grabbed_by: FighterActor = null
var _last_relative_dir: String = "neutral"
var _is_blocking: bool = false
var _hit_flash: float = 0.0
var _block_recoil: float = 0.0
var _block_recoil_decay: float = 6.0
var _hit_intensity: float = 1.0
var _hit_airborne: bool = false
var _anim_time: float = 0.0
var _stride_phase: float = 0.0
var _clash_cooldown: float = 0.0
var _hitstop_timer: float = 0.0
var _hitstop_duration: float = 0.0
var _hitstop_is_defender: bool = false
var _hitstop_shake_amp: float = 0.0
var _hitstop_shake_elapsed: float = 0.0
var _guard_recoil: float = 0.0
var _guard_recoil_decay: float = 6.0
var _hit_reaction_meta: Dictionary = {
	"airborne": false,
	"hits_low": false,
	"impact_side": 0.0,
	"strength": "light",
	"stun_duration": 0.28,
}
var _ai: FighterUtilityAI = FighterUtilityAI.new()
var _ai_action: String = "approach"
var _ai_combo_queue: Array[String] = []
var _ground_ring: MeshInstance3D = null
var _ground_ring_mat: StandardMaterial3D = null
var _damage_mult: float = 1.0
var _combo_damage_accum: float = 0.0
var _last_emitted_state: FighterSimulation.State = FighterSimulation.State.IDLE_MOVE
var _pending_record_buttons: int = 0
var _guard_after_first_armed: bool = false
var _guard_after_first_idle_timer: float = 0.0
var _counter_pending: bool = false
var _counter_delay: float = 0.0
var _training_idle_regen_timer: float = 0.0
var _debug_boxes_visible: bool = false
var _debug_hurtbox_mesh: MeshInstance3D = null
var _debug_hitbox_mesh: MeshInstance3D = null


func set_ai_difficulty(diff: String) -> void:
	ai_difficulty = diff if FighterUtilityAI.DIFFICULTY_PROFILES.has(diff) else "normal"


func configure_control(slot: int, scheme: String) -> void:
	player_slot = clampi(slot, 1, 2)
	control_scheme = scheme
	is_ai = (scheme == "cpu")
	if is_ai:
		input_channel = null
	elif has_node("/root/InputManager"):
		input_channel = get_node("/root/InputManager").configure_channel_for_scheme(player_slot, scheme)
	else:
		input_channel = PlayerInputChannel.new()
		input_channel.configure_from_scheme(player_slot, scheme)
	_update_ground_ring_visual()
	_apply_slot_and_mirror_visuals()


func set_match_identity(slot: int, mirror_match: bool) -> void:
	player_slot = clampi(slot, 1, 2)
	is_mirror_match = mirror_match
	_update_ground_ring_visual()
	_apply_slot_and_mirror_visuals()


func get_ground_ring() -> MeshInstance3D:
	return _ground_ring


func configure_arena_geometry(rect: Vector2, ceiling_zone: Dictionary) -> void:
	bounds_rect = rect
	canopy_ceiling_zone = ceiling_zone
	if weapon_actor != null and is_instance_valid(weapon_actor):
		weapon_actor.bounds_rect = rect
		weapon_actor.bounds_radius = bounds_radius


func _apply_collision_layers() -> void:
	collision_layer = CollisionLayers.ENEMY_BODY if is_ai else CollisionLayers.PLAYER_BODY
	collision_mask = CollisionLayers.ENEMY_BODY_MASK if is_ai else CollisionLayers.PLAYER_BODY_MASK
	if _hurtbox != null and is_instance_valid(_hurtbox):
		_hurtbox.collision_layer = CollisionLayers.ENEMY_HURTBOX if is_ai else CollisionLayers.PLAYER_HURTBOX
		_hurtbox.collision_mask = CollisionLayers.PLAYER_HITBOX if is_ai else CollisionLayers.ENEMY_HITBOX


func _sync_mirrors() -> void:
	hp = sim.hp
	sp = sim.sp
	jp = sim.jp
	fp = sim.fp
	final_bar_enabled = sim.final_bar_enabled
	combo_hits = sim.combo_hits_dealt
	_is_blocking = (sim.state == FighterSimulation.State.BLOCKING)
	match sim.state:
		FighterSimulation.State.KO:
			_state = "ko"
		FighterSimulation.State.VICTORY:
			_state = "victory"
		FighterSimulation.State.ATTACKING:
			_state = "attack"
		FighterSimulation.State.DASH, FighterSimulation.State.SUBSTITUTION:
			_state = "dash"
		FighterSimulation.State.BLOCKING:
			_state = "block"
		FighterSimulation.State.GUARD_BROKEN:
			_state = "guard_broken"
		FighterSimulation.State.HITSTUN, FighterSimulation.State.AIRBORNE_JUGGLED:
			_state = "hit"
		FighterSimulation.State.GRABBED:
			_state = "grabbed"
		FighterSimulation.State.GROUNDED_WAKEUP:
			_state = "wakeup" if sim.is_wakeup_phase else "grounded"
		_:
			_state = "idle"
	if sim.state != _last_emitted_state:
		_last_emitted_state = sim.state
		combat_state_changed.emit(FighterSimulation.state_to_string(sim.state))


func setup(
	f_id: String,
	initial_form_id: String,
	ai_controlled: bool,
	arena_bounds: float,
	slot: int = -1,
	mirror_match: bool = false
) -> void:
	fighter_id = f_id
	is_ai = ai_controlled
	bounds_radius = arena_bounds
	if slot >= 1:
		player_slot = clampi(slot, 1, 2)
	else:
		player_slot = 2 if ai_controlled else 1
	is_mirror_match = mirror_match
	_apply_collision_layers()
	_update_ground_ring_visual()

	fighter_data = CombatDatabase.get_fighter_data(fighter_id)
	_apply_body_and_hurtbox_dimensions()
	sim.configure(fighter_data, extra_modifiers)

	var prof := GameDatabase.get_fighter_profile(fighter_id)
	if fighter_data != null:
		atk_stat = float(fighter_data.atk_stat)
		def_stat = float(fighter_data.def_stat)
		speed = fighter_data.base_move_speed * sim.effective_modifier.move_speed_mult
		jump_velocity = fighter_data.jump_velocity
		base_sub_cooldown = fighter_data.base_sub_cooldown
		base_dash_cooldown = fighter_data.base_dash_cooldown
	else:
		var stats: Dictionary = prof.get("stats", {"atk": 4, "def": 4, "st": 4})
		atk_stat = float(stats.get("atk", 4))
		def_stat = float(stats.get("def", 4))
		speed = (5.4 + float(stats.get("st", 4)) * 0.44) * sim.effective_modifier.move_speed_mult
		jump_velocity = 10.4
		base_sub_cooldown = SUB_COOLDOWN
		base_dash_cooldown = 0.58

	_forms_list.clear()
	_forms_list.append({"id": "", "name": "BASE"})
	var alt: Array = prof.get("alternate_forms", [])
	for f in alt:
		_forms_list.append({"id": str(f.get("id", "")), "name": str(f.get("tag", f.get("name", "ALT")))})

	_form_index = 0
	for i in range(_forms_list.size()):
		if str(_forms_list[i]["id"]) == initial_form_id:
			_form_index = i
			break
	active_form_id = str(_forms_list[_form_index]["id"])
	_damage_mult = 1.0 if active_form_id.is_empty() else 1.15
	_refresh_moveset()
	_custom_weapon_override_id = ""
	_get_weapon_actor_scene()
	var data_w_id: String = fighter_data.weapon_id if fighter_data != null else ""
	for form_entry: Dictionary in _forms_list:
		var fid: String = str(form_entry.get("id", ""))
		CharacterModelBuilder.prewarm_character(fighter_id, fid)
		var form_w_id: String = WeaponActor.get_default_weapon_for_fighter(fighter_id, fid, data_w_id)
		if not form_w_id.is_empty():
			WeaponActor.prewarm_weapon(form_w_id)
	_rebuild_rig()
	_setup_default_weapon()
	sim.reset_round()
	_sync_mirrors()
	form_changed.emit(get_form_label())


func apply_stat_modifier(mod: StatModifier) -> void:
	if mod == null:
		return
	extra_modifiers.append(mod)
	sim.configure(fighter_data, extra_modifiers)
	var base_spd := fighter_data.base_move_speed if fighter_data != null else 6.6
	speed = base_spd * sim.effective_modifier.move_speed_mult


func clear_extra_modifiers() -> void:
	extra_modifiers.clear()
	sim.configure(fighter_data, extra_modifiers)
	var base_spd := fighter_data.base_move_speed if fighter_data != null else 6.6
	speed = base_spd * sim.effective_modifier.move_speed_mult


func get_effective_stat_modifier() -> StatModifier:
	return sim.effective_modifier


func _refresh_moveset() -> void:
	moveset = CombatDatabase.get_moveset(fighter_id, active_form_id)
	idle_style = str(moveset.get("idle_style", "boxer"))


func _ready() -> void:
	add_to_group("fighters")
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	up_direction = Vector3.UP
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25
	floor_stop_on_slope = true
	floor_block_on_wall = true
	safe_margin = 0.002

	var col := CollisionShape3D.new()
	col.name = "BodyCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.72
	col.shape = cap
	col.position = Vector3(0.0, 0.86, 0.0)
	add_child(col)
	_body_col = col

	_hurtbox = Area3D.new()
	_hurtbox.name = "Hurtbox"
	_hurtbox.monitoring = false
	_hurtbox.monitorable = true
	var hb_col := CollisionShape3D.new()
	hb_col.name = "HurtboxShape"
	var hb_cap := CapsuleShape3D.new()
	hb_cap.radius = 0.44
	hb_cap.height = 1.76
	hb_col.shape = hb_cap
	hb_col.position = Vector3(0.0, 0.88, 0.0)
	_hurtbox.add_child(hb_col)
	_hurtbox_col = hb_col
	add_child(_hurtbox)
	_apply_collision_layers()

	_rig_mount = Node3D.new()
	_rig_mount.name = "RigMount"
	add_child(_rig_mount)

	_grab_socket = Node3D.new()
	_grab_socket.name = "GrabSocket"
	_grab_socket.position = Vector3(0.0, 0.0, -1.05)
	_rig_mount.add_child(_grab_socket)

	_ensure_ground_ring()
	_update_ground_ring_visual()


func _ensure_ground_ring() -> void:
	if _ground_ring != null and is_instance_valid(_ground_ring):
		return
	_ground_ring = MeshInstance3D.new()
	_ground_ring.name = "GroundSlotRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.48
	torus.outer_radius = 0.56
	torus.rings = 32
	torus.ring_segments = 12
	_ground_ring.mesh = torus
	_ground_ring.scale = Vector3(1.0, 0.12, 1.0)
	_ground_ring.position = Vector3(0.0, GROUND_RING_Y_OFFSET, 0.0)
	_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_ring_mat = StandardMaterial3D.new()
	_ground_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ground_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ground_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ground_ring_mat.no_depth_test = false
	_ground_ring.material_override = _ground_ring_mat
	add_child(_ground_ring)


func _update_ground_ring_visual() -> void:
	if _ground_ring == null or not is_instance_valid(_ground_ring):
		return
	var base_col: Color = P1_RING_COLOR if player_slot == 1 else P2_RING_COLOR
	if _ground_ring_mat != null:
		_ground_ring_mat.albedo_color = Color(base_col.r * 1.2, base_col.g * 1.2, base_col.b * 1.2, 0.84)
	_ground_ring.set_meta("slot_color", base_col)
	_ground_ring.set_meta("player_slot", player_slot)


func _sync_ground_ring_height() -> void:
	if _ground_ring != null and is_instance_valid(_ground_ring):
		_ground_ring.position.y = GROUND_RING_Y_OFFSET - maxf(0.0, global_position.y)


func _apply_slot_and_mirror_visuals() -> void:
	if _rig == null or not is_instance_valid(_rig):
		return
	CharacterModelBuilder.apply_slot_identity_visuals(_rig, player_slot, is_mirror_match)


func _exit_tree() -> void:
	if weapon_actor != null and is_instance_valid(weapon_actor):
		var wa: WeaponActor = weapon_actor
		weapon_actor = null
		if wa.get_parent() != null and not is_ancestor_of(wa):
			wa.get_parent().remove_child(wa)
		if not wa.is_queued_for_deletion():
			wa.queue_free()


func _rebuild_rig() -> void:
	if _rig_mount == null:
		return
	var saved_weapon: WeaponActor = null
	if weapon_actor != null and is_instance_valid(weapon_actor) and weapon_actor.is_equipped():
		saved_weapon = weapon_actor
		if saved_weapon.get_parent() != null and _rig_mount.is_ancestor_of(saved_weapon):
			saved_weapon.get_parent().remove_child(saved_weapon)
	for c in _rig_mount.get_children():
		if c == _grab_socket:
			continue
		c.queue_free()
	_weapon_hitbox = null
	_rig = CharacterModelBuilder.build_character(fighter_id, active_form_id)
	_rig_mount.add_child(_rig)
	_built_fighter_id = fighter_id
	_built_form_id = active_form_id
	_rig_dirty = false
	_apply_slot_and_mirror_visuals()
	_update_ground_ring_visual()
	_ensure_standard_sockets()
	_weapon_hitbox = CharacterModelBuilder.attach_weapon_hitbox(_rig, is_ai, _get_active_weapon_hitbox_spec())
	if saved_weapon != null and is_instance_valid(saved_weapon):
		var target_sock_name: String = (
			saved_weapon.holster_socket if saved_weapon.draw_mode == "draw_on_attack" else saved_weapon.grip_socket
		)
		var sock_node: Node3D = _resolve_socket_node(target_sock_name)
		if sock_node != null:
			saved_weapon.attach_to_socket(sock_node, target_sock_name)
	_restore_base_weapon_hitbox()
	_refresh_debug_boxes()


func _can_reuse_rig() -> bool:
	return (
		_rig != null
		and is_instance_valid(_rig)
		and not _rig.is_queued_for_deletion()
		and _rig.get_parent() == _rig_mount
		and not _rig_dirty
		and _built_fighter_id == fighter_id
		and _built_form_id == active_form_id
	)


func _reset_rig_in_place() -> void:
	if _rig == null or not is_instance_valid(_rig):
		return
	_rig.transform = Transform3D.IDENTITY
	_rig.visible = true
	CharacterModelBuilder.set_hit_flash(_rig, 0.0)
	CharacterModelBuilder.animate_rig(_rig, "idle", 0.0, idle_style, 0.0, 1.0)
	if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox):
		_weapon_hitbox.monitoring = false
	_restore_base_weapon_hitbox()
	_refresh_debug_boxes()


func _resolve_socket_node(sock_name: String) -> Node3D:
	var sock_var: Variant = _standard_sockets.get(sock_name, null)
	if sock_var is Node3D and is_instance_valid(sock_var as Node3D):
		return sock_var as Node3D
	var hand_var: Variant = _standard_sockets.get("Socket_Hand_R", null)
	if hand_var is Node3D and is_instance_valid(hand_var as Node3D):
		return hand_var as Node3D
	return _rig_mount


func _ensure_standard_sockets() -> void:
	_standard_sockets.clear()
	if _rig_mount == null:
		return
	var fallback_offsets: Dictionary = {
		"Socket_Hand_R": Vector3(0.42, 1.12, -0.35),
		"Socket_Hand_L": Vector3(-0.42, 1.12, -0.35),
		"Socket_Back": Vector3(0.0, 1.28, 0.24),
		"Socket_Hip_R": Vector3(0.28, 0.94, 0.08),
		"Socket_Hip_L": Vector3(-0.28, 0.94, 0.08),
	}
	_standard_sockets.merge(CharacterModelBuilder.ensure_standard_sockets(_rig, _rig_mount, fallback_offsets), true)


func _setup_default_weapon() -> void:
	var target_w_id: String = _custom_weapon_override_id
	if target_w_id.is_empty():
		var data_w_id: String = fighter_data.weapon_id if fighter_data != null else ""
		target_w_id = WeaponActor.get_default_weapon_for_fighter(fighter_id, active_form_id, data_w_id)
	if target_w_id.is_empty():
		_free_weapon_actor()
		return
	equip_weapon(target_w_id)


func _apply_body_and_hurtbox_dimensions() -> void:
	var br: float = fighter_data.body_radius if fighter_data != null else 0.38
	var bh: float = fighter_data.body_height if fighter_data != null else 1.72
	var hr: float = fighter_data.hurtbox_radius if fighter_data != null else 0.44
	var hh: float = fighter_data.hurtbox_height if fighter_data != null else 1.76
	br = maxf(0.15, br)
	bh = maxf(br * 2.0 + 0.05, bh)
	hr = maxf(0.15, hr)
	hh = maxf(hr * 2.0 + 0.05, hh)
	if _body_col != null and is_instance_valid(_body_col):
		var cap := _body_col.shape as CapsuleShape3D
		if cap == null:
			cap = CapsuleShape3D.new()
			_body_col.shape = cap
		cap.radius = br
		cap.height = bh
		_body_col.position = Vector3(0.0, bh * 0.5, 0.0)
	if _hurtbox_col != null and is_instance_valid(_hurtbox_col):
		var hb_cap := _hurtbox_col.shape as CapsuleShape3D
		if hb_cap == null:
			hb_cap = CapsuleShape3D.new()
			_hurtbox_col.shape = hb_cap
		hb_cap.radius = hr
		hb_cap.height = hh
		_hurtbox_col.position = Vector3(0.0, hh * 0.5, 0.0)
	_refresh_debug_boxes()


func _get_active_weapon_hitbox_spec() -> Dictionary:
	if weapon_actor != null and is_instance_valid(weapon_actor) and weapon_actor.is_equipped():
		return weapon_actor.get_spec()
	if is_disarmed:
		return {
			"hitbox_shape": "box",
			"hitbox_extents": UNARMED_HITBOX_EXTENTS,
			"hitbox_offset": UNARMED_HITBOX_OFFSET,
		}
	var target_w_id: String = _custom_weapon_override_id
	if target_w_id.is_empty():
		var data_w_id: String = fighter_data.weapon_id if fighter_data != null else ""
		target_w_id = WeaponActor.get_default_weapon_for_fighter(fighter_id, active_form_id, data_w_id)
	if not target_w_id.is_empty():
		var spec: Dictionary = WeaponActor.get_weapon_spec(target_w_id)
		if not spec.is_empty():
			return spec
	return {
		"hitbox_shape": "box",
		"hitbox_extents": UNARMED_HITBOX_EXTENTS,
		"hitbox_offset": UNARMED_HITBOX_OFFSET,
	}


func _restore_base_weapon_hitbox() -> void:
	if _weapon_hitbox == null or not is_instance_valid(_weapon_hitbox):
		return
	CharacterModelBuilder.apply_weapon_hitbox_spec(_weapon_hitbox, _get_active_weapon_hitbox_spec())
	_refresh_debug_boxes()


func _apply_move_hitbox_override(md: MoveData) -> void:
	if _weapon_hitbox == null or not is_instance_valid(_weapon_hitbox):
		return
	if md != null and md.hitbox_extents.length_squared() > 0.0001:
		CharacterModelBuilder.configure_hitbox_shape(_weapon_hitbox, "box", md.hitbox_extents, md.hitbox_offset)
		_refresh_debug_boxes()
	else:
		_restore_base_weapon_hitbox()


func _free_weapon_actor() -> void:
	if weapon_actor != null and is_instance_valid(weapon_actor):
		var old_wa: WeaponActor = weapon_actor
		weapon_actor = null
		old_wa.cleanup_dropped_body()
		if old_wa.get_parent() != null:
			old_wa.get_parent().remove_child(old_wa)
		if not old_wa.is_queued_for_deletion():
			old_wa.queue_free()
	is_disarmed = false
	_weapon_prev_attack_active = false
	_weapon_prev_attacking_state = false
	_restore_base_weapon_hitbox()


static func _get_weapon_actor_scene() -> PackedScene:
	if not _weapon_actor_scene_loaded:
		_weapon_actor_scene_loaded = true
		if ResourceLoader.exists(WEAPON_ACTOR_SCENE_PATH):
			_weapon_actor_scene = load(WEAPON_ACTOR_SCENE_PATH) as PackedScene
	return _weapon_actor_scene


func equip_weapon(w_id: String) -> WeaponActor:
	if w_id.is_empty():
		_custom_weapon_override_id = ""
		_free_weapon_actor()
		return null
	_custom_weapon_override_id = w_id
	_free_weapon_actor()
	if _standard_sockets.is_empty():
		_ensure_standard_sockets()
	var inst: WeaponActor = null
	var packed: PackedScene = _get_weapon_actor_scene()
	if packed != null:
		var node: Node = packed.instantiate()
		if node is WeaponActor:
			inst = node as WeaponActor
		elif node != null:
			node.queue_free()
	if inst == null:
		inst = WeaponActor.new()
	inst.setup(w_id, self, bounds_radius, bounds_rect)
	weapon_actor = inst
	is_disarmed = false
	_weapon_prev_attack_active = false
	_weapon_prev_attacking_state = false
	var target_sock_name: String = inst.holster_socket if inst.draw_mode == "draw_on_attack" else inst.grip_socket
	var sock_node: Node3D = _resolve_socket_node(target_sock_name)
	if sock_node != null:
		inst.attach_to_socket(sock_node, target_sock_name)
	elif _rig_mount != null:
		_rig_mount.add_child(inst)
	_restore_base_weapon_hitbox()
	return inst


func drop_weapon(reason: String = "guard_break") -> Node3D:
	if weapon_actor == null or not is_instance_valid(weapon_actor):
		return null
	if not weapon_actor.is_equipped():
		return weapon_actor.get_dropped_body()
	var world_parent: Node3D = get_parent() as Node3D
	if world_parent == null:
		world_parent = self
	var drop_tf: Transform3D = Transform3D.IDENTITY
	if weapon_actor.is_inside_tree():
		drop_tf = weapon_actor.global_transform
	elif is_inside_tree():
		drop_tf = global_transform
		drop_tf.origin += Vector3(0.0, 1.05, 0.0)
	if drop_tf.origin.y < 0.65:
		drop_tf.origin.y = 0.85
	var impulse: Vector3 = Vector3(randf_range(-2.2, 2.2), 3.6, randf_range(-2.2, 2.2))
	if reason == "ko":
		impulse = Vector3(randf_range(-2.8, 2.8), 4.4, randf_range(-2.8, 2.8))
	var dropped_body: RigidBody3D = weapon_actor.drop_to_arena(world_parent, drop_tf, impulse)
	is_disarmed = true
	_weapon_prev_attack_active = false
	_weapon_prev_attacking_state = false
	_restore_base_weapon_hitbox()
	if dropped_body != null:
		weapon_dropped.emit(self, dropped_body)
	return dropped_body


func try_pickup_weapon(force: bool = false) -> bool:
	if weapon_actor == null or not is_instance_valid(weapon_actor):
		return false
	if not weapon_actor.is_dropped():
		return false
	if not force and not weapon_actor.can_be_picked_up_by(self):
		return false
	var target_sock_name: String = (
		weapon_actor.holster_socket if weapon_actor.draw_mode == "draw_on_attack" else weapon_actor.grip_socket
	)
	var sock_node: Node3D = _resolve_socket_node(target_sock_name)
	if sock_node == null:
		return false
	var ok: bool = weapon_actor.pickup_by(sock_node, target_sock_name)
	if ok:
		is_disarmed = false
		_weapon_prev_attack_active = false
		_weapon_prev_attacking_state = false
		_restore_base_weapon_hitbox()
	return ok


func force_guard_break() -> void:
	_enter_guard_broken()


func get_standard_sockets() -> Dictionary:
	return _standard_sockets


func get_weapon_debug_state() -> Dictionary:
	if weapon_actor == null or not is_instance_valid(weapon_actor):
		return {
			"has_weapon": false,
			"is_disarmed": is_disarmed,
			"weapon_id": "",
			"state": "NONE",
			"active_socket": "",
		}
	var dbg: Dictionary = weapon_actor.get_debug_state()
	dbg["has_weapon"] = true
	dbg["is_disarmed"] = is_disarmed
	return dbg


func set_training_dummy_mode(mode: String) -> void:
	var norm: String = mode.to_lower()
	if not ["stand", "block", "guard_after_first", "counter", "record_playback", "cpu"].has(norm):
		norm = "cpu"
	training_dummy_mode = norm
	_ai_combo_queue.clear()
	_counter_pending = false
	_counter_delay = 0.0
	_guard_after_first_armed = false
	_guard_after_first_idle_timer = 0.0
	if norm != "block" and sim.state == FighterSimulation.State.BLOCKING:
		sim.state = FighterSimulation.State.IDLE_MOVE
		_anim_override = ""
		_sync_mirrors()


func set_training_resource_refills(hp_on: bool, sp_on: bool, jp_on: bool, sub_on: bool) -> void:
	training_regen_hp = hp_on
	training_regen_sp = sp_on
	training_regen_jp = jp_on
	training_regen_sub = sub_on


func set_debug_boxes_visible(enabled: bool) -> void:
	_debug_boxes_visible = enabled
	_refresh_debug_boxes()


func _make_debug_box_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	return mat


func _get_hitbox_collision_shape() -> CollisionShape3D:
	if _weapon_hitbox == null or not is_instance_valid(_weapon_hitbox):
		return null
	var cs := _weapon_hitbox.get_node_or_null("WeaponHitboxShape") as CollisionShape3D
	if cs != null:
		return cs
	for child in _weapon_hitbox.get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
	return null


func _refresh_debug_boxes() -> void:
	if _hurtbox != null and is_instance_valid(_hurtbox):
		var hr: float = 0.44
		var hh: float = 1.76
		var hpos: Vector3 = Vector3(0.0, 0.88, 0.0)
		if _hurtbox_col != null and is_instance_valid(_hurtbox_col):
			hpos = _hurtbox_col.position
			var hcap := _hurtbox_col.shape as CapsuleShape3D
			if hcap != null:
				hr = hcap.radius
				hh = hcap.height
		if _debug_hurtbox_mesh == null or not is_instance_valid(_debug_hurtbox_mesh):
			_debug_hurtbox_mesh = MeshInstance3D.new()
			_debug_hurtbox_mesh.name = "DebugHurtboxMesh"
			_debug_hurtbox_mesh.mesh = CapsuleMesh.new()
			_debug_hurtbox_mesh.material_override = _make_debug_box_mat(Color(0.20, 0.95, 0.48, 0.24))
			_debug_hurtbox_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hurtbox.add_child(_debug_hurtbox_mesh)
		var cm := _debug_hurtbox_mesh.mesh as CapsuleMesh
		if cm == null:
			cm = CapsuleMesh.new()
			_debug_hurtbox_mesh.mesh = cm
		cm.radius = hr + 0.02
		cm.height = hh + 0.02
		_debug_hurtbox_mesh.position = hpos
		_debug_hurtbox_mesh.visible = _debug_boxes_visible

	var hb_parent: Node3D = (
		_weapon_hitbox if (_weapon_hitbox != null and is_instance_valid(_weapon_hitbox)) else _rig_mount
	)
	if hb_parent != null and is_instance_valid(hb_parent):
		if (
			_debug_hitbox_mesh != null
			and is_instance_valid(_debug_hitbox_mesh)
			and _debug_hitbox_mesh.get_parent() != hb_parent
		):
			_debug_hitbox_mesh.queue_free()
			_debug_hitbox_mesh = null
		if _debug_hitbox_mesh == null or not is_instance_valid(_debug_hitbox_mesh):
			_debug_hitbox_mesh = MeshInstance3D.new()
			_debug_hitbox_mesh.name = "DebugHitboxMesh"
			_debug_hitbox_mesh.material_override = _make_debug_box_mat(Color(1.0, 0.24, 0.30, 0.32))
			_debug_hitbox_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hb_parent.add_child(_debug_hitbox_mesh)
		var hb_cs: CollisionShape3D = _get_hitbox_collision_shape()
		if hb_cs != null and hb_cs.shape != null:
			if hb_cs.shape is CapsuleShape3D:
				var cshape := hb_cs.shape as CapsuleShape3D
				var dcm := _debug_hitbox_mesh.mesh as CapsuleMesh
				if dcm == null:
					dcm = CapsuleMesh.new()
					_debug_hitbox_mesh.mesh = dcm
				dcm.radius = cshape.radius
				dcm.height = cshape.height
			elif hb_cs.shape is BoxShape3D:
				var bshape := hb_cs.shape as BoxShape3D
				var dbm := _debug_hitbox_mesh.mesh as BoxMesh
				if dbm == null:
					dbm = BoxMesh.new()
					_debug_hitbox_mesh.mesh = dbm
				dbm.size = bshape.size
			_debug_hitbox_mesh.position = hb_cs.position
			_debug_hitbox_mesh.rotation = hb_cs.rotation
		else:
			if not (_debug_hitbox_mesh.mesh is BoxMesh):
				var fallback_bm := BoxMesh.new()
				fallback_bm.size = UNARMED_HITBOX_EXTENTS
				_debug_hitbox_mesh.mesh = fallback_bm
			_debug_hitbox_mesh.position = (
				Vector3(0.0, 1.15, -0.75) if hb_parent == _rig_mount else UNARMED_HITBOX_OFFSET
			)
			_debug_hitbox_mesh.rotation = Vector3.ZERO
		_debug_hitbox_mesh.scale = Vector3.ONE
		_debug_hitbox_mesh.visible = _debug_boxes_visible
		if _debug_boxes_visible:
			var is_active := (
				sim.in_active_window
				or (_weapon_hitbox != null and is_instance_valid(_weapon_hitbox) and _weapon_hitbox.monitoring)
			)
			var mat := _debug_hitbox_mesh.material_override as StandardMaterial3D
			if mat:
				mat.albedo_color = Color(1.0, 0.16, 0.22, 0.62) if is_active else Color(1.0, 0.35, 0.25, 0.20)


func get_form_label() -> String:
	if _form_index >= 0 and _form_index < _forms_list.size():
		return str(_forms_list[_form_index]["name"])
	return "BASE"


func get_weapon_tip_pos() -> Vector3:
	if weapon_actor != null and is_instance_valid(weapon_actor) and weapon_actor.is_equipped():
		var seg: Dictionary = weapon_actor.get_reach_segment_world()
		if bool(seg.get("valid", false)):
			var w_tip: Vector3 = seg.get("tip", Vector3.ZERO) as Vector3
			var w_rel: Vector3 = w_tip - global_position
			if w_rel.length_squared() < 6.5 and w_rel.y > 0.35 and w_rel.y < 2.4:
				return w_tip
	if _rig and _rig.has_meta("weapon_tip"):
		var tip := CharacterModelBuilder.get_weapon_tip_global(_rig)
		var rel := tip - global_position
		if rel.length_squared() < 5.0 and rel.y > 0.5 and rel.y < 2.2:
			return tip
	return global_position + Vector3(0, 1.18, 0)


func get_active_status_list() -> Array[String]:
	var out: Array[String] = []
	for k in active_statuses.keys():
		out.append(str(k))
	return out


func get_current_move() -> Dictionary:
	return _active_move


func get_last_combo_seq() -> Array[String]:
	return sim.combo_seq.duplicate()


func get_relative_dir() -> String:
	return _last_relative_dir


func get_relative_dir_symbol() -> String:
	match _last_relative_dir:
		InputManager.DIR_UP:
			return "↑"
		InputManager.DIR_DOWN:
			return "↓"
		_:
			return "N"


func get_hurtbox() -> Area3D:
	return _hurtbox


func get_weapon_hitbox() -> Area3D:
	return _weapon_hitbox


func get_grab_socket() -> Node3D:
	return _grab_socket


func get_state_name() -> String:
	return FighterSimulation.state_to_string(sim.state)


func add_sp(amount: float) -> void:
	if sim.add_sp(amount) > 0.0:
		sp = sim.sp
		sp_changed.emit(sim.sp, sim.max_sp)


func add_jp(amount: float) -> void:
	if sim.add_jp(amount) > 0.0:
		jp = sim.jp
		jp_changed.emit(sim.jp, sim.max_jp)


func add_fp(amount: float) -> void:
	if sim.add_fp(amount) > 0.0:
		fp = sim.fp
		fp_changed.emit(sim.fp, sim.max_fp)


func reset_for_round(spawn_pos: Vector3) -> void:
	_release_grab()
	if _grabbed_by != null and is_instance_valid(_grabbed_by):
		_grabbed_by._release_grab()
	global_position = spawn_pos
	velocity = Vector3.ZERO
	sim.reset_round()
	_combo_damage_accum = 0.0
	last_hit_combo_scaling = 1.0
	last_hit_classification = ""
	_clash_cooldown = 0.0
	_last_relative_dir = InputManager.DIR_NEUTRAL
	_reset_grab_chord_buffer()
	if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox):
		_weapon_hitbox.monitoring = false
	_restore_base_weapon_hitbox()
	_ai_combo_queue.clear()
	_counter_pending = false
	_counter_delay = 0.0
	_guard_after_first_armed = false
	_guard_after_first_idle_timer = 0.0
	_pending_record_buttons = 0
	_anim_override = ""
	_active_move = {}
	_hit_flash = 0.0
	clear_hitstop()
	_guard_recoil = 0.0
	_guard_recoil_decay = 6.0
	_block_recoil = 0.0
	_block_recoil_decay = 6.0
	_hit_intensity = 1.0
	_hit_airborne = false
	_hit_reaction_meta = {
		"airborne": false,
		"hits_low": false,
		"impact_side": 0.0,
		"strength": "light",
		"stun_duration": 0.28,
	}
	_stride_phase = 0.0
	active_statuses.clear()
	if _can_reuse_rig():
		_reset_rig_in_place()
	else:
		_rebuild_rig()
	if weapon_actor != null and is_instance_valid(weapon_actor) and not weapon_actor.is_equipped():
		try_pickup_weapon(true)
	if weapon_actor != null and is_instance_valid(weapon_actor) and weapon_actor.is_equipped():
		weapon_actor.set_trail_active(false)
		if weapon_actor.draw_mode == "draw_on_attack":
			weapon_actor.set_holstered(true, _standard_sockets)
	is_disarmed = false
	_weapon_prev_attack_active = false
	_weapon_prev_attacking_state = false
	_update_status_visuals()
	_sync_mirrors()
	if _rig_mount != null and opponent != null and is_instance_valid(opponent):
		var to_opp := opponent.global_position - global_position
		to_opp.y = 0.0
		if to_opp.length_squared() > 0.01:
			_rig_mount.rotation.y = atan2(-to_opp.x, -to_opp.z)
	hp_changed.emit(sim.hp, sim.max_hp)
	sp_changed.emit(sim.sp, sim.max_sp)
	jp_changed.emit(sim.jp, sim.max_jp)
	fp_changed.emit(sim.fp, sim.max_fp)
	guard_changed.emit(sim.guard_meter, MAX_GUARD)
	sub_cd_changed.emit(1.0)
	combo_sequence_changed.emit("")
	statuses_changed.emit(get_active_status_list())


func cycle_form() -> void:
	if _forms_list.size() <= 1 or sim.state == FighterSimulation.State.KO:
		return
	_form_index = (_form_index + 1) % _forms_list.size()
	active_form_id = str(_forms_list[_form_index]["id"])
	_damage_mult = 1.0 if active_form_id.is_empty() else 1.15
	_refresh_moveset()
	_rebuild_rig()
	if _custom_weapon_override_id.is_empty():
		_setup_default_weapon()
	AudioManager.play_sfx("occult")
	form_changed.emit(get_form_label())


func set_training_reversal_mode(mode: String) -> void:
	var norm: String = mode.to_lower()
	if not ["continuous", "wakeup", "guard_recovery", "hit_recovery"].has(norm):
		norm = "continuous"
	training_reversal_mode = norm


func _try_trigger_training_reversal(trigger_event: String) -> void:
	if not training_mode or not is_ai or training_recording_input:
		return
	if training_recorder == null or training_reversal_mode != trigger_event:
		return
	training_recorder.start_playback(false)


func capture_training_snapshot() -> Dictionary:
	return {
		"fighter_id": fighter_id,
		"position": global_position,
		"facing_yaw": _rig_mount.rotation.y if (_rig_mount != null and is_instance_valid(_rig_mount)) else 0.0,
		"form_index": _form_index,
		"sim": sim.to_snapshot(),
	}


func apply_training_snapshot(snap: Dictionary) -> void:
	if snap.is_empty():
		return
	var target_form_idx: int = int(snap.get("form_index", _form_index))
	if target_form_idx >= 0 and target_form_idx < _forms_list.size() and target_form_idx != _form_index:
		_form_index = target_form_idx
		active_form_id = str(_forms_list[_form_index]["id"])
		_damage_mult = 1.0 if active_form_id.is_empty() else 1.15
		_refresh_moveset()
		_rebuild_rig()
		if _custom_weapon_override_id.is_empty():
			_setup_default_weapon()
		form_changed.emit(get_form_label())
	var pos_v: Variant = snap.get("position", global_position)
	if pos_v is Vector3:
		global_position = pos_v as Vector3
	velocity = Vector3.ZERO
	if _rig_mount != null and is_instance_valid(_rig_mount):
		_rig_mount.rotation.y = float(snap.get("facing_yaw", _rig_mount.rotation.y))
	var sim_v: Variant = snap.get("sim", {})
	if sim_v is Dictionary and not (sim_v as Dictionary).is_empty():
		sim.apply_snapshot(sim_v as Dictionary, fighter_data)
	sim.state = FighterSimulation.State.IDLE_MOVE
	sim.active_move = null
	sim.in_active_window = false
	sim.state_timer = 0.0
	sim.move_elapsed = 0.0
	sim.move_frame = 0
	sim.grounded_timer = 0.0
	sim.is_wakeup_phase = false
	sim.invuln_timer = 0.0
	sim.juggle_hits = 0
	sim.combo_hits_taken = 0
	sim.combo_hits_dealt = 0
	sim.combo_seq.clear()
	_anim_override = ""
	_active_move = {}
	_restore_base_weapon_hitbox()
	_sync_mirrors()
	hp_changed.emit(sim.hp, sim.max_hp)
	sp_changed.emit(sim.sp, sim.max_sp)
	jp_changed.emit(sim.jp, sim.max_jp)
	fp_changed.emit(sim.fp, sim.max_fp)
	guard_changed.emit(sim.guard_meter, MAX_GUARD)
	var eff_sub: float = sim.get_sub_cooldown(base_sub_cooldown)
	sub_cd_changed.emit(1.0 - (sim.sub_cd / maxf(0.01, eff_sub)))
	combo_sequence_changed.emit("")


func set_victory() -> void:
	_release_grab()
	clear_hitstop()
	_guard_recoil = 0.0
	sim.state = FighterSimulation.State.VICTORY
	sim.state_timer = 99.0
	_anim_override = "victory"
	_sync_mirrors()


func apply_status(status_id: String) -> void:
	if status_id.is_empty() or not CombatDatabase.STATUS_META.has(status_id) or sim.state == FighterSimulation.State.KO:
		return
	var meta: Dictionary = CombatDatabase.STATUS_META[status_id]
	active_statuses[status_id] = {
		"timer": float(meta.get("dur", 3.0)),
		"tick": float(meta.get("tick_int", 0.75)),
	}
	if bool(meta.get("locked", false)):
		sim.state = FighterSimulation.State.HITSTUN
		sim.state_timer = maxf(sim.state_timer, float(meta.get("dur", 1.1)))
		_anim_override = "stun"
	elif bool(meta.get("no_block", false)) and sim.state == FighterSimulation.State.BLOCKING:
		_enter_guard_broken()
	_sync_mirrors()
	_update_status_visuals()
	statuses_changed.emit(get_active_status_list())


func _set_guard_meter(val: float, force_emit: bool = false) -> void:
	var clamped := clampf(val, 0.0, MAX_GUARD)
	if force_emit or not is_equal_approx(sim.guard_meter, clamped):
		sim.guard_meter = clamped
		guard_changed.emit(sim.guard_meter, MAX_GUARD)


func _enter_guard_broken() -> void:
	sim.state = FighterSimulation.State.GUARD_BROKEN
	sim.state_timer = FighterSimulation.GUARD_BREAK_STUN
	_anim_override = "guard_broken"
	_is_blocking = false
	_guard_recoil = 0.0
	_set_guard_meter(0.0, true)
	if weapon_actor != null and is_instance_valid(weapon_actor) and weapon_actor.is_equipped():
		drop_weapon("guard_break")
	_sync_mirrors()
	AudioManager.play_sfx("slam")
	guard_broken.emit(self)


func _enter_grounded_wakeup() -> void:
	_release_grab()
	sim.state = FighterSimulation.State.GROUNDED_WAKEUP
	sim.is_wakeup_phase = false
	sim.grounded_timer = FighterSimulation.WAKEUP_GROUND_TIME
	sim.state_timer = FighterSimulation.WAKEUP_GROUND_TIME + FighterSimulation.WAKEUP_RISE_TIME
	sim.invuln_timer = FighterSimulation.WAKEUP_GROUND_TIME + FighterSimulation.WAKEUP_RISE_TIME
	_anim_override = "grounded"
	_sync_mirrors()


func _start_grab_hold(victim: FighterActor) -> void:
	if victim == null or not is_instance_valid(victim) or victim == self:
		return
	_release_grab()
	_grabbed_victim = victim
	victim._grabbed_by = self
	add_collision_exception_with(victim)
	victim.add_collision_exception_with(self)
	victim.sim.state = FighterSimulation.State.GRABBED
	victim.sim.state_timer = maxf(0.35, sim.move_duration)
	victim._anim_override = "grabbed"
	victim._sync_mirrors()


func _release_grab(apply_post_state: bool = true) -> void:
	if _grabbed_victim != null and is_instance_valid(_grabbed_victim):
		var v := _grabbed_victim
		_grabbed_victim = null
		remove_collision_exception_with(v)
		v.remove_collision_exception_with(self)
		if v._grabbed_by == self:
			v._grabbed_by = null
		if apply_post_state and v.sim.state == FighterSimulation.State.GRABBED:
			v.sim.state = FighterSimulation.State.HITSTUN
			v.sim.state_timer = 0.25
			v._anim_override = "hit"
			v._sync_mirrors()


func _update_status_visuals() -> void:
	if _rig == null:
		return
	if active_statuses.is_empty():
		CharacterModelBuilder.set_status_visual(_rig, Color.BLACK, 0.0)
		return
	var first_key := str(active_statuses.keys()[0])
	var meta: Dictionary = CombatDatabase.STATUS_META.get(first_key, {})
	CharacterModelBuilder.set_status_visual(_rig, meta.get("color", Color.WHITE), 0.75)


func _trigger_ko() -> void:
	if sim.state == FighterSimulation.State.KO:
		return
	_release_grab(false)
	clear_hitstop()
	_guard_recoil = 0.0
	if _grabbed_by != null and is_instance_valid(_grabbed_by):
		_grabbed_by._release_grab(false)
	sim.state = FighterSimulation.State.KO
	sim.state_timer = 99.0
	_anim_override = "ko"
	_sync_mirrors()
	if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox):
		_weapon_hitbox.monitoring = false
	if weapon_actor != null and is_instance_valid(weapon_actor) and weapon_actor.is_equipped():
		drop_weapon("ko")
	else:
		var dropped := CharacterModelBuilder.detach_primary_weapon(_rig)
		if dropped != null:
			_rig_dirty = true
			weapon_dropped.emit(self, dropped)
	AudioManager.play_sfx("fatality")
	knocked_out.emit(self)


func _tick_statuses(delta: float) -> void:
	if active_statuses.is_empty() or sim.state == FighterSimulation.State.KO:
		return
	var changed := false
	for sid in active_statuses.keys():
		var st: Dictionary = active_statuses[sid]
		st["timer"] = float(st["timer"]) - delta
		var meta: Dictionary = CombatDatabase.STATUS_META[sid]
		if meta.has("tick_dmg"):
			st["tick"] = float(st["tick"]) - delta
			if float(st["tick"]) <= 0.0:
				st["tick"] = float(meta.get("tick_int", 0.75))
				var td := float(meta["tick_dmg"])
				sim.hp = maxf(0.0, sim.hp - td)
				hp = sim.hp
				hp_changed.emit(sim.hp, sim.max_hp)
				status_tick_damaged.emit(self, td, str(sid))
				if sim.hp <= 0.0:
					_trigger_ko()
					return
		if float(st["timer"]) <= 0.0:
			active_statuses.erase(sid)
			changed = true
	if changed:
		_update_status_visuals()
		statuses_changed.emit(get_active_status_list())


func trigger_hitstop(duration: float, is_defender: bool = false, shake_amp: float = 0.045) -> void:
	if duration <= 0.0 or sim.state == FighterSimulation.State.KO or sim.state == FighterSimulation.State.VICTORY:
		return
	_hitstop_timer = maxf(_hitstop_timer, duration)
	_hitstop_duration = maxf(_hitstop_duration, _hitstop_timer)
	if is_defender:
		_hitstop_is_defender = true
		_hitstop_shake_amp = maxf(_hitstop_shake_amp, clampf(shake_amp, 0.0, 0.08))
		_hitstop_shake_elapsed = 0.0
		_apply_hitstop_vibration()


func clear_hitstop() -> void:
	_hitstop_timer = 0.0
	_hitstop_duration = 0.0
	_hitstop_is_defender = false
	_hitstop_shake_amp = 0.0
	_hitstop_shake_elapsed = 0.0
	_reset_hitstop_vibration()


func is_in_hitstop() -> bool:
	return _hitstop_timer > 0.0


func get_hit_reaction_meta() -> Dictionary:
	return _hit_reaction_meta.duplicate()


func get_guard_recoil() -> float:
	return _guard_recoil


func _apply_hitstop_vibration() -> void:
	if not _hitstop_is_defender or _rig == null or not is_instance_valid(_rig):
		return
	var u := clampf(1.0 - (_hitstop_timer / maxf(0.001, _hitstop_duration)), 0.0, 1.0)
	var damp := (1.0 - u) * (1.0 - u)
	var reduce_flash: bool = GameState.reduce_flash_enabled
	var eff_amp := _hitstop_shake_amp * (0.35 if reduce_flash else 1.0)
	var freq := 28.0 if reduce_flash else 92.0
	var phase := maxf(0.016, _hitstop_shake_elapsed) * freq
	_rig.position.x = sin(phase) * eff_amp * damp


func _reset_hitstop_vibration() -> void:
	if _rig != null and is_instance_valid(_rig):
		_rig.position.x = 0.0


func _can_accept_attack() -> bool:
	if _hitstop_timer > 0.0:
		return false
	return (
		sim.state == FighterSimulation.State.IDLE_MOVE
		or sim.state == FighterSimulation.State.DASH
		or (sim.state == FighterSimulation.State.ATTACKING and sim.state_timer <= 0.10)
	)


func _resolve_move_by_id(mid: String) -> MoveData:
	if fighter_data != null:
		var mv := fighter_data.get_move_by_id(mid)
		if mv != null:
			return mv
	var mbid: Dictionary = moveset.get("move_by_id", {})
	if mbid.has(mid) and mbid[mid] is MoveData:
		return mbid[mid] as MoveData
	# Fallback legacy non-Beta
	var legacy_map := {
		"m01_light_combo": "1",
		"m02_heavy_combo": "2",
		"m03_launcher": "2",
		"m04_guard_breaker": "2",
		"m05_charged_heavy": "2",
		"m06_low_sweep": "3",
		"m07_advancing_heavy": "4",
		"m08_dash_attack": "1",
		"m09_air_combo": "1",
		"m10_air_slam": "2",
		"m11_special_neutral": "4",
		"m12_special_offensive": "4",
		"m13_special_tactical": "3",
	}
	var btns: Dictionary = moveset.get("buttons", {})
	var key := str(legacy_map.get(mid, "1"))
	var d: Dictionary = btns.get(key, {})
	if mid == "m14_jankie_link":
		d = moveset.get("super", d)
	if d.is_empty():
		return null
	var md := MoveData.from_dict(d)
	md.move_id = mid
	if md.damage < 45.0:
		md.damage *= 10.0
	if mid == "m05_charged_heavy" or mid == "m04_guard_breaker":
		md.breaks_guard = true
	if mid == "m06_low_sweep":
		md.hits_low = true
	if mid == "m14_jankie_link":
		md.is_jankie_link = true
		md.jp_cost = 100.0
	return md


func _process(_delta: float) -> void:
	_sync_ground_ring_height()


func _physics_process(delta: float) -> void:
	if _hitstop_timer > 0.0:
		if sim.state == FighterSimulation.State.KO or sim.state == FighterSimulation.State.VICTORY:
			clear_hitstop()
		else:
			_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
			_hitstop_shake_elapsed += delta
			sim.tick_buffer(delta)
			if _hit_flash > 0.0:
				_hit_flash = maxf(0.0, _hit_flash - delta * 6.5)
				CharacterModelBuilder.set_hit_flash(_rig, _hit_flash)
			_apply_hitstop_vibration()
			if _hitstop_timer <= 0.0:
				clear_hitstop()
				if _can_accept_attack():
					var hs_buf := sim.consume_buffered_input()
					if not hs_buf.is_empty():
						_execute_buffered(hs_buf)
			return

	_anim_time += delta
	if _guard_recoil > 0.0:
		if sim.state == FighterSimulation.State.BLOCKING:
			_guard_recoil = maxf(0.0, _guard_recoil - delta * _guard_recoil_decay)
		else:
			_guard_recoil = 0.0
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 6.5)
		CharacterModelBuilder.set_hit_flash(_rig, _hit_flash)

	if _block_recoil > 0.0:
		_block_recoil = maxf(0.0, _block_recoil - delta * _block_recoil_decay)

	if _clash_cooldown > 0.0:
		_clash_cooldown = maxf(0.0, _clash_cooldown - delta)

	if sim.sub_cd > 0.0:
		sim.sub_cd = maxf(0.0, sim.sub_cd - delta)
		var eff_sub := sim.get_sub_cooldown(base_sub_cooldown)
		sub_cd_changed.emit(1.0 - (sim.sub_cd / maxf(0.01, eff_sub)))

	if sim.dash_cd > 0.0:
		sim.dash_cd = maxf(0.0, sim.dash_cd - delta)
	if sim.invuln_timer > 0.0:
		sim.invuln_timer = maxf(0.0, sim.invuln_timer - delta)

	sim.tick_buffer(delta)

	if sim.combo_reset_timer > 0.0:
		sim.combo_reset_timer -= delta
		if sim.combo_reset_timer <= 0.0:
			sim.combo_hits_dealt = 0
			combo_hits = 0

	if sim.combo_window_timer > 0.0:
		sim.combo_window_timer -= delta
		if sim.combo_window_timer <= 0.0:
			sim.combo_seq.clear()
			combo_sequence_changed.emit("")

	if not is_ai and match_active and not match_replay_playback:
		_tick_grab_chord_buffer()

	# Hold heavy detection (RMB / △ tenuto per Guard Break)
	var active_human_ctrl: bool = (
		not match_replay_playback
		and ((not is_ai and not training_input_suspended) or (is_ai and training_recording_input))
	)
	if sim.heavy_held and active_human_ctrl and match_active:
		sim.heavy_hold_time += delta
		if (
			sim.heavy_hold_time >= FighterSimulation.HEAVY_HOLD_THRESHOLD
			and not sim.heavy_charge_triggered
			and _can_accept_attack()
		):
			sim.heavy_charge_triggered = true
			if is_ai and training_recording_input:
				_pending_record_buttons |= TrainingDummyRecorder.BTN_HEAVY_CHARGED
			if match_replay_recording:
				_replay_frame_buttons |= MatchReplayRecorder.BTN_HEAVY_CHARGED
			perform_heavy(_last_relative_dir, true)

	if match_active:
		_tick_statuses(delta)
		if sim.state != FighterSimulation.State.KO and sim.state != FighterSimulation.State.VICTORY:
			add_sp(FighterSimulation.SP_PASSIVE_PER_SEC * delta)
			if (
				sim.state != FighterSimulation.State.BLOCKING
				and sim.state != FighterSimulation.State.GUARD_BROKEN
				and sim.guard_meter < MAX_GUARD
			):
				_set_guard_meter(sim.guard_meter + GUARD_PASSIVE_REGEN_PER_SEC * delta)
		if training_mode:
			if _training_idle_regen_timer > 0.0:
				_training_idle_regen_timer -= delta
			elif sim.state == FighterSimulation.State.IDLE_MOVE or sim.state == FighterSimulation.State.BLOCKING:
				if training_regen_hp and sim.hp < sim.max_hp:
					sim.hp = sim.max_hp
					hp = sim.hp
					hp_changed.emit(sim.hp, sim.max_hp)
				if training_regen_sp and sim.sp < sim.max_sp:
					sim.sp = sim.max_sp
					sp = sim.sp
					sp_changed.emit(sim.sp, sim.max_sp)
				if training_regen_jp and sim.jp < sim.max_jp:
					sim.jp = sim.max_jp
					jp = sim.jp
					jp_changed.emit(sim.jp, sim.max_jp)
				if training_regen_sub and sim.sub_cd > 0.0:
					sim.sub_cd = 0.0
					sub_cd_changed.emit(1.0)
				if training_regen_hp and sim.guard_meter < MAX_GUARD:
					_set_guard_meter(MAX_GUARD)
	if _debug_boxes_visible:
		_refresh_debug_boxes()

	# Gravità con Gravity Scaling anti-infinite su Airborne/Juggled
	if sim.state != FighterSimulation.State.GRABBED and not is_on_floor():
		var g_mult := (
			sim.get_gravity_scaling(sim.juggle_hits) if sim.state == FighterSimulation.State.AIRBORNE_JUGGLED else 1.0
		)
		velocity.y -= GRAVITY * g_mult * delta

	if sim.state == FighterSimulation.State.KO or sim.state == FighterSimulation.State.VICTORY:
		if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox):
			_weapon_hitbox.monitoring = false
		velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_MOVE_SLOW, delta)
		velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_MOVE_SLOW, delta)
		move_and_slide()
		var end_hp_ratio := clampf(sim.hp / maxf(1.0, sim.max_hp), 0.0, 1.0)
		var end_guard_ratio := clampf(sim.guard_meter / 100.0, 0.0, 1.0)
		CharacterModelBuilder.animate_rig(
			_rig, _state, _anim_time, idle_style, 0.5, delta, -1.0, end_hp_ratio, end_guard_ratio, false
		)
		return

	# Stato Grabbed: segue GrabSocket tramite velocity fisica (mai global_position diretto!)
	if sim.state == FighterSimulation.State.GRABBED:
		if _grabbed_by != null and is_instance_valid(_grabbed_by) and _grabbed_by._grab_socket != null:
			var sock_pos := _grabbed_by._grab_socket.global_position
			var to_sock := sock_pos - global_position
			to_sock.y = maxf(-4.0, sock_pos.y - global_position.y)
			velocity = to_sock / maxf(delta, 0.016)
		sim.state_timer -= delta
		if sim.state_timer <= 0.0 or _grabbed_by == null or not is_instance_valid(_grabbed_by):
			if _grabbed_by != null and is_instance_valid(_grabbed_by):
				_grabbed_by._release_grab()
			else:
				sim.state = FighterSimulation.State.IDLE_MOVE
				_anim_override = ""
				_sync_mirrors()
		move_and_slide()
		CharacterModelBuilder.animate_rig(_rig, "grabbed", _anim_time, idle_style, 0.5, delta)
		return

	# Stato Grounded / Wakeup con i-frames
	if sim.state == FighterSimulation.State.GROUNDED_WAKEUP:
		velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_GROUNDED, delta)
		velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_GROUNDED, delta)
		if sim.grounded_timer > 0.0:
			sim.grounded_timer -= delta
			_anim_override = "grounded"
			if sim.grounded_timer <= 0.0:
				sim.is_wakeup_phase = true
				_anim_override = "wakeup"
		sim.state_timer -= delta
		var wake_prog := 1.0 - clampf(sim.state_timer / FighterSimulation.WAKEUP_RISE_TIME, 0.0, 1.0)
		if sim.state_timer <= 0.0:
			sim.state = FighterSimulation.State.IDLE_MOVE
			sim.is_wakeup_phase = false
			sim.combo_hits_taken = 0
			sim.juggle_hits = 0
			_anim_override = ""
			_try_trigger_training_reversal("wakeup")
		_sync_mirrors()
		move_and_slide()
		CharacterModelBuilder.animate_rig(
			_rig, _anim_override, _anim_time, idle_style, wake_prog if sim.is_wakeup_phase else 0.5, delta
		)
		return

	# Stato Attacking guidato da Frame Data 60 FPS + velocity_curve
	if sim.state == FighterSimulation.State.ATTACKING and sim.active_move != null:
		var mv := sim.active_move
		sim.move_elapsed += delta
		sim.state_timer = maxf(0.0, sim.move_duration - sim.move_elapsed)
		sim.move_frame = int(floor(sim.move_elapsed * FighterSimulation.FRAME_RATE))
		var start_f := mv.startup_frames
		var end_f := mv.startup_frames + mv.active_frames
		sim.in_active_window = (sim.move_frame >= start_f and sim.move_frame < end_f)
		if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox) and _weapon_hitbox.is_inside_tree():
			_weapon_hitbox.monitoring = sim.in_active_window

		var prog := clampf(sim.move_elapsed / maxf(0.05, sim.move_duration), 0.0, 1.0)
		if opponent and is_instance_valid(opponent) and absf(mv.dash_speed) > 0.05 and sim.move_frame < end_f + 4:
			var fwd := opponent.global_position - global_position
			fwd.y = 0.0
			if fwd.length() > 0.25:
				fwd = fwd.normalized()
				var spd_c := mv.sample_velocity_curve(prog)
				velocity.x = fwd.x * spd_c
				velocity.z = fwd.z * spd_c

		if sim.hit_ticks_done < sim.hit_ticks_total and sim.move_frame >= start_f:
			var span := maxf(1.0, float(mv.active_frames))
			var frac := float(sim.hit_ticks_done) / maxf(1.0, float(sim.hit_ticks_total))
			if float(sim.move_frame - start_f) >= frac * span:
				sim.hit_ticks_done += 1
				_resolve_active_move(sim.hit_ticks_done, sim.hit_ticks_total)

		# Input buffer cancel nella coda della recovery
		if sim.state_timer <= 0.10:
			var buf := sim.consume_buffered_input()
			if not buf.is_empty():
				_execute_buffered(buf)
		if sim.state_timer <= 0.0:
			_release_grab()
			sim.state = FighterSimulation.State.IDLE_MOVE
			sim.active_move = null
			sim.in_active_window = false
			_anim_override = ""
			_restore_base_weapon_hitbox()
			_sync_mirrors()
			var next_buf := sim.consume_buffered_input()
			if not next_buf.is_empty():
				_execute_buffered(next_buf)
	elif sim.state_timer > 0.0:
		sim.state_timer -= delta
		if sim.state == FighterSimulation.State.AIRBORNE_JUGGLED and is_on_floor() and velocity.y <= 0.0:
			_enter_grounded_wakeup()
		elif sim.state_timer <= 0.0:
			if sim.state == FighterSimulation.State.AIRBORNE_JUGGLED:
				_enter_grounded_wakeup()
			else:
				var exited_state: FighterSimulation.State = sim.state
				sim.state = FighterSimulation.State.IDLE_MOVE
				_anim_override = ""
				_hit_airborne = false
				_hit_intensity = 1.0
				_sync_mirrors()
				if exited_state == FighterSimulation.State.HITSTUN:
					_try_trigger_training_reversal("hit_recovery")
				elif exited_state == FighterSimulation.State.BLOCKING:
					_try_trigger_training_reversal("guard_recovery")
				var next_buf := sim.consume_buffered_input()
				if not next_buf.is_empty():
					_execute_buffered(next_buf)
	elif sim.state == FighterSimulation.State.AIRBORNE_JUGGLED and is_on_floor() and velocity.y <= 0.0:
		_enter_grounded_wakeup()

	if _weapon_hitbox != null and is_instance_valid(_weapon_hitbox) and _weapon_hitbox.is_inside_tree():
		_weapon_hitbox.monitoring = (sim.state == FighterSimulation.State.ATTACKING and sim.in_active_window)

	if weapon_actor != null and is_instance_valid(weapon_actor):
		var is_att_state: bool = sim.state == FighterSimulation.State.ATTACKING
		var is_att_active: bool = is_att_state and sim.in_active_window
		if weapon_actor.is_equipped():
			if is_att_state != _weapon_prev_attacking_state:
				_weapon_prev_attacking_state = is_att_state
				if weapon_actor.draw_mode == "draw_on_attack":
					weapon_actor.set_holstered(not is_att_state, _standard_sockets)
			if is_att_active != _weapon_prev_attack_active:
				_weapon_prev_attack_active = is_att_active
				weapon_actor.set_trail_active(is_att_active)
		elif not is_ai and not match_replay_playback and is_disarmed and match_active:
			var e_down: bool = Input.is_physical_key_pressed(KEY_E)
			var interact_pressed: bool = (
				(InputMap.has_action("interact") and Input.is_action_just_pressed("interact"))
				or (e_down and not _pickup_e_was_down)
			)
			_pickup_e_was_down = e_down
			if interact_pressed and weapon_actor.can_be_picked_up_by(self):
				if match_replay_recording:
					_replay_frame_buttons |= MatchReplayRecorder.BTN_PICKUP_WEAPON
				try_pickup_weapon()
		else:
			_pickup_e_was_down = false
	else:
		_pickup_e_was_down = false

	if match_replay_recording:
		_replay_frame_move_x = 0.0
		_replay_frame_move_z = 0.0
		_replay_frame_rel_dir = MatchReplayRecorder.encode_rel_dir(_last_relative_dir)

	if match_active and opponent and is_instance_valid(opponent):
		var to_opp := opponent.global_position - global_position
		to_opp.y = 0.0
		if to_opp.length_squared() > 0.01 and sim.state != FighterSimulation.State.GUARD_BROKEN:
			var target_yaw := atan2(-to_opp.x, -to_opp.z)
			_rig_mount.rotation.y = ExpDamp.damp_angle(_rig_mount.rotation.y, target_yaw, DAMP_LAMBDA_FACING, delta)

		if match_replay_playback:
			if (
				_replay_in_active
				and sim.state != FighterSimulation.State.KO
				and sim.state != FighterSimulation.State.VICTORY
			):
				_apply_match_replay_actions()
			if sim.state == FighterSimulation.State.IDLE_MOVE or sim.state == FighterSimulation.State.BLOCKING:
				if _replay_in_active:
					_process_match_replay_movement(delta)
				else:
					if sim.state == FighterSimulation.State.BLOCKING:
						sim.state = FighterSimulation.State.IDLE_MOVE
						_anim_override = ""
						_sync_mirrors()
					velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_MOVE, delta)
					velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_MOVE, delta)
					_state = "idle"
			else:
				var rp_drag_lambda := (
					DAMP_LAMBDA_DASH
					if sim.state == FighterSimulation.State.DASH
					else (DAMP_LAMBDA_HITSTUN if sim.state == FighterSimulation.State.HITSTUN else DAMP_LAMBDA_AIR_DRAG)
				)
				if sim.state != FighterSimulation.State.ATTACKING:
					velocity.x = ExpDamp.damp_float(velocity.x, 0.0, rp_drag_lambda, delta)
					velocity.z = ExpDamp.damp_float(velocity.z, 0.0, rp_drag_lambda, delta)
			_replay_in_active = false
		else:
			var is_playback_active: bool = (
				is_ai
				and training_mode
				and training_recorder != null
				and training_recorder.is_playing()
				and not training_recording_input
				and (training_dummy_mode == "record_playback" or training_reversal_mode != "continuous")
			)
			var playback_stepped: bool = false
			if (
				is_playback_active
				and (
					sim.state == FighterSimulation.State.IDLE_MOVE
					or sim.state == FighterSimulation.State.BLOCKING
					or sim.state == FighterSimulation.State.ATTACKING
					or sim.state == FighterSimulation.State.DASH
				)
			):
				playback_stepped = training_recorder.step_playback()
				if playback_stepped:
					_apply_playback_frame_actions()

			if sim.state == FighterSimulation.State.IDLE_MOVE or sim.state == FighterSimulation.State.BLOCKING:
				if is_ai:
					if training_recording_input:
						_process_player_input(delta)
					elif playback_stepped:
						_process_playback_movement(delta)
					else:
						_process_ai(delta, to_opp)
				else:
					if training_input_suspended:
						if sim.state == FighterSimulation.State.BLOCKING:
							sim.state = FighterSimulation.State.IDLE_MOVE
							_anim_override = ""
							_sync_mirrors()
						velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_MOVE, delta)
						velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_MOVE, delta)
						_state = "idle"
					else:
						_process_player_input(delta)
			else:
				if (
					is_ai
					and training_recording_input
					and training_recorder != null
					and training_recorder.is_recording()
				):
					var rec_rel: int = TrainingDummyRecorder.encode_rel_dir(_last_relative_dir)
					training_recorder.push_frame(0.0, 0.0, rec_rel, _pending_record_buttons)
					_pending_record_buttons = 0
				var drag_lambda := (
					DAMP_LAMBDA_DASH
					if sim.state == FighterSimulation.State.DASH
					else (DAMP_LAMBDA_HITSTUN if sim.state == FighterSimulation.State.HITSTUN else DAMP_LAMBDA_AIR_DRAG)
				)
				if sim.state != FighterSimulation.State.ATTACKING:
					velocity.x = ExpDamp.damp_float(velocity.x, 0.0, drag_lambda, delta)
					velocity.z = ExpDamp.damp_float(velocity.z, 0.0, drag_lambda, delta)
	else:
		velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_MOVE_SLOW, delta)
		velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_MOVE_SLOW, delta)

	StepAssistHelper.apply(self)
	move_and_slide()
	_apply_arena_bounds_and_ceiling()
	_sync_ground_ring_height()

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var horiz_speed := horiz_vel.length()
	var anim := _anim_override if not _anim_override.is_empty() else _state
	var move_prog := 0.5
	var anim_meta: Dictionary = {}
	var startup_ratio := 0.28
	var active_end_ratio := 0.62
	if sim.state == FighterSimulation.State.ATTACKING:
		var total_dur := maxf(0.05, sim.move_duration)
		move_prog = clampf(sim.move_elapsed / total_dur, 0.0, 1.0)
		if sim.active_move != null:
			anim_meta["phase_ratios"] = sim.active_move.get_phase_ratios()
			startup_ratio = clampf(sim.active_move.get_startup_duration() / total_dur, 0.05, 0.85)
			active_end_ratio = clampf(sim.active_move.get_active_end_duration() / total_dur, startup_ratio + 0.05, 0.96)
	elif sim.state == FighterSimulation.State.BLOCKING:
		anim_meta["guard_recoil"] = _guard_recoil
		anim_meta["hit_side"] = float(_hit_reaction_meta.get("impact_side", 0.0))
	elif sim.state == FighterSimulation.State.HITSTUN or sim.state == FighterSimulation.State.AIRBORNE_JUGGLED:
		var stun_dur := maxf(0.05, float(_hit_reaction_meta.get("stun_duration", 0.28)))
		anim_meta["hit_side"] = float(_hit_reaction_meta.get("impact_side", 0.0))
		anim_meta["hit_strength"] = str(_hit_reaction_meta.get("strength", "light"))
		anim_meta["hit_low"] = bool(_hit_reaction_meta.get("hits_low", false))
		anim_meta["hit_airborne"] = bool(
			_hit_reaction_meta.get("airborne", sim.state == FighterSimulation.State.AIRBORNE_JUGGLED)
		)
		anim_meta["hit_progress"] = 1.0 - clampf(sim.state_timer / stun_dur, 0.0, 1.0)
	elif sim.heavy_held and sim.heavy_hold_time >= 0.10 and sim.state == FighterSimulation.State.IDLE_MOVE:
		anim = "charge_heavy"
	elif (anim == "idle" or anim == "run") and not is_on_floor():
		anim = "jump"
	elif anim == "idle" or anim == "run":
		if horiz_speed > 0.45:
			anim = _select_locomotion_anim(horiz_vel)
		else:
			anim = "idle"
	if (
		horiz_speed > 0.05
		and (is_on_floor() or anim == "run" or anim == "walk_back" or anim == "strafe_l" or anim == "strafe_r")
	):
		_stride_phase += (horiz_speed * delta / CharacterModelBuilder.DEFAULT_STRIDE_LENGTH) * TAU
	var hp_ratio := clampf(sim.hp / maxf(1.0, sim.max_hp), 0.0, 1.0)
	var guard_ratio := clampf(sim.guard_meter / 100.0, 0.0, 1.0)
	var is_guard_broken := sim.state == FighterSimulation.State.GUARD_BROKEN
	var is_hit_air := _hit_airborne or sim.state == FighterSimulation.State.AIRBORNE_JUGGLED
	CharacterModelBuilder.animate_rig(
		_rig,
		anim,
		_anim_time,
		idle_style,
		move_prog,
		delta,
		_stride_phase,
		hp_ratio,
		guard_ratio,
		is_guard_broken,
		startup_ratio,
		active_end_ratio,
		maxf(_block_recoil, _guard_recoil),
		_hit_intensity,
		is_hit_air,
		anim_meta
	)


func _select_locomotion_anim(vel_xz: Vector3) -> String:
	var ref_basis: Basis = (
		_rig_mount.global_transform.basis
		if (_rig_mount != null and is_instance_valid(_rig_mount))
		else global_transform.basis
	)
	var rig_fwd := -ref_basis.z
	rig_fwd.y = 0.0
	rig_fwd = rig_fwd.normalized() if rig_fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var rig_right := ref_basis.x
	rig_right.y = 0.0
	rig_right = rig_right.normalized() if rig_right.length_squared() > 0.0001 else Vector3.RIGHT
	var fwd_dot := vel_xz.dot(rig_fwd)
	var right_dot := vel_xz.dot(rig_right)
	if absf(fwd_dot) >= absf(right_dot):
		return "run" if fwd_dot >= 0.0 else "walk_back"
	return "strafe_r" if right_dot >= 0.0 else "strafe_l"


func _execute_buffered(buf: Dictionary) -> void:
	var action := str(buf.get("action", ""))
	var rdir := str(buf.get("dir", _last_relative_dir))
	match action:
		"light":
			perform_light(rdir)
		"heavy":
			perform_heavy(rdir, false)
		"heavy_charged":
			perform_heavy(rdir, true)
		"special":
			perform_special(rdir)
		"grab":
			perform_grab()


func _apply_arena_bounds_and_ceiling() -> void:
	var in_bounce_state: bool = (
		(not is_on_floor())
		or sim.state == FighterSimulation.State.HITSTUN
		or sim.state == FighterSimulation.State.AIRBORNE_JUGGLED
	)
	if bounds_rect != Vector2.ZERO:
		var max_x: float = maxf(1.0, bounds_rect.x - 0.65)
		var max_z: float = maxf(1.0, bounds_rect.y - 0.65)
		if global_position.x > max_x:
			global_position.x = max_x
			if velocity.x > 0.0:
				velocity.x = -velocity.x * 0.42 if in_bounce_state else 0.0
		elif global_position.x < -max_x:
			global_position.x = -max_x
			if velocity.x < 0.0:
				velocity.x = -velocity.x * 0.42 if in_bounce_state else 0.0
		if global_position.z > max_z:
			global_position.z = max_z
			if velocity.z > 0.0:
				velocity.z = -velocity.z * 0.42 if in_bounce_state else 0.0
		elif global_position.z < -max_z:
			global_position.z = -max_z
			if velocity.z < 0.0:
				velocity.z = -velocity.z * 0.42 if in_bounce_state else 0.0
	else:
		var max_r: float = maxf(1.0, bounds_radius - 0.65)
		var dist_sq: float = global_position.x * global_position.x + global_position.z * global_position.z
		if dist_sq > max_r * max_r:
			var inv_d: float = max_r / sqrt(dist_sq)
			global_position.x *= inv_d
			global_position.z *= inv_d

	if not canopy_ceiling_zone.is_empty():
		var min_x: float = float(canopy_ceiling_zone.get("min_x", -999.0))
		var max_x: float = float(canopy_ceiling_zone.get("max_x", 999.0))
		var min_z: float = float(canopy_ceiling_zone.get("min_z", -999.0))
		var max_z: float = float(canopy_ceiling_zone.get("max_z", 999.0))
		var ceiling_y: float = float(canopy_ceiling_zone.get("ceiling_y", 3.45))
		if (
			global_position.x >= min_x
			and global_position.x <= max_x
			and global_position.z >= min_z
			and global_position.z <= max_z
		):
			var head_limit_y: float = ceiling_y - 1.75
			if global_position.y > head_limit_y:
				global_position.y = head_limit_y
				if velocity.y > 0.0:
					velocity.y = -maxf(2.2, velocity.y * 0.45)

	if global_position.y < -0.5:
		global_position.y = 0.0
		velocity.y = maxf(0.0, velocity.y)


func _effective_speed() -> float:
	return speed * (0.62 if active_statuses.has("SHOCK") else 1.0)


func _get_input_channel() -> PlayerInputChannel:
	if is_ai:
		return training_remote_channel if training_recording_input else null
	if input_channel == null:
		if has_node("/root/InputManager"):
			input_channel = get_node("/root/InputManager").configure_channel_for_scheme(player_slot, control_scheme)
		else:
			input_channel = PlayerInputChannel.new()
			input_channel.configure_from_scheme(player_slot, control_scheme)
	return input_channel


func _read_scheme_move_2d() -> Vector2:
	var ch: PlayerInputChannel = _get_input_channel()
	if ch == null:
		return Vector2.ZERO
	return ch.get_move_vector_2d()


func _process_player_input(delta: float) -> void:
	var ch: PlayerInputChannel = _get_input_channel()
	if ch == null:
		return
	var is_rec: bool = (
		is_ai and training_recording_input and training_recorder != null and training_recorder.is_recording()
	)
	var frame_btns: int = _pending_record_buttons if is_rec else 0
	if is_rec:
		_pending_record_buttons = 0

	var no_block := active_statuses.has("ARMOR_BREAK") or sim.state == FighterSimulation.State.GUARD_BROKEN
	var block_pressed := ch.is_block_pressed() and not no_block
	if block_pressed:
		if is_rec:
			frame_btns |= TrainingDummyRecorder.BTN_BLOCK
			training_recorder.push_frame(0.0, 0.0, TrainingDummyRecorder.encode_rel_dir(_last_relative_dir), frame_btns)
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_BLOCK
			_replay_frame_move_x = 0.0
			_replay_frame_move_z = 0.0
			_replay_frame_rel_dir = MatchReplayRecorder.encode_rel_dir(_last_relative_dir)
		sim.state = FighterSimulation.State.BLOCKING
		_anim_override = "block"
		_sync_mirrors()
		velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_MOVE, delta)
		velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_MOVE, delta)
		return
	if sim.state == FighterSimulation.State.BLOCKING:
		sim.state = FighterSimulation.State.IDLE_MOVE
		_anim_override = ""
		_sync_mirrors()

	if ch.consume_transform_just_pressed():
		if is_rec:
			frame_btns |= TrainingDummyRecorder.BTN_TRANSFORM
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_TRANSFORM
		cycle_form()
	if ch.consume_grab_just_pressed():
		if is_rec:
			frame_btns |= TrainingDummyRecorder.BTN_GRAB
			training_recorder.push_frame(0.0, 0.0, TrainingDummyRecorder.encode_rel_dir(_last_relative_dir), frame_btns)
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_GRAB
			_replay_frame_move_x = 0.0
			_replay_frame_move_z = 0.0
			_replay_frame_rel_dir = MatchReplayRecorder.encode_rel_dir(_last_relative_dir)
		perform_grab()
		return
	if ch.consume_jump_just_pressed() and is_on_floor():
		if is_rec:
			frame_btns |= TrainingDummyRecorder.BTN_JUMP
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_JUMP
		velocity.y = jump_velocity
		AudioManager.play_sfx("jump")

	var active_cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	var mv2 := _read_scheme_move_2d()
	var wish := Vector3.ZERO
	if mv2.length_squared() >= 0.0001:
		var mag := minf(1.0, mv2.length())
		if active_cam != null and is_instance_valid(active_cam):
			var cf := -active_cam.global_transform.basis.z
			cf.y = 0.0
			cf = cf.normalized() if cf.length_squared() > 0.001 else Vector3.FORWARD
			var cr := active_cam.global_transform.basis.x
			cr.y = 0.0
			cr = cr.normalized() if cr.length_squared() > 0.001 else Vector3.RIGHT
			var raw_wish := cr * mv2.x - cf * mv2.y
			if raw_wish.length_squared() > 0.001:
				wish = raw_wish.normalized() * mag
		else:
			wish = Vector3(mv2.x, 0.0, mv2.y).normalized() * mag
	if opponent and is_instance_valid(opponent):
		_last_relative_dir = InputManager.get_relative_direction(wish, global_position, opponent.global_position)
	else:
		_last_relative_dir = InputManager.DIR_NEUTRAL

	if ch.consume_dash_just_pressed() and sim.dash_cd <= 0.0:
		if is_rec:
			frame_btns |= TrainingDummyRecorder.BTN_DASH
			training_recorder.push_frame(
				wish.x, wish.z, TrainingDummyRecorder.encode_rel_dir(_last_relative_dir), frame_btns
			)
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_DASH
			_replay_frame_move_x = wish.x
			_replay_frame_move_z = wish.z
			_replay_frame_rel_dir = MatchReplayRecorder.encode_rel_dir(_last_relative_dir)
		var d_dir := wish
		if d_dir.length_squared() < 0.05 and opponent and is_instance_valid(opponent):
			d_dir = opponent.global_position - global_position
			d_dir.y = 0.0
			d_dir = d_dir.normalized()
		_start_dash_step(d_dir)
		return

	if is_rec:
		training_recorder.push_frame(
			wish.x, wish.z, TrainingDummyRecorder.encode_rel_dir(_last_relative_dir), frame_btns
		)
	if match_replay_recording:
		_replay_frame_move_x = wish.x
		_replay_frame_move_z = wish.z
		_replay_frame_rel_dir = MatchReplayRecorder.encode_rel_dir(_last_relative_dir)

	var spd := _effective_speed()
	velocity.x = ExpDamp.damp_float(velocity.x, wish.x * spd, DAMP_LAMBDA_MOVE, delta)
	velocity.z = ExpDamp.damp_float(velocity.z, wish.z * spd, DAMP_LAMBDA_MOVE, delta)
	_state = "run" if wish.length() > 0.1 else "idle"


func _apply_playback_frame_actions() -> void:
	if training_recorder == null:
		return
	var btns: int = training_recorder.cur_buttons
	var rdir: String = TrainingDummyRecorder.decode_rel_dir(training_recorder.cur_rel_dir)
	_last_relative_dir = rdir
	if (btns & TrainingDummyRecorder.BTN_SUB) != 0:
		perform_substitution()
		return
	if (btns & TrainingDummyRecorder.BTN_TRANSFORM) != 0:
		cycle_form()
	if (btns & TrainingDummyRecorder.BTN_GRAB) != 0:
		if _can_accept_attack():
			perform_grab()
		else:
			sim.queue_input("grab", rdir)
		return
	if (btns & TrainingDummyRecorder.BTN_LIGHT) != 0:
		if _can_accept_attack():
			perform_light(rdir)
		else:
			sim.queue_input("light", rdir)
		return
	if (btns & TrainingDummyRecorder.BTN_HEAVY_CHARGED) != 0:
		if _can_accept_attack():
			perform_heavy(rdir, true)
		else:
			sim.queue_input("heavy_charged", rdir)
		return
	if (btns & TrainingDummyRecorder.BTN_HEAVY) != 0:
		if _can_accept_attack():
			perform_heavy(rdir, false)
		else:
			sim.queue_input("heavy", rdir)
		return
	if (btns & TrainingDummyRecorder.BTN_SPECIAL) != 0:
		if _can_accept_attack():
			perform_special(rdir)
		else:
			sim.queue_input("special", rdir)
		return


func _process_playback_movement(delta: float) -> void:
	if training_recorder == null:
		return
	var btns: int = training_recorder.cur_buttons
	var no_block: bool = active_statuses.has("ARMOR_BREAK") or sim.state == FighterSimulation.State.GUARD_BROKEN
	if (btns & TrainingDummyRecorder.BTN_BLOCK) != 0 and not no_block:
		sim.state = FighterSimulation.State.BLOCKING
		_anim_override = "block"
		_sync_mirrors()
		velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_MOVE, delta)
		velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_MOVE, delta)
		return
	if sim.state == FighterSimulation.State.BLOCKING:
		sim.state = FighterSimulation.State.IDLE_MOVE
		_anim_override = ""
		_sync_mirrors()

	if (btns & TrainingDummyRecorder.BTN_JUMP) != 0 and is_on_floor():
		velocity.y = jump_velocity
		AudioManager.play_sfx("jump")

	var wish: Vector3 = Vector3(training_recorder.cur_move_x, 0.0, training_recorder.cur_move_z)
	if (btns & TrainingDummyRecorder.BTN_DASH) != 0 and sim.dash_cd <= 0.0:
		var d_dir: Vector3 = wish
		if d_dir.length_squared() < 0.05 and opponent and is_instance_valid(opponent):
			d_dir = opponent.global_position - global_position
			d_dir.y = 0.0
			d_dir = d_dir.normalized()
		_start_dash_step(d_dir)
		return

	var spd: float = _effective_speed()
	velocity.x = ExpDamp.damp_float(velocity.x, wish.x * spd, DAMP_LAMBDA_MOVE, delta)
	velocity.z = ExpDamp.damp_float(velocity.z, wish.z * spd, DAMP_LAMBDA_MOVE, delta)
	_state = "run" if wish.length() > 0.1 else "idle"


func set_replay_input(move_x: float, move_z: float, rel_dir_code: int, buttons: int) -> void:
	_replay_in_move_x = move_x
	_replay_in_move_z = move_z
	_replay_in_rel_dir = rel_dir_code
	_replay_in_buttons = buttons
	_replay_in_active = true


func clear_replay_buffers() -> void:
	_replay_frame_move_x = 0.0
	_replay_frame_move_z = 0.0
	_replay_frame_rel_dir = MatchReplayRecorder.REL_NEUTRAL
	_replay_frame_buttons = MatchReplayRecorder.BTN_NONE
	_replay_in_move_x = 0.0
	_replay_in_move_z = 0.0
	_replay_in_rel_dir = MatchReplayRecorder.REL_NEUTRAL
	_replay_in_buttons = MatchReplayRecorder.BTN_NONE
	_replay_in_active = false


func consume_replay_frame_buttons() -> int:
	var btns: int = _replay_frame_buttons
	_replay_frame_buttons = MatchReplayRecorder.BTN_NONE
	return btns


func _apply_match_replay_actions() -> void:
	var btns: int = _replay_in_buttons
	var rdir: String = MatchReplayRecorder.decode_rel_dir(_replay_in_rel_dir)
	_last_relative_dir = rdir
	if (btns & MatchReplayRecorder.BTN_PICKUP_WEAPON) != 0 and is_disarmed and weapon_actor != null:
		if weapon_actor.can_be_picked_up_by(self):
			try_pickup_weapon()
	if (btns & MatchReplayRecorder.BTN_SUB) != 0:
		perform_substitution()
		return
	if (btns & MatchReplayRecorder.BTN_TRANSFORM) != 0:
		cycle_form()
	if (btns & MatchReplayRecorder.BTN_JANKIE_LINK) != 0:
		perform_jankie_link()
		return
	if (btns & MatchReplayRecorder.BTN_GRAB) != 0:
		if _can_accept_attack():
			perform_grab()
		else:
			sim.queue_input("grab", rdir)
		return
	if (btns & MatchReplayRecorder.BTN_LIGHT) != 0:
		if _can_accept_attack():
			perform_light(rdir)
		else:
			sim.queue_input("light", rdir)
		return
	if (btns & MatchReplayRecorder.BTN_HEAVY_CHARGED) != 0:
		if _can_accept_attack():
			perform_heavy(rdir, true)
		else:
			sim.queue_input("heavy_charged", rdir)
		return
	if (btns & MatchReplayRecorder.BTN_HEAVY) != 0:
		if _can_accept_attack():
			perform_heavy(rdir, false)
		else:
			sim.queue_input("heavy", rdir)
		return
	if (btns & MatchReplayRecorder.BTN_SPECIAL) != 0:
		if _can_accept_attack():
			perform_special(rdir)
		else:
			sim.queue_input("special", rdir)
		return


func _process_match_replay_movement(delta: float) -> void:
	var btns: int = _replay_in_buttons
	var no_block: bool = active_statuses.has("ARMOR_BREAK") or sim.state == FighterSimulation.State.GUARD_BROKEN
	if (btns & MatchReplayRecorder.BTN_BLOCK) != 0 and not no_block:
		sim.state = FighterSimulation.State.BLOCKING
		_anim_override = "block"
		_sync_mirrors()
		velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_MOVE, delta)
		velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_MOVE, delta)
		return
	if sim.state == FighterSimulation.State.BLOCKING:
		sim.state = FighterSimulation.State.IDLE_MOVE
		_anim_override = ""
		_sync_mirrors()

	if (btns & MatchReplayRecorder.BTN_JUMP) != 0 and is_on_floor():
		velocity.y = jump_velocity
		AudioManager.play_sfx("jump")

	var wish: Vector3 = Vector3(_replay_in_move_x, 0.0, _replay_in_move_z)
	if (btns & MatchReplayRecorder.BTN_DASH) != 0 and sim.dash_cd <= 0.0:
		var d_dir: Vector3 = wish
		if d_dir.length_squared() < 0.05 and opponent and is_instance_valid(opponent):
			d_dir = opponent.global_position - global_position
			d_dir.y = 0.0
			d_dir = d_dir.normalized()
		_start_dash_step(d_dir)
		return

	var spd: float = _effective_speed()
	velocity.x = ExpDamp.damp_float(velocity.x, wish.x * spd, DAMP_LAMBDA_MOVE, delta)
	velocity.z = ExpDamp.damp_float(velocity.z, wish.z * spd, DAMP_LAMBDA_MOVE, delta)
	_state = "run" if wish.length() > 0.1 else "idle"


func _start_dash_step(dir: Vector3) -> void:
	sim.dash_cd = sim.get_dash_cooldown(base_dash_cooldown)
	sim.state = FighterSimulation.State.DASH
	sim.state_timer = 0.22
	_anim_override = "dash_step"
	_sync_mirrors()
	velocity.x = dir.x * 16.5
	velocity.z = dir.z * 16.5
	AudioManager.play_sfx("jump")


func perform_substitution() -> bool:
	if sim.state == FighterSimulation.State.KO or sim.state == FighterSimulation.State.VICTORY:
		return false
	if sim.sub_cd > 0.0:
		(
			action_denied
			. emit(
				"substitution",
				"cooldown",
				{
					"remaining_cd": sim.sub_cd,
					"max_cd": sim.get_sub_cooldown(base_sub_cooldown),
				}
			)
		)
		return false
	var can_escape := (
		sim.state == FighterSimulation.State.HITSTUN
		or sim.state == FighterSimulation.State.AIRBORNE_JUGGLED
		or sim.state == FighterSimulation.State.GRABBED
		or sim.state == FighterSimulation.State.GUARD_BROKEN
		or sim.state == FighterSimulation.State.IDLE_MOVE
		or sim.state == FighterSimulation.State.BLOCKING
	)
	if not can_escape:
		(
			action_denied
			. emit(
				"substitution",
				"state_blocked",
				{
					"remaining_cd": 0.0,
					"state": FighterSimulation.state_to_string(sim.state),
				}
			)
		)
		return false
	if _grabbed_by != null and is_instance_valid(_grabbed_by):
		_grabbed_by._release_grab(false)
	_release_grab(false)
	_reset_grab_chord_buffer()
	sim.sub_cd = sim.get_sub_cooldown(base_sub_cooldown)
	sim.invuln_timer = SUB_INVULN_TIME
	sim.state = FighterSimulation.State.SUBSTITUTION
	sim.state_timer = 0.20
	sim.combo_hits_taken = 0
	sim.juggle_hits = 0
	_anim_override = "dash_step"
	if opponent and is_instance_valid(opponent):
		var opp_fwd := -opponent._rig_mount.global_transform.basis.z
		opp_fwd.y = 0.0
		if opp_fwd.length_squared() < 0.01:
			opp_fwd = Vector3.FORWARD
		opp_fwd = opp_fwd.normalized()
		var behind := opponent.global_position - opp_fwd * 1.85
		behind.y = maxf(0.0, behind.y)
		if bounds_rect != Vector2.ZERO:
			var max_x: float = maxf(1.0, bounds_rect.x - 0.65)
			var max_z: float = maxf(1.0, bounds_rect.y - 0.65)
			global_position = Vector3(clampf(behind.x, -max_x, max_x), behind.y, clampf(behind.z, -max_z, max_z))
		else:
			var flat := Vector2(behind.x, behind.z)
			var max_r := maxf(1.0, bounds_radius - 0.65)
			if flat.length() > max_r:
				flat = flat.normalized() * max_r
			global_position = Vector3(flat.x, behind.y, flat.y)
		velocity = Vector3.ZERO
	_sync_mirrors()
	sub_cd_changed.emit(0.0)
	var sub_banner := "SOSTITUZIONE!"
	if not is_ai and has_node("/root/InputManager"):
		sub_banner = str(
			get_node("/root/InputManager").call(
				"format_tokens_for_channel", "SOSTITUZIONE {SUBSTITUTION}!", _get_input_channel(), true
			)
		)
	combo_sequence_changed.emit(sub_banner)
	AudioManager.play_sfx("switch")
	substitution_triggered.emit(self)
	if not match_replay_playback and has_node("/root/EventBus"):
		get_node("/root/EventBus").emit_substitution_triggered(fighter_id, player_slot)
	return true


func _reset_grab_chord_buffer() -> void:
	_chord_light_frames = 0
	_chord_heavy_frames = 0
	_chord_consumed_heavy = false


func _flush_buffered_light() -> void:
	if is_ai and training_recording_input:
		_pending_record_buttons |= TrainingDummyRecorder.BTN_LIGHT
	if match_replay_recording:
		_replay_frame_buttons |= MatchReplayRecorder.BTN_LIGHT
	if _can_accept_attack():
		perform_light(_chord_light_dir)
	else:
		sim.queue_input("light", _chord_light_dir)


func _tick_grab_chord_buffer() -> void:
	if _chord_heavy_frames > 0:
		_chord_heavy_frames -= 1
	if _chord_light_frames > 0:
		_chord_light_frames -= 1
		if _chord_light_frames == 0:
			_flush_buffered_light()


func _trigger_chord_grab() -> void:
	_chord_light_frames = 0
	_chord_heavy_frames = 0
	sim.heavy_held = false
	sim.heavy_hold_time = 0.0
	sim.heavy_charge_triggered = false
	_chord_consumed_heavy = true
	if is_ai and training_recording_input:
		_pending_record_buttons |= TrainingDummyRecorder.BTN_GRAB
	if match_replay_recording:
		_replay_frame_buttons |= MatchReplayRecorder.BTN_GRAB
	if _can_accept_attack():
		perform_grab()
	else:
		sim.queue_input("grab", _last_relative_dir)


func _unhandled_input(event: InputEvent) -> void:
	if not match_active or match_replay_playback:
		return
	if is_ai and not training_recording_input:
		return
	if not is_ai and training_input_suspended:
		return
	var ch: PlayerInputChannel = _get_input_channel()
	if ch == null:
		return
	var is_rec: bool = is_ai and training_recording_input
	ch.record_event(event)
	if ch.is_event_substitution_pressed(event):
		if is_rec:
			_pending_record_buttons |= TrainingDummyRecorder.BTN_SUB
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_SUB
		perform_substitution()
		return
	if ch.is_event_light_pressed(event):
		if _chord_heavy_frames > 0:
			_trigger_chord_grab()
			return
		if _chord_light_frames > 0:
			_flush_buffered_light()
		_chord_light_frames = GRAB_CHORD_WINDOW_FRAMES
		_chord_light_dir = _last_relative_dir
		return
	if ch.is_event_heavy_pressed(event):
		_chord_consumed_heavy = false
		if _chord_light_frames > 0:
			_trigger_chord_grab()
			return
		sim.heavy_held = true
		sim.heavy_hold_time = 0.0
		sim.heavy_charge_triggered = false
		_chord_heavy_frames = GRAB_CHORD_WINDOW_FRAMES
		return
	if ch.is_event_heavy_released(event):
		_chord_heavy_frames = 0
		if _chord_consumed_heavy:
			_chord_consumed_heavy = false
			return
		if sim.heavy_held and not sim.heavy_charge_triggered:
			if is_rec:
				_pending_record_buttons |= TrainingDummyRecorder.BTN_HEAVY
			if match_replay_recording:
				_replay_frame_buttons |= MatchReplayRecorder.BTN_HEAVY
			if _can_accept_attack():
				perform_heavy(_last_relative_dir, false)
			else:
				sim.queue_input("heavy", _last_relative_dir)
		sim.heavy_held = false
		sim.heavy_hold_time = 0.0
		return
	if ch.is_event_special_pressed(event):
		if is_rec:
			_pending_record_buttons |= TrainingDummyRecorder.BTN_SPECIAL
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_SPECIAL
		if _can_accept_attack():
			perform_special(_last_relative_dir)
		else:
			sim.queue_input("special", _last_relative_dir)
		return


func _process_ai(delta: float, to_opp: Vector3) -> void:
	var dist := to_opp.length()
	if training_mode:
		if training_dummy_mode == "stand":
			if sim.state == FighterSimulation.State.BLOCKING:
				sim.state = FighterSimulation.State.IDLE_MOVE
				_anim_override = ""
				_sync_mirrors()
			velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			_state = "idle"
			return
		if training_dummy_mode == "block":
			if (
				sim.state != FighterSimulation.State.GUARD_BROKEN
				and sim.state != FighterSimulation.State.HITSTUN
				and sim.state != FighterSimulation.State.AIRBORNE_JUGGLED
				and sim.state != FighterSimulation.State.GRABBED
				and not active_statuses.has("ARMOR_BREAK")
			):
				sim.state = FighterSimulation.State.BLOCKING
				_anim_override = "block"
				_sync_mirrors()
			velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			return
		if training_dummy_mode == "guard_after_first":
			velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			if _guard_after_first_armed:
				if (
					sim.state != FighterSimulation.State.GUARD_BROKEN
					and sim.state != FighterSimulation.State.HITSTUN
					and sim.state != FighterSimulation.State.AIRBORNE_JUGGLED
					and sim.state != FighterSimulation.State.GRABBED
					and not active_statuses.has("ARMOR_BREAK")
				):
					sim.state = FighterSimulation.State.BLOCKING
					_anim_override = "block"
					_sync_mirrors()
				var opp_attacking: bool = (
					opponent != null
					and is_instance_valid(opponent)
					and opponent.sim.state == FighterSimulation.State.ATTACKING
				)
				if not opp_attacking:
					_guard_after_first_idle_timer -= delta
					if _guard_after_first_idle_timer <= 0.0:
						_guard_after_first_armed = false
						if sim.state == FighterSimulation.State.BLOCKING:
							sim.state = FighterSimulation.State.IDLE_MOVE
							_anim_override = ""
							_sync_mirrors()
						_state = "idle"
			else:
				if sim.state == FighterSimulation.State.BLOCKING:
					sim.state = FighterSimulation.State.IDLE_MOVE
					_anim_override = ""
					_sync_mirrors()
				_state = "idle"
			return
		if training_dummy_mode == "record_playback":
			if sim.state == FighterSimulation.State.BLOCKING:
				sim.state = FighterSimulation.State.IDLE_MOVE
				_anim_override = ""
				_sync_mirrors()
			velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			_state = "idle"
			return
		if training_dummy_mode == "counter":
			velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
			_state = "idle"
			if _counter_pending and _can_accept_attack():
				_counter_delay -= delta
				if _counter_delay <= 0.0:
					_counter_pending = false
					if dist < 3.6:
						perform_light()
					else:
						perform_heavy()
			return

	if not _ai_combo_queue.is_empty():
		var next_a: String = _ai_combo_queue.pop_front()
		match next_a:
			"L":
				if match_replay_recording:
					_replay_frame_buttons |= MatchReplayRecorder.BTN_LIGHT
				perform_light()
			"H":
				if match_replay_recording:
					_replay_frame_buttons |= MatchReplayRecorder.BTN_HEAVY
				perform_heavy()
			"S":
				if match_replay_recording:
					_replay_frame_buttons |= MatchReplayRecorder.BTN_SPECIAL
				perform_special()
		return

	var prof: Dictionary = FighterUtilityAI.get_profile(ai_difficulty)
	if (
		(sim.state == FighterSimulation.State.HITSTUN or sim.state == FighterSimulation.State.AIRBORNE_JUGGLED)
		and sim.sub_cd <= 0.0
	):
		var sub_p: float = float(prof.get("sub_chance", 0.0))
		if sub_p > 0.0 and randf() < sub_p * delta * 3.0:
			if match_replay_recording:
				_replay_frame_buttons |= MatchReplayRecorder.BTN_SUB
			perform_substitution()
			return

	var armor_broken: bool = active_statuses.has("ARMOR_BREAK")
	var opp_blocking: bool = opponent != null and opponent._is_blocking
	if _ai.step(delta, ai_difficulty, fighter_id, dist, sim.sp, sim.jp, sim.max_jp, armor_broken, opp_blocking):
		_ai_action = _ai.current_action
		if (
			_forms_list.size() > 1
			and sim.hp < 520.0
			and _form_index == 0
			and randf() < 0.25 * float(prof["aggression"])
		):
			if match_replay_recording:
				_replay_frame_buttons |= MatchReplayRecorder.BTN_TRANSFORM
			cycle_form()

	var want_block: bool = _ai_action == "block" and not armor_broken
	if want_block:
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_BLOCK
		sim.state = FighterSimulation.State.BLOCKING
		_anim_override = "block"
		_sync_mirrors()
		velocity.x = ExpDamp.damp_float(velocity.x, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
		velocity.z = ExpDamp.damp_float(velocity.z, 0.0, DAMP_LAMBDA_IDLE_BRAKE, delta)
		return
	if sim.state == FighterSimulation.State.BLOCKING:
		sim.state = FighterSimulation.State.IDLE_MOVE
		_anim_override = ""
		_sync_mirrors()

	if _ai_action == "jankie":
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_JANKIE_LINK
		perform_jankie_link()
		_ai_action = "strafe"
		return
	if _ai_action == "guard_break":
		if randf() < 0.5:
			if match_replay_recording:
				_replay_frame_buttons |= MatchReplayRecorder.BTN_HEAVY_CHARGED
			perform_heavy("neutral", true)
		else:
			if match_replay_recording:
				_replay_frame_buttons |= MatchReplayRecorder.BTN_GRAB
			perform_grab()
		_ai_action = "strafe"
		return
	if _ai_action == "special_up":
		if match_replay_recording:
			_replay_frame_rel_dir = MatchReplayRecorder.REL_UP
			_replay_frame_buttons |= MatchReplayRecorder.BTN_SPECIAL
		perform_special("up")
		_ai_action = "approach"
		return
	if _ai_action == "special":
		if match_replay_recording:
			_replay_frame_rel_dir = MatchReplayRecorder.REL_NEUTRAL
			_replay_frame_buttons |= MatchReplayRecorder.BTN_SPECIAL
		perform_special("neutral")
		_ai_action = "strafe"
		return
	if _ai_action == "combo":
		if randf() < 0.5:
			_ai_combo_queue.assign(["L", "L", "H"])
		else:
			_ai_combo_queue.assign(["L", "H", "H"])
		_ai_combo_queue.pop_front()
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_LIGHT
		perform_light()
		_ai_action = "strafe"
		return
	if _ai_action == "light":
		if match_replay_recording:
			_replay_frame_buttons |= MatchReplayRecorder.BTN_LIGHT
		perform_light()
		_ai_action = "strafe"
		return

	var dir := Vector3.ZERO
	if _ai_action == "approach" and dist > 0.1:
		dir = to_opp.normalized()
	elif _ai_action == "strafe" and dist > 0.1:
		dir = Vector3(-to_opp.z, 0.0, to_opp.x).normalized() * (1.0 if sin(_anim_time * 1.4) >= 0.0 else -1.0)
	if match_replay_recording:
		_replay_frame_move_x = dir.x * 0.84
		_replay_frame_move_z = dir.z * 0.84
	var spd := _effective_speed() * 0.84
	velocity.x = ExpDamp.damp_float(velocity.x, dir.x * spd, DAMP_LAMBDA_MOVE_SLOW, delta)
	velocity.z = ExpDamp.damp_float(velocity.z, dir.z * spd, DAMP_LAMBDA_MOVE_SLOW, delta)
	_state = "run" if dir.length() > 0.1 else "idle"


func _select_ai_utility_action(dist: float) -> String:
	return FighterUtilityAI.select_utility_action(
		ai_difficulty,
		fighter_id,
		dist,
		sim.sp,
		sim.jp,
		sim.max_jp,
		active_statuses.has("ARMOR_BREAK"),
		opponent != null and opponent._is_blocking
	)


func _is_airborne_for_attack() -> bool:
	return not is_on_floor() and (global_position.y > 0.35 or absf(velocity.y) > 0.25)


func perform_light(rel_dir: String = "") -> MoveData:
	var rdir := _last_relative_dir if rel_dir.is_empty() else rel_dir
	var mid := "m01_light_combo"
	if _is_airborne_for_attack():
		mid = "m09_air_combo"
		sim.combo_seq.clear()
	elif sim.state == FighterSimulation.State.DASH:
		mid = "m08_dash_attack"
		sim.combo_seq.clear()
	elif rdir == InputManager.DIR_DOWN:
		mid = "m06_low_sweep"
		sim.combo_seq.clear()
	else:
		sim.combo_seq.append("L")
		if sim.combo_seq.size() > 4:
			sim.combo_seq.pop_front()
		sim.combo_window_timer = COMBO_WINDOW
		combo_sequence_changed.emit(" → ".join(sim.combo_seq))
	var md := _resolve_move_by_id(mid)
	if md != null:
		_begin_move_data(md, false)
	return md


func perform_heavy(rel_dir: String = "", charged: bool = false) -> MoveData:
	var rdir := _last_relative_dir if rel_dir.is_empty() else rel_dir
	var mid := "m02_heavy_combo"
	if charged:
		mid = "m05_charged_heavy"
		sim.combo_seq.clear()
	elif _is_airborne_for_attack():
		mid = "m10_air_slam"
		sim.combo_seq.clear()
	elif rdir == InputManager.DIR_UP:
		mid = "m07_advancing_heavy"
		sim.combo_seq.clear()
	else:
		sim.combo_seq.append("H")
		var joined := "-".join(sim.combo_seq)
		if joined.ends_with("L-L-H"):
			mid = "m03_launcher"
			sim.combo_seq.clear()
		elif joined.ends_with("L-H-H"):
			mid = "m04_guard_breaker"
			sim.combo_seq.clear()
		else:
			if sim.combo_seq.size() > 3:
				sim.combo_seq.pop_front()
			sim.combo_window_timer = COMBO_WINDOW
	var md := _resolve_move_by_id(mid)
	if md != null:
		_begin_move_data(md, true)
		combo_sequence_changed.emit(md.move_name)
	return md


func perform_special(rel_dir: String = "") -> MoveData:
	var rdir := _last_relative_dir if rel_dir.is_empty() else rel_dir
	if sim.jp >= sim.max_jp:
		return perform_jankie_link()
	var mid := "m11_special_neutral"
	if rdir == InputManager.DIR_UP:
		mid = "m12_special_offensive"
	elif rdir == InputManager.DIR_DOWN:
		mid = "m13_special_tactical"
	var md := _resolve_move_by_id(mid)
	if md == null:
		return null
	if not sim.spend_sp(md.sp_cost):
		(
			action_denied
			. emit(
				"special",
				"low_sp",
				{
					"required_sp": md.sp_cost,
					"current_sp": sim.sp,
					"missing_sp": maxf(0.0, md.sp_cost - sim.sp),
					"move_name": md.move_name,
					"move_id": md.move_id,
				}
			)
		)
		return null
	sp = sim.sp
	sp_changed.emit(sim.sp, sim.max_sp)
	sim.combo_seq.clear()
	combo_sequence_changed.emit("%s (-%d SP)" % [md.move_name, int(md.sp_cost)])
	_begin_move_data(md, true)
	return md


func perform_jankie_link() -> MoveData:
	if sim.jp < sim.max_jp:
		return null
	var md := _resolve_move_by_id("m14_jankie_link")
	if md == null:
		return null
	if not sim.spend_jp(md.jp_cost):
		return null
	jp = sim.jp
	jp_changed.emit(sim.jp, sim.max_jp)
	sim.combo_seq.clear()
	combo_sequence_changed.emit("JANKIE LINK: %s!" % md.move_name)
	if not match_replay_playback and has_node("/root/EventBus"):
		var opp_id: String = opponent.fighter_id if opponent != null else ""
		get_node("/root/EventBus").emit_jankie_link_started(fighter_id, opp_id)
	_begin_move_data(md, true)
	return md


func perform_grab() -> Dictionary:
	_reset_grab_chord_buffer()
	var gdict: Dictionary = moveset.get("grab", {})
	var md := MoveData.from_dict(gdict) if not gdict.is_empty() else MoveData.new()
	md.move_id = "grab_base"
	md.kind = "grab"
	md.breaks_guard = true
	if md.damage < 50.0:
		md.damage = 135.0
	md.reach = 1.65
	if md.hitbox_extents.length_squared() <= 0.0001:
		md.hitbox_extents = GRAB_HITBOX_EXTENTS
		md.hitbox_offset = GRAB_HITBOX_OFFSET
	md.facing_arc_deg = GRAB_FACING_ARC_DEG
	sim.combo_seq.clear()
	combo_sequence_changed.emit("PRESA: %s" % md.move_name)
	_begin_move_data(md, true)
	return md.to_dict()


func _is_opponent_in_facing_arc(arc_deg: float) -> bool:
	if opponent == null or not is_instance_valid(opponent):
		return false
	if _rig_mount == null or not is_instance_valid(_rig_mount):
		return true
	var to_opp: Vector3 = opponent.global_position - global_position
	to_opp.y = 0.0
	if to_opp.length_squared() < 0.0001:
		return true
	var fwd: Vector3 = -_rig_mount.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		return true
	var cos_angle: float = fwd.normalized().dot(to_opp.normalized())
	var min_dot: float = cos(deg_to_rad(clampf(arc_deg, 15.0, 360.0) * 0.5))
	return cos_angle >= min_dot


static func _segment_to_local_box_overlaps(
	box_xf: Transform3D, half_ext: Vector3, seg_a: Vector3, seg_b: Vector3, cap_radius: float
) -> bool:
	var inv_xf: Transform3D = box_xf.affine_inverse()
	var la: Vector3 = inv_xf * seg_a
	var lb: Vector3 = inv_xf * seg_b
	var lo: float = 0.0
	var hi: float = 1.0
	for _iter in range(14):
		var m1: float = lo + (hi - lo) / 3.0
		var m2: float = hi - (hi - lo) / 3.0
		var p1: Vector3 = la.lerp(lb, m1)
		var c1: Vector3 = Vector3(
			clampf(p1.x, -half_ext.x, half_ext.x),
			clampf(p1.y, -half_ext.y, half_ext.y),
			clampf(p1.z, -half_ext.z, half_ext.z)
		)
		var d1: float = (box_xf * p1).distance_squared_to(box_xf * c1)
		var p2: Vector3 = la.lerp(lb, m2)
		var c2: Vector3 = Vector3(
			clampf(p2.x, -half_ext.x, half_ext.x),
			clampf(p2.y, -half_ext.y, half_ext.y),
			clampf(p2.z, -half_ext.z, half_ext.z)
		)
		var d2: float = (box_xf * p2).distance_squared_to(box_xf * c2)
		if d1 < d2:
			hi = m2
		else:
			lo = m1
	var best_t: float = (lo + hi) * 0.5
	var best_p: Vector3 = la.lerp(lb, best_t)
	var best_c: Vector3 = Vector3(
		clampf(best_p.x, -half_ext.x, half_ext.x),
		clampf(best_p.y, -half_ext.y, half_ext.y),
		clampf(best_p.z, -half_ext.z, half_ext.z)
	)
	return (box_xf * best_p).distance_squared_to(box_xf * best_c) <= cap_radius * cap_radius


func _hitbox_shape_intersects_hurtbox(hb_cs: CollisionShape3D, opp_cs: CollisionShape3D) -> bool:
	if hb_cs == null or opp_cs == null or hb_cs.shape == null or opp_cs.shape == null:
		return false
	var opp_cap := opp_cs.shape as CapsuleShape3D
	if opp_cap == null:
		return false
	var opp_xf: Transform3D = opp_cs.global_transform
	var opp_half_seg: float = maxf(0.0, opp_cap.height * 0.5 - opp_cap.radius)
	var opp_p0: Vector3 = opp_xf * Vector3(0.0, -opp_half_seg, 0.0)
	var opp_p1: Vector3 = opp_xf * Vector3(0.0, opp_half_seg, 0.0)
	if hb_cs.shape is BoxShape3D:
		var bs := hb_cs.shape as BoxShape3D
		return _segment_to_local_box_overlaps(hb_cs.global_transform, bs.size * 0.5, opp_p0, opp_p1, opp_cap.radius)
	if hb_cs.shape is CapsuleShape3D:
		var cap := hb_cs.shape as CapsuleShape3D
		var cap_xf: Transform3D = hb_cs.global_transform
		var cap_half_seg: float = maxf(0.0, cap.height * 0.5 - cap.radius)
		var cap_p0: Vector3 = cap_xf * Vector3(0.0, -cap_half_seg, 0.0)
		var cap_p1: Vector3 = cap_xf * Vector3(0.0, cap_half_seg, 0.0)
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(cap_p0, cap_p1, opp_p0, opp_p1)
		if closest.size() >= 2:
			var r_sum: float = cap.radius + opp_cap.radius
			return closest[0].distance_squared_to(closest[1]) <= r_sum * r_sum
	return false


func _hitbox_overlaps_opponent() -> bool:
	if _weapon_hitbox == null or not is_instance_valid(_weapon_hitbox) or not _weapon_hitbox.is_inside_tree():
		return false
	if (
		opponent == null
		or not is_instance_valid(opponent)
		or opponent._hurtbox == null
		or not is_instance_valid(opponent._hurtbox)
		or not opponent._hurtbox.is_inside_tree()
	):
		return false
	if (_weapon_hitbox.collision_mask & opponent._hurtbox.collision_layer) == 0:
		return false
	if not _weapon_hitbox.monitoring and sim.state == FighterSimulation.State.ATTACKING and sim.active_move != null:
		_weapon_hitbox.monitoring = true
	if not _weapon_hitbox.monitoring:
		return false
	_weapon_hitbox.force_update_transform()
	opponent._hurtbox.force_update_transform()
	if _weapon_hitbox.overlaps_area(opponent._hurtbox):
		return true
	var hb_cs: CollisionShape3D = _get_hitbox_collision_shape()
	if hb_cs == null or hb_cs.shape == null:
		return false
	hb_cs.force_update_transform()
	var w3d := get_world_3d()
	if w3d != null and w3d.direct_space_state != null:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = hb_cs.shape
		query.transform = hb_cs.global_transform
		query.collision_mask = _weapon_hitbox.collision_mask
		query.collide_with_areas = true
		query.collide_with_bodies = false
		var hits: Array[Dictionary] = w3d.direct_space_state.intersect_shape(query, 8)
		for hit_dict in hits:
			if hit_dict.get("collider", null) == opponent._hurtbox:
				return true
	var opp_cs: CollisionShape3D = opponent._hurtbox_col
	if opp_cs != null and is_instance_valid(opp_cs):
		opp_cs.force_update_transform()
		return _hitbox_shape_intersects_hurtbox(hb_cs, opp_cs)
	return false


func _begin_move_data(md: MoveData, heavy_sfx: bool) -> void:
	sim.active_move = md
	sim.move_elapsed = 0.0
	sim.move_duration = md.get_total_duration()
	sim.move_frame = 0
	sim.in_active_window = false
	sim.state_timer = sim.move_duration
	sim.hit_ticks_done = 0
	sim.hit_ticks_total = maxi(1, md.multi_hit)
	sim.state = FighterSimulation.State.ATTACKING
	_active_move = md.to_dict()
	_anim_override = md.anim
	_apply_move_hitbox_override(md)
	_sync_mirrors()
	AudioManager.play_sfx("slam" if heavy_sfx else "switch")
	move_triggered.emit(self, _active_move)


func _resolve_active_move(tick_idx: int, tick_total: int) -> void:
	if opponent == null or not is_instance_valid(opponent) or opponent.sim.state == FighterSimulation.State.KO:
		return
	var md := sim.active_move
	if md == null:
		return
	var kind := md.kind
	var fwd := opponent.global_position - global_position
	fwd.y = 0.0
	var dir := fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	var origin := get_weapon_tip_pos() + dir * 0.42

	if kind == "projectile":
		projectile_requested.emit(self, _active_move, origin, dir)
		AudioManager.play_sfx("plasma" if fighter_id == "aledez" else "occult")
		return
	if kind == "beam":
		var reach := md.reach if md.reach > 0.0 else 14.0
		var end_p := origin + dir * reach
		beam_requested.emit(self, _active_move, origin, end_p)
		AudioManager.play_sfx("plasma")
		if fwd.length() <= reach:
			apply_move_to_victim(_active_move, opponent, 1.0 / float(tick_total), tick_idx == tick_total)
		return
	if kind == "trap":
		trap_requested.emit(self, _active_move, opponent.global_position)
		AudioManager.play_sfx("occult")
		return
	if kind == "pull":
		var reach := md.reach if md.reach > 0.0 else 6.4
		pull_requested.emit(self, _active_move, origin, opponent.global_position + Vector3(0, 1.1, 0))
		AudioManager.play_sfx("switch")
		if fwd.length() <= reach:
			apply_move_to_victim(_active_move, opponent, 1.0 / float(tick_total), tick_idx == tick_total)
		return

	if not _is_opponent_in_facing_arc(md.facing_arc_deg):
		return
	if not _hitbox_overlaps_opponent():
		return

	# Clash / Trade check su scontri simultanei
	if (
		_clash_cooldown <= 0.0
		and opponent.sim.state == FighterSimulation.State.ATTACKING
		and opponent.sim.in_active_window
	):
		var ct := FighterSimulation.resolve_clash_or_trade(sim, opponent.sim)
		if ct == "clash":
			_clash_cooldown = 0.35
			opponent._clash_cooldown = 0.35
			var push_dir := global_position - opponent.global_position
			push_dir.y = 0.0
			if push_dir.length_squared() < 0.01:
				push_dir = Vector3.LEFT
			push_dir = push_dir.normalized()
			velocity = push_dir * 7.5
			opponent.velocity = -push_dir * 7.5
			sim.state = FighterSimulation.State.IDLE_MOVE
			sim.active_move = null
			sim.in_active_window = false
			opponent.sim.state = FighterSimulation.State.IDLE_MOVE
			opponent.sim.active_move = null
			opponent.sim.in_active_window = false
			_anim_override = ""
			opponent._anim_override = ""
			_restore_base_weapon_hitbox()
			opponent._restore_base_weapon_hitbox()
			_sync_mirrors()
			opponent._sync_mirrors()
			clash_occurred.emit(self, opponent, (global_position + opponent.global_position) * 0.5 + Vector3(0, 1.2, 0))
			return
		if ct == "trade":
			apply_move_to_victim(_active_move, opponent, (1.0 / float(tick_total)) * 0.85, tick_idx == tick_total)
			return

	if kind == "grab":
		_start_grab_hold(opponent)
	apply_move_to_victim(_active_move, opponent, 1.0 / float(tick_total), tick_idx == tick_total)


func apply_move_to_victim(
	mv: Dictionary, victim: FighterActor, dmg_scale: float = 1.0, allow_status: bool = true
) -> void:
	if victim == null or not is_instance_valid(victim) or victim.sim.state == FighterSimulation.State.KO:
		return
	var base_dmg := float(mv.get("dmg", 80.0)) * dmg_scale
	var atk_weak := 0.78 if active_statuses.has("POISON") else 1.0
	var combo_scaling := victim.sim.get_damage_scaling(victim.sim.combo_hits_taken)
	var victim_pre_state := victim.sim.state
	var victim_pre_move := victim.sim.active_move
	var victim_pre_move_frame := victim.sim.move_frame
	var kind := str(mv.get("kind", "melee"))
	var weapon_dmg_mult := 1.0
	if (
		kind != "projectile"
		and kind != "beam"
		and kind != "trap"
		and kind != "pull"
		and weapon_actor != null
		and is_instance_valid(weapon_actor)
		and weapon_actor.is_equipped()
	):
		weapon_dmg_mult = maxf(0.1, weapon_actor.damage_bonus)
	var raw_dmg := (
		base_dmg
		* (0.88 + atk_stat * 0.04)
		* _damage_mult
		* weapon_dmg_mult
		* atk_weak
		* sim.effective_modifier.atk_mult
		* combo_scaling
	)
	var curse_mult := 1.30 if victim.active_statuses.has("CURSE") else 1.0
	var breaks_guard := bool(mv.get("breaks_guard", false)) or kind == "grab"
	var hits_low := bool(mv.get("hits_low", false))
	var victim_blocking := (
		(victim._is_blocking or victim.sim.state == FighterSimulation.State.BLOCKING)
		and not victim.active_statuses.has("ARMOR_BREAK")
		and victim.sim.state != FighterSimulation.State.GUARD_BROKEN
	)
	var is_blocked := victim_blocking and not breaks_guard and not hits_low
	var def_denom := maxf(0.55, (0.90 + victim.def_stat * 0.03) * victim.sim.effective_modifier.def_mult)
	var final_dmg := (raw_dmg * curse_mult) / def_denom

	if (
		victim.sim.state == FighterSimulation.State.ATTACKING
		and bool(victim._active_move.get("super_armor", false))
		and not breaks_guard
	):
		final_dmg *= 0.50

	var mv_sp_gain := float(mv.get("sp_gain", 10.0)) * dmg_scale
	var mv_jp_gain := float(mv.get("jp_gain", 10.0)) * dmg_scale

	if is_blocked:
		final_dmg *= 0.18
		add_sp(mv_sp_gain * 0.45)
		victim.add_sp(5.0)
	else:
		if victim_blocking and breaks_guard:
			victim._enter_guard_broken()
		sim.combo_hits_dealt += 1
		combo_hits = sim.combo_hits_dealt
		if sim.combo_hits_dealt <= 1:
			_combo_damage_accum = final_dmg
		else:
			_combo_damage_accum += final_dmg
		sim.combo_reset_timer = 2.4
		victim.sim.combo_hits_taken += 1
		add_sp(mv_sp_gain)
		add_jp(mv_jp_gain)
		victim.add_sp(3.5)
		victim.add_jp(4.5)
		var heal_amt := float(mv.get("heal_self", 0.0)) * dmg_scale
		if heal_amt > 0.0:
			sim.hp = minf(sim.max_hp, sim.hp + heal_amt)
			hp = sim.hp
			hp_changed.emit(sim.hp, sim.max_hp)
		if not is_ai and not match_replay_playback:
			GameState.register_combo(sim.combo_hits_dealt)
			GameState.record_char_hit(fighter_id, 1)
			GameState.record_combo_damage(int(roundf(_combo_damage_accum)))

	var applied_status := ""
	if allow_status:
		if not is_blocked:
			var eff := str(mv.get("effect", ""))
			var chance := float(mv.get("effect_chance", 0.0))
			if not eff.is_empty() and randf() <= chance:
				victim.apply_status(eff)
				applied_status = eff
		elif breaks_guard:
			victim.apply_status("ARMOR_BREAK")
			applied_status = "ARMOR_BREAK"

	var knock := float(mv.get("knock", 5.5))
	var launch_v := float(mv.get("launch", 0.0))
	var hard_kd := bool(mv.get("hard_knockdown", false))
	var hit_stun_s := maxf(0.14, float(mv.get("hit_stun_frames", 18)) / FighterSimulation.FRAME_RATE)
	var block_stun_s := maxf(0.10, float(mv.get("block_stun_frames", 10)) / FighterSimulation.FRAME_RATE)
	var is_pull := kind == "pull" or bool(mv.get("pull_victim", false))
	if is_pull:
		knock = -absf(knock) if knock >= 0.0 else knock

	var will_ko := victim.sim.hp - final_dmg <= 0.0
	var mv_raw_dmg := float(mv.get("dmg", 0.0))
	var is_super := bool(mv.get("is_jankie_link", false)) or mv_raw_dmg >= 200.0
	var is_finisher := (
		will_ko and (bool(mv.get("is_jankie_link", false)) or mv_raw_dmg >= 140.0 or sim.combo_hits_dealt >= 3)
	)
	var is_heavy := mv_raw_dmg >= 110.0 or knock >= 7.5
	var hit_strength := "finisher" if (is_finisher or is_super) else ("heavy" if is_heavy else "light")
	victim.receive_damage(
		final_dmg,
		global_position,
		knock,
		launch_v,
		is_blocked,
		is_pull,
		hit_stun_s,
		block_stun_s,
		hard_kd,
		hits_low,
		hit_strength
	)
	if is_blocked and victim.sim.state != FighterSimulation.State.KO:
		var guard_drain := clampf(base_dmg * 0.28, 6.0, 45.0)
		victim._set_guard_meter(victim.sim.guard_meter - guard_drain)
		if victim.sim.guard_meter <= 0.0:
			victim._enter_guard_broken()
	if not is_blocked and weapon_actor != null and is_instance_valid(weapon_actor) and weapon_actor.is_equipped():
		weapon_actor.play_impact_sfx(victim.global_position + Vector3(0.0, 1.15, 0.0))
	var hit_classification := ""
	if not is_blocked:
		if victim_pre_state == FighterSimulation.State.GUARD_BROKEN:
			hit_classification = "punish"
		elif victim_pre_state == FighterSimulation.State.ATTACKING:
			if victim_pre_move != null:
				var victim_end_f: int = victim_pre_move.startup_frames + victim_pre_move.active_frames
				hit_classification = "counter" if victim_pre_move_frame < victim_end_f else "punish"
			else:
				hit_classification = "counter"
	last_hit_combo_scaling = combo_scaling
	last_hit_classification = hit_classification
	attack_landed.emit(self, victim, final_dmg, mv, is_blocked, is_finisher, applied_status)
	hit_telemetry_recorded.emit(self, victim, combo_scaling, hit_classification, is_blocked)
	if not match_replay_playback and has_node("/root/EventBus"):
		get_node("/root/EventBus").emit_move_landed(
			fighter_id, victim.fighter_id, str(mv.get("id", "")), final_dmg, is_blocked, is_finisher
		)


func receive_damage(
	amount: float,
	from_pos: Vector3,
	knock: float,
	launch: float,
	blocked: bool,
	pull_victim: bool = false,
	hit_stun_sec: float = 0.28,
	block_stun_sec: float = 0.16,
	hard_knockdown: bool = false,
	hits_low: bool = false,
	impact_strength: String = ""
) -> void:
	if sim.invuln_timer > 0.0 or sim.state == FighterSimulation.State.KO:
		return
	if training_mode:
		sim.hp = maxf(1.0, sim.hp - amount)
		_training_idle_regen_timer = 1.6
		if is_ai and training_dummy_mode == "counter":
			_counter_pending = true
			_counter_delay = 0.14
		elif is_ai and training_dummy_mode == "guard_after_first":
			_guard_after_first_armed = true
			_guard_after_first_idle_timer = 0.75
		if (
			is_ai
			and not blocked
			and training_reversal_mode != "continuous"
			and training_recorder != null
			and training_recorder.is_playing()
		):
			training_recorder.stop_playback()
	else:
		sim.hp = maxf(0.0, sim.hp - amount)
	hp = sim.hp
	hp_changed.emit(sim.hp, sim.max_hp)
	var raw_flash := 0.25 if blocked else 1.0
	_hit_flash = minf(raw_flash, 0.20) if GameState.reduce_flash_enabled else raw_flash
	CharacterModelBuilder.set_hit_flash(_rig, _hit_flash)

	var resolved_strength := impact_strength
	if resolved_strength.is_empty():
		resolved_strength = (
			"finisher" if amount >= 200.0 else ("heavy" if (amount >= 110.0 or knock >= 7.5) else "light")
		)
	var impact_side := 0.0
	var to_from := from_pos - global_position
	to_from.y = 0.0
	if to_from.length_squared() > 0.001:
		var right_axis := (
			_rig_mount.global_transform.basis.x
			if (_rig_mount != null and is_instance_valid(_rig_mount))
			else Vector3.RIGHT
		)
		right_axis.y = 0.0
		right_axis = right_axis.normalized() if right_axis.length_squared() > 0.001 else Vector3.RIGHT
		impact_side = clampf(to_from.normalized().dot(right_axis), -1.0, 1.0)

	var has_armor := sim.state == FighterSimulation.State.ATTACKING and bool(_active_move.get("super_armor", false))
	var push := global_position - from_pos
	push.y = 0.0
	if push.length() > 0.05:
		push = push.normalized()
		if pull_victim and not blocked:
			velocity.x = -push.x * absf(knock)
			velocity.z = -push.z * absf(knock)
		else:
			var mult := 0.22 if has_armor else (0.35 if blocked else 1.0)
			velocity.x = push.x * knock * mult
			velocity.z = push.z * knock * mult

	if sim.hp <= 0.0:
		_trigger_ko()
		return

	if blocked:
		sim.state_timer = maxf(sim.state_timer, block_stun_sec)
		_guard_recoil = 1.0 if resolved_strength != "light" else 0.70
		_guard_recoil_decay = 1.0 / maxf(0.08, block_stun_sec)
		_block_recoil = clampf(0.55 + absf(knock) * 0.05, 0.65, 1.0)
		_block_recoil_decay = _block_recoil / maxf(0.08, block_stun_sec * 0.95)
		_hit_reaction_meta["impact_side"] = impact_side
		_hit_reaction_meta["strength"] = resolved_strength
		AudioManager.play_sfx("ui_beep")
		return

	if sim.state == FighterSimulation.State.GRABBED:
		AudioManager.play_sfx("hit")
		return

	if not has_armor:
		if hard_knockdown:
			_enter_grounded_wakeup()
			AudioManager.play_sfx("slam")
			return
		_hit_intensity = clampf(0.65 + (amount / 160.0) * 0.55 + (absf(knock) / 14.0) * 0.30, 0.65, 1.75)
		var eff_launch := launch * sim.get_launch_scaling(sim.juggle_hits) if launch > 0.0 else 0.0
		if eff_launch > 0.0 or (not is_on_floor() and sim.state == FighterSimulation.State.AIRBORNE_JUGGLED):
			if eff_launch > 0.0:
				velocity.y = eff_launch
			sim.juggle_hits += 1
			sim.state = FighterSimulation.State.AIRBORNE_JUGGLED
			sim.state_timer = maxf(0.45, hit_stun_sec)
			_hit_airborne = true
			_hit_reaction_meta = {
				"airborne": true,
				"hits_low": hits_low,
				"impact_side": impact_side,
				"strength": resolved_strength,
				"stun_duration": sim.state_timer,
			}
			_anim_override = "hit_air"
		elif sim.state != FighterSimulation.State.GRABBED and sim.state != FighterSimulation.State.GUARD_BROKEN:
			sim.state = FighterSimulation.State.HITSTUN
			sim.state_timer = maxf(sim.state_timer, hit_stun_sec)
			_hit_airborne = not is_on_floor()
			_hit_reaction_meta = {
				"airborne": false,
				"hits_low": hits_low,
				"impact_side": impact_side,
				"strength": resolved_strength,
				"stun_duration": sim.state_timer,
			}
			if hits_low:
				_anim_override = "hit_low"
			elif resolved_strength == "heavy" or resolved_strength == "finisher":
				_anim_override = "hit_heavy"
			else:
				_anim_override = "hit_light"
		_sync_mirrors()
		AudioManager.play_sfx("hit")
	else:
		AudioManager.play_sfx("ui_beep")
