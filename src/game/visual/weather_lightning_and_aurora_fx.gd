class_name WeatherLightningAndAuroraFx
extends Node3D
## Контроллер редких арктических грозовых разрядов во время бури:
## вспышка DirectionalLight3D, расчёт задержки грома по скорости звука в морозном воздухе (-12C)
## и модуляция палитры северного сияния.

signal thunder_strike_ready(distance_m: float, delay_sec: float, intensity: float)

const COLD_SOUND_SPEED_MS: float = 324.0

@export var flash_light_path: NodePath = NodePath()

var _flash_light: DirectionalLight3D = null
var _flash_energy: float = 0.0
var _pending_thunders: Array[Dictionary] = []
var _aurora_palette_t: float = 0.0

func _ready() -> void:
	_flash_light = get_node_or_null(flash_light_path) as DirectionalLight3D

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	if _flash_energy > 0.0:
		_flash_energy = maxf(0.0, _flash_energy - dt * 11.5)
		if _flash_light != null:
			_flash_light.light_energy = _flash_energy
			_flash_light.visible = _flash_energy > 0.02

	for i in range(_pending_thunders.size() - 1, -1, -1):
		var item: Dictionary = _pending_thunders[i]
		var rem: float = float(item["delay"]) - dt
		if rem <= 0.0:
			thunder_strike_ready.emit(
				float(item["dist"]),
				float(item["orig_delay"]),
				float(item["intensity"])
			)
			_pending_thunders.remove_at(i)
		else:
			item["delay"] = rem

func trigger_lightning_strike(distance_m: float = 420.0, intensity: float = 0.9) -> float:
	var clamped_dist: float = clampf(distance_m, 40.0, 3200.0)
	var clamped_int: float = clampf(intensity, 0.2, 1.5)
	_flash_energy = 2.6 * clamped_int
	if _flash_light != null:
		_flash_light.light_color = Color(0.76, 0.88, 1.0)
		_flash_light.light_energy = _flash_energy
		_flash_light.visible = true

	var delay_sec: float = clamped_dist / COLD_SOUND_SPEED_MS
	_pending_thunders.append({
		"dist": clamped_dist,
		"orig_delay": delay_sec,
		"delay": delay_sec,
		"intensity": clamped_int,
	})
	return delay_sec

func sample_aurora_palette(time_sec: float, blizzard_intensity: float) -> Color:
	_aurora_palette_t = fposmod(time_sec * 0.08, 1.0)
	var green_band: Color = Color(0.16, 0.92, 0.58)
	var violet_band: Color = Color(0.46, 0.28, 0.94)
	var storm_muted: Color = Color(0.32, 0.54, 0.62)
	var wave: float = 0.5 + 0.5 * sin(_aurora_palette_t * TAU)
	return green_band.lerp(violet_band, wave * 0.45).lerp(storm_muted, clampf(blizzard_intensity, 0.0, 1.0) * 0.65)

func get_pending_thunder_count() -> int:
	return _pending_thunders.size()
