extends Node
## Сервис 3D-аудио, пула проигрывателей и процедурного PCM-синтезатора эффектов (Autoload: AudioService).

const POOL_SIZE: int = 8
const SAMPLE_RATE: int = 22050

var _players_3d: Array[AudioStreamPlayer3D] = []
var _ui_player: AudioStreamPlayer = null
var _next_idx: int = 0
var _synth_cache: Dictionary[StringName, AudioStreamWAV] = {}


func _ready() -> void:
	for i: int in range(POOL_SIZE):
		var player := AudioStreamPlayer3D.new()
		player.name = "SpatialVoice_%d" % i
		player.max_distance = 36.0
		add_child(player)
		_players_3d.append(player)

	_ui_player = AudioStreamPlayer.new()
	_ui_player.name = "UiSynthVoice"
	add_child(_ui_player)
	_build_synth_bank()


## Воспроизводит 3D-звук из файла или процедурного синтезатора.
func play_3d(stream_path: String, world_pos: Vector3, pitch_jitter: float = 0.05, rng: RandomNumberGenerator = null) -> void:
	var stream: AudioStream = null
	if not stream_path.is_empty() and ResourceLoader.exists(stream_path):
		var res: Resource = ResourceLoader.load(stream_path)
		if res is AudioStream:
			stream = res as AudioStream
	if stream == null:
		stream = _synth_cache.get(&"hit", null)
	if stream == null:
		return

	var voice: AudioStreamPlayer3D = _players_3d[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	voice.global_position = world_pos
	voice.stream = stream
	voice.volume_db = linear_to_db(maxf(SettingsService.master_volume, 0.001))
	voice.pitch_scale = 1.0 + (rng.randf_range(-pitch_jitter, pitch_jitter) if rng != null else 0.0)
	voice.play()


## Воспроизводит синтезированный эффект по ключу (&"slash", &"frost", &"hit", &"ui_click", &"craft").
func play_synth(cue_id: StringName, world_pos: Vector3 = Vector3.ZERO, spatial: bool = false) -> void:
	var stream: AudioStreamWAV = _synth_cache.get(cue_id, null)
	if stream == null:
		return
	var vol_db: float = linear_to_db(maxf(SettingsService.master_volume, 0.001))
	if spatial:
		var voice: AudioStreamPlayer3D = _players_3d[_next_idx]
		_next_idx = (_next_idx + 1) % POOL_SIZE
		voice.global_position = world_pos
		voice.stream = stream
		voice.volume_db = vol_db
		voice.pitch_scale = 1.0
		voice.play()
	elif _ui_player != null:
		_ui_player.stream = stream
		_ui_player.volume_db = vol_db
		_ui_player.play()


func _build_synth_bank() -> void:
	_synth_cache[&"ui_click"] = _synthesize_tone(660.0, 440.0, 0.06, 0.25, false)
	_synth_cache[&"slash"] = _synthesize_tone(320.0, 110.0, 0.12, 0.35, true)
	_synth_cache[&"hit"] = _synthesize_tone(180.0, 65.0, 0.14, 0.45, true)
	_synth_cache[&"frost"] = _synthesize_tone(920.0, 1480.0, 0.24, 0.30, true)
	_synth_cache[&"craft"] = _synthesize_tone(520.0, 780.0, 0.18, 0.32, false)


static func _synthesize_tone(
	freq_start: float,
	freq_end: float,
	duration_sec: float,
	amplitude: float,
	add_noise: bool
) -> AudioStreamWAV:
	var sample_count: int = maxi(int(duration_sec * float(SAMPLE_RATE)), 64)
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var phase: float = 0.0
	var noise_state: int = 1337
	for i: int in range(sample_count):
		var t: float = float(i) / float(sample_count)
		var env: float = (1.0 - t) * (1.0 - t)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += (TAU * freq) / float(SAMPLE_RATE)
		var sample_f: float = sin(phase) * env * amplitude
		if add_noise:
			noise_state = (noise_state * 1103515245 + 12345) & 0x7fffffff
			var n: float = (float(noise_state % 2000) / 1000.0) - 1.0
			sample_f += n * 0.22 * env * amplitude
		var pcm: int = clampi(int(sample_f * 32767.0), -32767, 32767)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
