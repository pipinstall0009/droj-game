class_name SaveLoadMenuController
extends Control
## Контроллер меню слотов сохранения и загрузки (3 слота).

signal closed

@onready var _slot_0_btn: Button = $Panel/VBox/Slot0
@onready var _slot_1_btn: Button = $Panel/VBox/Slot1
@onready var _slot_2_btn: Button = $Panel/VBox/Slot2
@onready var _btn_back: Button = $Panel/VBox/BtnBack

var _is_save_mode: bool = false


func _ready() -> void:
	visible = false
	_btn_back.text = tr(&"UI_BACK")
	_slot_0_btn.pressed.connect(func() -> void: _on_slot_pressed(0))
	_slot_1_btn.pressed.connect(func() -> void: _on_slot_pressed(1))
	_slot_2_btn.pressed.connect(func() -> void: _on_slot_pressed(2))
	_btn_back.pressed.connect(_on_back_pressed)


func open_menu(save_mode: bool) -> void:
	_is_save_mode = save_mode
	_refresh_slots()
	visible = true


func _refresh_slots() -> void:
	var buttons: Array[Button] = [_slot_0_btn, _slot_1_btn, _slot_2_btn]
	for slot: int in range(buttons.size()):
		var summary: Dictionary[String, Variant] = SaveService.get_slot_summary(slot)
		if bool(summary.get("exists", false)):
			var mins: int = int(float(summary["playtime_sec"]) / 60.0)
			buttons[slot].text = "Slot %d · %d/%d · %dm" % [
				slot + 1,
				int(summary["cleared"]),
				int(summary["total"]),
				mins,
			]
			buttons[slot].disabled = false
		else:
			buttons[slot].text = "Slot %d · %s" % [slot + 1, tr(&"UI_EMPTY_SLOT")]
			buttons[slot].disabled = not _is_save_mode


func _on_slot_pressed(slot: int) -> void:
	if _is_save_mode:
		GameSession.save_current_game(slot)
		_refresh_slots()
	else:
		visible = false
		GameSession.load_game(slot)


func _on_back_pressed() -> void:
	visible = false
	closed.emit()
