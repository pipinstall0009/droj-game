class_name MeshMergerUtils
extends RefCounted
## Продвинутый генератор и сборщик составной процедурной 3D-геометрии (SurfaceTool + Vertex Colors).
## Объединяет произвольные части и строит фасетные призмы, камни, арки и конические ярусы без одиночных примитивов.


## Объединяет массив записей {"mesh": Mesh, "transform": Transform3D, "color": Color}
## в единый ArrayMesh с vertex colors для батчинга в MultiMeshInstance3D.
static func merge_primitives(parts: Array[Dictionary], material: StandardMaterial3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.TRIANGLES)
	if material != null:
		material.vertex_color_use_as_albedo = true
		st.set_material(material)

	for part: Dictionary in parts:
		var prim: Mesh = part.get("mesh", null) as Mesh
		if prim == null:
			continue
		var xf: Transform3D = part.get("transform", Transform3D.IDENTITY) as Transform3D
		var col: Color = part.get("color", Color.WHITE) as Color
		_append_mesh(st, prim, xf, col)

	return st.commit()


## Объединяет несколько поверхностей с разными материалами в один мульти-поверхностный ArrayMesh.
static func merge_material_groups(groups: Array[Dictionary]) -> ArrayMesh:
	var combined := ArrayMesh.new()
	for group: Dictionary in groups:
		var parts: Array[Dictionary] = group.get("parts", []) as Array[Dictionary]
		var mat: StandardMaterial3D = group.get("material", null) as StandardMaterial3D
		if parts.is_empty():
			continue
		var sub_mesh: ArrayMesh = merge_primitives(parts, mat)
		if sub_mesh.get_surface_count() > 0:
			var arrays: Array = sub_mesh.surface_get_arrays(0)
			var surf_idx: int = combined.get_surface_count()
			combined.add_surface_from_arrays(Mesh.PrimitiveType.TRIANGLES, arrays)
			if mat != null:
				combined.surface_set_material(surf_idx, mat)
	return combined


## Строит гранёный коническую/цилиндрическую секцию с градиентом цвета между низом и верхом.
static func build_tapered_prism(
	bottom_radius: float,
	top_radius: float,
	height: float,
	sides: int,
	bottom_color: Color,
	top_color: Color,
	twist_rad: float = 0.0
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = maxi(sides, 3)
	var half_h: float = height * 0.5

	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var b0 := Vector3(cos(a0) * bottom_radius, -half_h, sin(a0) * bottom_radius)
		var b1 := Vector3(cos(a1) * bottom_radius, -half_h, sin(a1) * bottom_radius)
		var t0 := Vector3(cos(a0 + twist_rad) * top_radius, half_h, sin(a0 + twist_rad) * top_radius)
		var t1 := Vector3(cos(a1 + twist_rad) * top_radius, half_h, sin(a1 + twist_rad) * top_radius)

		var face_n: Vector3 = (b1 - b0).cross(t0 - b0).normalized()
		if face_n.length_squared() < 0.0001:
			face_n = Vector3.UP

		_emit_tri(st, b0, b1, t1, bottom_color, bottom_color, top_color, face_n)
		_emit_tri(st, b0, t1, t0, bottom_color, top_color, top_color, face_n)

		if top_radius > 0.005:
			var top_center := Vector3(0.0, half_h, 0.0)
			_emit_tri(st, t0, t1, top_center, top_color, top_color, top_color, Vector3.UP)
		if bottom_radius > 0.005:
			var bot_center := Vector3(0.0, -half_h, 0.0)
			_emit_tri(st, b1, b0, bot_center, bottom_color, bottom_color, bottom_color, Vector3.DOWN)

	return st.commit()


## Строит процедурный гранёный валун или кристалл с детерминированным смещением вершин.
static func build_faceted_rock(
	radii: Vector3,
	seed_val: int,
	base_color: Color,
	top_tint_color: Color,
	flat_bottom: bool = true
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var rings: int = 4
	var sectors: int = 7
	var grid: Array[Array] = []

	for r: int in range(rings + 1):
		var v_ratio: float = float(r) / float(rings)
		var phi: float = v_ratio * PI
		var row: Array[Vector3] = []
		for s: int in range(sectors):
			var theta: float = (float(s) / float(sectors)) * TAU
			var base_dir := Vector3(
				sin(phi) * cos(theta),
				cos(phi),
				sin(phi) * sin(theta)
			)
			var jitter: float = 1.0
			if r > 0 and r < rings:
				jitter = rng.randf_range(0.76, 1.24)
			var pt := Vector3(
				base_dir.x * radii.x * jitter,
				base_dir.y * radii.y * jitter,
				base_dir.z * radii.z * jitter
			)
			if flat_bottom and pt.y < -radii.y * 0.45:
				pt.y = -radii.y * 0.45
			row.append(pt)
		grid.append(row)

	for r: int in range(rings):
		for s: int in range(sectors):
			var ns: int = (s + 1) % sectors
			var p00: Vector3 = grid[r][s]
			var p01: Vector3 = grid[r][ns]
			var p10: Vector3 = grid[r + 1][s]
			var p11: Vector3 = grid[r + 1][ns]

			var c00: Color = base_color.lerp(top_tint_color, clampf((p00.y / maxf(radii.y, 0.1)) * 0.5 + 0.5, 0.0, 1.0))
			var c01: Color = base_color.lerp(top_tint_color, clampf((p01.y / maxf(radii.y, 0.1)) * 0.5 + 0.5, 0.0, 1.0))
			var c10: Color = base_color.lerp(top_tint_color, clampf((p10.y / maxf(radii.y, 0.1)) * 0.5 + 0.5, 0.0, 1.0))
			var c11: Color = base_color.lerp(top_tint_color, clampf((p11.y / maxf(radii.y, 0.1)) * 0.5 + 0.5, 0.0, 1.0))

			if r > 0:
				var n1: Vector3 = (p01 - p00).cross(p11 - p00).normalized()
				_emit_tri(st, p00, p01, p11, c00, c01, c11, n1)
			if r < rings - 1:
				var n2: Vector3 = (p00 - p10).cross(p11 - p10).normalized()
				_emit_tri(st, p00, p11, p10, c00, c11, c10, n2)

	return st.commit()


## Строит многоярусную остроконечную крону/кристалл со скошенными гранями.
static func build_spire_segment(
	radius: float,
	height: float,
	sides: int,
	tip_offset: Vector3,
	base_color: Color,
	tip_color: Color
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = maxi(sides, 4)
	var tip := Vector3(tip_offset.x, height, tip_offset.z)
	var base_center := Vector3.ZERO

	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var v0 := Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var v1 := Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var side_n: Vector3 = (v1 - v0).cross(tip - v0).normalized()
		_emit_tri(st, v0, v1, tip, base_color, base_color, tip_color, side_n)
		_emit_tri(st, v1, v0, base_center, base_color, base_color, base_color, Vector3.DOWN)

	return st.commit()


static func _emit_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	ca: Color,
	cb: Color,
	cc: Color,
	normal: Vector3
) -> void:
	var n: Vector3 = normal if normal.length_squared() > 0.0001 else Vector3.UP
	st.set_normal(n)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(cc)
	st.add_vertex(c)


static func _append_mesh(st: SurfaceTool, mesh: Mesh, xf: Transform3D, color: Color) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	if arrays.is_empty():
		return
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var cols: Variant = arrays[Mesh.ARRAY_COLOR]
	var has_cols: bool = typeof(cols) == TYPE_PACKED_COLOR_ARRAY and (cols as PackedColorArray).size() == verts.size()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis: Basis = xf.basis.inverse().transposed()

	if indices.is_empty():
		for i: int in range(verts.size()):
			var c: Color = (cols as PackedColorArray)[i] * color if has_cols else color
			st.set_color(c)
			if i < norms.size():
				st.set_normal((normal_basis * norms[i]).normalized())
			st.add_vertex(xf * verts[i])
		return

	for idx: int in indices:
		var c: Color = (cols as PackedColorArray)[idx] * color if has_cols else color
		st.set_color(c)
		if idx < norms.size():
			st.set_normal((normal_basis * norms[idx]).normalized())
		st.add_vertex(xf * verts[idx])


## Строит простой гранёный кристалл (призма с пирамидальным верхом).
static func build_crystal_prism(
	radius: float,
	height: float,
	sides: int,
	base_color: Color,
	tip_color: Color,
	material: Material = null
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.TRIANGLES)
	var segs: int = maxi(sides, 3)
	var half_h: float = height * 0.5

	# Боковые грани (пирамида к верху)
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var v0: Vector3 = Vector3(cos(a0) * radius, -half_h, sin(a0) * radius)
		var v1: Vector3 = Vector3(cos(a1) * radius, -half_h, sin(a1) * radius)
		var tip: Vector3 = Vector3(0.0, half_h, 0.0)
		var side_n: Vector3 = (v1 - v0).cross(tip - v0).normalized()
		if side_n.length_squared() < 0.0001:
			side_n = Vector3.UP
		st.set_normal(side_n)
		st.set_color(base_color)
		st.add_vertex(v0)
		st.set_color(base_color)
		st.add_vertex(v1)
		st.set_color(tip_color)
		st.add_vertex(tip)

	# Нижнее основание
	var base_center: Vector3 = Vector3(0.0, -half_h, 0.0)
	for i: int in range(segs):
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var v0: Vector3 = Vector3(cos(a0) * radius, -half_h, sin(a0) * radius)
		var v1: Vector3 = Vector3(cos(a1) * radius, -half_h, sin(a1) * radius)
		st.set_normal(Vector3.DOWN)
		st.set_color(base_color)
		st.add_vertex(base_center)
		st.set_color(base_color)
		st.add_vertex(v1)
		st.set_color(base_color)
		st.add_vertex(v0)

	st.index()
	st.generate_normals()
	if material != null:
		st.set_material(material)
	return st.commit()
