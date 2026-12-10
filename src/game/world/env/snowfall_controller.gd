class_name SnowfallController
extends GPUParticles3D
## Зимний снегопад вокруг игрока, управляемый настройкой качества.
## Использует процедурный шестигранный кристаллический меш снежинки без BoxMesh-примитивов.

var _target: Node3D = null


func setup(target: Node3D, enabled: bool) -> void:
	_target = target
	emitting = enabled
	visible = enabled
	amount = 360
	lifetime = 4.0
	visibility_aabb = AABB(Vector3(-30.0, -10.0, -30.0), Vector3(60.0, 30.0, 60.0))

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(22.0, 1.0, 22.0)
	proc.direction = Vector3(-0.2, -1.0, 0.1)
	proc.initial_velocity_min = 3.5
	proc.initial_velocity_max = 5.5
	proc.gravity = Vector3(0.0, -1.5, 0.0)
	process_material = proc

	var flake_mat: StandardMaterial3D = MaterialKit.flat(Color(0.88, 0.94, 1.0), 0.4, 0.0, Color(0.8, 0.9, 1.0), 0.4)
	draw_pass_1 = _build_snowflake_crystal_mesh(flake_mat)


func _process(_delta: float) -> void:
	if is_instance_valid(_target):
		global_position = _target.global_position + Vector3(0.0, 14.0, 0.0)


func _build_snowflake_crystal_mesh(mat: StandardMaterial3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.Triangles)

	const RADIUS: float = 0.055
	const THICK: float = 0.015
	var top := Vector3(0.0, THICK, 0.0)
	var bottom := Vector3(0.0, -THICK, 0.0)

	for i: int in range(6):
		var a0: float = (float(i) / 6.0) * TAU
		var a1: float = (float(i + 1) / 6.0) * TAU
		var p0 := Vector3(cos(a0) * RADIUS, 0.0, sin(a0) * RADIUS)
		var p1 := Vector3(cos(a1) * RADIUS, 0.0, sin(a1) * RADIUS)

		st.add_vertex(top)
		st.add_vertex(p1)
		st.add_vertex(p0)

		st.add_vertex(bottom)
		st.add_vertex(p0)
		st.add_vertex(p1)

	st.index()
	st.generate_normals()
	st.set_material(mat)
	return st.commit()
