class_name VillageLayoutBuilder
extends RefCounted
## Детерминированный строитель стартовой деревни (S0):
## скандинавские длинные дома (NordicLonghouseBuilder), сторожевая башня,
## каменные входные арки и жаровни (NordicArchitectureBuilder), кованые фонари и частокол.

const HOUSE_POSITIONS: Array[Vector3] = [
	Vector3(-12.5, 0.0, -10.5),
	Vector3(13.5, 0.0, -9.5),
	Vector3(-11.5, 0.0, 12.5),
	Vector3(12.5, 0.0, 11.5),
]


static func build_village(world_seed: int) -> Node3D:
	var root := Node3D.new()
	root.name = "VillageS0"
	var rng: RandomNumberGenerator = DeterministicRng.create_rng(world_seed + 303)

	var center_fire: Node3D = PropMeshFactory.create_campfire_node()
	center_fire.position = Vector3(3.5, 0.0, -2.5)
	root.add_child(center_fire)

	for i: int in range(HOUSE_POSITIONS.size()):
		var pos: Vector3 = HOUSE_POSITIONS[i]
		var house: StaticBody3D = NordicLonghouseBuilder.create_longhouse_node(world_seed + i)
		house.name = "Longhouse_%d" % i
		house.position = pos
		house.rotation.y = rng.randf_range(-0.28, 0.28)
		root.add_child(house)

	var watchtower: StaticBody3D = NordicLonghouseBuilder.create_watchtower_node()
	watchtower.name = "VillageWatchtower"
	watchtower.position = Vector3(0.0, 0.0, -16.5)
	root.add_child(watchtower)

	for side_dir: int in range(2):
		var gate: StaticBody3D = NordicArchitectureBuilder.create_stone_gate_arch(1.0)
		gate.name = "StoneGate_%d" % side_dir
		gate.position = Vector3(0.0, 0.0, 19.5 if side_dir == 0 else -22.5)
		root.add_child(gate)

		for bx: float in [-2.6, 2.6]:
			var brazier: Node3D = NordicArchitectureBuilder.create_iron_brazier()
			brazier.name = "GateBrazier_%d_%d" % [side_dir, 0 if bx < 0.0 else 1]
			brazier.position = gate.position + Vector3(bx, 0.0, 1.4 if side_dir == 0 else -1.4)
			root.add_child(brazier)

	var lantern_mesh: ArrayMesh = PropMeshFactory.create_village_lantern_mesh()
	for j: int in range(4):
		var angle: float = float(j) * (TAU * 0.25) + 0.4
		var lantern: Node3D = _create_lantern(Vector3(cos(angle) * 8.0, 0.0, sin(angle) * 8.0), angle, lantern_mesh)
		lantern.name = "Lantern_%d" % j
		root.add_child(lantern)

	var palisade: Node3D = _build_palisade_segments()
	root.add_child(palisade)
	return root


static func _create_lantern(pos: Vector3, yaw: float, lantern_mesh: ArrayMesh) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw + PI

	var post_inst := MeshInstance3D.new()
	post_inst.mesh = lantern_mesh
	root.add_child(post_inst)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.95, 0.60)
	light.light_color = Color(1.0, 0.78, 0.40)
	light.light_energy = 1.65
	light.omni_range = 8.5
	root.add_child(light)
	return root


static func _build_palisade_segments() -> Node3D:
	var palisade_root := Node3D.new()
	palisade_root.name = "VillagePalisade"
	var parts: Array[Dictionary] = []
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.93)
	var wood_dark := Color(0.24, 0.17, 0.12)
	var wood_snow := Color(0.70, 0.76, 0.84)

	var post_mesh: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[Vector2(0.15, 0.0), Vector2(0.13, 1.35), Vector2(0.11, 1.65), Vector2(0.02, 1.88)],
		7,
		wood_dark,
		wood_snow
	)
	var rail_mesh: ArrayMesh = ParametricMeshBuilder.build_lofted_tube(
		[Vector3(-1.1, 0.0, 0.0), Vector3(0.0, 0.04, 0.0), Vector3(1.1, 0.0, 0.0)],
		[0.065, 0.072, 0.065],
		6,
		wood_dark,
		wood_dark.lightened(0.12)
	)

	for s: int in range(12):
		var angle: float = (float(s) / 12.0) * TAU
		if absf(sin(angle * 2.0)) < 0.35:
			continue
		var px: float = cos(angle) * 18.5
		var pz: float = sin(angle) * 18.5
		var xf_post := Transform3D(Basis.IDENTITY, Vector3(px, 0.0, pz))
		parts.append({"mesh": post_mesh, "transform": xf_post, "color": Color.WHITE})

		var rail_xf := Transform3D(Basis.from_euler(Vector3(0.0, -angle + PI * 0.5, 0.0)), Vector3(px, 0.95, pz))
		parts.append({"mesh": rail_mesh, "transform": rail_xf, "color": Color.WHITE})

	var mi := MeshInstance3D.new()
	mi.mesh = MeshMergerUtils.merge_primitives(parts, mat)
	palisade_root.add_child(mi)
	return palisade_root
