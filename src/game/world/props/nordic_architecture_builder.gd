class_name NordicArchitectureBuilder
extends RefCounted
## Сборщик высокодетализированной северной 3D-архитектуры (длинные дома, каменные арки, жаровни)
## на базе ParametricMeshBuilder и MeshMergerUtils.


static func build_nordic_gate_arch(
	span_width: float = 6.2,
	arch_height: float = 4.6,
	pillar_color: Color = Color(0.28, 0.31, 0.37),
	snow_color: Color = Color(0.86, 0.91, 0.97)
) -> Node3D:
	var root := Node3D.new()
	root.name = &"NordicGateArch"
	var parts: Array[Dictionary] = []

	var pillar_profile := PackedVector2Array([
		Vector2(0.75, 0.0),
		Vector2(0.62, 0.45),
		Vector2(0.52, arch_height * 0.6),
		Vector2(0.58, arch_height * 0.95),
		Vector2(0.70, arch_height),
	])
	var pillar_mesh: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		pillar_profile, 8, pillar_color.darkened(0.15), pillar_color.lightened(0.1)
	)
	parts.append({"mesh": pillar_mesh, "transform": Transform3D(Basis.IDENTITY, Vector3(-span_width * 0.5, 0.0, 0.0)), "color": Color.WHITE})
	parts.append({"mesh": pillar_mesh, "transform": Transform3D(Basis.IDENTITY, Vector3(span_width * 0.5, 0.0, 0.0)), "color": Color.WHITE})

	var arch_rib: ArrayMesh = ParametricMeshBuilder.build_arched_rib(span_width, arch_height * 0.55, 0.38, pillar_color, snow_color)
	parts.append({"mesh": arch_rib, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, arch_height * 0.85, 0.0)), "color": Color.WHITE})

	var keystone: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.32, 0.85, 4, Color(0.32, 0.78, 0.95), snow_color)
	parts.append({"mesh": keystone, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, arch_height * 1.4, 0.0)), "color": Color.WHITE})

	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.82, 0.08)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshMergerUtils.merge_primitives(parts, mat)
	mi.visibility_range_end = 135.0
	mi.visibility_range_end_margin = 12.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(mi)
	return root


static func build_iron_brazier(
	iron_color: Color = Color(0.22, 0.24, 0.28),
	ember_color: Color = Color(1.0, 0.55, 0.16)
) -> Node3D:
	var root := Node3D.new()
	root.name = &"NordicBrazier"
	var parts: Array[Dictionary] = []

	var bowl_profile := PackedVector2Array([
		Vector2(0.38, 0.0),
		Vector2(0.24, 0.25),
		Vector2(0.16, 0.85),
		Vector2(0.42, 1.05),
		Vector2(0.52, 1.25),
		Vector2(0.46, 1.28),
	])
	var stand_mesh: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		bowl_profile, 8, iron_color.darkened(0.2), iron_color.lightened(0.12)
	)
	parts.append({"mesh": stand_mesh, "transform": Transform3D.IDENTITY, "color": Color.WHITE})

	for i: int in range(4):
		var a: float = (float(i) / 4.0) * TAU + 0.4
		var spike: ArrayMesh = MeshMergerUtils.build_spire_segment(0.06, 0.28, 4, Vector3.ZERO, iron_color, ember_color)
		parts.append({
			"mesh": spike,
			"transform": Transform3D(Basis.from_euler(Vector3(0.35, a, 0.0)), Vector3(cos(a) * 0.46, 1.26, sin(a) * 0.46)),
			"color": Color.WHITE,
		})

	var metal_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.52, 0.65)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshMergerUtils.merge_primitives(parts, metal_mat)
	mi.visibility_range_end = 110.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	root.add_child(mi)

	var flame := MeshInstance3D.new()
	flame.mesh = MeshMergerUtils.build_spire_segment(0.24, 0.52, 6, Vector3(0.04, 0.0, 0.0), ember_color, Color(1.0, 0.94, 0.55))
	flame.material_override = MaterialKit.flat(Color.WHITE, 0.15, 0.0, ember_color, 3.0)
	flame.position = Vector3(0.0, 1.24, 0.0)
	root.add_child(flame)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 1.55, 0.0)
	light.light_color = ember_color
	light.light_energy = 1.65
	light.omni_range = 8.5
	root.add_child(light)
	return root
