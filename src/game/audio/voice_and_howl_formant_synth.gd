class_name VoiceAndHowlFormantSynth
extends Node
## Формантный синтезатор рычания волков и шёпота драугров на базе AudioStreamGenerator.
## Использует глоттальный пилообразный источник и 3 параллельных формантных фильтра (F1, F2, F3).

const MIX_RATE_HZ: float = 44100.0
const SCRATCH_SIZE: int = 512

var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null
var _scratch: PackedVector2Array = PackedVector2Array()

var _active: bool = false
var _age: float = 0.0
var _duration: float = 1.1
var _base_pitch_hz: float = 95.0
var _f1_hz: float = 420.0
var _f2_hz: float = 1150.0
var _f3_hz: float = 2400.0
var _phase: float = 0.0
var _bp1_a: float = 0.0
var _bp1_b: float = 0.0
var _bp2_a: float = 0.0
var _bp2_b: float = 0.0
var _rng_state: int = 0x336699CC

func _ready() -> void:
	_scratch.resize(SCRATCH_SIZE)
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE_HZ
	gen.buffer_length = 0.08
	_player = AudioStreamPlayer.new()
	_player.name = "CreatureFormantPlayer"
	_player.stream = gen
	_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

func _process(_delta: float) -> void:
	if _playback == null:
		return
	var avail: int = mini(_playback.get_frames_available(), SCRATCH_SIZE)
	if avail <= 0:
		return
	_render_block(avail)
	_playback.push_buffer(_scratch.slice(0, avail))

func trigger_wolf_howl(pitch_hz: float = 190.0, duration_sec: float = 1.4) -> void:
	_active = true
	_age = 0.0
	_duration = clampf(duration_sec, 0.3, 3.0)
	_base_pitch_hz = clampf(pitch_hz, 80.0, 420.0)
	_f1_hz = 480.0
	_f2_hz = 1050.0
	_f3_hz = 2200.0

func trigger_draugr_growl(pitch_hz: float = 72.0, duration_sec: float = 0.95) -> void:
	_active = true
	_age = 0.0
	_duration = clampf(duration_sec, 0.25, 2.5)
	_base_pitch_hz = clampf(pitch_hz, 45.0, 180.0)
	_f1_hz = 310.0
	_f2_hz = 780.0
	_f3_hz = 1850.0

func render_offline_preview(frame_count: int) -> PackedVector2Array:
	var n: int = clampi(frame_count, 1, SCRATCH_SIZE)
	_render_block(n)
	return _scratch.slice(0, n)

func _render_block(frame_count: int) -> void:
	var dt: float = 1.0 / MIX_RATE_HZ
	for i in range(frame_count):
		if not _active or _age >= _duration:
			_active = false
			_scratch[i] = Vector2.ZERO
			continue

		var t: float = _age / maxf(0.01, _duration)
		var env: float = sin(t * PI)
		var pitch_curve: float = _base_pitch_hz * (1.0 + 0.22 * sin(t * PI))
		_phase += TAU * pitch_curve * dt
		if _phase > TAU:
			_phase -= TAU

		var saw: float = (_phase / PI) - 1.0
		var breath: float = _next_noise() * 0.28
		var exc: float = saw * 0.72 + breath

		var c1: float = clampf(2.0 * sin(PI * _f1_hz / MIX_RATE_HZ), 0.02, 0.75)
		_bp1_a += c1 * (exc - _bp1_a - 0.25 * _bp1_b)
		_bp1_b += c1 * _bp1_a

		var c2: float = clampf(2.0 * sin(PI * _f2_hz / MIX_RATE_HZ), 0.02, 0.85)
		_bp2_a += c2 * (exc - _bp2_a - 0.30 * _bp2_b)
		_bp2_b += c2 * _bp2_a

		var sample: float = tanh((_bp1_b * 0.65 + _bp2_b * 0.35) * env * 1.4)
		_scratch[i] = Vector2(sample, sample)
		_age += dt

func _next_noise() -> float:
	_rng_state = (_rng_state * 1664525 + 1013904223) & 0x7FFFFFFF
	return (float(_rng_state) / float(0x7FFFFFFF)) * 2.0 - 1.0
