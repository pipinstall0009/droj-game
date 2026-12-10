class_name QuickSlotBarControl
extends Control
## Панель быстрых слотов расходников (клавиши 1-3) с отображением количества и кулдауна.

const SLOT_SIZE: Vector2 = Vector2(56.0, 56.0)
const SLOT_GAP: float = 10.0

var _snapshots: Array[Dictionary] = []


func _ready() -> void:
	custom_minimum_size = Vector2(200.0, 64.0)
	size = Vector2(200.0, 64.0)


func update_snapshots(snapshots: Array[Dictionary]) -> void:
	_snapshots = snapshots
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	for i: int in range(mini(_snapshots.size(), 3)):
		var snap: Dictionary = _snapshots[i]
		var pos := Vector2(float(i) * (SLOT_SIZE.x + SLOT_GAP), 0.0)
		var rect := Rect2(pos, SLOT_SIZE)

		draw_rect(rect, Color(0.09, 0.12, 0.16, 0.85), true)
		var count: int = int(snap.get("count", 0))
		var border_col: Color = Color(0.88, 0.56, 0.24, 0.9) if count > 0 else Color(0.32, 0.35, 0.40, 0.5)
		draw_rect(rect, border_col, false, 2.0)

		var cd: float = float(snap.get("cooldown", 0.0))
		if cd > 0.01:
			var overlay_h: float = SLOT_SIZE.y * clampf(cd / QuickSlotModel.USE_COOLDOWN_SEC, 0.0, 1.0)
			draw_rect(Rect2(Vector2(pos.x, pos.y + SLOT_SIZE.y - overlay_h), Vector2(SLOT_SIZE.x, overlay_h)), Color(0.02, 0.04, 0.08, 0.72), true)

		if font != null:
			draw_string(font, pos + Vector2(6.0, 16.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.92, 0.95, 1.0))
			if count > 0:
				draw_string(font, pos + Vector2(30.0, 48.0), "x%d" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.82, 0.45))
