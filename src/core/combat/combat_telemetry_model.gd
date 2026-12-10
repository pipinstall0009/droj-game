class_name CombatTelemetryModel
extends RefCounted
## Чистая модель боевой аналитики: скользящее окно DPS, криты, парирования, урон по источникам и пики.

const WINDOW_SEC: float = 10.0

var elapsed_sec: float = 0.0
var total_damage_dealt: float = 0.0
var total_damage_taken: float = 0.0
var total_hits: int = 0
var total_crits: int = 0
var highest_single_hit: float = 0.0
var perfect_parries: int = 0

var _recent_hits: Array[Dictionary] = []
var _damage_by_source: Dictionary[StringName, float] = {}


func tick(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	elapsed_sec += dt
	var cutoff: float = elapsed_sec - WINDOW_SEC
	while not _recent_hits.is_empty() and float(_recent_hits[0]["time"]) < cutoff:
		_recent_hits.remove_at(0)


func record_outgoing_hit(damage: float, is_crit: bool, source_id: StringName = &"melee") -> void:
	if damage <= 0.0:
		return
	total_damage_dealt += damage
	total_hits += 1
	if is_crit:
		total_crits += 1
	if damage > highest_single_hit:
		highest_single_hit = damage
	_damage_by_source[source_id] = float(_damage_by_source.get(source_id, 0.0)) + damage
	_recent_hits.append({"time": elapsed_sec, "damage": damage})


func record_incoming_damage(damage: float) -> void:
	if damage > 0.0:
		total_damage_taken += damage


func record_perfect_parry() -> void:
	perfect_parries += 1


func get_rolling_dps() -> float:
	if _recent_hits.is_empty():
		return 0.0
	var sum: float = 0.0
	for entry: Dictionary in _recent_hits:
		sum += float(entry["damage"])
	var span: float = minf(maxf(elapsed_sec, 1.0), WINDOW_SEC)
	return sum / span


func get_crit_rate() -> float:
	if total_hits <= 0:
		return 0.0
	return float(total_crits) / float(total_hits)


func get_summary() -> Dictionary[String, Variant]:
	return {
		"dps": get_rolling_dps(),
		"total_dealt": total_damage_dealt,
		"total_taken": total_damage_taken,
		"hits": total_hits,
		"crit_rate": get_crit_rate(),
		"max_hit": highest_single_hit,
		"parries": perfect_parries,
		"by_source": _damage_by_source.duplicate(),
	}
