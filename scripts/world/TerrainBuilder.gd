class_name TerrainBuilder
extends RefCounted

## Generatore deterministico del terreno ondulato 180x180m di Nuovo Mondo.
## Mantiene piatta l'autostrada centrale e le piazzole degli obiettivi
## (Bunker Hatch, Obelisco Torneo, 3 Radio Beacon) e alza colline e bordo vallivo.

const TERRAIN_SIZE := 180.0
const TERRAIN_SUBDIVS := 64


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func get_height_at(x: float, z: float) -> float:
	# Altezza base ondulata (colline, avvallamenti, bordo montano)
	var h := sin(x * 0.065) * cos(z * 0.058) * 2.1
	h += sin(x * 0.13 + z * 0.09) * 0.72
	h += cos(x * 0.032 - z * 0.044) * 1.45

	# Bordo montano attorno alla valle (distanza radiale dal centro)
	var rad := Vector2(x, z + 18.0).length()
	var rim := _smoothstep(46.0, 86.0, rad)
	h += rim * rim * 12.5 + rim * sin(atan2(z, x) * 7.0) * 2.4

	# Maschera piatta per la strada centrale x in [-7, 7], z in [-62, 24]
	var road_dx := maxf(0.0, absf(x) - 5.2)
	var road_dz := 0.0
	if z < -58.0:
		road_dz = -58.0 - z
	elif z > 22.0:
		road_dz = z - 22.0
	var road_dist := Vector2(road_dx, road_dz).length()
	var flat_mask := 1.0 - _smoothstep(0.0, 6.5, road_dist)

	# Piazzole piatte per gli obiettivi principali
	var pads := [
		Vector3(0.0, 18.0, 8.5),  # Bunker Hatch + spawn
		Vector3(-24.0, -6.0, 10.5),  # Obelisco Torneo + gufi
		Vector3(19.0, -14.0, 10.5),  # Poligono // Mokujin-X Est
		Vector3(32.0, 6.0, 7.5),  # Beacon Est
		Vector3(-44.0, -28.0, 7.5),  # Beacon Ovest
		Vector3(26.0, -48.0, 7.5),  # Beacon Nord
		Vector3(0.0, -68.0, 11.0),  # Piazzale SlaughterHouse
	]
	for p in pads:
		var d := Vector2(x - p.x, z - p.y).length()
		var pm := 1.0 - _smoothstep(p.z * 0.65, p.z, d)
		flat_mask = maxf(flat_mask, pm)

	return h * (1.0 - clampf(flat_mask, 0.0, 1.0))


static func build_valley_terrain() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "ValleyTerrain"

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half := TERRAIN_SIZE * 0.5
	var step := TERRAIN_SIZE / float(TERRAIN_SUBDIVS)
	var center_z_offset := -18.0

	var heights: Array[float] = []
	heights.resize((TERRAIN_SUBDIVS + 1) * (TERRAIN_SUBDIVS + 1))
	for gz in range(TERRAIN_SUBDIVS + 1):
		var z := -half + float(gz) * step + center_z_offset
		for gx in range(TERRAIN_SUBDIVS + 1):
			var x := -half + float(gx) * step
			heights[gz * (TERRAIN_SUBDIVS + 1) + gx] = get_height_at(x, z)

	var stride := TERRAIN_SUBDIVS + 1
	for gz in range(TERRAIN_SUBDIVS):
		var z0 := -half + float(gz) * step + center_z_offset
		var z1 := z0 + step
		for gx in range(TERRAIN_SUBDIVS):
			var x0 := -half + float(gx) * step
			var x1 := x0 + step
			var h00 := heights[gz * stride + gx]
			var h10 := heights[gz * stride + (gx + 1)]
			var h01 := heights[(gz + 1) * stride + gx]
			var h11 := heights[(gz + 1) * stride + (gx + 1)]

			var p00 := Vector3(x0, h00, z0)
			var p10 := Vector3(x1, h10, z0)
			var p01 := Vector3(x0, h01, z1)
			var p11 := Vector3(x1, h11, z1)

			var uv00 := Vector2(float(gx) / float(TERRAIN_SUBDIVS), float(gz) / float(TERRAIN_SUBDIVS))
			var uv10 := Vector2(float(gx + 1) / float(TERRAIN_SUBDIVS), float(gz) / float(TERRAIN_SUBDIVS))
			var uv01 := Vector2(float(gx) / float(TERRAIN_SUBDIVS), float(gz + 1) / float(TERRAIN_SUBDIVS))
			var uv11 := Vector2(float(gx + 1) / float(TERRAIN_SUBDIVS), float(gz + 1) / float(TERRAIN_SUBDIVS))

			# Triangolo 1 (CCW dall'alto -> normale +Y)
			st.set_uv(uv00)
			st.add_vertex(p00)
			st.set_uv(uv10)
			st.add_vertex(p10)
			st.set_uv(uv01)
			st.add_vertex(p01)
			# Triangolo 2
			st.set_uv(uv10)
			st.add_vertex(p10)
			st.set_uv(uv11)
			st.add_vertex(p11)
			st.set_uv(uv01)
			st.add_vertex(p01)

	st.generate_normals()
	var arr_mesh := st.commit()

	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = arr_mesh
	var smat := ShaderMaterial.new()
	smat.shader = load("res://shaders/terrain_snow_rock.gdshader")
	mi.material_override = smat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mi)

	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	var shape := arr_mesh.create_trimesh_shape()
	var col := CollisionShape3D.new()
	col.name = "TerrainCollision"
	col.shape = shape
	body.add_child(col)

	return body


static func build_stunt_ramp(
	pos: Vector3, yaw_deg: float, width: float = 5.4, length: float = 8.6, height: float = 2.0
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "StuntRamp"
	body.position = pos
	body.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hl := length * 0.5
	# Vertici cuneo: salita da +Z (terra) verso -Z (cima)
	var fl := Vector3(-hw, 0.0, hl)
	var fr := Vector3(hw, 0.0, hl)
	var bl := Vector3(-hw, 0.0, -hl)
	var br := Vector3(hw, 0.0, -hl)
	var tl := Vector3(-hw, height, -hl)
	var tr := Vector3(hw, height, -hl)

	# Piano inclinato (normale verso +Y/+Z)
	st.add_vertex(fl)
	st.add_vertex(tr)
	st.add_vertex(fr)
	st.add_vertex(fl)
	st.add_vertex(tl)
	st.add_vertex(tr)
	# Retro verticale (-Z)
	st.add_vertex(br)
	st.add_vertex(tl)
	st.add_vertex(bl)
	st.add_vertex(br)
	st.add_vertex(tr)
	st.add_vertex(tl)
	# Fianco sinistro (-X)
	st.add_vertex(bl)
	st.add_vertex(tl)
	st.add_vertex(fl)
	# Fianco destro (+X)
	st.add_vertex(fr)
	st.add_vertex(tr)
	st.add_vertex(br)
	# Fondo
	st.add_vertex(fl)
	st.add_vertex(fr)
	st.add_vertex(br)
	st.add_vertex(fl)
	st.add_vertex(br)
	st.add_vertex(bl)
	st.generate_normals()

	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = CharacterModelBuilder.make_pbr_mat(
		Color("#2a2e33"), 0.80, 0.25, false, Color("#ff7b1c"), 0.14, false, true
	)
	body.add_child(mi)

	var stripe := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width * 0.92, 0.10, 0.55)
	stripe.mesh = bm
	stripe.position = Vector3(0.0, height + 0.02, -hl + 0.35)
	stripe.material_override = CharacterModelBuilder.make_pbr_mat(
		Color("#ffb833"), 0.35, 0.1, false, Color("#ff881c"), 1.6
	)
	body.add_child(stripe)

	var col := CollisionShape3D.new()
	col.shape = mesh.create_convex_shape()
	body.add_child(col)
	return body
