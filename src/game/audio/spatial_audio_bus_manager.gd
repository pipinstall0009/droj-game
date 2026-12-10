class_name SpatialAudioBusManager
extends Node
## Менеджер аудио-шин Godot AudioServer (SFX, Ambience, Music, CavernReverb)
## с акустическим фильтром помещений, динамической реверберацией и пулом 3D-излучателей.

const BUS_MASTER: String = "Master"
const BUS_SFX: String = "SFX"
const BUS_AMBIENCE: String = "Ambience"
const BUS_MUSIC: String = "Music"
const BUS_CAVERN_REVERB: String = "CavernReverb"
const POOL_3D_SIZE: int = 16

var _cavern_reverb: AudioEffectReverb = null
var _ambience_lowpass: AudioEffectLowPassFilter = null
var _master_lowpass: AudioEffectLowPassFilter = null
var _master_limiter: AudioEffectCompressor = null

var _player_pool: Array[AudioStreamPlayer3D] = []
var _pool_cursor: int = 0

var _target_indoor: float = 0.0
var _current_indoor: float = 0.0
var _target_blizzard: float = 0.2
var _current_blizzard: float = 0.2
var _player_hp_ratio: float = 1.0
var _combat_duck_timer: float = 0.0

func _ready() -> void:
	_ensure_bus(BUS_SFX, BUS_MASTER)
	_ensure_bus(BUS_AMBIENCE, BUS_MASTER)
	_ensure_bus(BUS_MUSIC, BUS_MASTER)
	_ensure_bus(BUS_CAVERN_REVERB, BUS_MASTER)

	_attach_master_effects()
	_attach_ambience_effects()
	_attach_reverb_effects()
	_init_3d_pool()

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	_current_indoor = lerpf(_current_indoor, _target_indoor, clampf(dt * 3.5, 0.0, 1.0))
	_current_blizzard = lerpf(_current_blizzard, _target_blizzard, clampf(dt * 2.0, 0.0, 1.0))
	_combat_duck_timer = maxf(0.0, _combat_duck_timer - dt)

	var mix: Dictionary = AudioMixCore.compute_acoustic_filter(
		_current_indoor, _current_blizzard, _player_hp_ratio
	)

	if _ambience_lowpass != null:
		_ambience_lowpass.cutoff_hz = float(mix["ambience_cutoff_hz"])
	if _master_lowpass != null:
		_master_lowpass.cutoff_hz = float(mix["master_cutoff_hz"])
	if _cavern_reverb != null:
		_cavern_reverb.wet = float(mix["reverb_wet"])
		_cavern_reverb.room_size = float(mix["reverb_room_size"])

	var music_idx: int = AudioServer.get_bus_index(BUS_MUSIC)
	if music_idx >= 0:
		var duck_db: float = -4.2 if _combat_duck_timer > 0.0 else 0.0
		var curr_db: float = AudioServer.get_bus_volume_db(music_idx)
		AudioServer.set_bus_volume_db(music_idx, lerpf(curr_db, duck_db, clampf(dt * 6.0, 0.0, 1.0)))

func set_acoustic_state(indoor_blend: float, blizzard_intensity: float, player_hp_ratio: float) -> void:
	_target_indoor = clampf(indoor_blend, 0.0, 1.0)
	_target_blizzard = clampf(blizzard_intensity, 0.0, 1.0)
	_player_hp_ratio = clampf(player_hp_ratio, 0.0, 1.0)

func trigger_combat_duck(duration_sec: float = 0.65) -> void:
	_combat_duck_timer = maxf(_combat_duck_timer, clampf(duration_sec, 0.1, 3.0))

func set_bus_linear_volume(bus_name: String, linear_01: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var db: float = AudioMixCore.linear_to_db_safe(clampf(linear_01, 0.0, 1.5))
	AudioServer.set_bus_volume_db(idx, db)

func play_spatial_stream(
	stream: AudioStream,
	world_pos: Vector3,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0,
	use_cavern_bus: bool = false
) -> void:
	if stream == null or _player_pool.is_empty():
		return
	var player: AudioStreamPlayer3D = _player_pool[_pool_cursor]
	_pool_cursor = (_pool_cursor + 1) % POOL_3D_SIZE
	player.global_position = world_pos
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.5, 2.0)
	player.bus = BUS_CAVERN_REVERB if use_cavern_bus else BUS_SFX
	player.play()

func get_pool_size() -> int:
	return _player_pool.size()

func _ensure_bus(bus_name: String, send_to: String) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, send_to)

func _attach_master_effects() -> void:
	var idx: int = AudioServer.get_bus_index(BUS_MASTER)
	if idx < 0:
		return
	if AudioServer.get_bus_effect_count(idx) == 0:
		_master_lowpass = AudioEffectLowPassFilter.new()
		_master_lowpass.cutoff_hz = 20000.0
		_master_limiter = AudioEffectCompressor.new()
		_master_limiter.threshold = -3.0
		_master_limiter.ratio = 8.0
		AudioServer.add_bus_effect(idx, _master_lowpass)
		AudioServer.add_bus_effect(idx, _master_limiter)

func _attach_ambience_effects() -> void:
	var idx: int = AudioServer.get_bus_index(BUS_AMBIENCE)
	if idx < 0:
		return
	if AudioServer.get_bus_effect_count(idx) == 0:
		_ambience_lowpass = AudioEffectLowPassFilter.new()
		_ambience_lowpass.cutoff_hz = 16000.0
		_ambience_lowpass.resonance = 0.65
		AudioServer.add_bus_effect(idx, _ambience_lowpass)

func _attach_reverb_effects() -> void:
	var idx: int = AudioServer.get_bus_index(BUS_CAVERN_REVERB)
	if idx < 0:
		return
	if AudioServer.get_bus_effect_count(idx) == 0:
		_cavern_reverb = AudioEffectReverb.new()
		_cavern_reverb.room_size = 0.72
		_cavern_reverb.damping = 0.42
		_cavern_reverb.spread = 0.85
		_cavern_reverb.wet = 0.22
		AudioServer.add_bus_effect(idx, _cavern_reverb)

func _init_3d_pool() -> void:
	for i in range(POOL_3D_SIZE):
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.name = "SpatialPool_%d" % i
		p.max_distance = 45.0
		p.unit_size = 3.5
		p.bus = BUS_SFX
		add_child(p)
		_player_pool.append(p)
