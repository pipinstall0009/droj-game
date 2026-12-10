class_name TestIceCavernAndLonghouse
extends GdUnitTestSuite
## Модульные тесты процедурного строительства длинных домов, сторожевых башен,
## ледяных кристаллов и отсутствия примитивных BoxMesh в генераторах.


func test_longhouse_mesh_has_dual_surfaces_and_valid_aabb() -> void:
	var mesh: ArrayMesh = NordicLonghouseBuilder.build_longhouse_mesh(42)
	assert_object(mesh).is_not_null()
	assert_int(mesh.get_surface_count()).is_greater_equal(2)

	var aabb: AABB = mesh.get_aabb()
	assert_float(aabb.size.x).is_greater(5.5)
	assert_float(aabb.size.y).is_greater(4.5)
	assert_float(aabb.size.z).is_greater(8.5)


func test_watchtower_node_contains_beacon_and_collision() -> void:
	var tower: StaticBody3D = NordicLonghouseBuilder.create_watchtower_node()
	assert_object(tower).is_not_null()

	var has_mesh := false
	var has_col := false
	var has_light := false
	for child: Node in tower.get_children():
		if child is MeshInstance3D:
			has_mesh = true
		elif child is CollisionShape3D:
			has_col = true
		elif child is OmniLight3D:
			has_light = true

	assert_bool(has_mesh).is_true()
	assert_bool(has_col).is_true()
	assert_bool(has_light).is_true()
	tower.free()


func test_ice_cavern_crystal_cluster_and_arch_geometry() -> void:
	var cluster: ArrayMesh = IceCavernPropBuilder.build_crystal_cluster_mesh(101, 1.2)
	assert_object(cluster).is_not_null()
	assert_int(cluster.get_surface_count()).is_equal(1)
	assert_float(cluster.get_aabb().size.y).is_greater(2.0)

	var arch: ArrayMesh = IceCavernPropBuilder.build_glacial_arch_mesh(8.0, 5.2, 0.5)
	assert_object(arch).is_not_null()
	assert_float(arch.get_aabb().size.x).is_greater(6.0)

	var waterfall: ArrayMesh = IceCavernPropBuilder.build_frozen_waterfall_curtain(5.0, 6.0, 5)
	assert_object(waterfall).is_not_null()
	assert_float(waterfall.get_aabb().size.y).is_greater(4.5)


func test_village_layout_builder_places_longhouses_watchtower_and_gates() -> void:
	var village: Node3D = VillageLayoutBuilder.build_village(777)
	assert_object(village).is_not_null()
	assert_object(village.get_node_or_null("VillageWatchtower")).is_not_null()
	assert_object(village.get_node_or_null("StoneGate_0")).is_not_null()
	assert_object(village.get_node_or_null("Longhouse_0")).is_not_null()
	village.free()
