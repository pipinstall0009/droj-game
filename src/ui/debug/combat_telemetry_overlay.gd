class_name CombatTelemetryOverlay
extends PanelContainer
## Оверлей боевой телеметрии (DPS, криты, парирования, урон) на основе CombatTelemetryModel.

var telemetry: CombatTelemetryModel = CombatTelemetryModel.new()
var _stats_label: Label = null
var _last_hp: float = -1.0


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(270.0, 145.0)
	_build_ui()
	EventBus.player_strike_landed.connect(_on_player_strike_landed)
	EventBus.player_hp_changed.connect(_on_player_hp_changed)


func _process(delta: float) -> void:
	telemetry.tick(delta)
	if visible and _stats_label != null:
		var s: Dictionary[String, Variant] = telemetry.get_summary()
		_stats_label.text = (
			"DPS (10с): %.1f\n"
			+ "Нанесено урона: %.0f\n"
			+ "Получено урона: %.0f\n"
			+ "Шанс крита: %.1f%% (%d уд.)\n"
			+ "Макс. удар: %.0f"
		) % [
			float(s["dps"]),
			float(s["total_dealt"]),
			float(s["total_taken"]),
			float(s["crit_rate"]) * 100.0,
			int(s["hits"]),
			float(s["max_hit"]),
		]


func toggle_overlay() -> void:
	visible = not visible


func _on_player_strike_landed(_enemy: Node3D, damage: float, is_crit: bool) -> void:
	telemetry.record_outgoing_hit(damage, is_crit, &"player_attack")


func _on_player_hp_changed(current: float, _max_value: float) -> void:
	if _last_hp >= 0.0 and current < _last_hp:
		telemetry.record_incoming_damage(_last_hp - current)
	_last_hp = current


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var vbox := VBoxContainer.new()
	margin.add_child(vbox)

	var hdr := Label.new()
	hdr.text = "COMBAT TELEMETRY"
	hdr.modulate = Color(0.55, 0.88, 1.0)
	vbox.add_child(hdr)

	_stats_label = Label.new()
	_stats_label.text = "DPS: 0.0"
	vbox.add_child(_stats_label)
