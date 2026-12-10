class_name GameConfigDef
extends Resource
## Корневая конфигурация игры, выживания, стримера и бюджетов кадра.

@export_range(1, 100, 1) var total_targets: int = 12
@export_range(20.0, 500.0, 5.0) var play_half_extent: float = 90.0
@export_range(16.0, 128.0, 4.0) var chunk_size: float = 56.0
@export_range(1, 5, 1) var chunk_spawn_radius: int = 2
@export_range(2, 6, 1) var chunk_despawn_radius: int = 3
@export_range(0.5, 10.0, 0.5) var chunk_frame_budget_ms: float = 3.0
@export_range(50.0, 400.0, 10.0) var view_distance: float = 168.0
@export_range(10.0, 300.0, 5.0) var autosave_interval_sec: float = 60.0
@export_range(60.0, 1200.0, 30.0) var day_night_cycle_sec: float = 360.0
@export_range(10, 240, 5) var target_min_fps: int = 60
@export_range(50, 2000, 50) var max_draw_calls_budget: int = 450


func validate() -> Error:
	if chunk_despawn_radius <= chunk_spawn_radius:
		return ERR_INVALID_DATA
	if total_targets <= 0 or play_half_extent <= 0.0 or day_night_cycle_sec <= 0.0:
		return ERR_INVALID_DATA
	return OK
