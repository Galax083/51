class_name VfxPool
extends Node3D

## Libreria VFX a pool (v1.10): particelle GPU e Decal riutilizzati, shader pre-warming.

const SHADER_PATHS: Array[String] = [
	"res://assets/library/vfx/vfx_slash_arc.gdshader",
	"res://assets/library/vfx/vfx_energy_beam.gdshader",
	"res://assets/library/vfx/vfx_shockwave_ring.gdshader",
	"res://assets/library/vfx/vfx_fresnel_aura.gdshader",
	"res://assets/library/vfx/vfx_patto_bw_red.gdshader",
]
const POOL_SIZES: Dictionary = {"sparks": 4, "smoke": 3, "blood_dust": 4}
const DECAL_COUNT := 4

var shaders_warmed_up: bool = false
var _particles: Dictionary = {}
var _cursors: Dictionary = {}
var _decals: Array[Decal] = []
var _decal_cursor: int = 0
var _initialized: bool = false


func initialize_pools() -> void:
	if _initialized:
		return
	_initialized = true
	for kind in POOL_SIZES.keys():
		var arr: Array[GPUParticles3D] = []
		for i in range(int(POOL_SIZES[kind])):
			var p := _make_particles(String(kind))
			add_child(p)
			arr.append(p)
		_particles[kind] = arr
		_cursors[kind] = 0
	for i in range(DECAL_COUNT):
		var d := Decal.new()
		d.size = Vector3(1.6, 1.0, 1.6)
		d.visible = false
		d.texture_albedo = _make_decal_texture()
		add_child(d)
		_decals.append(d)


func _make_decal_texture() -> Texture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = grad
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _make_particles(kind: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.95
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 70.0
	pm.gravity = Vector3(0, -9.0, 0)
	var mesh := QuadMesh.new()
	match kind:
		"sparks":
			p.amount = 18
			p.lifetime = 0.35
			pm.initial_velocity_min = 3.0
			pm.initial_velocity_max = 7.0
			mesh.size = Vector2(0.05, 0.05)
		"smoke":
			p.amount = 10
			p.lifetime = 1.0
			pm.initial_velocity_min = 0.4
			pm.initial_velocity_max = 1.2
			pm.gravity = Vector3(0, 0.8, 0)
			mesh.size = Vector2(0.45, 0.45)
		_:
			p.amount = 14
			p.lifetime = 0.6
			pm.initial_velocity_min = 1.5
			pm.initial_velocity_max = 4.0
			mesh.size = Vector2(0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.process_material = pm
	p.draw_pass_1 = mesh
	return p


func prewarm_shaders() -> Dictionary:
	var loaded := 0
	var failed: Array[String] = []
	for path in SHADER_PATHS:
		var sh := load(path) as Shader
		if sh == null:
			failed.append(path)
		else:
			loaded += 1
	shaders_warmed_up = failed.is_empty()
	return {"loaded": loaded, "failed": failed, "pools": _particles.size(), "decals": _decals.size()}


func emit_particles(kind: String, pos: Vector3, color: Color = Color.WHITE) -> bool:
	if not _particles.has(kind):
		return false
	var arr: Array = _particles[kind]
	var idx: int = _cursors[kind]
	_cursors[kind] = (idx + 1) % arr.size()
	var p: GPUParticles3D = arr[idx]
	p.global_position = pos
	var m := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	if m != null:
		m.albedo_color = color
	p.restart()
	p.emitting = true
	return true


func spawn_decal(
	pos: Vector3, color: Color = Color(0.4, 0.0, 0.0), radius: float = 0.8, lifetime: float = 4.0
) -> Decal:
	if _decals.is_empty():
		return null
	var d: Decal = _decals[_decal_cursor]
	_decal_cursor = (_decal_cursor + 1) % _decals.size()
	d.size = Vector3(radius * 2.0, 1.0, radius * 2.0)
	d.global_position = pos
	d.modulate = color
	d.visible = true
	var tw: Tween = d.create_tween()
	tw.tween_interval(lifetime)
	tw.tween_property(d, "visible", false, 0.0)
	return d
