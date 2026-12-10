class_name FacialAndEyeTrackRig
extends SkeletonModifier3D

## AAA-риг глаз и лицевых блендшейпов:
## - Микро-саккады взгляда при диалогах и фиксации на цели
## - Натуральное моргание с рандомизированным интервалом
## - Боевая мимика напряжения (сведение бровей, сжатие челюсти при атаке/ударе)

@export var left_eye_bone: StringName = &"LeftEye"
@export var right_eye_bone: StringName = &"RightEye"
@export var face_mesh_path: NodePath
@export var max_eye_yaw_deg: float = 28.0
@export var max_eye_pitch_deg: float = 18.0

var focus_world_target: Vector3 = Vector3.ZERO
var focus_active: bool = false
var combat_intensity: float = 0.0

var _face_mesh: MeshInstance3D = null
var _saccade_offset: Vector2 = Vector2.ZERO
var _saccade_timer: float = 0.4
var _blink_timer: float = 2.8
var _blink_progress: float = 0.0
var _blinking: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 0xFACE2026
	_face_mesh = get_node_or_null(face_mesh_path) as MeshInstance3D


func trigger_flinch_expression(strength: float) -> void:
	combat_intensity = maxf(combat_intensity, clampf(strength, 0.0, 1.0))


func _process_modification_with_delta(delta: float) -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return
	var dt: float = clampf(delta, 0.0005, 0.05)

	_saccade_timer -= dt
	if _saccade_timer <= 0.0:
		_saccade_timer = _rng.randf_range(0.18, 0.75)
		_saccade_offset = Vector2(
			_rng.randf_range(-0.035, 0.035),
			_rng.randf_range(-0.02, 0.02)
		)

	_step_blink(dt)
	_step_eyes(skel)
	_step_facial_blendshapes(dt)


func _step_blink(dt: float) -> void:
	if not _blinking:
		_blink_timer -= dt
		if _blink_timer <= 0.0:
			_blinking = true
			_blink_progress = 0.0
	else:
		_blink_progress += dt * 7.5
		if _blink_progress >= 1.0:
			_blinking = false
			_blink_progress = 0.0
			_blink_timer = _rng.randf_range(2.2, 5.4)


func _step_eyes(skel: Skeleton3D) -> void:
	var yaw: float = _saccade_offset.x
	var pitch: float = _saccade_offset.y

	if focus_active:
		var local_pos: Vector3 = skel.global_transform.affine_inverse() * focus_world_target
		yaw += clampf(atan2(-local_pos.x, -local_pos.z) * 0.45, -deg_to_rad(max_eye_yaw_deg), deg_to_rad(max_eye_yaw_deg))
		var horiz: float = maxf(0.1, sqrt(local_pos.x * local_pos.x + local_pos.z * local_pos.z))
		pitch += clampf(atan2(local_pos.y - 1.62, horiz) * 0.45, -deg_to_rad(max_eye_pitch_deg), deg_to_rad(max_eye_pitch_deg))

	var eye_rot: Quaternion = Quaternion.from_euler(Vector3(pitch, yaw, 0.0) * influence)
	for eye_name: StringName in [left_eye_bone, right_eye_bone]:
		var idx: int = skel.find_bone(eye_name)
		if idx >= 0:
			var base_rot: Quaternion = skel.get_bone_pose_rotation(idx)
			skel.set_bone_pose_rotation(idx, (base_rot * eye_rot).normalized())


func _step_facial_blendshapes(dt: float) -> void:
	combat_intensity = maxf(0.0, combat_intensity - dt * 0.85)
	if _face_mesh == null:
		return
	var blink_val: float = sin(_blink_progress * PI) if _blinking else 0.0
	_set_blend(&"EyeBlink_L", blink_val)
	_set_blend(&"EyeBlink_R", blink_val)
	_set_blend(&"BrowFurrow", combat_intensity * 0.78)
	_set_blend(&"JawClench", combat_intensity * 0.65)


func _set_blend(shape_name: StringName, val: float) -> void:
	var idx: int = _face_mesh.find_blend_shape_by_name(shape_name)
	if idx >= 0:
		_face_mesh.set_blend_shape_value(idx, clampf(val, 0.0, 1.0))
