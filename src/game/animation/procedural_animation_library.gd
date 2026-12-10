class_name ProceduralAnimationLibrary
extends RefCounted
## Программный генератор библиотеки анимаций (AnimationLibrary) для AnimationPlayer:
## idle, walk, run, dash, attack_1/2/3, guard, parry_riposte, hit_react, death + треки вызовов методов.


static func build_biped_library(
	torso_path: NodePath = ^"Torso",
	head_path: NodePath = ^"Torso/Head",
	sword_pivot_path: NodePath = ^"SwordPivot",
	callback_node_path: NodePath = ^"."
) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation(&"idle", _make_idle(torso_path, head_path))
	lib.add_animation(&"walk", _make_locomotion(torso_path, sword_pivot_path, callback_node_path, 0.72, 0.055, 0.14))
	lib.add_animation(&"run", _make_locomotion(torso_path, sword_pivot_path, callback_node_path, 0.46, 0.085, 0.24))
	lib.add_animation(&"dash", _make_dash(torso_path, sword_pivot_path))
	lib.add_animation(&"attack_1", _make_slash(torso_path, sword_pivot_path, callback_node_path, 1.0))
	lib.add_animation(&"attack_2", _make_slash(torso_path, sword_pivot_path, callback_node_path, -1.0))
	lib.add_animation(&"attack_3", _make_heavy_finisher(torso_path, sword_pivot_path, callback_node_path))
	lib.add_animation(&"guard", _make_guard(torso_path, sword_pivot_path))
	lib.add_animation(&"parry_riposte", _make_riposte(torso_path, sword_pivot_path))
	lib.add_animation(&"hit_react", _make_hit_react(torso_path))
	lib.add_animation(&"death", _make_death(torso_path))
	return lib


static func _make_idle(torso_path: NodePath, head_path: NodePath) -> Animation:
	var anim := Animation.new()
	anim.length = 2.4
	anim.loop_mode = Animation.LOOP_LINEAR

	var t_pos: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t_pos, torso_path)
	anim.position_track_insert_key(t_pos, 0.0, Vector3(0.0, 0.92, 0.0))
	anim.position_track_insert_key(t_pos, 1.2, Vector3(0.0, 0.955, 0.0))
	anim.position_track_insert_key(t_pos, 2.4, Vector3(0.0, 0.92, 0.0))

	var h_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(h_rot, head_path)
	anim.rotation_track_insert_key(h_rot, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(h_rot, 0.9, Quaternion.from_euler(Vector3(0.03, 0.08, 0.0)))
	anim.rotation_track_insert_key(h_rot, 1.8, Quaternion.from_euler(Vector3(-0.02, -0.07, 0.0)))
	anim.rotation_track_insert_key(h_rot, 2.4, Quaternion.IDENTITY)
	return anim


static func _make_locomotion(
	torso_path: NodePath,
	sword_path: NodePath,
	cb_path: NodePath,
	cycle_len: float,
	bob_amp: float,
	lean_rad: float
) -> Animation:
	var anim := Animation.new()
	anim.length = cycle_len
	anim.loop_mode = Animation.LOOP_LINEAR

	var t_pos: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t_pos, torso_path)
	anim.position_track_insert_key(t_pos, 0.0, Vector3(0.0, 0.92, 0.0))
	anim.position_track_insert_key(t_pos, cycle_len * 0.25, Vector3(0.03, 0.92 + bob_amp, 0.0))
	anim.position_track_insert_key(t_pos, cycle_len * 0.50, Vector3(0.0, 0.92, 0.0))
	anim.position_track_insert_key(t_pos, cycle_len * 0.75, Vector3(-0.03, 0.92 + bob_amp, 0.0))
	anim.position_track_insert_key(t_pos, cycle_len, Vector3(0.0, 0.92, 0.0))

	var t_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rot, torso_path)
	anim.rotation_track_insert_key(t_rot, 0.0, Quaternion.from_euler(Vector3(-lean_rad, 0.06, 0.0)))
	anim.rotation_track_insert_key(t_rot, cycle_len * 0.5, Quaternion.from_euler(Vector3(-lean_rad, -0.06, 0.0)))
	anim.rotation_track_insert_key(t_rot, cycle_len, Quaternion.from_euler(Vector3(-lean_rad, 0.06, 0.0)))

	var s_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(s_rot, sword_path)
	anim.rotation_track_insert_key(s_rot, 0.0, Quaternion.from_euler(Vector3(0.1, 0.0, -0.08)))
	anim.rotation_track_insert_key(s_rot, cycle_len * 0.5, Quaternion.from_euler(Vector3(-0.12, 0.0, 0.08)))
	anim.rotation_track_insert_key(s_rot, cycle_len, Quaternion.from_euler(Vector3(0.1, 0.0, -0.08)))

	var m_track: int = anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(m_track, cb_path)
	anim.track_insert_key(m_track, cycle_len * 0.25, {"method": &"on_anim_footstep", "args": [0]})
	anim.track_insert_key(m_track, cycle_len * 0.75, {"method": &"on_anim_footstep", "args": [1]})
	return anim


static func _make_dash(torso_path: NodePath, sword_path: NodePath) -> Animation:
	var anim := Animation.new()
	anim.length = 0.24
	var t_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rot, torso_path)
	anim.rotation_track_insert_key(t_rot, 0.0, Quaternion.from_euler(Vector3(-0.38, 0.0, 0.0)))
	anim.rotation_track_insert_key(t_rot, 0.24, Quaternion.IDENTITY)

	var s_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(s_rot, sword_path)
	anim.rotation_track_insert_key(s_rot, 0.0, Quaternion.from_euler(Vector3(0.0, -0.9, -0.4)))
	anim.rotation_track_insert_key(s_rot, 0.24, Quaternion.IDENTITY)
	return anim


static func _make_slash(torso_path: NodePath, sword_path: NodePath, cb_path: NodePath, dir_sign: float) -> Animation:
	var anim := Animation.new()
	anim.length = 0.32

	var t_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rot, torso_path)
	anim.rotation_track_insert_key(t_rot, 0.0, Quaternion.from_euler(Vector3(-0.08, -0.28 * dir_sign, 0.0)))
	anim.rotation_track_insert_key(t_rot, 0.14, Quaternion.from_euler(Vector3(-0.18, 0.42 * dir_sign, 0.0)))
	anim.rotation_track_insert_key(t_rot, 0.32, Quaternion.IDENTITY)

	var s_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(s_rot, sword_path)
	anim.rotation_track_insert_key(s_rot, 0.0, Quaternion.from_euler(Vector3(0.25, -1.25 * dir_sign, 0.35 * dir_sign)))
	anim.rotation_track_insert_key(s_rot, 0.14, Quaternion.from_euler(Vector3(-0.15, 1.35 * dir_sign, -0.25 * dir_sign)))
	anim.rotation_track_insert_key(s_rot, 0.32, Quaternion.IDENTITY)

	var m_track: int = anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(m_track, cb_path)
	anim.track_insert_key(m_track, 0.02, {"method": &"on_anim_trail_toggle", "args": [true]})
	anim.track_insert_key(m_track, 0.22, {"method": &"on_anim_trail_toggle", "args": [false]})
	return anim


static func _make_heavy_finisher(torso_path: NodePath, sword_path: NodePath, cb_path: NodePath) -> Animation:
	var anim := Animation.new()
	anim.length = 0.46

	var t_pos: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t_pos, torso_path)
	anim.position_track_insert_key(t_pos, 0.0, Vector3(0.0, 0.92, 0.0))
	anim.position_track_insert_key(t_pos, 0.16, Vector3(0.0, 1.08, 0.0))
	anim.position_track_insert_key(t_pos, 0.28, Vector3(0.0, 0.84, -0.08))
	anim.position_track_insert_key(t_pos, 0.46, Vector3(0.0, 0.92, 0.0))

	var s_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(s_rot, sword_path)
	anim.rotation_track_insert_key(s_rot, 0.0, Quaternion.from_euler(Vector3(0.95, 0.0, 0.0)))
	anim.rotation_track_insert_key(s_rot, 0.26, Quaternion.from_euler(Vector3(-1.35, 0.0, 0.0)))
	anim.rotation_track_insert_key(s_rot, 0.46, Quaternion.IDENTITY)

	var m_track: int = anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(m_track, cb_path)
	anim.track_insert_key(m_track, 0.06, {"method": &"on_anim_trail_toggle", "args": [true]})
	anim.track_insert_key(m_track, 0.34, {"method": &"on_anim_trail_toggle", "args": [false]})
	return anim


static func _make_guard(torso_path: NodePath, sword_path: NodePath) -> Animation:
	var anim := Animation.new()
	anim.length = 0.4
	var t_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rot, torso_path)
	anim.rotation_track_insert_key(t_rot, 0.0, Quaternion.from_euler(Vector3(-0.08, 0.32, 0.0)))
	var s_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(s_rot, sword_path)
	anim.rotation_track_insert_key(s_rot, 0.0, Quaternion.from_euler(Vector3(0.25, -0.7, 0.65)))
	return anim


static func _make_riposte(torso_path: NodePath, sword_path: NodePath) -> Animation:
	var anim := Animation.new()
	anim.length = 0.28
	var t_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rot, torso_path)
	anim.rotation_track_insert_key(t_rot, 0.0, Quaternion.from_euler(Vector3(-0.22, -0.4, 0.0)))
	anim.rotation_track_insert_key(t_rot, 0.28, Quaternion.IDENTITY)

	var s_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(s_rot, sword_path)
	anim.rotation_track_insert_key(s_rot, 0.0, Quaternion.from_euler(Vector3(-0.85, 0.1, 0.0)))
	anim.rotation_track_insert_key(s_rot, 0.28, Quaternion.IDENTITY)
	return anim


static func _make_hit_react(torso_path: NodePath) -> Animation:
	var anim := Animation.new()
	anim.length = 0.26
	var t_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rot, torso_path)
	anim.rotation_track_insert_key(t_rot, 0.0, Quaternion.from_euler(Vector3(0.32, 0.0, 0.14)))
	anim.rotation_track_insert_key(t_rot, 0.26, Quaternion.IDENTITY)
	return anim


static func _make_death(torso_path: NodePath) -> Animation:
	var anim := Animation.new()
	anim.length = 0.75
	var t_pos: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t_pos, torso_path)
	anim.position_track_insert_key(t_pos, 0.0, Vector3(0.0, 0.92, 0.0))
	anim.position_track_insert_key(t_pos, 0.75, Vector3(0.0, 0.22, 0.35))

	var t_rot: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(t_rot, torso_path)
	anim.rotation_track_insert_key(t_rot, 0.0, Quaternion.IDENTITY)
	anim.rotation_track_insert_key(t_rot, 0.75, Quaternion.from_euler(Vector3(1.38, 0.12, 0.0)))
	return anim
