extends Node

## Generatore audio procedurale nativo (AudioStreamWAV in memoria).
## Produce SFX arcade/PS2, loop lo-fi hip-hop per il Jukebox e drone Dreamcore
## senza dipendere da file audio esterni.

const SAMPLE_RATE := 22050

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}
var _music_tracks: Dictionary = {}
var _current_track: String = ""
var _sfx_cursor: int = 0

func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	add_child(_music_player)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_sfx_players.append(p)

	_build_sfx_cache()
	_build_music_tracks()
	GameState.settings_changed.connect(_apply_volumes)
	_apply_volumes()

func _apply_volumes() -> void:
	var master_lin := clampf(GameState.master_volume, 0.0001, 1.0)
	var music_lin := maxf(master_lin * GameState.music_volume, 0.0001)
	var sfx_lin := maxf(master_lin * GameState.sfx_volume, 0.0001)
	_music_player.volume_db = linear_to_db(music_lin) - 8.0
	for p in _sfx_players:
		p.volume_db = linear_to_db(sfx_lin) - 4.0

func play_sfx(sfx_name: String) -> void:
	if not _sfx_cache.has(sfx_name):
		return
	var p := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	p.stream = _sfx_cache[sfx_name]
	if DisplayServer.get_name() != "headless":
		p.play()

func play_music(track_id: String) -> void:
	if track_id == _current_track and (_music_player.playing or DisplayServer.get_name() == "headless"):
		return
	if not _music_tracks.has(track_id):
		return
	_current_track = track_id
	_music_player.stream = _music_tracks[track_id]
	if DisplayServer.get_name() != "headless":
		_music_player.play()

func stop_music() -> void:
	_music_player.stop()
	_current_track = ""

func get_current_track() -> String:
	return _current_track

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

func _build_music_tracks() -> void:
	_music_tracks["slug_lofi"] = _gen_lofi_beat()
	_music_tracks["red_room_drone"] = _gen_drone(55.0, 82.4, 3.0, 0.20)
	_music_tracks["winter_wind"] = _gen_wind(3.2, 0.18)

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
			"square": s = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw": s = 2.0 * fmod(phase / TAU, 1.0) - 1.0
			"triangle": s = asin(sin(phase)) * (2.0 / PI)
			_: s = sin(phase)
		_push_i16(buf, i, s * env * amp)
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
	var bass_notes := [73.42, 73.42, 87.31, 65.41] # D2, D2, F2, C2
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
