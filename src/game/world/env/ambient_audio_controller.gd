class_name AmbientAudioController
extends Node
## Процедурный DSP-синтезатор атмосферного звука (арктический ветер + треск костра) через AudioStreamGenerator.

const MIX_RATE: float = 22050.0
const BUFFER_LENGTH_SEC: float = 0.25

var _player: AudioStreamPlayer = null
var _generator: AudioStreamGenerator = null
var _playback: AudioStreamGeneratorPlayback = null

var _wind_intensity: float = 0.25
var _fire_proximity: float = 0.0
var _lp_state: float = 0.0
var _bp_state: float = 0.0
var _gust_phase: float = 0.0
var _crackle_cooldown: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 404991
	_generator = AudioStreamGenerator.new()
	_generator.mix_rate = MIX_RATE
	_generator.buffer_length = BUFFER_LENGTH_SEC

	_player = AudioStreamPlayer.new()
	_player.stream = _generator
	_player.volume_db = -14.0
	_player.bus = &"Master"
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func set_environment_state(wind_intensity: float, near_fire_factor: float) -> void:
	_wind_intensity = clampf(wind_intensity, 0.0, 1.0)
	_fire_proximity = clampf(near_fire_factor, 0.0, 1.0)


func _process(delta: float) -> void:
	if _playback == null:
		return
	var frames_available: int = _playback.get_frames_available()
	if frames_available <= 0:
		return

	_gust_phase += delta * (0.45 + _wind_intensity * 0.9)
	var gust_mod: float = 0.65 + 0.35 * sin(_gust_phase)
	var wind_gain: float = lerpf(0.04, 0.22, _wind_intensity) * gust_mod
	var cutoff: float = lerpf(0.035, 0.14, _wind_intensity * gust_mod)

	var batch: int = mini(frames_available, 1024)
	for _i: int in range(batch):
		var white: float = _rng.randf_range(-1.0, 1.0)
		_lp_state = lerpf(_lp_state, white, cutoff)
		var wind_sample: float = _lp_state * wind_gain

		var fire_sample: float = 0.0
		if _fire_proximity > 0.01:
			_bp_state = lerpf(_bp_state, white * 0.35, 0.25)
			var crackle: float = 0.0
			_crackle_cooldown -= 1.0 / MIX_RATE
			if _crackle_cooldown <= 0.0:
				_crackle_cooldown = _rng.randf_range(0.06, 0.38)
				crackle = _rng.randf_range(0.18, 0.55) * _fire_proximity
			fire_sample = (_bp_state * 0.18 + crackle) * _fire_proximity

		var out_val: float = clampf(wind_sample + fire_sample, -0.75, 0.75)
		_playback.push_frame(Vector2(out_val, out_val))
