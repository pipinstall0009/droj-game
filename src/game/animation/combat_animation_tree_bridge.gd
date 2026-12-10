class_name CombatAnimationTreeDriver
extends Node
## Драйвер AnimationTree для боевой системы: переходы StateMachine,
## BlendSpace2D для стрейфа в захвате цели, OneShot-реакции и извлечение Root Motion.

@export var animation_tree_path: NodePath = NodePath()
@export var playback_param: String = "parameters/CombatStateMachine/playback"
@export var strafe_blend_param: String = "parameters/StrafeBlend/blend_position"
@export var hit_oneshot_param: String = "parameters/HitReactOneShot/request"
@export var parry_oneshot_param: String = "parameters/ParryOneShot/request"

var _anim_tree: AnimationTree = null
var _playback: AnimationNodeStateMachinePlayback = null
var _current_strafe: Vector2 = Vector2.ZERO
var _target_strafe: Vector2 = Vector2.ZERO
var _last_state_name: String = "idle_locomotion"

func _ready() -> void:
	_anim_tree = get_node_or_null(animation_tree_path) as AnimationTree
	if _anim_tree != null:
		_anim_tree.active = true
		_playback = _anim_tree.get(playback_param) as AnimationNodeStateMachinePlayback

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	_current_strafe = _current_strafe.lerp(_target_strafe, clampf(dt * 12.0, 0.0, 1.0))
	if _anim_tree != null:
		_anim_tree.set(strafe_blend_param, _current_strafe)

func travel_to_state(state_name: String) -> void:
	if state_name.is_empty():
		return
	_last_state_name = state_name
	if _playback != null:
		_playback.travel(state_name)

func set_lockon_strafe(local_xz: Vector2) -> void:
	_target_strafe = local_xz.limit_length(1.0)

func trigger_hit_reaction() -> void:
	if _anim_tree != null:
		_anim_tree.set(hit_oneshot_param, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func trigger_parry_reaction() -> void:
	if _anim_tree != null:
		_anim_tree.set(parry_oneshot_param, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func extract_root_motion_velocity(character_basis: Basis, delta: float) -> Vector3:
	if _anim_tree == null or delta <= 0.0001:
		return Vector3.ZERO
	var local_delta: Vector3 = _anim_tree.get_root_motion_position()
	return (character_basis * local_delta) / delta

func get_current_state_name() -> String:
	return _last_state_name
