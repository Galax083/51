extends CanvasLayer

## Autoload SLA Debug Suite (`Alpha 0.6.4`, non distruttiva, Dark Glass).
## Default OFF al boot (`_process` spento quando pannelli e toast sono inattivi).
## Attiva solo in Editor/debug o in build Alpha QA con feature `alpha_debug`; inerte nelle build release standard.

const SAMPLE_BUF_SIZE: int = 120
const UI_REFRESH_INTERVAL: float = 0.15
const TOAST_DURATION_SEC: float = 2.5
const FRAME_SPIKE_INTERVAL_SEC: float = 0.5
const FRAME_SPIKE_THRESHOLD_MS: float = 33.4
const WEAPONS_CATALOG_PATH: String = "res://data/studio_overrides/weapons_catalog.json"
const MONITORED_BUSES: Array[String] = ["Master", "SFX", "BGM", "UI", "Ambient"]
const EVENT_FILTERS: Array[String] = ["ALL", "combat", "match", "progression", "system"]
const FALLBACK_WEAPON_IDS: Array[String] = ["chainsaw_sawjer", "bone_claws_awakened", "goat_skull_totem"]

var watchdog: RuntimeWatchdog = null
var gizmos_3d: DebugGizmos3D = null

var _root_ctrl: Control = null
var _telemetry_panel: PanelContainer = null
var _sandbox_panel: PanelContainer = null
var _inspector_panel: PanelContainer = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null

# Telemetry widgets (F3)
var _tel_metrics_lbl: Label = null
var _tel_fighters_lbl: Label = null
var _tel_weapon_lbl: Label = null
var _tel_path_lbl: Label = null
var _tel_log_lbl: Label = null
var _gfx_toggle_btns: Dictionary = {}

# Sandbox widgets (F5)
var _pause_btn: Button = null
var _slowmo_lbl: Label = null

# Inspector widgets (F7)
var _event_filter: String = "ALL"
var _events_lbl: Label = null
var _audio_lbl: Label = null
var _vfx_lbl: Label = null
var _siag_lbl: Label = null
var _event_filter_btns: Dictionary = {}

# State & zero-alloc ring buffer
var _frame_samples: PackedFloat32Array = PackedFloat32Array()
var _frame_sort_buf: PackedFloat32Array = PackedFloat32Array()
var _sample_idx: int = 0
var _sample_count: int = 0
var _refresh_accum: float = 0.0
var _toast_timer: float = 0.0
var _weapon_swap_cursor: int = 0
var _cached_weapon_ids: Array[String] = []
var _walk_stack: Array[Node] = []
var _fighters_buf: Array[FighterActor] = []
var _dev_tools_enabled: bool = false
var _watchdog_enabled: bool = false
var _spike_timer: Timer = null


func is_dev_tools_enabled() -> bool:
	return _dev_tools_enabled


func _ready() -> void:
	name = "DebugSuite"
	layer = 125
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dev_tools_enabled = BuildCapabilities.are_dev_tools_enabled()
	if not _dev_tools_enabled:
		visible = false
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)
		return

	_frame_samples.resize(SAMPLE_BUF_SIZE)
	_frame_sort_buf.resize(SAMPLE_BUF_SIZE)
	_load_catalog_weapon_ids()

	watchdog = RuntimeWatchdog.new()
	watchdog.name = "RuntimeWatchdog"
	add_child(watchdog)

	gizmos_3d = DebugGizmos3D.new()
	gizmos_3d.name = "DebugGizmos3D"
	add_child(gizmos_3d)

	_build_ui()
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", cb):
			gs.connect("settings_changed", cb)
	close_all()
	_sync_process_state()
	if DisplayServer.get_name() != "headless":
		_spike_timer = Timer.new()
		_spike_timer.name = "FrameSpikeTimer"
		_spike_timer.wait_time = FRAME_SPIKE_INTERVAL_SEC
		_spike_timer.autostart = true
		_spike_timer.timeout.connect(_check_frame_spike)
		add_child(_spike_timer)


func _exit_tree() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		var cb := Callable(self, "_on_settings_changed")
		if gs.has_signal("settings_changed") and gs.is_connected("settings_changed", cb):
			gs.disconnect("settings_changed", cb)
	_fighters_buf.clear()
	_walk_stack.clear()
	_gfx_toggle_btns.clear()
	_event_filter_btns.clear()


func _on_settings_changed() -> void:
	if _root_ctrl != null and is_instance_valid(_root_ctrl):
		UiThemeFactory.apply_shared_theme(_root_ctrl)
	UiThemeFactory.refresh_node_high_contrast(self)


func _load_catalog_weapon_ids() -> void:
	_cached_weapon_ids.clear()
	if FileAccess.file_exists(WEAPONS_CATALOG_PATH):
		var raw: Dictionary = StudioOverridesLoader.load_json_safe(WEAPONS_CATALOG_PATH)
		if raw.has("weapons") and raw["weapons"] is Dictionary:
			var wdict: Dictionary = raw["weapons"] as Dictionary
			for k: Variant in wdict.keys():
				_cached_weapon_ids.append(str(k))
	if _cached_weapon_ids.is_empty():
		for wid: String in FALLBACK_WEAPON_IDS:
			_cached_weapon_ids.append(wid)


func _build_ui() -> void:
	_root_ctrl = Control.new()
	_root_ctrl.name = "DebugSuiteRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_shared_theme(_root_ctrl)
	add_child(_root_ctrl)

	_build_telemetry_panel()
	_build_sandbox_panel()
	_build_inspector_panel()
	_build_toast()


func _make_compact_btn(txt: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(min_w, 28.0)
	UiThemeFactory.apply_caption(b, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	b.pressed.connect(cb)
	return b


func _make_header(
	parent: VBoxContainer,
	title_text: String,
	close_cb: Callable,
	title_col: Color,
	close_btn_name: String = ""
) -> void:
	var row: HBoxContainer = UiThemeFactory.make_hbox(UiThemeFactory.SPACE_XS)
	parent.add_child(row)

	var lbl: Label = UiThemeFactory.make_label(title_text, "caption", title_col, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var close_b: Button = Button.new()
	if not close_btn_name.is_empty():
		close_b.name = close_btn_name
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(28.0, 28.0)
	UiThemeFactory.apply_caption(close_b, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	close_b.pressed.connect(close_cb)
	row.add_child(close_b)


func _build_telemetry_panel() -> void:
	_telemetry_panel = UiThemeFactory.make_panel(
		"default", Color(0.20, 0.85, 0.56, 0.58), Color(0.035, 0.050, 0.075, 0.90), 1
	)
	_telemetry_panel.name = "TelemetryPanel"
	_telemetry_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_telemetry_panel.anchor_left = 0.0
	_telemetry_panel.anchor_top = 0.0
	_telemetry_panel.anchor_right = 0.0
	_telemetry_panel.anchor_bottom = 0.0
	_telemetry_panel.offset_left = 12.0
	_telemetry_panel.offset_top = 12.0
	_telemetry_panel.offset_right = 438.0
	_telemetry_panel.offset_bottom = 402.0
	_root_ctrl.add_child(_telemetry_panel)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_telemetry_panel.add_child(scroll)

	var col: VBoxContainer = UiThemeFactory.make_vbox(UiThemeFactory.SPACE_XS)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)

	_make_header(
		col,
		"TELEMETRY & STATE [F3]  (F4 Gizmo | F5 Sand | F7 Insp | F9 Dump)",
		func() -> void: set_telemetry_visible(false),
		UiThemeFactory.COL_ACCENT,
		"DevCloseButton"
	)

	_tel_metrics_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	col.add_child(_tel_metrics_lbl)

	col.add_child(HSeparator.new())

	_tel_fighters_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_DOSSIER, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	col.add_child(_tel_fighters_lbl)

	_tel_weapon_lbl = UiThemeFactory.make_label(
		"", "caption", UiThemeFactory.COL_CYAN, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	col.add_child(_tel_weapon_lbl)

	col.add_child(HSeparator.new())

	var preset_row: HBoxContainer = UiThemeFactory.make_hbox(3)
	col.add_child(preset_row)
	for pr: String in ["low", "medium", "high", "ultra"]:
		var pr_copy: String = pr
		var on_preset: Callable = func() -> void:
			GameState.apply_graphics_preset(pr_copy)
			GameState.save_settings()
			PerfLogger.log_event("DEBUG_SUITE", "Preset -> %s" % pr_copy)
			_refresh_telemetry()
		preset_row.add_child(_make_compact_btn(pr_copy.to_upper(), on_preset))
	var on_turbo: Callable = func() -> void:
		GameState.apply_graphics_preset("low")
		GameState.vsync_enabled = false
		GameState.apply_video_settings()
		GameState.save_settings()
		PerfLogger.log_event("DEBUG_SUITE", "Turbo 60 FPS attivato")
		_refresh_telemetry()
	var turbo_btn: Button = _make_compact_btn("TURBO 60", on_turbo)
	turbo_btn.name = "DevTurbo60Button"
	preset_row.add_child(turbo_btn)

	var fx_grid: GridContainer = UiThemeFactory.make_grid(3, 3, 3)
	col.add_child(fx_grid)
	var fx_defs: Array[Dictionary] = [
		{"key": "ssao_enabled", "label": "SSAO"},
		{"key": "ssil_enabled", "label": "SSIL"},
		{"key": "sdfgi_enabled", "label": "SDFGI"},
		{"key": "volumetric_fog_enabled", "label": "FOG"},
		{"key": "bloom_enabled", "label": "BLOOM"},
		{"key": "vsync_enabled", "label": "VSYNC"},
	]
	for item: Dictionary in fx_defs:
		var k: String = str(item["key"])
		var lbl_txt: String = str(item["label"])
		var on_toggle: Callable = func() -> void:
			var cur_val: bool = bool(GameState.get(k))
			GameState.set_setting(k, not cur_val)
			PerfLogger.log_event("DEBUG_SUITE", "%s -> %s" % [k, str(not cur_val)])
			_refresh_telemetry()
		var tb: Button = _make_compact_btn(lbl_txt, on_toggle)
		fx_grid.add_child(tb)
		_gfx_toggle_btns[k] = {"btn": tb, "label": lbl_txt}

	var scale_row: HBoxContainer = UiThemeFactory.make_hbox(3)
	col.add_child(scale_row)
	for sc: float in [0.70, 0.85, 1.0]:
		var sc_copy: float = sc
		var sc_pct: int = int(roundf(sc_copy * 100.0))
		var on_scale: Callable = func() -> void:
			GameState.set_setting("scaling_3d_scale", sc_copy)
			PerfLogger.log_event("DEBUG_SUITE", "Scale 3D -> %d%%" % sc_pct)
			_refresh_telemetry()
		scale_row.add_child(_make_compact_btn("Scale %d%%" % sc_pct, on_scale))

	var on_save_log: Callable = func() -> void:
		var path: String = PerfLogger.dump_snapshot(_build_perf_snapshot())
		if _tel_path_lbl != null:
			_tel_path_lbl.text = "Log: %s" % path
		_refresh_telemetry()
	var snap_btn: Button = _make_compact_btn("SALVA LOG SNAPSHOT SU DISCO", on_save_log)
	snap_btn.name = "DevSaveLogButton"
	col.add_child(snap_btn)

	_tel_path_lbl = UiThemeFactory.make_label(
		"Log: %s" % PerfLogger.get_log_file_path(),
		"caption",
		UiThemeFactory.COL_CYAN,
		UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	col.add_child(_tel_path_lbl)

	_tel_log_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_MUTED, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	col.add_child(_tel_log_lbl)


func _build_sandbox_panel() -> void:
	_sandbox_panel = UiThemeFactory.make_panel(
		"default", Color(1.0, 0.72, 0.22, 0.60), Color(0.045, 0.048, 0.072, 0.90), 1
	)
	_sandbox_panel.name = "SandboxPanel"
	_sandbox_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_sandbox_panel.anchor_left = 1.0
	_sandbox_panel.anchor_top = 0.0
	_sandbox_panel.anchor_right = 1.0
	_sandbox_panel.anchor_bottom = 0.0
	_sandbox_panel.offset_left = -336.0
	_sandbox_panel.offset_top = 12.0
	_sandbox_panel.offset_right = -12.0
	_sandbox_panel.offset_bottom = 328.0
	_root_ctrl.add_child(_sandbox_panel)

	var col: VBoxContainer = UiThemeFactory.make_vbox(5)
	_sandbox_panel.add_child(col)

	var on_close_sandbox: Callable = func() -> void:
		_sandbox_panel.visible = false
		_sync_process_state()
	_make_header(col, "SANDBOX & FRAME-STEP [F5]", on_close_sandbox, UiThemeFactory.COL_WARN)

	_slowmo_lbl = UiThemeFactory.make_label(
		"TIME SCALE: 1.00x | PLAY", "caption", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE
	)
	col.add_child(_slowmo_lbl)

	var sm_row: HBoxContainer = UiThemeFactory.make_hbox(3)
	col.add_child(sm_row)
	var slowmo_defs: Array[Dictionary] = [
		{"scale": 0.1, "label": "0.1x"},
		{"scale": 0.25, "label": "0.25x"},
		{"scale": 0.5, "label": "0.5x"},
		{"scale": 1.0, "label": "1.0x"},
	]
	for sm_def: Dictionary in slowmo_defs:
		var scale_copy: float = float(sm_def["scale"])
		var lbl_s: String = str(sm_def["label"])
		var on_slowmo: Callable = func() -> void:
			TimeScaleManager.set_debug_slowmo(scale_copy)
			_refresh_sandbox_status()
			_show_toast("SLOW-MO: %s" % lbl_s)
		sm_row.add_child(_make_compact_btn(lbl_s, on_slowmo))

	var step_row: HBoxContainer = UiThemeFactory.make_hbox(UiThemeFactory.SPACE_XS)
	col.add_child(step_row)
	var on_pause: Callable = func() -> void:
		TimeScaleManager.set_debug_paused(not TimeScaleManager.is_debug_paused())
		_refresh_sandbox_status()
	_pause_btn = _make_compact_btn("PAUSA", on_pause)
	step_row.add_child(_pause_btn)
	step_row.add_child(_make_compact_btn("+1 FRAME [F6]", func() -> void: trigger_frame_step()))

	col.add_child(HSeparator.new())

	var grid: GridContainer = UiThemeFactory.make_grid(2, UiThemeFactory.SPACE_XS, UiThemeFactory.SPACE_XS)
	col.add_child(grid)

	grid.add_child(_make_compact_btn("Refill HP/SP/JP", _cmd_refill_all))
	grid.add_child(_make_compact_btn("Force Guard Break", _cmd_force_guard_break))
	grid.add_child(_make_compact_btn("Force Drop Arma", _cmd_force_drop_weapon))
	grid.add_child(_make_compact_btn("Force Pickup Arma", _cmd_force_pickup_weapon))
	grid.add_child(_make_compact_btn("Swap Arma", _cmd_swap_weapon))
	grid.add_child(_make_compact_btn("Toggle AI", _cmd_toggle_ai))

	col.add_child(_make_compact_btn("Reset Round", _cmd_reset_round))


func _build_inspector_panel() -> void:
	_inspector_panel = UiThemeFactory.make_panel(
		"default", Color(0.22, 0.72, 1.0, 0.58), Color(0.032, 0.046, 0.072, 0.90), 1
	)
	_inspector_panel.name = "InspectorPanel"
	_inspector_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspector_panel.anchor_left = 0.0
	_inspector_panel.anchor_top = 1.0
	_inspector_panel.anchor_right = 0.0
	_inspector_panel.anchor_bottom = 1.0
	_inspector_panel.offset_left = 12.0
	_inspector_panel.offset_top = -302.0
	_inspector_panel.offset_right = 632.0
	_inspector_panel.offset_bottom = -12.0
	_root_ctrl.add_child(_inspector_panel)

	var col: VBoxContainer = UiThemeFactory.make_vbox(UiThemeFactory.SPACE_XS)
	_inspector_panel.add_child(col)

	var on_close_inspector: Callable = func() -> void:
		_inspector_panel.visible = false
		_sync_process_state()
	_make_header(col, "EVENTBUS, AUDIO/VFX & SIAG INSPECTOR [F7]", on_close_inspector, UiThemeFactory.COL_CYAN)

	var filter_row: HBoxContainer = UiThemeFactory.make_hbox(3)
	col.add_child(filter_row)
	for cat: String in EVENT_FILTERS:
		var cat_copy: String = cat
		var on_filter: Callable = func() -> void:
			_event_filter = cat_copy
			_refresh_inspector()
		var fb: Button = _make_compact_btn(cat_copy.to_upper(), on_filter)
		filter_row.add_child(fb)
		_event_filter_btns[cat_copy] = fb

	var split: HBoxContainer = UiThemeFactory.make_hbox(8)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(split)

	var ev_scroll: ScrollContainer = ScrollContainer.new()
	ev_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev_scroll.size_flags_stretch_ratio = 1.45
	ev_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(ev_scroll)

	_events_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_events_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ev_scroll.add_child(_events_lbl)

	var sys_col: VBoxContainer = UiThemeFactory.make_vbox(UiThemeFactory.SPACE_XS)
	sys_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sys_col.size_flags_stretch_ratio = 1.0
	split.add_child(sys_col)

	_audio_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_ACCENT, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	sys_col.add_child(_audio_lbl)

	_vfx_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_WARN, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	sys_col.add_child(_vfx_lbl)

	_siag_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_CYAN, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	sys_col.add_child(_siag_lbl)


func _build_toast() -> void:
	_toast_panel = UiThemeFactory.make_panel("default", UiThemeFactory.COL_CYAN, Color(0.03, 0.05, 0.08, 0.92), 1)
	_toast_panel.name = "DebugToast"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.anchor_left = 1.0
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_right = 1.0
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_left = -390.0
	_toast_panel.offset_top = -62.0
	_toast_panel.offset_right = -14.0
	_toast_panel.offset_bottom = -14.0
	_root_ctrl.add_child(_toast_panel)

	_toast_lbl = UiThemeFactory.make_label("", "caption", UiThemeFactory.COL_TEXT, UiThemeFactory.HUD_MAX_TEXT_SCALE)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)
	_toast_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _dev_tools_enabled:
		return
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	var code: int = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
	var handled: bool = true
	match code:
		KEY_F3:
			toggle_telemetry()
		KEY_F4:
			toggle_gizmos()
		KEY_F5:
			toggle_sandbox()
		KEY_F6:
			trigger_frame_step()
		KEY_F7:
			toggle_inspector()
		KEY_F9:
			trigger_repro_snapshot()
		_:
			handled = false
	if handled:
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _process(delta: float) -> void:
	var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_frame_samples[_sample_idx] = frame_ms
	_sample_idx = (_sample_idx + 1) % SAMPLE_BUF_SIZE
	if _sample_count < SAMPLE_BUF_SIZE:
		_sample_count += 1

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_timer = 0.0
			if _toast_panel != null:
				_toast_panel.visible = false
			_sync_process_state()
			if not is_any_panel_open():
				return

	if not is_any_panel_open():
		return

	_refresh_accum += delta
	if _refresh_accum >= UI_REFRESH_INTERVAL:
		_refresh_accum = 0.0
		if _telemetry_panel != null and _telemetry_panel.visible:
			_refresh_telemetry()
		if _sandbox_panel != null and _sandbox_panel.visible:
			_refresh_sandbox_status()
		if _inspector_panel != null and _inspector_panel.visible:
			_refresh_inspector()


func _sync_process_state() -> void:
	var active: bool = is_any_panel_open() or _toast_timer > 0.0
	set_process(active)
	if watchdog != null:
		watchdog.set_enabled(is_any_panel_open() or _watchdog_enabled)


func _show_toast(message: String) -> void:
	if _toast_lbl == null or _toast_panel == null:
		return
	_toast_lbl.text = message
	_toast_panel.visible = true
	_toast_timer = TOAST_DURATION_SEC
	_sync_process_state()


# ── API pubblica per QA/test ────────────────────────────────────────────────


func toggle_telemetry() -> void:
	if not _dev_tools_enabled:
		return
	set_telemetry_visible(_telemetry_panel == null or not _telemetry_panel.visible)


func set_telemetry_visible(v: bool) -> void:
	if not _dev_tools_enabled or _telemetry_panel == null:
		return
	_telemetry_panel.visible = v
	if v:
		_refresh_accum = 0.0
		_refresh_telemetry()
	_sync_process_state()


func is_telemetry_visible() -> bool:
	return _dev_tools_enabled and _telemetry_panel != null and _telemetry_panel.visible


func toggle_gizmos() -> bool:
	if not _dev_tools_enabled:
		return false
	var on: bool = gizmos_3d.toggle() if gizmos_3d != null else false
	_show_toast("GIZMOS 3D: %s" % ("ON" if on else "OFF"))
	return on


func set_gizmos_enabled(v: bool) -> void:
	if not _dev_tools_enabled:
		return
	if gizmos_3d != null:
		gizmos_3d.set_enabled(v)


func set_watchdog_enabled(v: bool) -> void:
	if not _dev_tools_enabled:
		return
	_watchdog_enabled = v
	_sync_process_state()


func is_watchdog_enabled() -> bool:
	return _watchdog_enabled


func toggle_sandbox() -> void:
	if not _dev_tools_enabled or _sandbox_panel == null:
		return
	_sandbox_panel.visible = not _sandbox_panel.visible
	if _sandbox_panel.visible:
		_refresh_sandbox_status()
	_sync_process_state()


func toggle_inspector() -> void:
	if not _dev_tools_enabled or _inspector_panel == null:
		return
	_inspector_panel.visible = not _inspector_panel.visible
	if _inspector_panel.visible:
		_refresh_inspector()
	_sync_process_state()


func trigger_frame_step() -> void:
	if not _dev_tools_enabled:
		return
	TimeScaleManager.request_frame_step()
	_refresh_sandbox_status()
	_show_toast("FRAME STEP +1 (PAUSED)")


func trigger_repro_snapshot(extra: Dictionary = {}) -> Dictionary:
	if not _dev_tools_enabled:
		return {"ok": false, "error": "dev_tools_disabled"}
	if watchdog != null and not watchdog.is_enabled():
		watchdog.run_immediate_check()
	var ctx: Dictionary = extra.duplicate()
	ctx["p99_ms"] = _compute_p99_ms()
	var res: Dictionary = ReproSnapshotExporter.export_snapshot(get_tree(), ctx)
	if bool(res.get("ok", false)):
		var j_name: String = str(res.get("json_path", "")).get_file()
		_show_toast("SNAPSHOT SALVATO: %s" % j_name)
	else:
		_show_toast("ERRORE EXPORT SNAPSHOT")
	return res


func close_all() -> void:
	if _telemetry_panel != null:
		_telemetry_panel.visible = false
	if _sandbox_panel != null:
		_sandbox_panel.visible = false
	if _inspector_panel != null:
		_inspector_panel.visible = false
	if _toast_panel != null:
		_toast_panel.visible = false
	_toast_timer = 0.0
	_watchdog_enabled = false
	set_gizmos_enabled(false)
	_sync_process_state()


func is_any_panel_open() -> bool:
	return (
		(_telemetry_panel != null and _telemetry_panel.visible)
		or (_sandbox_panel != null and _sandbox_panel.visible)
		or (_inspector_panel != null and _inspector_panel.visible)
	)


# ── Helpers scene traversal & refresh ───────────────────────────────────────


func _check_frame_spike() -> void:
	var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	if frame_ms <= FRAME_SPIKE_THRESHOLD_MS:
		return
	var fps: int = int(Performance.get_monitor(Performance.TIME_FPS))
	var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prim: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var tree: SceneTree = get_tree()
	var cur: Node = tree.current_scene if tree != null else null
	var sc: String = str(cur.name) if cur != null else "none"
	var flags: String = (
		"preset=%s ssao=%s ssil=%s sdfgi=%s fog=%s"
		% [
			GameState.graphics_preset,
			str(GameState.ssao_enabled),
			str(GameState.ssil_enabled),
			str(GameState.sdfgi_enabled),
			str(GameState.volumetric_fog_enabled),
		]
	)
	PerfLogger.log_spike(fps, frame_ms, dc, prim, sc, flags)


func _build_perf_snapshot() -> Dictionary:
	var fps: int = int(Performance.get_monitor(Performance.TIME_FPS))
	var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram_mb: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var tree: SceneTree = get_tree()
	var cur_scene: Node = tree.current_scene if tree != null else null
	var scene_name: String = "none"
	if cur_scene != null:
		scene_name = cur_scene.scene_file_path if not cur_scene.scene_file_path.is_empty() else str(cur_scene.name)
	var shadow_lights: int = RenderPipeline2026.count_active_shadow_lights(cur_scene)
	return {
		"fps": fps,
		"frame_time_ms": frame_ms,
		"draw_calls": draw_calls,
		"primitives": primitives,
		"vram_mb": vram_mb,
		"shadow_lights": shadow_lights,
		"active_scene": scene_name,
	}


func _collect_fighters() -> void:
	_fighters_buf.clear()
	var tree: SceneTree = get_tree()
	if tree == null or tree.current_scene == null:
		return
	_walk_stack.clear()
	_walk_stack.append(tree.current_scene)
	while not _walk_stack.is_empty():
		var n: Node = _walk_stack.pop_back()
		if not is_instance_valid(n):
			continue
		if n is FighterActor:
			_fighters_buf.append(n as FighterActor)
		var cc: int = n.get_child_count()
		for i: int in range(cc):
			_walk_stack.append(n.get_child(i))


func _compute_p99_ms() -> float:
	if _sample_count <= 0:
		return Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	for i: int in range(_sample_count):
		_frame_sort_buf[i] = _frame_samples[i]
	# Insertion sort in-place su max 120 float (zero alloc)
	for i: int in range(1, _sample_count):
		var key_v: float = _frame_sort_buf[i]
		var j: int = i - 1
		while j >= 0 and _frame_sort_buf[j] > key_v:
			_frame_sort_buf[j + 1] = _frame_sort_buf[j]
			j -= 1
		_frame_sort_buf[j + 1] = key_v
	var idx: int = clampi(int(ceilf(float(_sample_count) * 0.99)) - 1, 0, _sample_count - 1)
	return _frame_sort_buf[idx]


func _get_frame_phase_label(f: FighterActor) -> String:
	if f.sim == null:
		return "-"
	if f.sim.state != FighterSimulation.State.ATTACKING:
		return "-"
	if f.sim.in_active_window:
		return "active"
	var dur: float = maxf(0.01, f.sim.move_duration)
	if f.sim.move_elapsed < dur * 0.45:
		return "startup"
	return "recovery"


func _refresh_telemetry() -> void:
	var fps: int = int(Performance.get_monitor(Performance.TIME_FPS))
	var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var p99_ms: float = _compute_p99_ms()
	var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var vram_mb: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var obj_cnt: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var orphan_cnt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var wd_err: int = watchdog.get_error_count() if watchdog != null else 0
	var wd_warn: int = watchdog.get_warning_count() if watchdog != null else 0

	if _tel_metrics_lbl != null:
		var col: Color = (
			UiThemeFactory.COL_ACCENT
			if fps >= 55
			else (UiThemeFactory.COL_WARN if fps >= 30 else UiThemeFactory.COL_DANGER)
		)
		UiThemeFactory.set_text_color(_tel_metrics_lbl, col)
		_tel_metrics_lbl.text = (
			"FPS: %d | %.2f ms (p99: %.2f ms) | DC: %d\n" % [fps, frame_ms, p99_ms, dc]
			+ "VRAM: %.1f MB | Obj: %d | Orphan: %d | WD: %dE/%dW" % [vram_mb, obj_cnt, orphan_cnt, wd_err, wd_warn]
		)

	_collect_fighters()
	if _tel_fighters_lbl != null:
		if _fighters_buf.is_empty():
			_tel_fighters_lbl.text = "Fighters: (nessun FighterActor nella scena)"
		else:
			var lines: PackedStringArray = PackedStringArray()
			for f: FighterActor in _fighters_buf:
				var mv: Dictionary = f.get_current_move()
				var mv_id: String = str(mv.get("id", mv.get("move_id", "-")))
				var phase: String = _get_frame_phase_label(f)
				var guard_v: float = f.sim.guard_meter if f.sim != null else 0.0
				var ai_str: String = ""
				if f.is_ai and f._ai != null:
					ai_str = " | AI:%s(%s)" % [f._ai.current_action, f.ai_difficulty]
				(
					lines
					. append(
						(
							"P%d %s [%s] mv=%s (%s) HP:%.0f SP:%.0f JP:%.0f G:%.0f%s"
							% [
								f.player_slot,
								f.fighter_id,
								f.get_state_name(),
								mv_id,
								phase,
								f.hp,
								f.sp,
								f.jp,
								guard_v,
								ai_str,
							]
						)
					)
				)
			_tel_fighters_lbl.text = "\n".join(lines)

	if _tel_weapon_lbl != null:
		if _fighters_buf.is_empty():
			_tel_weapon_lbl.text = "WeaponActor: -"
		else:
			var wlines: PackedStringArray = PackedStringArray()
			for f: FighterActor in _fighters_buf:
				if f.has_method("get_weapon_debug_state"):
					var wvar: Variant = f.call("get_weapon_debug_state")
					if wvar is Dictionary:
						var wd: Dictionary = wvar as Dictionary
						(
							wlines
							. append(
								(
									"P%d Wpn: %s | sock=%s | cls=%s | vel=%.2f | d=%.2f | clamp=%d"
									% [
										f.player_slot,
										str(wd.get("state", "UNKNOWN")),
										str(wd.get("active_socket", "-")),
										str(wd.get("impact_class", "-")),
										float(wd.get("speed", 0.0)),
										float(wd.get("pickup_distance", 0.0)),
										int(wd.get("clamp_count", 0)),
									]
								)
							)
						)
						continue
				wlines.append("P%d Wpn: legacy/inline (tip_y=%.2f)" % [f.player_slot, f.get_weapon_tip_pos().y])
			_tel_weapon_lbl.text = "\n".join(wlines)

	for k_var: Variant in _gfx_toggle_btns.keys():
		var k: String = str(k_var)
		var entry: Dictionary = _gfx_toggle_btns[k]
		var btn: Button = entry["btn"] as Button
		var on: bool = bool(GameState.get(k))
		btn.text = "%s:%s" % [str(entry["label"]), "ON" if on else "off"]

	if _tel_log_lbl != null:
		var recent: PackedStringArray = PerfLogger.get_recent_lines(4)
		_tel_log_lbl.text = "\n".join(recent) if not recent.is_empty() else "(PerfLogger vuoto)"


func _refresh_sandbox_status() -> void:
	if _slowmo_lbl != null:
		var paused: bool = TimeScaleManager.is_debug_paused()
		_slowmo_lbl.text = (
			"TIME SCALE: %.2fx | %s"
			% [
				TimeScaleManager.get_debug_slowmo(),
				"PAUSED" if paused else "PLAY",
			]
		)
	if _pause_btn != null:
		_pause_btn.text = "RIPRENDI" if TimeScaleManager.is_debug_paused() else "PAUSA"


func _refresh_inspector() -> void:
	for cat_var: Variant in _event_filter_btns.keys():
		var cat: String = str(cat_var)
		var b: Button = _event_filter_btns[cat] as Button
		b.modulate = UiThemeFactory.COL_CYAN if cat == _event_filter else Color.WHITE

	if _events_lbl != null:
		var evs: Array[Dictionary] = EventBus.get_recent_events(_event_filter)
		if evs.is_empty():
			_events_lbl.text = "EventBus (%s): (nessun evento)" % _event_filter
		else:
			var lines: PackedStringArray = PackedStringArray()
			var start_i: int = maxi(0, evs.size() - 18)
			for i: int in range(evs.size() - 1, start_i - 1, -1):
				var ev: Dictionary = evs[i]
				(
					lines
					. append(
						(
							"[%s] %s: %s"
							% [
								str(ev.get("category", "")),
								str(ev.get("signal", "")),
								str(ev.get("details", {})),
							]
						)
					)
				)
			_events_lbl.text = "\n".join(lines)

	if _audio_lbl != null:
		var bus_lines: PackedStringArray = PackedStringArray()
		bus_lines.append("AUDIO BUSES (dB):")
		for bname: String in MONITORED_BUSES:
			var idx: int = AudioServer.get_bus_index(bname)
			if idx >= 0:
				var pk: float = AudioServer.get_bus_peak_volume_left_db(idx, 0)
				bus_lines.append("  %s: %.1f dB" % [bname, pk])
			else:
				bus_lines.append("  %s: N/A" % bname)
		var active_players: int = _count_active_audio_players()
		bus_lines.append("Active Players: %d" % active_players)
		_audio_lbl.text = "\n".join(bus_lines)

	if _vfx_lbl != null:
		var vfx_stats: Dictionary = _count_vfx_and_monitors()
		_vfx_lbl.text = (
			"VFX: GPU=%d CPU=%d\nMonitors: %d (fallback=%d)"
			% [
				int(vfx_stats["gpu"]),
				int(vfx_stats["cpu"]),
				int(vfx_stats["monitors"]),
				int(vfx_stats["monitors_fb"]),
			]
		)

	if _siag_lbl != null:
		var vis_ov: Dictionary = StudioOverridesLoader.load_visual_overrides()
		var core_ov: Dictionary = StudioOverridesLoader.load_core_overrides()
		var aud_ov: Dictionary = StudioOverridesLoader.load_audio_mapping()
		var cat_ok: bool = (
			FileAccess.file_exists(WEAPONS_CATALOG_PATH)
			and not StudioOverridesLoader.load_json_safe(WEAPONS_CATALOG_PATH).is_empty()
		)
		_siag_lbl.text = (
			"SIAG OVERRIDES:\n  catalog=%s (%d wpn)\n  visual=%d core=%d audio=%d"
			% [
				"OK" if cat_ok else "MISSING",
				_cached_weapon_ids.size(),
				vis_ov.size(),
				core_ov.size(),
				aud_ov.size(),
			]
		)


func _count_active_audio_players() -> int:
	var count: int = 0
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return 0
	_walk_stack.clear()
	_walk_stack.append(tree.root)
	while not _walk_stack.is_empty():
		var n: Node = _walk_stack.pop_back()
		if not is_instance_valid(n):
			continue
		if n is AudioStreamPlayer and (n as AudioStreamPlayer).playing:
			count += 1
		elif n is AudioStreamPlayer3D and (n as AudioStreamPlayer3D).playing:
			count += 1
		elif n is AudioStreamPlayer2D and (n as AudioStreamPlayer2D).playing:
			count += 1
		var cc: int = n.get_child_count()
		for i: int in range(cc):
			_walk_stack.append(n.get_child(i))
	return count


func _count_vfx_and_monitors() -> Dictionary:
	var gpu_c: int = 0
	var cpu_c: int = 0
	var mon_c: int = 0
	var mon_fb: int = 0
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		_walk_stack.clear()
		_walk_stack.append(tree.current_scene)
		while not _walk_stack.is_empty():
			var n: Node = _walk_stack.pop_back()
			if not is_instance_valid(n):
				continue
			if n is GPUParticles3D:
				gpu_c += 1
			elif n is CPUParticles3D:
				cpu_c += 1
			elif n is DiegeticVideoMonitor:
				mon_c += 1
				if (n as DiegeticVideoMonitor).is_fallback_active():
					mon_fb += 1
			var cc: int = n.get_child_count()
			for i: int in range(cc):
				_walk_stack.append(n.get_child(i))
	return {"gpu": gpu_c, "cpu": cpu_c, "monitors": mon_c, "monitors_fb": mon_fb}


# ── Sandbox Combat Commands (F5) ────────────────────────────────────────────


func _cmd_refill_all() -> void:
	_collect_fighters()
	for f: FighterActor in _fighters_buf:
		if f.sim != null:
			f.sim.hp = f.sim.max_hp
			f.sim.sp = f.sim.max_sp
			f.sim.jp = f.sim.max_jp
			f.sim.guard_meter = 100.0
			f.hp = f.sim.hp
			f.sp = f.sim.sp
			f.jp = f.sim.jp
			f.hp_changed.emit(f.sim.hp, f.sim.max_hp)
			f.sp_changed.emit(f.sim.sp, f.sim.max_sp)
			f.jp_changed.emit(f.sim.jp, f.sim.max_jp)
	_show_toast("REFILL HP/SP/JP (%d)" % _fighters_buf.size())


func _cmd_force_guard_break() -> void:
	_collect_fighters()
	for f: FighterActor in _fighters_buf:
		if f.is_ai or f.player_slot == 2:
			if f.sim != null:
				f.sim.guard_meter = 0.0
			if f.has_method("_enter_guard_broken"):
				f.call("_enter_guard_broken")
			_show_toast("GUARD BREAK -> P%d" % f.player_slot)
			return
	_show_toast("NESSUN BERSAGLIO P2")


func _cmd_force_drop_weapon() -> void:
	_collect_fighters()
	for f: FighterActor in _fighters_buf:
		if f.has_method("force_drop_weapon"):
			f.call("force_drop_weapon")
			_show_toast("DROP ARMA -> P%d" % f.player_slot)
			return
		if f.has_method("drop_weapon"):
			f.call("drop_weapon")
			_show_toast("DROP ARMA -> P%d" % f.player_slot)
			return
	_show_toast("WeaponActor drop hook non presente")


func _cmd_force_pickup_weapon() -> void:
	_collect_fighters()
	for f: FighterActor in _fighters_buf:
		if f.has_method("force_pickup_weapon"):
			f.call("force_pickup_weapon")
			_show_toast("PICKUP ARMA -> P%d" % f.player_slot)
			return
		if f.has_method("pickup_weapon"):
			f.call("pickup_weapon")
			_show_toast("PICKUP ARMA -> P%d" % f.player_slot)
			return
	_show_toast("WeaponActor pickup hook non presente")


func _cmd_swap_weapon() -> void:
	if _cached_weapon_ids.is_empty():
		_load_catalog_weapon_ids()
	var wid: String = _cached_weapon_ids[_weapon_swap_cursor % _cached_weapon_ids.size()]
	_weapon_swap_cursor = (_weapon_swap_cursor + 1) % _cached_weapon_ids.size()
	_collect_fighters()
	for f: FighterActor in _fighters_buf:
		if f.player_slot == 1:
			if f.has_method("swap_weapon"):
				f.call("swap_weapon", wid)
				_show_toast("SWAP ARMA -> %s" % wid)
				return
			if f.has_method("equip_weapon"):
				f.call("equip_weapon", wid)
				_show_toast("EQUIP ARMA -> %s" % wid)
				return
	_show_toast("ARMA TARGET: %s (hook assente)" % wid)


func _cmd_toggle_ai() -> void:
	_collect_fighters()
	for f: FighterActor in _fighters_buf:
		if f.player_slot == 2:
			f.is_ai = not f.is_ai
			_show_toast("P2 AI: %s" % ("ON" if f.is_ai else "OFF"))
			return
	_show_toast("NESSUN FIGHTER P2")


func _cmd_reset_round() -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.current_scene != null:
		var cs: Node = tree.current_scene
		if cs.has_method("reset_training_state") and bool(cs.get("_is_training")):
			cs.call("reset_training_state")
			_show_toast("RESET TRAINING ROUND")
			return
		if cs.has_method("_start_round"):
			cs.call("_start_round")
			_show_toast("RESET ROUND")
			return
	_show_toast("NESSUNA SCENA MATCH ATTIVA")
