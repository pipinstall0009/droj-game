class_name ShrineBlessingModel
extends RefCounted
## Чистая модель рунических святилищ: благословения скорости, огня и ледяного щита с перезарядкой.

enum BlessingType {
	NONE = 0,
	VALKYRIE_HASTE = 1,
	HEARTH_FLAME = 2,
	FROST_WARD = 3,
}

const DEFAULT_DURATION_SEC: float = 45.0
const DEFAULT_COOLDOWN_SEC: float = 90.0

var active_blessing: BlessingType = BlessingType.NONE
var remaining_sec: float = 0.0
var shrine_cooldown_sec: float = 0.0
var activations_count: int = 0


func tick(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	if remaining_sec > 0.0:
		remaining_sec = maxf(remaining_sec - dt, 0.0)
		if remaining_sec <= 0.0:
			active_blessing = BlessingType.NONE
	if shrine_cooldown_sec > 0.0:
		shrine_cooldown_sec = maxf(shrine_cooldown_sec - dt, 0.0)


func try_activate(blessing: BlessingType) -> Error:
	if blessing == BlessingType.NONE:
		return ERR_INVALID_PARAMETER
	if shrine_cooldown_sec > 0.0:
		return ERR_BUSY
	active_blessing = blessing
	remaining_sec = DEFAULT_DURATION_SEC
	shrine_cooldown_sec = DEFAULT_COOLDOWN_SEC
	activations_count += 1
	return OK


func get_speed_multiplier() -> float:
	return 1.22 if active_blessing == BlessingType.VALKYRIE_HASTE and remaining_sec > 0.0 else 1.0


func get_damage_multiplier() -> float:
	return 1.25 if active_blessing == BlessingType.HEARTH_FLAME and remaining_sec > 0.0 else 1.0


func get_cold_resistance_bonus() -> float:
	return 0.35 if active_blessing == BlessingType.FROST_WARD and remaining_sec > 0.0 else 0.0


func get_blessing_title_key() -> StringName:
	match active_blessing:
		BlessingType.VALKYRIE_HASTE:
			return &"BLESSING_HASTE"
		BlessingType.HEARTH_FLAME:
			return &"BLESSING_FLAME"
		BlessingType.FROST_WARD:
			return &"BLESSING_WARD"
	return &""
