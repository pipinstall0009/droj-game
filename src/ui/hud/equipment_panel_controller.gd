class_name EquipmentPanelController
extends PanelContainer
## Панель экипировки и сравнения характеристик (G): выбор оружия и брони с расчётом дельт StatComparisonModel.

const WEAPON_IRON: WeaponDef = preload("res://data/stats/iron_blade.tres")
const WEAPON_FROST: WeaponDef = preload("res://data/stats/frost_blade.tres")
const WEAPON_REAVER: WeaponDef = preload("res://data/stats/frost_reaver.tres")
const ARMOR_CLOAK: ArmorDef = preload("res://data/armor/winter_cloak.tres")
const ARMOR_WARDEN: ArmorDef = preload("res://data/armor/warden_plate.tres")

var _title_label: Label = null
var _weapon_list: VBoxContainer = null
var _armor_list: VBoxContainer = null
var _weapons: Array[WeaponDef] = [WEAPON_IRON, WEAPON_FROST, WEAPON_REAVER]
var _armors: Array[ArmorDef] = [ARMOR_CLOAK, ARMOR_WARDEN]


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(560.0, 420.0)
	_build_ui()


func toggle_panel() -> void:
	visible = not visible
	if visible:
		_refresh_lists()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	var header_hbox := HBoxContainer.new()
	root_vbox.add_child(header_hbox)

	_title_label = Label.new()
	_title_label.text = tr(&"UI_EQUIP_TITLE")
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(_title_label)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(func() -> void: toggle_panel())
	header_hbox.add_child(close_btn)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(columns)

	var w_col := VBoxContainer.new()
	w_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_col.add_theme_constant_override("separation", 8)
	columns.add_child(w_col)

	var w_hdr := Label.new()
	w_hdr.text = tr(&"UI_EQUIP_WEAPON")
	w_col.add_child(w_hdr)

	_weapon_list = VBoxContainer.new()
	_weapon_list.add_theme_constant_override("separation", 8)
	w_col.add_child(_weapon_list)

	var a_col := VBoxContainer.new()
	a_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_col.add_theme_constant_override("separation", 8)
	columns.add_child(a_col)

	var a_hdr := Label.new()
	a_hdr.text = tr(&"UI_EQUIP_ARMOR")
	a_col.add_child(a_hdr)

	_armor_list = VBoxContainer.new()
	_armor_list.add_theme_constant_override("separation", 8)
	a_col.add_child(_armor_list)


func _refresh_lists() -> void:
	_clear_children(_weapon_list)
	_clear_children(_armor_list)

	var player: PlayerController = _find_player()
	var current_w: WeaponDef = player.loadout.equipped_weapon if player != null else null
	var current_a: ArmorDef = player.loadout.equipped_armor if player != null else null

	for w_def: WeaponDef in _weapons:
		_weapon_list.add_child(_create_weapon_card(w_def, current_w, player))
	for a_def: ArmorDef in _armors:
		_armor_list.add_child(_create_armor_card(a_def, current_a, player))


func _create_weapon_card(candidate: WeaponDef, current: WeaponDef, player: PlayerController) -> PanelContainer:
	var card := PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var is_equipped: bool = current != null and current.weapon_id == candidate.weapon_id
	var title := Label.new()
	title.text = "%s %s" % [candidate.display_name, tr(&"UI_EQUIPPED_TAG") if is_equipped else ""]
	vbox.add_child(title)

	var cmp: Dictionary[String, Variant] = StatComparisonModel.compare_weapon(candidate, current)
	var dmg_delta: String = StatComparisonModel.format_delta(float(cmp.get("damage_delta", 0.0)))
	var crit_delta: String = StatComparisonModel.format_delta(float(cmp.get("crit_delta", 0.0)), "%", 100.0)
	var reach_delta: String = StatComparisonModel.format_delta(float(cmp.get("reach_delta", 0.0)), "m")

	var stats_lbl := Label.new()
	stats_lbl.text = "DMG: %.0f (%s) | CRIT: %.0f%% (%s) | R: %.1fm (%s)" % [
		candidate.base_damage, dmg_delta,
		candidate.crit_chance * 100.0, crit_delta,
		candidate.reach, reach_delta,
	]
	if bool(cmp.get("is_upgrade", false)):
		stats_lbl.modulate = Color(0.55, 0.95, 0.65)
	vbox.add_child(stats_lbl)

	var btn := Button.new()
	btn.text = tr(&"UI_EQUIPPED_TAG") if is_equipped else tr(&"UI_EQUIP_BTN")
	btn.disabled = is_equipped or player == null
	btn.pressed.connect(func() -> void:
		if player != null:
			player.weapon = candidate
			player.loadout.equip_weapon(candidate)
			AudioService.play_synth(&"pickup", player.global_position, true)
			_refresh_lists()
	)
	vbox.add_child(btn)
	return card


func _create_armor_card(candidate: ArmorDef, current: ArmorDef, player: PlayerController) -> PanelContainer:
	var card := PanelContainer.new()
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var is_equipped: bool = current != null and current.armor_id == candidate.armor_id
	var title := Label.new()
	title.text = "%s %s" % [candidate.display_name, tr(&"UI_EQUIPPED_TAG") if is_equipped else ""]
	vbox.add_child(title)

	var cmp: Dictionary[String, Variant] = StatComparisonModel.compare_armor(candidate, current)
	var dr_delta: String = StatComparisonModel.format_delta(float(cmp.get("dr_delta", 0.0)), "%", 100.0)
	var cold_delta: String = StatComparisonModel.format_delta(float(cmp.get("cold_delta", 0.0)), "%", 100.0)
	var hp_delta: String = StatComparisonModel.format_delta(float(cmp.get("hp_delta", 0.0)))

	var stats_lbl := Label.new()
	stats_lbl.text = "DEF: %.0f%% (%s) | COLD: %.0f%% (%s) | HP: +%.0f (%s)" % [
		candidate.damage_reduction * 100.0, dr_delta,
		candidate.cold_resistance * 100.0, cold_delta,
		candidate.bonus_max_hp, hp_delta,
	]
	if bool(cmp.get("is_upgrade", false)):
		stats_lbl.modulate = Color(0.55, 0.95, 0.65)
	vbox.add_child(stats_lbl)

	var btn := Button.new()
	btn.text = tr(&"UI_EQUIPPED_TAG") if is_equipped else tr(&"UI_EQUIP_BTN")
	btn.disabled = is_equipped or player == null
	btn.pressed.connect(func() -> void:
		if player != null:
			player.loadout.equip_armor(candidate)
			AudioService.play_synth(&"pickup", player.global_position, true)
			_refresh_lists()
	)
	vbox.add_child(btn)
	return card


func _find_player() -> PlayerController:
	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return null
	return players[0] as PlayerController


func _clear_children(container: Node) -> void:
	for child: Node in container.get_children():
		child.queue_free()
