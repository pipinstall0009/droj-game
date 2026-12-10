class_name PropMeshFactory
extends RefCounted
## Единая фабрика составных процедурных мешей и интерактивных костров для стримера чанков.


static func create_tree_mesh(variant: int = 0) -> ArrayMesh:
	return BiomePropGenerators.build_snow_pine_tree(variant)


static func create_rock_mesh(variant: int = 0) -> ArrayMesh:
	return BiomePropGenerators.build_granite_rock_cluster(variant)


static func create_ruin_mesh(variant: int = 0) -> ArrayMesh:
	return BiomePropGenerators.build_ruin_pillar_assembly(variant)


static func create_swamp_snag_mesh(variant: int = 0) -> ArrayMesh:
	return BiomePropGenerators.build_swamp_snag_assembly(variant)


static func create_ice_crystal_mesh(variant: int = 0) -> ArrayMesh:
	return BiomePropGenerators.build_gorge_ice_crystal_cluster(variant)


static func create_village_house_mesh() -> ArrayMesh:
	return BiomePropGenerators.build_village_timber_house_mesh()


static func create_village_lantern_mesh() -> ArrayMesh:
	return BiomePropGenerators.build_village_lantern_mesh()


## Создаёт интерактивный узел костра (источник света, тепла и крафта).
static func create_campfire_node() -> Node3D:
	return CampfireStation.new()
