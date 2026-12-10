class_name AudioMixCore
extends RefCounted
## Чистая доменная математика микширования: адаптивные музыкальные стемы,
## акустическая окклюзия помещений/метели, 3D-затухание и безопасный перевод dB <-> linear.

enum MusicState {
	EXPLORATION = 0,
	BLIZZARD = 1,
	COMBAT = 2,
	BOSS_PHASE2 = 3,
	SANCTUARY = 4,
}

static func compute_stem_weights(
	state: int,
	blizzard_intensity: float,
	combat_tension: float,
	indoor_shelter: float
) -> Dictionary:
	var b: float = clampf(blizzard_intensity, 0.0, 1.0)
	var c: float = clampf(combat_tension, 0.0, 1.0)
	var s: float = clampf(indoor_shelter, 0.0, 1.0)

	var drone_base: float = 0.65 - s * 0.20 + b * 0.25
	var tagelharpa: float = 0.35 * (1.0 - c * 0.5) + s * 0.25
	var war_drums: float = 0.0
	var brass_choir: float = 0.0
	var wind_chimes: float = (1.0 - s) * (0.25 + b * 0.45)

	match state:
		MusicState.EXPLORATION:
			war_drums = c * 0.35
			brass_choir = 0.05
		MusicState.BLIZZARD:
			drone_base = 0.85
			tagelharpa = 0.22
			war_drums = 0.15 + c * 0.4
			wind_chimes = 0.72 * (1.0 - s * 0.7)
		MusicState.COMBAT:
			tagelharpa = 0.45
			war_drums = 0.75 + c * 0.25
			brass_choir = 0.48 + c * 0.32
		MusicState.BOSS_PHASE2:
			drone_base = 0.92
			tagelharpa = 0.62
			war_drums = 1.0
			brass_choir = 0.95
			wind_chimes = 0.2
		MusicState.SANCTUARY:
			drone_base = 0.38
			tagelharpa = 0.78
			war_drums = 0.0
			brass_choir = 0.12
			wind_chimes = 0.15

	return {
		"drone": clampf(drone_base, 0.0, 1.0),
		"tagelharpa": clampf(tagelharpa, 0.0, 1.0),
		"war_drums": clampf(war_drums, 0.0, 1.0),
		"brass_choir": clampf(brass_choir, 0.0, 1.0),
		"wind_chimes": clampf(wind_chimes, 0.0, 1.0),
	}

static func compute_acoustic_filter(
	indoor_blend: float,
	blizzard_intensity: float,
	player_health_ratio: float
) -> Dictionary:
	var indoor: float = clampf(indoor_blend, 0.0, 1.0)
	var blizzard: float = clampf(blizzard_intensity, 0.0, 1.0)
	var hp: float = clampf(player_health_ratio, 0.0, 1.0)

	var outdoor_cutoff: float = lerpf(18500.0, 5800.0, blizzard)
	var shelter_cutoff: float = 950.0
	var ambience_cutoff: float = lerpf(outdoor_cutoff, shelter_cutoff, indoor)

	# Критически низкое здоровье приглушает высокие частоты для эффекта оглушения
	var low_hp_trauma: float = clampf((0.28 - hp) / 0.28, 0.0, 1.0)
	var master_cutoff: float = lerpf(20000.0, 1650.0, low_hp_trauma)

	var reverb_wet: float = lerpf(0.10, 0.56, indoor)
	var reverb_room: float = lerpf(0.32, 0.88, indoor)

	return {
		"ambience_cutoff_hz": ambience_cutoff,
		"master_cutoff_hz": master_cutoff,
		"reverb_wet": reverb_wet,
		"reverb_room_size": reverb_room,
		"low_hp_trauma": low_hp_trauma,
	}

static func compute_distance_attenuation_db(
	distance_m: float,
	ref_distance_m: float = 2.0,
	max_distance_m: float = 40.0,
	rolloff: float = 1.15
) -> float:
	if distance_m >= max_distance_m:
		return -80.0
	var d: float = maxf(ref_distance_m, distance_m)
	var gain: float = pow(ref_distance_m / d, rolloff)
	var edge_fade: float = clampf(1.0 - (distance_m / maxf(0.1, max_distance_m)), 0.0, 1.0)
	var linear: float = clampf(gain * edge_fade, 0.0001, 1.0)
	return maxf(-80.0, linear_to_db_safe(linear))

static func linear_to_db_safe(linear: float) -> float:
	if linear <= 0.0001:
		return -80.0
	return 20.0 * (log(linear) / log(10.0))

static func db_to_linear_safe(db: float) -> float:
	if db <= -80.0:
		return 0.0
	return pow(10.0, db / 20.0)
