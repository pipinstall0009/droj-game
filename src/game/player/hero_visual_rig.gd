class_name HeroVisualRig
extends Node3D
## Продвинутый артикулированный риг героя: скульптурная броня (ParametricMeshBuilder),
## Verlet-плащ (CloakClothMesh), шлейф меча (WeaponTrailRibbon) и процедурный аниматор (BipedProceduralAnimator).

var sword_pivot: Node3D = null
var _body_root: Node3D = null
var _torso_pivot: Node3D = null
var _head_pivot: Node3D = null
var _left_arm_pivot: Node3D = null
var _right_arm_pivot: Node3D = null
var _left_leg_pivot: Node3D = null
var _right_leg_pivot: Node3D = null
var _shield_aura_mesh: MeshInstance3D = null

var _cloth_cape: CloakClothMesh = null
var _trail_ribbon: WeaponTrailRibbon = null
var _sword_base_marker: Node3D = null
var _sword_tip_marker: Node3D = null
var _animator: BipedProceduralAnimator = null


func _ready() -> void:
	_build_articulated_rig()


func update_locomotion(speed_ratio: float, delta: float, is_dashing: bool = false) -> void:
	if _animator != null:
		var look_dir: Vector3 = -global_transform.basis.z
		_animator.update_state(delta, speed_ratio * 6.0, 6.0, look_dir, is_dashing)

	if _cloth_cape != null and _torso_pivot != null:
		var anchor_pos: Vector3 = _torso_pivot.global_position + _torso_pivot.global_transform.basis * Vector3(0.0, 0.38, 0.20)
		var wind: Vector3 = _torso_pivot.global_transform.basis.z * (4.5 if is_dashing else 1.2 + speed_ratio * 1.8)
		_cloth_cape.step_cloth(delta, anchor_pos, _torso_pivot.global_transform.basis, wind)


func play_attack_animation(combo_step: int) -> void:
	if _animator != null:
		_animator.play_attack(combo_step)


func set_weapon_trail_active(active: bool, tint: Color = Color(0.45, 0.88, 1.0, 1.0)) -> void:
	if _trail_ribbon != null:
		_trail_ribbon.set_emitting(active, tint)


func set_frost_shield_visible(active: bool) -> void:
	if _shield_aura_mesh != null:
		_shield_aura_mesh.visible = active


func _build_articulated_rig() -> void:
	_body_root = Node3D.new()
	_body_root.name = "BodyRoot"
	add_child(_body_root)

	_torso_pivot = Node3D.new()
	_torso_pivot.name = "TorsoPivot"
	_torso_pivot.position = Vector3(0.0, 0.92, 0.0)
	_body_root.add_child(_torso_pivot)

	var armor_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.42, 0.45)
	var torso_mi := MeshInstance3D.new()
	torso_mi.mesh = _build_sculpted_torso(armor_mat)
	_torso_pivot.add_child(torso_mi)

	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.54, 0.0)
	_torso_pivot.add_child(_head_pivot)

	var helm_mi := MeshInstance3D.new()
	helm_mi.mesh = ParametricMeshBuilder.build_horned_helm(
		0.20, Color(0.32, 0.36, 0.44), Color(0.65, 0.85, 1.0), armor_mat
	)
	_head_pivot.add_child(helm_mi)

	_left_arm_pivot = Node3D.new()
	_left_arm_pivot.name = "LeftArmPivot"
	_left_arm_pivot.position = Vector3(-0.42, 0.36, 0.0)
	_torso_pivot.add_child(_left_arm_pivot)
	var left_arm_mi := MeshInstance3D.new()
	left_arm_mi.mesh = _build_sculpted_arm(-1.0, armor_mat)
	_left_arm_pivot.add_child(left_arm_mi)

	_right_arm_pivot = Node3D.new()
	_right_arm_pivot.name = "RightArmPivot"
	_right_arm_pivot.position = Vector3(0.42, 0.36, 0.0)
	_torso_pivot.add_child(_right_arm_pivot)
	var right_arm_mi := MeshInstance3D.new()
	right_arm_mi.mesh = _build_sculpted_arm(1.0, armor_mat)
	_right_arm_pivot.add_child(right_arm_mi)

	sword_pivot = Node3D.new()
	sword_pivot.name = "SwordPivot"
	sword_pivot.position = Vector3(0.06, -0.38, -0.18)
	sword_pivot.rotation_degrees = Vector3(-72.0, 0.0, 0.0)
	_right_arm_pivot.add_child(sword_pivot)

	var sword_mi := MeshInstance3D.new()
	sword_mi.mesh = ParametricMeshBuilder.build_blade_geometry(
		1.15, 0.14, 0.045,
		Color(0.58, 0.72, 0.88),
		Color(0.85, 0.96, 1.0),
		Color(0.75, 0.62, 0.28),
		MaterialKit.flat(Color.WHITE, 0.25, 0.82)
	)
	sword_pivot.add_child(sword_mi)

	_sword_base_marker = Node3D.new()
	_sword_base_marker.position = Vector3(0.0, 0.12, 0.0)
	sword_pivot.add_child(_sword_base_marker)

	_sword_tip_marker = Node3D.new()
	_sword_tip_marker.position = Vector3(0.0, 1.12, 0.0)
	sword_pivot.add_child(_sword_tip_marker)

	_trail_ribbon = WeaponTrailRibbon.new()
	add_child(_trail_ribbon)
	_trail_ribbon.bind_markers(_sword_base_marker, _sword_tip_marker)

	_left_leg_pivot = Node3D.new()
	_left_leg_pivot.name = "LeftLegPivot"
	_left_leg_pivot.position = Vector3(-0.20, 0.68, 0.0)
	_body_root.add_child(_left_leg_pivot)
	var left_leg_mi := MeshInstance3D.new()
	left_leg_mi.mesh = _build_sculpted_leg(armor_mat)
	_left_leg_pivot.add_child(left_leg_mi)

	_right_leg_pivot = Node3D.new()
	_right_leg_pivot.name = "RightLegPivot"
	_right_leg_pivot.position = Vector3(0.20, 0.68, 0.0)
	_body_root.add_child(_right_leg_pivot)
	var right_leg_mi := MeshInstance3D.new()
	right_leg_mi.mesh = _build_sculpted_leg(armor_mat)
	_right_leg_pivot.add_child(right_leg_mi)

	_cloth_cape = CloakClothMesh.new()
	add_child(_cloth_cape)

	_shield_aura_mesh = _build_frost_shield_aura()
	_shield_aura_mesh.visible = false
	_body_root.add_child(_shield_aura_mesh)

	_animator = BipedProceduralAnimator.new()
	add_child(_animator)
	_animator.bind_rig(_torso_pivot, _head_pivot, _left_leg_pivot, _right_leg_pivot, sword_pivot, _trail_ribbon)


func _build_sculpted_torso(mat: Material) -> ArrayMesh:
	var profile := PackedVector2Array([
		Vector2(0.22, -0.26),
		Vector2(0.25, -0.04),
		Vector2(0.32, 0.22),
		Vector2(0.29, 0.42),
		Vector2(0.16, 0.48),
	])
	var chest: ArrayMesh = ParametricMeshBuilder.build_lathe_mesh(
		profile, 10, Color(0.18, 0.24, 0.34), Color(0.38, 0.46, 0.58)
	)
	var crest: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.08, 0.24, 4, Color(0.42, 0.86, 1.0), Color.WHITE)
	var parts: Array[Dictionary] = [
		{"mesh": chest, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
		{"mesh": crest, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.24, -0.30)), "color": Color.WHITE},
	]
	return MeshMergerUtils.merge_primitives(parts, mat)


func _build_sculpted_arm(side_sign: float, mat: Material) -> ArrayMesh:
	var pauldron: ArrayMesh = ParametricMeshBuilder.build_pauldron_armor(
		0.17, 0.22, Color(0.34, 0.42, 0.56), Color(0.65, 0.78, 0.92)
	)
	var spine := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(side_sign * 0.04, -0.22, -0.04),
		Vector3(side_sign * 0.03, -0.44, -0.14),
	])
	var radii := PackedFloat32Array([0.085, 0.072, 0.062])
	var limb: ArrayMesh = ParametricMeshBuilder.build_lofted_tube(
		spine, radii, 8, Color(0.24, 0.28, 0.36), Color(0.38, 0.44, 0.54)
	)
	var parts: Array[Dictionary] = [
		{"mesh": pauldron, "transform": Transform3D(Basis.IDENTITY, Vector3(side_sign * 0.04, -0.06, 0.0)), "color": Color.WHITE},
		{"mesh": limb, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
	]
	return MeshMergerUtils.merge_primitives(parts, mat)


func _build_sculpted_leg(mat: Material) -> ArrayMesh:
	var spine := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, -0.34, 0.02),
		Vector3(0.0, -0.66, -0.02),
	])
	var radii := PackedFloat32Array([0.105, 0.082, 0.075])
	var leg: ArrayMesh = ParametricMeshBuilder.build_lofted_tube(
		spine, radii, 8, Color(0.20, 0.24, 0.32), Color(0.14, 0.16, 0.22)
	)
	var boot: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.095, 0.075, 0.24, 6, Color(0.14, 0.16, 0.22), Color(0.34, 0.40, 0.48))
	var parts: Array[Dictionary] = [
		{"mesh": leg, "transform": Transform3D.IDENTITY, "color": Color.WHITE},
		{"mesh": boot, "transform": Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(0.0, -0.64, -0.06)), "color": Color.WHITE},
	]
	return MeshMergerUtils.merge_primitives(parts, mat)


func _build_frost_shield_aura() -> MeshInstance3D:
	var parts: Array[Dictionary] = []
	var ice_col := Color(0.45, 0.88, 1.0)
	for i: int in range(8):
		var a: float = (float(i) / 8.0) * TAU
		var shard: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.08, 0.42, 4, ice_col, Color.WHITE)
		parts.append({
			"mesh": shard,
			"transform": Transform3D(Basis.from_euler(Vector3(0.15, a, 0.0)), Vector3(cos(a) * 0.92, 0.95, sin(a) * 0.92)),
			"color": Color.WHITE,
		})
	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.0, ice_col, 2.4)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshMergerUtils.merge_primitives(parts, mat)
	return mi
