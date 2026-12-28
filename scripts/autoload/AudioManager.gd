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
const AMBIENT_CAPTION_ON_THRESHOLD: float = 0.25
const AMBIENT_CAPTION_OFF_THRESHOLD: float = 0.005
const UI_SFX_IDS: Dictionary = {
	"ui_beep": true,
	"ui_select": true,
	"ui_deny": true,
	"glitch": true,
	"dossier": true,
}

const ANNOUNCER_CAPTIONS: Dictionary = {
	"round": "ANNUNCIATORE: ROUND!",
	"fight": "ANNUNCIATORE: COMBATTI!",
	"ko": "ANNUNCIATORE: K.O.!",
	"jankie_link": "ANNUNCIATORE: JANKIE LINK!",
}

const SFX_CAPTIONS: Dictionary = {
	"hit": "[Colpo potente]",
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

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _music_tracks: Dictionary = {}
var _current_track: String = ""
var _sfx_cursor: int = 0
var _ui_cursor: int = 0
var _ambient_players: Dictionary = {}
var _ambient_streams: Dictionary = {}
var _ambient_weights: Dictionary = {}
var _music_duck_db: float = 0.0
var _voice_player: AudioStreamPlayer
var _duck_tween: Tween
var _studio_audio_overrides: Dictionary = {}
var _studio_stream_cache: Dictionary = {}
var _ambient_caption_active: Dictionary = {}
var _sfx_caption_last_ms: Dictionary = {}
var _music_paused: bool = false


func _setup_audio_buses() -> void:
	for bus_name in AUDIO_BUSES:
		if bus_name == "Master":
			continue
		if AudioServer.get_bus_index(bus_name) < 0:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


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

	_build_sfx_cache()
	_build_music_tracks()
	_studio_audio_overrides = StudioOverridesLoader.load_audio_mapping()
	_studio_stream_cache = {}
	GameState.settings_changed.connect(_apply_volumes)
	_apply_volumes()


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
	if not _sfx_cache.has(sfx_id):
		return
	_voice_player.stream = _sfx_cache[sfx_id]
	_voice_player.volume_db = -2.0
	if DisplayServer.get_name() != "headless":
		_voice_player.play()
	var cap_text: String = str(ANNOUNCER_CAPTIONS.get(cue_id, "ANNUNCIATORE: " + cue_id.to_upper()))
	caption_emitted.emit(cue_id, cap_text, "voice", null, 2.6)


func play_arena_music(arena_id: String) -> void:
	play_music(ARENA_MUSIC.get(arena_id, ARENA_MUSIC["menu"]))


func play_sfx_3d(parent: Node, sfx_name: String, world_pos: Vector3) -> AudioStreamPlayer3D:
	if parent == null or not _sfx_cache.has(sfx_name):
		return null
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.max_distance = 28.0
	p.stream = _sfx_cache[sfx_name]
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
	var w := clampf(weight, 0.0, 1.0)
	if w <= AMBIENT_CAPTION_OFF_THRESHOLD:
		_ambient_weights[layer_id] = 0.0
		_ambient_caption_active[layer_id] = false
		if _ambient_players.has(layer_id):
			var existing: AudioStreamPlayer = _ambient_players[layer_id]
			if is_instance_valid(existing) and existing.playing:
				existing.stop()
		return
	var stream := _ensure_ambient_stream(layer_id)
	if stream == null:
		return
	var p: AudioStreamPlayer
	if _ambient_players.has(layer_id):
		p = _ambient_players[layer_id]
	else:
		p = AudioStreamPlayer.new()
		p.name = "AmbientPlayer_" + layer_id
		p.bus = "Ambience"
		add_child(p)
		_ambient_players[layer_id] = p
	_ambient_weights[layer_id] = w
	if p.stream != stream:
		p.stream = stream
	_apply_ambient_player_volume(layer_id, p)
	if DisplayServer.get_name() != "headless" and not p.playing:
		p.play()
	if w >= AMBIENT_CAPTION_ON_THRESHOLD and not bool(_ambient_caption_active.get(layer_id, false)):
		_ambient_caption_active[layer_id] = true
		if AMBIENT_CAPTIONS.has(layer_id):
			caption_emitted.emit(layer_id, str(AMBIENT_CAPTIONS[layer_id]), "ambient", null, 3.0)


func get_ambient_weight(layer_id: String) -> float:
	return float(_ambient_weights.get(layer_id, 0.0))


func stop_all_ambient() -> void:
	for k in _ambient_players.keys():
		var p: AudioStreamPlayer = _ambient_players[k]
		if is_instance_valid(p) and p.playing:
			p.stop()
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
		return _ambient_streams[layer_id]
	var wav: AudioStreamWAV = null
	match layer_id:
		"strager_wind":
			wav = _gen_strager_wind()
		"strager_tape":
			wav = _gen_strager_tape()
		"strager_shrine":
			wav = _gen_strager_shrine()
	if wav != null:
		_ambient_streams[layer_id] = wav
	return wav


func play_sfx(sfx_name: String) -> void:
	var ov: Dictionary = _resolve_studio_override(sfx_name)
	if not ov.is_empty():
		var ov_bus: String = str(ov.get("bus", "SFX"))
		var ov_player: AudioStreamPlayer
		if (ov_bus == "UI" or UI_SFX_IDS.has(sfx_name)) and not _ui_players.is_empty():
			ov_player = _ui_players[_ui_cursor]
			_ui_cursor = (_ui_cursor + 1) % _ui_players.size()
		else:
			ov_player = _sfx_players[_sfx_cursor]
			_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
		ov_player.bus = ov_bus
		ov_player.volume_db = float(ov.get("volume_db", -4.0))
		var p_min: float = float(ov.get("pitch_min", 1.0))
		var p_max: float = float(ov.get("pitch_max", 1.0))
		ov_player.pitch_scale = randf_range(p_min, p_max) if p_max > p_min else p_min
		ov_player.stream = ov["stream"] as AudioStream
		if DisplayServer.get_name() != "headless":
			ov_player.play()
		_emit_sfx_caption(sfx_name, "sfx", null, 1.8)
		return
	if not _sfx_cache.has(sfx_name):
		return
	var p: AudioStreamPlayer
	if UI_SFX_IDS.has(sfx_name) and not _ui_players.is_empty():
		p = _ui_players[_ui_cursor]
		_ui_cursor = (_ui_cursor + 1) % _ui_players.size()
		p.bus = "UI"
	else:
		p = _sfx_players[_sfx_cursor]
		_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
		p.bus = "SFX"
	p.volume_db = -4.0
	p.pitch_scale = 1.0
	p.stream = _sfx_cache[sfx_name]
	if DisplayServer.get_name() != "headless":
		p.play()
	_emit_sfx_caption(sfx_name, "sfx", null, 1.8)


func play_music(track_id: String) -> void:
	if (
		track_id == _current_track
		and not _music_paused
		and not GameState.music_muted
		and (_music_player.playing or DisplayServer.get_name() == "headless")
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
	if not _music_tracks.has(track_id):
		return
	_current_track = track_id
	_music_player.bus = "BGM"
	_music_player.volume_db = -8.0 + _music_duck_db
	_music_player.stream = _music_tracks[track_id]
	_music_paused = GameState.music_muted
	if DisplayServer.get_name() != "headless":
		if GameState.music_muted:
			_music_player.stop()
		else:
			_music_player.stream_paused = false
			_music_player.play()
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


func _make_wav(samples: PackedByteArray, loop: bool = false) -> AudioStreamWAV:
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


func _push_i16(buf: PackedByteArray, idx: int, v: float) -> void:
	var clamped := clampi(int(v * 32767.0), -32768, 32767)
	buf.encode_s16(idx * 2, clamped)


func _build_sfx_cache() -> void:
	_sfx_cache["ui_beep"] = _gen_tone_sweep(780.0, 1020.0, 0.065, 0.25, "square")
	_sfx_cache["ui_select"] = _gen_tone_sweep(420.0, 840.0, 0.11, 0.28, "triangle")
	_sfx_cache["ui_deny"] = _gen_ui_deny(0.15, 0.28)
	_sfx_cache["jump"] = _gen_tone_sweep(190.0, 480.0, 0.14, 0.28, "sine")
	_sfx_cache["switch"] = _gen_tone_sweep(520.0, 260.0, 0.09, 0.26, "square")
	_sfx_cache["slam"] = _gen_noise_boom(0.32, 0.65)
	_sfx_cache["plasma"] = _gen_tone_sweep(1150.0, 260.0, 0.18, 0.34, "saw")
	_sfx_cache["occult"] = _gen_chord([220.0, 261.6, 311.1, 440.0], 0.48, 0.26)
	_sfx_cache["hit"] = _gen_noise_boom(0.11, 0.50)
	_sfx_cache["fatality"] = _gen_chord([110.0, 116.5, 220.0, 311.1], 0.65, 0.42)
	_sfx_cache["relay_on"] = _gen_chord([330.0, 440.0, 659.2], 0.42, 0.26)
	_sfx_cache["glitch"] = _gen_glitch(0.28, 0.35)
	_sfx_cache["dossier"] = _gen_chord([523.2, 659.2, 783.9], 0.24, 0.22)
	_sfx_cache["tape_reverse"] = _gen_tape_reverse_sfx(0.55, 0.34)
	_sfx_cache["shrine_chime"] = _gen_shrine_chime(0.95, 0.38)
	_sfx_cache["radio_static"] = _gen_radio_static(0.36, 0.28)


func _build_music_tracks() -> void:
	_music_tracks["slug_lofi"] = _gen_lofi_beat()
	_music_tracks["red_room_drone"] = _gen_drone(55.0, 82.4, 3.0, 0.20)
	_music_tracks["winter_wind"] = _gen_wind(3.2, 0.18)
	_music_tracks["monastery_pulse"] = _gen_drone(73.4, 110.0, 3.0, 0.18)
	_music_tracks["cemetery_drone"] = _gen_drone(41.2, 61.7, 3.0, 0.20)
	_music_tracks["ny_night_beat"] = _gen_lofi_beat()


func _gen_tone_sweep(f0: float, f1: float, dur: float, amp: float, wave: String) -> AudioStreamWAV:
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


func _gen_ui_deny(dur: float, amp: float) -> AudioStreamWAV:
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


func _gen_noise_boom(dur: float, amp: float) -> AudioStreamWAV:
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


func _gen_chord(freqs: Array, dur: float, amp: float) -> AudioStreamWAV:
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


func _gen_glitch(dur: float, amp: float) -> AudioStreamWAV:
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


func _gen_lofi_beat() -> AudioStreamWAV:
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


func _gen_drone(f1: float, f2: float, dur: float, amp: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * dur)
	var buf := PackedByteArray()
	buf.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var lfo := 0.65 + 0.35 * sin(TAU * (1.0 / dur) * t)
		var s := sin(TAU * f1 * t) * 0.55 + sin(TAU * f2 * t) * 0.35 + sin(TAU * (f1 * 1.5) * t) * 0.15
		_push_i16(buf, i, s * lfo * amp)
	return _make_wav(buf, true)


func _gen_wind(dur: float, amp: float) -> AudioStreamWAV:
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


func _crossfade_loop(samples_f: PackedFloat32Array, loop_count: int, fade_samples: int) -> PackedByteArray:
	for i in range(fade_samples):
		var alpha := float(i) / float(fade_samples)
		samples_f[i] = lerpf(samples_f[loop_count + i], samples_f[i], alpha)
	var buf := PackedByteArray()
	buf.resize(loop_count * 2)
	for i in range(loop_count):
		_push_i16(buf, i, samples_f[i])
	return buf


func _gen_strager_wind() -> AudioStreamWAV:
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


func _gen_strager_tape() -> AudioStreamWAV:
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


func _gen_strager_shrine() -> AudioStreamWAV:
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


func _gen_tape_reverse_sfx(dur: float, amp: float) -> AudioStreamWAV:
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


func _gen_shrine_chime(dur: float, amp: float) -> AudioStreamWAV:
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


func _gen_radio_static(dur: float, amp: float) -> AudioStreamWAV:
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
