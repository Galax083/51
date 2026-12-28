class_name BuildCapabilities
extends RefCounted

## Centralized build capability gate.
## Returns true only in debug/editor builds or when an explicit --live-qa or --dev-tools
## launch flag is provided, keeping exported release builds free of debug hotkeys and overlays.

static var _test_override_mode: int = -1 # -1 = runtime default, 0 = force disabled, 1 = force enabled

static func are_dev_tools_enabled() -> bool:
	if _test_override_mode == 0:
		return false
	if _test_override_mode == 1:
		return true
	return evaluate_dev_tools_enabled(
		OS.is_debug_build(),
		OS.has_feature("editor"),
		OS.get_cmdline_args(),
		OS.get_cmdline_user_args()
	)

static func evaluate_dev_tools_enabled(
	is_debug: bool,
	is_editor: bool,
	cmdline_args: PackedStringArray,
	user_args: PackedStringArray
) -> bool:
	if is_debug or is_editor:
		return true
	return _has_dev_launch_flag(cmdline_args) or _has_dev_launch_flag(user_args)

static func _has_dev_launch_flag(args: PackedStringArray) -> bool:
	for raw_arg: String in args:
		var arg: String = raw_arg.strip_edges()
		if (
			arg == "--live-qa"
			or arg.begins_with("--live-qa=")
			or arg.begins_with("--live-qa-")
			or arg == "--dev-tools"
			or arg.begins_with("--dev-tools=")
		):
			return true
	return false

static func set_test_override(mode: int) -> void:
	_test_override_mode = mode

static func clear_test_override() -> void:
	_test_override_mode = -1
