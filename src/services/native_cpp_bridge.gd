class_name NativeCppBridge
extends Node
## Мост интеграции с нативным C++20 GDExtension (addons/droj_native/droj_native.gdextension).
## При наличии скомпилированной библиотеки делегирует тяжёлые расчёты в C++20 серверы
## (DrojNativeWorldServer, DrojNativeAiDirector, DrojNativeCombatServer), а при отсутствии —
## прозрачно переключается на резервную реализацию в GDScript/C#.

var _world_server: Node = null
var _ai_director: Node = null
var _combat_server: Node = null
var _is_native_active: bool = false
var _fallback_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_fallback_rng.seed = 20261209
	initialize_native_servers()


func initialize_native_servers() -> bool:
	var has_world: bool = ClassDB.class_exists(&"DrojNativeWorldServer")
	var has_ai: bool = ClassDB.class_exists(&"DrojNativeAiDirector")
	var has_combat: bool = ClassDB.class_exists(&"DrojNativeCombatServer")

	if has_world and has_ai and has_combat:
		_world_server = ClassDB.instantiate(&"DrojNativeWorldServer") as Node
		_ai_director = ClassDB.instantiate(&"DrojNativeAiDirector") as Node
		_combat_server = ClassDB.instantiate(&"DrojNativeCombatServer") as Node
		if _world_server != null and _ai_director != null and _combat_server != null:
			_world_server.name = "DrojNativeWorldServer"
			_ai_director.name = "DrojNativeAiDirector"
			_combat_server.name = "DrojNativeCombatServer"
			add_child(_world_server)
			add_child(_ai_director)
			add_child(_combat_server)
			_is_native_active = true
			return true

	_is_native_active = false
	return false


func is_native_active() -> bool:
	return _is_native_active


func configure_world(grid_w: int, grid_h: int, cell_size: float, world_seed: int) -> void:
	if _is_native_active and _world_server != null:
		_world_server.call("initialize_world", grid_w, grid_h, cell_size, world_seed)


func step_thermal_and_weather(dt_sec: float, ambient_c: float, wind_dir: Vector2, blizzard: float) -> void:
	if _is_native_active and _world_server != null:
		_world_server.call("set_weather", ambient_c, wind_dir, blizzard)
		_world_server.call("step_thermal", dt_sec, 2)


func query_thermal_at(world_pos: Vector3, fallback_ambient_c: float = -14.0) -> Dictionary:
	if _is_native_active and _world_server != null:
		return _world_server.call("query_thermal_at", world_pos) as Dictionary
	return {
		"temperature_c": fallback_ambient_c,
		"wind_chill_c": fallback_ambient_c - 3.5,
		"snow_depth_m": 0.35,
		"hypothermia_rate": clampf((-fallback_ambient_c) / 25.0, 0.0, 2.0),
	}


func upsert_campfire_heat(source_id: int, world_pos: Vector3, radius: float = 7.5, target_temp_c: float = 36.0) -> void:
	if _is_native_active and _world_server != null:
		_world_server.call("upsert_campfire", source_id, world_pos, radius, target_temp_c)


func update_ai_flow_target(player_pos: Vector3) -> void:
	if _is_native_active and _ai_director != null:
		_ai_director.call("update_flow_target", player_pos)


func sample_ai_flow_direction(agent_pos: Vector3, player_pos: Vector3) -> Vector2:
	if _is_native_active and _ai_director != null:
		return _ai_director.call("sample_flow_direction", agent_pos) as Vector2
	var delta := Vector2(player_pos.x - agent_pos.x, player_pos.z - agent_pos.z)
	return delta.normalized() if delta.length_squared() > 0.0001 else Vector2.ZERO


func evaluate_enemy_tactic(health_ratio: float, distance: float, frost_level: float, nearby_allies: int) -> String:
	if _is_native_active and _ai_director != null:
		return str(_ai_director.call("evaluate_squad_tactic", health_ratio, distance, frost_level, nearby_allies))
	if health_ratio < 0.25 or frost_level > 0.75:
		return "retreat_to_fire"
	if nearby_allies >= 2 and distance < 10.0:
		return "frost_ambush"
	return "flank"


func push_frame_telemetry(frame_idx: int, total_ms: float, ai_ms: float, physics_ms: float, chunk_ms: float) -> void:
	if _is_native_active and _combat_server != null:
		_combat_server.call("push_frame_budget", frame_idx, total_ms, ai_ms, physics_ms, chunk_ms)


func get_telemetry_percentiles() -> Dictionary:
	if _is_native_active and _combat_server != null:
		return _combat_server.call("get_telemetry_percentiles") as Dictionary
	return {
		"p50_ms": 0.0,
		"p95_ms": 0.0,
		"p99_ms": 0.0,
		"max_ms": 0.0,
		"sample_count": 0,
	}
