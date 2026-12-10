class_name TpsCameraController
extends Node3D
## Контроллер камеры с направленным импульсным содроганием (Camera Juicing).

const DECAY_RATE: float = 9.0

@onready var _camera: Camera3D = $Camera3D

var _impulse_offset: Vector3 = Vector3.ZERO


func _ready() -> void:
	EventBus.camera_impulse_requested.connect(_on_impulse_requested)


func _process(delta: float) -> void:
	if _camera == null:
		return
	_impulse_offset = _impulse_offset.lerp(Vector3.ZERO, DECAY_RATE * delta)
	_camera.position = Vector3(0.0, 0.0, 15.0) + _impulse_offset


func get_camera() -> Camera3D:
	return _camera


func _on_impulse_requested(direction: Vector3, strength: float) -> void:
	var dir: Vector3 = direction.normalized() if direction.length_squared() > 0.001 else Vector3.BACK
	_impulse_offset += dir * clampf(strength, 0.0, 1.5)
