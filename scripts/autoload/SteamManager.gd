extends Node

## Wrapper pronto per GodotSteam (GDExtension).
## Finché l'addon GodotSteam non è installato nel progetto, opera in modalità fallback
## locale senza errori in console o crash.

var steam_available: bool = false
var _steam_singleton: Object = null
var _rich_presence_key: String = "STEAM_RP_BUNKER_TERMINAL"

func get_build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "Alpha 0.6.9")).strip_edges()

func _ready() -> void:
	if Engine.has_singleton("Steam"):
		_steam_singleton = Engine.get_singleton("Steam")
		var init_result: Dictionary = _steam_singleton.call("steamInitEx")
		steam_available = int(init_result.get("status", 1)) == 0
		if steam_available:
			set_rich_presence(get_default_rich_presence())
	else:
		steam_available = false
	set_process(steam_available and _steam_singleton != null)

func get_default_rich_presence() -> String:
	return "%s (%s)" % [tr("STEAM_RP_BUNKER_TERMINAL"), get_build_version()]

func refresh_rich_presence() -> void:
	set_rich_presence("%s (%s)" % [tr(_rich_presence_key), get_build_version()])

func _process(_delta: float) -> void:
	if steam_available and _steam_singleton != null:
		_steam_singleton.call("run_callbacks")

func is_online() -> bool:
	return steam_available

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

func set_rich_presence(status_text: String) -> void:
	if not steam_available or _steam_singleton == null:
		return
	_steam_singleton.call("setRichPresence", "steam_display", "#Status_Main")
	_steam_singleton.call("setRichPresence", "status", status_text)

func sync_cloud() -> void:
	# Predisposto per Steam Cloud Auto-Cloud (user://save_profile.cfg) o ISteamRemoteStorage.
	pass
