class_name CameraCinematicRig
extends Node3D
## Многорежимный кинематографический контроллер камеры с приоритетным блендингом:
## режимы EXPLORATION, COMBAT_LOCKON, BOSS_INTRO и FINISHER_ZOOM,
## динамический FOV-kick при рывке, Dutch-tilt при парировании и траума-тряска.

enum CameraMode {
	EXPLORATION,
	COMBAT_LOCKON,
	BOSS_INTRO,
	FINISHER_ZOOM,
}

@export var base_fov: float = 68.0
@export var exploration_offset: Vector3 = Vector3(0.0, 5.8, 7.6)
@export var lockon_offset: Vector3 = Vector3(1.35, 3.6, 6.2)
@export var finisher_offset: Vector3 = Vector3(1.65, 1.85, 3.1)
@export var follow_stiffness: float = 9.5
@export var rotation_stiffness: float = 11.0

var _camera: Camera3D
var _mode: CameraMode = CameraMode.EXPLORATION
var _target_actor: Node3D
var _lockon_target: Node3D
var _boss_intro_focus: Vector3 = Vector3.ZERO
var _boss_intro_timer: float = 0.0
var _finisher_timer: float = 0.0

var _fov_impulse: float = 0.0
var _dutch_tilt: float = 0.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _current_fov: float = 68.0


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.name = "CinematicCamera3D"
	_camera.fov = base_fov
	_camera.current = false
	add_child(_camera)


func bind_camera(external_cam: Camera3D, target_actor: Node3D) -> void:
	if external_cam != null:
		_camera = external_cam
	_target_actor = target_actor


func set_mode(mode: CameraMode) -> void:
	_mode = mode


func set_lockon_target(target: Node3D) -> void:
	_lockon_target = target
	if target != null and _mode == CameraMode.EXPLORATION:
		_mode = CameraMode.COMBAT_LOCKON
	elif target == null and _mode == CameraMode.COMBAT_LOCKON:
		_mode = CameraMode.EXPLORATION


func trigger_boss_intro(boss_pos: Vector3, duration: float = 2.6) -> void:
	_boss_intro_focus = boss_pos
	_boss_intro_timer = maxf(0.5, duration)
	_mode = CameraMode.BOSS_INTRO


func trigger_finisher_zoom(duration: float = 0.65, dutch_angle_rad: float = 0.08) -> void:
	_finisher_timer = maxf(0.15, duration)
	_dutch_tilt = dutch_angle_rad
	_fov_impulse = -12.0
	_mode = CameraMode.FINISHER_ZOOM


func add_fov_kick(delta_fov: float) -> void:
	_fov_impulse = clampf(_fov_impulse + delta_fov, -18.0, 22.0)


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func step(delta: float) -> void:
	if _camera == null or _target_actor == null:
		return

	_shake_time += delta * 28.0
	_trauma = maxf(0.0, _trauma - delta * 1.8)
	_fov_impulse = lerpf(_fov_impulse, 0.0, clampf(delta * 7.5, 0.0, 1.0))
	_dutch_tilt = lerpf(_dutch_tilt, 0.0, clampf(delta * 6.0, 0.0, 1.0))

	if _mode == CameraMode.BOSS_INTRO:
		_boss_intro_timer -= delta
		if _boss_intro_timer <= 0.0:
			_mode = CameraMode.COMBAT_LOCKON if _lockon_target != null else CameraMode.EXPLORATION
	elif _mode == CameraMode.FINISHER_ZOOM:
		_finisher_timer -= delta
		if _finisher_timer <= 0.0:
			_mode = CameraMode.COMBAT_LOCKON if _lockon_target != null else CameraMode.EXPLORATION

	var desired_pos: Vector3
	var look_point: Vector3
	var desired_fov: float = base_fov + _fov_impulse

	match _mode:
		CameraMode.EXPLORATION:
			desired_pos = _target_actor.global_position + exploration_offset
			look_point = _target_actor.global_position + Vector3(0.0, 1.15, 0.0)
		CameraMode.COMBAT_LOCKON:
			var enemy_pos: Vector3 = _lockon_target.global_position if is_instance_valid(_lockon_target) else _target_actor.global_position + Vector3(0.0, 0.0, -4.0)
			var mid: Vector3 = _target_actor.global_position.lerp(enemy_pos, 0.35)
			var back_dir: Vector3 = (_target_actor.global_position - enemy_pos)
			back_dir.y = 0.0
			if back_dir.length_squared() < 0.01:
				back_dir = Vector3.BACK
			back_dir = back_dir.normalized()
			var right_dir: Vector3 = Vector3.UP.cross(back_dir).normalized()
			desired_pos = _target_actor.global_position + back_dir * lockon_offset.z + right_dir * lockon_offset.x + Vector3(0.0, lockon_offset.y, 0.0)
			look_point = mid + Vector3(0.0, 1.25, 0.0)
			desired_fov -= 4.0
		CameraMode.BOSS_INTRO:
			var orbit_angle: float = _boss_intro_timer * 0.45
			desired_pos = _boss_intro_focus + Vector3(cos(orbit_angle) * 6.5, 2.8, sin(orbit_angle) * 6.5)
			look_point = _boss_intro_focus + Vector3(0.0, 2.1, 0.0)
			desired_fov = base_fov - 10.0
		CameraMode.FINISHER_ZOOM:
			desired_pos = _target_actor.global_position + finisher_offset
			look_point = _target_actor.global_position + Vector3(0.0, 1.2, -0.5)
			desired_fov = base_fov - 12.0 + _fov_impulse

	var pos_alpha: float = clampf(delta * follow_stiffness, 0.0, 1.0)
	_camera.global_position = _camera.global_position.lerp(desired_pos, pos_alpha)

	# Траума-тряска на квадрате интенсивности
	var shake_mag: float = _trauma * _trauma * 0.22
	if shake_mag > 0.0005:
		_camera.global_position += Vector3(
			sin(_shake_time * 1.3) * shake_mag,
			cos(_shake_time * 1.7) * shake_mag,
			sin(_shake_time * 0.9) * shake_mag * 0.5
		)

	var target_xf: Transform3D = _camera.global_transform.looking_at(look_point, Vector3.UP)
	_camera.global_transform = _camera.global_transform.interpolate_with(target_xf, clampf(delta * rotation_stiffness, 0.0, 1.0))
	_camera.rotation.z += _dutch_tilt

	_current_fov = lerpf(_current_fov, desired_fov, clampf(delta * 8.0, 0.0, 1.0))
	_camera.fov = _current_fov


func get_active_mode() -> CameraMode:
	return _mode


func get_current_fov() -> float:
	return _current_fov
