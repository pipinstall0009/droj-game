class_name MinimapRadarControl
extends Control
## Миникарта-радар: отображает игрока, врагов, костры и лут в радиусе 55 м.

const RADAR_RADIUS_PX: float = 64.0
const WORLD_RANGE_M: float = 55.0
const REFRESH_SEC: float = 0.10

var _timer: float = 0.0
var _player_pos: Vector3 = Vector3.ZERO
var _enemy_dots: Array[Vector2] = []
var _fire_dots: Array[Vector2] = []
var _loot_dots: Array[Vector2] = []


func _ready() -> void:
	custom_minimum_size = Vector2(RADAR_RADIUS_PX * 2.0 + 8.0, RADAR_RADIUS_PX * 2.0 + 8.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_timer += delta
	if _timer < REFRESH_SEC:
		return
	_timer = 0.0
	_sample_world()
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	draw_circle(center, RADAR_RADIUS_PX, Color(0.05, 0.08, 0.14, 0.78))
	draw_arc(center, RADAR_RADIUS_PX, 0.0, TAU, 36, Color(0.45, 0.65, 0.85, 0.55), 1.5)

	for pt: Vector2 in _fire_dots:
		draw_circle(center + pt, 3.5, Color(1.0, 0.65, 0.25))
	for pt: Vector2 in _loot_dots:
		draw_circle(center + pt, 2.5, Color(0.95, 0.88, 0.35))
	for pt: Vector2 in _enemy_dots:
		draw_circle(center + pt, 3.2, Color(1.0, 0.28, 0.25))

	draw_circle(center, 4.0, Color(0.45, 0.90, 1.0))


func _sample_world() -> void:
	_enemy_dots.clear()
	_fire_dots.clear()
	_loot_dots.clear()

	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	if players.is_empty() or not (players[0] is Node3D):
		return
	_player_pos = (players[0] as Node3D).global_position

	_collect_group(&"enemies", _enemy_dots)
	_collect_group(&"campfires", _fire_dots)
	_collect_group(&"loot_pickups", _loot_dots)


func _collect_group(group_name: StringName, out_dots: Array[Vector2]) -> void:
	var scale_px: float = RADAR_RADIUS_PX / WORLD_RANGE_M
	for node: Node in get_tree().get_nodes_in_group(group_name):
		if not is_instance_valid(node) or not (node is Node3D):
			continue
		var p: Vector3 = (node as Node3D).global_position
		var rel := Vector2(p.x - _player_pos.x, p.z - _player_pos.z) * scale_px
		if rel.length() <= RADAR_RADIUS_PX - 4.0:
			out_dots.append(rel)
