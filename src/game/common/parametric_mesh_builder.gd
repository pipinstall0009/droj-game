class_name ParametricMeshBuilder
extends RefCounted
## Продвинутый параметрический 3D-конструктор на SurfaceTool: тела вращения (Lathe), сплайн-трубки (Loft),
## скульптурные икосферы, клинки с долом, наплечники и каменные арки с корректными нормалями и тангентами.


static func build_lathe_mesh(
	profile_points: PackedVector2Array,
	radial_segments: int,
	base_color: Color,
	tip_color: Color,
	material: Material = null
) -> ArrayMesh:
	var rows: int = profile_points.size()
	if rows < 2:
		return ArrayMesh.new()
	var segs: int = maxi(radial_segments, 6)
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.TRIANGLES)

	for r: int in range(rows - 1):
		var t0: float = float(r) / float(rows - 1)
		var t1: float = float(r + 1) / float(rows - 1)
		var c0: Color = base_color.lerp(tip_color, t0)
		var c1: Color = base_color.lerp(tip_color, t1)
		var p0: Vector2 = profile_points[r]
		var p1: Vector2 = profile_points[r + 1]

		for s: int in range(segs):
			var a0: float = (float(s) / float(segs)) * TAU
			var a1: float = (float(s + 1) / float(segs)) * TAU
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)

			var v00 := Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var v10 := Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var v01 := Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var v11 := Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)
			_add_quad(st, v00, v10, v11, v01, c0, c0, c1, c1, u0, u1, t0, t1)

	st.index()
	st.generate_normals()
	st.generate_tangents()
	if material != null:
		st.set_material(material)
	return st.commit()


static func build_lofted_tube(
	spine_points: PackedVector3Array,
	radii: PackedFloat32Array,
	radial_segments: int,
	start_color: Color,
	end_color: Color,
	material: Material = null
) -> ArrayMesh:
	var rings: int = spine_points.size()
	if rings < 2 or radii.size() < rings:
		return ArrayMesh.new()
	var segs: int = maxi(radial_segments, 5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.TRIANGLES)

	var ring_verts: Array[PackedVector3Array] = []
	for i: int in range(rings):
		var tangent: Vector3
		if i == 0:
			tangent = (spine_points[1] - spine_points[0]).normalized()
		elif i == rings - 1:
			tangent = (spine_points[i] - spine_points[i - 1]).normalized()
		else:
			tangent = (spine_points[i + 1] - spine_points[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP

		var up_ref: Vector3 = Vector3.FORWARD if absf(tangent.y) > 0.92 else Vector3.UP
		var right: Vector3 = tangent.cross(up_ref).normalized()
		var binormal: Vector3 = right.cross(tangent).normalized()
		var rad: float = maxf(radii[i], 0.005)

		var ring := PackedVector3Array()
		for s: int in range(segs + 1):
			var a: float = (float(s) / float(segs)) * TAU
			ring.append(spine_points[i] + (right * cos(a) + binormal * sin(a)) * rad)
		ring_verts.append(ring)

	for i: int in range(rings - 1):
		var t0: float = float(i) / float(rings - 1)
		var t1: float = float(i + 1) / float(rings - 1)
		var c0: Color = start_color.lerp(end_color, t0)
		var c1: Color = start_color.lerp(end_color, t1)
		for s: int in range(segs):
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)
			_add_quad(
				st,
				ring_verts[i][s],
				ring_verts[i][s + 1],
				ring_verts[i + 1][s + 1],
				ring_verts[i + 1][s],
				c0, c0, c1, c1,
				u0, u1, t0, t1
			)

	st.index()
	st.generate_normals()
	st.generate_tangents()
	if material != null:
		st.set_material(material)
	return st.commit()


static func build_blade_geometry(
	blade_length: float,
	base_width: float,
	thickness: float,
	steel_color: Color,
	edge_color: Color,
	guard_color: Color,
	material: Material = null
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var sections: int = 6
	var half_t: float = thickness * 0.5
	var rings: Array[PackedVector3Array] = []
	for i: int in range(sections + 1):
		var t: float = float(i) / float(sections)
		var y: float = t * blade_length
		var w_scale: float = 1.0 - pow(t, 2.2) * 0.92
		if t > 0.85:
			w_scale *= (1.0 - t) / 0.15
		var hw: float = maxf(base_width * 0.5 * w_scale, 0.004)
		var ht: float = maxf(half_t * (1.0 - t * 0.65), 0.002)

		var ring := PackedVector3Array([
			Vector3(-hw, y, 0.0),
			Vector3(0.0, y, ht),
			Vector3(hw, y, 0.0),
			Vector3(0.0, y, -ht),
		])
		rings.append(ring)

	for i: int in range(sections):
		var t0: float = float(i) / float(sections)
		var t1: float = float(i + 1) / float(sections)
		var c0: Color = steel_color.lerp(edge_color, t0 * 0.6)
		var c1: Color = steel_color.lerp(edge_color, t1 * 0.85)
		for f: int in range(4):
			var fn: int = (f + 1) % 4
			_add_quad(st, rings[i][f], rings[i][fn], rings[i + 1][fn], rings[i + 1][f], c0, c0, c1, c1, 0.0, 1.0, t0, t1)

	# Гарда (перекрестие) из изогнутых крыльев
	var guard_spine := PackedVector3Array([
		Vector3(-base_width * 2.2, 0.04, 0.0),
		Vector3(-base_width * 1.1, 0.0, 0.0),
		Vector3(0.0, -0.02, 0.0),
		Vector3(base_width * 1.1, 0.0, 0.0),
		Vector3(base_width * 2.2, 0.04, 0.0),
	])
	var guard_radii := PackedFloat32Array([0.015, 0.032, 0.042, 0.032, 0.015])
	var guard_mesh: ArrayMesh = build_lofted_tube(guard_spine, guard_radii, 6, guard_color, guard_color.lightened(0.2))

	# Рукоять и навершие
	var hilt_profile := PackedVector2Array([
		Vector2(0.048, -0.24),
		Vector2(0.026, -0.20),
		Vector2(0.024, -0.03),
		Vector2(0.040, -0.01),
	])
	var hilt_mesh: ArrayMesh = build_lathe_mesh(hilt_profile, 8, guard_color.darkened(0.25), guard_color)

	st.index()
	st.generate_normals()
	st.generate_tangents()
	var blade_mesh: ArrayMesh = st.commit()

	var parts: Array[Dictionary] = [
		{"mesh": blade_mesh, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
		{"mesh": guard_mesh, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
		{"mesh": hilt_mesh, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
	]
	return MeshMergerUtils.merge_primitives(parts, material)


static func build_pauldron_armor(
	radius: float,
	height: float,
	steel_color: Color,
	trim_color: Color,
	material: Material = null
) -> ArrayMesh:
	var profile := PackedVector2Array([
		Vector2(radius * 0.45, height),
		Vector2(radius * 0.88, height * 0.72),
		Vector2(radius, height * 0.32),
		Vector2(radius * 0.92, 0.0),
	])
	return build_lathe_mesh(profile, 10, trim_color, steel_color, material)


static func build_horned_helm(
	head_radius: float,
	steel_color: Color,
	horn_color: Color,
	material: Material = null
) -> ArrayMesh:
	var dome_profile := PackedVector2Array([
		Vector2(head_radius * 0.96, -head_radius * 0.35),
		Vector2(head_radius * 1.05, 0.0),
		Vector2(head_radius * 0.94, head_radius * 0.55),
		Vector2(head_radius * 0.48, head_radius * 0.95),
		Vector2(0.01, head_radius * 1.08),
	])
	var dome: ArrayMesh = build_lathe_mesh(dome_profile, 10, steel_color.darkened(0.15), steel_color.lightened(0.1))

	var horn_l_spine := PackedVector3Array([
		Vector3(-head_radius * 0.8, head_radius * 0.35, 0.0),
		Vector3(-head_radius * 1.65, head_radius * 0.75, -0.05),
		Vector3(-head_radius * 2.1, head_radius * 1.45, -0.14),
	])
	var horn_radii := PackedFloat32Array([head_radius * 0.28, head_radius * 0.16, 0.015])
	var horn_l: ArrayMesh = build_lofted_tube(horn_l_spine, horn_radii, 6, steel_color, horn_color)

	var horn_r_spine := PackedVector3Array([
		Vector3(head_radius * 0.8, head_radius * 0.35, 0.0),
		Vector3(head_radius * 1.65, head_radius * 0.75, -0.05),
		Vector3(head_radius * 2.1, head_radius * 1.45, -0.14),
	])
	var horn_r: ArrayMesh = build_lofted_tube(horn_r_spine, horn_radii, 6, steel_color, horn_color)

	var parts: Array[Dictionary] = [
		{"mesh": dome, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
		{"mesh": horn_l, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
		{"mesh": horn_r, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
	]
	return MeshMergerUtils.merge_primitives(parts, material)


static func build_arched_rib(
	span_width: float,
	arch_height: float,
	thickness: float,
	stone_dark: Color,
	stone_light: Color,
	material: Material = null
) -> ArrayMesh:
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	var steps: int = 11
	for i: int in range(steps):
		var t: float = float(i) / float(steps - 1)
		var angle: float = t * PI
		var x: float = -cos(angle) * (span_width * 0.5)
		var y: float = sin(angle) * arch_height
		spine.append(Vector3(x, y, 0.0))
		radii.append(thickness * lerpf(1.15, 0.85, sin(angle)))
	return build_lofted_tube(spine, radii, 6, stone_dark, stone_light, material)


static func _add_quad(
	st: SurfaceTool,
	v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3,
	c0: Color, c1: Color, c2: Color, c3: Color,
	u0: float, u1: float, t0: float, t1: float
) -> void:
	st.set_color(c0)
	st.set_uv(Vector2(u0, t0))
	st.add_vertex(v0)
	st.set_color(c1)
	st.set_uv(Vector2(u1, t0))
	st.add_vertex(v1)
	st.set_color(c2)
	st.set_uv(Vector2(u1, t1))
	st.add_vertex(v2)

	st.set_color(c0)
	st.set_uv(Vector2(u0, t0))
	st.add_vertex(v0)
	st.set_color(c2)
	st.set_uv(Vector2(u1, t1))
	st.add_vertex(v2)
	st.set_color(c3)
	st.set_uv(Vector2(u0, t1))
	st.add_vertex(v3)


## Строит клинок меча с продольным долом (fuller).
static func build_blade_geometry(
	length: float,
	width: float,
	thickness: float,
	edge_color: Color,
	flat_color: Color,
	spine_color: Color,
	material: Material = null
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.TRIANGLES)

	var hw: float = width * 0.5
	var hl: float = length * 0.5
	var ht: float = thickness * 0.5

	# Вершина клинка (острая)
	var tip: Vector3 = Vector3(0.0, hl, 0.0)
	# Основание клинка (хвостовик)
	var base_l: Vector3 = Vector3(-hw, -hl, -ht)
	var base_r: Vector3 = Vector3(hw, -hl, -ht)
	var base_tip_l: Vector3 = Vector3(-hw, -hl, ht)
	var base_tip_r: Vector3 = Vector3(hw, -hl, ht)

	# Дорожка по центру клинка (полер)
	var fuller_depth: float = thickness * 0.3
	var fuller_top: Vector3 = Vector3(0.0, hl * 0.3, -fuller_depth)
	var fuller_bottom_l: Vector3 = Vector3(-hw * 0.5, -hl * 0.8, -fuller_depth)
	var fuller_bottom_r: Vector3 = Vector3(hw * 0.5, -hl * 0.8, -fuller_depth)

	# Левая External грань
	_add_tri_color(st, tip, base_l, base_tip_l, edge_color, edge_color, spine_color)
	_add_tri_color(st, base_tip_l, base_l, base_tip_r, spine_color, edge_color, spine_color)

	# Правая External грань
	_add_tri_color(st, tip, base_tip_r, base_r, spine_color, spine_color, edge_color)
	_add_tri_color(st, base_tip_r, base_l, base_r, spine_color, edge_color, edge_color)

	# Нижнее основание (хвостовик)
	_add_tri_color(st, base_l, base_tip_l, base_tip_r, spine_color, spine_color, spine_color)
	_add_tri_color(st, base_l, base_tip_r, base_r, spine_color, spine_color, spine_color)

	# Верхняя грань клинка (плоская часть)
	_add_tri_color(st, tip, base_tip_l, base_tip_r, flat_color, flat_color, flat_color)

	st.index()
	st.generate_normals()
	if material != null:
		st.set_material(material)
	return st.commit()


static func _add_tri_color(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)
