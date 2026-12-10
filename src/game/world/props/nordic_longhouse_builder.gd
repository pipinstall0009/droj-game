class_name NordicLonghouseBuilder
extends RefCounted
## Процедурный строитель скандинавских длинных домов (Longhouse) и сторожевых башен:
## каменный фундамент, бревенчатые стены, двускатная заснеженная крыша, резные коньки,
## дымоход и светящиеся витражные окна без единого BoxMesh-примитива.


static func create_longhouse_node(house_seed: int = 0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "NordicLonghouse"

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "LonghouseMesh"
	mesh_inst.mesh = build_longhouse_mesh(house_seed)
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(6.4, 4.8, 9.2)
	col.shape = shape
	col.position = Vector3(0.0, 2.4, 0.0)
	body.add_child(col)

	var hearth_light := OmniLight3D.new()
	hearth_light.name = "WindowWarmLight"
	hearth_light.position = Vector3(0.0, 1.9, 4.9)
	hearth_light.light_color = Color(1.0, 0.72, 0.34)
	hearth_light.light_energy = 1.45
	hearth_light.omni_range = 9.0
	body.add_child(hearth_light)

	return body


static func build_longhouse_mesh(house_seed: int = 0) -> ArrayMesh:
	var mat_structure: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.88, 0.05, Color.BLACK, 0.0, true)
	var mat_window: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.2, 0.0, Color(1.0, 0.74, 0.32), 2.4, true)

	var parts: Array[Dictionary] = []
	var glow_parts: Array[Dictionary] = []

	var stone_dark := Color(0.24, 0.27, 0.31)
	var stone_frost := Color(0.45, 0.50, 0.56)
	var timber_dark := Color(0.22, 0.14, 0.09)
	var timber_mid := Color(0.34, 0.22, 0.14)
	var thatch_snow := Color(0.84, 0.90, 0.96)
	var roof_slate := Color(0.18, 0.21, 0.26)
	var bronze_trim := Color(0.54, 0.40, 0.22)

	# 1. Каменный цоколь-фундамент из скошенных трапециевидных блоков
	var plinth: ArrayMesh = _build_sloped_prism(6.6, 9.4, 6.2, 9.0, 0.65, stone_dark, stone_frost)
	parts.append({"mesh": plinth, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)), "color": Color.WHITE})

	# 2. Бревенчатый сруб (стены с лёгким уширением к венцу)
	var walls: ArrayMesh = _build_sloped_prism(5.6, 8.4, 5.9, 8.6, 2.35, timber_dark, timber_mid)
	parts.append({"mesh": walls, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, 0.0)), "color": Color.WHITE})

	# 3. Угловые резные столбы-пилястры
	var pillar: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[Vector2(0.24, 0.0), Vector2(0.20, 0.4), Vector2(0.18, 2.2), Vector2(0.25, 2.45), Vector2(0.16, 2.6)],
		8,
		timber_dark,
		timber_mid
	)
	for sx: float in [-2.85, 2.85]:
		for sz: float in [-4.25, 4.25]:
			parts.append({"mesh": pillar, "transform": Transform3D(Basis.IDENTITY, Vector3(sx, 0.65, sz)), "color": Color.WHITE})

	# 4. Двускатная заснеженная крыша с выносами
	var roof: ArrayMesh = _build_pitched_roof(6.9, 9.8, 2.45, 0.26, roof_slate, thatch_snow)
	parts.append({"mesh": roof, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 2.95, 0.0)), "color": Color.WHITE})

	# 5. Резные драконьи навершия на переднем и заднем фронтонах
	var gable_finial: ArrayMesh = ParametricMeshBuilder.build_arched_rib(1.45, 0.95, 0.09, 10, timber_dark, bronze_trim)
	parts.append({"mesh": gable_finial, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.5, 0.0)), Vector3(0.0, 4.85, 4.75)), "color": Color.WHITE})
	parts.append({"mesh": gable_finial, "transform": Transform3D(Basis.from_euler(Vector3(0.0, -PI * 0.5, 0.0)), Vector3(0.0, 4.85, -4.75)), "color": Color.WHITE})

	# 6. Каменный дымоход с дымником
	var chimney: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.55, 0.40, 2.1, 4, stone_dark, stone_frost)
	var chimney_offset_z: float = -1.8 if (house_seed % 2 == 0) else 1.8
	parts.append({"mesh": chimney, "transform": Transform3D(Basis.IDENTITY, Vector3(1.15, 4.65, chimney_offset_z)), "color": Color.WHITE})

	# 7. Входной портик с арочными стропилами
	var porch_arch: ArrayMesh = ParametricMeshBuilder.build_arched_rib(2.2, 2.5, 0.14, 12, timber_dark, timber_mid)
	parts.append({"mesh": porch_arch, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, 4.45)), "color": Color.WHITE})

	# 8. Светящиеся витражные окна с фасками по бокам и у входа
	var win_mesh: ArrayMesh = _build_beveled_window(0.55, 0.72, 0.10, Color(1.0, 0.76, 0.34), Color(1.0, 0.92, 0.68))
	for wz: float in [-2.1, 0.0, 2.1]:
		glow_parts.append({"mesh": win_mesh, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.5, 0.0)), Vector3(2.96, 1.90, wz)), "color": Color.WHITE})
		glow_parts.append({"mesh": win_mesh, "transform": Transform3D(Basis.from_euler(Vector3(0.0, -PI * 0.5, 0.0)), Vector3(-2.96, 1.90, wz)), "color": Color.WHITE})
	glow_parts.append({"mesh": win_mesh, "transform": Transform3D(Basis.IDENTITY, Vector3(-1.35, 1.90, 4.30)), "color": Color.WHITE})
	glow_parts.append({"mesh": win_mesh, "transform": Transform3D(Basis.IDENTITY, Vector3(1.35, 1.90, 4.30)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": mat_structure},
		{"parts": glow_parts, "material": mat_window},
	])


static func create_watchtower_node() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "NordicWatchtower"

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = build_watchtower_mesh()
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.1
	shape.height = 8.4
	col.shape = shape
	col.position = Vector3(0.0, 4.2, 0.0)
	body.add_child(col)

	var beacon := OmniLight3D.new()
	beacon.position = Vector3(0.0, 7.3, 0.0)
	beacon.light_color = Color(1.0, 0.68, 0.28)
	beacon.light_energy = 2.4
	beacon.omni_range = 14.0
	body.add_child(beacon)
	return body


static func build_watchtower_mesh() -> ArrayMesh:
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.85, 0.1, Color.BLACK, 0.0, true)
	var parts: Array[Dictionary] = []
	var stone := Color(0.26, 0.29, 0.34)
	var timber := Color(0.28, 0.19, 0.12)
	var snow := Color(0.84, 0.90, 0.96)

	var base_tower: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[
			Vector2(2.35, 0.0),
			Vector2(2.05, 0.8),
			Vector2(1.78, 4.6),
			Vector2(2.25, 5.1),
			Vector2(2.30, 6.2),
			Vector2(1.90, 6.2),
		],
		10,
		stone,
		timber
	)
	parts.append({"mesh": base_tower, "transform": Transform3D(Basis.IDENTITY, Vector3.ZERO), "color": Color.WHITE})

	var spire_roof: ArrayMesh = MeshMergerUtils.build_spire_segment(2.55, 2.75, 10, Vector3.ZERO, timber, snow)
	parts.append({"mesh": spire_roof, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 7.5, 0.0)), "color": Color.WHITE})

	var corner_post: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.14, 0.11, 2.4, 6, timber, snow)
	for i: int in range(6):
		var ang: float = (float(i) / 6.0) * TAU
		var px: float = cos(ang) * 1.92
		var pz: float = sin(ang) * 1.92
		parts.append({"mesh": corner_post, "transform": Transform3D(Basis.IDENTITY, Vector3(px, 6.3, pz)), "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)


static func _build_sloped_prism(
	w0: float, d0: float,
	w1: float, d1: float,
	height: float,
	bottom_col: Color,
	top_col: Color
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.Triangles)

	var hw0: float = w0 * 0.5
	var hd0: float = d0 * 0.5
	var hw1: float = w1 * 0.5
	var hd1: float = d1 * 0.5

	var b: Array[Vector3] = [
		Vector3(-hw0, 0.0, -hd0),
		Vector3(hw0, 0.0, -hd0),
		Vector3(hw0, 0.0, hd0),
		Vector3(-hw0, 0.0, hd0),
	]
	var t: Array[Vector3] = [
		Vector3(-hw1, height, -hd1),
		Vector3(hw1, height, -hd1),
		Vector3(hw1, height, hd1),
		Vector3(-hw1, height, hd1),
	]

	for i: int in range(4):
		var nxt: int = (i + 1) % 4
		_add_quad(st, b[i], b[nxt], t[nxt], t[i], bottom_col, bottom_col, top_col, top_col)

	_add_quad(st, t[0], t[1], t[2], t[3], top_col, top_col, top_col, top_col)

	st.index()
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func _build_pitched_roof(
	width: float,
	length: float,
	ridge_height: float,
	thickness: float,
	eave_col: Color,
	ridge_col: Color
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.Triangles)

	var hw: float = width * 0.5
	var hl: float = length * 0.5

	var l_front := Vector3(-hw, 0.0, hl)
	var l_back := Vector3(-hw, 0.0, -hl)
	var r_front := Vector3(hw, 0.0, hl)
	var r_back := Vector3(hw, 0.0, -hl)
	var top_front := Vector3(0.0, ridge_height, hl)
	var top_back := Vector3(0.0, ridge_height, -hl)

	# Левый и правый скаты крыши
	_add_quad(st, l_back, l_front, top_front, top_back, eave_col, eave_col, ridge_col, ridge_col)
	_add_quad(st, r_front, r_back, top_back, top_front, eave_col, eave_col, ridge_col, ridge_col)

	# Фронтоны спереди и сзади
	_add_tri(st, l_front, r_front, top_front, eave_col.darkened(0.25), eave_col.darkened(0.25), ridge_col.darkened(0.15))
	_add_tri(st, r_back, l_back, top_back, eave_col.darkened(0.25), eave_col.darkened(0.25), ridge_col.darkened(0.15))

	# Карнизная полка (подшивка)
	var l_front_in := Vector3(-hw, -thickness, hl)
	var l_back_in := Vector3(-hw, -thickness, -hl)
	var r_front_in := Vector3(hw, -thickness, hl)
	var r_back_in := Vector3(hw, -thickness, -hl)
	_add_quad(st, l_front, l_back, l_back_in, l_front_in, eave_col.darkened(0.3), eave_col.darkened(0.3), eave_col.darkened(0.3), eave_col.darkened(0.3))
	_add_quad(st, r_back, r_front, r_front_in, r_back_in, eave_col.darkened(0.3), eave_col.darkened(0.3), eave_col.darkened(0.3), eave_col.darkened(0.3))

	st.index()
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func _build_beveled_window(w: float, h: float, depth: float, warm_col: Color, core_col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PrimitiveType.Triangles)

	var hw: float = w * 0.5
	var hh: float = h * 0.5
	var center := Vector3(0.0, 0.0, depth)
	var corners: Array[Vector3] = [
		Vector3(-hw, -hh, 0.0),
		Vector3(hw, -hh, 0.0),
		Vector3(hw, hh, 0.0),
		Vector3(-hw, hh, 0.0),
	]
	for i: int in range(4):
		var nxt: int = (i + 1) % 4
		_add_tri(st, corners[i], corners[nxt], center, warm_col, warm_col, core_col)

	st.index()
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(Vector2(0.5, 1.0))
	st.add_vertex(c)


static func _add_quad(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	ca: Color, cb: Color, cc: Color, cd: Color
) -> void:
	st.set_color(ca)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)

	st.set_color(ca)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_color(cc)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)
	st.set_color(cd)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(d)
