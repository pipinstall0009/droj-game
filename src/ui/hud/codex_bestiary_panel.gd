class_name CodexBestiaryPanel
extends PanelContainer
## Панель бестиария и кодекса секторов на основе ExplorationCodexModel.

var _summary_label: Label = null
var _details_label: Label = null


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(460.0, 320.0)
	_build_ui()


func refresh_from_codex(codex: ExplorationCodexModel) -> void:
	if codex == null or _summary_label == null or _details_label == null:
		return
	var pct: int = roundi(codex.get_discovery_ratio(7) * 100.0)
	_summary_label.text = tr(&"UI_CODEX_SUMMARY") % [pct, codex.get_total_defeated(), roundi(codex.distance_traveled_m)]

	var lines: Array[String] = []
	lines.append("Открытые биомы: %d / 7" % codex.discovered_zones.size())
	var kills_dict: Dictionary[StringName, int] = codex.defeated_archetypes
	if kills_dict.is_empty():
		lines.append("Побеждённые враги: пока нет данных")
	else:
		lines.append("Побеждённые архетипы:")
		for arch: StringName in kills_dict.keys():
			lines.append("  • %s: %d" % [String(arch), int(kills_dict[arch])])
	_details_label.text = "\n".join(lines)


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = tr(&"UI_CODEX_TITLE")
	vbox.add_child(title)

	_summary_label = Label.new()
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_summary_label)

	_details_label = Label.new()
	_details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_details_label)
