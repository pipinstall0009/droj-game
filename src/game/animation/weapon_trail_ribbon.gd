class_name WeaponTrailRibbon
extends MeshInstance3D
## 3D-лента шлейфа оружия (Catmull-Rom) с плавным затуханием альфы и эмиссивным свечением.

var trail_math: WeaponTrailMath = WeaponTrailMath.new(0.22, 22)
var trail_color: Color = Color(0.45, 0.88, 1.0, 1.0)
var emitting_trail: bool = false

var _base_marker: Node3D = null
var _tip_marker: Node3D = null
var _mesh: ArrayMesh = ArrayMesh.new()
var _mat: StandardMaterial3D = null


func _ready() -> void:
	top_level = true
	mesh = _mesh
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.vertex_color_use_as_albedo = true
	_mat.emission_enabled = true
	_mat.emission = trail_color
	_mat.emission_energy_multiplier = 2.2
	material_override = _mat


func bind_markers(base_node: Node3D, tip_node: Node3D) -> void:
	_base_marker = base_node
	_tip_marker = tip_node


func set_emitting(active: bool, tint: Color = Color(0.45, 0.88, 1.0, 1.0)) -> void:
	emitting_trail = active
	trail_color = tint
	if _mat != null:
		_mat.emission = tint


func _process(delta: float) -> void:
	trail_math.tick(delta)
	if emitting_trail and is_instance_valid(_base_marker) and is_instance_valid(_tip_marker):
		trail_math.push_sample(_base_marker.global_position, _tip_marker.global_position)

	if trail_math.get_sample_count() >= 2:
		visible = true
		_rebuild_ribbon_mesh()
	else:
		visible = false
		_mesh.clear_surfaces()


func _rebuild_ribbon_mesh() -> void:
	var pts: Array[Dictionary] = trail_math.build_smoothed_ribbon(2)
	if pts.size() < 2:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var count: int = pts.size()
	for i: int in range(count - 1):
		var a: Dictionary = pts[i]
		var b: Dictionary = pts[i + 1]
		var u0: float = float(i) / float(count - 1)
		var u1: float = float(i + 1) / float(count - 1)

		var ca := Color(trail_color.r, trail_color.g, trail_color.b, float(a["alpha"]) * 0.85)
		var cb := Color(trail_color.r, trail_color.g, trail_color.b, float(b["alpha"]) * 0.85)

		var a_base: Vector3 = a["base"] as Vector3
		var a_tip: Vector3 = a["tip"] as Vector3
		var b_base: Vector3 = b["base"] as Vector3
		var b_tip: Vector3 = b["tip"] as Vector3

		st.set_color(ca)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(a_base)
		st.set_color(ca)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(a_tip)
		st.set_color(cb)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(b_tip)

		st.set_color(ca)
		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(a_base)
		st.set_color(cb)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(b_tip)
		st.set_color(cb)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(b_base)

	_mesh.clear_surfaces()
	st.commit(_mesh)
