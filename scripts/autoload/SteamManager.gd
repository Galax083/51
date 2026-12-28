extends Node

## Wrapper pronto per GodotSteam (GDExtension).
## Finché l'addon GodotSteam non è installato nel progetto, opera in modalità fallback
## locale senza errori in console o crash.

const TOKEN_MAIN := "#Status_Main"
const TOKEN_TERMINAL := "#Status_Terminal"
const TOKEN_HUB := "#Status_Hub"
const TOKEN_PROLOGUE := "#Status_Prologue"
const TOKEN_TOURNAMENT := "#Status_Tournament"
const TOKEN_OVERWORLD := "#Status_Overworld"

const TOKEN_TR_KEYS: Dictionary = {
	TOKEN_MAIN: "STEAM_STATUS_MAIN",
	TOKEN_TERMINAL: "STEAM_STATUS_TERMINAL",
	TOKEN_HUB: "STEAM_STATUS_HUB",
	TOKEN_PROLOGUE: "STEAM_STATUS_PROLOGUE",
	TOKEN_TOURNAMENT: "STEAM_STATUS_TOURNAMENT",
	TOKEN_OVERWORLD: "STEAM_STATUS_OVERWORLD",
}

const STEAM_LANGUAGE_MAP: Dictionary = {
	"italian": "it",
	"english": "en",
}

var steam_available: bool = false
var _steam_singleton: Object = null
var _last_presence_token: String = TOKEN_TERMINAL
var _last_presence_status_key: String = "STEAM_STATUS_TERMINAL"


func get_build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "Alpha 0.6.9")).strip_edges()


func _ready() -> void:
	if Engine.has_singleton("Steam"):
		_steam_singleton = Engine.get_singleton("Steam")
		var init_result: Dictionary = _steam_singleton.call("steamInitEx")
		steam_available = int(init_result.get("status", 1)) == 0
		if steam_available:
			if has_node("/root/GameState"):
				var gs: Node = get_node("/root/GameState")
				var steam_loc: String = get_steam_locale()
				if not steam_loc.is_empty() and gs.has_method("apply_detected_locale"):
					gs.call("apply_detected_locale", steam_loc)
			set_rich_presence(TOKEN_TERMINAL)
	else:
		steam_available = false
	if has_node("/root/GameState"):
		var gs_node: Node = get_node("/root/GameState")
		if gs_node.has_signal("locale_changed") and not gs_node.is_connected("locale_changed", _on_locale_changed):
			gs_node.connect("locale_changed", _on_locale_changed)
	set_process(steam_available and _steam_singleton != null)


func _on_locale_changed(_new_locale: String) -> void:
	refresh_rich_presence()


func _process(_delta: float) -> void:
	if steam_available and _steam_singleton != null:
		_steam_singleton.call("run_callbacks")


func is_online() -> bool:
	return steam_available


func get_steam_locale() -> String:
	if not steam_available or _steam_singleton == null:
		return ""
	var raw_lang: String = ""
	if _steam_singleton.has_method("getCurrentGameLanguage"):
		raw_lang = str(_steam_singleton.call("getCurrentGameLanguage")).strip_edges().to_lower()
	if raw_lang.is_empty() and _steam_singleton.has_method("getSteamUILanguage"):
		raw_lang = str(_steam_singleton.call("getSteamUILanguage")).strip_edges().to_lower()
	if raw_lang.is_empty():
		return ""
	return str(STEAM_LANGUAGE_MAP.get(raw_lang, raw_lang))


func get_player_name() -> String:
	if steam_available and _steam_singleton != null:
		return str(_steam_singleton.call("getPersonaName"))
	return GameState.agent_tag


func unlock_achievement(achievement_id: String) -> void:
	if not steam_available or _steam_singleton == null:
		return
	var api_name := "ACH_" + achievement_id.to_upper()
	_steam_singleton.call("setAchievement", api_name)
	_steam_singleton.call("storeStats")


func set_rich_presence(status_or_token: String, display_token: String = "") -> void:
	if status_or_token.begins_with("#"):
		_last_presence_token = status_or_token
		_last_presence_status_key = str(TOKEN_TR_KEYS.get(status_or_token, "STEAM_STATUS_MAIN"))
	else:
		_last_presence_token = display_token if not display_token.is_empty() else TOKEN_MAIN
		_last_presence_status_key = status_or_token
	refresh_rich_presence()


func refresh_rich_presence() -> void:
	if not steam_available or _steam_singleton == null:
		return
	var localized_status: String = tr(_last_presence_status_key)
	_steam_singleton.call("setRichPresence", "steam_display", _last_presence_token)
	_steam_singleton.call("setRichPresence", "status", localized_status)


func get_last_presence_token() -> String:
	return _last_presence_token


func get_last_presence_status() -> String:
	return tr(_last_presence_status_key)


func sync_cloud() -> void:
	# Predisposto per Steam Cloud Auto-Cloud (user://save_profile.cfg) o ISteamRemoteStorage.
	pass
