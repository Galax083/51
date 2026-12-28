class_name UiFocusManager
extends RefCounted

## Shared keyboard/gamepad modal focus lifecycle helper (WCAG 2.2 AA).
## Captures prior focus, isolates background sibling controls, traps sequential
## and directional navigation inside the active overlay, supports keyboard
## scrolling on read-only ScrollContainer panels, and restores prior focus on close.

const SCROLL_STEP_LINE: int = 48
const SCROLL_STEP_PAGE: int = 180


static func is_control_focusable(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	if not ctrl.is_inside_tree() or not ctrl.is_visible_in_tree():
		return false
	if ctrl.focus_mode == Control.FOCUS_NONE:
		return false
	if ctrl is BaseButton and (ctrl as BaseButton).disabled:
		return false
	if ctrl is LineEdit and not (ctrl as LineEdit).editable:
		return false
	return true


static func safe_grab_focus(ctrl: Control) -> bool:
	if not is_control_focusable(ctrl):
		return false
	ctrl.grab_focus()
	return true


static func _safe_grab_focus_by_id(instance_id: int) -> void:
	var obj: Object = instance_from_id(instance_id)
	if obj != null and is_instance_valid(obj) and obj is Control:
		safe_grab_focus(obj as Control)


static func grab_focus_deferred(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	Callable(UiFocusManager, "_safe_grab_focus_by_id").call_deferred(ctrl.get_instance_id())


static func collect_focusables(root_node: Node) -> Array[Control]:
	var out: Array[Control] = []
	if root_node == null or not is_instance_valid(root_node):
		return out
	_collect_focusables_recursive(root_node, out)
	return out


static func _collect_focusables_recursive(node: Node, out: Array[Control]) -> void:
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.visible:
			return
		if is_control_focusable(ctrl):
			out.append(ctrl)
	for child: Node in node.get_children():
		_collect_focusables_recursive(child, out)


static func find_first_focusable(root_node: Node) -> Control:
	if root_node == null or not is_instance_valid(root_node):
		return null
	return _find_first_focusable_recursive(root_node)


static func _find_first_focusable_recursive(node: Node) -> Control:
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.visible:
			return null
		if is_control_focusable(ctrl):
			return ctrl
	for child: Node in node.get_children():
		var found: Control = _find_first_focusable_recursive(child)
		if found != null:
			return found
	return null


static func find_control_by_name(root_node: Node, target_name: String) -> Control:
	if root_node == null or not is_instance_valid(root_node) or target_name.is_empty():
		return null
	var found: Node = root_node.find_child(target_name, true, false)
	if found is Control:
		return found as Control
	return null


class UiFocusScope:
	extends RefCounted
	var root: Control = null
	var _previous_focus: Control = null
	var _fallback_focus: Control = null
	var _search_root: Control = null
	var _scroll_container: ScrollContainer = null
	var _isolated_controls: Array[Dictionary] = []
	var _is_open: bool = false

	func is_open() -> bool:
		return _is_open

	func set_scroll_container(scroll: ScrollContainer) -> void:
		_scroll_container = scroll

	func open(
		modal_root: Control,
		initial_focus: Control = null,
		fallback_focus: Control = null,
		background_roots: Array[Node] = [],
		search_root: Control = null
	) -> void:
		if modal_root == null or not is_instance_valid(modal_root):
			return
		if _is_open and root != modal_root:
			close(false)

		var was_open: bool = _is_open and root == modal_root
		root = modal_root
		_fallback_focus = fallback_focus
		_search_root = search_root

		if not was_open:
			var vp: Viewport = modal_root.get_viewport()
			var current_owner: Control = vp.gui_get_focus_owner() if vp != null else null
			if current_owner != null and is_instance_valid(current_owner):
				if current_owner != modal_root and not modal_root.is_ancestor_of(current_owner):
					_previous_focus = current_owner
			_isolate_background(modal_root, background_roots)
			_is_open = true

		Callable(self, "_apply_initial_focus").call_deferred(initial_focus)

	func close(restore_focus: bool = true) -> void:
		if not _is_open:
			return
		_is_open = false
		_restore_isolated_controls()

		var prev: Control = _previous_focus
		_previous_focus = null
		_fallback_focus = null
		_search_root = null
		_scroll_container = null

		if restore_focus and prev != null and is_instance_valid(prev):
			if UiFocusManager.is_control_focusable(prev):
				prev.grab_focus()
			else:
				UiFocusManager.grab_focus_deferred(prev)

	func _apply_initial_focus(initial_focus: Control) -> void:
		if not _is_open or root == null or not is_instance_valid(root):
			return
		if not root.is_inside_tree() or not root.is_visible_in_tree():
			return
		if initial_focus != null and UiFocusManager.safe_grab_focus(initial_focus):
			return
		var target_root: Node = _search_root if (_search_root != null and is_instance_valid(_search_root)) else root
		var first_ctrl: Control = UiFocusManager.find_first_focusable(target_root)
		if first_ctrl != null and UiFocusManager.safe_grab_focus(first_ctrl):
			return
		if _fallback_focus != null and UiFocusManager.safe_grab_focus(_fallback_focus):
			return
		var any_ctrl: Control = UiFocusManager.find_first_focusable(root)
		if any_ctrl != null:
			UiFocusManager.safe_grab_focus(any_ctrl)

	func _isolate_background(modal_root: Control, background_roots: Array[Node]) -> void:
		_isolated_controls.clear()
		var seen: Dictionary = {}
		if not background_roots.is_empty():
			for bg_root: Node in background_roots:
				if bg_root != null and is_instance_valid(bg_root):
					_isolate_subtree(bg_root, modal_root, seen)
			return

		var parent_node: Node = modal_root.get_parent()
		if parent_node != null and is_instance_valid(parent_node):
			for sibling: Node in parent_node.get_children():
				if sibling != modal_root:
					_isolate_subtree(sibling, modal_root, seen)
			if parent_node is CanvasLayer:
				var grand_parent: Node = parent_node.get_parent()
				if grand_parent != null and is_instance_valid(grand_parent):
					for layer_sibling: Node in grand_parent.get_children():
						if layer_sibling != parent_node:
							_isolate_subtree(layer_sibling, modal_root, seen)

	func _isolate_subtree(node: Node, excluded_root: Control, seen: Dictionary) -> void:
		if node == null or not is_instance_valid(node) or node == excluded_root:
			return
		if excluded_root.is_ancestor_of(node):
			return
		if node is Control:
			var ctrl: Control = node as Control
			var iid: int = ctrl.get_instance_id()
			if not seen.has(iid) and ctrl.focus_mode != Control.FOCUS_NONE:
				seen[iid] = true
				(
					_isolated_controls
					. append(
						{
							"control": ctrl,
							"focus_mode": ctrl.focus_mode,
						}
					)
				)
				ctrl.focus_mode = Control.FOCUS_NONE
		for child: Node in node.get_children():
			_isolate_subtree(child, excluded_root, seen)

	func _restore_isolated_controls() -> void:
		for entry: Dictionary in _isolated_controls:
			var ctrl: Control = entry.get("control", null) as Control
			if ctrl != null and is_instance_valid(ctrl):
				ctrl.focus_mode = int(entry.get("focus_mode", Control.FOCUS_ALL)) as Control.FocusMode
		_isolated_controls.clear()

	func _is_inside_scope(ctrl: Control) -> bool:
		if ctrl == null or not is_instance_valid(ctrl) or root == null or not is_instance_valid(root):
			return false
		return ctrl == root or root.is_ancestor_of(ctrl)

	func _try_scroll(sc: ScrollContainer, delta_y: int) -> bool:
		if sc == null or not is_instance_valid(sc) or not sc.is_visible_in_tree():
			return false
		var vbar: VScrollBar = sc.get_v_scroll_bar()
		var max_scroll: int = 0
		if vbar != null and is_instance_valid(vbar):
			max_scroll = maxi(0, int(ceilf(vbar.max_value - vbar.page)))
		var before: int = sc.scroll_vertical
		var target: int = clampi(before + delta_y, 0, max_scroll) if max_scroll > 0 else maxi(0, before + delta_y)
		if target == before:
			return false
		sc.scroll_vertical = target
		return true

	func handle_input(event: InputEvent, scroll_container: ScrollContainer = null) -> bool:
		if not _is_open or root == null or not is_instance_valid(root):
			return false
		if not root.is_inside_tree() or not root.is_visible_in_tree():
			return false
		var vp: Viewport = root.get_viewport()
		if vp == null:
			return false

		var active_scroll: ScrollContainer = (
			scroll_container
			if (scroll_container != null and is_instance_valid(scroll_container))
			else _scroll_container
		)
		var owner: Control = vp.gui_get_focus_owner()
		var owner_in_scope: bool = _is_inside_scope(owner)

		# Page Up / Page Down keyboard scrolling on active ScrollContainer
		if active_scroll != null and is_instance_valid(active_scroll) and active_scroll.is_visible_in_tree():
			if not (owner is LineEdit or owner is TextEdit):
				if event.is_action_pressed("ui_page_down"):
					_try_scroll(active_scroll, UiFocusManager.SCROLL_STEP_PAGE)
					vp.set_input_as_handled()
					return true
				if event.is_action_pressed("ui_page_up"):
					_try_scroll(active_scroll, -UiFocusManager.SCROLL_STEP_PAGE)
					vp.set_input_as_handled()
					return true

		var is_next: bool = event.is_action_pressed("ui_focus_next")
		var is_prev: bool = event.is_action_pressed("ui_focus_prev")
		var is_up: bool = event.is_action_pressed("ui_up")
		var is_down: bool = event.is_action_pressed("ui_down")
		var is_left: bool = event.is_action_pressed("ui_left")
		var is_right: bool = event.is_action_pressed("ui_right")

		if not (is_next or is_prev or is_up or is_down or is_left or is_right):
			return false

		var focusables: Array[Control] = UiFocusManager.collect_focusables(root)

		# Read-only ScrollContainer modal: allow Up/Down keyboard scrolling while keeping focus visible
		if active_scroll != null and is_instance_valid(active_scroll) and active_scroll.is_visible_in_tree():
			if focusables.size() <= 1:
				if is_down:
					_try_scroll(active_scroll, UiFocusManager.SCROLL_STEP_LINE)
					if not owner_in_scope and not focusables.is_empty():
						focusables[0].grab_focus()
					vp.set_input_as_handled()
					return true
				if is_up:
					_try_scroll(active_scroll, -UiFocusManager.SCROLL_STEP_LINE)
					if not owner_in_scope and not focusables.is_empty():
						focusables[0].grab_focus()
					vp.set_input_as_handled()
					return true

		if focusables.is_empty():
			if _fallback_focus != null and UiFocusManager.is_control_focusable(_fallback_focus):
				_fallback_focus.grab_focus()
			vp.set_input_as_handled()
			return true

		# If focus somehow escaped outside the modal, recapture immediately
		if not owner_in_scope:
			var target_ctrl: Control = (
				focusables[focusables.size() - 1] if (is_prev or is_up or is_left) else focusables[0]
			)
			target_ctrl.grab_focus()
			vp.set_input_as_handled()
			return true

		var idx: int = focusables.find(owner)

		# Sequential Tab / Shift+Tab wrapping
		if is_next:
			var next_native: Control = owner.find_next_valid_focus()
			if idx == focusables.size() - 1 or next_native == null or not _is_inside_scope(next_native):
				focusables[0].grab_focus()
				vp.set_input_as_handled()
				return true
			return false

		if is_prev:
			var prev_native: Control = owner.find_prev_valid_focus()
			if idx == 0 or prev_native == null or not _is_inside_scope(prev_native):
				focusables[focusables.size() - 1].grab_focus()
				vp.set_input_as_handled()
				return true
			return false

		# Preserve native horizontal editing/adjusting on LineEdit and Sliders
		if (is_left or is_right) and (owner is LineEdit or owner is TextEdit or owner is Slider):
			return false
		if owner is OptionButton and (owner as OptionButton).get_popup().visible:
			return false

		# Directional focus trapping: allow native neighbor inside scope, wrap at boundary
		var side: Side = SIDE_TOP
		if is_down:
			side = SIDE_BOTTOM
		elif is_left:
			side = SIDE_LEFT
		elif is_right:
			side = SIDE_RIGHT

		var neighbor: Control = owner.find_valid_focus_neighbor(side)
		if neighbor != null and _is_inside_scope(neighbor):
			return false

		# If pressing up/down at the edge of a scrollable read-only tab, scroll before wrapping
		if (is_down or is_up) and active_scroll != null and is_instance_valid(active_scroll):
			var delta_y: int = UiFocusManager.SCROLL_STEP_LINE if is_down else -UiFocusManager.SCROLL_STEP_LINE
			if _try_scroll(active_scroll, delta_y):
				vp.set_input_as_handled()
				return true

		var count: int = focusables.size()
		var next_idx: int = 0
		if idx >= 0:
			next_idx = (idx + 1) % count if (is_down or is_right) else (idx - 1 + count) % count
		focusables[next_idx].grab_focus()
		vp.set_input_as_handled()
		return true
