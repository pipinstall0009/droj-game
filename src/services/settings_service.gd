extends Node
## Сервис настроек графики и звука (Autoload: SettingsService).

enum QualityPreset {
	LOW,
	MEDIUM,
	HIGH,
}

const SETTINGS_PATH: String = "user://settings.json"

var quality_preset: QualityPreset = QualityPreset.HIGH
var master_volume: float = 0.85
var view_distance: float = 168.0
var snow_enabled: bool = true
var shadows_enabled: bool = true


func _ready() -> void:
	load_settings()


func apply_quality_preset(preset: QualityPreset) -> void:
	quality_preset = preset
	match preset:
		QualityPreset.LOW:
			view_distance = 110.0
			snow_enabled = false
			shadows_enabled = false
		QualityPreset.MEDIUM:
			view_distance = 140.0
			snow_enabled = true
			shadows_enabled = false
		QualityPreset.HIGH:
			view_distance = 168.0
			snow_enabled = true
			shadows_enabled = true


func get_quality_profile() -> Dictionary[String, Variant]:
	return {
		"quality_preset": quality_preset,
		"master_volume": master_volume,
		"view_distance": view_distance,
		"snow_enabled": snow_enabled,
		"shadows_enabled": shadows_enabled,
	}


func load_settings() -> Error:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return OK
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var json := JSON.new()
	var err: Error = json.parse(file.get_as_text())
	file.close()
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR

	var data: Dictionary = json.data
	apply_quality_preset(clampi(int(data.get("quality_preset", QualityPreset.HIGH)), 0, 2) as QualityPreset)
	master_volume = clampf(float(data.get("master_volume", 0.85)), 0.0, 1.0)
	view_distance = clampf(float(data.get("view_distance", view_distance)), 80.0, 240.0)
	snow_enabled = bool(data.get("snow_enabled", snow_enabled))
	shadows_enabled = bool(data.get("shadows_enabled", shadows_enabled))
	return OK


func save_settings() -> Error:
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var payload: Dictionary[String, Variant] = get_quality_profile()
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return OK
