class_name UiFocusManager
extends RefCounted

## Shared keyboard/gamepad modal focus coordinator (WCAG 2.2 AA).
## Maintains a shared modal focus stack across front-end screens, captures prior
## focus, isolates background sibling controls, wires spatial focus_neighbor_*
## links, preserves focus keys across dynamic modal rebuilds, supports keyboard
## scrolling on read-only ScrollContainer panels, and restores prior focus on close.

const SCROLL_STEP_LINE: int = 48
const SCROLL_STEP_PAGE: int = 180

static var _scope_stack: Array[UiFocusScope] = []


static func _prune_scope_stack() -> void:
	var idx: int = _scope_stack.size() - 1
	while idx >= 0:
		var scope: UiFocusScope = _scope_stack[idx]
		if scope == null or not scope.is_open() or scope.root == null or not is_instance_valid(scope.root):
			_scope_stack.remove_at(idx)
		idx -= 1


static func push_scope(scope: UiFocusScope) -> void:
	if scope == null:
		return
	_prune_scope_stack()
	var existing_idx: int = _scope_stack.find(scope)
	if existing_idx >= 0:
		_scope_stack.remove_at(existing_idx)
	var insert_idx: int = _scope_stack.size()
	for i: int in range(_scope_stack.size()):
		if _scope_stack[i].priority > scope.priority:
			insert_idx = i
			break
	_scope_stack.insert(insert_idx, scope)


static func pop_scope(scope: UiFocusScope) -> void:
	if scope == null:
		return
	var existing_idx: int = _scope_stack.find(scope)
	if existing_idx >= 0:
		_scope_stack.remove_at(existing_idx)
	_prune_scope_stack()


static func get_active_scope() -> UiFocusScope:
	_prune_scope_stack()
	if _scope_stack.is_empty():
		return null
	return _scope_stack[_scope_stack.size() - 1]


static func get_scope_depth() -> int:
	_prune_scope_stack()
	return _scope_stack.size()


static func get_scope_stack() -> Array[UiFocusScope]:
	_prune_scope_stack()
	return _scope_stack.duplicate()


static func is_scope_active(scope: UiFocusScope) -> bool:
	if scope == null or not scope.is_open():
		return false
	var top: UiFocusScope = get_active_scope()
	return top == null or top == scope


static func clear_scope_stack() -> void:
	_scope_stack.clear()


static func _unisolate_controls_in_subtree(target_root: Control, opening_scope: UiFocusScope) -> void:
	if target_root == null or not is_instance_valid(target_root):
		return
	for scope: UiFocusScope in _scope_stack:
		if scope == null or scope == opening_scope:
			continue
		var idx: int = scope._isolated_controls.size() - 1
		while idx >= 0:
			var entry: Dictionary = scope._isolated_controls[idx]
			var ctrl: Control = entry.get("control", null) as Control
			if ctrl != null and is_instance_valid(ctrl):
				if ctrl == target_root or target_root.is_ancestor_of(ctrl):
					ctrl.focus_mode = int(entry.get("focus_mode", Control.FOCUS_ALL)) as Control.FocusMode
					scope._isolated_controls.remove_at(idx)
			idx -= 1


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


static func _is_wireable_control(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	if not ctrl.visible:
		return false
	if ctrl.focus_mode == Control.FOCUS_NONE:
		return false
	if ctrl is BaseButton and (ctrl as BaseButton).disabled:
		return false
	if ctrl is LineEdit and not (ctrl as LineEdit).editable:
		return false
	return true


static func _filter_wireable(controls: Array) -> Array[Control]:
	var out: Array[Control] = []
	for item: Variant in controls:
		if item is Control:
			var ctrl: Control = item as Control
			if _is_wireable_control(ctrl):
				out.append(ctrl)
	return out


static func set_neighbor(ctrl: Control, side: Side, target: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var path: NodePath = NodePath("")
	if target != null and is_instance_valid(target) and target != ctrl:
		path = ctrl.get_path_to(target)
	match side:
		SIDE_LEFT:
			ctrl.focus_neighbor_left = path
		SIDE_RIGHT:
			ctrl.focus_neighbor_right = path
		SIDE_TOP:
			ctrl.focus_neighbor_top = path
		SIDE_BOTTOM:
			ctrl.focus_neighbor_bottom = path


static func wire_horizontal_chain(controls: Array, wrap: bool = false) -> void:
	var valid: Array[Control] = _filter_wireable(controls)
	var count: int = valid.size()
	if count <= 1:
		return
	for i: int in range(count):
		var ctrl: Control = valid[i]
		if i > 0:
			set_neighbor(ctrl, SIDE_LEFT, valid[i - 1])
		elif wrap:
			set_neighbor(ctrl, SIDE_LEFT, valid[count - 1])
		if i < count - 1:
			set_neighbor(ctrl, SIDE_RIGHT, valid[i + 1])
		elif wrap:
			set_neighbor(ctrl, SIDE_RIGHT, valid[0])


static func wire_vertical_chain(controls: Array, wrap: bool = false) -> void:
	var valid: Array[Control] = _filter_wireable(controls)
	var count: int = valid.size()
	if count <= 1:
		return
	for i: int in range(count):
		var ctrl: Control = valid[i]
		if i > 0:
			set_neighbor(ctrl, SIDE_TOP, valid[i - 1])
		elif wrap:
			set_neighbor(ctrl, SIDE_TOP, valid[count - 1])
		if i < count - 1:
			set_neighbor(ctrl, SIDE_BOTTOM, valid[i + 1])
		elif wrap:
			set_neighbor(ctrl, SIDE_BOTTOM, valid[0])


static func wire_grid_neighbors(
	controls: Array, columns: int, wrap_horizontal: bool = false, wrap_vertical: bool = false
) -> void:
	var valid: Array[Control] = _filter_wireable(controls)
	var count: int = valid.size()
	var cols: int = maxi(1, columns)
	if count <= 1:
		return
	var rows: int = int(ceilf(float(count) / float(cols)))
	for i: int in range(count):
		var ctrl: Control = valid[i]
		var r: int = i / cols
		var c: int = i % cols
		var row_start: int = r * cols
		var row_end: int = mini(row_start + cols - 1, count - 1)

		if c > 0:
			set_neighbor(ctrl, SIDE_LEFT, valid[i - 1])
		elif wrap_horizontal and row_end > row_start:
			set_neighbor(ctrl, SIDE_LEFT, valid[row_end])

		if i < row_end:
			set_neighbor(ctrl, SIDE_RIGHT, valid[i + 1])
		elif wrap_horizontal and row_end > row_start:
			set_neighbor(ctrl, SIDE_RIGHT, valid[row_start])

		if r > 0:
			var up_idx: int = (r - 1) * cols + c
			if up_idx < count:
				set_neighbor(ctrl, SIDE_TOP, valid[up_idx])
		elif wrap_vertical and rows > 1:
			var bottom_idx: int = mini((rows - 1) * cols + c, count - 1)
			if bottom_idx != i:
				set_neighbor(ctrl, SIDE_TOP, valid[bottom_idx])

		if r < rows - 1:
			var down_idx: int = mini((r + 1) * cols + c, count - 1)
			if down_idx != i:
				set_neighbor(ctrl, SIDE_BOTTOM, valid[down_idx])
		elif wrap_vertical and rows > 1:
			var top_idx: int = mini(c, count - 1)
			if top_idx != i:
				set_neighbor(ctrl, SIDE_BOTTOM, valid[top_idx])


static func link_vertical(top_controls: Array, bottom_controls: Array) -> void:
	var top_valid: Array[Control] = _filter_wireable(top_controls)
	var bot_valid: Array[Control] = _filter_wireable(bottom_controls)
	if top_valid.is_empty() or bot_valid.is_empty():
		return
	for i: int in range(top_valid.size()):
		var target_idx: int = mini(i, bot_valid.size() - 1)
		set_neighbor(top_valid[i], SIDE_BOTTOM, bot_valid[target_idx])
	for j: int in range(bot_valid.size()):
		var target_idx: int = mini(j, top_valid.size() - 1)
		set_neighbor(bot_valid[j], SIDE_TOP, top_valid[target_idx])


static func link_horizontal(left_controls: Array, right_controls: Array) -> void:
	var left_valid: Array[Control] = _filter_wireable(left_controls)
	var right_valid: Array[Control] = _filter_wireable(right_controls)
	if left_valid.is_empty() or right_valid.is_empty():
		return
	for i: int in range(left_valid.size()):
		var target_idx: int = mini(i, right_valid.size() - 1)
		set_neighbor(left_valid[i], SIDE_RIGHT, right_valid[target_idx])
	for j: int in range(right_valid.size()):
		var target_idx: int = mini(j, left_valid.size() - 1)
		set_neighbor(right_valid[j], SIDE_LEFT, left_valid[target_idx])


static func wire_row_matrix(rows: Array, wrap_vertical: bool = false) -> void:
	var valid_rows: Array[Array] = []
	for raw_row: Variant in rows:
		var row_items: Array = []
		if raw_row is Array:
			row_items = raw_row as Array
		elif raw_row is Control:
			row_items = [raw_row]
		var filtered: Array[Control] = _filter_wireable(row_items)
		if not filtered.is_empty():
			valid_rows.append(filtered)
	if valid_rows.is_empty():
		return
	for row: Array in valid_rows:
		wire_horizontal_chain(row, false)
	for r: int in range(valid_rows.size() - 1):
		link_vertical(valid_rows[r], valid_rows[r + 1])
	if wrap_vertical and valid_rows.size() > 1:
		link_vertical(valid_rows[valid_rows.size() - 1], valid_rows[0])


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
	var priority: int = 0
	var _previous_focus: Control = null
	var _fallback_focus: Control = null
	var _search_root: Control = null
	var _scroll_container: ScrollContainer = null
	var _isolated_controls: Array[Dictionary] = []
	var _last_focused_key: String = ""
	var _is_open: bool = false
	var _cancel_callback: Callable = Callable()

	func is_open() -> bool:
		return _is_open

	func set_priority(scope_priority: int) -> void:
		priority = scope_priority
		if _is_open:
			UiFocusManager.push_scope(self)

	func set_cancel_callback(callback: Callable) -> void:
		_cancel_callback = callback

	func get_cancel_callback() -> Callable:
		return _cancel_callback

	func set_scroll_container(scroll: ScrollContainer) -> void:
		_scroll_container = scroll

	func get_last_focused_key() -> String:
		return _last_focused_key

	func set_last_focused_key(key: String) -> void:
		_last_focused_key = key

	func capture_focus_key(within_node: Node = null) -> String:
		if root == null or not is_instance_valid(root):
			return _last_focused_key
		var vp: Viewport = root.get_viewport()
		if vp == null:
			return _last_focused_key
		var owner: Control = vp.gui_get_focus_owner()
		if owner != null and is_instance_valid(owner):
			var scope_node: Node = within_node if (within_node != null and is_instance_valid(within_node)) else root
			if owner == scope_node or scope_node.is_ancestor_of(owner):
				if not str(owner.name).is_empty():
					_last_focused_key = str(owner.name)
					return _last_focused_key
		return _last_focused_key

	func restore_focus_by_key(search_root: Node, preferred_key: String = "", fallback: Control = null) -> bool:
		var key: String = preferred_key if not preferred_key.is_empty() else _last_focused_key
		var target_ctrl: Control = null
		if not key.is_empty() and search_root != null and is_instance_valid(search_root):
			target_ctrl = UiFocusManager.find_control_by_name(search_root, key)
			if target_ctrl == null and root != null and is_instance_valid(root):
				target_ctrl = UiFocusManager.find_control_by_name(root, key)
		if target_ctrl != null and UiFocusManager.safe_grab_focus(target_ctrl):
			_last_focused_key = str(target_ctrl.name)
			return true
		if fallback != null and UiFocusManager.safe_grab_focus(fallback):
			_last_focused_key = str(fallback.name)
			return true
		var first_ctrl: Control = UiFocusManager.find_first_focusable(
			search_root if (search_root != null and is_instance_valid(search_root)) else root
		)
		if first_ctrl != null and UiFocusManager.safe_grab_focus(first_ctrl):
			_last_focused_key = str(first_ctrl.name)
			return true
		if _fallback_focus != null and UiFocusManager.safe_grab_focus(_fallback_focus):
			_last_focused_key = str(_fallback_focus.name)
			return true
		return false

	func open(
		modal_root: Control,
		initial_focus: Control = null,
		fallback_focus: Control = null,
		background_roots: Array[Node] = [],
		search_root: Control = null,
		scope_priority: Variant = null,
		cancel_callback: Callable = Callable()
	) -> void:
		if modal_root == null or not is_instance_valid(modal_root):
			return
		if _is_open and root != modal_root:
			close(false)

		var was_open: bool = _is_open and root == modal_root
		root = modal_root
		_fallback_focus = fallback_focus
		_search_root = search_root
		if scope_priority != null:
			priority = int(scope_priority)
		if cancel_callback.is_valid():
			_cancel_callback = cancel_callback

		if not was_open:
			var vp: Viewport = modal_root.get_viewport()
			var current_owner: Control = vp.gui_get_focus_owner() if vp != null else null
			if current_owner != null and is_instance_valid(current_owner):
				if current_owner != modal_root and not modal_root.is_ancestor_of(current_owner):
					_previous_focus = current_owner
			_isolate_background(modal_root, background_roots)
			_is_open = true
			UiFocusManager.push_scope(self)
		else:
			UiFocusManager.push_scope(self)

		if UiFocusManager.is_scope_active(self):
			UiFocusManager._unisolate_controls_in_subtree(modal_root, self)
			if not _apply_initial_focus(initial_focus):
				Callable(self, "_apply_initial_focus").call_deferred(initial_focus)

	func close(restore_focus: bool = true) -> void:
		if not _is_open:
			UiFocusManager.pop_scope(self)
			return
		_is_open = false
		UiFocusManager.pop_scope(self)
		_restore_isolated_controls()

		var prev: Control = _previous_focus
		_previous_focus = null
		_fallback_focus = null
		_search_root = null
		_scroll_container = null
		_last_focused_key = ""

		if restore_focus:
			var next_scope: UiFocusScope = UiFocusManager.get_active_scope()
			if next_scope != null and next_scope.root != null and is_instance_valid(next_scope.root):
				if prev != null and is_instance_valid(prev) and next_scope._is_inside_scope(prev):
					if UiFocusManager.is_control_focusable(prev):
						prev.grab_focus()
						return
					UiFocusManager.grab_focus_deferred(prev)
					return
				next_scope.restore_focus_by_key(
					next_scope._search_root, next_scope.get_last_focused_key(), next_scope._fallback_focus
				)
				return
			if prev != null and is_instance_valid(prev):
				if UiFocusManager.is_control_focusable(prev):
					prev.grab_focus()
					return
				UiFocusManager.grab_focus_deferred(prev)

	func _apply_initial_focus(initial_focus: Control) -> bool:
		if not _is_open or root == null or not is_instance_valid(root):
			return false
		if not UiFocusManager.is_scope_active(self):
			return false
		if not root.is_inside_tree() or not root.is_visible_in_tree():
			return false
		if initial_focus != null and UiFocusManager.safe_grab_focus(initial_focus):
			_last_focused_key = str(initial_focus.name)
			return true
		var target_root: Node = _search_root if (_search_root != null and is_instance_valid(_search_root)) else root
		var first_ctrl: Control = UiFocusManager.find_first_focusable(target_root)
		if first_ctrl != null and UiFocusManager.safe_grab_focus(first_ctrl):
			_last_focused_key = str(first_ctrl.name)
			return true
		if _fallback_focus != null and UiFocusManager.safe_grab_focus(_fallback_focus):
			_last_focused_key = str(_fallback_focus.name)
			return true
		var any_ctrl: Control = UiFocusManager.find_first_focusable(root)
		if any_ctrl != null and UiFocusManager.safe_grab_focus(any_ctrl):
			_last_focused_key = str(any_ctrl.name)
			return true
		return false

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
		for other_scope: UiFocusScope in UiFocusManager._scope_stack:
			if (
				other_scope != self
				and other_scope != null
				and other_scope.is_open()
				and other_scope.priority > priority
			):
				if other_scope.root != null and is_instance_valid(other_scope.root):
					if node == other_scope.root or other_scope.root.is_ancestor_of(node):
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
		if not UiFocusManager.is_scope_active(self):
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
		if owner_in_scope and owner != null and not str(owner.name).is_empty():
			_last_focused_key = str(owner.name)

		if _cancel_callback.is_valid() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
			if owner is OptionButton and (owner as OptionButton).get_popup().visible:
				return false
			var cancel_res: Variant = _cancel_callback.call()
			if cancel_res is bool and not bool(cancel_res):
				return false
			vp.set_input_as_handled()
			return true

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
						_last_focused_key = str(focusables[0].name)
					vp.set_input_as_handled()
					return true
				if is_up:
					_try_scroll(active_scroll, -UiFocusManager.SCROLL_STEP_LINE)
					if not owner_in_scope and not focusables.is_empty():
						focusables[0].grab_focus()
						_last_focused_key = str(focusables[0].name)
					vp.set_input_as_handled()
					return true

		if focusables.is_empty():
			if _fallback_focus != null and UiFocusManager.is_control_focusable(_fallback_focus):
				_fallback_focus.grab_focus()
				_last_focused_key = str(_fallback_focus.name)
			vp.set_input_as_handled()
			return true

		# If focus somehow escaped outside the modal, recapture immediately
		if not owner_in_scope:
			var target_ctrl: Control = (
				focusables[focusables.size() - 1] if (is_prev or is_up or is_left) else focusables[0]
			)
			target_ctrl.grab_focus()
			_last_focused_key = str(target_ctrl.name)
			vp.set_input_as_handled()
			return true

		var idx: int = focusables.find(owner)

		# Sequential Tab / Shift+Tab wrapping
		if is_next:
			var next_native: Control = owner.find_next_valid_focus()
			if idx == focusables.size() - 1 or next_native == null or not _is_inside_scope(next_native):
				focusables[0].grab_focus()
				_last_focused_key = str(focusables[0].name)
				vp.set_input_as_handled()
				return true
			return false

		if is_prev:
			var prev_native: Control = owner.find_prev_valid_focus()
			if idx == 0 or prev_native == null or not _is_inside_scope(prev_native):
				focusables[focusables.size() - 1].grab_focus()
				_last_focused_key = str(focusables[focusables.size() - 1].name)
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
			_last_focused_key = str(neighbor.name)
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
		_last_focused_key = str(focusables[next_idx].name)
		vp.set_input_as_handled()
		return true
