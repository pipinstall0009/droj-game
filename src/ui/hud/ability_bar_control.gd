class_name AbilityBarControl
extends Control
## Кастомный виджет панели активных способностей (Q / R) с визуализацией кулдауна через _draw().

const SLOT_SIZE: Vector2 = Vector2(68.0, 68.0)
const SLOT_GAP: float = 12.0
const HOTKEYS: Array[String] = ["Q", "R", "F", "4"]

var _snapshots: Array[Dictionary] = []


func _ready() -> void:
	custom_minimum_size = Vector2(160.0, 76.0)
	size = Vector2(160.0, 76.0)
	EventBus.ability_slots_updated.connect(_on_slots_updated)


func _on_slots_updated(snapshots: Array[Dictionary]) -> void:
	_snapshots = snapshots
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	for i: int in range(mini(_snapshots.size(), 4)):
		var snap: Dictionary = _snapshots[i]
		var pos := Vector2(float(i) * (SLOT_SIZE.x + SLOT_GAP), 0.0)
		var rect := Rect2(pos, SLOT_SIZE)

		draw_rect(rect, Color(0.08, 0.11, 0.17, 0.85), true)
		var border_col: Color = Color(0.38, 0.72, 0.96, 0.9) if not bool(snap.get("empty", true)) else Color(0.3, 0.35, 0.42, 0.5)
		draw_rect(rect, border_col, false, 2.0)

		if bool(snap.get("empty", true)):
			continue

		var tint: Color = snap.get("tint_color", Color(0.45, 0.85, 1.0)) as Color
		var inner_rect := Rect2(pos + Vector2(6.0, 6.0), SLOT_SIZE - Vector2(12.0, 12.0))
		draw_rect(inner_rect, Color(tint.r, tint.g, tint.b, 0.25), true)

		var cd: float = float(snap.get("cooldown", 0.0))
		var max_cd: float = maxf(float(snap.get("max_cooldown", 1.0)), 0.1)
		if cd > 0.01:
			var ratio: float = clampf(cd / max_cd, 0.0, 1.0)
			var overlay_h: float = SLOT_SIZE.y * ratio
			var overlay_rect := Rect2(Vector2(pos.x, pos.y + SLOT_SIZE.y - overlay_h), Vector2(SLOT_SIZE.x, overlay_h))
			draw_rect(overlay_rect, Color(0.02, 0.04, 0.08, 0.75), true)
			if font != null:
				draw_string(font, pos + Vector2(16.0, 42.0), "%.1f" % cd, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.85, 0.45))

		if font != null and i < HOTKEYS.size():
			draw_string(font, pos + Vector2(6.0, 18.0), HOTKEYS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.92, 0.96, 1.0))
			var cost: int = roundi(float(snap.get("stamina_cost", 0.0)))
			draw_string(font, pos + Vector2(40.0, 62.0), "%d" % cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.55, 0.90, 0.72))
