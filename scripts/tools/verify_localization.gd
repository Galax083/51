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

	# 6. Verify newly migrated Wave 1-5 domains (EN & IT parity)
	var domain_checks: Array[Dictionary] = [
		{"key": "CAPTION_ANN_FIGHT", "en": "ANNOUNCER: FIGHT!", "it": "ANNUNCIATORE: COMBATTI!"},
		{"key": "CAPTION_SFX_HIT", "en": "[Heavy strike]", "it": "[Colpo potente]"},
		{"key": "CAPTION_DIR_BACK_LEFT", "en": "◄ BACK L", "it": "◄ DIETRO SX"},
		{
			"key": "MONITOR_HUB_CCTV_CAPTION",
			"en": "Bunker Yard CCTV: looping footage of the snowy courtyard and the Shadow Slug arch.",
			"it": "CCTV Bunker Yard: ripresa ciclica del cortile innevato e dell'arco Shadow Slug."
		},
		{"key": "VS_FIGHTER_TAG_FMT", "en": "%s // FIGHTER", "it": "%s // COMBATTENTE"},
		{
			"key": "RECOVERY_TITLE_SAVE_CORRUPT",
			"en": "Corrupted save detected",
			"it": "Salvataggio danneggiato rilevato"
		},
		{"key": "RECONNECT_MODAL_TITLE", "en": "CONTROLLER DISCONNECTED", "it": "CONTROLLER DISCONNESSO"},
		{"key": "PAUSE_ARENA_TITLE_MATCH", "en": "PAUSED — SHADOW SLUG ARENA", "it": "PAUSA — ARENA SHADOW SLUG"},
		{"key": "PAUSE_MATCH_TITLE", "en": "MATCH PAUSED", "it": "PAUSA MATCH"},
		{"key": "MOVELIST_TITLE", "en": "ARENA MOVELIST", "it": "LISTA MOSSE ARENA"},
		{
			"key": "SETTINGS_ACCESS_UI_TEXT_SCALE",
			"en": "UI Text Scale (100% - 200%)",
			"it": "Scala Testo Interfaccia (100% - 200%)"
		},
		{"key": "HUD_A11Y_ENERGY_BAR", "en": "Fighter energy", "it": "Energia combattente"},
		{"key": "IDME_A11Y_TAG_INPUT", "en": "Investigator tag", "it": "Tag investigatore"},
		{"key": "HUB_MM_TITLE", "en": "BUNKER MULTI-MENU", "it": "MULTI-MENU BUNKER"},
		{"key": "NM_RADAR_INIT", "en": "RADAR: INITIALIZING...", "it": "RADAR: INIZIALIZZAZIONE..."},
		{"key": "MATCH_END_TITLE_WIN", "en": "VICTORY! — CHAMPION", "it": "VITTORIA! — CAMPIONE"},
		{"key": "MATCH_BANNER_SUBSTITUTION", "en": "SUBSTITUTION!", "it": "SOSTITUZIONE!"},
	]
	for chk: Dictionary in domain_checks:
		var key: String = str(chk["key"])
		TranslationServer.set_locale("en")
		_assert(
			TranslationServer.translate(key) == str(chk["en"]),
			"EN %s mismatch: got '%s'" % [key, TranslationServer.translate(key)]
		)
		TranslationServer.set_locale("it")
		_assert(
			TranslationServer.translate(key) == str(chk["it"]),
			"IT %s mismatch: got '%s'" % [key, TranslationServer.translate(key)]
		)

	if _failures.is_empty():
		print("[verify_localization] ALL RUNTIME CHECKS PASSED.")
		quit(0)
	else:
		printerr("[verify_localization] FAILED with %d error(s)." % _failures.size())
		quit(1)
