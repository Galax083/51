extends CanvasLayer

## Shared Dark Glass runtime recovery overlay subscribed to EventBus.
## Displays plain-language Italian recovery prompts with Retry and Return to Hub / New Profile
## actions, never exposing raw res:// paths, stack traces, or Godot integer error codes.
## Non-blocking in headless mode (logs recovery events without modal waits).

signal recovery_opened(category: String, details: Dictionary)
signal recovery_dismissed(action: String)

const BACKDROP_COLOR := Color(0.015, 0.02, 0.035, 0.86)
const HUB_SCENE_PATH := "res://scenes/hub/SlugBunkerHub.tscn"
const FOCUS_SCOPE_PRIORITY: int = 140

var last_recovery_event: Dictionary = {}

var _focus_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()

var _root: Control = null
var _backdrop: ColorRect = null
var _card: PanelContainer = null
var _pill_container: HBoxContainer = null
var _title_lbl: Label = null
var _message_lbl: Label = null
var _backup_section: PanelContainer = null
var _backup_scroll: ScrollContainer = null
var _backup_list_box: VBoxContainer = null
var _backup_restore_buttons: Array[Button] = []
var _feedback_lbl: Label = null
var _retry_btn: Button = null
var _secondary_btn: Button = null

var _active_category: String = ""
var _active_details: Dictionary = {}
var _active_accent: Color = UiThemeFactory.COL_WARN
var _active_pill_text: String = ""
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _saved_mouse_mode: bool = false
var _refreshing_hc: bool = false


func _ready() -> void:
	name = "RuntimeRecoveryOverlay"
	layer = 140
	process_mode = Node.PROCESS_MODE_ALWAYS
	_focus_scope.priority = FOCUS_SCOPE_PRIORITY
	_focus_scope.set_cancel_callback(Callable(self, "_on_cancel_blocked"))
	_build_ui()
	visible = false
	_connect_event_bus()
	_connect_settings_signal()


func _exit_tree() -> void:
	_focus_scope.close(false)
	_disconnect_event_bus()
	_disconnect_settings_signal()


func _connect_settings_signal() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb_set):
			gs.connect("settings_changed", cb_set)


func _disconnect_settings_signal() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb_set := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb_set):
			gs.disconnect("settings_changed", cb_set)


func _on_settings_changed() -> void:
	refresh_high_contrast()


func refresh_high_contrast() -> void:
	if _refreshing_hc:
		return
	_refreshing_hc = true
	var hc: bool = UiThemeFactory.is_high_contrast()
	if _root != null and is_instance_valid(_root):
		UiThemeFactory.apply_shared_theme(_root)
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.color = UiThemeFactory.COL_HC_BG if hc else BACKDROP_COLOR
	if _card != null and is_instance_valid(_card):
		UiThemeFactory.style_panel(_card, "glass", _active_accent)
	if not _active_pill_text.is_empty():
		_set_status_pill(_active_pill_text, _active_accent)
	if _title_lbl != null and is_instance_valid(_title_lbl):
		UiThemeFactory.style_outlined_label(_title_lbl, 20, UiThemeFactory.COL_HC_FOCUS if hc else _active_accent, 4)
	if _message_lbl != null and is_instance_valid(_message_lbl):
		UiThemeFactory.set_text_color(_message_lbl, UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT)
	if _feedback_lbl != null and is_instance_valid(_feedback_lbl):
		UiThemeFactory.set_text_color(_feedback_lbl, UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_DANGER)
	if _root != null and is_instance_valid(_root):
		UiThemeFactory.refresh_node_high_contrast(_root)
	_refreshing_hc = false


func _input(event: InputEvent) -> void:
	if not visible or DisplayServer.get_name() == "headless":
		return
	if _focus_scope.handle_input(event):
		return


func _on_cancel_blocked() -> void:
	pass


func _open_recovery_focus_scope() -> void:
	_wire_focus_neighbors()
	_focus_scope.set_scroll_container(_backup_scroll if _active_category == "save_load" else null)
	var initial_btn: Control = _retry_btn if (_retry_btn != null and _retry_btn.visible) else _secondary_btn
	var fallback_btn: Control = _secondary_btn if (_secondary_btn != null and _secondary_btn.visible) else _retry_btn
	_focus_scope.open(
		_root, initial_btn, fallback_btn, [], _card, FOCUS_SCOPE_PRIORITY, Callable(self, "_on_cancel_blocked")
	)


func _connect_event_bus() -> void:
	if not has_node("/root/EventBus"):
		return
	var bus: Node = get_node("/root/EventBus")
	var cb_load := Callable(self, "_on_save_load_failed")
	if bus.has_signal("save_load_failed") and not bus.is_connected("save_load_failed", cb_load):
		bus.connect("save_load_failed", cb_load)
	var cb_write := Callable(self, "_on_save_write_failed")
	if bus.has_signal("save_write_failed") and not bus.is_connected("save_write_failed", cb_write):
		bus.connect("save_write_failed", cb_write)
	var cb_scene := Callable(self, "_on_scene_load_failed")
	if bus.has_signal("scene_load_failed") and not bus.is_connected("scene_load_failed", cb_scene):
		bus.connect("scene_load_failed", cb_scene)


func _disconnect_event_bus() -> void:
	if not has_node("/root/EventBus"):
		return
	var bus: Node = get_node("/root/EventBus")
	var cb_load := Callable(self, "_on_save_load_failed")
	if bus.has_signal("save_load_failed") and bus.is_connected("save_load_failed", cb_load):
		bus.disconnect("save_load_failed", cb_load)
	var cb_write := Callable(self, "_on_save_write_failed")
	if bus.has_signal("save_write_failed") and bus.is_connected("save_write_failed", cb_write):
		bus.disconnect("save_write_failed", cb_write)
	var cb_scene := Callable(self, "_on_scene_load_failed")
	if bus.has_signal("scene_load_failed") and bus.is_connected("scene_load_failed", cb_scene):
		bus.disconnect("scene_load_failed", cb_scene)


func _build_ui() -> void:
	var hc: bool = UiThemeFactory.is_high_contrast()
	_root = Control.new()
	_root.name = "RecoveryRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	UiThemeFactory.apply_shared_theme(_root)
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.name = "RecoveryBackdrop"
	_backdrop.color = UiThemeFactory.COL_HC_BG if hc else BACKDROP_COLOR
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_backdrop)

	var center := CenterContainer.new()
	center.name = "RecoveryCenter"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	_card = UiThemeFactory.make_panel("glass", UiThemeFactory.COL_WARN)
	_card.name = "RecoveryCard"
	_card.custom_minimum_size = Vector2(560, 0)
	center.add_child(_card)
	UiThemeFactory.attach_glass_blur_backdrop(_card)
	UiThemeFactory.add_corner_brackets(_card, UiThemeFactory.COL_WARN)

	var margin := UiThemeFactory.make_margin(18, 16, 18, 16)
	_card.add_child(margin)

	var vbox := UiThemeFactory.make_vbox(12)
	margin.add_child(vbox)

	_pill_container = UiThemeFactory.make_hbox(8)
	vbox.add_child(_pill_container)

	_title_lbl = Label.new()
	_title_lbl.name = "RecoveryTitleLabel"
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiThemeFactory.style_outlined_label(
		_title_lbl, 20, UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_WARN, 4
	)
	vbox.add_child(_title_lbl)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_message_lbl = UiThemeFactory.make_label("", "label", UiThemeFactory.COL_HC_TEXT if hc else UiThemeFactory.COL_TEXT)
	_message_lbl.name = "RecoveryMessageLabel"
	vbox.add_child(_message_lbl)

	_backup_section = UiThemeFactory.make_styled_panel(
		UiThemeFactory.make_panel_style(UiThemeFactory.COL_CYAN, UiThemeFactory.COL_PANEL_ALT, 1)
	)
	_backup_section.name = "RecoveryBackupSection"
	_backup_section.visible = false
	vbox.add_child(_backup_section)

	var backup_vbox := UiThemeFactory.make_vbox(6)
	_backup_section.add_child(backup_vbox)

	var backup_hdr := UiThemeFactory.make_label(
		"BACKUP LOCALI DISPONIBILI", "caption", UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_CYAN
	)
	backup_hdr.name = "RecoveryBackupsHeaderLabel"
	backup_vbox.add_child(backup_hdr)

	_backup_scroll = ScrollContainer.new()
	_backup_scroll.name = "RecoveryBackupScroll"
	_backup_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_backup_scroll.follow_focus = true
	backup_vbox.add_child(_backup_scroll)

	_backup_list_box = UiThemeFactory.make_vbox(6)
	_backup_list_box.name = "RecoveryBackupList"
	_backup_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backup_scroll.add_child(_backup_list_box)

	_feedback_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_HC_FOCUS if hc else UiThemeFactory.COL_DANGER
	)
	_feedback_lbl.name = "RecoveryFeedbackLabel"
	_feedback_lbl.visible = false
	vbox.add_child(_feedback_lbl)

	var actions := UiThemeFactory.make_hbox(UiThemeFactory.SPACE_MD)
	actions.name = "RecoveryActionsRow"
	actions.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(actions)

	_secondary_btn = Button.new()
	_secondary_btn.name = "RecoverySecondaryBtn"
	_secondary_btn.custom_minimum_size = Vector2(180, 38)
	_secondary_btn.text = "TORNA ALL'HUB"
	_secondary_btn.pressed.connect(_on_secondary_pressed)
	actions.add_child(_secondary_btn)

	_retry_btn = Button.new()
	_retry_btn.name = "RecoveryRetryBtn"
	_retry_btn.custom_minimum_size = Vector2(150, 38)
	_retry_btn.text = "RIPROVA"
	_retry_btn.pressed.connect(_on_retry_pressed)
	actions.add_child(_retry_btn)


func _set_status_pill(text: String, color: Color) -> void:
	if _pill_container == null:
		return
	for child: Node in _pill_container.get_children():
		_pill_container.remove_child(child)
		child.queue_free()
	_pill_container.add_child(UiThemeFactory.make_status_pill(text, color))


static func _sanitize_player_text(raw: String) -> String:
	var clean: String = raw
	var lower: String = clean.to_lower()
	if (
		lower.contains("res://")
		or lower.contains("user://")
		or lower.contains("sha256")
		or lower.contains("sha-256")
		or lower.contains("checksum")
		or lower.contains("json")
		or clean.contains("BLOCCATO IN BETA")
	):
		return "Si è verificato un problema imprevisto. Riprova oppure scegli un'altra opzione di ripristino."
	return clean


func refresh_save_backups() -> void:
	_backup_restore_buttons.clear()
	if _backup_list_box == null:
		return
	for child: Node in _backup_list_box.get_children():
		_backup_list_box.remove_child(child)
		child.queue_free()

	var backups: Array[Dictionary] = []
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_method("list_profile_backups"):
			var raw_backups: Variant = gs.call("list_profile_backups")
			if raw_backups is Array:
				for item: Variant in raw_backups as Array:
					if item is Dictionary:
						backups.append(item as Dictionary)

	if backups.is_empty():
		var empty_lbl := UiThemeFactory.make_label(
			"Nessun backup locale disponibile.", "caption", UiThemeFactory.COL_MUTED
		)
		empty_lbl.name = "RecoveryBackupsEmptyLabel"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_backup_list_box.add_child(empty_lbl)
		if _backup_scroll != null:
			_backup_scroll.custom_minimum_size = Vector2(0, 28)
	else:
		if _backup_scroll != null:
			_backup_scroll.custom_minimum_size = Vector2(0, mini(backups.size(), 4) * 42)
		for b_idx: int in range(backups.size()):
			var b_entry: Dictionary = backups[b_idx]
			var b_row := UiThemeFactory.make_hbox(8)
			b_row.name = "RecoveryBackupRow_%d" % b_idx
			_backup_list_box.add_child(b_row)

			var b_lbl := UiThemeFactory.make_label(
				_sanitize_player_text(str(b_entry.get("display_label", "Backup locale"))),
				"label",
				UiThemeFactory.COL_TEXT
			)
			b_lbl.name = "RecoveryBackupLabel_%d" % b_idx
			b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_row.add_child(b_lbl)

			var restore_btn := Button.new()
			restore_btn.name = "RecoveryRestoreBackupBtn_%d" % b_idx
			restore_btn.text = "RIPRISTINA"
			restore_btn.custom_minimum_size = Vector2(120, 34)
			restore_btn.pressed.connect(_on_restore_backup_pressed.bind(str(b_entry.get("path", ""))))
			b_row.add_child(restore_btn)
			_backup_restore_buttons.append(restore_btn)

	_wire_focus_neighbors()


func _wire_focus_neighbors() -> void:
	var has_retry: bool = _retry_btn != null and is_instance_valid(_retry_btn) and _retry_btn.visible
	var has_secondary: bool = _secondary_btn != null and is_instance_valid(_secondary_btn) and _secondary_btn.visible
	var primary_action: Button = _retry_btn if has_retry else (_secondary_btn if has_secondary else null)

	var valid_backups: Array[Button] = []
	for btn: Button in _backup_restore_buttons:
		if btn != null and is_instance_valid(btn) and btn.visible:
			valid_backups.append(btn)

	var first_backup: Button = valid_backups[0] if not valid_backups.is_empty() else null
	var last_backup: Button = valid_backups[valid_backups.size() - 1] if not valid_backups.is_empty() else null

	if has_retry:
		_retry_btn.focus_neighbor_left = _retry_btn.get_path_to(_secondary_btn) if has_secondary else NodePath(".")
		_retry_btn.focus_neighbor_right = _retry_btn.get_path_to(_secondary_btn) if has_secondary else NodePath(".")
		_retry_btn.focus_neighbor_top = _retry_btn.get_path_to(last_backup) if last_backup != null else NodePath(".")
		_retry_btn.focus_neighbor_bottom = (
			_retry_btn.get_path_to(first_backup) if first_backup != null else NodePath(".")
		)

	if has_secondary:
		_secondary_btn.focus_neighbor_left = _secondary_btn.get_path_to(_retry_btn) if has_retry else NodePath(".")
		_secondary_btn.focus_neighbor_right = _secondary_btn.get_path_to(_retry_btn) if has_retry else NodePath(".")
		_secondary_btn.focus_neighbor_top = (
			_secondary_btn.get_path_to(last_backup) if last_backup != null else NodePath(".")
		)
		_secondary_btn.focus_neighbor_bottom = (
			_secondary_btn.get_path_to(first_backup) if first_backup != null else NodePath(".")
		)

	for i: int in range(valid_backups.size()):
		var cur: Button = valid_backups[i]
		var prev_ctrl: Button = valid_backups[i - 1] if i > 0 else primary_action
		var next_ctrl: Button = valid_backups[i + 1] if i < valid_backups.size() - 1 else primary_action
		cur.focus_neighbor_left = NodePath(".")
		cur.focus_neighbor_right = NodePath(".")
		cur.focus_neighbor_top = cur.get_path_to(prev_ctrl) if prev_ctrl != null else NodePath(".")
		cur.focus_neighbor_bottom = cur.get_path_to(next_ctrl) if next_ctrl != null else NodePath(".")


func _present_recovery(
	category: String,
	pill_text: String,
	accent_color: Color,
	title_text: String,
	body_text: String,
	retry_label: String,
	secondary_label: String,
	details: Dictionary
) -> void:
	var safe_title: String = _sanitize_player_text(title_text)
	var safe_body: String = _sanitize_player_text(body_text)

	_active_category = category
	_active_details = details.duplicate(true)
	_active_accent = accent_color
	_active_pill_text = pill_text

	last_recovery_event = {
		"category": category,
		"title": safe_title,
		"message": safe_body,
		"retry_label": retry_label,
		"secondary_label": secondary_label,
		"details": _active_details,
		"headless": DisplayServer.get_name() == "headless",
	}

	if _card != null:
		UiThemeFactory.style_panel(_card, "glass", accent_color)
	_set_status_pill(pill_text, accent_color)
	if _title_lbl != null:
		_title_lbl.text = safe_title
		UiThemeFactory.style_outlined_label(
			_title_lbl, 20, UiThemeFactory.COL_HC_FOCUS if UiThemeFactory.is_high_contrast() else accent_color, 4
		)
	if _message_lbl != null:
		_message_lbl.text = safe_body
	if _feedback_lbl != null:
		_feedback_lbl.text = ""
		_feedback_lbl.visible = false
	if _retry_btn != null:
		_retry_btn.text = retry_label
		_retry_btn.visible = not retry_label.is_empty()
	if _secondary_btn != null:
		_secondary_btn.text = secondary_label
		_secondary_btn.visible = not secondary_label.is_empty()
	if _backup_section != null:
		var show_backups: bool = category == "save_load"
		_backup_section.visible = show_backups
		if show_backups:
			refresh_save_backups()
		else:
			_backup_restore_buttons.clear()
			_wire_focus_neighbors()

	recovery_opened.emit(category, _active_details)

	if DisplayServer.get_name() == "headless":
		printerr("[RuntimeRecoveryOverlay] [%s] %s — %s" % [category, safe_title, safe_body])
		visible = false
		return

	if not _saved_mouse_mode:
		_prev_mouse_mode = Input.get_mouse_mode()
		_saved_mouse_mode = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	visible = true
	_open_recovery_focus_scope()


func dismiss(action: String = "dismiss") -> void:
	visible = false
	_focus_scope.close(true)
	if _feedback_lbl != null:
		_feedback_lbl.text = ""
		_feedback_lbl.visible = false
	if _saved_mouse_mode and DisplayServer.get_name() != "headless":
		if action != "new_profile" and action != "return_to_hub":
			Input.set_mouse_mode(_prev_mouse_mode)
		_saved_mouse_mode = false
	recovery_dismissed.emit(action)


func is_recovery_visible() -> bool:
	return visible


func get_current_title_text() -> String:
	return _title_lbl.text if _title_lbl != null else ""


func get_current_message_text() -> String:
	return _message_lbl.text if _message_lbl != null else ""


func get_current_feedback_text() -> String:
	return _feedback_lbl.text if _feedback_lbl != null else ""


func get_backup_restore_buttons() -> Array[Button]:
	return _backup_restore_buttons.duplicate()


func _on_restore_backup_pressed(backup_path: String) -> void:
	if not has_node("/root/GameState"):
		return
	var res: Dictionary = get_node("/root/GameState").call("import_profile_backup", backup_path) as Dictionary
	if bool(res.get("ok", false)):
		dismiss("reloaded")
		return
	var raw_err: String = str(
		res.get(
			"error",
			"Impossibile ripristinare il backup selezionato. Scegli un altro backup oppure crea un nuovo profilo."
		)
	)
	if _feedback_lbl != null:
		_feedback_lbl.text = _sanitize_player_text(raw_err)
		_feedback_lbl.visible = true
	if DisplayServer.get_name() != "headless" and _card != null and is_instance_valid(_card):
		var vp: Viewport = get_viewport()
		var owner: Control = vp.gui_get_focus_owner() if vp != null else null
		if owner == null or not is_instance_valid(owner) or (owner != _card and not _card.is_ancestor_of(owner)):
			var fallback_ctrl: Control = _retry_btn if (_retry_btn != null and _retry_btn.visible) else _secondary_btn
			if fallback_ctrl != null and is_instance_valid(fallback_ctrl):
				fallback_ctrl.call_deferred("grab_focus")


func _on_save_load_failed(reason: String, details: Dictionary) -> void:
	var ctx: Dictionary = details.duplicate(true)
	ctx["reason"] = reason
	var load_body: String = (
		"I file del profilo risultano danneggiati e non possono essere caricati. "
		+ "Per sicurezza sono stati spostati in una cartella di quarantena senza essere eliminati.\n\n"
		+ "Puoi riprovare il caricamento, ripristinare un backup locale qui sotto "
		+ "oppure creare un nuovo profilo mantenendo intatti i file in quarantena."
	)
	_present_recovery(
		"save_load",
		"RIPRISTINO SALVATAGGIO",
		UiThemeFactory.COL_DANGER,
		"Salvataggio danneggiato rilevato",
		load_body,
		"RIPROVA",
		"CREA NUOVO PROFILO",
		ctx
	)


func _on_save_write_failed(scope: String, reason: String, details: Dictionary) -> void:
	var ctx: Dictionary = details.duplicate(true)
	ctx["scope"] = scope
	ctx["reason"] = reason
	var title_txt: String = "Impossibile salvare i progressi"
	var body_txt: String = (
		"Non è stato possibile salvare i progressi correnti sul disco. "
		+ "Verifica spazio disponibile e permessi della cartella di salvataggio, poi riprova."
	)
	if scope == "profile":
		title_txt = "Impossibile salvare il profilo"
		body_txt = (
			"Non è stato possibile salvare il nuovo profilo sul disco. "
			+ "Verifica spazio disponibile e permessi della cartella di salvataggio, poi riprova."
		)
	elif scope == "settings":
		title_txt = "Impossibile salvare le impostazioni"
		body_txt = (
			"Le modifiche alle impostazioni sono attive in questa sessione, "
			+ "ma non è stato possibile salvarle sul disco. Verifica i permessi della cartella e riprova."
		)
	_present_recovery(
		"save_write", "AVVISO SALVATAGGIO", UiThemeFactory.COL_WARN, title_txt, body_txt, "RIPROVA", "CHIUDI", ctx
	)


func _on_scene_load_failed(scene_path: String, reason: String, details: Dictionary) -> void:
	var ctx: Dictionary = details.duplicate(true)
	ctx["scene_path"] = scene_path
	ctx["reason"] = reason
	var is_hub_target: bool = scene_path == HUB_SCENE_PATH
	var body_txt: String = (
		"Non è stato possibile caricare l'area richiesta. "
		+ "Puoi riprovare il caricamento oppure tornare all'Hub del Bunker."
	)
	if is_hub_target:
		body_txt = (
			"Non è stato possibile caricare l'Hub del Bunker. "
			+ "Puoi riprovare il caricamento oppure chiudere questo avviso."
		)
	elif reason == "busy":
		body_txt = (
			"Un altro trasferimento di scena è già in corso. "
			+ "Attendi un istante e riprova oppure torna all'Hub del Bunker."
		)
	_present_recovery(
		"scene_load",
		"RIPRISTINO SCENA",
		UiThemeFactory.COL_WARN,
		"Impossibile caricare la scena",
		body_txt,
		"RIPROVA",
		"CHIUDI" if is_hub_target else "TORNA ALL'HUB",
		ctx
	)


func _on_retry_pressed() -> void:
	match _active_category:
		"save_load":
			if has_node("/root/GameState"):
				var ok: bool = bool(get_node("/root/GameState").call("retry_save_load"))
				if ok:
					dismiss("retry_ok")
				elif _feedback_lbl != null:
					_feedback_lbl.text = "Il salvataggio non è ancora leggibile. Puoi riprovare oppure creare un nuovo profilo."
					_feedback_lbl.visible = true
		"save_write":
			var scope: String = str(_active_details.get("scope", "progress"))
			if has_node("/root/GameState"):
				var err: Error = get_node("/root/GameState").call("retry_failed_write", scope) as Error
				if err == OK:
					dismiss("retry_ok")
				elif _feedback_lbl != null:
					_feedback_lbl.text = "Salvataggio ancora non riuscito. Controlla i permessi della cartella e riprova."
					_feedback_lbl.visible = true
		"scene_load":
			var target_path: String = str(_active_details.get("scene_path", ""))
			var show_prog: bool = bool(_active_details.get("show_progress", true))
			var portal_id: String = str(_active_details.get("from_portal_id", ""))
			dismiss("retry_scene")
			if not target_path.is_empty() and has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("go_to_scene_async", target_path, show_prog, portal_id)
		_:
			dismiss("retry")


func _on_secondary_pressed() -> void:
	match _active_category:
		"save_load":
			dismiss("new_profile")
			if has_node("/root/GameState"):
				get_node("/root/GameState").call("confirm_new_profile_after_corruption")
		"scene_load":
			var target_path: String = str(_active_details.get("scene_path", ""))
			if target_path == HUB_SCENE_PATH:
				dismiss("close")
				return
			dismiss("return_to_hub")
			var cur_scene: Node = get_tree().current_scene if get_tree() != null else null
			var already_in_hub: bool = cur_scene != null and cur_scene.scene_file_path == HUB_SCENE_PATH
			if already_in_hub:
				return
			if has_node("/root/HubSceneRouter"):
				get_node("/root/HubSceneRouter").call("return_to_hub")
		_:
			dismiss("close")
