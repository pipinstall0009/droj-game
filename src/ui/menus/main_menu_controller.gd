class_name MainMenuController
extends Control
## Контроллер главного меню (scenes/main.tscn).

@onready var _btn_play: Button = $CenterContainer/VBox/BtnPlay
@onready var _btn_continue: Button = $CenterContainer/VBox/BtnContinue
@onready var _btn_settings: Button = $CenterContainer/VBox/BtnSettings
@onready var _btn_quit: Button = $CenterContainer/VBox/BtnQuit
@onready var _settings_menu: SettingsMenuController = $SettingsMenu
@onready var _save_load_menu: SaveLoadMenuController = $SaveLoadMenu


func _ready() -> void:
	_btn_play.text = tr(&"UI_PLAY")
	_btn_continue.text = tr(&"UI_CONTINUE")
	_btn_settings.text = tr(&"UI_SETTINGS")
	_btn_quit.text = tr(&"UI_QUIT")
	_btn_continue.disabled = not SaveService.has_any_save()

	_btn_play.pressed.connect(_on_play_pressed)
	_btn_continue.pressed.connect(_on_continue_pressed)
	_btn_settings.pressed.connect(_on_settings_pressed)
	_btn_quit.pressed.connect(_on_quit_pressed)


func _on_play_pressed() -> void:
	GameSession.start_new_game()


func _on_continue_pressed() -> void:
	_save_load_menu.open_menu(false)


func _on_settings_pressed() -> void:
	_settings_menu.open_menu()


func _on_quit_pressed() -> void:
	get_tree().quit()
