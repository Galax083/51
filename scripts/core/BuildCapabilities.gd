class_name BuildCapabilities
extends RefCounted

## Centralized build capability gate.
## Returns true only in debug/editor builds or exported Alpha QA builds tagged with the
## `alpha_debug` feature, keeping standard exported release builds free of debug hotkeys,
## dev overlays, and Live QA CLI hooks.

const ALPHA_DEBUG_FEATURE: String = "alpha_debug"

static var _test_override_mode: int = -1 # -1 = runtime default, 0 = force disabled, 1 = force enabled

static func are_dev_tools_enabled() -> bool:
	if _test_override_mode == 0:
		return false
	if _test_override_mode == 1:
		return true
	return evaluate_dev_tools_enabled(
		OS.is_debug_build(),
		OS.has_feature(ALPHA_DEBUG_FEATURE)
	)

static func evaluate_dev_tools_enabled(is_debug: bool, has_alpha_debug: bool) -> bool:
	return is_debug or has_alpha_debug

static func set_test_override(mode: int) -> void:
	_test_override_mode = mode

static func clear_test_override() -> void:
	_test_override_mode = -1
