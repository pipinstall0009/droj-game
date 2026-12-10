class_name SpatialHashGrid
extends RefCounted
## Чистая 2D XZ пространственная хеш-сетка для O(1) запросов ближайших сущностей без полного сканирования групп.

var cell_size: float = 12.0
var _cells: Dictionary[Vector2i, Array] = {}
var _entity_cells: Dictionary[int, Vector2i] = {}
var _entity_positions: Dictionary[int, Vector2] = {}


func _init(p_cell_size: float = 12.0) -> void:
	cell_size = maxf(p_cell_size, 1.0)


func clear() -> void:
	_cells.clear()
	_entity_cells.clear()
	_entity_positions.clear()


func upsert(entity_id: int, pos_xz: Vector2) -> void:
	if entity_id <= 0:
		return
	var new_cell: Vector2i = _to_cell(pos_xz)
	if _entity_cells.has(entity_id):
		var old_cell: Vector2i = _entity_cells[entity_id]
		if old_cell != new_cell:
			_remove_from_cell(old_cell, entity_id)
			_add_to_cell(new_cell, entity_id)
			_entity_cells[entity_id] = new_cell
	else:
		_add_to_cell(new_cell, entity_id)
		_entity_cells[entity_id] = new_cell
	_entity_positions[entity_id] = pos_xz


func remove(entity_id: int) -> void:
	if not _entity_cells.has(entity_id):
		return
	var cell: Vector2i = _entity_cells[entity_id]
	_remove_from_cell(cell, entity_id)
	_entity_cells.erase(entity_id)
	_entity_positions.erase(entity_id)


func query_radius(center_xz: Vector2, radius: float) -> Array[int]:
	var result: Array[int] = []
	var r: float = maxf(radius, 0.0)
	var r_sq: float = r * r
	var min_c: Vector2i = _to_cell(center_xz - Vector2(r, r))
	var max_c: Vector2i = _to_cell(center_xz + Vector2(r, r))

	for cx: int in range(min_c.x, max_c.x + 1):
		for cz: int in range(min_c.y, max_c.y + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key):
				continue
			var bucket: Array = _cells[key]
			for eid_v: Variant in bucket:
				var eid: int = int(eid_v)
				if _entity_positions.has(eid):
					var pos: Vector2 = _entity_positions[eid]
					if center_xz.distance_squared_to(pos) <= r_sq:
						result.append(eid)
	return result


func query_nearest(center_xz: Vector2, max_radius: float, exclude_id: int = -1) -> int:
	var candidates: Array[int] = query_radius(center_xz, max_radius)
	var best_id: int = -1
	var best_dist_sq: float = max_radius * max_radius + 1.0
	for eid: int in candidates:
		if eid == exclude_id:
			continue
		var d_sq: float = center_xz.distance_squared_to(_entity_positions[eid])
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best_id = eid
	return best_id


func get_entity_count() -> int:
	return _entity_cells.size()


func get_active_cell_count() -> int:
	return _cells.size()


func _to_cell(pos_xz: Vector2) -> Vector2i:
	return Vector2i(floori(pos_xz.x / cell_size), floori(pos_xz.y / cell_size))


func _add_to_cell(cell: Vector2i, entity_id: int) -> void:
	if not _cells.has(cell):
		_cells[cell] = []
	var bucket: Array = _cells[cell]
	if not bucket.has(entity_id):
		bucket.append(entity_id)


func _remove_from_cell(cell: Vector2i, entity_id: int) -> void:
	if not _cells.has(cell):
		return
	var bucket: Array = _cells[cell]
	bucket.erase(entity_id)
	if bucket.is_empty():
		_cells.erase(cell)
