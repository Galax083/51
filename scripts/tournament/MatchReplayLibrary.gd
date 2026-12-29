class_name MatchReplayLibrary
extends RefCounted

## Gestione libreria replay sidecar per profilo:
##  - Percorsi sicuri sotto user://profiles/<slug_uid>/replays/<match_id>.replay
##  - Salvataggio atomico tramite MatchReplayRecorder
##  - Auto-eviction rolling (max MAX_AUTO_REPLAYS non preferiti; i preferiti restano protetti)
##  - Controllo compatibilità build_version e filtro fighter della cronologia

const MAX_AUTO_REPLAYS := 20
const REPLAYS_SUBDIR := "replays"


static func sanitize_replay_filename(raw_name: String) -> String:
	var clean: String = raw_name.strip_edges().get_file()
	if clean.is_empty() or clean.contains("/") or clean.contains("\\") or clean.contains(".."):
		return ""
	if not clean.ends_with(".replay"):
		return ""
	return clean


static func generate_match_id(state: Node) -> String:
	var uid_str: String = str(state.slug_uid) if not str(state.slug_uid).is_empty() else "LOCAL"
	var raw_seed: String = (
		"%s|%d|%d|%d"
		% [
			uid_str,
			int(Time.get_unix_time_from_system()),
			Time.get_ticks_usec(),
			state.match_history.size(),
		]
	)
	var digest: String = raw_seed.sha256_text().to_upper().substr(0, 8)
	return "M-%d-%s" % [int(Time.get_unix_time_from_system()), digest]


static func get_profile_replays_dir(state: Node, uid: String = "") -> String:
	var target_uid: String = uid if not uid.is_empty() else str(state.slug_uid)
	if not state.is_valid_slug_uid(target_uid):
		return ""
	var profiles_dir: String = state._p_profiles_dir()
	var dir_path: String = "%s/%s/%s" % [profiles_dir, target_uid, REPLAYS_SUBDIR]
	if not state._is_path_within_dir(dir_path, profiles_dir):
		return ""
	return dir_path


static func get_replay_file_path(state: Node, replay_file: String, uid: String = "") -> String:
	var clean_file: String = sanitize_replay_filename(replay_file)
	if clean_file.is_empty():
		return ""
	var replays_dir: String = get_profile_replays_dir(state, uid)
	if replays_dir.is_empty():
		return ""
	var full_path: String = "%s/%s" % [replays_dir, clean_file]
	if not state._is_path_within_dir(full_path, replays_dir):
		return ""
	return full_path


static func save_match_replay(state: Node, recorder: MatchReplayRecorder, match_id: String = "") -> Dictionary:
	var build_ver: String = state.get_build_version()
	if state.is_guest_session or not state.profile_registered or not state.is_valid_slug_uid(state.slug_uid):
		return {
			"ok": false,
			"match_id": match_id,
			"replay_file": "",
			"path": "",
			"build_version": build_ver,
		}
	if recorder == null or recorder.get_frame_count() <= 0:
		return {
			"ok": false,
			"match_id": match_id,
			"replay_file": "",
			"path": "",
			"build_version": build_ver,
		}
	var clean_id: String = match_id.strip_edges()
	if clean_id.is_empty():
		clean_id = generate_match_id(state)
	var replay_file: String = sanitize_replay_filename("%s.replay" % clean_id)
	var target_path: String = get_replay_file_path(state, replay_file)
	if target_path.is_empty():
		return {
			"ok": false,
			"match_id": clean_id,
			"replay_file": "",
			"path": "",
			"build_version": build_ver,
		}
	recorder.metadata["match_id"] = clean_id
	recorder.metadata["build_version"] = build_ver
	if str(recorder.metadata.get("timestamp_utc", "")).is_empty():
		recorder.metadata["timestamp_utc"] = Time.get_datetime_string_from_system(true) + "Z"
	var err: Error = recorder.save_to_file_atomic(target_path)
	if err != OK:
		return {
			"ok": false,
			"match_id": clean_id,
			"replay_file": "",
			"path": target_path,
			"build_version": build_ver,
		}
	return {
		"ok": true,
		"match_id": clean_id,
		"replay_file": replay_file,
		"path": target_path,
		"build_version": build_ver,
	}


static func prune_auto_saved_replays(state: Node, uid: String = "") -> int:
	var replays_dir: String = get_profile_replays_dir(state, uid)
	if replays_dir.is_empty():
		return 0
	var abs_dir: String = ProjectSettings.globalize_path(replays_dir)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return 0

	var fav_files: Dictionary = {}
	var history_order: Dictionary = {}
	for i: int in range(state.match_history.size()):
		var entry: Dictionary = state.match_history[i]
		var rf: String = sanitize_replay_filename(str(entry.get("replay_file", "")))
		if rf.is_empty():
			continue
		history_order[rf] = i
		if bool(entry.get("is_favorite", false)):
			fav_files[rf] = true

	var non_fav_files: Array[Dictionary] = []
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".replay"):
			var clean_f: String = sanitize_replay_filename(fname)
			if not clean_f.is_empty() and not fav_files.has(clean_f):
				var full_p: String = get_replay_file_path(state, clean_f, uid)
				var order_rank: int = int(history_order.get(clean_f, -1))
				var mtime: int = int(FileAccess.get_modified_time(full_p)) if not full_p.is_empty() else 0
				(
					non_fav_files
					. append(
						{
							"file": clean_f,
							"path": full_p,
							"order": order_rank,
							"mtime": mtime,
						}
					)
				)
		fname = dir.get_next()
	dir.list_dir_end()

	if non_fav_files.size() <= MAX_AUTO_REPLAYS:
		return 0

	non_fav_files.sort_custom(_compare_replay_eviction_newest_first)
	var deleted_files: Dictionary = {}
	var removed_count: int = 0
	for idx: int in range(MAX_AUTO_REPLAYS, non_fav_files.size()):
		var item: Dictionary = non_fav_files[idx]
		var fpath: String = str(item.get("path", ""))
		if not fpath.is_empty() and FileAccess.file_exists(fpath):
			var abs_p: String = ProjectSettings.globalize_path(fpath)
			if DirAccess.remove_absolute(abs_p) == OK:
				deleted_files[str(item.get("file", ""))] = true
				removed_count += 1

	if not deleted_files.is_empty():
		for entry: Dictionary in state.match_history:
			var rf: String = sanitize_replay_filename(str(entry.get("replay_file", "")))
			if deleted_files.has(rf):
				entry["replay_file"] = ""
	return removed_count


static func _compare_replay_eviction_newest_first(a: Dictionary, b: Dictionary) -> bool:
	var ao: int = int(a.get("order", -1))
	var bo: int = int(b.get("order", -1))
	if ao != bo:
		return ao > bo
	var am: int = int(a.get("mtime", 0))
	var bm: int = int(b.get("mtime", 0))
	if am != bm:
		return am > bm
	return str(a.get("file", "")) > str(b.get("file", ""))


static func toggle_match_favorite(state: Node, match_id: String) -> bool:
	var clean_id: String = match_id.strip_edges()
	if clean_id.is_empty():
		return false
	for i: int in range(state.match_history.size()):
		var entry: Dictionary = state.match_history[i]
		if str(entry.get("match_id", "")) == clean_id:
			var next_val: bool = not bool(entry.get("is_favorite", false))
			entry["is_favorite"] = next_val
			state.match_history[i] = entry
			prune_auto_saved_replays(state)
			state.mark_progress_dirty()
			state.flush_progress_if_dirty(true)
			state.profile_changed.emit()
			return next_val
	return false


static func is_replay_compatible(state: Node, entry: Dictionary) -> bool:
	var entry_ver: String = str(entry.get("build_version", "")).strip_edges()
	if entry_ver.is_empty():
		return false
	return entry_ver == state.get_build_version()


static func get_replay_status(state: Node, entry: Dictionary) -> String:
	var rf: String = sanitize_replay_filename(str(entry.get("replay_file", "")))
	if rf.is_empty():
		return "missing"
	var full_path: String = get_replay_file_path(state, rf)
	if full_path.is_empty() or not FileAccess.file_exists(full_path):
		return "missing"
	if not is_replay_compatible(state, entry):
		return "incompatible"
	var hdr: Dictionary = MatchReplayRecorder.peek_header(full_path)
	if hdr.is_empty():
		return "missing"
	var hdr_ver: String = str(hdr.get("build_version", "")).strip_edges()
	if hdr_ver != state.get_build_version():
		return "incompatible"
	return "ready"


static func get_match_history_fighters(state: Node) -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for i: int in range(state.match_history.size() - 1, -1, -1):
		var fid: String = str(state.match_history[i].get("player_id", "")).strip_edges().to_lower()
		if not fid.is_empty() and not seen.has(fid):
			seen[fid] = true
			out.append(fid)
	out.sort()
	return out
