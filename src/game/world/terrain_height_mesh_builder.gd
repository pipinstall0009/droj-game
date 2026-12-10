class_name TerrainHeightMeshBuilder
extends RefCounted
## Строитель 3D-рельефа по BiomeLayoutModel с аналитическими нормалями,
## шейдерным смешиванием снега/породы и коллизией ConcavePolygonShape3D.

const GRID_RES: int = 72
const EXTENT_M: float = 220.0


## Создаёт StaticBody3D с мешем рельефа, кастомным шейдером снега и физической коллизией.
static func build_terrain_node(biome_model: BiomeLayoutModel) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "ProceduralTerrain"

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(MaterialKit.create_snow_terrain_material())

	var step: float = (EXTENT_M * 2.0) / float(GRID_RES)
	for gz: int in range(GRID_RES):
		for gx: int in range(GRID_RES):
			var x0: float = -EXTENT_M + float(gx) * step
			var z0: float = -EXTENT_M + float(gz) * step
			var x1: float = x0 + step
			var z1: float = z0 + step

			_emit_vertex(st, biome_model, x0, z0)
			_emit_vertex(st, biome_model, x1, z0)
			_emit_vertex(st, biome_model, x0, z1)

			_emit_vertex(st, biome_model, x1, z0)
			_emit_vertex(st, biome_model, x1, z1)
			_emit_vertex(st, biome_model, x0, z1)

	var terrain_mesh: ArrayMesh = st.commit()
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "TerrainMesh"
	mesh_inst.mesh = terrain_mesh
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	col.name = "TerrainCollision"
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(terrain_mesh.get_faces())
	col.shape = shape
	body.add_child(col)
	return body


static func _emit_vertex(st: SurfaceTool, biome_model: BiomeLayoutModel, x: float, z: float) -> void:
	var y: float = biome_model.get_height_at(x, z)
	var n: Vector3 = biome_model.get_normal_at(x, z)
	var zone: BiomeLayoutModel.Zone = biome_model.get_zone_at(x, z)
	st.set_color(_zone_ground_color(zone))
	st.set_normal(n)
	st.add_vertex(Vector3(x, y, z))


static func _zone_ground_color(zone: BiomeLayoutModel.Zone) -> Color:
	match zone:
		BiomeLayoutModel.Zone.VILLAGE:
			return Color(0.76, 0.80, 0.86)
		BiomeLayoutModel.Zone.FOREST:
			return Color(0.56, 0.68, 0.65)
		BiomeLayoutModel.Zone.RUINS:
			return Color(0.58, 0.60, 0.66)
		BiomeLayoutModel.Zone.SWAMP:
			return Color(0.42, 0.50, 0.44)
		BiomeLayoutModel.Zone.FIELDS:
			return Color(0.72, 0.72, 0.64)
		BiomeLayoutModel.Zone.GORGE:
			return Color(0.46, 0.56, 0.68)
		_:
			return Color(0.35, 0.40, 0.48)
