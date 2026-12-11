class_name ZoneLandmarkBuilder
extends RefCounted
## Строитель 6 уникальных составных архитектурных ориентиров для каждого биома.

const LANDMARK_SPECS: Array[Dictionary] = [
	{"id": &"village", "name": "VillageObelisk", "pos": Vector2(0.0, -18.0), "color": Color(0.95, 0.80, 0.35), "height": 6.0},
	{"id": &"forest", "name": "ForestWatchtower", "pos": Vector2(0.0, -56.0), "color": Color(0.25, 0.85, 0.45), "height": 8.5},
	{"id": &"ruins", "name": "RuinArchway", "pos": Vector2(56.0, 0.0), "color": Color(0.65, 0.72, 0.90), "height": 7.0},
	{"id": &"swamp", "name": "SwampAltar", "pos": Vector2(0.0, 56.0), "color": Color(0.45, 0.92, 0.65), "height": 4.8},
	{"id": &"fields", "name": "FieldWindmill", "pos": Vector2(-56.0, 0.0), "color": Color(0.95, 0.72, 0.35), "height": 7.8},
	{"id": &"gorge", "name": "GorgeCitadelGate", "pos": Vector2(-54.0, -54.0), "color": Color(0.40, 0.88, 1.0), "height": 9.5},
]


## Строит составные ориентиры и возвращает их мировые позиции для карты и компаса.
static func build_landmarks(biome_model: BiomeLayoutModel) -> Dictionary[String, Variant]:
	var root := Node3D.new()
	root.name = "ZoneLandmarks"
	var positions: Array[Vector3] = []

	for spec: Dictionary in LANDMARK_SPECS:
		var p2: Vector2 = spec["pos"] as Vector2
		var y: float = biome_model.get_height_at(p2.x, p2.y)
		var world_pos := Vector3(p2.x, y, p2.y)
		positions.append(world_pos)

		var landmark: StaticBody3D = _build_landmark_by_id(
			StringName(spec["id"]),
			str(spec["name"]),
			world_pos,
			spec["color"] as Color,
			float(spec["height"])
		)
		root.add_child(landmark)

	return {"node": root, "positions": positions}


static func _build_landmark_by_id(
	lid: StringName,
	node_name: String,
	pos: Vector3,
	glow_color: Color,
	height: float
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos

	var mesh: ArrayMesh = null
	var col_radius: float = 1.4
	match lid:
		&"forest":
			mesh = _build_watchtower_mesh(glow_color, height)
			col_radius = 1.6
		&"ruins":
			mesh = _build_ruin_arch_mesh(glow_color, height)
			col_radius = 2.2
		&"swamp":
			mesh = _build_swamp_altar_mesh(glow_color, height)
			col_radius = 1.8
		&"fields":
			mesh = _build_windmill_mesh(glow_color, height)
			col_radius = 1.7
		&"gorge":
			mesh = _build_citadel_gate_mesh(glow_color, height)
			col_radius = 2.4
		_:
			mesh = _build_obelisk_mesh(glow_color, height)
			col_radius = 1.2

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	body.add_child(mi)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, height * 0.85, 0.0)
	light.light_color = glow_color
	light.light_energy = 1.8
	light.omni_range = 14.0
	body.add_child(light)

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = col_radius
	shape.height = height
	col.shape = shape
	col.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(col)
	return body


static func _build_obelisk_mesh(glow_color: Color, height: float) -> ArrayMesh:
	var stone_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.85)
	var glow_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, glow_color, 2.8)
	var stone_dark := Color(0.28, 0.31, 0.38)
	var stone_snow := Color(0.75, 0.81, 0.88)

	var parts: Array[Dictionary] = []
	var plinth: ArrayMesh = MeshMergerUtils.build_tapered_prism(1.35, 1.15, 0.75, 4, stone_dark, stone_snow)
	parts.append({"mesh": plinth, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, 0.375, 0.0)), "color": Color.WHITE})
	var shaft: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.72, 0.42, height - 1.5, 4, stone_dark, stone_snow)
	parts.append({"mesh": shaft, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, 0.75 + (height - 1.5) * 0.5, 0.0)), "color": Color.WHITE})
	var cap: ArrayMesh = MeshMergerUtils.build_spire_segment(0.45, 1.05, 4, Vector3.ZERO, stone_snow, glow_color)
	parts.append({"mesh": cap, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, height - 0.75, 0.0)), "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	var rune_ring: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.56, 0.52, 0.28, 4, glow_color, glow_color)
	glow_parts.append({"mesh": rune_ring, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, height * 0.65, 0.0)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": stone_mat},
		{"parts": glow_parts, "material": glow_mat},
	])


static func _build_watchtower_mesh(glow_color: Color, height: float) -> ArrayMesh:
	var wood_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.90)
	var glow_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, glow_color, 2.4)
	var wood_dark := Color(0.26, 0.18, 0.12)
	var snow_col := Color(0.82, 0.88, 0.95)

	var parts: Array[Dictionary] = []
	for sx: float in [-1.1, 1.1]:
		for sz: float in [-1.1, 1.1]:
			var leg: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.18, 0.12, height * 0.75, 6, wood_dark, wood_dark)
			parts.append({"mesh": leg, "transform": Transform3D(Basis.IDENTITY, Vector3(sx, height * 0.375, sz)), "color": Color.WHITE})

	var deck: ArrayMesh = MeshMergerUtils.build_tapered_prism(2.35, 2.15, 0.36, 4, wood_dark, snow_col)
	parts.append({"mesh": deck, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, height * 0.72, 0.0)), "color": Color.WHITE})

	var roof: ArrayMesh = MeshMergerUtils.build_spire_segment(2.2, 2.1, 4, Vector3.ZERO, wood_dark, snow_col)
	parts.append({"mesh": roof, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, height * 0.88, 0.0)), "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	var brazier: ArrayMesh = MeshMergerUtils.build_spire_segment(0.32, 0.65, 6, Vector3.ZERO, glow_color, Color.WHITE)
	glow_parts.append({"mesh": brazier, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.74, 0.0)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": wood_mat},
		{"parts": glow_parts, "material": glow_mat},
	])


static func _build_ruin_arch_mesh(glow_color: Color, height: float) -> ArrayMesh:
	var stone_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.88)
	var glow_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, glow_color, 2.6)
	var stone_col := Color(0.42, 0.45, 0.52)
	var frost_col := Color(0.75, 0.80, 0.88)

	var parts: Array[Dictionary] = []
	for sx: float in [-2.0, 2.0]:
		var col_mesh: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.65, 0.52, height * 0.82, 8, stone_col, frost_col)
		parts.append({"mesh": col_mesh, "transform": Transform3D(Basis.IDENTITY, Vector3(sx, height * 0.41, 0.0)), "color": Color.WHITE})

	var lintel: ArrayMesh = ParametricMeshBuilder.build_arched_rib(4.4, 1.4, 0.45, stone_col, frost_col)
	parts.append({"mesh": lintel, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.68, 0.0)), "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	var keystone: ArrayMesh = MeshMergerUtils.build_spire_segment(0.42, 1.1, 4, Vector3.ZERO, glow_color, Color.WHITE)
	glow_parts.append({"mesh": keystone, "transform": Transform3D(Basis.from_euler(Vector3(PI, 0.0, 0.0)), Vector3(0.0, height * 0.78, 0.0)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": stone_mat},
		{"parts": glow_parts, "material": glow_mat},
	])


static func _build_swamp_altar_mesh(glow_color: Color, height: float) -> ArrayMesh:
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.92)
	var glow_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, glow_color, 2.5)
	var mire_stone := Color(0.22, 0.28, 0.24)
	var moss := Color(0.32, 0.44, 0.30)

	var parts: Array[Dictionary] = []
	var dais: ArrayMesh = MeshMergerUtils.build_tapered_prism(2.1, 1.75, 0.65, 6, mire_stone, moss)
	parts.append({"mesh": dais, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.325, 0.0)), "color": Color.WHITE})

	for i: int in range(4):
		var a: float = (float(i) / 4.0) * TAU + 0.35
		var totem: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.28, 0.18, height * 0.75, 6, mire_stone, moss)
		parts.append({"mesh": totem, "transform": Transform3D(Basis.IDENTITY, Vector3(cos(a) * 1.45, height * 0.375, sin(a) * 1.45)), "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	var crystal: ArrayMesh = MeshMergerUtils.build_spire_segment(0.38, 1.6, 6, Vector3.ZERO, glow_color, Color.WHITE)
	glow_parts.append({"mesh": crystal, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.0)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": mat},
		{"parts": glow_parts, "material": glow_mat},
	])


static func _build_windmill_mesh(glow_color: Color, height: float) -> ArrayMesh:
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.90)
	var glow_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, glow_color, 2.2)
	var timber := Color(0.38, 0.30, 0.22)
	var snow := Color(0.84, 0.88, 0.94)

	var parts: Array[Dictionary] = []
	var body_tower: ArrayMesh = MeshMergerUtils.build_tapered_prism(1.55, 1.05, height * 0.78, 8, timber, snow)
	parts.append({"mesh": body_tower, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.39, 0.0)), "color": Color.WHITE})
	var cap: ArrayMesh = MeshMergerUtils.build_spire_segment(1.25, 1.85, 8, Vector3.ZERO, timber, snow)
	parts.append({"mesh": cap, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.78, 0.0)), "color": Color.WHITE})

	var blade_mesh: ArrayMesh = ParametricMeshBuilder.build_blade_geometry(4.2, 0.24, 0.06, timber, snow, timber)
	parts.append({"mesh": blade_mesh, "transform": Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 0.45)), Vector3(0.0, height * 0.68, 1.28)), "color": Color.WHITE})
	parts.append({"mesh": blade_mesh, "transform": Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 0.45 + PI * 0.5)), Vector3(0.0, height * 0.68, 1.28)), "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	var lantern: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.22, 0.28, 0.44, 6, glow_color, Color.WHITE)
	glow_parts.append({"mesh": lantern, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.45, 1.32)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": mat},
		{"parts": glow_parts, "material": glow_mat},
	])


static func _build_citadel_gate_mesh(glow_color: Color, height: float) -> ArrayMesh:
	var basalt_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.86, 0.15)
	var ice_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.16, 0.0, glow_color, 2.8)
	var basalt := Color(0.18, 0.22, 0.28)
	var frost := Color(0.55, 0.72, 0.88)

	var parts: Array[Dictionary] = []
	for sx: float in [-2.4, 2.4]:
		var bastion: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.95, 0.65, height * 0.88, 6, basalt, frost)
		parts.append({"mesh": bastion, "transform": Transform3D(Basis.IDENTITY, Vector3(sx, height * 0.44, 0.0)), "color": Color.WHITE})
		var spike: ArrayMesh = MeshMergerUtils.build_spire_segment(0.55, 2.2, 6, Vector3.ZERO, basalt, frost)
		parts.append({"mesh": spike, "transform": Transform3D(Basis.IDENTITY, Vector3(sx, height * 0.88, 0.0)), "color": Color.WHITE})

	var beam: ArrayMesh = ParametricMeshBuilder.build_arched_rib(5.4, 1.8, 0.55, basalt, frost)
	parts.append({"mesh": beam, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, height * 0.65, 0.0)), "color": Color.WHITE})

	var ice_parts: Array[Dictionary] = []
	for k: int in range(3):
		var offset_x: float = (float(k) - 1.0) * 1.15
		var shard: ArrayMesh = MeshMergerUtils.build_spire_segment(0.28, 2.1, 6, Vector3.ZERO, glow_color, Color.WHITE)
		ice_parts.append({"mesh": shard, "transform": Transform3D(Basis.IDENTITY, Vector3(offset_x, height * 0.84, 0.0)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": basalt_mat},
		{"parts": ice_parts, "material": ice_mat},
	])
