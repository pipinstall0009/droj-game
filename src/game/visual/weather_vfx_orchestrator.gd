class_name WeatherVfxOrchestrator
extends Node3D
## Оркестратор скандинавской погоды: управляет WorldEnvironment, DirectionalLight3D,
## шейдером северного сияния, объёмным туманом FogVolume и драйвером метели.

@export var world_environment_path: NodePath = NodePath()
@export var sun_light_path: NodePath = NodePath()
@export var moon_light_path: NodePath = NodePath()
@export var fog_volume_path: NodePath = NodePath()

var _world_env: WorldEnvironment = null
var _sun_light: DirectionalLight3D = null
var _moon_light: DirectionalLight3D = null
var _fog_volume: FogVolume = null
var _sky_material: ShaderMaterial = null
var _fog_material: ShaderMaterial = null
var _snow_driver: GpuComputeSnowDriver = null

var _time_of_day_hours: float = 13.5
var _blizzard_intensity: float = 0.25
var _ambient_temp_c: float = -14.0
var _wind_velocity: Vector3 = Vector3(3.2, -1.1, 1.4)
var _last_state: Dictionary = {}

func _ready() -> void:
	_world_env = get_node_or_null(world_environment_path) as WorldEnvironment
	_sun_light = get_node_or_null(sun_light_path) as DirectionalLight3D
	_moon_light = get_node_or_null(moon_light_path) as DirectionalLight3D
	_fog_volume = get_node_or_null(fog_volume_path) as FogVolume

	_setup_sky_and_fog_shaders()
	_snow_driver = GpuComputeSnowDriver.new()
	_snow_driver.name = "GpuComputeSnowDriver"
	add_child(_snow_driver)
	apply_atmosphere_tick(_time_of_day_hours, _blizzard_intensity, _ambient_temp_c, _wind_velocity)

func _process(delta: float) -> void:
	if _snow_driver != null:
		_snow_driver.step_simulation(delta, global_position)

func set_weather_targets(
	time_of_day_hours: float,
	blizzard_intensity: float,
	ambient_temp_c: float,
	wind_velocity: Vector3
) -> void:
	_time_of_day_hours = time_of_day_hours
	_blizzard_intensity = clampf(blizzard_intensity, 0.0, 1.0)
	_ambient_temp_c = ambient_temp_c
	_wind_velocity = wind_velocity
	apply_atmosphere_tick(_time_of_day_hours, _blizzard_intensity, _ambient_temp_c, _wind_velocity)

func apply_quality_preset(tier: int) -> void:
	var cfg: Dictionary = AtmosphereMathCore.get_quality_preset_config(tier)
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.volumetric_fog_enabled = bool(cfg["volumetric_fog"])
	if _snow_driver != null:
		_snow_driver.set_particle_budget(int(cfg["snow_particle_count"]))
	if _fog_volume != null:
		_fog_volume.visible = bool(cfg["volumetric_fog"])

func apply_atmosphere_tick(
	time_of_day_hours: float,
	blizzard_intensity: float,
	ambient_temp_c: float,
	wind_velocity: Vector3
) -> void:
	_last_state = AtmosphereMathCore.evaluate_atmosphere_state(
		time_of_day_hours, blizzard_intensity, ambient_temp_c
	)

	if _sun_light != null:
		_sun_light.light_color = _last_state["sun_color"]
		_sun_light.light_energy = float(_last_state["sun_energy"])
		_sun_light.shadow_normal_bias = float(_last_state["shadow_normal_bias"])
		var sun_dir: Vector3 = _last_state["sun_direction"]
		if sun_dir.length_squared() > 0.001:
			_sun_light.look_at(_sun_light.global_position - sun_dir, Vector3.UP)

	if _moon_light != null:
		_moon_light.light_color = _last_state["moon_color"]
		_moon_light.light_energy = float(_last_state["moon_energy"])

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.fog_enabled = true
		env.fog_density = float(_last_state["fog_density"])
		env.fog_light_color = _last_state["fog_albedo"]
		env.volumetric_fog_density = float(_last_state["volumetric_fog_density"])
		env.volumetric_fog_albedo = _last_state["fog_albedo"]
		env.tonemap_exposure = float(_last_state["exposure_ev"])

	if _sky_material != null:
		_sky_material.set_shader_parameter("zenith_color", _last_state["sky_zenith_color"])
		_sky_material.set_shader_parameter("horizon_color", _last_state["sky_horizon_color"])
		_sky_material.set_shader_parameter("aurora_intensity", float(_last_state["aurora_visibility"]))
		_sky_material.set_shader_parameter("blizzard_overcast", blizzard_intensity)
		_sky_material.set_shader_parameter("star_visibility", float(_last_state["starfield_intensity"]))

	if _fog_material != null:
		_fog_material.set_shader_parameter("base_density", 0.02 + blizzard_intensity * 0.14)
		_fog_material.set_shader_parameter("wind_velocity", wind_velocity)
		_fog_material.set_shader_parameter("fog_albedo", _last_state["fog_albedo"])

	if _snow_driver != null:
		_snow_driver.set_wind_velocity(wind_velocity)

func get_last_atmosphere_state() -> Dictionary:
	return _last_state.duplicate()

func _setup_sky_and_fog_shaders() -> void:
	if _world_env != null and _world_env.environment != null:
		if _world_env.environment.sky != null and _world_env.environment.sky.sky_material is ShaderMaterial:
			_sky_material = _world_env.environment.sky.sky_material as ShaderMaterial
		elif ResourceLoader.exists("res://shaders/aurora_winter_sky.gdshader"):
			var sky_shader: Shader = load("res://shaders/aurora_winter_sky.gdshader") as Shader
			if sky_shader != null:
				_sky_material = ShaderMaterial.new()
				_sky_material.shader = sky_shader
				var sky_res: Sky = Sky.new()
				sky_res.sky_material = _sky_material
				_world_env.environment.sky = sky_res
				_world_env.environment.background_mode = Environment.BG_SKY

	if _fog_volume != null:
		if _fog_volume.material is ShaderMaterial:
			_fog_material = _fog_volume.material as ShaderMaterial
		elif ResourceLoader.exists("res://shaders/volumetric_blizzard_fog.gdshader"):
			var fog_shader: Shader = load("res://shaders/volumetric_blizzard_fog.gdshader") as Shader
			if fog_shader != null:
				_fog_material = ShaderMaterial.new()
				_fog_material.shader = fog_shader
				_fog_volume.material = _fog_material
