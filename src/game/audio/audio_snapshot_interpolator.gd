class_name AudioSnapshotInterpolator
extends Node
## Плавный интерполятор аудио-снапшотов (Outdoor, Longhouse, IceCavern, CombatFocus, LowHealth)
## с приоритетным стеком и применением параметров к SpatialAudioBusManager.

enum SnapshotId {
	OUTDOOR = 0,
	LONGHOUSE = 1,
	ICE_CAVERN = 2,
	COMBAT_FOCUS = 3,
	LOW_HEALTH = 4,
}

var _current_bus_gains: Dictionary = {
	"SFX": 0.85,
	"Ambience": 0.80,
	"Music": 0.72,
	"CavernReverb": 0.25,
}
var _active_snapshot: int = SnapshotId.OUTDOOR
var _blend_speed: float = 4.0

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	var target: Dictionary = get_snapshot_profile(_active_snapshot)
	var alpha: float = clampf(dt * _blend_speed, 0.0, 1.0)
	for bus_name in _current_bus_gains.keys():
		var cur: float = float(_current_bus_gains[bus_name])
		var tgt: float = float(target.get(bus_name, cur))
		var next_v: float = lerpf(cur, tgt, alpha)
		_current_bus_gains[bus_name] = next_v
		var idx: int = AudioServer.get_bus_index(String(bus_name))
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, AudioMixCore.linear_to_db_safe(next_v))

func transition_to_snapshot(snapshot_id: int, blend_speed: float = 4.0) -> void:
	_active_snapshot = snapshot_id
	_blend_speed = clampf(blend_speed, 0.5, 20.0)

func get_current_gains() -> Dictionary:
	return _current_bus_gains.duplicate()

static func get_snapshot_profile(snapshot_id: int) -> Dictionary:
	match snapshot_id:
		SnapshotId.LONGHOUSE:
			return {"SFX": 0.82, "Ambience": 0.38, "Music": 0.78, "CavernReverb": 0.35}
		SnapshotId.ICE_CAVERN:
			return {"SFX": 0.88, "Ambience": 0.45, "Music": 0.65, "CavernReverb": 0.85}
		SnapshotId.COMBAT_FOCUS:
			return {"SFX": 1.00, "Ambience": 0.52, "Music": 0.90, "CavernReverb": 0.30}
		SnapshotId.LOW_HEALTH:
			return {"SFX": 0.62, "Ambience": 0.30, "Music": 0.42, "CavernReverb": 0.65}
		_:
			return {"SFX": 0.85, "Ambience": 0.80, "Music": 0.72, "CavernReverb": 0.18}
