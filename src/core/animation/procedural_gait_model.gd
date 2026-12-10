class_name ProceduralGaitModel
extends RefCounted
## Чистая модель процедурной походки (двуногой и четвероногой): фаза шага, дуга подъёма стопы, покачивание таза и события шагов.

enum GaitMode {
	BIPED = 0,
	QUADRUPED = 1,
}

var mode: GaitMode = GaitMode.BIPED
var stride_length: float = 1.35
var step_height: float = 0.28
var stride_width: float = 0.22
var base_frequency: float = 2.4

var phase: float = 0.0
var speed_ratio: float = 0.0
var _prev_step_half: int = 0


func _init(p_mode: GaitMode = GaitMode.BIPED, p_stride_len: float = 1.35, p_step_height: float = 0.28) -> void:
	mode = p_mode
	stride_length = maxf(p_stride_len, 0.2)
	step_height = maxf(p_step_height, 0.05)


func tick(delta: float, move_speed: float, max_speed: float) -> Dictionary[String, Variant]:
	var dt: float = maxf(delta, 0.0)
	var target_ratio: float = clampf(move_speed / maxf(max_speed, 0.1), 0.0, 1.5)
	speed_ratio = lerpf(speed_ratio, target_ratio, clampf(dt * 10.0, 0.0, 1.0))

	var step_event: int = -1
	if speed_ratio > 0.04:
		var freq: float = base_frequency * lerpf(0.65, 1.45, clampf(speed_ratio, 0.0, 1.0))
		phase = fmod(phase + dt * freq, 1.0)
		var half: int = 0 if phase < 0.5 else 1
		if half != _prev_step_half:
			_prev_step_half = half
			step_event = half
	else:
		phase = lerpf(phase, 0.0, clampf(dt * 8.0, 0.0, 1.0))

	var amp: float = clampf(speed_ratio, 0.0, 1.2)
	var left_offset: Vector3 = _compute_foot_offset(phase, -stride_width, amp)
	var right_offset: Vector3 = _compute_foot_offset(fmod(phase + 0.5, 1.0), stride_width, amp)

	var pelvis_bob: float = -absf(sin(phase * TAU)) * 0.065 * amp
	var pelvis_sway: float = sin(phase * TAU) * 0.04 * amp
	var torso_twist: float = cos(phase * TAU) * 0.14 * amp
	var forward_lean: float = 0.12 * amp

	var result: Dictionary[String, Variant] = {
		"phase": phase,
		"speed_ratio": speed_ratio,
		"left_foot_offset": left_offset,
		"right_foot_offset": right_offset,
		"pelvis_bob": pelvis_bob,
		"pelvis_sway": pelvis_sway,
		"torso_twist": torso_twist,
		"forward_lean": forward_lean,
		"footstep_side": step_event,
	}

	if mode == GaitMode.QUADRUPED:
		# Диагональная рысь / галоп для четвероногого волка
		result["front_left_offset"] = _compute_foot_offset(fmod(phase + 0.15, 1.0), -stride_width, amp)
		result["front_right_offset"] = _compute_foot_offset(fmod(phase + 0.65, 1.0), stride_width, amp)
		result["back_left_offset"] = _compute_foot_offset(fmod(phase + 0.65, 1.0), -stride_width, amp)
		result["back_right_offset"] = _compute_foot_offset(fmod(phase + 0.15, 1.0), stride_width, amp)
		result["spine_pitch"] = sin(phase * TAU) * 0.10 * amp

	return result


func _compute_foot_offset(foot_phase: float, lateral_x: float, amp: float) -> Vector3:
	if amp <= 0.01:
		return Vector3(lateral_x, 0.0, 0.0)
	var swing_t: float = clampf(foot_phase * 2.0, 0.0, 1.0)
	var stance_t: float = clampf((foot_phase - 0.5) * 2.0, 0.0, 1.0)
	var z_pos: float = 0.0
	var y_pos: float = 0.0
	if foot_phase < 0.5:
		z_pos = lerpf(stride_length * 0.5, -stride_length * 0.5, swing_t) * amp
		y_pos = sin(swing_t * PI) * step_height * amp
	else:
		z_pos = lerpf(-stride_length * 0.5, stride_length * 0.5, stance_t) * amp
		y_pos = 0.0
	return Vector3(lateral_x, y_pos, z_pos)
