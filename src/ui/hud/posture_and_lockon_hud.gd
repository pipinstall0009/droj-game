class_name PostureAndLockonHud
extends CanvasLayer
## Боевой HUD: шкала стойки (Posture) игрока и цели, маркер захвата цели (Lock-On)
## и всплывающая подсказка окна парирования / добивания (Riposte).

var _root_panel: VBoxContainer = null
var _player_posture_bar: ProgressBar = null
var _target_hp_bar: ProgressBar = null
var _target_posture_bar: ProgressBar = null
var _lockon_label: Label = null
var _riposte_prompt: Label = null

func _ready() -> void:
	layer = 50
	_build_hud()

func update_player_posture(current_posture: float, max_posture: float) -> void:
	if _player_posture_bar != null:
		_player_posture_bar.max_value = maxf(1.0, max_posture)
		_player_posture_bar.value = clampf(current_posture, 0.0, max_posture)

func update_locked_target(
	target_name: String,
	hp: float,
	max_hp: float,
	posture: float,
	max_posture: float,
	riposte_ready: bool
) -> void:
	if _lockon_label != null:
		_lockon_label.text = "Цель: %s" % target_name if not target_name.is_empty() else "Цель: не захвачена"
	if _target_hp_bar != null:
		_target_hp_bar.max_value = maxf(1.0, max_hp)
		_target_hp_bar.value = clampf(hp, 0.0, max_hp)
	if _target_posture_bar != null:
		_target_posture_bar.max_value = maxf(1.0, max_posture)
		_target_posture_bar.value = clampf(posture, 0.0, max_posture)
	if _riposte_prompt != null:
		_riposte_prompt.visible = riposte_ready

func get_hud_summary() -> Dictionary:
	return {
		"player_posture": _player_posture_bar.value if _player_posture_bar != null else 0.0,
		"target_hp": _target_hp_bar.value if _target_hp_bar != null else 0.0,
		"target_posture": _target_posture_bar.value if _target_posture_bar != null else 0.0,
		"riposte_visible": _riposte_prompt.visible if _riposte_prompt != null else false,
	}

func _build_hud() -> void:
	_root_panel = VBoxContainer.new()
	_root_panel.name = "CombatPostureHudBox"
	_root_panel.position = Vector2(24.0, 96.0)
	add_child(_root_panel)

	var p_lbl: Label = Label.new()
	p_lbl.text = "Стойка игрока"
	_player_posture_bar = ProgressBar.new()
	_player_posture_bar.custom_minimum_size = Vector2(240.0, 14.0)
	_root_panel.add_child(p_lbl)
	_root_panel.add_child(_player_posture_bar)

	_lockon_label = Label.new()
	_lockon_label.text = "Цель: не захвачена"
	_target_hp_bar = ProgressBar.new()
	_target_hp_bar.custom_minimum_size = Vector2(240.0, 14.0)
	_target_posture_bar = ProgressBar.new()
	_target_posture_bar.custom_minimum_size = Vector2(240.0, 12.0)

	_riposte_prompt = Label.new()
	_riposte_prompt.text = "[R] КОНТРУДАР (RIPOSTE)"
	_riposte_prompt.visible = false

	_root_panel.add_child(_lockon_label)
	_root_panel.add_child(_target_hp_bar)
	_root_panel.add_child(_target_posture_bar)
	_root_panel.add_child(_riposte_prompt)
