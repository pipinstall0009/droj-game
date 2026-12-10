class_name CinematicLightingRig
extends Node3D
## Динамический риг точечного освещения (костры, факелы, рунические вспышки)
## с органическим мерцанием пламени и жёстким бюджетом (<= 12 активных, <= 4 теневых).

@export var max_active_lights: int = 12
@export var max_shadow_lights: int = 4
@export var max_light_distance_m: float = 48.0

var _lights: Array[OmniLight3D] = []
var _base_energies: PackedFloat32Array = PackedFloat32Array()
var _priorities: PackedFloat32Array = PackedFloat32Array()
var _wants_shadow: PackedByteArray = PackedByteArray()
var _flicker_phases: PackedFloat32Array = PackedFloat32Array()
var _elapsed_sec: float = 0.0

func register_hearth_light(
	light: OmniLight3D,
	base_energy: float = 2.4,
	priority: float = 1.2,
	wants_shadow: bool = true,
	phase_seed: float = 0.0
) -> void:
	if light == null or _lights.has(light):
		return
	_lights.append(light)
	_base_energies.append(maxf(0.1, base_energy))
	_priorities.append(maxf(0.1, priority))
	_wants_shadow.append(1 if wants_shadow else 0)
	_flicker_phases.append(phase_seed)

func apply_quality_budget(tier: int) -> void:
	var cfg: Dictionary = AtmosphereMathCore.get_quality_preset_config(tier)
	max_active_lights = int(cfg["max_active_lights"])
	max_shadow_lights = int(cfg["max_shadow_lights"])

func update_lighting_budget(camera_pos: Vector3, delta: float) -> Dictionary:
	var dt: float = clampf(delta, 0.0, 0.1)
	_elapsed_sec += dt

	var scored: Array[Dictionary] = []
	for i in range(_lights.size()):
		var l: OmniLight3D = _lights[i]
		if not is_instance_valid(l):
			continue
		var dist: float = camera_pos.distance_to(l.global_position)
		if dist >= max_light_distance_m:
			l.visible = false
			l.shadow_enabled = false
			continue
		var fade: float = 1.0 - (dist / max_light_distance_m)
		var score: float = (_base_energies[i] * _priorities[i] * fade) / (1.0 + dist * 0.1)
		scored.append({
			"idx": i,
			"score": score,
			"fade": fade,
		})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var active_used: int = 0
	var shadow_used: int = 0
	for item in scored:
		var idx: int = int(item["idx"])
		var l: OmniLight3D = _lights[idx]
		if active_used >= max_active_lights:
			l.visible = false
			l.shadow_enabled = false
			continue

		active_used += 1
		var phase: float = _flicker_phases[idx]
		var flicker: float = 1.0 + 0.12 * sin(_elapsed_sec * 7.3 + phase) + 0.06 * sin(_elapsed_sec * 17.1 + phase * 1.7)
		var target_e: float = _base_energies[idx] * float(item["fade"]) * flicker
		l.light_energy = lerpf(l.light_energy, target_e, clampf(dt * 10.0, 0.0, 1.0))
		l.visible = l.light_energy > 0.01

		if _wants_shadow[idx] == 1 and shadow_used < max_shadow_lights:
			l.shadow_enabled = true
			shadow_used += 1
		else:
			l.shadow_enabled = false

	return {
		"active_lights": active_used,
		"shadow_lights": shadow_used,
		"registered_lights": _lights.size(),
	}
