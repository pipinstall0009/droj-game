class_name ProceduralPbrMaterialKit
extends RefCounted
## Реестр PBR- и шейдерных материалов «Дрожь»: искрящийся снег, преломляющий лёд,
## замерзающий фьорд, пламя очага и руническая сталь с кэшированием и безопасным fallback.

const MAT_SNOW_SPARKLE: StringName = &"snow_sparkle"
const MAT_GLACIAL_ICE: StringName = &"glacial_ice"
const MAT_FJORD_WATER: StringName = &"fjord_water"
const MAT_HEARTH_FIRE: StringName = &"hearth_fire"
const MAT_RUNIC_STEEL: StringName = &"runic_steel"

var _cache: Dictionary = {}

func get_material(key: StringName) -> Material:
	if _cache.has(key):
		return _cache[key] as Material

	var mat: Material = null
	match key:
		MAT_SNOW_SPARKLE:
			mat = _load_shader_or_pbr("res://shaders/snow_sparkle_pbr.gdshader", Color(0.90, 0.94, 0.98), 0.78, 0.0)
		MAT_GLACIAL_ICE:
			mat = _load_shader_or_pbr("res://shaders/ice_refraction_caustics.gdshader", Color(0.56, 0.84, 0.96), 0.12, 0.02)
		MAT_FJORD_WATER:
			mat = _load_shader_or_pbr("res://shaders/water_fjord_ice_edge.gdshader", Color(0.10, 0.28, 0.38), 0.08, 0.04)
		MAT_HEARTH_FIRE:
			mat = _load_shader_or_pbr("res://shaders/campfire_volumetric_ember.gdshader", Color(1.0, 0.45, 0.10), 0.90, 0.0)
		MAT_RUNIC_STEEL:
			mat = _load_shader_or_pbr("res://shaders/runic_weapon_aura.gdshader", Color(0.45, 0.50, 0.56), 0.32, 0.88)
		_:
			mat = _make_standard_pbr(Color(0.65, 0.68, 0.72), 0.65, 0.0)

	_cache[key] = mat
	return mat

func set_runic_weapon_charge(charge_01: float, rune_color: Color) -> void:
	var mat: Material = get_material(MAT_RUNIC_STEEL)
	if mat is ShaderMaterial:
		var sm: ShaderMaterial = mat as ShaderMaterial
		sm.set_shader_parameter("rune_charge", clampf(charge_01, 0.0, 1.0))
		sm.set_shader_parameter("rune_color", rune_color)

func set_fjord_freeze_edge(freeze_01: float) -> void:
	var mat: Material = get_material(MAT_FJORD_WATER)
	if mat is ShaderMaterial:
		var sm: ShaderMaterial = mat as ShaderMaterial
		sm.set_shader_parameter("freeze_edge", clampf(freeze_01, 0.0, 1.0))

func get_cached_count() -> int:
	return _cache.size()

func clear_cache() -> void:
	_cache.clear()

func _load_shader_or_pbr(shader_path: String, albedo: Color, roughness: float, metallic: float) -> Material:
	if ResourceLoader.exists(shader_path):
		var sh: Shader = load(shader_path) as Shader
		if sh != null:
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = sh
			return sm
	return _make_standard_pbr(albedo, roughness, metallic)

func _make_standard_pbr(albedo: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = roughness
	mat.metallic = metallic
	return mat
