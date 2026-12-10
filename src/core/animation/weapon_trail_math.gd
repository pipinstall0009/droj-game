class_name WeaponTrailMath
extends RefCounted
## Чистая математика ленточного шлейфа оружия: кольцевой буфер сэмплов и сплайн-интерполяция Катмулла–Рома.

var max_lifetime_sec: float = 0.24
var max_samples: int = 24
var _samples: Array[Dictionary] = []


func _init(p_lifetime: float = 0.24, p_max_samples: int = 24) -> void:
	max_lifetime_sec = maxf(p_lifetime, 0.04)
	max_samples = maxi(p_max_samples, 4)


func push_sample(base_pos: Vector3, tip_pos: Vector3) -> void:
	_samples.push_front({
		"base": base_pos,
		"tip": tip_pos,
		"age": 0.0,
	})
	if _samples.size() > max_samples:
		_samples.resize(max_samples)


func tick(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	for i: int in range(_samples.size() - 1, -1, -1):
		var new_age: float = float(_samples[i]["age"]) + dt
		if new_age >= max_lifetime_sec:
			_samples.remove_at(i)
		else:
			_samples[i]["age"] = new_age


func clear() -> void:
	_samples.clear()


func get_sample_count() -> int:
	return _samples.size()


func build_smoothed_ribbon(subdivisions_per_segment: int = 2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _samples.size() < 2:
		return out

	var subdiv: int = maxi(subdivisions_per_segment, 1)
	var n: int = _samples.size()
	for i: int in range(n - 1):
		var s0: Dictionary = _samples[maxi(i - 1, 0)]
		var s1: Dictionary = _samples[i]
		var s2: Dictionary = _samples[i + 1]
		var s3: Dictionary = _samples[mini(i + 2, n - 1)]

		for k: int in range(subdiv):
			var t: float = float(k) / float(subdiv)
			var base_p: Vector3 = _catmull_rom(s0["base"] as Vector3, s1["base"] as Vector3, s2["base"] as Vector3, s3["base"] as Vector3, t)
			var tip_p: Vector3 = _catmull_rom(s0["tip"] as Vector3, s1["tip"] as Vector3, s2["tip"] as Vector3, s3["tip"] as Vector3, t)
			var age: float = lerpf(float(s1["age"]), float(s2["age"]), t)
			out.append({
				"base": base_p,
				"tip": tip_p,
				"alpha": clampf(1.0 - (age / max_lifetime_sec), 0.0, 1.0),
			})

	var last: Dictionary = _samples[n - 1]
	out.append({
		"base": last["base"] as Vector3,
		"tip": last["tip"] as Vector3,
		"alpha": clampf(1.0 - (float(last["age"]) / max_lifetime_sec), 0.0, 1.0),
	})
	return out


static func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)
