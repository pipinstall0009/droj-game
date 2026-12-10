class_name PoissonDiskSampler
extends RefCounted
## Алгоритм Бридсона для равномерного распределения точек с минимальной дистанцией.
## Перемешивает результат (Fisher-Yates), чтобы срез по количеству не давал перекос в угол.

const MAX_CANDIDATES: int = 24


## Генерирует точки внутри квадрата [0..width, 0..height] на расстоянии >= min_dist.
static func sample(
	width: float,
	height: float,
	min_dist: float,
	rng: RandomNumberGenerator,
	max_points: int = 256
) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if width <= 0.0 or height <= 0.0 or min_dist <= 0.05 or rng == null:
		return result

	var cell_size: float = min_dist / sqrt(2.0)
	var cols: int = maxi(ceili(width / cell_size), 1)
	var rows: int = maxi(ceili(height / cell_size), 1)
	var grid: Array[int] = []
	grid.resize(cols * rows)
	grid.fill(-1)

	var active: Array[Vector2] = []
	var first := Vector2(rng.randf_range(0.0, width), rng.randf_range(0.0, height))
	result.append(first)
	active.append(first)
	grid[int(first.y / cell_size) * cols + int(first.x / cell_size)] = 0

	while not active.is_empty() and result.size() < max_points:
		var active_idx: int = rng.randi_range(0, active.size() - 1)
		var origin: Vector2 = active[active_idx]
		var found: bool = false

		for _attempt: int in range(MAX_CANDIDATES):
			var angle: float = rng.randf_range(0.0, TAU)
			var radius: float = rng.randf_range(min_dist, min_dist * 2.0)
			var candidate := origin + Vector2(cos(angle), sin(angle)) * radius
			if candidate.x < 0.0 or candidate.x >= width or candidate.y < 0.0 or candidate.y >= height:
				continue
			if _is_valid_point(candidate, cell_size, cols, rows, min_dist, grid, result):
				var new_idx: int = result.size()
				result.append(candidate)
				active.append(candidate)
				grid[int(candidate.y / cell_size) * cols + int(candidate.x / cell_size)] = new_idx
				found = true
				break

		if not found:
			active.remove_at(active_idx)

	DeterministicRng.shuffle_vec2(result, rng)
	return result


static func _is_valid_point(
	p: Vector2,
	cell_size: float,
	cols: int,
	rows: int,
	min_dist: float,
	grid: Array[int],
	points: Array[Vector2]
) -> bool:
	var gx: int = int(p.x / cell_size)
	var gy: int = int(p.y / cell_size)
	var min_sq: float = min_dist * min_dist

	for ny: int in range(maxi(gy - 2, 0), mini(gy + 3, rows)):
		for nx: int in range(maxi(gx - 2, 0), mini(gx + 3, cols)):
			var idx: int = grid[ny * cols + nx]
			if idx >= 0 and points[idx].distance_squared_to(p) < min_sq:
				return false
	return true
