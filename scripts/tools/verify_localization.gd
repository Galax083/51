extends SceneTree

## Headless runtime verification for Godot 4 TranslationServer gettext adoption.
## Run with: godot --headless --path . -s res://scripts/tools/verify_localization.gd

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("[verify_localization] FAIL: " + msg)


func _initialize() -> void:
	# 1. Verify EN and IT catalogs load via TranslationServer
	TranslationServer.set_locale("en")
	_assert(TranslationServer.translate("TITLE_MENU_SETTINGS") == "•  Settings", "EN TITLE_MENU_SETTINGS mismatch")
	_assert(TranslationServer.translate("INPUT_DEVICE_KBM") == "KEYBOARD / MOUSE", "EN INPUT_DEVICE_KBM mismatch")
	_assert(
		TranslationServer.translate("STEAM_STATUS_TERMINAL") == "In the Slug Bunker Terminal",
		"EN STEAM_STATUS_TERMINAL mismatch"
	)
	_assert(TranslationServer.translate("Sequenza del Cortile") == "Courtyard Sequence", "EN Nastysean move 1 mismatch")
	_assert(
		TranslationServer.translate("MOD_NASTYSEAN_STAMINA_MALUS") == "Stamina Penalty (+25% L1/Dash CD)",
		"EN stamina malus mismatch"
	)

	TranslationServer.set_locale("it")
	_assert(TranslationServer.translate("TITLE_MENU_SETTINGS") == "•  Impostazioni", "IT TITLE_MENU_SETTINGS mismatch")
	_assert(TranslationServer.translate("INPUT_DEVICE_KBM") == "TASTIERA / MOUSE", "IT INPUT_DEVICE_KBM mismatch")
	_assert(
		TranslationServer.translate("STEAM_STATUS_TERMINAL") == "Nel Terminale Slug Bunker",
		"IT STEAM_STATUS_TERMINAL mismatch"
	)
	_assert(
		TranslationServer.translate("Sequenza del Cortile") == "Sequenza del Cortile", "IT Nastysean move 1 mismatch"
	)
	_assert(
		TranslationServer.translate("MOD_NASTYSEAN_STAMINA_MALUS") == "Malus Stamina (+25% CD L1/Dash)",
		"IT stamina malus mismatch"
	)

	# 1b. Verify P0 gameplay, captions, AccessKit, and interruption/recovery keys in EN and IT
	TranslationServer.set_locale("en")
	_assert(
		TranslationServer.translate("CAPTION_ANNOUNCER_FIGHT") == "ANNOUNCER: FIGHT!", "EN announcer caption mismatch"
	)
	_assert(TranslationServer.translate("CAPTION_SFX_HIT") == "[Heavy strike]", "EN SFX caption mismatch")
	_assert(
		TranslationServer.translate("CAPTION_AMBIENT_STRAGER_WIND") == "[Icy wind in the distance]",
		"EN ambient caption mismatch"
	)
	_assert(
		"looping feed" in TranslationServer.translate("CAPTION_MONITOR_HUB_CCTV"),
		"EN Hub CCTV monitor caption mismatch"
	)
	_assert(
		"tournament match broadcast" in TranslationServer.translate("CAPTION_MONITOR_ARENA_FEED"),
		"EN Arena monitor caption mismatch"
	)
	_assert(TranslationServer.translate("HUD_A11Y_TOAST") == "HUD notification", "EN HUD AccessKit label mismatch")
	_assert(
		TranslationServer.translate("TOURNAMENT_A11Y_CHECKLIST_PROGRESS") == "Training checklist progress",
		"EN Tournament AccessKit label mismatch"
	)
	_assert(
		(
			TranslationServer.translate("SETTINGS_ACCESS_CAPTIONS")
			== "Subtitles (Closed Captions — Announcer & Video Monitors)"
		),
		"EN TitleScreen Accessibility caption toggle mismatch"
	)
	_assert(
		TranslationServer.translate("RECONNECT_MODAL_TITLE") == "CONTROLLER DISCONNECTED",
		"EN GamepadReconnectModal title mismatch"
	)
	_assert(
		TranslationServer.translate("RECOVERY_SAVE_LOAD_TITLE") == "Corrupted save detected",
		"EN RuntimeRecoveryOverlay title mismatch"
	)
	_assert(TranslationServer.translate("PAUSE_MATCH_TITLE") == "MATCH PAUSED", "EN MatchPauseOverlay title mismatch")
	_assert(
		TranslationServer.translate("HUB_MENU_TITLE") == "BUNKER MULTI-MENU",
		"EN SlugBunkerHub Multi-Menu title mismatch"
	)
	_assert(
		TranslationServer.translate("MATCH_BTN_INSTANT_REMATCH") == "↺  INSTANT REMATCH",
		"EN TournamentMatch post-match button mismatch"
	)

	TranslationServer.set_locale("it")
	_assert(
		TranslationServer.translate("CAPTION_ANNOUNCER_FIGHT") == "ANNUNCIATORE: COMBATTI!",
		"IT announcer caption mismatch"
	)
	_assert(TranslationServer.translate("CAPTION_SFX_HIT") == "[Colpo potente]", "IT SFX caption mismatch")
	_assert(
		TranslationServer.translate("CAPTION_AMBIENT_STRAGER_WIND") == "[Vento gelido in lontananza]",
		"IT ambient caption mismatch"
	)
	_assert(TranslationServer.translate("HUD_A11Y_TOAST") == "Notifica HUD", "IT HUD AccessKit label mismatch")
	_assert(
		TranslationServer.translate("RECONNECT_MODAL_TITLE") == "CONTROLLER DISCONNESSO",
		"IT GamepadReconnectModal title mismatch"
	)
	_assert(
		TranslationServer.translate("HUB_MENU_TITLE") == "MULTI-MENU BUNKER",
		"IT SlugBunkerHub Multi-Menu title mismatch"
	)

	# 2. Verify unsupported locale falls back to English
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		_assert(gs.call("normalize_locale", "fr_FR") == "en", "Unsupported locale fr_FR should fall back to en")
		_assert(gs.call("normalize_locale", "it_IT") == "it", "Italian locale it_IT should normalize to it")
		_assert(gs.call("normalize_locale", "en_US") == "en", "English locale en_US should normalize to en")

		# 3. Verify live locale switching emits locale_changed and updates rank
		var emitted: Array[String] = []
		gs.connect("locale_changed", func(loc: String): emitted.append(loc))
		gs.call("set_locale", "en", false)
		_assert(TranslationServer.get_locale().begins_with("en"), "set_locale('en') did not update TranslationServer")
		gs.call("set_locale", "it", false)
		_assert(TranslationServer.get_locale().begins_with("it"), "set_locale('it') did not update TranslationServer")
		_assert(emitted.size() >= 1, "locale_changed signal did not emit on locale switch")

	# 4. Verify GameDatabase localized getters
	var gdb: Node = root.get_node_or_null("GameDatabase")
	if gdb != null:
		TranslationServer.set_locale("en")
		var ch_en: Dictionary = gdb.call("get_character", "nastysean")
		_assert("Agile rapper" in str(ch_en.get("bio", "")), "GameDatabase.get_character('nastysean') EN bio mismatch")
		TranslationServer.set_locale("it")
		var ch_it: Dictionary = gdb.call("get_character", "nastysean")
		_assert("Rapper agile" in str(ch_it.get("bio", "")), "GameDatabase.get_character('nastysean') IT bio mismatch")

	# 5. Verify nastysean.tres resource localization & baseline invariant
	var ns_res: Resource = load("res://resources/fighters/nastysean.tres")
	_assert(ns_res != null, "Failed to load res://resources/fighters/nastysean.tres")
	if ns_res != null:
		var moves: Array = ns_res.get("moves")
		_assert(moves.size() == 15, "nastysean.tres should have 15 moves")
		if not moves.is_empty():
			var m0 = moves[0]
			_assert(
				str(m0.get("move_name")) == "Sequenza del Cortile",
				"Baseline invariant: move_name must remain 'Sequenza del Cortile'"
			)
			TranslationServer.set_locale("en")
			_assert(
				str(m0.call("get_localized_name")) == "Courtyard Sequence", "MoveData.get_localized_name() EN mismatch"
			)
			_assert(
				"Boxing jab-cross" in str(m0.call("get_localized_description")),
				"MoveData.get_localized_description() EN mismatch"
			)

	if _failures.is_empty():
		print("[verify_localization] ALL RUNTIME CHECKS PASSED.")
		quit(0)
	else:
		printerr("[verify_localization] FAILED with %d error(s)." % _failures.size())
		quit(1)
