class_name HudController
extends Control
## Игровой HUD: HP, выносливость, температура, способности, быстрые слоты (1-3), карта (M), крафт (C), экипировка (G), журнал (J).

@onready var _hp_label: Label = $Margin/TopLeft/HpLabel
@onready var _stamina_label: Label = $Margin/TopLeft/StaminaLabel
@onready var _warmth_label: Label = $Margin/TopLeft/WarmthLabel
@onready var _dash_label: Label = $Margin/TopLeft/DashLabel
@onready var _zone_label: Label = $Margin/TopRight/ZoneLabel
@onready var _targets_label: Label = $Margin/TopRight/TargetsLabel
@onready var _prompt_label: Label = $Margin/PromptLabel
@onready var _hint_label: Label = $Margin/BottomHint
@onready var _inventory_panel: PanelContainer = $SidePanels/InventoryPanel
@onready var _inventory_text: Label = $SidePanels/InventoryPanel/VBox/InventoryText
@onready var _quest_panel: PanelContainer = $SidePanels/QuestPanel
@onready var _quest_text: Label = $SidePanels/QuestPanel/VBox/QuestText
@onready var _end_panel: PanelContainer = $EndPanel
@onready var _end_title: Label = $EndPanel/VBox/EndTitle
@onready var _btn_retry: Button = $EndPanel/VBox/BtnRetry
@onready var _btn_menu: Button = $EndPanel/VBox/BtnMenu

var _ability_bar: AbilityBarControl = null
var _quick_bar: QuickSlotBarControl = null
var _crafting_panel: CraftingPanelController = null
var _dialogue_panel: DialoguePanelController = null
var _world_map_panel: WorldMapPanel = null
var _equipment_panel: EquipmentPanelController = null
var _journal_panel: QuestJournalPanel = null
var _codex_panel: CodexBestiaryPanel = null
var _telemetry_overlay: CombatTelemetryOverlay = null


func _ready() -> void:
	_end_panel.visible = false
	_inventory_panel.visible = false
	_quest_panel.visible = false
	_prompt_label.visible = false
	_hint_label.text = tr(&"HUD_HINT_CONTROLS")
	_btn_retry.text = tr(&"UI_RETRY")
	_btn_menu.text = tr(&"UI_TO_MENU")

	_btn_retry.pressed.connect(_on_retry_pressed)
	_btn_menu.pressed.connect(_on_menu_pressed)

	_mount_hud_panels()

	EventBus.player_hp_changed.connect(_on_hp_changed)
	EventBus.player_stamina_changed.connect(_on_stamina_changed)
	EventBus.player_warmth_changed.connect(_on_warmth_changed)
	EventBus.player_dash_cooldown_changed.connect(_on_dash_cd_changed)
	EventBus.target_progress_changed.connect(_on_targets_changed)
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.interaction_prompt_changed.connect(_on_prompt_changed)
	EventBus.inventory_changed.connect(_on_inventory_changed)


func _process(_delta: float) -> void:
	if _quick_bar != null:
		var player: PlayerController = _find_player()
		if player != null and player.domain_state != null:
			_quick_bar.update_snapshots(player.quick_slots.get_snapshots(player.domain_state.inventory))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_inventory"):
		_inventory_panel.visible = not _inventory_panel.visible
	elif event.is_action_pressed(&"toggle_quests") and _journal_panel != null:
		_journal_panel.toggle_panel()
	elif event.is_action_pressed(&"toggle_equipment") and _equipment_panel != null:
		_equipment_panel.toggle_panel()
	elif event.is_action_pressed(&"toggle_crafting") and _crafting_panel != null:
		var player: PlayerController = _find_player()
		var near_fire: bool = player.is_near_campfire() if player != null else false
		_crafting_panel.toggle_panel(near_fire)
	elif event.is_action_pressed(&"toggle_perf_overlay") and _telemetry_overlay != null:
		_telemetry_overlay.toggle_overlay()
	elif event.is_action_pressed(&"toggle_map") and _world_map_panel != null:
		var player: PlayerController = _find_player()
		var codex: ExplorationCodexModel = player.codex if player != null else null
		var pos: Vector3 = player.global_position if player != null else Vector3.ZERO
		_world_map_panel.toggle_map(codex, pos)
		if _codex_panel != null:
			_codex_panel.refresh_from_codex(codex)


func show_end_screen(victory: bool) -> void:
	_end_title.text = tr(&"UI_VICTORY") if victory else tr(&"UI_DEFEAT")
	_end_panel.visible = true


func _mount_hud_panels() -> void:
	_ability_bar = AbilityBarControl.new()
	_ability_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_ability_bar.position = Vector2(24.0, -110.0)
	add_child(_ability_bar)

	_quick_bar = QuickSlotBarControl.new()
	_quick_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_quick_bar.position = Vector2(-220.0, -96.0)
	add_child(_quick_bar)

	_crafting_panel = CraftingPanelController.new()
	_crafting_panel.set_anchors_preset(Control.PRESET_CENTER)
	_crafting_panel.offset_left = -230.0
	_crafting_panel.offset_top = -170.0
	_crafting_panel.offset_right = 230.0
	_crafting_panel.offset_bottom = 170.0
	add_child(_crafting_panel)

	_dialogue_panel = DialoguePanelController.new()
	_dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue_panel.offset_left = -310.0
	_dialogue_panel.offset_top = -260.0
	_dialogue_panel.offset_right = 310.0
	_dialogue_panel.offset_bottom = -40.0
	add_child(_dialogue_panel)

	_world_map_panel = WorldMapPanel.new()
	_world_map_panel.set_anchors_preset(Control.PRESET_CENTER)
	_world_map_panel.offset_left = -280.0
	_world_map_panel.offset_top = -230.0
	_world_map_panel.offset_right = 280.0
	_world_map_panel.offset_bottom = 230.0
	add_child(_world_map_panel)

	_equipment_panel = EquipmentPanelController.new()
	_equipment_panel.set_anchors_preset(Control.PRESET_CENTER)
	_equipment_panel.offset_left = -280.0
	_equipment_panel.offset_top = -210.0
	_equipment_panel.offset_right = 280.0
	_equipment_panel.offset_bottom = 210.0
	add_child(_equipment_panel)

	_journal_panel = QuestJournalPanel.new()
	_journal_panel.set_anchors_preset(Control.PRESET_CENTER)
	_journal_panel.offset_left = -260.0
	_journal_panel.offset_top = -190.0
	_journal_panel.offset_right = 260.0
	_journal_panel.offset_bottom = 190.0
	add_child(_journal_panel)

	_codex_panel = CodexBestiaryPanel.new()
	_codex_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_codex_panel.offset_left = -480.0
	_codex_panel.offset_top = 80.0
	_codex_panel.offset_right = -20.0
	_codex_panel.offset_bottom = 400.0
	add_child(_codex_panel)

	_telemetry_overlay = CombatTelemetryOverlay.new()
	_telemetry_overlay.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_telemetry_overlay.position = Vector2(20.0, 175.0)
	add_child(_telemetry_overlay)


func _find_player() -> PlayerController:
	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return null
	return players[0] as PlayerController


func _on_hp_changed(current: float, max_value: float) -> void:
	_hp_label.text = tr(&"HUD_HP_FORMAT") % [ceili(current), ceili(max_value)]


func _on_stamina_changed(current: float, max_value: float) -> void:
	var pct: int = roundi((current / maxf(max_value, 1.0)) * 100.0)
	_stamina_label.text = tr(&"HUD_STAMINA_FORMAT") % pct


func _on_warmth_changed(body_temp: float, _frost_ratio: float) -> void:
	_warmth_label.text = tr(&"HUD_TEMP_FORMAT") % roundi(body_temp)


func _on_dash_cd_changed(remaining: float, _total: float) -> void:
	_dash_label.text = tr(&"HUD_DASH_READY") if remaining <= 0.01 else tr(&"HUD_DASH_CD") % remaining


func _on_targets_changed(cleared: int, total: int) -> void:
	_targets_label.text = tr(&"HUD_TARGETS_FORMAT") % [cleared, total]
	if _journal_panel != null and _journal_panel.visible:
		_journal_panel.refresh()


func _on_zone_changed(zone_title_key: StringName) -> void:
	_zone_label.text = tr(zone_title_key)


func _on_prompt_changed(prompt_key: StringName, arg: String) -> void:
	if prompt_key == &"":
		_prompt_label.visible = false
		return
	_prompt_label.visible = true
	_prompt_label.text = tr(prompt_key) % arg if not arg.is_empty() else tr(prompt_key)


func _on_inventory_changed(slots: Array[Dictionary], coins: int) -> void:
	var lines: Array[String] = ["Монеты: %d" % coins]
	for slot: Dictionary in slots:
		lines.append("- %s x%d" % [str(slot["item_id"]), int(slot["count"])])
	_inventory_text.text = "\n".join(lines)


func _on_retry_pressed() -> void:
	GameSession.start_new_game()


func _on_menu_pressed() -> void:
	GameSession.return_to_menu()
