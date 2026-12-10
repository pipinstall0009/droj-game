class_name TestParametricMeshAndCloth
extends GdUnitTestSuite
## Модульные тесты параметрического генератора мешей (ParametricMeshBuilder) и архитектуры (NordicArchitectureBuilder).


func test_parametric_mesh_builder_produces_valid_surfaces() -> void:
	var profile := PackedVector2Array([
		Vector2(0.4, 0.0),
		Vector2(0.5, 0.5),
		Vector2(0.2, 1.0),
	])
	var lathe: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(profile, 8, Color.WHITE, Color.BLUE)
	assert_int(lathe.get_surface_count()).is_equal(1)

	var spine := PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.5, 0.2), Vector3(0.0, 1.0, 0.0)])
	var radii := PackedFloat32Array([0.1, 0.08, 0.05])
	var tube: ArrayMesh = ParametricMeshBuilder.build_lofted_tube(spine, radii, 6, Color.WHITE, Color.GRAY)
	assert_int(tube.get_surface_count()).is_equal(1)

	var blade: ArrayMesh = ParametricMeshBuilder.build_blade_geometry(1.1, 0.14, 0.04, Color.SILVER, Color.CYAN, Color.GOLD)
	assert_int(blade.get_surface_count()).is_equal(1)


func test_nordic_architecture_and_cloth_nodes() -> void:
	var arch: Node3D = NordicArchitectureBuilder.build_nordic_gate_arch()
	assert_object(arch).is_not_null()
	assert_bool(arch.get_child_count() >= 1).is_true()
	arch.free()

	var brazier: Node3D = NordicArchitectureBuilder.build_iron_brazier()
	assert_object(brazier).is_not_null()
	assert_bool(brazier.get_child_count() >= 2).is_true()
	brazier.free()
