class_name WorldMapPanel
extends PanelContainer
## Интерактивная карта секторов (клавиша M): 6 биомов, костры, ориентиры, позиция игрока и статистика кодекса.

var _codex: ExplorationCodexModel = null
var _player_pos: Vector3 = Vector3.ZERO
var _map_canvas: Control = null
var _stats_label: Label = null


func _ready() -> void:
	visible = false
	_build_ui()


func toggle_map(codex: ExplorationCodexModel, player_pos: Vector3) -> void:
	_codex = codex
	_player_pos = player_pos
	visible = not visible
	if visible:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_refresh_stats()
		if _map_canvas != null:
			_map_canvas.queue_redraw()
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _build_ui() -> void:
	custom_minimum_size = Vector2(560.0, 460.0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = tr(&"UI_WORLD_MAP_TITLE")
	vbox.add_child(title)

	_map_canvas = Control.new()
	_map_canvas.custom_minimum_size = Vector2(520.0, 320.0)
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_canvas.draw.connect(_on_draw_map)
	vbox.add_child(_map_canvas)

	_stats_label = Label.new()
	vbox.add_child(_stats_label)


func _refresh_stats() -> void:
	if _codex == null:
		_stats_label.text = ""
		return
	var pct: int = roundi(_codex.get_discovery_ratio() * 100.0)
	_stats_label.text = tr(&"UI_CODEX_SUMMARY") % [pct, _codex.get_total_defeated(), roundi(_codex.distance_traveled_m)]


func _on_draw_map() -> void:
	if _map_canvas == null:
		return
	var size_v: Vector2 = _map_canvas.size
	var center: Vector2 = size_v * 0.5
	_map_canvas.draw_rect(Rect2(Vector2.ZERO, size_v), Color(0.05, 0.08, 0.13, 0.95), true)
	_map_canvas.draw_rect(Rect2(Vector2.ZERO, size_v), Color(0.32, 0.45, 0.62, 0.8), false, 2.0)

	var scale_px: float = 1.3
	var font: Font = ThemeDB.fallback_font
	for spec: Dictionary in ZoneLandmarkBuilder.LANDMARK_SPECS:
		var p2: Vector2 = spec["pos"] as Vector2
		var screen_p: Vector2 = center + p2 * scale_px
		var col: Color = spec["color"] as Color
		_map_canvas.draw_circle(screen_p, 8.0, col)
		if font != null:
			_map_canvas.draw_string(font, screen_p + Vector2(10.0, 4.0), str(spec["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.90, 0.98))

	var player_screen: Vector2 = center + Vector2(_player_pos.x, _player_pos.z) * scale_px
	_map_canvas.draw_circle(player_screen, 6.0, Color(1.0, 0.35, 0.35))
