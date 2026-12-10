class_name LodPropController
extends Node3D
## Контроллер уровней детализации (LOD0..LOD2) с гистерезисом и отсечением
## через VisibleOnScreenNotifier3D. Исключает дребезг переключения на границе дистанций.

@export var lod0_node_path: NodePath = NodePath()
@export var lod1_node_path: NodePath = NodePath()
@export var lod2_node_path: NodePath = NodePath()
@export var lod0_max_dist_m: float = 14.0
@export var lod1_max_dist_m: float = 34.0
@export var cull_max_dist_m: float = 110.0
@export var hysteresis_m: float = 2.5

var _lod0_node: Node3D = null
var _lod1_node: Node3D = null
var _lod2_node: Node3D = null
var _notifier: VisibleOnScreenNotifier3D = null
var _current_lod: int = 0
var _on_screen: bool = true
var _lod_bias: float = 1.0

func _ready() -> void:
	_lod0_node = get_node_or_null(lod0_node_path) as Node3D
	_lod1_node = get_node_or_null(lod1_node_path) as Node3D
	_lod2_node = get_node_or_null(lod2_node_path) as Node3D

	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.name = "ScreenVisibilityNotifier"
	_notifier.aabb = AABB(Vector3(-2.0, 0.0, -2.0), Vector3(4.0, 5.0, 4.0))
	_notifier.screen_entered.connect(_on_screen_entered)
	_notifier.screen_exited.connect(_on_screen_exited)
	add_child(_notifier)
	_apply_lod_visibility(0)

func set_lod_bias(bias: float) -> void:
	_lod_bias = clampf(bias, 0.4, 2.0)

func update_from_camera(camera_pos: Vector3) -> int:
	if not _on_screen:
		_apply_lod_visibility(255)
		return 255
	var dist: float = global_position.distance_to(camera_pos) / _lod_bias
	var next_lod: int = compute_lod_with_hysteresis(_current_lod, dist)
	if next_lod != _current_lod:
		_current_lod = next_lod
		_apply_lod_visibility(_current_lod)
	return _current_lod

func compute_lod_with_hysteresis(current_lod: int, distance_m: float) -> int:
	if distance_m >= cull_max_dist_m:
		return 255
	match current_lod:
		0:
			if distance_m > lod0_max_dist_m + hysteresis_m:
				return 2 if distance_m > lod1_max_dist_m + hysteresis_m else 1
			return 0
		1:
			if distance_m < lod0_max_dist_m - hysteresis_m:
				return 0
			if distance_m > lod1_max_dist_m + hysteresis_m:
				return 2
			return 1
		2:
			if distance_m < lod1_max_dist_m - hysteresis_m:
				return 1
			return 2
		_:
			if distance_m < lod0_max_dist_m:
				return 0
			if distance_m < lod1_max_dist_m:
				return 1
			return 2

func get_current_lod() -> int:
	return _current_lod

func _apply_lod_visibility(lod: int) -> void:
	if _lod0_node != null:
		_lod0_node.visible = (lod == 0)
	if _lod1_node != null:
		_lod1_node.visible = (lod == 1)
	if _lod2_node != null:
		_lod2_node.visible = (lod == 2)

func _on_screen_entered() -> void:
	_on_screen = true

func _on_screen_exited() -> void:
	_on_screen = false
	_apply_lod_visibility(255)
