class_name TestMeshMergerAndProps
extends GdUnitTestSuite
## Модульные тесты процедурных составных мешей и генераторов биомов.


func test_biome_prop_generators_produce_valid_array_meshes() -> void:
	var tree: ArrayMesh = BiomePropGenerators.build_snow_pine_tree(0)
	var rock: ArrayMesh = BiomePropGenerators.build_granite_rock_cluster(1)
	var ruin: ArrayMesh = BiomePropGenerators.build_ruin_pillar_assembly(0)
	var snag: ArrayMesh = BiomePropGenerators.build_swamp_snag_assembly(0)
	var crystal: ArrayMesh = BiomePropGenerators.build_gorge_ice_crystal_cluster(0)
	var house: ArrayMesh = BiomePropGenerators.build_village_timber_house_mesh()
	var lantern: ArrayMesh = BiomePropGenerators.build_village_lantern_mesh()

	for mesh: ArrayMesh in [tree, rock, ruin, snag, crystal, house, lantern]:
		assert_object(mesh).is_not_null()
		assert_int(mesh.get_surface_count()).is_greater(0)
		var arrays: Array = mesh.surface_get_arrays(0)
		assert_int((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()).is_greater(12)
