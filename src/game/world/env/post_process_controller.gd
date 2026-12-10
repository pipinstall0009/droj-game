class_name PostProcessController
extends CanvasLayer
## Полноэкранный слой пост-обработки (иней по краям и вспышка при получении урона).

const SHADER: Shader = preload("res://shaders/post_process.gdshader")

var _rect: ColorRect = null
var _mat: ShaderMaterial = null
var _hit_flash: float = 0.0
var _last_hp: float = -1.0


func _ready() -> void:
	layer = 5
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	add_child(_rect)

	EventBus.player_warmth_changed.connect(_on_warmth_changed)
	EventBus.player_hp_changed.connect(_on_hp_changed)


func _process(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta * 3.5, 0.0)
		_mat.set_shader_parameter(&"hit_flash", _hit_flash)


func _on_warmth_changed(_body_temp: float, frost_ratio: float) -> void:
	_mat.set_shader_parameter(&"frost_ratio", frost_ratio)


func _on_hp_changed(current: float, _max_value: float) -> void:
	if _last_hp >= 0.0 and current < _last_hp:
		_hit_flash = 1.0
		_mat.set_shader_parameter(&"hit_flash", _hit_flash)
	_last_hp = current
