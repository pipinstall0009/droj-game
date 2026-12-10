class_name CloakClothMesh
extends MeshInstance3D
## Динамический 3D-плащ на сетке Верле (Verlet) с коллайдером спины, ветром и шейдером инея.

const CLOTH_SHADER: Shader = preload("res://shaders/cloth_frost_cape.gdshader")

@export var cols: int = 5
@export var rows: int = 6
@export var cape_width: float = 0.68
@export var cape_height: float = 1.08

var _positions: PackedVector3Array = PackedVector3Array()
var _prev_positions: PackedVector3Array = PackedVector3Array()
var _pinned: Array[bool] = []
var _constraints: Array[Dictionary] = []
var _mesh: ArrayMesh = ArrayMesh.new()
var _shader_mat: ShaderMaterial = null
var _wind_phase: float = 0.0


func _ready() -> void:
	top_level = true
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = CLOTH_SHADER
	material_override = _shader_mat
	mesh = _mesh
	_init_cloth_grid()


func step_cloth(delta: float, anchor_pos: Vector3, anchor_basis: Basis, wind_vec: Vector3) -> void:
	var dt: float = clampf(delta, 0.001, 0.033)
	var dt_sq: float = dt * dt
	_wind_phase += dt * 3.4

	# Фиксируем верхний ряд частиц на плечах героя
	var dx: float = cape_width / float(maxi(cols - 1, 1))
	for c: int in range(cols):
		var local_p := Vector3((float(c) - float(cols - 1) * 0.5) * dx, 0.0, 0.0)
		var world_p: Vector3 = anchor_pos + anchor_basis * local_p
		_positions[c] = world_p
		_prev_positions[c] = world_p

	var gravity := Vector3(0.0, -13.5, 0.0)
	var gust := Vector3(sin(_wind_phase) * 1.4, 0.3, cos(_wind_phase * 0.7) * 1.2)
	var total_accel: Vector3 = gravity + wind_vec + gust

	for i: int in range(_positions.size()):
		if _pinned[i]:
			continue
		var cur: Vector3 = _positions[i]
		var vel: Vector3 = (cur - _prev_positions[i]) * 0.955
		_prev_positions[i] = cur
		_positions[i] = cur + vel + total_accel * dt_sq

	var torso_center: Vector3 = anchor_pos + anchor_basis * Vector3(0.0, -0.45, -0.22)
	var torso_r: float = 0.36
	var torso_r_sq: float = torso_r * torso_r

	for _iter: int in range(3):
		for link: Dictionary in _constraints:
			var ia: int = int(link["a"])
			var ib: int = int(link["b"])
			var rest: float = float(link["len"])
			var pa: Vector3 = _positions[ia]
			var pb: Vector3 = _positions[ib]
			var dvec: Vector3 = pb - pa
			var dist: float = dvec.length()
			if dist < 0.0001:
				continue
			var diff: float = (dist - rest) / dist
			var pin_a: bool = _pinned[ia]
			var pin_b: bool = _pinned[ib]
			if not pin_a and not pin_b:
				var corr: Vector3 = dvec * (0.5 * diff)
				_positions[ia] = pa + corr
				_positions[ib] = pb - corr
			elif not pin_a:
				_positions[ia] = pa + dvec * diff
			elif not pin_b:
				_positions[ib] = pb - dvec * diff

		for i: int in range(_positions.size()):
			if _pinned[i]:
				continue
			var to_p: Vector3 = _positions[i] - torso_center
			var d_sq: float = to_p.length_squared()
			if d_sq < torso_r_sq and d_sq > 0.00001:
				_positions[i] = torso_center + to_p.normalized() * torso_r

	_rebuild_cloth_mesh()


func _init_cloth_grid() -> void:
	_positions.clear()
	_prev_positions.clear()
	_pinned.clear()
	_constraints.clear()

	var dx: float = cape_width / float(maxi(cols - 1, 1))
	var dy: float = cape_height / float(maxi(rows - 1, 1))

	for r: int in range(rows):
		for c: int in range(cols):
			var p := Vector3((float(c) - float(cols - 1) * 0.5) * dx, -float(r) * dy, float(r) * 0.05)
			_positions.append(p)
			_prev_positions.append(p)
			_pinned.append(r == 0)

	for r: int in range(rows):
		for c: int in range(cols):
			var idx: int = r * cols + c
			if c < cols - 1:
				_constraints.append({"a": idx, "b": idx + 1, "len": dx})
			if r < rows - 1:
				_constraints.append({"a": idx, "b": idx + cols, "len": dy})
			if c < cols - 1 and r < rows - 1:
				var diag: float = sqrt(dx * dx + dy * dy)
				_constraints.append({"a": idx, "b": idx + cols + 1, "len": diag})
				_constraints.append({"a": idx + 1, "b": idx + cols, "len": diag})


func _rebuild_cloth_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for r: int in range(rows - 1):
		var v0: float = float(r) / float(rows - 1)
		var v1: float = float(r + 1) / float(rows - 1)
		for c: int in range(cols - 1):
			var u0: float = float(c) / float(cols - 1)
			var u1: float = float(c + 1) / float(cols - 1)
			var i00: int = r * cols + c
			var i10: int = i00 + 1
			var i01: int = i00 + cols
			var i11: int = i01 + 1

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(_positions[i00])
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(_positions[i10])
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(_positions[i11])

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(_positions[i00])
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(_positions[i11])
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(_positions[i01])

	st.index()
	st.generate_normals()
	_mesh.clear_surfaces()
	st.commit(_mesh)
