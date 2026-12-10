class_name CraftingPanelController
extends PanelContainer
## Интерактивная панель крафта (C или костёр [E]): список рецептов, проверка ингредиентов и сборка.

const RECIPE_TONIC: RecipeDef = preload("res://data/recipes/recipe_warmth_tonic.tres")
const RECIPE_FROST_BLADE: RecipeDef = preload("res://data/recipes/recipe_frost_blade.tres")
const RECIPE_CLOAK: RecipeDef = preload("res://data/recipes/recipe_winter_cloak.tres")
const HERB_ITEM: ItemDef = preload("res://data/items/herb_warmth.tres")
const FROST_BLADE_DEF: WeaponDef = preload("res://data/stats/frost_blade.tres")
const IRON_BLADE_DEF: WeaponDef = preload("res://data/stats/iron_blade.tres")
const WINTER_CLOAK_DEF: ArmorDef = preload("res://data/armor/winter_cloak.tres")

var _crafting_system: CraftingSystem = CraftingSystem.new()
var _registry: ContentRegistry = ContentRegistry.new()
var _near_campfire: bool = false
var _selected_recipe_id: StringName = &""

var _title_label: Label = null
var _recipe_list: VBoxContainer = null
var _details_label: Label = null
var _craft_button: Button = null
var _close_button: Button = null


func _ready() -> void:
	visible = false
	_init_registry_and_recipes()
	_build_ui()
	EventBus.crafting_panel_requested.connect(_on_crafting_requested)
	EventBus.inventory_changed.connect(_on_inventory_changed)


func toggle_panel(near_campfire: bool) -> void:
	_near_campfire = near_campfire
	visible = not visible
	if visible:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_refresh_recipes()
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_crafting_requested(near_campfire: bool) -> void:
	_near_campfire = near_campfire
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_refresh_recipes()


func _on_inventory_changed(_slots: Array[Dictionary], _coins: int) -> void:
	if visible:
		_refresh_details()


func _init_registry_and_recipes() -> void:
	_registry.register_item(HERB_ITEM)
	_registry.register_weapon(IRON_BLADE_DEF)
	_registry.register_weapon(FROST_BLADE_DEF)
	_registry.register_armor(WINTER_CLOAK_DEF)

	for recipe: RecipeDef in [RECIPE_TONIC, RECIPE_FROST_BLADE, RECIPE_CLOAK]:
		if recipe != null:
			_registry.register_recipe(recipe)
			_crafting_system.register_recipe(recipe)
	if not _crafting_system.get_all_recipes().is_empty():
		_selected_recipe_id = _crafting_system.get_all_recipes()[0].recipe_id


func _build_ui() -> void:
	custom_minimum_size = Vector2(460.0, 340.0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)

	_title_label = Label.new()
	_title_label.text = tr(&"UI_CRAFT_TITLE")
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)

	_close_button = Button.new()
	_close_button.text = "X"
	_close_button.pressed.connect(_on_close_pressed)
	header.add_child(_close_button)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	vbox.add_child(body)

	_recipe_list = VBoxContainer.new()
	_recipe_list.custom_minimum_size = Vector2(180.0, 0.0)
	body.add_child(_recipe_list)

	_details_label = Label.new()
	_details_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_details_label)

	_craft_button = Button.new()
	_craft_button.text = tr(&"UI_CRAFT_BUTTON")
	_craft_button.pressed.connect(_on_craft_pressed)
	vbox.add_child(_craft_button)


func _refresh_recipes() -> void:
	for child: Node in _recipe_list.get_children():
		child.queue_free()

	for recipe: RecipeDef in _crafting_system.get_all_recipes():
		var btn := Button.new()
		btn.text = tr(recipe.title_key)
		var rid: StringName = recipe.recipe_id
		btn.pressed.connect(func() -> void:
			_selected_recipe_id = rid
			_refresh_details()
		)
		_recipe_list.add_child(btn)
	_refresh_details()


func _refresh_details() -> void:
	var recipe: RecipeDef = _crafting_system.get_recipe(_selected_recipe_id)
	if recipe == null:
		_details_label.text = ""
		_craft_button.disabled = true
		return

	var player: PlayerController = _find_player()
	var inv: InventoryModel = player.domain_state.inventory if player != null and player.domain_state != null else null
	var near_fire: bool = player.is_near_campfire() if player != null else _near_campfire

	var lines: Array[String] = [
		tr(recipe.title_key),
		tr(recipe.description_key),
		"",
		tr(&"UI_CRAFT_COINS") % recipe.coin_cost,
	]
	if recipe.requires_campfire:
		lines.append(tr(&"UI_CRAFT_FIRE_OK") if near_fire else tr(&"UI_CRAFT_FIRE_REQ"))

	for item_row: Dictionary in _crafting_system.get_ingredient_breakdown(recipe.recipe_id, inv):
		lines.append("- %s: %d / %d" % [str(item_row["item_id"]), int(item_row["owned"]), int(item_row["required"])])

	_details_label.text = "\n".join(lines)
	var check: Dictionary[String, Variant] = _crafting_system.can_craft(recipe.recipe_id, inv, near_fire)
	_craft_button.disabled = not bool(check.get("ok", false))


func _on_craft_pressed() -> void:
	var player: PlayerController = _find_player()
	if player == null or player.domain_state == null:
		return
	var res: Dictionary[String, Variant] = _crafting_system.craft(
		_selected_recipe_id,
		player.domain_state.inventory,
		player.loadout,
		_registry,
		player.is_near_campfire()
	)
	if bool(res.get("ok", false)):
		EventBus.inventory_changed.emit(player.domain_state.inventory.get_slots(), player.domain_state.inventory.coins)
		EventBus.crafting_completed.emit(_selected_recipe_id, StringName(res.get("output_id", &"")))
	_refresh_details()


func _on_close_pressed() -> void:
	visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _find_player() -> PlayerController:
	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return null
	return players[0] as PlayerController
