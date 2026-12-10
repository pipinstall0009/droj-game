class_name SettingsMenuController
extends Control
## Контроллер меню настроек (пресеты качества, громкость, тени, снег).

signal closed

@onready var _preset_option: OptionButton = $Panel/VBox/PresetRow/PresetOption
@onready var _volume_slider: HSlider = $Panel/VBox/VolumeRow/VolumeSlider
@onready var _shadows_check: CheckButton = $Panel/VBox/ShadowsCheck
@onready var _snow_check: CheckButton = $Panel/VBox/SnowCheck
@onready var _btn_apply: Button = $Panel/VBox/Buttons/BtnApply
@onready var _btn_back: Button = $Panel/VBox/Buttons/BtnBack


func _ready() -> void:
	visible = false
	_preset_option.clear()
	_preset_option.add_item("LOW", SettingsService.QualityPreset.LOW)
	_preset_option.add_item("MEDIUM", SettingsService.QualityPreset.MEDIUM)
	_preset_option.add_item("HIGH", SettingsService.QualityPreset.HIGH)

	_btn_apply.text = tr(&"UI_APPLY")
	_btn_back.text = tr(&"UI_BACK")

	_preset_option.item_selected.connect(_on_preset_selected)
	_btn_apply.pressed.connect(_on_apply_pressed)
	_btn_back.pressed.connect(_on_back_pressed)
	_sync_from_service()


func open_menu() -> void:
	_sync_from_service()
	visible = true


func _sync_from_service() -> void:
	_preset_option.select(int(SettingsService.quality_preset))
	_volume_slider.value = SettingsService.master_volume
	_shadows_check.button_pressed = SettingsService.shadows_enabled
	_snow_check.button_pressed = SettingsService.snow_enabled


func _on_preset_selected(index: int) -> void:
	SettingsService.apply_quality_preset(index as SettingsService.QualityPreset)
	_sync_from_service()


func _on_apply_pressed() -> void:
	SettingsService.master_volume = float(_volume_slider.value)
	SettingsService.shadows_enabled = _shadows_check.button_pressed
	SettingsService.snow_enabled = _snow_check.button_pressed
	SettingsService.save_settings()
	visible = false
	closed.emit()


func _on_back_pressed() -> void:
	visible = false
	closed.emit()
