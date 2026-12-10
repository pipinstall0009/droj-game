class_name CinematicCameraFxDirector
extends Node
## Директор кинематографических эффектов камеры: 6-DOF тряска по травме,
## пружинный FOV-импульс при парировании/рывка и плавная фокусировка DOF.

@export var camera_path: NodePath = NodePath()
@export var base_fov_deg: float = 68.0

var _camera: Camera3D = null
var _trauma: float = 0.0
var _elapsed: float = 0.0
var _fov_offset: float = 0.0
var _fov_velocity: float = 0.0
var _target_focus_m: float = 12.0
var _current_focus_m: float = 12.0

func _ready() -> void:
	_camera = get_node_or_null(camera_path) as Camera3D

func _process(delta: float) -> void:
	step_fx(delta)

func step_fx(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.05)
	_elapsed += dt
	_trauma = maxf(0.0, _trauma - dt * 1.65)

	var shake: float = _trauma * _trauma
	var t: float = _elapsed * 22.0

	var stiffness: float = 140.0
	var damping: float = 18.0
	var accel: float = -stiffness * _fov_offset - damping * _fov_velocity
	_fov_velocity += accel * dt
	_fov_offset += _fov_velocity * dt

	_current_focus_m = lerpf(_current_focus_m, _target_focus_m, clampf(dt * 7.5, 0.0, 1.0))

	if _camera == null:
		return
	_camera.h_offset = _pseudo_noise(t + 11.0) * 0.18 * shake
	_camera.v_offset = _pseudo_noise(t + 37.0) * 0.16 * shake
	_camera.fov = clampf(base_fov_deg + _fov_offset, 42.0, 102.0)

func add_trauma(amount_01: float) -> void:
	_trauma = clampf(_trauma + maxf(0.0, amount_01), 0.0, 1.0)

func trigger_fov_punch(delta_deg: float) -> void:
	_fov_offset = clampf(_fov_offset + delta_deg, -12.0, 16.0)

func set_target_focus_distance(dist_m: float) -> void:
	_target_focus_m = clampf(dist_m, 0.5, 120.0)

func get_state_snapshot() -> Dictionary:
	return {
		"trauma": _trauma,
		"fov_offset": _fov_offset,
		"focus_distance_m": _current_focus_m,
	}

static func _pseudo_noise(x: float) -> float:
	return sin(x) * 0.55 + sin(x * 2.37 + 1.3) * 0.30 + sin(x * 5.13 + 2.7) * 0.15
