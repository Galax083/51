extends Node

## Lightweight bootstrapper autoload that dynamically loads and attaches
## debug/QA singletons (`DebugSuite`, `LiveQaRunner`) under `/root/` only when
## dev tools are enabled (`OS.is_debug_build() or OS.has_feature("alpha_debug")`)
## and the excluded script resources are present on disk/PCK.
## In production release exports, this autoload stays completely inert with zero
## missing-resource errors and zero per-frame overhead.

const DEBUG_SUITE_PATH: String = "res://scripts/debug/DebugSuite.gd"
const LIVE_QA_RUNNER_PATH: String = "res://scripts/tools/LiveQaRunner.gd"


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if not BuildCapabilities.are_dev_tools_enabled():
		return
	var tree: SceneTree = get_tree()
	if tree != null and not tree.process_frame.is_connected(_bootstrap_dev_tools):
		tree.process_frame.connect(_bootstrap_dev_tools, CONNECT_ONE_SHOT)


func can_bootstrap_script(script_path: String) -> bool:
	return BuildCapabilities.are_dev_tools_enabled() and ResourceLoader.exists(script_path)


func _bootstrap_dev_tools() -> void:
	if not BuildCapabilities.are_dev_tools_enabled():
		return
	_attach_root_script("DebugSuite", DEBUG_SUITE_PATH)
	_attach_root_script("LiveQaRunner", LIVE_QA_RUNNER_PATH)


func _attach_root_script(node_name: String, script_path: String) -> Node:
	if not can_bootstrap_script(script_path):
		return null
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	var existing: Node = tree.root.get_node_or_null(node_name)
	if existing != null:
		return existing
	var script_res: Resource = ResourceLoader.load(script_path)
	if not (script_res is GDScript):
		return null
	var inst: Variant = (script_res as GDScript).new()
	if not (inst is Node):
		return null
	var node: Node = inst as Node
	node.name = node_name
	tree.root.add_child(node)
	if node.get_parent() == null:
		node.free()
		return null
	return node
