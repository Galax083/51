class_name DebugGizmos3D
extends Node3D

## Overlay wireframe 3D unshaded via singolo ImmediateMesh (`SLA Debug Suite`).
## Disabilitato di default (`visible = false`, `_process` spento, costo ~0).

const SPAWN_CLEAR_RADIUS_M: float = 2.4
const KILL_ZONE_Y: float = -2.0
const SOCKET_AXIS_LEN: float = 0.18
const CIRCLE_SEGMENTS: int = 24
const STANDARD_SOCKETS: Array[String] = [
	"Socket_Hand_R",
	"Socket_Hand_L",
	"Socket_Back",
	"Socket_Hip_R",
	"Socket_Hip_L",
]

const COL_HITBOX: Color = Color(1.0, 0.18, 0.18, 0.95)
const COL_HURTBOX: Color = Color(0.20, 0.95, 0.35, 0.90)
const COL_PUSHBOX: Color = Color(1.0, 0.85, 0.20, 0.90)
const COL_VFX_SEG: Color = Color(0.15, 0.92, 1.0, 1.0)
const COL_SPAWN_CLEAR: Color = Color(1.0, 0.55, 0.12, 0.72)
const COL_KILL_ZONE: Color = Color(0.95, 0.18, 0.18, 0.42)
const COL_BOUNDS: Color = Color(0.20, 0.78, 1.0, 0.82)
const COL_AXIS_X: Color = Color(1.0, 0.22, 0.22, 0.95)
const COL_AXIS_Y: Color = Color(0.22, 1.0, 0.30, 0.95)
const COL_AXIS_Z: Color = Color(0.24, 0.55, 1.0, 0.95)

var _enabled: bool = false
var _mesh_instance: MeshInstance3D = null
var _imm: ImmediateMesh = null
var _mat: StandardMaterial3D = null
var _walk_stack: Array[Node] = []
var _fighters_buf: Array[FighterActor] = []
var _pts: PackedVector3Array = PackedVector3Array()
var _cols: PackedColorArray = PackedColorArray()
var _vert_count: int = 0
var _cos_tbl: PackedFloat32Array = PackedFloat32Array()
var _sin_tbl: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	name = "DebugGizmos3D"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_trig_tables()
	_imm = ImmediateMesh.new()
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.vertex_color_use_as_albedo = true
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "DebugGizmosMesh"
	_mesh_instance.mesh = _imm
	_mesh_instance.material_override = _mat
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_instance)

	_pts.resize(2048)
	_cols.resize(2048)
	visible = false
	set_process(false)


func _build_trig_tables() -> void:
	_cos_tbl.resize(CIRCLE_SEGMENTS + 1)
	_sin_tbl.resize(CIRCLE_SEGMENTS + 1)
	for i: int in range(CIRCLE_SEGMENTS + 1):
		var ang: float = TAU * float(i) / float(CIRCLE_SEGMENTS)
		_cos_tbl[i] = cos(ang)
		_sin_tbl[i] = sin(ang)


func is_enabled() -> bool:
	return _enabled


func set_enabled(on: bool) -> void:
	_enabled = on
	visible = on
	set_process(on)
	if not on and _imm != null:
		_imm.clear_surfaces()


func toggle() -> bool:
	set_enabled(not _enabled)
	return _enabled


func _process(_delta: float) -> void:
	if not _enabled or _imm == null:
		return
	_imm.clear_surfaces()
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return

	_vert_count = 0
	_collect_fighters(tree.current_scene)

	var bounds_radius: float = 0.0
	var bounds_rect: Vector2 = Vector2.ZERO
	if not _fighters_buf.is_empty():
		var ref_f: FighterActor = _fighters_buf[0]
		bounds_radius = ref_f.bounds_radius
		bounds_rect = ref_f.bounds_rect
		for f: FighterActor in _fighters_buf:
			_queue_fighter_gizmos(f)
		_queue_arena_gizmos(bounds_radius, bounds_rect, true)
	else:
		_queue_arena_gizmos(8.8, Vector2.ZERO, false)

	if _vert_count <= 0:
		return
	_imm.surface_begin(Mesh.PRIMITIVE_LINES, _mat)
	for i: int in range(_vert_count):
		_imm.surface_set_color(_cols[i])
		_imm.surface_add_vertex(_pts[i])
	_imm.surface_end()


func _collect_fighters(scene_root: Node) -> void:
	_fighters_buf.clear()
	_walk_stack.clear()
	_walk_stack.append(scene_root)
	while not _walk_stack.is_empty():
		var n: Node = _walk_stack.pop_back()
		if not is_instance_valid(n):
			continue
		if n is FighterActor:
			_fighters_buf.append(n as FighterActor)
		var cc: int = n.get_child_count()
		for i: int in range(cc):
			_walk_stack.append(n.get_child(i))


func _push_line(a: Vector3, b: Vector3, col: Color) -> void:
	if not a.is_finite() or not b.is_finite():
		return
	var cap: int = _pts.size()
	if _vert_count + 2 > cap:
		var new_cap: int = cap * 2
		_pts.resize(new_cap)
		_cols.resize(new_cap)
	_pts[_vert_count] = a
	_cols[_vert_count] = col
	_pts[_vert_count + 1] = b
	_cols[_vert_count + 1] = col
	_vert_count += 2


func _queue_box(xf: Transform3D, half_ext: Vector3, col: Color) -> void:
	var hx: float = half_ext.x
	var hy: float = half_ext.y
	var hz: float = half_ext.z
	var c0: Vector3 = xf * Vector3(-hx, -hy, -hz)
	var c1: Vector3 = xf * Vector3(hx, -hy, -hz)
	var c2: Vector3 = xf * Vector3(hx, -hy, hz)
	var c3: Vector3 = xf * Vector3(-hx, -hy, hz)
	var c4: Vector3 = xf * Vector3(-hx, hy, -hz)
	var c5: Vector3 = xf * Vector3(hx, hy, -hz)
	var c6: Vector3 = xf * Vector3(hx, hy, hz)
	var c7: Vector3 = xf * Vector3(-hx, hy, hz)
	_push_line(c0, c1, col)
	_push_line(c1, c2, col)
	_push_line(c2, c3, col)
	_push_line(c3, c0, col)
	_push_line(c4, c5, col)
	_push_line(c5, c6, col)
	_push_line(c6, c7, col)
	_push_line(c7, c4, col)
	_push_line(c0, c4, col)
	_push_line(c1, c5, col)
	_push_line(c2, c6, col)
	_push_line(c3, c7, col)


func _queue_circle_xz(center: Vector3, radius: float, col: Color) -> void:
	if radius <= 0.01:
		return
	for i: int in range(CIRCLE_SEGMENTS):
		var a: Vector3 = Vector3(center.x + _cos_tbl[i] * radius, center.y, center.z + _sin_tbl[i] * radius)
		var b: Vector3 = Vector3(center.x + _cos_tbl[i + 1] * radius, center.y, center.z + _sin_tbl[i + 1] * radius)
		_push_line(a, b, col)


func _queue_capsule_approx(center_xf: Transform3D, radius: float, total_height: float, col: Color) -> void:
	var half_h: float = maxf(0.1, total_height * 0.5)
	var base: Vector3 = center_xf.origin
	_queue_circle_xz(Vector3(base.x, base.y - half_h + radius * 0.25, base.z), radius, col)
	_queue_circle_xz(Vector3(base.x, base.y, base.z), radius, col)
	_queue_circle_xz(Vector3(base.x, base.y + half_h - radius * 0.25, base.z), radius, col)
	for i: int in range(0, CIRCLE_SEGMENTS, 6):
		var ox: float = _cos_tbl[i] * radius
		var oz: float = _sin_tbl[i] * radius
		_push_line(
			Vector3(base.x + ox, base.y - half_h + radius * 0.25, base.z + oz),
			Vector3(base.x + ox, base.y + half_h - radius * 0.25, base.z + oz),
			col
		)


func _queue_axes(xf: Transform3D, axis_len: float) -> void:
	var o: Vector3 = xf.origin
	var b: Basis = xf.basis.orthonormalized()
	_push_line(o, o + b.x * axis_len, COL_AXIS_X)
	_push_line(o, o + b.y * axis_len, COL_AXIS_Y)
	_push_line(o, o + b.z * axis_len, COL_AXIS_Z)


func _queue_fighter_gizmos(f: FighterActor) -> void:
	if f == null or not is_instance_valid(f):
		return
	var base_pos: Vector3 = f.global_position
	var push_xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(base_pos.x, base_pos.y + 0.86, base_pos.z))
	_queue_capsule_approx(push_xf, 0.38, 1.72, COL_PUSHBOX)

	var hurtbox: Area3D = f.get_hurtbox()
	if hurtbox != null and is_instance_valid(hurtbox):
		var hb_xf: Transform3D = Transform3D(
			Basis.IDENTITY,
			Vector3(hurtbox.global_position.x, hurtbox.global_position.y + 0.88, hurtbox.global_position.z)
		)
		_queue_capsule_approx(hb_xf, 0.44, 1.76, COL_HURTBOX)

	var weapon_hb: Area3D = f.get_weapon_hitbox()
	if weapon_hb != null and is_instance_valid(weapon_hb):
		var is_active: bool = weapon_hb.monitoring or (f.sim != null and f.sim.in_active_window)
		if is_active:
			_queue_box(weapon_hb.global_transform, Vector3(0.32, 0.32, 0.52), COL_HITBOX)

	if f.has_method("get_standard_sockets"):
		var sockets_var: Variant = f.call("get_standard_sockets")
		if sockets_var is Dictionary:
			var sockets: Dictionary = sockets_var as Dictionary
			for socket_name: String in STANDARD_SOCKETS:
				var sock_node: Variant = sockets.get(socket_name, null)
				if sock_node is Node3D and is_instance_valid(sock_node):
					_queue_axes((sock_node as Node3D).global_transform, SOCKET_AXIS_LEN)
	else:
		var grab_sock: Node3D = f.get_grab_socket()
		if grab_sock != null and is_instance_valid(grab_sock):
			_queue_axes(grab_sock.global_transform, SOCKET_AXIS_LEN)

	if f.has_method("get_weapon_debug_state"):
		var wstate_var: Variant = f.call("get_weapon_debug_state")
		if wstate_var is Dictionary:
			var wstate: Dictionary = wstate_var as Dictionary
			var base_v: Variant = wstate.get("vfx_base_global", null)
			var tip_v: Variant = wstate.get("vfx_tip_global", null)
			if base_v is Vector3 and tip_v is Vector3:
				_push_line(base_v as Vector3, tip_v as Vector3, COL_VFX_SEG)
	else:
		var tip_pos: Vector3 = f.get_weapon_tip_pos()
		if tip_pos.distance_squared_to(base_pos + Vector3(0.0, 1.1, 0.0)) > 0.01:
			_push_line(base_pos + Vector3(0.0, 1.1, 0.0), tip_pos, COL_VFX_SEG)


func _queue_arena_gizmos(bounds_radius: float, bounds_rect: Vector2, has_fighters: bool) -> void:
	if has_fighters:
		_queue_circle_xz(Vector3(-2.8, 0.04, 0.0), SPAWN_CLEAR_RADIUS_M, COL_SPAWN_CLEAR)
		_queue_circle_xz(Vector3(2.8, 0.04, 0.0), SPAWN_CLEAR_RADIUS_M, COL_SPAWN_CLEAR)
	else:
		_queue_circle_xz(Vector3(0.0, 0.04, 0.0), SPAWN_CLEAR_RADIUS_M, COL_SPAWN_CLEAR)

	var half_x: float = bounds_rect.x if bounds_rect.x > 0.5 else maxf(bounds_radius, 6.0)
	var half_z: float = bounds_rect.y if bounds_rect.y > 0.5 else maxf(bounds_radius, 6.0)

	# Perimetro bounds arena (y = 0.08)
	if bounds_rect.x > 0.5 and bounds_rect.y > 0.5:
		var p0: Vector3 = Vector3(-half_x, 0.08, -half_z)
		var p1: Vector3 = Vector3(half_x, 0.08, -half_z)
		var p2: Vector3 = Vector3(half_x, 0.08, half_z)
		var p3: Vector3 = Vector3(-half_x, 0.08, half_z)
		_push_line(p0, p1, COL_BOUNDS)
		_push_line(p1, p2, COL_BOUNDS)
		_push_line(p2, p3, COL_BOUNDS)
		_push_line(p3, p0, COL_BOUNDS)
	else:
		_queue_circle_xz(Vector3(0.0, 0.08, 0.0), maxf(bounds_radius, 6.0), COL_BOUNDS)

	# Griglia kill-zone y = -2.0
	var gx: float = half_x + 2.0
	var gz: float = half_z + 2.0
	var steps: int = 4
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var x: float = lerpf(-gx, gx, t)
		var z: float = lerpf(-gz, gz, t)
		_push_line(Vector3(x, KILL_ZONE_Y, -gz), Vector3(x, KILL_ZONE_Y, gz), COL_KILL_ZONE)
		_push_line(Vector3(-gx, KILL_ZONE_Y, z), Vector3(gx, KILL_ZONE_Y, z), COL_KILL_ZONE)
