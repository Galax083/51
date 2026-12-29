extends Node

## Generatore audio procedurale nativo (AudioStreamWAV in memoria).
## Produce SFX arcade/PS2, loop lo-fi hip-hop per il Jukebox e drone Dreamcore
## senza dipendere da file audio esterni.

signal caption_emitted(cue_id: String, text: String, category: String, world_pos: Variant, duration: float)
signal music_track_changed(track_id: String, is_playing: bool)
signal music_mute_changed(is_muted: bool)

const SAMPLE_RATE := 22050
const AUDIO_BUSES: Array[String] = ["Master", "BGM", "SFX", "UI", "Voice", "Music", "Ambience", "Ambient"]
const SFX_CAPTION_COOLDOWN_MS: int = 350
const DEFAULT_COMBAT_PITCH_JITTER: float = 0.08
const AMBIENT_CAPTION_ON_THRESHOLD: float = 0.25
const AMBIENT_CAPTION_OFF_THRESHOLD: float = 0.005
const UI_SFX_IDS: Dictionary = {
	"ui_beep": true,
	"ui_select": true,
	"ui_deny": true,
	"glitch": true,
	"dossier": true,
}
const VOICE_SFX_IDS: Dictionary = {
	"effort_light": true,
	"effort_heavy": true,
	"effort_kiai": true,
	"effort_hurt": true,
	"effort_ko": true,
}
const VOICE_PROFILE_PITCH: Dictionary = {
	"default": 1.0,
	"aledez": 1.06,
	"dazz": 1.14,
	"manuelito": 0.90,
	"nastysean": 0.96,
	"sansqlv": 0.84,
	"sansqlv_awakened": 0.78,
	"sonny_sawjer": 0.88,
}
const VALID_SFX_IDS: Dictionary = {
	"ui_beep": true,
	"ui_select": true,
	"ui_deny": true,
	"jump": true,
	"switch": true,
	"slam": true,
	"plasma": true,
	"occult": true,
	"hit": true,
	"fatality": true,
	"relay_on": true,
	"glitch": true,
	"dossier": true,
	"tape_reverse": true,
	"shrine_chime": true,
	"radio_static": true,
	"hit_blade": true,
	"hit_chainsaw": true,
	"hit_heavy": true,
	"hit_blunt": true,
	"hit_plasma": true,
	"hit_occult": true,
	"hit_bone": true,
	"whoosh_light": true,
	"whoosh_heavy": true,
	"whoosh_blade": true,
	"whoosh_chainsaw": true,
	"whoosh_occult": true,
	"whoosh_plasma": true,
	"block_hit": true,
	"super_armor": true,
	"guard_break": true,
	"footstep_light": true,
	"footstep_heavy": true,
	"effort_light": true,
	"effort_heavy": true,
	"effort_kiai": true,
	"effort_hurt": true,
	"effort_ko": true,
}
const VALID_MUSIC_IDS: Dictionary = {
	"slug_lofi": true,
	"red_room_drone": true,
	"winter_wind": true,
	"monastery_pulse": true,
	"cemetery_drone": true,
	"ny_night_beat": true,
}
const MUSIC_ALIASES: Dictionary = {
	"ny_night_beat": "slug_lofi",
}
const VALID_AMBIENT_IDS: Dictionary = {
	"strager_wind": true,
	"strager_tape": true,
	"strager_shrine": true,
}

const ANNOUNCER_CAPTIONS: Dictionary = {
	"round": "ANNUNCIATORE: ROUND!",
	"fight": "ANNUNCIATORE: COMBATTI!",
	"ko": "ANNUNCIATORE: K.O.!",
	"jankie_link": "ANNUNCIATORE: JANKIE LINK!",
}

const SFX_CAPTIONS: Dictionary = {
	"hit": "[Colpo potente]",
	"hit_blade": "[Fendente di lama]",
	"hit_chainsaw": "[Squarcio di motosega]",
	"hit_heavy": "[Impatto brutale]",
	"hit_blunt": "[Colpo secco]",
	"hit_plasma": "[Impatto al plasma]",
	"hit_occult": "[Impatto occulto]",
	"hit_bone": "[Fendente d'osso]",
	"whoosh_light": "[Fendente rapido]",
	"whoosh_heavy": "[Fendente pesante]",
	"whoosh_blade": "[Lama che fende l'aria]",
	"whoosh_chainsaw": "[Motosega accelerata]",
	"whoosh_occult": "[Onda occulta]",
	"whoosh_plasma": "[Scarica al plasma]",
	"block_hit": "[Colpo parato]",
	"super_armor": "[Armatura super]",
	"guard_break": "[Guardia spezzata]",
	"footstep_light": "[Passo rapido]",
	"footstep_heavy": "[Passo pesante]",
	"effort_light": "[Sforzo vocale]",
	"effort_heavy": "[Grido d'attacco]",
	"effort_kiai": "[Urlo speciale]",
	"effort_hurt": "[Verso di dolore]",
	"effort_ko": "[Gemito K.O.]",
	"slam": "[Impatto pesante]",
	"plasma": "[Sparo al plasma]",
	"occult": "[Energia occulta]",
	"fatality": "[Colpo finale K.O.]",
	"relay_on": "[Relè attivato]",
	"glitch": "[Interferenza terminale]",
	"dossier": "[Dossier recuperato]",
	"tape_reverse": "[Nastro riavvolto al contrario]",
	"shrine_chime": "[Rintocco del santuario]",
	"radio_static": "[Scarica statica radio]",
	"switch": "[Sostituzione rapida]",
}

const AMBIENT_CAPTIONS: Dictionary = {
	"strager_wind": "[Vento gelido in lontananza]",
	"strager_tape": "[Nastro magnetico in loop]",
	"strager_shrine": "[Risonanza del santuario]",
}
const ARENA_MUSIC: Dictionary = {
	"menu": "slug_lofi",
	"parcheggio_slug": "slug_lofi",
	"waiting_room": "red_room_drone",
	"sparkwood_esterna": "winter_wind",
	"silence_forest": "winter_wind",
	"sala_attesa": "red_room_drone",
	"owl_cave_arena": "cemetery_drone",
	"monastero_shadowslug": "monastery_pulse",
	"ny_piazza_centrale": "ny_night_beat",
	"ny_cimitero": "cemetery_drone",
	"ny_madonnina": "ny_night_beat",
}
const ANNOUNCER_CUES: Dictionary = {
	"round": "ui_select",
	"fight": "plasma",
	"ko": "fatality",
	"jankie_link": "occult",
}

var sfx_pitch_jitter: float = DEFAULT_COMBAT_PITCH_JITTER
var last_sfx_pitch_scale: float = 1.0

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _voice_effort_players: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _music_tracks: Dictionary = {}
var _current_track: String = ""
var _sfx_cursor: int = 0
var _ui_cursor: int = 0
var _voice_effort_cursor: int = 0
var _ambient_players: Dictionary = {}
var _ambient_streams: Dictionary = {}
var _ambient_weights: Dictionary = {}
var _pending_sfx_task_id: int = -1
var _pending_music_tasks: Dictionary = {}
var _pending_ambient_tasks: Dictionary = {}
var _music_duck_db: float = 0.0
var _voice_player: AudioStreamPlayer
var _duck_tween: Tween
var _studio_audio_overrides: Dictionary = {}
var _studio_stream_cache: Dictionary = {}
var _ambient_caption_active: Dictionary = {}
var _sfx_caption_last_ms: Dictionary = {}
var _music_paused: bool = false
var _bgm_spectrum_effect_idx: int = -1


func _setup_audio_buses() -> void:
	for bus_name in AUDIO_BUSES:
		if bus_name == "Master":
			continue
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	_ensure_bgm_spectrum_analyzer()


func _ensure_bgm_spectrum_analyzer() -> void:
	var bgm_idx := AudioServer.get_bus_index("BGM")
	if bgm_idx < 0:
		_bgm_spectrum_effect_idx = -1
		return
	for i in range(AudioServer.get_bus_effect_count(bgm_idx)):
		if AudioServer.get_bus_effect(bgm_idx, i) is AudioEffectSpectrumAnalyzer:
			_bgm_spectrum_effect_idx = i
			return
	var analyzer := AudioEffectSpectrumAnalyzer.new()
	analyzer.buffer_length = 0.15
	analyzer.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_512
	AudioServer.add_bus_effect(bgm_idx, analyzer)
	_bgm_spectrum_effect_idx = AudioServer.get_bus_effect_count(bgm_idx) - 1


func _set_bus_volume(bus_name: String, lin: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped := clampf(lin, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.0001)))


func _ready() -> void:
	_setup_audio_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = "BGM"
	add_child(_music_player)
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoicePlayer"
	_voice_player.bus = "Voice"
	add_child(_voice_player)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = "SFX"
		add_child(p)
		_sfx_players.append(p)

	for i in range(2):
		var up := AudioStreamPlayer.new()
		up.name = "UiPlayer_%d" % i
		up.bus = "UI"
		add_child(up)
		_ui_players.append(up)

	for i in range(4):
		var vp := AudioStreamPlayer.new()
		vp.name = "VoiceEffortPlayer_%d" % i
		vp.bus = "Voice"
		add_child(vp)
		_voice_effort_players.append(vp)

	_studio_audio_overrides = StudioOverridesLoader.load_audio_mapping()
	_studio_stream_cache = {}
	GameState.settings_changed.connect(_apply_volumes)
	_apply_volumes()
	call_deferred("_start_background_audio_warmup")


func _exit_tree() -> void:
	var task_ids: Array[int] = []
	if _pending_sfx_task_id >= 0:
		task_ids.append(_pending_sfx_task_id)
		_pending_sfx_task_id = -1
	for tid_v in _pending_music_tasks.values():
		task_ids.append(int(tid_v))
	_pending_music_tasks.clear()
	for tid_v in _pending_ambient_tasks.values():
		task_ids.append(int(tid_v))
	_pending_ambient_tasks.clear()
	for tid in task_ids:
		WorkerThreadPool.wait_for_task_completion(tid)


func _start_background_audio_warmup() -> void:
	if not is_inside_tree():
		return
	_queue_sfx_warmup()
	for track_id_v in VALID_MUSIC_IDS.keys():
		var canonical_id: String = _canonical_music_id(str(track_id_v))
		_queue_music_synthesis(canonical_id)


func _canonical_music_id(track_id: String) -> String:
	return str(MUSIC_ALIASES.get(track_id, track_id))


func _is_music_pending(track_id: String) -> bool:
	return _pending_music_tasks.has(_canonical_music_id(track_id))


func _queue_sfx_warmup() -> void:
	if _pending_sfx_task_id >= 0:
		return
	_pending_sfx_task_id = WorkerThreadPool.add_task(
		func() -> void:
			var built: Dictionary = _synthesize_all_sfx()
			call_deferred("_on_sfx_batch_synthesized", built)
	)


func _on_sfx_batch_synthesized(built: Dictionary) -> void:
	if _pending_sfx_task_id >= 0:
		var tid: int = _pending_sfx_task_id
		_pending_sfx_task_id = -1
		WorkerThreadPool.wait_for_task_completion(tid)
	if not is_inside_tree():
		return
	for sfx_id_v in built.keys():
		var sfx_id: String = str(sfx_id_v)
		if not _sfx_cache.has(sfx_id):
			_sfx_cache[sfx_id] = built[sfx_id]


func _queue_music_synthesis(canonical_id: String) -> void:
	if not VALID_MUSIC_IDS.has(canonical_id):
		return
	if _music_tracks.has(canonical_id) or _pending_music_tasks.has(canonical_id):
		return
	var tid: int = WorkerThreadPool.add_task(
		func() -> void:
			var wav: AudioStreamWAV = _synthesize_music(canonical_id)
			call_deferred("_on_music_synthesized", canonical_id, wav)
	)
	_pending_music_tasks[canonical_id] = tid


func _on_music_synthesized(canonical_id: String, wav: AudioStreamWAV) -> void:
	if _pending_music_tasks.has(canonical_id):
		var tid: int = int(_pending_music_tasks[canonical_id])
		_pending_music_tasks.erase(canonical_id)
		WorkerThreadPool.wait_for_task_completion(tid)
	if not is_inside_tree() or wav == null:
		return
	_music_tracks[canonical_id] = wav
	for alias_id_v in MUSIC_ALIASES.keys():
		var alias_id: String = str(alias_id_v)
		if str(MUSIC_ALIASES[alias_id]) == canonical_id:
			_music_tracks[alias_id] = wav
	if _current_track.is_empty():
		return
	if _canonical_music_id(_current_track) != canonical_id:
		return
	if not _resolve_studio_override(_current_track).is_empty():
		return
	_start_procedural_music(wav)
	music_track_changed.emit(_current_track, is_music_playing())


func _start_procedural_music(wav: AudioStreamWAV) -> void:
	_music_player.bus = "BGM"
	_music_player.volume_db = -8.0 + _music_duck_db
	_music_player.stream = wav
	if DisplayServer.get_name() != "headless":
		if GameState.music_muted or _music_paused:
			_music_player.stop()
			_music_player.stream_paused = _music_paused
		else:
			_music_player.stream_paused = false
			_music_player.play()


func _queue_ambient_synthesis(layer_id: String) -> void:
	if not VALID_AMBIENT_IDS.has(layer_id):
		return
	if _ambient_streams.has(layer_id) or _pending_ambient_tasks.has(layer_id):
		return
	var tid: int = WorkerThreadPool.add_task(
		func() -> void:
			var wav: AudioStreamWAV = _synthesize_ambient(layer_id)
			call_deferred("_on_ambient_synthesized", layer_id, wav)
	)
	_pending_ambient_tasks[layer_id] = tid


func _on_ambient_synthesized(layer_id: String, wav: AudioStreamWAV) -> void:
	if _pending_ambient_tasks.has(layer_id):
		var tid: int = int(_pending_ambient_tasks[layer_id])
		_pending_ambient_tasks.erase(layer_id)
		WorkerThreadPool.wait_for_task_completion(tid)
	if not is_inside_tree() or wav == null:
		return
	_ambient_streams[layer_id] = wav
	var w: float = float(_ambient_weights.get(layer_id, 0.0))
	if w <= AMBIENT_CAPTION_OFF_THRESHOLD:
		return
	_apply_ambient_playback(layer_id, wav)


func _ensure_sfx_stream(sfx_name: String) -> AudioStreamWAV:
	if _sfx_cache.has(sfx_name):
		return _sfx_cache[sfx_name] as AudioStreamWAV
	if not VALID_SFX_IDS.has(sfx_name):
		return null
	var wav: AudioStreamWAV = _synthesize_sfx(sfx_name)
	if wav != null:
		_sfx_cache[sfx_name] = wav
	return wav


func get_studio_audio_override_count() -> int:
	return _studio_audio_overrides.size()


func _resolve_studio_override(id: String) -> Dictionary:
	if _studio_audio_overrides.is_empty():
		return {}
	var candidates: Array[String] = [id, "sfx." + id, "ui." + id, "bgm." + id]
	var entry: Dictionary = {}
	for key: String in candidates:
		if _studio_audio_overrides.has(key):
			entry = _studio_audio_overrides[key]
			break
	if entry.is_empty():
		return {}
	var res_path: String = str(entry.get("resource_path", ""))
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return {}
	var stream: AudioStream = null
	if _studio_stream_cache.has(res_path):
		stream = _studio_stream_cache[res_path] as AudioStream
	else:
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is AudioStream:
			stream = loaded as AudioStream
			_studio_stream_cache[res_path] = stream
	if stream == null:
		return {}
	var resolved: Dictionary = entry.duplicate()
	resolved["stream"] = stream
	return resolved


func _apply_volumes() -> void:
	_set_bus_volume("Master", GameState.master_volume)
	var eff_music: float = 0.0 if GameState.music_muted else GameState.music_volume
	_set_bus_volume("Music", eff_music)
	_set_bus_volume("BGM", eff_music)
	_set_bus_volume("Voice", GameState.voice_volume)
	_set_bus_volume("SFX", GameState.sfx_volume)
	_set_bus_volume("Ambience", GameState.ambience_volume)
	_set_bus_volume("Ambient", GameState.ambience_volume)
	_set_bus_volume("UI", GameState.ui_volume)
	_music_player.volume_db = -8.0 + _music_duck_db
	if GameState.music_muted:
		_music_paused = true
		if _music_player.playing:
			_music_player.stream_paused = true
	else:
		if _music_paused and not _current_track.is_empty():
			_music_paused = false
			if _music_player.stream != null and DisplayServer.get_name() != "headless":
				if _music_player.stream_paused:
					_music_player.stream_paused = false
				elif not _music_player.playing:
					_music_player.play()
	for p in _sfx_players:
		p.volume_db = -4.0
	for up in _ui_players:
		up.volume_db = -4.0
	for vp in _voice_effort_players:
		vp.volume_db = -3.0
	_refresh_ambient_volumes()


func set_music_duck(duck_db: float) -> void:
	var clamped := clampf(duck_db, -24.0, 0.0)
	if is_equal_approx(_music_duck_db, clamped):
		return
	_music_duck_db = clamped
	_music_player.volume_db = -8.0 + _music_duck_db


func duck_bgm_temporarily(duck_db: float = -12.0, duration: float = 1.0) -> void:
	set_music_duck(duck_db)
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_interval(maxf(duration, 0.05))
	_duck_tween.tween_method(set_music_duck, _music_duck_db, 0.0, 0.35)


func _emit_sfx_caption(sfx_name: String, category: String, world_pos: Variant, duration: float = 1.8) -> void:
	if not SFX_CAPTIONS.has(sfx_name):
		return
	var now_ms: int = Time.get_ticks_msec()
	var key: String = category + ":" + sfx_name
	var last_ms: int = int(_sfx_caption_last_ms.get(key, -999999))
	if now_ms - last_ms < SFX_CAPTION_COOLDOWN_MS:
		return
	_sfx_caption_last_ms[key] = now_ms
	caption_emitted.emit(sfx_name, str(SFX_CAPTIONS[sfx_name]), category, world_pos, duration)


func reset_caption_cooldowns() -> void:
	_sfx_caption_last_ms.clear()
	_ambient_caption_active.clear()


func play_announcer(cue_id: String) -> void:
	if not ANNOUNCER_CUES.has(cue_id):
		return
	var sfx_id: String = ANNOUNCER_CUES[cue_id]
	var stream := _ensure_sfx_stream(sfx_id)
	if stream == null:
		return
	_voice_player.stream = stream
	_voice_player.volume_db = -2.0
	if DisplayServer.get_name() != "headless":
		_voice_player.play()
	var cap_text: String = str(ANNOUNCER_CAPTIONS.get(cue_id, "ANNUNCIATORE: " + cue_id.to_upper()))
	caption_emitted.emit(cue_id, cap_text, "voice", null, 2.6)


func play_arena_music(arena_id: String) -> void:
	play_music(ARENA_MUSIC.get(arena_id, ARENA_MUSIC["menu"]))


func _compute_pitch_scale(base_pitch: float, jitter: float) -> float:
	if jitter <= 0.0:
		return clampf(base_pitch, 0.5, 2.0)
	return clampf(base_pitch + randf_range(-jitter, jitter), 0.5, 2.0)


func play_voice_cue(cue_id: String, voice_profile: String = "default", pitch_jitter: float = 0.06) -> void:
	if cue_id.is_empty():
		return
	var profile_key: String = voice_profile if not voice_profile.is_empty() else "default"
	var ov: Dictionary = _resolve_studio_override("%s_%s" % [profile_key, cue_id])
	if ov.is_empty():
		ov = _resolve_studio_override(cue_id)
	var base_pitch: float = float(VOICE_PROFILE_PITCH.get(profile_key, 1.0))
	var eff_jitter: float = maxf(0.0, pitch_jitter)
	var vp: AudioStreamPlayer = _voice_player
	if not _voice_effort_players.is_empty():
		vp = _voice_effort_players[_voice_effort_cursor]
		_voice_effort_cursor = (_voice_effort_cursor + 1) % _voice_effort_players.size()
	if not ov.is_empty():
		vp.bus = str(ov.get("bus", "Voice"))
		vp.volume_db = float(ov.get("volume_db", -3.0))
		var p_min: float = float(ov.get("pitch_min", base_pitch))
		var p_max: float = float(ov.get("pitch_max", base_pitch))
		vp.pitch_scale = randf_range(p_min, p_max) if p_max > p_min else _compute_pitch_scale(p_min, eff_jitter)
		vp.stream = ov["stream"] as AudioStream
		last_sfx_pitch_scale = vp.pitch_scale
		if DisplayServer.get_name() != "headless":
			vp.play()
		_emit_sfx_caption(cue_id, "voice", null, 1.6)
		return
	var stream := _ensure_sfx_stream(cue_id)
	if stream == null:
		return
	vp.bus = "Voice"
	vp.volume_db = -3.0
	vp.pitch_scale = _compute_pitch_scale(base_pitch, eff_jitter)
	vp.stream = stream
	last_sfx_pitch_scale = vp.pitch_scale
	if DisplayServer.get_name() != "headless":
		vp.play()
	_emit_sfx_caption(cue_id, "voice", null, 1.6)


func play_sfx_3d(parent: Node, sfx_name: String, world_pos: Vector3, pitch_jitter: float = -1.0) -> AudioStreamPlayer3D:
	if parent == null:
		return null
	var stream := _ensure_sfx_stream(sfx_name)
	if stream == null:
		return null
	var eff_jitter: float = (
		(0.0 if UI_SFX_IDS.has(sfx_name) else sfx_pitch_jitter) if pitch_jitter < 0.0 else maxf(0.0, pitch_jitter)
	)
	var p := AudioStreamPlayer3D.new()
	p.bus = "Voice" if VOICE_SFX_IDS.has(sfx_name) else "SFX"
	p.max_distance = 28.0
	p.pitch_scale = _compute_pitch_scale(1.0, eff_jitter)
	last_sfx_pitch_scale = p.pitch_scale
	p.stream = stream
	parent.add_child(p)
	p.global_position = world_pos
	if DisplayServer.get_name() != "headless":
		p.finished.connect(p.queue_free)
		p.play()
	else:
		p.queue_free.call_deferred()
	_emit_sfx_caption(sfx_name, "sfx_3d", world_pos, 1.9)
	return p


func get_music_duck_target() -> float:
	return _music_duck_db


func get_music_duck() -> float:
	return _music_duck_db


func set_ambient_layer(layer_id: String, weight: float) -> void:
	if not VALID_AMBIENT_IDS.has(layer_id):
		return
	var w := clampf(weight, 0.0, 1.0)
	if w <= AMBIENT_CAPTION_OFF_THRESHOLD:
		_ambient_weights[layer_id] = 0.0
		_ambient_caption_active[layer_id] = false
		if _ambient_players.has(layer_id):
			var existing: AudioStreamPlayer = _ambient_players[layer_id]
			if is_instance_valid(existing) and existing.playing:
				existing.stop()
		return
	_ambient_weights[layer_id] = w
	if w >= AMBIENT_CAPTION_ON_THRESHOLD and not bool(_ambient_caption_active.get(layer_id, false)):
		_ambient_caption_active[layer_id] = true
		if AMBIENT_CAPTIONS.has(layer_id):
			caption_emitted.emit(layer_id, str(AMBIENT_CAPTIONS[layer_id]), "ambient", null, 3.0)
	var stream := _ensure_ambient_stream(layer_id)
	if stream == null:
		return
	_apply_ambient_playback(layer_id, stream)


func _apply_ambient_playback(layer_id: String, stream: AudioStreamWAV) -> void:
	var p: AudioStreamPlayer
	if _ambient_players.has(layer_id):
		p = _ambient_players[layer_id]
	else:
		p = AudioStreamPlayer.new()
		p.name = "AmbientPlayer_" + layer_id
		p.bus = "Ambience"
		add_child(p)
		_ambient_players[layer_id] = p
	if p.stream != stream:
		p.stream = stream
	_apply_ambient_player_volume(layer_id, p)
	if DisplayServer.get_name() != "headless" and not p.playing:
		p.play()


func get_ambient_weight(layer_id: String) -> float:
	return float(_ambient_weights.get(layer_id, 0.0))


func stop_all_ambient() -> void:
	for k in _ambient_players.keys():
		var p: AudioStreamPlayer = _ambient_players[k]
		if is_instance_valid(p) and p.playing:
			p.stop()
	for k in _ambient_weights.keys():
		_ambient_weights[k] = 0.0
	_ambient_caption_active.clear()


func _apply_ambient_player_volume(layer_id: String, p: AudioStreamPlayer) -> void:
	var base_db: float = -6.0
	match layer_id:
		"strager_wind":
			base_db = -7.0
		"strager_tape":
			base_db = -5.5
		"strager_shrine":
			base_db = -5.0
	var w := clampf(float(_ambient_weights.get(layer_id, 0.0)), 0.0001, 1.0)
	p.volume_db = linear_to_db(w) + base_db


func _refresh_ambient_volumes() -> void:
	for k in _ambient_players.keys():
		var p: AudioStreamPlayer = _ambient_players[k]
		if is_instance_valid(p):
			_apply_ambient_player_volume(str(k), p)


func _ensure_ambient_stream(layer_id: String) -> AudioStreamWAV:
	if _ambient_streams.has(layer_id):
		return _ambient_streams[layer_id] as AudioStreamWAV
	_queue_ambient_synthesis(layer_id)
	return null


func play_sfx(sfx_name: String, pitch_jitter: float = -1.0) -> void:
	var eff_jitter: float = (
		(0.0 if UI_SFX_IDS.has(sfx_name) else sfx_pitch_jitter) if pitch_jitter < 0.0 else maxf(0.0, pitch_jitter)
	)
	var ov: Dictionary = _resolve_studio_override(sfx_name)
	if not ov.is_empty():
		var ov_bus: String = str(ov.get("bus", "Voice" if VOICE_SFX_IDS.has(sfx_name) else "SFX"))
		var ov_player: AudioStreamPlayer
		if (ov_bus == "UI" or UI_SFX_IDS.has(sfx_name)) and not _ui_players.is_empty():
			ov_player = _ui_players[_ui_cursor]
			_ui_cursor = (_ui_cursor + 1) % _ui_players.size()
		elif (ov_bus == "Voice" or VOICE_SFX_IDS.has(sfx_name)) and not _voice_effort_players.is_empty():
			ov_player = _voice_effort_players[_voice_effort_cursor]
			_voice_effort_cursor = (_voice_effort_cursor + 1) % _voice_effort_players.size()
		else:
			ov_player = _sfx_players[_sfx_cursor]
			_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
		ov_player.bus = ov_bus
		ov_player.volume_db = float(ov.get("volume_db", -4.0))
		var p_min: float = float(ov.get("pitch_min", 1.0))
		var p_max: float = float(ov.get("pitch_max", 1.0))
		ov_player.pitch_scale = (
			randf_range(p_min, p_max) if p_max > p_min else _compute_pitch_scale(p_min, eff_jitter)
		)
		last_sfx_pitch_scale = ov_player.pitch_scale
		ov_player.stream = ov["stream"] as AudioStream
		if DisplayServer.get_name() != "headless":
			ov_player.play()
		_emit_sfx_caption(sfx_name, "voice" if VOICE_SFX_IDS.has(sfx_name) else "sfx", null, 1.8)
		return
	var stream := _ensure_sfx_stream(sfx_name)
	if stream == null:
		return
	var p: AudioStreamPlayer
	if UI_SFX_IDS.has(sfx_name) and not _ui_players.is_empty():
		p = _ui_players[_ui_cursor]
		_ui_cursor = (_ui_cursor + 1) % _ui_players.size()
		p.bus = "UI"
	elif VOICE_SFX_IDS.has(sfx_name) and not _voice_effort_players.is_empty():
		p = _voice_effort_players[_voice_effort_cursor]
		_voice_effort_cursor = (_voice_effort_cursor + 1) % _voice_effort_players.size()
		p.bus = "Voice"
	else:
		p = _sfx_players[_sfx_cursor]
		_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
		p.bus = "SFX"
	p.volume_db = -3.0 if VOICE_SFX_IDS.has(sfx_name) else -4.0
	p.pitch_scale = _compute_pitch_scale(1.0, eff_jitter)
	last_sfx_pitch_scale = p.pitch_scale
	p.stream = stream
	if DisplayServer.get_name() != "headless":
		p.play()
	_emit_sfx_caption(sfx_name, "voice" if VOICE_SFX_IDS.has(sfx_name) else "sfx", null, 1.8)


func play_music(track_id: String) -> void:
	if (
		track_id == _current_track
		and not _music_paused
		and not GameState.music_muted
		and (_music_player.playing or DisplayServer.get_name() == "headless" or _is_music_pending(track_id))
	):
		return
	var ov: Dictionary = _resolve_studio_override(track_id)
	if not ov.is_empty():
		_current_track = track_id
		_music_player.bus = str(ov.get("bus", "BGM"))
		_music_player.volume_db = float(ov.get("volume_db", -8.0)) + _music_duck_db
		_music_player.stream = ov["stream"] as AudioStream
		_music_paused = GameState.music_muted
		if DisplayServer.get_name() != "headless":
			if GameState.music_muted:
				_music_player.stop()
			else:
				_music_player.stream_paused = false
				_music_player.play()
		music_track_changed.emit(_current_track, is_music_playing())
		return
	if not VALID_MUSIC_IDS.has(track_id):
		return
	_current_track = track_id
	_music_paused = GameState.music_muted
	var canonical_id: String = _canonical_music_id(track_id)
	if _music_tracks.has(track_id):
		_start_procedural_music(_music_tracks[track_id] as AudioStreamWAV)
		music_track_changed.emit(_current_track, is_music_playing())
		return
	if _music_tracks.has(canonical_id):
		var shared_wav: AudioStreamWAV = _music_tracks[canonical_id] as AudioStreamWAV
		_music_tracks[track_id] = shared_wav
		_start_procedural_music(shared_wav)
		music_track_changed.emit(_current_track, is_music_playing())
		return
	if _music_player.playing:
		_music_player.stop()
	_music_player.stream_paused = false
	_queue_music_synthesis(canonical_id)
	music_track_changed.emit(_current_track, is_music_playing())


func stop_music() -> void:
	_music_player.stop()
	_music_player.stream_paused = false
	_music_paused = false
	_current_track = ""
	music_track_changed.emit("", false)


func pause_music() -> void:
	_music_paused = true
	if _music_player.playing:
		_music_player.stream_paused = true
	music_track_changed.emit(_current_track, false)


func resume_music() -> void:
	if GameState.music_muted:
		GameState.set_setting("music_muted", false)
	_music_paused = false
	if not _current_track.is_empty() and _music_player.stream != null and DisplayServer.get_name() != "headless":
		if _music_player.stream_paused:
			_music_player.stream_paused = false
		elif not _music_player.playing:
			_music_player.play()
	music_track_changed.emit(_current_track, is_music_playing())


func set_music_muted(muted: bool) -> void:
	var changed: bool = GameState.music_muted != muted
	if changed:
		GameState.set_setting("music_muted", muted)
	else:
		_apply_volumes()
	music_mute_changed.emit(GameState.music_muted)
	music_track_changed.emit(_current_track, is_music_playing())


func toggle_music_mute() -> bool:
	set_music_muted(not GameState.music_muted)
	return GameState.music_muted


func is_music_muted() -> bool:
	return GameState.music_muted


func is_music_playing() -> bool:
	if _current_track.is_empty() or GameState.music_muted or _music_paused:
		return false
	if DisplayServer.get_name() == "headless":
		return true
	return _music_player.playing and not _music_player.stream_paused


func get_current_track() -> String:
	return _current_track


func get_bgm_spectrum_analyzer() -> AudioEffectSpectrumAnalyzerInstance:
	var bgm_idx := AudioServer.get_bus_index("BGM")
	if bgm_idx < 0:
		return null
	if _bgm_spectrum_effect_idx < 0 or _bgm_spectrum_effect_idx >= AudioServer.get_bus_effect_count(bgm_idx):
		_ensure_bgm_spectrum_analyzer()
	if _bgm_spectrum_effect_idx < 0 or _bgm_spectrum_effect_idx >= AudioServer.get_bus_effect_count(bgm_idx):
		return null
	return AudioServer.get_bus_effect_instance(bgm_idx, _bgm_spectrum_effect_idx) as AudioEffectSpectrumAnalyzerInstance


func get_music_telemetry() -> Dictionary:
	var stream: AudioStream = _music_player.stream if _music_player != null else null
	var playing: bool = is_music_playing()
	var muted: bool = is_music_muted()
	var sample_rate: int = SAMPLE_RATE
	var channels: int = 1
	var bit_depth: int = 16
	var duration_sec: float = 0.0
	if stream != null:
		duration_sec = maxf(0.0, stream.get_length())
		if stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			sample_rate = maxi(1, int(wav.mix_rate))
			channels = 2 if wav.stereo else 1
			bit_depth = 8 if wav.format == AudioStreamWAV.FORMAT_8_BITS else 16
	var pos_sec: float = 0.0
	if _music_player != null and _music_player.playing:
		pos_sec = maxf(0.0, _music_player.get_playback_position())
	var bus_name: String = str(_music_player.bus) if _music_player != null else "BGM"
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	var peak_db: float = -80.0
	if playing and bus_idx >= 0 and not AudioServer.is_bus_mute(bus_idx):
		peak_db = maxf(
			AudioServer.get_bus_peak_volume_left_db(bus_idx, 0), AudioServer.get_bus_peak_volume_right_db(bus_idx, 0)
		)
	return {
		"track_id": _current_track,
		"track_title": get_track_title(_current_track) if not _current_track.is_empty() else "",
		"is_playing": playing,
		"is_muted": muted,
		"sample_rate": sample_rate,
		"channels": channels,
		"bit_depth": bit_depth,
		"duration_sec": duration_sec,
		"playback_pos_sec": pos_sec,
		"bus_name": bus_name,
		"peak_db": peak_db,
	}


func sample_music_waveform_bands(band_count: int = 24) -> PackedFloat32Array:
	var count := maxi(4, band_count)
	var out := PackedFloat32Array()
	out.resize(count)
	if not is_music_playing():
		return out
	var analyzer := get_bgm_spectrum_analyzer()
	var max_energy: float = 0.0
	if analyzer != null:
		var min_hz: float = 40.0
		var max_hz: float = float(SAMPLE_RATE) * 0.45
		for i in range(count):
			var t0 := float(i) / float(count)
			var t1 := float(i + 1) / float(count)
			var f0 := min_hz * pow(max_hz / min_hz, t0)
			var f1 := min_hz * pow(max_hz / min_hz, t1)
			var mag: float = analyzer.get_magnitude_for_frequency_range(f0, f1).length()
			var db: float = linear_to_db(maxf(mag, 0.00001))
			var norm: float = clampf((db + 60.0) / 54.0, 0.0, 1.0)
			out[i] = norm
			max_energy = maxf(max_energy, norm)
	if max_energy <= 0.005 and _music_player != null and _music_player.stream is AudioStreamWAV:
		var wav := _music_player.stream as AudioStreamWAV
		var raw: PackedByteArray = wav.data
		var total_samples: int = int(raw.size() / 2)
		if total_samples > count * 4:
			var pos_sec: float = (
				_music_player.get_playback_position()
				if _music_player.playing
				else fmod(float(Time.get_ticks_msec()) * 0.001, maxf(0.1, wav.get_length()))
			)
			var base_idx: int = int(pos_sec * float(maxi(1, wav.mix_rate))) % total_samples
			var window_stride: int = maxi(8, mini(64, int(total_samples / (count * 2))))
			for i in range(count):
				var acc: float = 0.0
				for s in range(8):
					var sample_idx: int = (base_idx + i * window_stride + s * 4) % total_samples
					var sample_val: float = absf(float(raw.decode_s16(sample_idx * 2)) / 32767.0)
					acc += sample_val
				out[i] = clampf((acc / 8.0) * 3.2, 0.04, 1.0)
	return out


func get_track_title(track_id: String) -> String:
	for t: Dictionary in get_track_list():
		if str(t.get("id", "")) == track_id:
			return str(t.get("title", track_id))
	return track_id


func get_track_list() -> Array[Dictionary]:
	return [
		{"id": "slug_lofi", "title": "Slaughterhouse Tape #01 — Slug Lo-Fi", "bpm": "84 BPM"},
		{"id": "red_room_drone", "title": "Twin Peaks Alcova — Red Room Tape", "bpm": "AMBIENT"},
		{"id": "winter_wind", "title": "Superficie -22°C — Nuclear Snow", "bpm": "AMBIENT"},
	]


static func _make_wav(samples: PackedByteArray, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = samples
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(samples.size() / 2)
	return wav


static func _push_i16(buf: PackedByteArray, idx: int, v: float) -> void:
	var clamped := clampi(int(v * 32767.0), -32768, 32767)
	buf.encode_s16(idx * 2, clamped)


static func _synthesize_sfx(sfx_id: String) -> AudioStreamWAV:
	match sfx_id:
		"ui_beep":
			return _gen_tone_sweep(780.0, 1020.0, 0.065, 0.25, "square")
		"ui_select":
			return _gen_tone_sweep(420.0, 840.0, 0.11, 0.28, "triangle")
		"ui_deny":
			return _gen_ui_deny(0.15, 0.28)
		"jump":
			return _gen_tone_sweep(190.0, 480.0, 0.14, 0.28, "sine")
		"switch":
			return _gen_tone_sweep(520.0, 260.0, 0.09, 0.26, "square")
		"slam":
			return _gen_noise_boom(0.32, 0.65)
		"plasma":
			return _gen_tone_sweep(1150.0, 260.0, 0.18, 0.34, "saw")
		"occult":
			return _gen_chord([220.0, 261.6, 311.1, 440.0], 0.48, 0.26)
		"hit":
			return _gen_noise_boom(0.11, 0.50)
		"fatality":
			return _gen_chord([110.0, 116.5, 220.0, 311.1], 0.65, 0.42)
		"relay_on":
			return _gen_chord([330.0, 440.0, 659.2], 0.42, 0.26)
		"glitch":
			return _gen_glitch(0.28, 0.35)
		"dossier":
			return _gen_chord([523.2, 659.2, 783.9], 0.24, 0.22)
		"tape_reverse":
			return _gen_tape_reverse_sfx(0.55, 0.34)
		"shrine_chime":
			return _gen_shrine_chime(0.95, 0.38)
		"radio_static":
			return _gen_radio_static(0.36, 0.28)
		"hit_blade":
			return _gen_blade_impact(0.14, 0.52)
		"hit_chainsaw":
			return _gen_chainsaw_impact(0.22, 0.56)
		"hit_heavy":
			return _gen_heavy_impact(0.24, 0.64)
		"hit_blunt":
			return _gen_noise_boom(0.10, 0.48)
		"hit_plasma":
			return _gen_tone_sweep(1380.0, 210.0, 0.16, 0.42, "saw")
		"hit_occult":
			return _gen_chord([185.0, 233.1, 311.1, 466.2], 0.26, 0.38)
		"hit_bone":
			return _gen_blade_impact(0.16, 0.50)
		"whoosh_light":
			return _gen_whoosh(520.0, 180.0, 0.11, 0.30, 0.08)
		"whoosh_heavy":
			return _gen_whoosh(290.0, 85.0, 0.20, 0.40, 0.14)
		"whoosh_blade":
			return _gen_whoosh(940.0, 320.0, 0.14, 0.34, 0.28)
		"whoosh_chainsaw":
			return _gen_chainsaw_impact(0.18, 0.38)
		"whoosh_occult":
			return _gen_whoosh(410.0, 140.0, 0.22, 0.34, 0.22)
		"whoosh_plasma":
			return _gen_tone_sweep(780.0, 1520.0, 0.13, 0.30, "saw")
		"block_hit":
			return _gen_block_impact(0.12, 0.46)
		"super_armor":
			return _gen_armor_clang(0.22, 0.48)
		"guard_break":
			return _gen_guard_break(0.36, 0.62)
		"footstep_light":
			return _gen_footstep(0.065, 0.22, 130.0)
		"footstep_heavy":
			return _gen_footstep(0.085, 0.30, 78.0)
		"effort_light":
			return _gen_vocal_effort(170.0, 125.0, 620.0, 1320.0, 0.12, 0.34)
		"effort_heavy":
			return _gen_vocal_effort(150.0, 96.0, 520.0, 1180.0, 0.20, 0.42)
		"effort_kiai":
			return _gen_vocal_effort(215.0, 155.0, 760.0, 1680.0, 0.28, 0.46)
		"effort_hurt":
			return _gen_vocal_effort(195.0, 112.0, 580.0, 1240.0, 0.17, 0.38)
		"effort_ko":
			return _gen_vocal_effort(160.0, 72.0, 460.0, 980.0, 0.42, 0.44)
	return null


static func _synthesize_all_sfx() -> Dictionary:
	var out: Dictionary = {}
	for sfx_id_v in VALID_SFX_IDS.keys():
		var sfx_id: String = str(sfx_id_v)
		var wav: AudioStreamWAV = _synthesize_sfx(sfx_id)
		if wav != null:
			out[sfx_id] = wav
	return out


static func _synthesize_music(canonical_id: String) -> AudioStreamWAV:
	match canonical_id:
		"slug_lofi", "ny_night_beat":
			return _gen_lofi_beat()
		"red_room_drone":
			return _gen_drone(55.0, 82.4, 3.0, 0.20)
		"winter_wind":
			return _gen_wind(3.2, 0.18)
		"monastery_pulse":
			return _gen_drone(73.4, 110.0, 3.0, 0.18)
		"cemetery_drone":
			return _gen_drone(41.2, 61.7, 3.0, 0.20)
	return null


static func _synthesize_ambient(layer_id: String) -> AudioStreamWAV:
	match layer_id:
		"strager_wind":
			return _gen_strager_wind()
		"strager_tape":
			return _gen_strager_tape()
		"strager_shrine":
			return _gen_strager_shrine()
	return null


static func _gen_tone_sweep(f0: float, f1: float, dur: float, amp: float, wave: String) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - t) * (1.0 - t)
		var s := 0.0
		match wave:
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				s = 2.0 * fmod(phase / TAU, 1.0) - 1.0
			"triangle":
				s = asin(sin(phase)) * (2.0 / PI)
			_:
				s = sin(phase)
		_push_i16(buf, i, s * env * amp)
	return _make_wav(buf, false)


static func _gen_ui_deny(dur: float, amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(maxi(1, count))
		var freq: float = (
			lerpf(260.0, 185.0, clampf(t / 0.45, 0.0, 1.0))
			if t < 0.45
			else lerpf(195.0, 125.0, clampf((t - 0.50) / 0.50, 0.0, 1.0))
		)
		phase += TAU * freq / float(SAMPLE_RATE)
		var pulse_env: float = 0.0
		if t < 0.42:
			var pt: float = t / 0.42
			pulse_env = (1.0 - pt) * 0.9
		elif t >= 0.50:
			var pt2: float = (t - 0.50) / 0.50
			pulse_env = (1.0 - pt2) * (1.0 - pt2)
		var sq: float = 1.0 if sin(phase) >= 0.0 else -1.0
		var tri: float = asin(sin(phase)) * (2.0 / PI)
		_push_i16(buf, i, (sq * 0.45 + tri * 0.55) * pulse_env * amp)
	return _make_wav(buf, false)


static func _gen_noise_boom(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(115.0, 32.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 2.0)
		var s := sin(phase) * 0.65 + rng.randf_range(-1.0, 1.0) * 0.35
		_push_i16(buf, i, s * env * amp)
	return _make_wav(buf, false)


static func _gen_chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var n := maxf(1.0, float(freqs.size()))
	for i in range(count):
		var t := float(i) / float(count)
		var env := sin(minf(t * 10.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.4)
		var s := 0.0
		for f in freqs:
			s += sin(TAU * float(f) * float(i) / float(SAMPLE_RATE))
		_push_i16(buf, i, (s / n) * env * amp)
	return _make_wav(buf, false)


static func _gen_glitch(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	var step := 0
	var hold := 0.0
	for i in range(count):
		if i % 95 == 0:
			hold = rng.randf_range(-1.0, 1.0)
		var env := 1.0 if (int(i / 400) % 2 == 0) else 0.35
		step += 1
		var buzz := sin(TAU * 92.0 * float(step) / float(SAMPLE_RATE)) * 0.25
		_push_i16(buf, i, (hold * 0.75 + buzz) * env * amp)
	return _make_wav(buf, false)


static func _gen_lofi_beat() -> AudioStreamWAV:
	# Loop 4 battute a 84 BPM (~2.857s)
	var bpm := 84.0
	var beat_sec := 60.0 / bpm
	var total_sec := beat_sec * 4.0
	var count := int(SAMPLE_RATE * total_sec)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var bass_notes := [73.42, 73.42, 87.31, 65.41]  # D2, D2, F2, C2
	for i in range(count):
		var t_sec := float(i) / float(SAMPLE_RATE)
		var beat_pos := fmod(t_sec, beat_sec)
		var beat_idx := int(t_sec / beat_sec) % 4
		var s := 0.0
		# Kick su beat 0 e 2
		if beat_idx == 0 or beat_idx == 2:
			if beat_pos < 0.22:
				var kt := beat_pos / 0.22
				s += sin(TAU * lerpf(110.0, 40.0, kt) * beat_pos) * pow(1.0 - kt, 2.5) * 0.55
		# Snare su beat 1 e 3
		if beat_idx == 1 or beat_idx == 3:
			if beat_pos < 0.14:
				var st := beat_pos / 0.14
				s += rng.randf_range(-1.0, 1.0) * pow(1.0 - st, 3.0) * 0.28
		# Hi-hat ogni ottavo
		var eighth := fmod(t_sec, beat_sec * 0.5)
		if eighth < 0.04:
			s += rng.randf_range(-1.0, 1.0) * (1.0 - eighth / 0.04) * 0.08
		# Basso caldo lo-fi
		var bf: float = bass_notes[beat_idx]
		var bend_env := 0.85 + 0.15 * sin(TAU * 0.35 * t_sec)
		s += (sin(TAU * bf * t_sec) * 0.7 + sin(TAU * bf * 2.0 * t_sec) * 0.18) * 0.24 * bend_env
		# Pad minore inquietante Dreamcore
		s += (sin(TAU * 293.66 * t_sec) + sin(TAU * 349.23 * t_sec) + sin(TAU * 440.0 * t_sec)) * 0.045
		# Leggero fruscio vinile
		if rng.randf() < 0.002:
			s += rng.randf_range(-0.12, 0.12)
		_push_i16(buf, i, s * 0.65)
	return _make_wav(buf, true)


static func _gen_drone(f1: float, f2: float, dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var lfo := 0.65 + 0.35 * sin(TAU * (1.0 / dur) * t)
		var s := sin(TAU * f1 * t) * 0.55 + sin(TAU * f2 * t) * 0.35 + sin(TAU * (f1 * 1.5) * t) * 0.15
		_push_i16(buf, i, s * lfo * amp)
	return _make_wav(buf, true)


static func _gen_wind(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var mod := 0.5 + 0.5 * sin(TAU * (1.0 / dur) * t)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.04 + mod * 0.05)
		_push_i16(buf, i, lp * amp * (0.65 + mod * 0.35))
	return _make_wav(buf, true)


static func _crossfade_loop(samples_f: PackedFloat32Array, loop_count: int, fade_samples: int) -> PackedByteArray:
	for i in range(fade_samples):
		var alpha := float(i) / float(fade_samples)
		samples_f[i] = lerpf(samples_f[loop_count + i], samples_f[i], alpha)
	var buf := PackedByteArray()
	buf.resize(loop_count * 2)
	for i in range(loop_count):
		_push_i16(buf, i, samples_f[i])
	return buf


static func _gen_strager_wind() -> AudioStreamWAV:
	var dur := 3.0
	var loop_count := int(SAMPLE_RATE * dur)
	var fade_samples := 1800
	var total := loop_count + fade_samples
	var samples_f := PackedFloat32Array()
	samples_f.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4109
	var lp1 := 0.0
	var lp2 := 0.0
	var w_phase := 0.0
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		var gust := 0.5 + 0.5 * sin(TAU * t / dur)
		var n := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.015 + gust * 0.012)
		lp2 = lerpf(lp2, n, 0.08 + gust * 0.06)
		var air := lp2 - lp1
		var w_freq := 310.0 + 95.0 * sin(TAU * t / dur)
		w_phase += TAU * w_freq / float(SAMPLE_RATE)
		var whistle := sin(w_phase) * 0.075 * gust * gust
		var s := (lp1 * (0.55 + 0.45 * gust) + air * (0.40 + 0.70 * gust) + whistle) * 0.34
		samples_f[i] = s
	return _make_wav(_crossfade_loop(samples_f, loop_count, fade_samples), true)


static func _gen_strager_tape() -> AudioStreamWAV:
	var dur := 2.8
	var note_dur := 0.7
	var loop_count := int(SAMPLE_RATE * dur)
	var fade_samples := 1600
	var total := loop_count + fade_samples
	var samples_f := PackedFloat32Array()
	samples_f.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2077
	var notes: Array[float] = [146.83, 174.61, 207.65, 261.63]
	var phase := 0.0
	var hiss_lp := 0.0
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		var t_loop := fmod(t, dur)
		var note_idx := int(floorf(t_loop / note_dur)) % notes.size()
		var nt := fmod(t_loop, note_dur) / note_dur
		var env := pow(nt, 2.5) * (1.0 - clampf((nt - 0.90) / 0.10, 0.0, 1.0))
		var wow := 1.0 + 0.018 * sin(TAU * 0.85 * t) + 0.008 * sin(TAU * 5.7 * t)
		var freq: float = notes[note_idx] * wow
		phase += TAU * freq / float(SAMPLE_RATE)
		var tone := sin(phase) * 0.65 + sin(phase * 2.0) * 0.22 + sin(phase * 0.5) * 0.18
		hiss_lp = lerpf(hiss_lp, rng.randf_range(-1.0, 1.0), 0.18)
		var hiss := hiss_lp * 0.075
		var click := 0.0
		if nt < 0.014:
			click = rng.randf_range(-1.0, 1.0) * (1.0 - nt / 0.014) * 0.16
		samples_f[i] = (tone * env * 0.28 + hiss + click)
	return _make_wav(_crossfade_loop(samples_f, loop_count, fade_samples), true)


static func _gen_strager_shrine() -> AudioStreamWAV:
	var dur := 3.2
	var loop_count := int(SAMPLE_RATE * dur)
	var fade_samples := 1800
	var total := loop_count + fade_samples
	var samples_f := PackedFloat32Array()
	samples_f.resize(total)
	var freqs: Array[float] = [110.0, 165.0, 220.0, 261.5625, 330.0, 440.625]
	var weights: Array[float] = [0.34, 0.24, 0.18, 0.10, 0.09, 0.05]
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		var breath := 0.72 + 0.28 * sin(TAU * t / dur)
		var s := 0.0
		for fi in range(freqs.size()):
			var f: float = freqs[fi]
			var wt: float = weights[fi]
			s += sin(TAU * f * t) * wt
		samples_f[i] = s * breath * 0.28
	return _make_wav(_crossfade_loop(samples_f, loop_count, fade_samples), true)


static func _gen_tape_reverse_sfx(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(160.0, 460.0, t) * (1.0 + 0.06 * sin(TAU * 14.0 * t))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(t, 2.2) * (1.0 - clampf((t - 0.88) / 0.12, 0.0, 1.0))
		var s := (sin(phase) * 0.65 + sin(phase * 1.98) * 0.25 + rng.randf_range(-1.0, 1.0) * 0.18) * env
		if t > 0.90 and t < 0.94:
			s += rng.randf_range(-1.0, 1.0) * 0.45
		_push_i16(buf, i, s * amp)
	return _make_wav(buf, false)


static func _gen_shrine_chime(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var freqs: Array[float] = [110.0, 165.0, 220.0, 329.6, 440.0, 587.3]
	var decays: Array[float] = [1.1, 1.35, 1.6, 2.0, 2.4, 2.9]
	var n := maxf(1.0, float(freqs.size()))
	for i in range(count):
		var t := float(i) / float(count)
		var attack := sin(minf(t * 14.0, 1.0) * PI * 0.5)
		var s := 0.0
		for fi in range(freqs.size()):
			var f: float = freqs[fi]
			var dc: float = decays[fi]
			s += sin(TAU * f * float(i) / float(SAMPLE_RATE)) * pow(1.0 - t, dc)
		_push_i16(buf, i, (s / n) * attack * 1.45 * amp)
	return _make_wav(buf, false)


static func _gen_radio_static(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1448
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var t_sec := float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.28)
		var squelch := 1.0 if (t < 0.72) else (1.0 - (t - 0.72) / 0.28)
		var carrier := sin(TAU * 1448.0 * t_sec) * 0.16 + sin(TAU * 724.0 * t_sec) * 0.20
		var burst := 1.0 if (int(i / 650) % 3 != 1) else 0.45
		_push_i16(buf, i, (lp * 0.78 * burst + carrier) * squelch * amp)
	return _make_wav(buf, false)


static func _gen_blade_impact(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2117
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var freq := lerpf(1680.0, 420.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.8)
		var metallic := sin(phase) * 0.45 + sin(phase * 2.37) * 0.25
		var slice_noise := rng.randf_range(-1.0, 1.0) * 0.42 * pow(1.0 - t, 0.9)
		_push_i16(buf, i, (metallic + slice_noise) * env * amp)
	return _make_wav(buf, false)


static func _gen_chainsaw_impact(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var freq := lerpf(165.0, 74.0, t) * (1.0 + 0.14 * sin(TAU * 36.0 * t))
		phase += TAU * freq / float(SAMPLE_RATE)
		var saw := 2.0 * fmod(phase / TAU, 1.0) - 1.0
		var env := sin(minf(t * 16.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.2)
		var grit := rng.randf_range(-1.0, 1.0) * 0.45
		_push_i16(buf, i, (saw * 0.58 + grit) * env * amp)
	return _make_wav(buf, false)


static func _gen_heavy_impact(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var freq := lerpf(135.0, 28.0, pow(t, 0.65))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.7)
		var punch := sin(phase) * 0.72 + rng.randf_range(-1.0, 1.0) * 0.34 * pow(1.0 - t, 2.2)
		_push_i16(buf, i, punch * env * amp)
	return _make_wav(buf, false)


static func _gen_whoosh(f0: float, f1: float, dur: float, amp: float, grit: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3309
	var lp := 0.0
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(t * PI)
		var alpha := clampf(freq / (float(SAMPLE_RATE) * 0.25), 0.02, 0.65)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), alpha)
		var tone := sin(phase) * grit
		_push_i16(buf, i, (lp * (1.0 - grit * 0.5) + tone) * env * amp)
	return _make_wav(buf, false)


static func _gen_block_impact(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8088
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var freq := lerpf(320.0, 145.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 2.6)
		var thud := sin(phase) * 0.60 + sin(phase * 1.92) * 0.28 + rng.randf_range(-1.0, 1.0) * 0.16
		_push_i16(buf, i, thud * env * amp)
	return _make_wav(buf, false)


static func _gen_armor_clang(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var partials: Array[float] = [420.0, 678.0, 1045.0, 1590.0]
	var n := float(partials.size())
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var t_sec := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.9)
		var s := 0.0
		for pf in partials:
			s += sin(TAU * pf * t_sec)
		_push_i16(buf, i, (s / n) * env * amp)
	return _make_wav(buf, false)


static func _gen_guard_break(dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var t_sec := float(i) / float(SAMPLE_RATE)
		var bass_f := lerpf(125.0, 34.0, t)
		phase += TAU * bass_f / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.45)
		var shatter := (
			(sin(TAU * 1340.0 * t_sec) + sin(TAU * 1970.0 * t_sec) + rng.randf_range(-1.0, 1.0))
			* 0.28
			* pow(1.0 - t, 2.2)
		)
		var boom := sin(phase) * 0.62
		_push_i16(buf, i, (boom + shatter) * env * amp)
	return _make_wav(buf, false)


static func _gen_footstep(dur: float, amp: float, low_freq: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var lp := 0.0
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var freq := lerpf(low_freq * 1.4, low_freq * 0.55, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var env := pow(1.0 - t, 2.8)
		_push_i16(buf, i, (sin(phase) * 0.55 + lp * 0.45) * env * amp)
	return _make_wav(buf, false)


static func _gen_vocal_effort(
	f0: float, f1: float, formant1: float, formant2: float, dur: float, amp: float
) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6123
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count))
		var t_sec := float(i) / float(SAMPLE_RATE)
		var pitch := lerpf(f0, f1, t)
		phase += TAU * pitch / float(SAMPLE_RATE)
		var env := sin(minf(t * 9.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.35)
		var glottal := sin(phase) * 0.55 + sin(phase * 2.0) * 0.25
		var formants := sin(TAU * formant1 * t_sec) * 0.35 + sin(TAU * formant2 * t_sec) * 0.18
		var breath := rng.randf_range(-1.0, 1.0) * 0.14
		_push_i16(buf, i, (glottal * (0.65 + formants) + breath) * env * amp)
	return _make_wav(buf, false)
