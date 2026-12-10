class_name AcousticOcclusionProbe
extends Node3D
## 3D-зонд акустической окклюзии и времени реверберации Сабина (RT60).
## Выпускает 8 лучей вокруг слушателя и обновляет SpatialAudioBusManager.

@export var bus_manager_path: NodePath = NodePath()
@export var probe_interval_sec: float = 0.16
@export var max_probe_dist_m: float = 22.0

var _bus_manager: SpatialAudioBusManager = null
var _timer: float = 0.0
var _last_enclosure: float = 0.0
var _last_rt60: float = 0.35

const PROBE_DIRS: Array[Vector3] = [
	Vector3.UP,
	Vector3.FORWARD,
	Vector3.BACK,
	Vector3.LEFT,
	Vector3.RIGHT,
	Vector3(0.577, 0.577, 0.577),
	Vector3(-0.577, 0.577, 0.577),
	Vector3(0.577, 0.577, -0.577),
]

func _ready() -> void:
	_bus_manager = get_node_or_null(bus_manager_path) as SpatialAudioBusManager

func _physics_process(delta: float) -> void:
	_timer += delta
	if _timer < probe_interval_sec:
		return
	_timer = 0.0
	probe_at_position(global_position)

func probe_at_position(listener_pos: Vector3) -> Dictionary:
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return {"enclosure": _last_enclosure, "rt60": _last_rt60}

	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state
	var hits: int = 0
	var dist_sum: float = 0.0
	for dir in PROBE_DIRS:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			listener_pos, listener_pos + dir.normalized() * max_probe_dist_m
		)
		q.collide_with_areas = false
		var res: Dictionary = space.intersect_ray(q)
		if not res.is_empty():
			hits += 1
			dist_sum += listener_pos.distance_to(res["position"] as Vector3)

	_last_enclosure = float(hits) / float(PROBE_DIRS.size())
	var avg_r: float = (dist_sum / float(hits)) if hits > 0 else max_probe_dist_m
	var vol: float = 4.18879 * avg_r * avg_r * avg_r
	var area: float = 12.56637 * avg_r * avg_r
	_last_rt60 = clampf((0.161 * maxf(1.0, vol)) / maxf(1.0, area * 0.32), 0.15, 3.5)

	if _bus_manager != null:
		_bus_manager.set_acoustic_state(_last_enclosure, 0.25, 1.0)

	return {"enclosure": _last_enclosure, "rt60": _last_rt60}

func compute_direct_occlusion(source_pos: Vector3, listener_pos: Vector3) -> float:
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return 0.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(source_pos, listener_pos)
	q.collide_with_areas = false
	var res: Dictionary = world_3d.direct_space_state.intersect_ray(q)
	return 0.78 if not res.is_empty() else 0.0
