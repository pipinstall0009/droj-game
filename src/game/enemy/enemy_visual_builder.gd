class_name EnemyVisualBuilder
extends RefCounted
## Строитель артикулированных составных 3D-ригов врагов по 5 архетипам:
## Разведчик, Крушитель, Ледяной Стрелок, Морозная Гончая и Босс Страж Мороза.
## Использует исключительно параметрическую геометрию ParametricMeshBuilder/MeshMergerUtils,
## без BoxMesh-примитивов, с интеграцией QuadrupedProceduralAnimator, BossWardenAnimator и WeaponTrailRibbon.


static func build_enemy_rig(root: Node3D, stats: ActorStatsDef) -> Dictionary[String, Node3D]:
	if stats.actor_id == &"enemy_wolf":
		return _build_quadruped_wolf_rig(root, stats)
	if stats.actor_id == &"enemy_archer":
		return _build_archer_rig(root, stats)

	var is_boss: bool = stats.actor_id == &"enemy_frost_warden"
	var is_bruiser: bool = stats.actor_id == &"enemy_bruiser"
	var scale_mult: float = 1.45 if is_boss else (1.18 if is_bruiser else 0.92)

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var torso := MeshInstance3D.new()
	torso.name = "TorsoChassis"
	torso.mesh = _build_chassis_mesh(stats.body_color, stats.eye_color, scale_mult, is_boss, is_bruiser)
	body_pivot.add_child(torso)

	var weapon_arm := Node3D.new()
	weapon_arm.name = "WeaponArmPivot"
	weapon_arm.position = Vector3(0.54 * scale_mult, 1.05 * scale_mult, -0.10 * scale_mult)
	body_pivot.add_child(weapon_arm)

	var weapon_mi := MeshInstance3D.new()
	weapon_mi.name = "WeaponMesh"
	weapon_mi.mesh = _build_enemy_weapon_mesh(stats.eye_color, scale_mult, is_boss)
	weapon_arm.add_child(weapon_mi)

	var left_arm := Node3D.new()
	left_arm.name = "LeftArmPivot"
	left_arm.position = Vector3(-0.54 * scale_mult, 1.05 * scale_mult, -0.10 * scale_mult)
	body_pivot.add_child(left_arm)

	var left_mi := MeshInstance3D.new()
	left_mi.name = "ShieldArmMesh"
	left_mi.mesh = _build_shield_arm_mesh(stats.body_color, scale_mult, is_bruiser or is_boss)
	left_arm.add_child(left_mi)

	var visor_anim := FacialAndVisorAnimator.new()
	visor_anim.name = "VisorAnimator"
	visor_anim.base_eye_color = stats.eye_color
	body_pivot.add_child(visor_anim)

	if is_boss:
		var trail := WeaponTrailRibbon.new()
		trail.name = "BossWeaponTrail"
		trail.base_color = stats.eye_color
		trail.tip_color = Color(0.90, 0.98, 1.0)
		trail.ribbon_lifetime = 0.28
		weapon_arm.add_child(trail)

		var crown_pivot := Node3D.new()
		crown_pivot.name = "BossIceCrown"
		crown_pivot.position = Vector3(0.0, 1.85 * scale_mult, 0.0)
		body_pivot.add_child(crown_pivot)
		for c: int in range(6):
			var ang: float = (float(c) / 6.0) * TAU
			var shard := MeshInstance3D.new()
			shard.mesh = MeshMergerUtils.build_spire_segment(0.07 * scale_mult, 0.34 * scale_mult, 5, Vector3.ZERO, stats.eye_color, Color.WHITE)
			shard.position = Vector3(cos(ang) * 0.45 * scale_mult, 0.0, sin(ang) * 0.45 * scale_mult)
			crown_pivot.add_child(shard)

		var boss_anim := BossWardenAnimator.new()
		boss_anim.name = "BossWardenAnimator"
		body_pivot.add_child(boss_anim)
		boss_anim.bind_rig(body_pivot, weapon_arm, left_arm, crown_pivot, trail)

	return {
		"body_pivot": body_pivot,
		"weapon_arm": weapon_arm,
		"left_arm": left_arm,
	}


static func _build_archer_rig(root: Node3D, stats: ActorStatsDef) -> Dictionary[String, Node3D]:
	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var armor_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.55, 0.45, Color.BLACK, 0.0, true)
	var glow_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, stats.eye_color, 2.5, true)

	var parts: Array[Dictionary] = []
	var dark_col: Color = stats.body_color.darkened(0.28)
	var trim_col: Color = stats.body_color.lightened(0.25)

	var cloak: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[Vector2(0.36, 0.0), Vector2(0.28, 0.45), Vector2(0.22, 0.85)],
		10,
		dark_col,
		stats.body_color
	)
	parts.append({"mesh": cloak, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.22, 0.0)), "color": Color.WHITE})

	var chest: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[Vector2(0.22, 0.0), Vector2(0.30, 0.26), Vector2(0.28, 0.48), Vector2(0.18, 0.54)],
		10,
		stats.body_color,
		trim_col
	)
	parts.append({"mesh": chest, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.90, 0.0)), "color": Color.WHITE})

	var hood: ArrayMesh = MeshMergerUtils.build_spire_segment(0.24, 0.42, 8, Vector3(0.0, 0.0, 0.06), dark_col, trim_col)
	parts.append({"mesh": hood, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.38, 0.0)), "color": Color.WHITE})

	var quiver: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[Vector2(0.06, 0.0), Vector2(0.09, 0.48), Vector2(0.11, 0.56)],
		8,
		Color(0.26, 0.18, 0.12),
		trim_col
	)
	parts.append({"mesh": quiver, "transform": Transform3D(Basis.from_euler(Vector3(0.0, 0.0, 0.35)), Vector3(-0.18, 1.02, 0.24)), "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	var eye_slit: ArrayMesh = ParametricMeshBuilder.build_arched_rib(0.24, 0.04, 0.03, 6, stats.eye_color, Color.WHITE)
	glow_parts.append({"mesh": eye_slit, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.48, -0.18)), "color": Color.WHITE})

	var body_mi := MeshInstance3D.new()
	body_mi.mesh = MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": armor_mat},
		{"parts": glow_parts, "material": glow_mat},
	])
	body_pivot.add_child(body_mi)

	var weapon_arm := Node3D.new()
	weapon_arm.name = "WeaponArmPivot"
	weapon_arm.position = Vector3(-0.32, 1.16, -0.25)
	body_pivot.add_child(weapon_arm)

	var bow_mi := MeshInstance3D.new()
	bow_mi.mesh = _build_recurve_bow_mesh(stats.eye_color)
	weapon_arm.add_child(bow_mi)

	var left_arm := Node3D.new()
	left_arm.name = "LeftArmPivot"
	left_arm.position = Vector3(0.32, 1.16, -0.15)
	body_pivot.add_child(left_arm)

	return {
		"body_pivot": body_pivot,
		"weapon_arm": weapon_arm,
		"left_arm": left_arm,
	}


static func _build_quadruped_wolf_rig(root: Node3D, stats: ActorStatsDef) -> Dictionary[String, Node3D]:
	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var metal_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.42, 0.65, Color.BLACK, 0.0, true)
	var glow_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, stats.eye_color, 2.6, true)

	var parts: Array[Dictionary] = []
	var dark_col: Color = stats.body_color.darkened(0.30)
	var trim_col: Color = stats.body_color.lightened(0.22)

	var spine_curve: Array[Vector3] = [
		Vector3(0.0, 0.58, 0.56),
		Vector3(0.0, 0.63, 0.20),
		Vector3(0.0, 0.68, -0.20),
		Vector3(0.0, 0.76, -0.56),
	]
	var spine_radii: Array[float] = [0.18, 0.22, 0.28, 0.22]
	var torso_mesh: ArrayMesh = ParametricMeshBuilder.build_lofted_tube(spine_curve, spine_radii, 10, dark_col, trim_col)
	parts.append({"mesh": torso_mesh, "transform": Transform3D(Basis.IDENTITY, Vector3.ZERO), "color": Color.WHITE})

	var snout: ArrayMesh = MeshMergerUtils.build_spire_segment(0.20, 0.48, 7, Vector3.ZERO, stats.body_color, trim_col)
	parts.append({"mesh": snout, "transform": Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), Vector3(0.0, 0.72, -0.58)), "color": Color.WHITE})

	for sx: float in [-0.14, 0.14]:
		var ear: ArrayMesh = MeshMergerUtils.build_spire_segment(0.06, 0.22, 5, Vector3.ZERO, dark_col, trim_col)
		parts.append({"mesh": ear, "transform": Transform3D(Basis.from_euler(Vector3(0.2, 0.0, sx * 1.5)), Vector3(sx, 0.88, -0.52)), "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	for ex: float in [-0.09, 0.09]:
		var eye: ArrayMesh = MeshMergerUtils.build_spire_segment(0.04, 0.08, 4, Vector3.ZERO, stats.eye_color, Color.WHITE)
		glow_parts.append({"mesh": eye, "transform": Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), Vector3(ex, 0.78, -0.78)), "color": Color.WHITE})

	var wolf_mi := MeshInstance3D.new()
	wolf_mi.mesh = MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": metal_mat},
		{"parts": glow_parts, "material": glow_mat},
	])
	body_pivot.add_child(wolf_mi)

	# 4 артикулированных ноги для QuadrupedProceduralAnimator
	var leg_mesh: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[Vector2(0.04, 0.0), Vector2(0.06, 0.28), Vector2(0.09, 0.56)],
		8,
		dark_col,
		stats.body_color
	)
	var legs: Dictionary[String, Node3D] = {}
	var leg_offsets: Dictionary[String, Vector3] = {
		"fl": Vector3(-0.22, 0.58, -0.42),
		"fr": Vector3(0.22, 0.58, -0.42),
		"bl": Vector3(-0.22, 0.58, 0.42),
		"br": Vector3(0.22, 0.58, 0.42),
	}
	for key: String in leg_offsets.keys():
		var leg_pivot := Node3D.new()
		leg_pivot.name = "LegPivot_%s" % key
		leg_pivot.position = leg_offsets[key]
		body_pivot.add_child(leg_pivot)
		var lmi := MeshInstance3D.new()
		lmi.mesh = leg_mesh
		lmi.position = Vector3(0.0, -0.56, 0.0)
		leg_pivot.add_child(lmi)
		legs[key] = leg_pivot

	var tail_pivot := Node3D.new()
	tail_pivot.name = "TailPivot"
	tail_pivot.position = Vector3(0.0, 0.66, 0.55)
	body_pivot.add_child(tail_pivot)
	var tail_mi := MeshInstance3D.new()
	tail_mi.mesh = MeshMergerUtils.build_spire_segment(0.07, 0.52, 6, Vector3.ZERO, trim_col, stats.eye_color)
	tail_mi.rotation.x = 1.15
	tail_pivot.add_child(tail_mi)

	var quad_anim := QuadrupedProceduralAnimator.new()
	quad_anim.name = "QuadrupedAnimator"
	body_pivot.add_child(quad_anim)
	quad_anim.bind_rig(body_pivot, legs["fl"], legs["fr"], legs["bl"], legs["br"], tail_pivot)

	var weapon_arm := Node3D.new()
	weapon_arm.name = "WeaponArmPivot"
	weapon_arm.position = Vector3(0.0, 0.65, -0.55)
	body_pivot.add_child(weapon_arm)

	return {
		"body_pivot": body_pivot,
		"weapon_arm": weapon_arm,
		"left_arm": null,
	}


static func _build_recurve_bow_mesh(glow_color: Color) -> ArrayMesh:
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.25, 0.3, glow_color, 1.4, true)
	var spine: Array[Vector3] = [
		Vector3(0.0, -0.58, -0.18),
		Vector3(0.0, -0.34, -0.05),
		Vector3(0.0, 0.0, 0.02),
		Vector3(0.0, 0.34, -0.05),
		Vector3(0.0, 0.58, -0.18),
	]
	var radii: Array[float] = [0.018, 0.032, 0.044, 0.032, 0.018]
	return ParametricMeshBuilder.build_lofted_tube(spine, radii, 8, Color(0.25, 0.35, 0.45), glow_color, mat)


static func _build_chassis_mesh(
	body_color: Color,
	eye_color: Color,
	scale_mult: float,
	is_boss: bool,
	is_bruiser: bool
) -> ArrayMesh:
	var armor_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.45, 0.55, Color.BLACK, 0.0, true)
	var glow_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, eye_color, 2.6, true)

	var parts: Array[Dictionary] = []
	var dark_metal: Color = body_color.darkened(0.32)
	var trim_metal: Color = body_color.lightened(0.22)

	var torso_profile: Array[Vector2] = [
		Vector2(0.28 * scale_mult, 0.32 * scale_mult),
		Vector2(0.33 * scale_mult, 0.55 * scale_mult),
		Vector2((0.50 if is_bruiser or is_boss else 0.40) * scale_mult, 1.12 * scale_mult),
		Vector2(0.34 * scale_mult, 1.34 * scale_mult),
	]
	var torso: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(torso_profile, 10, dark_metal, trim_metal)
	parts.append({"mesh": torso, "transform": Transform3D(Basis.IDENTITY, Vector3.ZERO), "color": Color.WHITE})

	var pauldron: ArrayMesh = ParametricMeshBuilder.build_pauldron_armor(0.24 * scale_mult, 0.28 * scale_mult, dark_metal, trim_metal)
	parts.append({"mesh": pauldron, "transform": Transform3D(Basis.IDENTITY, Vector3(0.42 * scale_mult, 1.18 * scale_mult, 0.0)), "color": Color.WHITE})
	parts.append({"mesh": pauldron, "transform": Transform3D(Basis.from_euler(Vector3(0.0, PI, 0.0)), Vector3(-0.42 * scale_mult, 1.18 * scale_mult, 0.0)), "color": Color.WHITE})

	var helm: ArrayMesh = ParametricMeshBuilder.build_horned_helm(0.22 * scale_mult, 0.34 * scale_mult, dark_metal, trim_metal, is_boss or is_bruiser)
	parts.append({"mesh": helm, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.40 * scale_mult, -0.02 * scale_mult)), "color": Color.WHITE})

	for sx: float in [-0.22, 0.22]:
		var leg: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
			[Vector2(0.09 * scale_mult, 0.0), Vector2(0.13 * scale_mult, 0.26 * scale_mult), Vector2(0.15 * scale_mult, 0.50 * scale_mult)],
			8,
			dark_metal,
			body_color
		)
		parts.append({"mesh": leg, "transform": Transform3D(Basis.IDENTITY, Vector3(sx * scale_mult, 0.0, 0.0)), "color": Color.WHITE})

	if is_boss:
		for c: int in range(5):
			var angle: float = (float(c) - 2.0) * 0.42
			var horn: ArrayMesh = MeshMergerUtils.build_spire_segment(0.07 * scale_mult, 0.48 * scale_mult, 5, Vector3.ZERO, trim_metal, Color(0.80, 0.95, 1.0))
			var h_xf := Transform3D(Basis.from_euler(Vector3(-0.2, 0.0, angle)), Vector3(sin(angle) * 0.18 * scale_mult, 1.62 * scale_mult, 0.0))
			parts.append({"mesh": horn, "transform": h_xf, "color": Color.WHITE})

	var glow_parts: Array[Dictionary] = []
	var visor: ArrayMesh = ParametricMeshBuilder.build_arched_rib(0.32 * scale_mult, 0.05 * scale_mult, 0.035 * scale_mult, 6, eye_color, Color.WHITE)
	glow_parts.append({"mesh": visor, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 1.50 * scale_mult, -0.20 * scale_mult)), "color": Color.WHITE})

	var core_gem: ArrayMesh = MeshMergerUtils.build_spire_segment(0.11 * scale_mult, 0.20 * scale_mult, 6, Vector3.ZERO, eye_color, Color.WHITE)
	glow_parts.append({"mesh": core_gem, "transform": Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), Vector3(0.0, 1.02 * scale_mult, -0.44 * scale_mult)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": parts, "material": armor_mat},
		{"parts": glow_parts, "material": glow_mat},
	])


static func _build_enemy_weapon_mesh(eye_color: Color, scale_mult: float, is_boss: bool) -> ArrayMesh:
	var metal_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.32, 0.75, Color.BLACK, 0.0, true)
	var edge_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.1, eye_color, 1.8, true)

	var metal_parts: Array[Dictionary] = []
	var shaft_len: float = 1.45 * scale_mult if is_boss else 0.95 * scale_mult
	var shaft: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[Vector2(0.045 * scale_mult, 0.0), Vector2(0.038 * scale_mult, shaft_len * 0.5), Vector2(0.052 * scale_mult, shaft_len)],
		8,
		Color(0.22, 0.24, 0.28),
		Color(0.45, 0.50, 0.58)
	)
	metal_parts.append({"mesh": shaft, "transform": Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), Vector3(0.0, -0.25 * scale_mult, 0.12 * scale_mult)), "color": Color.WHITE})

	var edge_parts: Array[Dictionary] = []
	var blade: ArrayMesh = ParametricMeshBuilder.build_blade_geometry(0.75 * scale_mult, 0.14 * scale_mult, 0.05 * scale_mult, eye_color, Color.WHITE)
	edge_parts.append({"mesh": blade, "transform": Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), Vector3(0.0, -0.25 * scale_mult, -shaft_len * 0.75)), "color": Color.WHITE})

	return MeshMergerUtils.merge_material_groups([
		{"parts": metal_parts, "material": metal_mat},
		{"parts": edge_parts, "material": edge_mat},
	])


static func _build_shield_arm_mesh(body_color: Color, scale_mult: float, has_shield: bool) -> ArrayMesh:
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.5, 0.5, Color.BLACK, 0.0, true)
	var parts: Array[Dictionary] = []
	var arm: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		[Vector2(0.08 * scale_mult, 0.0), Vector2(0.11 * scale_mult, 0.26 * scale_mult), Vector2(0.12 * scale_mult, 0.52 * scale_mult)],
		8,
		body_color.darkened(0.2),
		body_color
	)
	parts.append({"mesh": arm, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, -0.50 * scale_mult, 0.0)), "color": Color.WHITE})

	if has_shield:
		var shield: ArrayMesh = ParametricMeshBuilder.build_pauldron_armor(0.32 * scale_mult, 0.68 * scale_mult, body_color.darkened(0.15), body_color.lightened(0.25))
		parts.append({"mesh": shield, "transform": Transform3D(Basis.from_euler(Vector3(0.0, -PI * 0.5, 0.0)), Vector3(-0.14 * scale_mult, -0.24 * scale_mult, -0.14 * scale_mult)), "color": Color.WHITE})

	return MeshMergerUtils.merge_primitives(parts, mat)
