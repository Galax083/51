class_name TrainingPresetVerify
extends RefCounted

## Verifica headless per TrainingSessionController (preset persistenti) e
## TrainingReversalController (8 slot pesati, ritardi in frame, banche indipendenti,
## zero allocazioni per-frame, fallback corruzione e non-interference fuori training).


static func run_checks(tr16: Node, tr_pf: FighterActor, tr_ef: FighterActor) -> bool:
	var tr_rec_bank: TrainingDummyRecorder = tr16._dummy_recorder
	var trp_next_action_ok: bool = InputMap.has_action("training_next_preset")
	var trp_iso_dir: String = "user://training_presets_verify_tmp"
	var trp_ctrl: TrainingSessionController = TrainingSessionController.new(trp_iso_dir)
	tr16._training_session_controller = trp_ctrl
	var trp_rev: TrainingReversalController = tr16._training_reversal_controller
	trp_rev.reset_matrix()
	tr_rec_bank.clear()
	var trp_8slot_ok: bool = (
		TrainingDummyRecorder.SLOT_COUNT == 8
		and TrainingReversalController.SLOT_COUNT == 8
		and tr16._training_slot_btns.size() == 8
	)

	for trp_s: int in range(3):
		tr_rec_bank.set_active_slot(trp_s)
		tr_rec_bank.start_recording()
		var trp_btn: int = (
			TrainingDummyRecorder.BTN_LIGHT
			if trp_s == 0
			else (TrainingDummyRecorder.BTN_GRAB if trp_s == 1 else TrainingDummyRecorder.BTN_SPECIAL)
		)
		tr_rec_bank.push_frame(0.0, 0.0, TrainingDummyRecorder.REL_NEUTRAL, trp_btn)
		tr_rec_bank.push_frame(0.0, 0.0, TrainingDummyRecorder.REL_NEUTRAL, TrainingDummyRecorder.BTN_NONE)
		tr_rec_bank.stop_recording()

	trp_rev.set_slot_weight(0, 3)
	trp_rev.set_slot_weight(1, 1)
	trp_rev.set_slot_weight(2, 1)
	trp_rev.set_slot_delay_frames(2, 2)
	trp_rev.set_trigger_slot_enabled(TrainingReversalController.TRIGGER_WAKEUP, 0, true)
	trp_rev.set_trigger_slot_enabled(TrainingReversalController.TRIGGER_WAKEUP, 1, true)
	trp_rev.set_trigger_slot_enabled(TrainingReversalController.TRIGGER_WAKEUP, 2, true)
	trp_rev.set_trigger_slot_enabled(TrainingReversalController.TRIGGER_GUARD_RECOVERY, 0, true)
	trp_rev.set_trigger_slot_enabled(TrainingReversalController.TRIGGER_HIT_RECOVERY, 1, true)

	trp_rev.set_rng_seed(424242)
	var trp_counts: PackedInt32Array = PackedInt32Array([0, 0, 0])
	for _trp_t: int in range(500):
		var trp_pick: int = trp_rev.pick_weighted_slot(TrainingReversalController.TRIGGER_WAKEUP)
		if trp_pick >= 0 and trp_pick < 3:
			trp_counts[trp_pick] += 1
	var trp_weight_ok: bool = (
		trp_counts[0] > 250
		and trp_counts[0] < 350
		and trp_counts[1] > 60
		and trp_counts[1] < 145
		and trp_counts[2] > 60
		and trp_counts[2] < 145
	)

	trp_rev.set_trigger_mask(TrainingReversalController.TRIGGER_WAKEUP, 1 << 2)
	tr_rec_bank.stop_playback()
	tr_ef.sim.state = FighterSimulation.State.GROUNDED_WAKEUP
	tr_ef.sim.grounded_timer = 0.0
	tr_ef.sim.state_timer = 0.005
	tr_ef._physics_process(0.016)
	var trp_delay_f0: bool = (
		trp_rev.has_pending_reversal() and trp_rev.get_pending_delay_frames() == 2 and not tr_rec_bank.is_playing()
	)
	tr_ef._physics_process(0.016)
	var trp_delay_f1: bool = (
		trp_rev.has_pending_reversal() and trp_rev.get_pending_delay_frames() == 1 and not tr_rec_bank.is_playing()
	)
	tr_ef._physics_process(0.016)
	var trp_delay_f2: bool = (
		not trp_rev.has_pending_reversal()
		and (tr_rec_bank.is_playing() or tr_ef.sim.state == FighterSimulation.State.ATTACKING)
	)
	tr_rec_bank.stop_playback()
	trp_rev.cancel_pending()

	tr_ef.sim.state = FighterSimulation.State.BLOCKING
	tr_ef.sim.state_timer = 0.005
	tr_ef._physics_process(0.016)
	var trp_guard_slot_ok: bool = trp_rev.get_last_triggered_slot() == 0
	tr_rec_bank.stop_playback()
	tr_ef.sim.state = FighterSimulation.State.HITSTUN
	tr_ef.sim.state_timer = 0.005
	tr_ef._physics_process(0.016)
	var trp_hit_slot_ok: bool = trp_rev.get_last_triggered_slot() == 1
	tr_rec_bank.stop_playback()

	trp_rev.set_trigger_mask(TrainingReversalController.TRIGGER_WAKEUP, (1 << 0) | (1 << 1) | (1 << 2))
	tr_rec_bank.start_playback_slot(0, true)
	var trp_mem_before: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	for _trp_f: int in range(120):
		tr_rec_bank.step_playback()
		trp_rev.pick_weighted_slot(TrainingReversalController.TRIGGER_WAKEUP)
	var trp_mem_after: float = Performance.get_monitor(Performance.MEMORY_STATIC)
	var trp_zero_alloc_ok: bool = (trp_mem_after - trp_mem_before) <= 0.0
	tr_rec_bank.stop_playback()

	tr_pf.global_position = Vector3(-2.1, 0.02, 0.4)
	tr_ef.global_position = Vector3(1.8, 0.02, -0.3)
	tr_pf._rig_mount.rotation.y = 0.45
	tr_pf.sim.hp = 720.0
	tr_pf.sim.sp = 61.0
	if tr16._arena_cam != null:
		tr16._arena_cam.add_manual_orbit(0.35, 0.12, 3.0)
	var trp_s1: bool = tr16.save_training_preset("Corner Pressure")
	tr_pf.global_position = Vector3(-0.5, 0.02, 0.0)
	tr_pf.sim.hp = 450.0
	var trp_s2: bool = tr16.save_training_preset("Anti Air")
	tr_pf.global_position = Vector3(-3.0, 0.02, 0.2)
	tr_pf.sim.hp = 180.0
	var trp_s3: bool = tr16.save_training_preset("Low Health Comeback")

	var trp_fresh_ctrl: TrainingSessionController = TrainingSessionController.new(trp_iso_dir)
	tr16._training_session_controller = trp_fresh_ctrl
	var trp_matchup: String = TrainingSessionController.build_matchup_key(tr_pf.fighter_id, tr_ef.fighter_id)
	var trp_listed: Array[Dictionary] = trp_fresh_ctrl.list_presets(trp_matchup)
	var trp_loaded_p1: bool = tr16.load_training_preset("corner_pressure")
	var trp_persist_ok: bool = (
		trp_s1
		and trp_s2
		and trp_s3
		and trp_listed.size() >= 3
		and trp_loaded_p1
		and tr_pf.global_position.distance_to(Vector3(-2.1, 0.02, 0.4)) < 0.01
		and absf(tr_pf._rig_mount.rotation.y - 0.45) < 0.01
		and absf(tr_pf.sim.hp - 720.0) < 0.1
		and absf(tr_pf.sim.sp - 61.0) < 0.1
		and trp_rev.get_slot_weight(0) == 3
		and trp_rev.get_slot_delay_frames(2) == 2
	)

	var trp_corrupt_path: String = trp_fresh_ctrl.get_preset_path(trp_matchup, "corrupt_slot")
	var trp_cf: FileAccess = FileAccess.open(trp_corrupt_path, FileAccess.WRITE)
	if trp_cf != null:
		trp_cf.store_string("{not valid json")
		trp_cf.close()
	var trp_corrupt_fb_ok: bool = not tr16.load_training_preset("corrupt_slot")
	var trp_oob_snap: Dictionary = (
		trp_fresh_ctrl
		. sanitize_fighter_snapshot(
			{
				"position": [999.0, 50.0, -999.0],
				"facing_yaw": 0.0,
				"form_index": 0,
				"sim": {"active_move_id": "nonexistent_legacy_move_999"},
			},
			tr_pf.fighter_data,
			tr16._bounds_radius,
			tr16._arena_bounds_rect,
			Vector3(-2.8, 0.02, 0.0)
		)
	)
	var trp_clamped_pos: Vector3 = trp_oob_snap.get("position", Vector3.ZERO) as Vector3
	var trp_clean_sim: Dictionary = trp_oob_snap.get("sim", {}) as Dictionary
	var trp_sanitize_ok: bool = (
		trp_clamped_pos.length() <= tr16._bounds_radius + 6.5
		and trp_clamped_pos.y <= 6.01
		and str(trp_clean_sim.get("active_move_id", "bad")) == ""
	)

	tr_ef.training_mode = false
	tr_rec_bank.stop_playback()
	trp_rev.cancel_pending()
	tr_ef.sim.state = FighterSimulation.State.GROUNDED_WAKEUP
	tr_ef.sim.grounded_timer = 0.0
	tr_ef.sim.state_timer = 0.005
	tr_ef._physics_process(0.016)
	var trp_nontrain_ok: bool = (not tr_rec_bank.is_playing()) and (not trp_rev.has_pending_reversal())
	tr_ef.training_mode = true

	trp_fresh_ctrl.delete_preset(trp_matchup, "corner_pressure")
	trp_fresh_ctrl.delete_preset(trp_matchup, "anti_air")
	trp_fresh_ctrl.delete_preset(trp_matchup, "low_health_comeback")
	trp_fresh_ctrl.delete_preset(trp_matchup, "corrupt_slot")

	return (
		trp_next_action_ok
		and trp_8slot_ok
		and trp_weight_ok
		and trp_delay_f0
		and trp_delay_f1
		and trp_delay_f2
		and trp_guard_slot_ok
		and trp_hit_slot_ok
		and trp_zero_alloc_ok
		and trp_persist_ok
		and trp_corrupt_fb_ok
		and trp_sanitize_ok
		and trp_nontrain_ok
	)
