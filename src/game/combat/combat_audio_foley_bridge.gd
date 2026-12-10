class_name CombatAudioFoleyBridge
extends Node

## Мост боевого аудио и фоли-синтеза:
## - Вариативный питч-шифтинг лязга клинков (идеальное парирование vs обычный блок)
## - Звук свиста клинка при замахе, глухой удар по броне/плоти и звон слома стойки
## - Пул AudioStreamPlayer3D без аллокаций в бою

@export var player_pool_size: int = 12
@export var min_pitch_scale: float = 0.92
@export var max_pitch_scale: float = 1.12

var _pool: Array[AudioStreamPlayer3D] = []
var _cursor: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _streams: Dictionary[StringName, AudioStream] = {}


func _ready() -> void:
	_rng.seed = 0xF01E7202
	for i: int in range(player_pool_size):
		var player := AudioStreamPlayer3D.new()
		player.max_distance = 36.0
		player.unit_size = 3.5
		add_child(player)
		_pool.append(player)


func _exit_tree() -> void:
	for p: AudioStreamPlayer3D in _pool:
		if is_instance_valid(p):
			p.queue_free()
	_pool.clear()


func register_stream(cue_id: StringName, stream: AudioStream) -> void:
	if stream != null:
		_streams[cue_id] = stream


func play_combat_cue(cue_id: StringName, world_pos: Vector3, volume_db: float = 0.0, pitch_bias: float = 1.0) -> void:
	if _pool.is_empty():
		return
	var player: AudioStreamPlayer3D = _pool[_cursor]
	_cursor = (_cursor + 1) % _pool.size()
	if not is_instance_valid(player):
		return

	player.global_position = world_pos
	player.volume_db = volume_db
	player.pitch_scale = clampf(_rng.randf_range(min_pitch_scale, max_pitch_scale) * pitch_bias, 0.5, 2.0)
	var stream: AudioStream = _streams.get(cue_id)
	if stream != null:
		player.stream = stream
		player.play()
