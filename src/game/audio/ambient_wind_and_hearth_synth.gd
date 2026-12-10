class_name AmbientWindAndHearthSynth
extends Node
## Процедурный генератор атмосферного звука: скандинавская метель (полосовой розовый шум
## со свистящим резонансом), потрескивание костра и капли в ледяной пещере.

const MIX_RATE_HZ: float = 44100.0
const SCRATCH_FRAMES: int = 512

var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null
var _pcm_scratch: PackedVector2Array = PackedVector2Array()

var _blizzard_intensity: float = 0.35
var _hearth_proximity: float = 0.0
var _cavern_drip_rate: float = 0.0

var _rng_state: int = 0x7A3B91C5
var _pink_b0: float = 0.0
var _pink_b1: float = 0.0
var _pink_b2: float = 0.0
var _wind_bp_a: float = 0.0
var _wind_bp_b: float = 0.0
var _lfo_phase: float = 0.0
var _crackle_env: float = 0.0
var _drip_env: float = 0.0
var _drip_phase: float = 0.0

func _ready() -> void:
	_pcm_scratch.resize(SCRATCH_FRAMES)
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE_HZ
	gen.buffer_length = 0.10

	_player = AudioStreamPlayer.new()
	_player.name = "AmbientWindHearthPlayer"
	_player.stream = gen
	_player.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "Master"
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

func _process(_delta: float) -> void:
	if _playback == null:
		return
	var avail: int = mini(_playback.get_frames_available(), SCRATCH_FRAMES)
	if avail <= 0:
		return
	_render_ambience(avail)
	_playback.push_buffer(_pcm_scratch.slice(0, avail))

func set_environment_levels(blizzard_01: float, hearth_01: float, cavern_drip_01: float) -> void:
	_blizzard_intensity = clampf(blizzard_01, 0.0, 1.0)
	_hearth_proximity = clampf(hearth_01, 0.0, 1.0)
	_cavern_drip_rate = clampf(cavern_drip_01, 0.0, 1.0)

func render_offline_block(frame_count: int) -> PackedVector2Array:
	var n: int = clampi(frame_count, 1, SCRATCH_FRAMES)
	_render_ambience(n)
	return _pcm_scratch.slice(0, n)

func _render_ambience(frame_count: int) -> void:
	var dt: float = 1.0 / MIX_RATE_HZ
	for i in range(frame_count):
		var white: float = _next_white()
		_pink_b0 = 0.99765 * _pink_b0 + white * 0.0990460
		_pink_b1 = 0.96300 * _pink_b1 + white * 0.2965164
		_pink_b2 = 0.57000 * _pink_b2 + white * 1.0526913
		var pink: float = (_pink_b0 + _pink_b1 + _pink_b2 + white * 0.1848) * 0.18

		_lfo_phase += TAU * (0.12 + _blizzard_intensity * 0.25) * dt
		if _lfo_phase > TAU:
			_lfo_phase -= TAU
		var howl_hz: float = 240.0 + (sin(_lfo_phase) * 0.5 + 0.5) * (320.0 + _blizzard_intensity * 540.0)
		var f_cut: float = clampf(2.0 * sin(PI * howl_hz / MIX_RATE_HZ), 0.01, 0.65)
		_wind_bp_a += f_cut * (pink - _wind_bp_a - 0.18 * _wind_bp_b)
		_wind_bp_b += f_cut * _wind_bp_a
		var wind: float = (_wind_bp_b * 1.35 + pink * 0.35) * (0.15 + _blizzard_intensity * 0.75)

		if _hearth_proximity > 0.02 and white > 0.985:
			_crackle_env = maxf(_crackle_env, 0.65 * _hearth_proximity)
		var fire: float = (pink * 0.45 * _hearth_proximity) + (white * _crackle_env * 0.35)
		_crackle_env *= exp(-38.0 * dt)

		if _cavern_drip_rate > 0.02 and white < -0.994:
			_drip_env = 0.45 * _cavern_drip_rate
			_drip_phase = 0.0
		_drip_phase += TAU * (1150.0 + (1.0 - _drip_env) * 280.0) * dt
		var drip: float = sin(_drip_phase) * _drip_env * 0.35
		_drip_env *= exp(-16.0 * dt)

		var l: float = tanh(wind + fire * 0.9 + drip * 0.7)
		var r: float = tanh(wind * 0.92 + fire * 1.05 + drip * 0.95)
		_pcm_scratch[i] = Vector2(l, r)

func _next_white() -> float:
	_rng_state = (_rng_state * 1664525 + 1013904223) & 0x7FFFFFFF
	return (float(_rng_state) / float(0x7FFFFFFF)) * 2.0 - 1.0
