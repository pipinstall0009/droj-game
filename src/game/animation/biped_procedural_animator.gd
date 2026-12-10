class_name BipedProceduralAnimator
extends Node3D
## Комплексный процедурный аниматор двуногого персонажа:
## AnimationPlayer + ProceduralGaitModel + Two-Bone IK ног + SpringDynamicsModel инерции + WeaponTrailRibbon.

signal footstep_triggered(side: int)

var gait_model: ProceduralGaitModel = ProceduralGaitModel.new(ProceduralGaitModel.GaitMode.BIPED, 1.32, 0.26)
var weapon_spring: SpringDynamicsModel = SpringDynamicsModel.new(4.2, 0.62, 0.85, Vector3.ZERO)
var head_spring: SpringDynamicsModel = SpringDynamicsModel.new(3.6, 0.78, 0.4, Vector3.ZERO)

var _anim_player: AnimationPlayer = null
var _torso: Node3D = null
var _head: Node3D = null
var _left_leg: Node3D = null
var _right_leg: Node3D = null
var _sword_pivot: Node3D = null
var _trail_ribbon: WeaponTrailRibbon = null
var _current_anim: StringName = &"idle"


func bind_rig(
	torso: Node3D,
	head: Node3D,
	left_leg: Node3D,
	right_leg: Node3D,
	sword_pivot: Node3D,
	trail_ribbon: WeaponTrailRibbon = null
) -> void:
	_torso = torso
	_head = head
	_left_leg = left_leg
	_right_leg = right_leg
	_sword_pivot = sword_pivot
	_trail_ribbon = trail_ribbon

	_anim_player = AnimationPlayer.new()
	_anim_player.name = &"ProceduralAnimPlayer"
	add_child(_anim_player)

	var lib: AnimationLibrary = ProceduralAnimationLibrary.build_biped_library(
		_anim_player.get_path_to(_torso) if _torso != null else ^"Torso",
		_anim_player.get_path_to(_head) if _head != null else ^"Torso/Head",
		_anim_player.get_path_to(_sword_pivot) if _sword_pivot != null else ^"SwordPivot",
		_anim_player.get_path_to(self)
	)
	_anim_player.add_animation_library(&"", lib)
	_anim_player.play(&"idle")


func update_state(delta: float, move_speed: float, max_speed: float, look_target_dir: Vector3, is_dashing: bool) -> void:
	var gait: Dictionary[String, Variant] = gait_model.tick(delta, move_speed, max_speed)
	var ratio: float = float(gait["speed_ratio"])

	var desired_anim: StringName = &"idle"
	if is_dashing:
		desired_anim = &"dash"
	elif ratio > 0.65:
		desired_anim = &"run"
	elif ratio > 0.08:
		desired_anim = &"walk"

	if _anim_player != null and _current_anim != desired_anim and not _is_action_locked():
		_current_anim = desired_anim
		_anim_player.play(desired_anim, 0.12)

	# Two-Bone IK расчёт положений бёдер/стоп на базе смещений походки
	if _left_leg != null and _right_leg != null:
		var l_off: Vector3 = gait["left_foot_offset"] as Vector3
		var r_off: Vector3 = gait["right_foot_offset"] as Vector3
		var l_ik: Dictionary[String, Variant] = IkMathCore.solve_two_bone(
			Vector3(-0.20, 0.68, 0.0), 0.36, 0.36, Vector3(-0.20, 0.0, 0.0) + l_off, Vector3(-0.20, 0.35, -0.45)
		)
		var r_ik: Dictionary[String, Variant] = IkMathCore.solve_two_bone(
			Vector3(0.20, 0.68, 0.0), 0.36, 0.36, Vector3(0.20, 0.0, 0.0) + r_off, Vector3(0.20, 0.35, -0.45)
		)
		_left_leg.quaternion = l_ik["upper_quat"] as Quaternion
		_right_leg.quaternion = r_ik["upper_quat"] as Quaternion

	# Вторичная пружинная инерция головы и оружия
	if _head != null and look_target_dir.length_squared() > 0.001:
		var look_angles: Vector2 = IkMathCore.solve_clamped_look_at(Vector3.FORWARD, look_target_dir, 0.75, 0.35)
		var damped_head: Vector3 = head_spring.step(delta, Vector3(look_angles.y, look_angles.x, 0.0))
		_head.rotation.x = damped_head.x * 0.45
		_head.rotation.y = damped_head.y * 0.45

	if _sword_pivot != null:
		var sway_target := Vector3(0.0, float(gait["torso_twist"]) * 0.5, -ratio * 0.08)
		var damped_sway: Vector3 = weapon_spring.step(delta, sway_target)
		if not _is_action_locked():
			_sword_pivot.position = Vector3(0.45, 1.05 + float(gait["pelvis_bob"]), -0.15) + damped_sway * 0.15


func play_attack(combo_step: int) -> void:
	if _anim_player == null:
		return
	var anim_name: StringName = &"attack_1"
	if combo_step == 2:
		anim_name = &"attack_2"
	elif combo_step >= 3:
		anim_name = &"attack_3"
	_current_anim = anim_name
	_anim_player.play(anim_name, 0.05)


func play_reaction(anim_name: StringName) -> void:
	if _anim_player != null and _anim_player.has_animation(anim_name):
		_current_anim = anim_name
		_anim_player.play(anim_name, 0.06)


func on_anim_footstep(side: int) -> void:
	footstep_triggered.emit(side)


func on_anim_trail_toggle(active: bool) -> void:
	if _trail_ribbon != null:
		_trail_ribbon.set_emitting(active)


func _is_action_locked() -> bool:
	if _anim_player == null or not _anim_player.is_playing():
		return false
	return _current_anim == &"attack_1" or _current_anim == &"attack_2" or _current_anim == &"attack_3" or _current_anim == &"parry_riposte"
