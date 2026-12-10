class_name CombatCameraAndFinisherDirector
extends Node3D

## Кинематографическая боевая камера с:
## - Плавным сопровождением lock-on цели и смещением плеча
## - Предотвращением клиппинга стен (SpringArm / spherecast)
## - Орбитальным облётом при выполнении смертельного рипоста или бэкстаба
## - Микро-зумом и затухающей тряской при идеальном парировании

@export var follow_target_path: NodePath
@export var camera_path: NodePath
@export var default_arm_length_m: float = 3.6
@export var lockon_arm_length_m: float = 4.2
@export var shoulder_offset_x: float = 0.55
@export var pivot_height_m: float = 1.48
@export var collision_mask: int = 1

var _follow_target: Node3D = null
var _camera: Camera3D = null
var _lockon_target: Node3D = null

var _yaw_rad: float = 0.0
var _pitch_rad: float = -0.22
var _current_arm_m: float = 3.6
var _trauma: float = 0.0
var _fov_impulse: float = 0.0
var _base_fov: float = 70.0

var _finisher_cam_active: bool = false
var _finisher_elapsed: float = 0.0
var _finisher_duration: float = 1.85
var _finisher_midpoint: Vector3 = Vector3.ZERO
var _finisher_start_yaw: float = 0.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 0xCA3E8A01
	_follow_target = get_node_or_null(follow_target_path) as Node3D
	_camera = get_node_or_null(camera_path) as Camera3D
	if _camera != null:
		_base_fov = _camera.fov


func add_mouse_look(delta_x: float, delta_y: float, sensitivity: float = 0.0024) -> void:
	if _finisher_cam_active or _lockon_target != null:
		return
	_yaw_rad -= delta_x * sensitivity
	_pitch_rad = clampf(_pitch_rad - delta_y * sensitivity, -1.05, 0.65)


func set_lockon_target(target: Node3D) -> void:
	_lockon_target = target


func add_impact_trauma(trauma_amount: float, fov_kick_deg: float = 0.0) -> void:
	_trauma = minf(1.0, _trauma + clampf(trauma_amount, 0.0, 1.0))
	_fov_impulse = clampf(_fov_impulse + fov_kick_deg, -10.0, 10.0)


func begin_finisher_camera(attacker_pos: Vector3, victim_pos: Vector3, duration_sec: float = 1.85) -> void:
	_finisher_cam_active = true
	_finisher_elapsed = 0.0
	_finisher_duration = maxf(0.4, duration_sec)
	_finisher_midpoint = (attacker_pos + victim_pos) * 0.5 + Vector3.UP * 1.15
	_finisher_start_yaw = _yaw_rad


func _process(delta: float) -> void:
	if _follow_target == null or _camera == null:
		return
	var dt: float = clampf(delta, 0.0005, 0.05)

	if _finisher_cam_active:
		_step_finisher_camera(dt)
		return

	var pivot_world: Vector3 = _follow_target.global_position + Vector3.UP * pivot_height_m
	if _lockon_target != null and is_instance_valid(_lockon_target):
		var to_enemy: Vector3 = (_lockon_target.global_position + Vector3.UP * 1.1) - pivot_world
		if to_enemy.length_squared() > 0.01:
			var desired_yaw: float = atan2(-to_enemy.x, -to_enemy.z)
			var horiz: float = maxf(0.2, sqrt(to_enemy.x * to_enemy.x + to_enemy.z * to_enemy.z))
			var desired_pitch: float = clampf(atan2(to_enemy.y, horiz) - 0.16, -0.85, 0.45)
			_yaw_rad = lerp_angle(_yaw_rad, desired_yaw, 1.0 - exp(-9.0 * dt))
			_pitch_rad = lerpf(_pitch_rad, desired_pitch, 1.0 - exp(-8.0 * dt))

	var target_arm: float = lockon_arm_m if _lockon_target != null else default_arm_length_m
	_current_arm_m = lerpf(_current_arm_m, target_arm, 1.0 - exp(-7.0 * dt))

	var cam_basis := Basis.from_euler(Vector3(_pitch_rad, _yaw_rad, 0.0))
	var right_vec: Vector3 = cam_basis.x
	var back_vec: Vector3 = cam_basis.z
	var desired_cam_pos: Vector3 = pivot_world + right_vec * shoulder_offset_x + back_vec * _current_arm_m

	var clipped_pos: Vector3 = _resolve_wall_clipping(pivot_world, desired_cam_pos)
	_camera.global_position = clipped_pos
	var look_focus: Vector3 = pivot_world + right_vec * (shoulder_offset_x * 0.45)
	if _lockon_target != null and is_instance_valid(_lockon_target):
		look_focus = look_focus.lerp(_lockon_target.global_position + Vector3.UP * 1.1, 0.42)
	_camera.look_at(look_focus, Vector3.UP)

	_apply_trauma_and_fov(dt)


func _step_finisher_camera(dt: float) -> void:
	_finisher_elapsed += dt
	var t: float = clampf(_finisher_elapsed / _finisher_duration, 0.0, 1.0)
	var orbit_yaw: float = _finisher_start_yaw + lerpf(0.55, -0.75, t)
	var radius: float = lerpf(2.8, 2.2, sin(t * PI))
	var offset := Vector3(sin(orbit_yaw) * radius, 0.55, cos(orbit_yaw) * radius)
	_camera.global_position = _finisher_midpoint + offset
	_camera.look_at(_finisher_midpoint, Vector3.UP)
	_apply_trauma_and_fov(dt)
	if t >= 1.0:
		_finisher_cam_active = false


func _resolve_wall_clipping(pivot: Vector3, desired_pos: Vector3) -> Vector3:
	var world3d: World3D = get_viewport().world_3d if get_viewport() != null else null
	if world3d == null:
		return desired_pos
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
	var query := PhysicsRayQueryParameters3D.create(pivot, desired_pos, collision_mask)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return desired_pos
	var hit_pos: Vector3 = hit["position"]
	var hit_norm: Vector3 = (hit["normal"] as Vector3).normalized()
	return hit_pos + hit_norm * 0.18


func _apply_trauma_and_fov(dt: float) -> void:
	_trauma = maxf(0.0, _trauma - dt * 1.65)
	var shake: float = _trauma * _trauma
	if shake > 0.001:
		_camera.h_offset = _rng.randf_range(-0.14, 0.14) * shake
		_camera.v_offset = _rng.randf_range(-0.14, 0.14) * shake
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0

	_fov_impulse = lerpf(_fov_impulse, 0.0, 1.0 - exp(-10.0 * dt))
	_camera.fov = clampf(_base_fov + _fov_impulse, 55.0, 92.0)
