extends Node

## Procedural calm water sounds using AudioStreamGenerator (Autoload: AudioManager).
## Zero external audio binaries required for the prototype.

var muted: bool = false

var _ambience_player: AudioStreamPlayer
var _ambience_playback: AudioStreamGeneratorPlayback
var _sfx_player: AudioStreamPlayer
var _sfx_playback: AudioStreamGeneratorPlayback

var _sample_rate: float = 22050.0
var _b0: float = 0.0
var _b1: float = 0.0
var _b2: float = 0.0
var _lfo_phase: float = 0.0
var _rng := RandomNumberGenerator.new()

# Active one-shot chime queue: {freq, time, dur, amp, sweep}
var _voices: Array = []


func _ready() -> void:
	_rng.randomize()

	_ambience_player = AudioStreamPlayer.new()
	var amb_stream := AudioStreamGenerator.new()
	amb_stream.mix_rate = _sample_rate
	amb_stream.buffer_length = 0.25
	_ambience_player.stream = amb_stream
	_ambience_player.volume_db = -14.0
	add_child(_ambience_player)

	_sfx_player = AudioStreamPlayer.new()
	var sfx_stream := AudioStreamGenerator.new()
	sfx_stream.mix_rate = _sample_rate
	sfx_stream.buffer_length = 0.18
	_sfx_player.stream = sfx_stream
	_sfx_player.volume_db = -8.0
	add_child(_sfx_player)

	if DisplayServer.get_name() != "headless":
		_ambience_player.play()
		_sfx_player.play()
		_ambience_playback = _ambience_player.get_stream_playback() as AudioStreamGeneratorPlayback
		_sfx_playback = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback


func toggle_mute() -> bool:
	muted = not muted
	_ambience_player.stream_paused = muted
	return muted


func play_droplet(pitch_scale: float = 1.0) -> void:
	if muted:
		return
	_voices.append({
		"freq": 520.0 * pitch_scale,
		"sweep": 260.0 * pitch_scale,
		"time": 0.0,
		"dur": 0.16,
		"amp": 0.16,
	})


func play_chime() -> void:
	if muted:
		return
	var notes: Array[float] = [392.0, 493.88, 587.33, 783.99]
	for i in range(notes.size()):
		_voices.append({
			"freq": notes[i],
			"sweep": 0.0,
			"time": -float(i) * 0.075,
			"dur": 0.55,
			"amp": 0.12,
		})


func play_flood_wash() -> void:
	if muted:
		return
	_voices.append({
		"freq": 140.0,
		"sweep": -45.0,
		"time": 0.0,
		"dur": 0.65,
		"amp": 0.18,
	})


func _process(_delta: float) -> void:
	if muted:
		return
	_fill_ambience()
	_fill_sfx()


func _fill_ambience() -> void:
	if _ambience_playback == null:
		return
	var frames := _ambience_playback.get_frames_available()
	if frames <= 0:
		return

	var flood_boost := clampf(GameState.flood_meter, 0.0, 1.0) * 0.09
	var calm_scale := 0.72 if GameState.calm_mode else 1.0
	var base_gain := (0.10 + flood_boost) * calm_scale

	for _i in range(frames):
		var white := _rng.randf_range(-1.0, 1.0)
		# Gentle pink-ish brook filter (soft water murmur).
		_b0 = 0.997 * _b0 + white * 0.029
		_b1 = 0.985 * _b1 + white * 0.032
		_b2 = 0.950 * _b2 + white * 0.048
		_lfo_phase += 0.35 / _sample_rate
		var lfo := 0.80 + 0.20 * sin(_lfo_phase * TAU)
		var sample := clampf((_b0 + _b1 + _b2) * base_gain * lfo, -0.45, 0.45)
		_ambience_playback.push_frame(Vector2(sample, sample))


func _fill_sfx() -> void:
	if _sfx_playback == null:
		return
	var frames := _sfx_playback.get_frames_available()
	if frames <= 0:
		return

	var dt := 1.0 / _sample_rate
	for _i in range(frames):
		var mix := 0.0
		var write_idx := 0
		for v_idx in range(_voices.size()):
			var voice: Dictionary = _voices[v_idx]
			var t := float(voice["time"]) + dt
			voice["time"] = t
			var dur := float(voice["dur"])
			if t < 0.0:
				_voices[write_idx] = voice
				write_idx += 1
				continue
			if t >= dur:
				continue
			var env := sin((t / dur) * PI) * exp(-t * 3.8)
			var freq := float(voice["freq"]) + float(voice["sweep"]) * (t / dur)
			mix += sin(t * freq * TAU) * float(voice["amp"]) * env
			_voices[write_idx] = voice
			write_idx += 1
		if write_idx < _voices.size():
			_voices.resize(write_idx)
		var s := clampf(mix, -0.6, 0.6)
		_sfx_playback.push_frame(Vector2(s, s))
