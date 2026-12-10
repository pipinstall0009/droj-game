class_name FloatingDamageNumber
extends Node3D
## Пулируемый 3D-индикатор урона и критов с дугой вылета и контрактом reset()/deactivate().

signal expired(node: Node3D)

const LIFETIME_SEC: float = 0.72

var _label: Label3D = null
var _elapsed: float = 0.0
var _vel: Vector3 = Vector3.ZERO
var _active: bool = false


func _ready() -> void:
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 44
	_label.outline_size = 8
	_label.pixel_size = 0.012
	add_child(_label)


func reset() -> void:
	_elapsed = 0.0
	_vel = Vector3.ZERO
	_active = false
	scale = Vector3.ONE
	if _label != null:
		_label.modulate.a = 1.0


func deactivate() -> void:
	_active = false


func spawn_at(world_pos: Vector3, amount: float, is_crit: bool, offset_x: float = 0.0) -> void:
	global_position = world_pos + Vector3(offset_x, 1.85, 0.0)
	_vel = Vector3(offset_x * 1.4, 2.6 if is_crit else 1.8, 0.0)
	_elapsed = 0.0
	_active = true
	if _label != null:
		_label.text = "%d!" % roundi(amount) if is_crit else "%d" % roundi(amount)
		_label.modulate = Color(1.0, 0.85, 0.25, 1.0) if is_crit else Color(0.95, 0.96, 1.0, 1.0)
		_label.font_size = 58 if is_crit else 42
	scale = Vector3.ONE * (1.28 if is_crit else 1.0)


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed >= LIFETIME_SEC:
		_active = false
		expired.emit(self)
		return
	global_position += _vel * delta
	_vel.y -= 4.2 * delta
	var alpha: float = clampf(1.0 - (_elapsed / LIFETIME_SEC), 0.0, 1.0)
	if _label != null:
		_label.modulate.a = alpha
