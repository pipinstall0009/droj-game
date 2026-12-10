class_name RigConstraintAndLodManager
extends Node

## Управляет стеком SkeletonModifier3D, плавным переходом IK между боевой стойкой
## и исследованием, захватом двуручного оружия левой рукой и дистанционным LOD рига.

signal rig_lod_changed(new_tier: int)
signal two_hand_grip_toggled(enabled: bool)

@export var skeleton_path: NodePath
@export var rig_modifier_path: NodePath
@export var offhand_ik_path: NodePath
@export var offhand_grip_marker_path: NodePath
@export var is_player_or_boss: bool = false
@export var lod_mid_distance_m: float = 20.0
@export var lod_far_distance_m: float = 45.0

var _skeleton: Skeleton3D = null
var _rig_modifier: AaaSkeletonRigModifier = null
var _offhand_ik: SkeletonModifier3D = null
var _offhand_grip_marker: Node3D = null

var _current_lod: int = 0
var _two_hand_active: bool = false
var _two_hand_blend: float = 0.0
var _combat_stance_blend: float = 0.0


func _ready() -> void:
	_skeleton = get_node_or_null(skeleton_path) as Skeleton3D
	_rig_modifier = get_node_or_null(rig_modifier_path) as AaaSkeletonRigModifier
	_offhand_ik = get_node_or_null(offhand_ik_path) as SkeletonModifier3D
	_offhand_grip_marker = get_node_or_null(offhand_grip_marker_path) as Node3D


func set_two_handed_grip(enabled: bool) -> void:
	if _two_hand_active == enabled:
		return
	_two_hand_active = enabled
	two_hand_grip_toggled.emit(enabled)


func set_combat_stance(in_combat: bool, target_world: Vector3) -> void:
	_combat_stance_blend = 1.0 if in_combat else 0.0
	if _rig_modifier != null:
		_rig_modifier.look_at_enabled = in_combat
		_rig_modifier.look_at_world_target = target_world


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0005, 0.05)
	_update_lod_tier()
	_update_two_hand_offhand_ik(dt)


func _update_lod_tier() -> void:
	if _skeleton == null:
		return
	var next_tier: int = 0
	if not is_player_or_boss:
		var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
		if cam != null:
			var dist: float = cam.global_position.distance_to(_skeleton.global_position)
			if dist > lod_far_distance_m:
				next_tier = 2
			elif dist > lod_mid_distance_m:
				next_tier = 1
	if next_tier != _current_lod:
		_current_lod = next_tier
		if _rig_modifier != null:
			_rig_modifier.lod_tier = _current_lod
		rig_lod_changed.emit(_current_lod)


func _update_two_hand_offhand_ik(dt: float) -> void:
	if _offhand_ik == null:
		return
	var target_blend: float = 1.0 if (_two_hand_active and _current_lod == 0) else 0.0
	_two_hand_blend = move_toward(_two_hand_blend, target_blend, dt * 7.5)
	_offhand_ik.influence = _two_hand_blend
	_offhand_ik.active = _two_hand_blend > 0.01
	if _offhand_ik.active and _offhand_grip_marker != null:
		_offhand_ik.set(&"target_node", _offhand_grip_marker.get_path())
