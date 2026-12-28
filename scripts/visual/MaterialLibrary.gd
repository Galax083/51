class_name MaterialLibrary
extends RefCounted

## Registro centralizzato della libreria materiali PBR condivisi (.tres)
## e dei prefab standard (.tscn) in res://assets/library/.

const MATERIAL_PATHS: Dictionary = {
	"concrete": "res://assets/library/materials/concrete.tres",
	"asphalt": "res://assets/library/materials/asphalt.tres",
	"stone": "res://assets/library/materials/stone.tres",
	"stone_interior": "res://assets/library/materials/stone_interior.tres",
	"marble": "res://assets/library/materials/marble.tres",
	"wood_monastery": "res://assets/library/materials/wood_monastery.tres",
	"rusted_iron": "res://assets/library/materials/rusted_iron.tres",
	"vegetation": "res://assets/library/materials/vegetation.tres",
	"char_fabric": "res://assets/library/materials/char_fabric.tres",
	"char_skin": "res://assets/library/materials/char_skin.tres",
	"char_metal": "res://assets/library/materials/char_metal.tres",
}

const PREFAB_PATHS: Dictionary = {
	"wood_crate": "res://assets/library/prefabs/prop_wood_crate.tscn",
	"fuel_barrel": "res://assets/library/prefabs/prop_fuel_barrel.tscn",
	"concrete_ruin": "res://assets/library/prefabs/prop_concrete_ruin.tscn",
	"ruined_pillar": "res://assets/library/prefabs/prop_ruined_pillar.tscn",
	"owl_statue": "res://assets/library/prefabs/prop_owl_statue.tscn",
	"street_lamp": "res://assets/library/prefabs/prop_street_lamp.tscn",
	"pine_tree": "res://assets/library/prefabs/prop_pine_tree.tscn",
	"stone_brazier": "res://assets/library/prefabs/prop_stone_brazier.tscn",
	"rock_cluster": "res://assets/library/prefabs/prop_rock_cluster.tscn",
	"park_bench": "res://assets/library/prefabs/prop_park_bench.tscn",
}

static var _material_cache: Dictionary = {}
static var _prefab_cache: Dictionary = {}


static func get_all_material_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in MATERIAL_PATHS.keys():
		ids.append(str(k))
	return ids


static func get_all_prefab_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in PREFAB_PATHS.keys():
		ids.append(str(k))
	return ids


static func get_material(family: String) -> StandardMaterial3D:
	if _material_cache.has(family):
		return _material_cache[family] as StandardMaterial3D
	if not MATERIAL_PATHS.has(family):
		push_warning("MaterialLibrary: famiglia materiale sconosciuta '%s'" % family)
		return null
	var path := str(MATERIAL_PATHS[family])
	if not ResourceLoader.exists(path):
		push_warning("MaterialLibrary: risorsa materiale mancante '%s'" % path)
		return null
	var mat := load(path) as StandardMaterial3D
	if mat != null:
		_material_cache[family] = mat
	return mat


static func get_prefab_scene(prefab_id: String) -> PackedScene:
	if _prefab_cache.has(prefab_id):
		return _prefab_cache[prefab_id] as PackedScene
	if not PREFAB_PATHS.has(prefab_id):
		push_warning("MaterialLibrary: prefab sconosciuto '%s'" % prefab_id)
		return null
	var path := str(PREFAB_PATHS[prefab_id])
	if not ResourceLoader.exists(path):
		push_warning("MaterialLibrary: scena prefab mancante '%s'" % path)
		return null
	var ps := load(path) as PackedScene
	if ps != null:
		_prefab_cache[prefab_id] = ps
	return ps


static func instantiate_prefab(prefab_id: String, scale_vec: Vector3 = Vector3.ONE) -> Node3D:
	var ps := get_prefab_scene(prefab_id)
	if ps == null:
		var fallback := Node3D.new()
		fallback.name = "MissingPrefab_" + prefab_id
		return fallback
	var node := ps.instantiate() as Node3D
	node.name = "Prefab_" + prefab_id
	node.scale = scale_vec
	return node
