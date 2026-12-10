class_name ProceduralFoleyPlayer
extends Node
## Процедурный PCM-синтезатор фоли-эффектов на базе AudioStreamGenerator.
## Генерирует хруст снега, стальное парирование, тетиву Карплуса-Стронга и рунические аккорды
## без внешних аудиофайлов и без аллокаций в основном цикле.

enum FoleyType {
	SNOW_STEP = 0,
	STONE_STEP = 1,
	PARRY_CLANG = 2,
	BLADE_WHOOSH = 3,
	BOW_TWANG = 4,
	UI_RUNE_CHIME = 5,
}

const MAX_VOICES: int = 8
const MIX_RATE_HZ: float = 44100.0
const KS_STRIDE: int = 256

var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null

var _v_active: PackedByteArray = PackedByteArray()
var _v_type: PackedInt32Array = PackedInt32Array()
var _v_age: PackedFloat32Array = PackedFloat32Array()
var _v_dur: PackedFloat32Array = PackedFloat32Array()
var _v_gain: PackedFloat32Array = PackedFloat32Array()
var _v_pan: PackedFloat32Array = PackedFloat32Array()
var _v_freq: PackedFloat32Array = PackedFloat32Array()
var _v_phase_a: PackedFloat32Array = PackedFloat32Array()
var _v_phase_b: PackedFloat32Array = PackedFloat32Array()
var _v_filt_a: PackedFloat32Array = PackedFloat32Array()
var _v_filt_b: PackedFloat32Array = PackedFloat32Array()
var _v_rng: PackedInt32Array = PackedInt32Array()
var _ks_buf: PackedFloat32Array = PackedFloat32Array()
var _ks_len: PackedInt32Array = PackedInt32Array()
var _ks_idx: PackedInt32Array = PackedInt32Array()
var _pcm_scratch: PackedVector2Array = PackedVector2Array()

func _ready() -> void:
	_allocate_voice_arrays()
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE_HZ
	gen.buffer_length = 0.08

	_player = AudioStreamPlayer.new()
	_player.name = "ProceduralFoleyStreamPlayer"
	_player.stream = gen
	_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

func _process(_delta: float) -> void:
	if _playback == null:
		return
	var avail: int = mini(_playback.get_frames_available(), 512)
	if avail <= 0:
		return
	_render_frames(avail)
	_playback.push_buffer(_pcm_scratch.slice(0, avail))

func trigger_foley(
	foley_type: int,
	intensity: float = 0.85,
	pan: float = 0.0,
	pitch_scale: float = 1.0,
	seed_val: int = 1337
) -> void:
	var slot: int = _allocate_slot()
	_v_active[slot] = 1
	_v_type[slot] = clampi(foley_type, 0, 5)
	_v_age[slot] = 0.0
	_v_gain[slot] = clampf(intensity, 0.05, 1.4)
	_v_pan[slot] = clampf(pan, -1.0, 1.0)
	_v_phase_a[slot] = 0.0
	_v_phase_b[slot] = 0.0
	_v_filt_a[slot] = 0.0
	_v_filt_b[slot] = 0.0
	_v_rng[slot] = 0x13579BDF if seed_val == 0 else (seed_val & 0x7FFFFFFF)

	var p: float = clampf(pitch_scale, 0.5, 2.0)
	match _v_type[slot]:
		FoleyType.SNOW_STEP:
			_v_dur[slot] = 0.24
			_v_freq[slot] = 1120.0 * p
		FoleyType.STONE_STEP:
			_v_dur[slot] = 0.14
			_v_freq[slot] = 280.0 * p
		FoleyType.PARRY_CLANG:
			_v_dur[slot] = 0.72
			_v_freq[slot] = 760.0 * p
		FoleyType.BLADE_WHOOSH:
			_v_dur[slot] = 0.22
			_v_freq[slot] = 540.0 * p
		FoleyType.BOW_TWANG:
			_v_dur[slot] = 0.55
			_v_freq[slot] = 196.0 * p
			var d_len: int = clampi(int(MIX_RATE_HZ / maxf(80.0, _v_freq[slot])), 16, KS_STRIDE - 1)
			_ks_len[slot] = d_len
			_ks_idx[slot] = 0
			var base_off: int = slot * KS_STRIDE
			for i in range(d_len):
				_ks_buf[base_off + i] = _next_noise(slot) * 0.85
		FoleyType.UI_RUNE_CHIME:
			_v_dur[slot] = 0.45
			_v_freq[slot] = 528.0 * p

func get_active_voice_count() -> int:
	var count: int = 0
	for i in range(MAX_VOICES):
		if _v_active[i] == 1:
			count += 1
	return count

func render_offline_preview(frame_count: int) -> PackedVector2Array:
	var n: int = clampi(frame_count, 1, 512)
	_render_frames(n)
	return _pcm_scratch.slice(0, n)

func _render_frames(frame_count: int) -> void:
	var dt: float = 1.0 / MIX_RATE_HZ
	for f in range(frame_count):
		var mix_l: float = 0.0
		var mix_r: float = 0.0
		for i in range(MAX_VOICES):
			if _v_active[i] == 0:
				continue
			var mono: float = _sample_voice(i, dt)
			var angle: float = (_v_pan[i] + 1.0) * 0.25 * PI
			mix_l += mono * cos(angle)
			mix_r += mono * sin(angle)
		_pcm_scratch[f] = Vector2(tanh(mix_l), tanh(mix_r))

func _sample_voice(slot: int, dt: float) -> float:
	var age: float = _v_age[slot]
	var dur: float = _v_dur[slot]
	if age >= dur:
		_v_active[slot] = 0
		return 0.0

	var t: float = clampf(age / maxf(0.001, dur), 0.0, 1.0)
	var out: float = 0.0

	match _v_type[slot]:
		FoleyType.SNOW_STEP:
			var env: float = sin(t * PI) * exp(-t * 3.5)
			var noise: float = _next_noise(slot)
			var cut: float = clampf(2.0 * sin(PI * _v_freq[slot] / MIX_RATE_HZ), 0.02, 0.75)
			var fa: float = _v_filt_a[slot]
			var fb: float = _v_filt_b[slot]
			fa += cut * (noise - fa - 0.35 * fb)
			fb += cut * fa
			_v_filt_a[slot] = fa
			_v_filt_b[slot] = fb
			out = fb * env * 0.85
		FoleyType.STONE_STEP:
			var env: float = exp(-t * 14.0)
			_v_phase_a[slot] += TAU * _v_freq[slot] * (1.0 - t * 0.35) * dt
			out = sin(_v_phase_a[slot]) * env * 0.85
		FoleyType.PARRY_CLANG:
			var env1: float = exp(-t * 5.2)
			var env2: float = exp(-t * 9.8)
			_v_phase_a[slot] += TAU * _v_freq[slot] * dt
			_v_phase_b[slot] += TAU * (_v_freq[slot] * 2.756) * dt
			var fm: float = sin(_v_phase_b[slot]) * 1.6 * env2
			out = sin(_v_phase_a[slot] + fm) * 0.55 * env1 + sin(_v_phase_b[slot]) * 0.25 * env2
		FoleyType.BLADE_WHOOSH:
			var env: float = sin(t * PI)
			var sweep: float = _v_freq[slot] * (0.4 + 1.4 * sin(t * PI))
			var cut: float = clampf(2.0 * sin(PI * sweep / MIX_RATE_HZ), 0.02, 0.85)
			var noise: float = _next_noise(slot)
			var fa: float = _v_filt_a[slot]
			var fb: float = _v_filt_b[slot]
			fa += cut * (noise - fa - 0.22 * fb)
			fb += cut * fa
			_v_filt_a[slot] = fa
			_v_filt_b[slot] = fb
			out = fb * env
		FoleyType.BOW_TWANG:
			var base_off: int = slot * KS_STRIDE
			var cur_idx: int = _ks_idx[slot]
			var next_idx: int = (cur_idx + 1) % maxi(1, _ks_len[slot])
			var avg: float = 0.992 * 0.5 * (_ks_buf[base_off + cur_idx] + _ks_buf[base_off + next_idx])
			_ks_buf[base_off + cur_idx] = avg
			_ks_idx[slot] = next_idx
			out = avg * (1.0 - t * 0.3)
		FoleyType.UI_RUNE_CHIME:
			var env: float = exp(-t * 5.0) * minf(1.0, t * 20.0)
			_v_phase_a[slot] += TAU * _v_freq[slot] * dt
			_v_phase_b[slot] += TAU * (_v_freq[slot] * 1.5) * dt
			out = (sin(_v_phase_a[slot]) * 0.65 + sin(_v_phase_b[slot]) * 0.35) * env

	_v_age[slot] = age + dt
	return clampf(out * _v_gain[slot], -1.0, 1.0)

func _allocate_slot() -> int:
	var oldest: int = 0
	var max_age: float = -1.0
	for i in range(MAX_VOICES):
		if _v_active[i] == 0:
			return i
		if _v_age[i] > max_age:
			max_age = _v_age[i]
			oldest = i
	return oldest

func _allocate_voice_arrays() -> void:
	_v_active.resize(MAX_VOICES)
	_v_type.resize(MAX_VOICES)
	_v_age.resize(MAX_VOICES)
	_v_dur.resize(MAX_VOICES)
	_v_gain.resize(MAX_VOICES)
	_v_pan.resize(MAX_VOICES)
	_v_freq.resize(MAX_VOICES)
	_v_phase_a.resize(MAX_VOICES)
	_v_phase_b.resize(MAX_VOICES)
	_v_filt_a.resize(MAX_VOICES)
	_v_filt_b.resize(MAX_VOICES)
	_v_rng.resize(MAX_VOICES)
	_ks_buf.resize(MAX_VOICES * KS_STRIDE)
	_ks_len.resize(MAX_VOICES)
	_ks_idx.resize(MAX_VOICES)
	_pcm_scratch.resize(512)

func _next_noise(slot: int) -> float:
	var s: int = _v_rng[slot]
	s = (s * 1664525 + 1013904223) & 0x7FFFFFFF
	_v_rng[slot] = s
	return (float(s) / float(0x7FFFFFFF)) * 2.0 - 1.0
