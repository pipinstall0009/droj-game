class_name VisualAudioSettingsPanel
extends PanelContainer
## Панель настроек графики и звука: выбор пресета качества (LOW..ULTRA),
## переключение объёмного тумана/GPU-снега и ползунки громкости шин AudioServer.

signal quality_preset_selected(tier: int)
signal bus_volume_changed(bus_name: String, linear_01: float)
signal volumetric_fog_toggled(enabled: bool)

var _preset_option: OptionButton = null
var _fog_toggle: CheckButton = null
var _master_slider: HSlider = null
var _sfx_slider: HSlider = null
var _ambience_slider: HSlider = null
var _music_slider: HSlider = null

func _ready() -> void:
	_build_ui()

func get_selected_quality_tier() -> int:
	if _preset_option == null:
		return AtmosphereMathCore.QualityTier.HIGH
	return _preset_option.selected

func apply_preset_index(tier: int) -> void:
	var clamped: int = clampi(tier, 0, 3)
	if _preset_option != null:
		_preset_option.selected = clamped
	var cfg: Dictionary = AtmosphereMathCore.get_quality_preset_config(clamped)
	if _fog_toggle != null:
		_fog_toggle.button_pressed = bool(cfg["volumetric_fog"])
	quality_preset_selected.emit(clamped)

func _build_ui() -> void:
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "SettingsLayout"
	add_child(vbox)

	var title: Label = Label.new()
	title.text = "Графика и звук"
	vbox.add_child(title)

	var preset_row: HBoxContainer = HBoxContainer.new()
	var preset_lbl: Label = Label.new()
	preset_lbl.text = "Качество графики:"
	_preset_option = OptionButton.new()
	_preset_option.add_item("Низкое (LOW)", AtmosphereMathCore.QualityTier.LOW)
	_preset_option.add_item("Среднее (MEDIUM)", AtmosphereMathCore.QualityTier.MEDIUM)
	_preset_option.add_item("Высокое (HIGH)", AtmosphereMathCore.QualityTier.HIGH)
	_preset_option.add_item("Ультра (ULTRA)", AtmosphereMathCore.QualityTier.ULTRA)
	_preset_option.selected = AtmosphereMathCore.QualityTier.HIGH
	_preset_option.item_selected.connect(_on_preset_selected)
	preset_row.add_child(preset_lbl)
	preset_row.add_child(_preset_option)
	vbox.add_child(preset_row)

	_fog_toggle = CheckButton.new()
	_fog_toggle.text = "Объёмный туман и GPU-метель"
	_fog_toggle.button_pressed = true
	_fog_toggle.toggled.connect(_on_fog_toggled)
	vbox.add_child(_fog_toggle)

	_master_slider = _add_volume_row(vbox, "Общая громкость", "Master", 0.90)
	_sfx_slider = _add_volume_row(vbox, "Эффекты (SFX)", "SFX", 0.85)
	_ambience_slider = _add_volume_row(vbox, "Атмосфера и ветер", "Ambience", 0.80)
	_music_slider = _add_volume_row(vbox, "Музыка", "Music", 0.72)

func _add_volume_row(parent: VBoxContainer, label_text: String, bus_name: String, initial_val: float) -> HSlider:
	var row: HBoxContainer = HBoxContainer.new()
	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(180.0, 0.0)
	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.02
	slider.value = initial_val
	slider.custom_minimum_size = Vector2(200.0, 20.0)
	slider.value_changed.connect(func(v: float) -> void:
		bus_volume_changed.emit(bus_name, v)
	)
	row.add_child(lbl)
	row.add_child(slider)
	parent.add_child(row)
	return slider

func _on_preset_selected(index: int) -> void:
	apply_preset_index(index)

func _on_fog_toggled(pressed: bool) -> void:
	volumetric_fog_toggled.emit(pressed)
