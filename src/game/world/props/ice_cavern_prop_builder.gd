class_name IceCavernPropBuilder
extends RefCounted
## Процедурный генератор ледяных образований и пещерных декораций (S2/S3):
## кристаллы-сталагмиты с гранями, полупрозрачные ледяные арки и застывшие ледопады
## с использованием шейдера ice_crystal.gdshader и параметрического ParametricMeshBuilder.

const ICE_SHADER_PATH := "res://shaders/ice_crystal.gdshader"


static func create_ice_material(base_tint: Color = Color(0.58, 0.86, 0.98, 0.90), pulse_speed: float = 1.6) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var shader: Shader = load(ICE_SHADER_PATH) as Shader
	if shader != null:
		mat.shader = shader
		mat.set_shader_parameter("base_color", base_tint)
		mat.set_shader_parameter("fresnel_color", Color(0.85, 0.96, 1.0, 1.0))
		mat.set_shader_parameter("pulse_speed", pulse_speed)
	return mat


static func create_crystal_cluster_node(cluster_seed: int, scale_mult: float = 1.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "GlacialCluster_%d" % cluster_seed

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = build_crystal_cluster_mesh(cluster_seed, scale_mult)
	mesh_inst.material_override = create_ice_material()
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.85 * scale_mult
	shape.height = 2.6 * scale_mult
	col.shape = shape
	col.position = Vector3(0.0, 1.3 * scale_mult, 0.0)
	body.add_child(col)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 1.4 * scale_mult, 0.0)
	glow.light_color = Color(0.45, 0.82, 1.0)
	glow.light_energy = 1.1
	glow.omni_range = 6.5 * scale_mult
	body.add_child(glow)
	return body


static func build_crystal_cluster_mesh(cluster_seed: int, scale_mult: float = 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = cluster_seed + 771

	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.12, 0.15, Color(0.35, 0.72, 0.95), 0.75, true)
	var parts: Array[Dictionary] = []
	var ice_deep := Color(0.28, 0.56, 0.82)
	var ice_tip := Color(0.86, 0.97, 1.0)

	var shard_count: int = rng.randi_range(4, 7)
	for i: int in range(shard_count):
		var is_main: bool = (i == 0)
		var height: float = (rng.randf_range(2.4, 3.6) if is_main else rng.randf_range(1.1, 2.2)) * scale_mult
		var radius: float = (rng.randf_range(0.38, 0.52) if is_main else rng.randf_range(0.18, 0.34)) * scale_mult
		var sides: int = rng.randi_range(5, 7)
		var shard: ArrayMesh = _build_faceted_crystal_shard(radius, height, sides, ice_deep, ice_tip)

		var angle: float = (float(i) / float(maxi(1, shard_count - 1))) * TAU + rng.randf_range(-0.3, 0.3)
		var offset_r: float = 0.0 if is_main else rng.randf_range(0.25, 0.65) * scale_mult
		var tilt_x: float = 0.0 if is_main else rng.randf_range(-0.38, 0.38)
		var tilt_z: float = 0.0 if is_main else rng.randf_range(-0.38, 0.38)

		var xf := Transform3D(
			Basis.from_euler(Vector3(tilt_x, angle, tilt_z)),
			Vector3(cos(angle) * offset_r, -0.08, sin(angle) * offset_r)
		)
		parts.append({"mesh": shard, "transform": xf, "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)


static func build_glacial_arch_mesh(span: float, height: float, rib_radius: float = 0.55) -> ArrayMesh:
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.16, 0.1, Color(0.38, 0.78, 0.96), 0.5, true)
	var parts: Array[Dictionary] = []

	var arch_main: ArrayMesh = ParametricMeshBuilder.build_arched_rib(
		span,
		height,
		rib_radius,
		16,
		Color(0.34, 0.64, 0.88),
		Color(0.84, 0.96, 1.0)
	)
	parts.append({"mesh": arch_main, "transform": Transform3D(Basis.IDENTITY, Vector3.ZERO), "color": Color.WHITE})

	# Подвесные сосульки по внутреннему своду ледяной арки
	var icicle: ArrayMesh = _build_faceted_crystal_shard(rib_radius * 0.28, height * 0.24, 5, Color(0.55, 0.84, 0.98), Color(0.92, 0.98, 1.0))
	for i: int in range(5):
		var frac: float = (float(i) + 1.0) / 6.0
		var ang: float = frac * PI
		var px: float = -cos(ang) * (span * 0.44)
		var py: float = sin(ang) * (height * 0.88)
		var xf := Transform3D(Basis.from_euler(Vector3(PI, 0.0, 0.0)), Vector3(px, py, 0.0))
		parts.append({"mesh": icicle, "transform": xf, "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)


static func build_frozen_waterfall_curtain(width: float, height: float, columns: int = 7) -> ArrayMesh:
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.14, 0.12, Color(0.40, 0.80, 0.98), 0.6, true)
	var parts: Array[Dictionary] = []
	var col_count: int = maxi(3, columns)

	for i: int in range(col_count):
		var u: float = (float(i) / float(col_count - 1)) - 0.5
		var col_x: float = u * width
		var wave_z: float = sin(u * PI * 2.0) * 0.28
		var col_h: float = height * (0.78 + 0.22 * cos(u * PI))

		var spine: Array[Vector3] = [
			Vector3(col_x, col_h, wave_z - 0.35),
			Vector3(col_x, col_h * 0.68, wave_z + 0.12),
			Vector3(col_x, col_h * 0.32, wave_z + 0.05),
			Vector3(col_x, 0.0, wave_z + 0.28),
		]
		var radii: Array[float] = [0.22, 0.32, 0.26, 0.36]
		var stream_mesh: ArrayMesh = ParametricMeshBuilder.build_lofted_tube(
			spine,
			radii,
			7,
			Color(0.68, 0.92, 1.0),
			Color(0.32, 0.64, 0.88)
		)
		parts.append({"mesh": stream_mesh, "transform": Transform3D(Basis.IDENTITY, Vector3.ZERO), "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)


static func _build_faceted_crystal_shard(
	radius: float,
	height: float,
	sides: int,
	base_col: Color,
	tip_col: Color
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.Triangles)

	var segs: int = maxi(4, sides)
	var body_h: float = height * 0.72
	var apex := Vector3(0.0, height, 0.0)
	var mid_col: Color = base_col.lerp(tip_col, 0.65)

	for s: int in range(segs):
		var a0: float = (float(s) / float(segs)) * TAU
		var a1: float = (float(s + 1) / float(segs)) * TAU

		var b0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var b1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var m0 := Vector3(cos(a0) * radius * 0.86, body_h, sin(a0) * radius * 0.86)
		var m1 := Vector3(cos(a1) * radius * 0.86, body_h, sin(a1) * radius * 0.86)

		# Призматическое тело кристалла
		st.set_color(base_col)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(b0)
		st.set_color(base_col)
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(b1)
		st.set_color(mid_col)
		st.set_uv(Vector2(1.0, 0.7))
		st.add_vertex(m1)

		st.set_color(base_col)
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(b0)
		st.set_color(mid_col)
		st.set_uv(Vector2(1.0, 0.7))
		st.add_vertex(m1)
		st.set_color(mid_col)
		st.set_uv(Vector2(0.0, 0.7))
		st.add_vertex(m0)

		# Пирамидальная вершина кристалла
		st.set_color(mid_col)
		st.set_uv(Vector2(0.0, 0.7))
		st.add_vertex(m0)
		st.set_color(mid_col)
		st.set_uv(Vector2(1.0, 0.7))
		st.add_vertex(m1)
		st.set_color(tip_col)
		st.set_uv(Vector2(0.5, 1.0))
		st.add_vertex(apex)

	st.index()
	st.generate_normals()
	st.generate_tangents()
	return st.commit()
