class_name FoliageWindSwayRig
extends Node3D
## Процедурный контроллер ветрового раскачивания северных сосен и заснеженных кустарников:
## обновляет глобальные параметры ветра для шейдеров листвы и строит MultiMesh-кусты без примитивов.

@export var sway_strength_base: float = 0.25
@export var gust_frequency_hz: float = 0.65

var _wind_dir: Vector3 = Vector3(0.85, 0.0, 0.52).normalized()
var _blizzard_01: float = 0.25
var _elapsed: float = 0.0
var _tracked_meshes: Array[MeshInstance3D] = []

func _process(delta: float) -> void:
	_elapsed += clampf(delta, 0.0, 0.05)
	var gust: float = compute_gust_factor(_elapsed, _blizzard_01)
	var tilt_rad: float = gust * (0.04 + _blizzard_01 * 0.14)
	for mi in _tracked_meshes:
		if not is_instance_valid(mi):
			continue
		mi.rotation.z = -_wind_dir.x * tilt_rad
		mi.rotation.x = _wind_dir.z * tilt_rad

func register_foliage_mesh(mesh_inst: MeshInstance3D) -> void:
	if mesh_inst != null and not _tracked_meshes.has(mesh_inst):
		_tracked_meshes.append(mesh_inst)

func set_wind_state(wind_dir: Vector3, blizzard_intensity: float) -> void:
	if wind_dir.length_squared() > 0.001:
		_wind_dir = wind_dir.normalized()
	_blizzard_01 = clampf(blizzard_intensity, 0.0, 1.0)

func compute_gust_factor(time_sec: float, blizzard_01: float) -> float:
	var wave_a: float = sin(time_sec * TAU * gust_frequency_hz) * 0.6
	var wave_b: float = sin(time_sec * TAU * gust_frequency_hz * 2.13 + 1.1) * 0.4
	return sway_strength_base + (0.5 + 0.5 * (wave_a + wave_b)) * (0.35 + blizzard_01 * 0.85)
