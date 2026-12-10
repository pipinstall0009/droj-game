class_name BiomeHazardModel
extends RefCounted
## Чистая модель природных опасностей биомов: ледяные гейзеры, трещины и порывы стужи с фазами телеграфа.

enum HazardPhase {
	COOLDOWN = 0,
	WARNING = 1,
	ACTIVE = 2,
}

enum HazardKind {
	FROST_GEYSER = 0,
	ICE_FISSURE = 1,
	WHITEOUT_GUST = 2,
}

var hazard_kind: HazardKind = HazardKind.FROST_GEYSER
var cooldown_sec: float = 5.5
var warning_sec: float = 1.6
var active_sec: float = 2.2
var base_damage_per_sec: float = 14.0
var chill_per_sec: float = 6.5
var radius: float = 3.2

var _phase: HazardPhase = HazardPhase.COOLDOWN
var _timer: float = 0.0
var _activations: int = 0


func _init(
	kind: HazardKind = HazardKind.FROST_GEYSER,
	initial_offset_sec: float = 0.0,
	p_radius: float = 3.2
) -> void:
	hazard_kind = kind
	radius = maxf(p_radius, 0.5)
	_configure_by_kind()
	_advance_initial_offset(maxf(initial_offset_sec, 0.0))


func tick(delta: float) -> HazardPhase:
	var dt: float = maxf(delta, 0.0)
	_timer += dt
	while true:
		var limit: float = _get_phase_duration(_phase)
		if _timer < limit:
			break
		_timer -= limit
		_advance_phase()
	return _phase


func get_phase() -> HazardPhase:
	return _phase


func get_phase_progress() -> float:
	var limit: float = maxf(_get_phase_duration(_phase), 0.01)
	return clampf(_timer / limit, 0.0, 1.0)


func is_dangerous() -> bool:
	return _phase == HazardPhase.ACTIVE


func compute_exposure(distance_to_center: float, delta: float) -> Dictionary[String, Variant]:
	if _phase != HazardPhase.ACTIVE or distance_to_center > radius or delta <= 0.0:
		return {"hit": false, "damage": 0.0, "chill": 0.0}
	var falloff: float = clampf(1.0 - (distance_to_center / maxf(radius, 0.1)) * 0.45, 0.4, 1.0)
	return {
		"hit": true,
		"damage": base_damage_per_sec * falloff * delta,
		"chill": chill_per_sec * falloff * delta,
	}


func get_activations_count() -> int:
	return _activations


func _configure_by_kind() -> void:
	match hazard_kind:
		HazardKind.FROST_GEYSER:
			cooldown_sec = 5.5
			warning_sec = 1.6
			active_sec = 2.2
			base_damage_per_sec = 14.0
			chill_per_sec = 6.5
		HazardKind.ICE_FISSURE:
			cooldown_sec = 6.5
			warning_sec = 1.8
			active_sec = 2.6
			base_damage_per_sec = 18.0
			chill_per_sec = 8.0
		HazardKind.WHITEOUT_GUST:
			cooldown_sec = 4.2
			warning_sec = 1.2
			active_sec = 3.0
			base_damage_per_sec = 6.0
			chill_per_sec = 12.0


func _get_phase_duration(p: HazardPhase) -> float:
	match p:
		HazardPhase.COOLDOWN:
			return cooldown_sec
		HazardPhase.WARNING:
			return warning_sec
		HazardPhase.ACTIVE:
			return active_sec
	return cooldown_sec


func _advance_phase() -> void:
	match _phase:
		HazardPhase.COOLDOWN:
			_phase = HazardPhase.WARNING
		HazardPhase.WARNING:
			_phase = HazardPhase.ACTIVE
			_activations += 1
		HazardPhase.ACTIVE:
			_phase = HazardPhase.COOLDOWN


func _advance_initial_offset(offset_sec: float) -> void:
	if offset_sec <= 0.0:
		return
	var cycle: float = cooldown_sec + warning_sec + active_sec
	var rem: float = fmod(offset_sec, maxf(cycle, 0.1))
	tick(rem)
