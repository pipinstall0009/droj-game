class_name BiomeZoneDef
extends Resource
## Описание параметров биома (плотность пропов, температура среды, локализация).

@export var zone_id: StringName = &"village"
@export var title_key: StringName = &"ZONE_VILLAGE"
@export var ground_color: Color = Color(0.74, 0.80, 0.86)
@export var debug_color: Color = Color(0.79, 0.64, 0.15)
@export_range(0, 50, 1) var trees_per_chunk: int = 8
@export_range(0, 50, 1) var rocks_per_chunk: int = 4
@export_range(0, 10, 1) var campfires_per_chunk: int = 0
@export_range(0, 10, 1) var ruins_per_chunk: int = 0
@export_range(-40.0, 25.0, 1.0) var ambient_temp_celsius: float = -12.0


func validate() -> Error:
	if zone_id == &"" or title_key == &"":
		return ERR_INVALID_DATA
	if trees_per_chunk < 0 or rocks_per_chunk < 0:
		return ERR_INVALID_DATA
	return OK
