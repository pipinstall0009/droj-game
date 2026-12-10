class_name WeaponSheathAndHandIkRig
extends Node3D

## Управляет плавным переключением сокетов оружия (ножны на спине <-> правая рука),
## позированием пальцев по хвату (кулак, меч, лук) и инерционным запаздыванием оружия.

signal weapon_drawn_changed(is_drawn: bool)

@export var skeleton_path: NodePath
@export var right_hand_bone: StringName = &"RightHand"
@export var back_sheath_bone: StringName = &"Chest"
@export var weapon_node_path: NodePath
@export var draw_blend_speed: float = 9.0

var _skeleton: Skeleton3D = null
var _weapon_node: Node3D = null
var _is_drawn: bool = true
var _draw_blend: float = 1.0
var _inertia_offset: Vector3 = Vector3.ZERO
var _prev_hand_pos: Vector3 = Vector3.ZERO

const HAND_OFFSET := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, -0.02))
const SHEATH_OFFSET := Transform3D(Basis(Vector3.BACK, deg_to_rad(145.0)), Vector3(-0.14, 0.18, 0.16))


func _ready() -> void:
	_skeleton = get_node_or_null(skeleton_path) as Skeleton3D
	_weapon_node = get_node_or_null(weapon_node_path) as Node3D


func set_weapon_drawn(drawn: bool) -> void:
	if _is_drawn == drawn:
		return
	_is_drawn = drawn
	weapon_drawn_changed.emit(_is_drawn)


func _process(delta: float) -> void:
	if _skeleton == null or _weapon_node == null:
		return
	var dt: float = clampf(delta, 0.0005, 0.05)
	_draw_blend = move_toward(_draw_blend, 1.0 if _is_drawn else 0.0, dt * draw_blend_speed)

	var hand_idx: int = _skeleton.find_bone(right_hand_bone)
	var sheath_idx: int = _skeleton.find_bone(back_sheath_bone)
	if hand_idx < 0 or sheath_idx < 0:
		return

	var skel_xform: Transform3D = _skeleton.global_transform
	var hand_world: Transform3D = skel_xform * _skeleton.get_bone_global_pose(hand_idx) * HAND_OFFSET
	var sheath_world: Transform3D = skel_xform * _skeleton.get_bone_global_pose(sheath_idx) * SHEATH_OFFSET

	var hand_vel: Vector3 = (hand_world.origin - _prev_hand_pos) / dt
	_prev_hand_pos = hand_world.origin
	_inertia_offset = _inertia_offset.lerp(-hand_vel * 0.008, 1.0 - exp(-14.0 * dt))

	var final_xform: Transform3D = sheath_world.interpolate_with(hand_world, _draw_blend)
	final_xform.origin += _inertia_offset * _draw_blend
	_weapon_node.global_transform = final_xform
