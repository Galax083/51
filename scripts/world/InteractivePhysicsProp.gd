class_name InteractivePhysicsProp
extends RigidBody3D

## Oggetto 3D fisico e distruttibile (RigidBody3D) per Nuovo Mondo e Prologo Bunker Slug.
## Tipi supportati: "crate" (cassa di legno che si frantuma in 6 schegge fisiche),
## "explosive_barrel" (barile infiammabile con esplosione a catena e onda d'urto),
## "barricade" (barriera stradale pesante in cemento/acciaio).

signal destroyed(prop_kind: String, world_pos: Vector3)

var prop_kind: String = "crate"
var max_hp: float = 20.0
var hp: float = 20.0
var _dead: bool = false

func setup(kind: String, pos: Vector3, scale_val: float = 1.0) -> void:
	prop_kind = kind
	position = pos
	add_to_group("physics_props")
	contact_monitor = true
	max_contacts_reported = 4

	var col := CollisionShape3D.new()
	var model: Node3D
	match kind:
		"explosive_barrel":
			mass = 26.0
			max_hp = 18.0
			hp = 18.0
			set_meta("explosive", true)
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.42 * scale_val
			cyl.height = 1.18 * scale_val
			col.shape = cyl
			col.position = Vector3(0, 0.59 * scale_val, 0)
			model = CharacterModelBuilder.instantiate_prop("fuel_barrel", Vector3.ONE * scale_val)
		"barricade":
			mass = 48.0
			max_hp = 90.0
			hp = 90.0
			var bm := BoxShape3D.new()
			bm.size = Vector3(2.4 * scale_val, 0.96 * scale_val, 0.58 * scale_val)
			col.shape = bm
			col.position = Vector3(0, 0.48 * scale_val, 0)
			model = CharacterModelBuilder.instantiate_prop("concrete_ruin", Vector3(0.45 * scale_val, 0.36 * scale_val, 0.38 * scale_val))
			model.position = Vector3(0, -0.05, 0)
		_: # crate
			prop_kind = "crate"
			mass = 18.0
			max_hp = 16.0
			hp = 16.0
			var bx := BoxShape3D.new()
			bx.size = Vector3(1.12 * scale_val, 1.12 * scale_val, 1.12 * scale_val)
			col.shape = bx
			col.position = Vector3(0, 0.56 * scale_val, 0)
			model = CharacterModelBuilder.instantiate_prop("wood_crate", Vector3.ONE * scale_val)

	add_child(col)
	add_child(model)
	linear_damp = 0.65
	angular_damp = 0.85

func trigger_explode() -> void:
	_shatter_or_explode()

func take_damage(amount: float, impulse: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	if impulse.length_squared() > 0.01:
		apply_central_impulse(impulse)
	hp -= amount
	AudioManager.play_sfx("hit")
	if hp <= 0.0:
		_shatter_or_explode()

func take_impact(impact_speed: float, impulse: Vector3) -> void:
	if _dead:
		return
	if impulse.length_squared() > 0.01:
		apply_central_impulse(impulse)
	if impact_speed >= 8.0:
		take_damage(impact_speed * 2.1, Vector3.ZERO)

func _shatter_or_explode() -> void:
	if _dead:
		return
	_dead = true
	var wp := global_position + Vector3(0, 0.55, 0)
	var parent := get_parent()
	destroyed.emit(prop_kind, wp)

	if parent != null:
		if prop_kind == "explosive_barrel":
			_spawn_explosion(parent, wp)
		else:
			_spawn_wood_chunks(parent, wp, 6 if prop_kind == "crate" else 4)
	queue_free()

func _spawn_wood_chunks(parent: Node, origin: Vector3, count: int) -> void:
	AudioManager.play_sfx("slam")
	var col := Color("#8a5d32") if prop_kind == "crate" else Color("#5e646a")
	var mat := CharacterModelBuilder.make_pbr_mat(col, 0.82, 0.05, false)
	for i in range(count):
		var rb := RigidBody3D.new()
		rb.mass = 2.0
		rb.position = origin + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.35), randf_range(-0.4, 0.4))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var sz := Vector3(randf_range(0.28, 0.52), randf_range(0.10, 0.22), randf_range(0.16, 0.34))
		bs.size = sz
		cs.shape = bs
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		rb.add_child(mi)
		parent.add_child(rb)
		rb.apply_central_impulse(Vector3(randf_range(-5.5, 5.5), randf_range(4.2, 8.2), randf_range(-5.5, 5.5)))
		rb.apply_torque_impulse(Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)))
		parent.get_tree().create_timer(4.5).timeout.connect(func():
			if is_instance_valid(rb):
				rb.queue_free()
		)

func _spawn_explosion(parent: Node, origin: Vector3) -> void:
	AudioManager.play_sfx("fatality")
	# Onda d'urto e impulso radiale su altri oggetti fisici (reazione a catena)
	for node in parent.get_tree().get_nodes_in_group("physics_props"):
		if node == self or not is_instance_valid(node) or not (node is RigidBody3D):
			continue
		var rb := node as RigidBody3D
		var delta_v := rb.global_position - origin
		var d := delta_v.length()
		if d < 8.5 and d > 0.05:
			var falloff := 1.0 - (d / 8.5)
			var imp := (delta_v.normalized() + Vector3(0, 0.55, 0)).normalized() * (240.0 * falloff)
			if rb.has_method("take_damage"):
				rb.call_deferred("take_damage", 24.0 * falloff, imp)
			else:
				rb.apply_central_impulse(imp)

	# Fireball HDR + luce arancione + anello espansivo temporanei
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.65
	sm.height = 3.3
	ball.mesh = sm
	ball.position = origin
	ball.material_override = CharacterModelBuilder.make_pbr_mat(Color("#ff7b1c"), 0.12, 0.0, false, Color("#ff4714"), 7.5)
	parent.add_child(ball)

	var light := OmniLight3D.new()
	light.light_color = Color("#ff8822")
	light.light_energy = 14.0
	light.omni_range = 16.0
	light.position = origin + Vector3(0, 0.6, 0)
	parent.add_child(light)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.0
	tm.outer_radius = 1.35
	ring.mesh = tm
	ring.position = Vector3(origin.x, origin.y - 0.3, origin.z)
	ring.material_override = CharacterModelBuilder.make_pbr_mat(Color("#ffb833"), 0.15, 0.0, false, Color("#ff7b1c"), 5.5)
	parent.add_child(ring)

	var tw := parent.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ball, "scale", Vector3(2.8, 2.8, 2.8), 0.34)
	tw.tween_property(ring, "scale", Vector3(6.5, 0.4, 6.5), 0.45)
	tw.tween_property(light, "light_energy", 0.0, 0.55)
	tw.finished.connect(func():
		if is_instance_valid(ball): ball.queue_free()
		if is_instance_valid(ring): ring.queue_free()
		if is_instance_valid(light): light.queue_free()
	)
