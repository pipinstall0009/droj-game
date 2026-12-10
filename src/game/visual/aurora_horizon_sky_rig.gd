class_name AuroraHorizonSkyRig
extends Node3D
## Процедурный купол северного неба и завеса полярного сияния:
## строит изогнутую ленту сияния через ArrayMesh (без примитивов) и синхронизирует
## цвет с фазой ночи и интенсивностью метели.

@export var curtain_radius_m: float = 180.0
@export var curtain_height_m: float = 55.0
@export var segments: int = 48

var _curtain_mesh: MeshInstance3D = null
var _material: StandardMaterial3D = null
var _visibility_01: float = 0.0
var _elapsed: float = 0.0

func _ready() -> void:
	_build_aurora_curtain()

func _process(delta: float) -> void:
	_elapsed += clampf(delta, 0.0, 0.1)
	if _curtain_mesh != null:
		_curtain_mesh.rotate_y(delta * 0.012)
	if _material != null:
		var shimmer: float = 0.85 + 0.15 * sin(_elapsed * 1.6)
		var c: Color = _material.albedo_color
		c.a = _visibility_01 * 0.52 * shimmer
		_material.albedo_color = c
		_material.emission_energy_multiplier = 1.8 * _visibility_01 * shimmer

func set_aurora_visibility(visibility_01: float) -> void:
	_visibility_01 = clampf(visibility_01, 0.0, 1.0)
	if _curtain_mesh != null:
		_curtain_mesh.visible = _visibility_01 > 0.02

func _build_aurora_curtain() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	for i in range(segments + 1):
		var t: float = float(i) / float(segments)
		var angle: float = t * PI * 1.4 - PI * 0.7
		var wave_r: float = curtain_radius_m + sin(t * TAU * 2.0) * 14.0
		var x: float = cos(angle) * wave_r
		var z: float = sin(angle) * wave_r
		var y_base: float = 36.0 + sin(t * TAU * 3.0) * 6.0

		st.set_uv(Vector2(t, 0.0))
		st.set_color(Color(0.18, 0.92, 0.62, 0.85))
		st.add_vertex(Vector3(x, y_base, z))

		st.set_uv(Vector2(t, 1.0))
		st.set_color(Color(0.32, 0.45, 0.95, 0.0))
		st.add_vertex(Vector3(x * 1.04, y_base + curtain_height_m, z * 1.04))

	var mesh: ArrayMesh = st.commit()
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	_material.emission_enabled = true
	_material.emission = Color(0.22, 0.92, 0.68)

	_curtain_mesh = MeshInstance3D.new()
	_curtain_mesh.name = "AuroraCurtainMesh"
	_curtain_mesh.mesh = mesh
	_curtain_mesh.material_override = _material
	_curtain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_curtain_mesh.visible = false
	add_child(_curtain_mesh)
