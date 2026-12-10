class_name CombatImpactAudioRouter
extends Node
## Маршрутизатор боевого звука: связывает события парирования, ударов, выстрелов из лука
## и шагов с ProceduralFoleyPlayer, SpatialAudioBusManager и тряской камеры.

@export var foley_player_path: NodePath = NodePath()
@export var bus_manager_path: NodePath = NodePath()
@export var camera_fx_path: NodePath = NodePath()

var _foley: ProceduralFoleyPlayer = null
var _bus_mgr: SpatialAudioBusManager = null
var _cam_fx: CinematicCameraFxDirector = null
var _routed_events: int = 0

func _ready() -> void:
	_foley = get_node_or_null(foley_player_path) as ProceduralFoleyPlayer
	_bus_mgr = get_node_or_null(bus_manager_path) as SpatialAudioBusManager
	_cam_fx = get_node_or_null(camera_fx_path) as CinematicCameraFxDirector

func bind_targets(
	foley: ProceduralFoleyPlayer,
	bus_mgr: SpatialAudioBusManager,
	cam_fx: CinematicCameraFxDirector
) -> void:
	_foley = foley
	_bus_mgr = bus_mgr
	_cam_fx = cam_fx

func on_parry_success(pan: float = 0.0, seed_val: int = 101) -> void:
	_routed_events += 1
	if _foley != null:
		_foley.trigger_foley(ProceduralFoleyPlayer.FoleyType.PARRY_CLANG, 1.05, pan, 1.04, seed_val)
	if _bus_mgr != null:
		_bus_mgr.trigger_combat_duck(0.55)
	if _cam_fx != null:
		_cam_fx.add_trauma(0.45)
		_cam_fx.trigger_fov_punch(-4.2)

func on_heavy_slash(pan: float = 0.0, seed_val: int = 202) -> void:
	_routed_events += 1
	if _foley != null:
		_foley.trigger_foley(ProceduralFoleyPlayer.FoleyType.BLADE_WHOOSH, 0.9, pan, 0.92, seed_val)
	if _cam_fx != null:
		_cam_fx.add_trauma(0.22)

func on_bow_release(pan: float = 0.0, seed_val: int = 303) -> void:
	_routed_events += 1
	if _foley != null:
		_foley.trigger_foley(ProceduralFoleyPlayer.FoleyType.BOW_TWANG, 0.85, pan, 1.0, seed_val)

func on_footstep(is_snow: bool, pan: float = 0.0, seed_val: int = 404) -> void:
	_routed_events += 1
	if _foley != null:
		var kind: int = ProceduralFoleyPlayer.FoleyType.SNOW_STEP if is_snow else ProceduralFoleyPlayer.FoleyType.STONE_STEP
		_foley.trigger_foley(kind, 0.72, pan, 1.0, seed_val)

func get_routed_event_count() -> int:
	return _routed_events
