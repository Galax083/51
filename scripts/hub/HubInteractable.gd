class_name HubInteractable
extends Area3D

## Componente interattivo modulare radiale basato su Area3D (`Alpha 0.2`).
## Collegato a porte, terminali e stazioni di SlugBunkerHub.tscn.

signal player_entered(interactable: HubInteractable)
signal player_exited(interactable: HubInteractable)
signal interacted(interactable: HubInteractable)

@export var interact_id: String = ""
@export var display_title: String = "Terminale"
@export var subtitle: String = ""
@export var sector_label: String = "SETTORE"
@export var is_sealed: bool = false
@export var sealed_message: String = ""
@export var target_overlay: String = ""
@export var target_scene: String = ""
@export var accent_color: Color = Color("#34d97b")
@export var radius: float = 3.2
@export var anchor_position: Vector3 = Vector3.ZERO
@export var anchor_yaw: float = 0.0

var is_active: bool = false

var _rim_light: OmniLight3D = null
var _holo_marker: Node3D = null
var _holo_base_y: float = 2.65
var _pulse_time: float = 0.0
var _warn_beacon: OmniLight3D = null
var _crt_mat: StandardMaterial3D = null
var _shake_target: Node3D = null
var _shake_base_pos: Vector3 = Vector3.ZERO
var _shake_tween: Tween = null
var _warn_phase: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = CollisionLayers.PLAYER_BODY
	monitoring = true
	monitorable = false
	_ensure_trigger_shape()
	_ensure_rim_light()
	_ensure_holo_marker()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", _on_settings_changed):
			gs.connect("settings_changed", _on_settings_changed)
	_apply_motion_state()


func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", _on_settings_changed):
			gs.disconnect("settings_changed", _on_settings_changed)


func _is_reduce_motion_enabled() -> bool:
	return has_node("/root/GameState") and bool(get_node("/root/GameState").get("reduce_motion_enabled"))


func _on_settings_changed() -> void:
	_apply_motion_state()


func _apply_motion_state() -> void:
	var reduce_motion: bool = _is_reduce_motion_enabled()
	if reduce_motion:
		if _warn_beacon != null and is_instance_valid(_warn_beacon):
			_warn_beacon.light_energy = 0.35
		if _crt_mat != null:
			_crt_mat.uv1_offset = Vector3.ZERO
		if _rim_light != null and is_instance_valid(_rim_light):
			_rim_light.light_energy = 2.1 if is_active else 0.0
		if _holo_marker != null and is_instance_valid(_holo_marker):
			_holo_marker.position.y = _holo_base_y
		set_process(false)
	else:
		set_process(is_active or is_sealed)


func _ensure_trigger_shape() -> void:
	var existing: CollisionShape3D = get_node_or_null("InteractShape") as CollisionShape3D
	if existing != null:
		return
	var col := CollisionShape3D.new()
	col.name = "InteractShape"
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 3.4
	col.shape = cyl
	col.position = Vector3(0.0, 1.5, 0.0)
	add_child(col)


func _ensure_rim_light() -> void:
	_rim_light = get_node_or_null("RimLight") as OmniLight3D
	if _rim_light != null:
		return
	_rim_light = OmniLight3D.new()
	_rim_light.name = "RimLight"
	_rim_light.position = Vector3(0.0, 2.35, 0.0)
	_rim_light.light_color = Color("#ff3b5c") if is_sealed else accent_color
	_rim_light.light_energy = 0.0
	_rim_light.omni_range = 6.2
	_rim_light.shadow_enabled = false
	_rim_light.visible = false
	add_child(_rim_light)


func _ensure_holo_marker() -> void:
	_holo_marker = get_node_or_null("HoloMarker") as Node3D
	if _holo_marker != null:
		_holo_base_y = _holo_marker.position.y
		return
	_holo_marker = Node3D.new()
	_holo_marker.name = "HoloMarker"
	_holo_marker.position = Vector3(0.0, _holo_base_y, 0.0)
	_holo_marker.visible = false

	var lbl := Label3D.new()
	lbl.name = "HoloLabel"
	lbl.text = "SIGILLATO" if is_sealed else "◆"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 28 if is_sealed else 38
	lbl.outline_size = 8
	lbl.modulate = Color("#ff3b5c") if is_sealed else accent_color
	_holo_marker.add_child(lbl)
	add_child(_holo_marker)


func set_sealed_visuals(shake_target: Node3D, warn_beacon: OmniLight3D, crt_mat: StandardMaterial3D) -> void:
	_shake_target = shake_target
	if _shake_target != null:
		_shake_base_pos = _shake_target.position
	_warn_beacon = warn_beacon
	_crt_mat = crt_mat
	_apply_motion_state()


func play_denied_feedback() -> void:
	if has_node("/root/AudioManager"):
		get_node("/root/AudioManager").call("play_sfx", "glitch")
	if _is_reduce_motion_enabled():
		return
	if _shake_target == null or not is_instance_valid(_shake_target):
		return
	if _shake_tween != null and is_instance_valid(_shake_tween):
		_shake_tween.kill()
	_shake_target.position = _shake_base_pos
	_shake_tween = create_tween()
	_shake_tween.tween_property(_shake_target, "position", _shake_base_pos + Vector3(0.06, 0.015, 0.0), 0.04)
	_shake_tween.tween_property(_shake_target, "position", _shake_base_pos + Vector3(-0.06, -0.015, 0.0), 0.04)
	_shake_tween.tween_property(_shake_target, "position", _shake_base_pos + Vector3(0.04, 0.0, 0.0), 0.04)
	_shake_tween.tween_property(_shake_target, "position", _shake_base_pos, 0.04)


func trigger_interact() -> void:
	interacted.emit(self)


func _set_visual_active(active: bool) -> void:
	is_active = active
	if _rim_light != null:
		_rim_light.visible = active
		_rim_light.light_energy = 2.4 if active else 0.0
	if _holo_marker != null:
		_holo_marker.visible = active
		if not active:
			_holo_marker.position.y = _holo_base_y
	_apply_motion_state()


func _process(delta: float) -> void:
	if _is_reduce_motion_enabled():
		set_process(false)
		return
	if is_active:
		_pulse_time += delta
		if _rim_light != null:
			_rim_light.light_energy = 2.1 + sin(_pulse_time * 4.5) * 0.45
		if _holo_marker != null:
			_holo_marker.position.y = _holo_base_y + sin(_pulse_time * 3.2) * 0.14
	if is_sealed:
		_warn_phase += delta
		if _warn_beacon != null:
			var blink: float = 1.85 if fmod(_warn_phase, 1.3) < 0.42 else 0.15
			_warn_beacon.light_energy = blink
		if _crt_mat != null:
			_crt_mat.uv1_offset.y = fmod(_warn_phase * 2.7, 1.0)
			_crt_mat.uv1_offset.x = sin(_warn_phase * 17.0) * 0.08


func _on_body_entered(body: Node3D) -> void:
	if body is HubPlayerController:
		_set_visual_active(true)
		player_entered.emit(self)


func _on_body_exited(body: Node3D) -> void:
	if body is HubPlayerController:
		_set_visual_active(false)
		player_exited.emit(self)
