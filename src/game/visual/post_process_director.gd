class_name PostProcessDirector
extends CanvasLayer
## Управляет полноэкранным пост-обрабатывающим шейдером frost_hit_postprocess.gdshader:
## обморожение краёв экрана, хроматическая аберрация при ударе и радиальная волна парирования.

@export var frost_shader_path: String = "res://shaders/frost_hit_postprocess.gdshader"

var _overlay_rect: ColorRect = null
var _material: ShaderMaterial = null
var _frost_level: float = 0.0
var _hit_flash: float = 0.0
var _parry_wave: float = 0.0
var _aberration_enabled: bool = true

func _ready() -> void:
	layer = 40
	_overlay_rect = ColorRect.new()
	_overlay_rect.name = "FrostPostProcessRect"
	_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if ResourceLoader.exists(frost_shader_path):
		var sh: Shader = load(frost_shader_path) as Shader
		if sh != null:
			_material = ShaderMaterial.new()
			_material.shader = sh
			_overlay_rect.material = _material

	add_child(_overlay_rect)
	_sync_shader_params()

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - dt * 3.2)
	if _parry_wave > 0.0:
		_parry_wave = maxf(0.0, _parry_wave - dt * 2.6)
	_sync_shader_params()

func set_hypothermia_ratio(ratio_01: float) -> void:
	_frost_level = clampf(ratio_01, 0.0, 1.0)

func trigger_damage_flash(intensity: float = 0.85) -> void:
	_hit_flash = clampf(maxf(_hit_flash, intensity), 0.0, 1.0)

func trigger_parry_shockwave(intensity: float = 1.0) -> void:
	_parry_wave = clampf(maxf(_parry_wave, intensity), 0.0, 1.0)

func set_aberration_enabled(enabled: bool) -> void:
	_aberration_enabled = enabled

func get_state_snapshot() -> Dictionary:
	return {
		"frost_level": _frost_level,
		"hit_flash": _hit_flash,
		"parry_wave": _parry_wave,
		"aberration_enabled": _aberration_enabled,
	}

func _sync_shader_params() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("frost_intensity", _frost_level)
	_material.set_shader_parameter("hit_flash", _hit_flash if _aberration_enabled else 0.0)
	_material.set_shader_parameter("parry_pulse", _parry_wave)
