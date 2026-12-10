class_name MaterialKit
extends RefCounted
## Flyweight-фабрика и кэш StandardMaterial3D / ShaderMaterial для минимизации GPU pipeline flushes.

const SNOW_TERRAIN_SHADER: Shader = preload("res://shaders/snow_terrain.gdshader")
const FROST_FOLIAGE_SHADER: Shader = preload("res://shaders/frost_foliage.gdshader")

static var _flat_cache: Dictionary[String, StandardMaterial3D] = {}


## Возвращает кэшированный StandardMaterial3D (Flyweight) по квантованному ключу параметров.
static func flat(
	albedo: Color,
	roughness_val: float = 0.85,
	metallic_val: float = 0.0,
	emission_color: Color = Color.BLACK,
	emission_energy: float = 0.0,
	use_vertex_color: bool = false
) -> StandardMaterial3D:
	var key: String = "%d_%d_%d_%d|%d|%d|%d_%d_%d_%d|%d" % [
		roundi(albedo.r * 255.0),
		roundi(albedo.g * 255.0),
		roundi(albedo.b * 255.0),
		roundi(albedo.a * 255.0),
		roundi(roughness_val * 100.0),
		roundi(metallic_val * 100.0),
		roundi(emission_color.r * 255.0),
		roundi(emission_color.g * 255.0),
		roundi(emission_color.b * 255.0),
		roundi(emission_energy * 100.0),
		1 if use_vertex_color else 0,
	]
	if _flat_cache.has(key):
		return _flat_cache[key]

	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	mat.vertex_color_use_as_albedo = use_vertex_color
	if albedo.a < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_color
		mat.emission_energy_multiplier = emission_energy

	_flat_cache[key] = mat
	return mat


static func create_snow_terrain_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SNOW_TERRAIN_SHADER
	return mat


static func create_foliage_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FROST_FOLIAGE_SHADER
	return mat


static func get_cached_material_count() -> int:
	return _flat_cache.size()
