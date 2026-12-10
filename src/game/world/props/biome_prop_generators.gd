class_name BiomePropGenerators
extends RefCounted
## Генератор составных многокомпонентных процедурных 3D-мешей для всех биомов и деревни.
## Каждый объект собирается из 8-20+ геометрических элементов с вершинным затенением.


## Заснеженная северная ель: корневища, конический ствол, 4 яруса лапника со снежными шапками.
static func build_snow_pine_tree(variant: int = 0) -> ArrayMesh:
	var parts: Array[Dictionary] = []
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.92)
	var bark_dark := Color(0.24, 0.16, 0.11)
	var bark_light := Color(0.32, 0.22, 0.15)
	var pine_deep := Color(0.11, 0.24, 0.16)
	var pine_mid := Color(0.16, 0.34, 0.23)
	var snow_col := Color(0.84, 0.90, 0.96)

	var trunk: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.26, 0.08, 4.4, 7, bark_dark, bark_light)
	parts.append({"mesh": trunk, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 2.2, 0.0)), "color": Color.WHITE})

	for r: int in range(4):
		var angle: float = float(r) * (TAU * 0.25) + float(variant) * 0.35
		var root_mesh: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.16, 0.05, 0.75, 5, bark_dark, bark_dark)
		var root_basis := Basis.from_euler(Vector3(0.0, angle, 0.85))
		var root_pos := Vector3(cos(angle) * 0.22, 0.18, sin(angle) * 0.22)
		parts.append({"mesh": root_mesh, "transform": Transform3D(root_basis, root_pos), "color": Color.WHITE})

	var tier_heights: Array[float] = [1.45, 2.35, 3.25, 4.05]
	var tier_radii: Array[float] = [1.45, 1.18, 0.88, 0.56]
	var tier_cones: Array[float] = [1.35, 1.20, 1.05, 0.95]

	for i: int in range(tier_heights.size()):
		var yaw: float = float(i) * 0.52 + float(variant) * 0.4
		var bough: ArrayMesh = MeshMergerUtils.build_spire_segment(
			tier_radii[i], tier_cones[i], 7, Vector3.ZERO, pine_deep, pine_mid
		)
		var bough_xf := Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), Vector3(0.0, tier_heights[i], 0.0))
		parts.append({"mesh": bough, "transform": bough_xf, "color": Color.WHITE})

		var snow_cap: ArrayMesh = MeshMergerUtils.build_spire_segment(
			tier_radii[i] * 0.86, tier_cones[i] * 0.78, 7, Vector3.ZERO, snow_col * 0.92, snow_col
		)
		var cap_xf := Transform3D(Basis.from_euler(Vector3(0.0, yaw + 0.15, 0.0)), Vector3(0.0, tier_heights[i] + 0.22, 0.0))
		parts.append({"mesh": snow_cap, "transform": cap_xf, "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)


## Многосоставной каменный валун со снежной присыпкой и мелкими осколками у основания.
static func build_granite_rock_cluster(variant: int = 0) -> ArrayMesh:
	var parts: Array[Dictionary] = []
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.94)
	var rock_dark := Color(0.32, 0.35, 0.41)
	var rock_snow := Color(0.76, 0.82, 0.89)

	var main_rock: ArrayMesh = MeshMergerUtils.build_faceted_rock(
		Vector3(0.95, 0.72, 0.82), 101 + variant * 17, rock_dark, rock_snow
	)
	parts.append({"mesh": main_rock, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, 0.0)), "color": Color.WHITE})

	var sub_rock: ArrayMesh = MeshMergerUtils.build_faceted_rock(
		Vector3(0.52, 0.42, 0.48), 211 + variant * 23, rock_dark * 0.95, rock_snow * 0.92
	)
	var sub_xf := Transform3D(Basis.from_euler(Vector3(0.1, 0.8, -0.15)), Vector3(0.68, 0.20, 0.35))
	parts.append({"mesh": sub_rock, "transform": sub_xf, "color": Color.WHITE})

	var shard: ArrayMesh = MeshMergerUtils.build_spire_segment(0.28, 0.55, 5, Vector3(0.08, 0.0, 0.04), rock_dark, rock_snow)
	var shard_xf := Transform3D(Basis.from_euler(Vector3(0.25, -0.5, 0.2)), Vector3(-0.55, 0.05, -0.35))
	parts.append({"mesh": shard, "transform": shard_xf, "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)


## Составные руины: ступенчатый пьедестал, каннелированная обломанная колонна, упавший капитель и обломки.
static func build_ruin_pillar_assembly(variant: int = 0) -> ArrayMesh:
	var parts: Array[Dictionary] = []
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.88)
	var stone_base := Color(0.38, 0.41, 0.48)
	var stone_frost := Color(0.72, 0.77, 0.84)

	var plinth_lower: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.92, 0.86, 0.35, 4, stone_base, stone_base)
	parts.append({"mesh": plinth_lower, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, 0.175, 0.0)), "color": Color.WHITE})

	var plinth_upper: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.70, 0.65, 0.28, 4, stone_base, stone_frost)
	parts.append({"mesh": plinth_upper, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, 0.49, 0.0)), "color": Color.WHITE})

	var shaft_h: float = 2.6 if variant % 2 == 0 else 1.85
	var shaft: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.42, 0.36, shaft_h, 10, stone_base, stone_frost, 0.08)
	parts.append({"mesh": shaft, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.63 + shaft_h * 0.5, 0.0)), "color": Color.WHITE})

	var crown_shard: ArrayMesh = MeshMergerUtils.build_spire_segment(0.36, 0.58, 6, Vector3(0.12, 0.0, -0.06), stone_base, stone_frost)
	parts.append({"mesh": crown_shard, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.63 + shaft_h - 0.05, 0.0)), "color": Color.WHITE})

	var fallen_drum: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.38, 0.35, 0.85, 8, stone_base, stone_frost)
	var drum_xf := Transform3D(Basis.from_euler(Vector3(1.42, 0.6, 0.25)), Vector3(0.95, 0.36, 0.55))
	parts.append({"mesh": fallen_drum, "transform": drum_xf, "color": Color.WHITE})

	var rubble: ArrayMesh = MeshMergerUtils.build_faceted_rock(Vector3(0.45, 0.26, 0.38), 313 + variant, stone_base, stone_frost)
	parts.append({"mesh": rubble, "transform": Transform3D(Basis.IDENTITY, Vector3(-0.75, 0.14, 0.62)), "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)


## Скрюченная болотная коряга с ветвями и пучками тростника.
static func build_swamp_snag_assembly(variant: int = 0) -> ArrayMesh:
	var parts: Array[Dictionary] = []
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.94)
	var wood_wet := Color(0.19, 0.17, 0.14)
	var moss_tint := Color(0.24, 0.33, 0.22)
	var reed_col := Color(0.36, 0.38, 0.24)

	var main_trunk: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.28, 0.11, 2.8, 6, wood_wet, moss_tint, 0.45)
	var trunk_xf := Transform3D(Basis.from_euler(Vector3(0.14, float(variant) * 0.5, -0.18)), Vector3(0.0, 1.35, 0.0))
	parts.append({"mesh": main_trunk, "transform": trunk_xf, "color": Color.WHITE})

	for b: int in range(3):
		var yaw: float = float(b) * 2.1 + 0.4
		var branch: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.11, 0.03, 1.45, 5, wood_wet, moss_tint)
		var br_basis := Basis.from_euler(Vector3(0.55, yaw, 0.35))
		var br_pos := Vector3(cos(yaw) * 0.32, 1.65 + float(b) * 0.32, sin(yaw) * 0.32)
		parts.append({"mesh": branch, "transform": Transform3D(br_basis, br_pos), "color": Color.WHITE})

	for k: int in range(5):
		var a: float = float(k) * (TAU / 5.0) + 0.2
		var reed: ArrayMesh = MeshMergerUtils.build_spire_segment(0.04, 1.15 + float(k % 2) * 0.25, 4, Vector3(0.08, 0.0, 0.05), wood_wet, reed_col)
		var reed_pos := Vector3(cos(a) * 0.55, 0.0, sin(a) * 0.55)
		parts.append({"mesh": reed, "transform": Transform3D(Basis.IDENTITY, reed_pos), "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)


## Ледяной кристаллический кластер ущелья: базальтовое основание + пучок гексагональных кристаллов.
static func build_gorge_ice_crystal_cluster(variant: int = 0) -> ArrayMesh:
	var crystal_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.18, 0.1, Color(0.25, 0.62, 0.88), 0.75)
	var basalt_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.92)

	var basalt_parts: Array[Dictionary] = []
	var base_rock: ArrayMesh = MeshMergerUtils.build_faceted_rock(
		Vector3(0.88, 0.36, 0.82), 501 + variant * 13, Color(0.18, 0.20, 0.26), Color(0.45, 0.54, 0.65)
	)
	basalt_parts.append({"mesh": base_rock, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.18, 0.0)), "color": Color.WHITE})

	var crystal_parts: Array[Dictionary] = []
	var ice_base := Color(0.32, 0.70, 0.95)
	var ice_tip := Color(0.84, 0.96, 1.0)
	var spire_specs: Array[Dictionary] = [
		{"r": 0.26, "h": 2.45, "tilt": Vector3(0.08, 0.2, -0.06), "pos": Vector3(0.0, 0.25, 0.0)},
		{"r": 0.18, "h": 1.65, "tilt": Vector3(0.32, 1.2, 0.18), "pos": Vector3(0.28, 0.20, 0.14)},
		{"r": 0.16, "h": 1.40, "tilt": Vector3(-0.28, 2.5, -0.22), "pos": Vector3(-0.26, 0.18, -0.18)},
		{"r": 0.14, "h": 1.15, "tilt": Vector3(0.24, -0.9, -0.35), "pos": Vector3(-0.18, 0.16, 0.28)},
	]
	for spec: Dictionary in spire_specs:
		var spire: ArrayMesh = MeshMergerUtils.build_spire_segment(
			float(spec["r"]), float(spec["h"]), 6, Vector3.ZERO, ice_base, ice_tip
		)
		var xf := Transform3D(Basis.from_euler(spec["tilt"] as Vector3), spec["pos"] as Vector3)
		crystal_parts.append({"mesh": spire, "transform": xf, "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": basalt_parts, "material": basalt_mat},
		{"parts": crystal_parts, "material": crystal_mat},
	])


## Многокомпонентный северный дом для деревни S0: каменный цоколь, сруб с угловыми балками,
## двускатная крыша со снежным покровом, дымоход и светящиеся окна.
static func build_village_timber_house_mesh() -> ArrayMesh:
	return NordicLonghouseBuilder.build_longhouse_mesh(0)


## Составной уличный фонарь с кованым кронштейном и светящейся колбой.
static func build_village_lantern_mesh() -> ArrayMesh:
	var iron_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.55, 0.65)
	var bulb_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, Color(1.0, 0.78, 0.36), 2.8)

	var iron_parts: Array[Dictionary] = []
	var iron_col := Color(0.18, 0.20, 0.24)
	var base_plinth: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.24, 0.16, 0.45, 6, iron_col, iron_col)
	iron_parts.append({"mesh": base_plinth, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.225, 0.0)), "color": Color.WHITE})

	var pole: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.10, 0.07, 3.0, 6, iron_col, iron_col)
	iron_parts.append({"mesh": pole, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.95, 0.0)), "color": Color.WHITE})

	var arm: ArrayMesh = ParametricMeshBuilder.build_lofted_tube(
		[Vector3(0.0, 3.32, 0.0), Vector3(0.0, 3.44, 0.32), Vector3(0.0, 3.32, 0.62)],
		[0.055, 0.048, 0.040],
		6,
		iron_col,
		iron_col.lightened(0.2)
	)
	iron_parts.append({"mesh": arm, "transform": Transform3D(Basis.IDENTITY, Vector3.ZERO), "color": Color.WHITE})

	var cap: ArrayMesh = MeshMergerUtils.build_spire_segment(0.24, 0.22, 6, Vector3.ZERO, iron_col, iron_col)
	iron_parts.append({"mesh": cap, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 3.22, 0.60)), "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	var bulb: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.13, 0.16, 0.30, 6, Color(1.0, 0.76, 0.34), Color(1.0, 0.88, 0.56))
	glow_parts.append({"mesh": bulb, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 3.04, 0.60)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": iron_parts, "material": iron_mat},
		{"parts": glow_parts, "material": bulb_mat},
	])
