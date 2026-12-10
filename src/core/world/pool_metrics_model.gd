class_name PoolMetricsModel
extends RefCounted
## Чистая модель телеметрии пула объектов: активные/свободные экземпляры, пики и аллокации переполнения.

var pool_name: StringName = &"default"
var prewarm_count: int = 0
var active_count: int = 0
var idle_count: int = 0
var peak_active: int = 0
var total_acquires: int = 0
var overflow_allocations: int = 0


func _init(name_id: StringName = &"default", prewarm: int = 0) -> void:
	pool_name = name_id
	prewarm_count = maxi(prewarm, 0)
	idle_count = prewarm_count


func record_acquire(was_overflow: bool) -> void:
	total_acquires += 1
	active_count += 1
	if was_overflow:
		overflow_allocations += 1
	else:
		idle_count = maxi(idle_count - 1, 0)
	if active_count > peak_active:
		peak_active = active_count


func record_release() -> void:
	if active_count > 0:
		active_count -= 1
	idle_count += 1


func get_hit_rate() -> float:
	if total_acquires <= 0:
		return 1.0
	return clampf(1.0 - float(overflow_allocations) / float(total_acquires), 0.0, 1.0)


func get_snapshot() -> Dictionary[String, Variant]:
	return {
		"pool_name": pool_name,
		"prewarm": prewarm_count,
		"active": active_count,
		"idle": idle_count,
		"peak": peak_active,
		"total_acquires": total_acquires,
		"overflow": overflow_allocations,
		"hit_rate": get_hit_rate(),
	}
