class_name AtmosphereDirector
extends Node3D
## Сценовый контроллер атмосферного освещения, тумана и полярного сияния (Aurora Borealis).

var _world_env: WorldEnvironment = null
var _sun_light: DirectionalLight3D = null
var _aurora_ribbon: MeshInstance3D = null
var _aurora_mat: StandardMaterial3D = null
var _sway_phase: float = 0.0


func setup(world_env: WorldEnvironment, sun_light: DirectionalLight3D) -> void:
	_world_env = world_env
	_sun_light = sun_light
	_build_aurora_ribbon()


func update_atmosphere(
	delta: float,
	time_of_day_01: float,
	fog_multiplier: float,
	aurora_intensity: float,
	zone: BiomeLayoutModel.Zone
) -> void:
	var state: Dictionary[String, Variant] = AtmosphereLightingModel.evaluate_atmosphere(
		time_of_day_01, fog_multiplier, aurora_intensity, zone
	)

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.background_color = state["sky_color"] as Color
		env.fog_light_color = state["fog_color"] as Color
		env.fog_density = float(state["fog_density"])
		env.ambient_light_energy = float(state["ambient_energy"])

	if _sun_light != null:
		_sun_light.light_color = state["sun_color"] as Color
		_sun_light.light_energy = float(state["sun_energy"])

	var alpha: float = float(state["aurora_alpha"])
	if _aurora_ribbon != null and _aurora_mat != null:
		_aurora_ribbon.visible = alpha > 0.05
		if _aurora_ribbon.visible:
			_sway_phase += delta * 0.65
			_aurora_ribbon.position.x = sin(_sway_phase) * 8.0
			_aurora_mat.emission_energy_multiplier = 1.6 * alpha


func _build_aurora_ribbon() -> void:
	var parts: Array[Dictionary] = []
	var c_teal := Color(0.18, 0.92, 0.72)
	var c_violet := Color(0.45, 0.35, 0.95)
	for i: int in range(10):
		var angle: float = (float(i) - 4.5) * 0.24
		var spire: ArrayMesh = MeshMergerUtils.build_spire_segment(
			3.2, 16.0, 4, Vector3(sin(float(i)) * 1.4, 0.0, 0.0), c_teal, c_violet
		)
		var pos := Vector3(sin(angle) * 78.0, 42.0 + cos(float(i) * 0.7) * 3.5, -cos(angle) * 78.0)
		var xf := Transform3D(Basis.from_euler(Vector3(0.0, angle, 0.15)), pos)
		parts.append({"mesh": spire, "transform": xf, "color": Color.WHITE})

	_aurora_mat = StandardMaterial3D.new()
	_aurora_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aurora_mat.vertex_color_use_as_albedo = true
	_aurora_mat.emission_enabled = true
	_aurora_mat.emission = Color(0.25, 0.88, 0.76)
	_aurora_mat.emission_energy_multiplier = 1.2

	_aurora_ribbon = MeshInstance3D.new()
	_aurora_ribbon.mesh = MeshMergerUtils.merge_primitives(parts, _aurora_mat)
	_aurora_ribbon.visible = false
	add_child(_aurora_ribbon)
