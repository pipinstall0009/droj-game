class_name WeatherFrontModel
extends RefCounted
## Детерминированная модель погодных фронтов: ясность, метель, буря и полярное сияние.

enum WeatherState {
	CLEAR = 0,
	SNOW_FLURRY = 1,
	BLIZZARD = 2,
	AURORA_CALM = 3,
}

var current_state: WeatherState = WeatherState.SNOW_FLURRY
var target_state: WeatherState = WeatherState.SNOW_FLURRY
var transition_progress: float = 1.0
var state_timer_sec: float = 45.0
var wind_direction: Vector2 = Vector2(0.8, 0.35).normalized()

var _rng: RandomNumberGenerator = null


func setup(world_seed: int) -> void:
	_rng = DeterministicRng.create_rng(world_seed + 909)
	current_state = WeatherState.SNOW_FLURRY
	target_state = WeatherState.SNOW_FLURRY
	transition_progress = 1.0
	state_timer_sec = 40.0
	wind_direction = Vector2(0.85, 0.4).normalized()


## Обновляет погодный фронт. Возвращает true в кадр смены целевой погоды.
func tick(delta: float, is_night: bool) -> bool:
	var dt: float = maxf(delta, 0.0)
	var changed: bool = false

	if transition_progress < 1.0:
		transition_progress = minf(transition_progress + dt * 0.15, 1.0)
		if transition_progress >= 1.0:
			current_state = target_state

	state_timer_sec -= dt
	if state_timer_sec <= 0.0:
		_roll_next_front(is_night)
		changed = true
	return changed


func get_snow_intensity() -> float:
	var cur_val: float = _intensity_for(current_state)
	var tgt_val: float = _intensity_for(target_state)
	return lerpf(cur_val, tgt_val, transition_progress)


func get_fog_density_multiplier() -> float:
	var cur_val: float = _fog_for(current_state)
	var tgt_val: float = _fog_for(target_state)
	return lerpf(cur_val, tgt_val, transition_progress)


func get_ambient_temp_delta() -> float:
	var cur_val: float = _temp_delta_for(current_state)
	var tgt_val: float = _temp_delta_for(target_state)
	return lerpf(cur_val, tgt_val, transition_progress)


func get_state_title_key() -> StringName:
	match target_state:
		WeatherState.CLEAR:
			return &"WEATHER_CLEAR"
		WeatherState.SNOW_FLURRY:
			return &"WEATHER_FLURRY"
		WeatherState.BLIZZARD:
			return &"WEATHER_BLIZZARD"
		WeatherState.AURORA_CALM:
			return &"WEATHER_AURORA"
	return &"WEATHER_FLURRY"


func _roll_next_front(is_night: bool) -> void:
	if _rng == null:
		_rng = DeterministicRng.create_rng(909)
	current_state = target_state
	var roll: float = _rng.randf()
	if is_night and roll < 0.28:
		target_state = WeatherState.AURORA_CALM
	elif roll < 0.52:
		target_state = WeatherState.SNOW_FLURRY
	elif roll < 0.80:
		target_state = WeatherState.BLIZZARD
	else:
		target_state = WeatherState.CLEAR

	var angle: float = _rng.randf_range(-0.6, 0.6)
	wind_direction = wind_direction.rotated(angle).normalized()
	state_timer_sec = _rng.randf_range(35.0, 75.0)
	transition_progress = 0.0


static func _intensity_for(state: WeatherState) -> float:
	match state:
		WeatherState.CLEAR:
			return 0.25
		WeatherState.SNOW_FLURRY:
			return 0.85
		WeatherState.BLIZZARD:
			return 2.1
		WeatherState.AURORA_CALM:
			return 0.45
	return 1.0


static func _fog_for(state: WeatherState) -> float:
	match state:
		WeatherState.CLEAR:
			return 0.75
		WeatherState.SNOW_FLURRY:
			return 1.0
		WeatherState.BLIZZARD:
			return 2.2
		WeatherState.AURORA_CALM:
			return 0.65
	return 1.0


static func _temp_delta_for(state: WeatherState) -> float:
	match state:
		WeatherState.CLEAR:
			return 2.0
		WeatherState.SNOW_FLURRY:
			return -1.5
		WeatherState.BLIZZARD:
			return -9.0
		WeatherState.AURORA_CALM:
			return -4.0
	return 0.0
