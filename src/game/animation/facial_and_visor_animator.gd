class_name FacialAndVisorAnimator
extends Node
## Контроллер мимики и свечения визора/глаз персонажей и врагов:
## состояния покоя, тревоги, яростной пульсации, вспышки урона и обморожения,
## плюс гармоническое дыхание грудной клетки и лёгкий кивок головы.

enum VisorMood {
	CALM,
	ALERT,
	AGGRO_PULSE,
	HIT_FLASH,
	FROSTBITE,
}

@export var base_eye_color: Color = Color(0.45, 0.85, 1.0)
@export var aggro_eye_color: Color = Color(1.0, 0.30, 0.18)
@export var frost_eye_color: Color = Color(0.65, 0.94, 1.0)
@export var breath_rate_hz: float = 0.38
@export var breath_amplitude: float = 0.024

var _visor_material: StandardMaterial3D
var _chest_pivot: Node3D
var _head_pivot: Node3D
var _mood: VisorMood = VisorMood.CALM
var _time_accum: float = 0.0
var _hit_flash_timer: float = 0.0
var _frost_intensity: float = 0.0
var _current_energy: float = 2.0
var _current_color: Color = Color(0.45, 0.85, 1.0)


func bind_targets(visor_material: StandardMaterial3D, chest_pivot: Node3D = null, head_pivot: Node3D = null) -> void:
	_visor_material = visor_material
	_chest_pivot = chest_pivot
	_head_pivot = head_pivot
	if _visor_material != null:
		_current_color = base_eye_color


func set_mood(new_mood: VisorMood) -> void:
	_mood = new_mood


func trigger_hit_flash(duration: float = 0.18) -> void:
	_hit_flash_timer = maxf(_hit_flash_timer, duration)


func set_frostbite_level(level: float) -> void:
	_frost_intensity = clampf(level, 0.0, 1.0)


func step(delta: float, is_moving: bool = false, stamina_ratio: float = 1.0) -> void:
	_time_accum += delta
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)

	var target_color: Color = base_eye_color
	var target_energy: float = 1.8

	if _hit_flash_timer > 0.0:
		target_color = Color(1.0, 0.92, 0.88)
		target_energy = 5.5
	elif _frost_intensity > 0.35 or _mood == VisorMood.FROSTBITE:
		var pulse_f: float = 0.5 + 0.5 * sin(_time_accum * 4.5)
		target_color = base_eye_color.lerp(frost_eye_color, maxf(_frost_intensity, 0.6))
		target_energy = lerpf(1.4, 2.8, pulse_f)
	else:
		match _mood:
			VisorMood.CALM:
				var calm_wave: float = 0.5 + 0.5 * sin(_time_accum * 1.8)
				target_color = base_eye_color
				target_energy = lerpf(1.4, 2.0, calm_wave)
			VisorMood.ALERT:
				var alert_wave: float = 0.5 + 0.5 * sin(_time_accum * 4.2)
				target_color = base_eye_color.lerp(Color(1.0, 0.82, 0.35), 0.55)
				target_energy = lerpf(2.2, 3.2, alert_wave)
			VisorMood.AGGRO_PULSE:
				var aggro_wave: float = 0.5 + 0.5 * sin(_time_accum * 8.0)
				target_color = aggro_eye_color
				target_energy = lerpf(2.8, 4.6, aggro_wave)

	var blend: float = clampf(delta * 14.0, 0.0, 1.0)
	_current_color = _current_color.lerp(target_color, blend)
	_current_energy = lerpf(_current_energy, target_energy, blend)

	if _visor_material != null:
		_visor_material.emission_enabled = true
		_visor_material.emission = _current_color
		_visor_material.emission_energy_multiplier = _current_energy

	_apply_breathing(is_moving, stamina_ratio)


func get_current_visor_energy() -> float:
	return _current_energy


func get_current_visor_color() -> Color:
	return _current_color


func _apply_breathing(is_moving: bool, stamina_ratio: float) -> void:
	var exertion: float = (1.0 - clampf(stamina_ratio, 0.0, 1.0)) * 0.8 + (0.45 if is_moving else 0.0)
	var freq: float = breath_rate_hz * (1.0 + exertion)
	var amp: float = breath_amplitude * (1.0 + exertion * 0.65)
	var wave: float = sin(_time_accum * TAU * freq)

	if _chest_pivot != null:
		_chest_pivot.scale = Vector3(1.0 + wave * amp * 0.6, 1.0 + wave * amp, 1.0 + wave * amp * 0.8)
	if _head_pivot != null:
		_head_pivot.rotation.x += wave * amp * 0.65
