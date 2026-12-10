class_name AdaptiveMusicDirector
extends Node
## Адаптивный многослойный музыкальный директор: плавно сводит 5 стемов
## (дрон, тагельхарпа, боевые барабаны, хор/духовые, ледяные колокольчики)
## в зависимости от состояния боя, метели и укрытия.

var _current_state: int = AudioMixCore.MusicState.EXPLORATION
var _blizzard_intensity: float = 0.2
var _combat_tension: float = 0.0
var _indoor_shelter: float = 0.0

var _target_weights: Dictionary = {
	"drone": 0.65,
	"tagelharpa": 0.35,
	"war_drums": 0.0,
	"brass_choir": 0.05,
	"wind_chimes": 0.25,
}
var _current_weights: Dictionary = {
	"drone": 0.65,
	"tagelharpa": 0.35,
	"war_drums": 0.0,
	"brass_choir": 0.05,
	"wind_chimes": 0.25,
}
var _stem_players: Dictionary = {}

func _ready() -> void:
	var stem_names: Array[String] = ["drone", "tagelharpa", "war_drums", "brass_choir", "wind_chimes"]
	var music_bus: String = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	for stem in stem_names:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "Stem_%s" % stem
		p.bus = music_bus
		p.volume_db = -80.0
		add_child(p)
		_stem_players[stem] = p

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	var rate: float = clampf(dt * 2.4, 0.0, 1.0)
	for stem_key in _current_weights.keys():
		var cur: float = float(_current_weights[stem_key])
		var tgt: float = float(_target_weights.get(stem_key, 0.0))
		var next_w: float = lerpf(cur, tgt, rate)
		_current_weights[stem_key] = next_w

		if _stem_players.has(stem_key):
			var player: AudioStreamPlayer = _stem_players[stem_key] as AudioStreamPlayer
			if player != null:
				player.volume_db = AudioMixCore.linear_to_db_safe(next_w)

func set_music_context(
	music_state: int,
	blizzard_intensity: float,
	combat_tension: float,
	indoor_shelter: float
) -> void:
	_current_state = music_state
	_blizzard_intensity = clampf(blizzard_intensity, 0.0, 1.0)
	_combat_tension = clampf(combat_tension, 0.0, 1.0)
	_indoor_shelter = clampf(indoor_shelter, 0.0, 1.0)
	_target_weights = AudioMixCore.compute_stem_weights(
		_current_state, _blizzard_intensity, _combat_tension, _indoor_shelter
	)

func get_current_weights() -> Dictionary:
	return _current_weights.duplicate()

func get_target_weights() -> Dictionary:
	return _target_weights.duplicate()
