class_name EnemyTelegraphVisual
extends MeshInstance3D
## Визуальный индикатор телеграфа атаки врага на земле (красное/ледяное кольцо).

var _mat: StandardMaterial3D = null


func _ready() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 1.65
	torus.outer_radius = 1.85
	torus.rings = 16
	torus.ring_segments = 6
	mesh = torus

	_mat = MaterialKit.flat(Color(1.0, 0.22, 0.15), 0.3, 0.0, Color(1.0, 0.25, 0.15), 2.5)
	material_override = _mat
	visible = false


func show_telegraph(radius: float, color: Color) -> void:
	visible = true
	scale = Vector3(radius / 1.8, 1.0, radius / 1.8)
	if _mat != null:
		_mat.albedo_color = color
		_mat.emission = color


func hide_telegraph() -> void:
	visible = false
