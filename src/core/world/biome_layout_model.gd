class_name BiomeLayoutModel
extends RefCounted
## Чистая доменная модель 6 биомов + переходных зон + высот рельефа.

enum Zone {
	VILLAGE,
	FOREST,
	RUINS,
	SWAMP,
	FIELDS,
	GORGE,
	PERIMETER,
}

const CORE_HALF: float = 30.0
const PERIMETER_INNER: float = 75.0
const BORDER_WARP: float = 6.0
const GORGE_DEPTH: float = -3.6

var _world_seed: int = 1
var _warp_noise: FastNoiseLite = null


func setup(world_seed: int) -> void:
	_world_seed = maxi(world_seed, 1)
	_warp_noise = FastNoiseLite.new()
	_warp_noise.seed = DeterministicRng.mix_seed(_world_seed, 17, 31)
	_warp_noise.frequency = 0.035


func get_zone_at(x: float, z: float) -> Zone:
	var wx: float = x
	var wz: float = z
	if _warp_noise != null:
		wx += _warp_noise.get_noise_2d(x, z) * BORDER_WARP
		wz += _warp_noise.get_noise_2d(x + 137.0, z - 91.0) * BORDER_WARP

	if absf(wx) > PERIMETER_INNER or absf(wz) > PERIMETER_INNER:
		return Zone.PERIMETER
	if absf(wx) <= CORE_HALF and absf(wz) <= CORE_HALF:
		return Zone.VILLAGE
	if wx < -CORE_HALF and wz < -CORE_HALF:
		return Zone.GORGE
	if absf(wz) >= absf(wx):
		return Zone.FOREST if wz < 0.0 else Zone.SWAMP
	return Zone.RUINS if wx > 0.0 else Zone.FIELDS


func get_height_at(x: float, z: float) -> float:
	if absf(x) <= CORE_HALF and absf(z) <= CORE_HALF:
		return 0.0
	var zone: Zone = get_zone_at(x, z)
	if zone == Zone.GORGE:
		var t: float = clampf((absf(x) - CORE_HALF) / 25.0, 0.0, 1.0)
		return lerpf(0.0, GORGE_DEPTH, t)
	if _warp_noise == null:
		return 0.0
	var hill: float = _warp_noise.get_noise_2d(x * 0.5, z * 0.5) * 1.4
	return hill if zone != Zone.SWAMP else hill * 0.25


## Аналитическая нормаль поверхности из конечных разностей (без угадывания winding).
func get_normal_at(x: float, z: float) -> Vector3:
	const EPS: float = 0.5
	var h_l: float = get_height_at(x - EPS, z)
	var h_r: float = get_height_at(x + EPS, z)
	var h_d: float = get_height_at(x, z - EPS)
	var h_u: float = get_height_at(x, z + EPS)
	return Vector3(h_l - h_r, 2.0 * EPS, h_d - h_u).normalized()


func get_ambient_temp(zone: Zone) -> float:
	match zone:
		Zone.VILLAGE:
			return -6.0
		Zone.GORGE:
			return -24.0
		Zone.SWAMP:
			return -14.0
		_:
			return -12.0


func get_zone_title_key(zone: Zone) -> StringName:
	match zone:
		Zone.VILLAGE:
			return &"ZONE_VILLAGE"
		Zone.FOREST:
			return &"ZONE_FOREST"
		Zone.RUINS:
			return &"ZONE_RUINS"
		Zone.SWAMP:
			return &"ZONE_SWAMP"
		Zone.FIELDS:
			return &"ZONE_FIELDS"
		Zone.GORGE:
			return &"ZONE_GORGE"
		_:
			return &"ZONE_PERIMETER"


func get_density_profile(zone: Zone) -> Dictionary[StringName, int]:
	match zone:
		Zone.VILLAGE:
			return {&"trees": 4, &"rocks": 2, &"campfires": 1, &"ruins": 0}
		Zone.FOREST:
			return {&"trees": 22, &"rocks": 5, &"campfires": 0, &"ruins": 0}
		Zone.RUINS:
			return {&"trees": 5, &"rocks": 14, &"campfires": 0, &"ruins": 3}
		Zone.SWAMP:
			return {&"trees": 10, &"rocks": 4, &"campfires": 0, &"ruins": 1}
		Zone.FIELDS:
			return {&"trees": 3, &"rocks": 4, &"campfires": 1, &"ruins": 0}
		Zone.GORGE:
			return {&"trees": 2, &"rocks": 18, &"campfires": 0, &"ruins": 1}
		_:
			return {&"trees": 6, &"rocks": 3, &"campfires": 0, &"ruins": 0}
