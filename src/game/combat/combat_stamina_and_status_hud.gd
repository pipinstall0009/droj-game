class_name CombatStaminaAndStatusHud
extends Control

## Боевой HUD для отображения стамины, активного элементального баффа оружия,
## шкалы здоровья/стойки босса и предупреждения о неблокируемой атаке (kanji cue).

@export var max_stamina: float = 120.0

var _stamina_bar: ProgressBar = null
var _buff_label: Label = null
var _boss_panel: VBoxContainer = null
var _boss_name_label: Label = null
var _boss_hp_bar: ProgressBar = null
var _boss_posture_bar: ProgressBar = null
var _perilous_label: Label = null
var _perilous_timer: float = 0.0


func _ready() -> void:
	_build_hud()


func _process(delta: float) -> void:
	if _perilous_timer > 0.0 and _perilous_label != null:
		_perilous_timer = maxf(0.0, _perilous_timer - delta)
		_perilous_label.visible = _perilous_timer > 0.0
		_perilous_label.modulate.a = clampf(_perilous_timer * 2.5, 0.0, 1.0)


func update_stamina(current: float, max_val: float, exhausted: bool) -> void:
	if _stamina_bar == null:
		return
	_stamina_bar.max_value = maxf(1.0, max_val)
	_stamina_bar.value = clampf(current, 0.0, max_val)
	_stamina_bar.modulate = Color(1.0, 0.35, 0.28, 1.0) if exhausted else Color(0.32, 0.92, 0.56, 1.0)


func update_weapon_buff(buff_name: String, remaining_sec: float) -> void:
	if _buff_label == null:
		return
	if remaining_sec <= 0.0 or buff_name.is_empty():
		_buff_label.visible = false
	else:
		_buff_label.visible = true
		_buff_label.text = "%s: %.1f с" % [buff_name, remaining_sec]


func update_boss_hud(visible_flag: bool, boss_name: String, hp_ratio: float, posture_ratio: float) -> void:
	if _boss_panel == null:
		return
	_boss_panel.visible = visible_flag
	if not visible_flag:
		return
	_boss_name_label.text = boss_name
	_boss_hp_bar.value = clampf(hp_ratio * 100.0, 0.0, 100.0)
	_boss_posture_bar.value = clampf(posture_ratio * 100.0, 0.0, 100.0)


func show_perilous_warning(duration_sec: float = 0.75) -> void:
	_perilous_timer = maxf(0.1, duration_sec)
	if _perilous_label != null:
		_perilous_label.visible = true


func _build_hud() -> void:
	_stamina_bar = ProgressBar.new()
	_stamina_bar.position = Vector2(24.0, 64.0)
	_stamina_bar.size = Vector2(240.0, 16.0)
	_stamina_bar.max_value = max_stamina
	_stamina_bar.value = max_stamina
	add_child(_stamina_bar)

	_buff_label = Label.new()
	_buff_label.position = Vector2(24.0, 88.0)
	_buff_label.visible = false
	add_child(_buff_label)

	_boss_panel = VBoxContainer.new()
	_boss_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_boss_panel.offset_left = 180.0
	_boss_panel.offset_right = -180.0
	_boss_panel.offset_top = -96.0
	_boss_panel.offset_bottom = -24.0
	_boss_panel.visible = false
	add_child(_boss_panel)

	_boss_name_label = Label.new()
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_panel.add_child(_boss_name_label)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.modulate = Color(0.88, 0.22, 0.22, 1.0)
	_boss_panel.add_child(_boss_hp_bar)

	_boss_posture_bar = ProgressBar.new()
	_boss_posture_bar.modulate = Color(0.98, 0.76, 0.24, 1.0)
	_boss_panel.add_child(_boss_posture_bar)

	_perilous_label = Label.new()
	_perilous_label.text = "ОПАСНАЯ АТАКА!"
	_perilous_label.modulate = Color(1.0, 0.18, 0.12, 1.0)
	_perilous_label.add_theme_font_size_override(&"font_size", 32)
	_perilous_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_perilous_label.offset_top = 120.0
	_perilous_label.visible = false
	add_child(_perilous_label)
