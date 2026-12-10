class_name PauseMenuController
extends Control
## Контроллер меню паузы.

@onready var _btn_resume: Button = $CenterContainer/VBox/BtnResume
@onready var _btn_save: Button = $CenterContainer/VBox/BtnSave
@onready var _btn_menu: Button = $CenterContainer/VBox/BtnMenu


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	visible = false
	_btn_resume.text = tr(&"UI_RESUME")
	_btn_save.text = tr(&"UI_SAVE")
	_btn_menu.text = tr(&"UI_TO_MENU")

	_btn_resume.pressed.connect(_on_resume_pressed)
	_btn_save.pressed.connect(_on_save_pressed)
	_btn_menu.pressed.connect(_on_menu_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause"):
		return
	if GameSession.current_state == GameSession.AppState.GAMEPLAY:
		_set_open(true)
	elif GameSession.current_state == GameSession.AppState.PAUSED:
		_set_open(false)


func _set_open(open: bool) -> void:
	visible = open
	GameSession.set_paused(open)


func _on_resume_pressed() -> void:
	_set_open(false)


func _on_save_pressed() -> void:
	GameSession.save_current_game(GameSession.AUTOSAVE_SLOT)


func _on_menu_pressed() -> void:
	GameSession.return_to_menu()
