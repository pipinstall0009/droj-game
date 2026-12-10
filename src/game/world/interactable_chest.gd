class_name InteractableChest
extends Node3D
## Интерактивный сундук с припасами: композитный меш с откидной крышкой, замком и генерацией лута через LootRoller.

signal chest_opened(chest: InteractableChest)

const DEFAULT_LOOT_TABLE: LootTableDef = preload("res://data/loot/robot_loot_table.tres")
const HERB_ITEM: ItemDef = preload("res://data/items/herb_warmth.tres")

@export var loot_table: LootTableDef = DEFAULT_LOOT_TABLE
@export var chest_seed: int = 1024

var is_opened: bool = false
var _lid_pivot: Node3D = null
var _glow_light: OmniLight3D = null
var _registry: ContentRegistry = ContentRegistry.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(&"supply_chests")
	if loot_table == null:
		loot_table = DEFAULT_LOOT_TABLE
	_registry.register_item(HERB_ITEM)
	_rng.seed = maxi(chest_seed, 1)
	_build_composite_chest()


func interact_from_player(player: Node3D) -> void:
	if is_opened:
		return
	is_opened = true
	_animate_open()

	var roll: Dictionary[String, Variant] = LootRoller.roll(loot_table, _rng)
	var coins: int = int(roll.get("coins", 15)) + 15
	var items_arr: Array = roll.get("items", []) as Array

	if player is PlayerController:
		var pc := player as PlayerController
		if pc.domain_state != null:
			pc.domain_state.inventory.coins += coins
			for entry_v: Variant in items_arr:
				var entry: Dictionary = entry_v as Dictionary
				var item_id: StringName = StringName(entry.get("item_id", &""))
				var cnt: int = int(entry.get("count", 1))
				var item_def: ItemDef = _registry.items.get(item_id, HERB_ITEM) as ItemDef
				pc.domain_state.inventory.add_item(item_def, cnt)
				if GameSession.active_session != null:
					GameSession.active_session.register_item_collected(item_id, cnt)
			EventBus.inventory_changed.emit(pc.domain_state.inventory.get_all_slots(), pc.domain_state.inventory.coins)

	AudioService.play_synth(&"pickup", global_position, true)
	chest_opened.emit(self)


func _animate_open() -> void:
	if _lid_pivot != null:
		var tw: Tween = create_tween()
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(_lid_pivot, "rotation:x", -1.35, 0.42)
	if _glow_light != null:
		_glow_light.light_energy = 1.6


func _build_composite_chest() -> void:
	var wood_dark := Color(0.24, 0.16, 0.10)
	var wood_light := Color(0.36, 0.24, 0.15)
	var iron := Color(0.34, 0.38, 0.44)
	var frost_brass := Color(0.75, 0.62, 0.28)

	# Нижний короб сундука из трапецеидальной призмы + угловых стоек
	var base_parts: Array[Dictionary] = []
	var hull: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.56, 0.48, 0.44, 4, wood_dark, wood_light)
	var hull_xf := Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, 0.22, 0.0))
	base_parts.append({"mesh": hull, "transform": hull_xf, "color": Color.WHITE})

	for sx: float in [-0.34, 0.34]:
		for sz: float in [-0.26, 0.26]:
			var bracket: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.045, 0.04, 0.46, 4, iron, iron.lightened(0.15))
			base_parts.append({"mesh": bracket, "transform": Transform3D(Basis.IDENTITY, Vector3(sx, 0.23, sz)), "color": Color.WHITE})

	var lockplate: ArrayMesh = MeshMergerUtils.build_crystal_prism(0.07, 0.14, 4, frost_brass, frost_brass.lightened(0.2))
	base_parts.append({"mesh": lockplate, "transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.38, 0.36)), "color": Color.WHITE})

	var base_mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.68, 0.25)
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = MeshMergerUtils.merge_primitives(base_parts, base_mat)
	add_child(base_mi)

	# Откидная крышка с шарниром сзади
	_lid_pivot = Node3D.new()
	_lid_pivot.position = Vector3(0.0, 0.44, -0.32)
	add_child(_lid_pivot)

	var lid_parts: Array[Dictionary] = []
	var lid_body: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.48, 0.38, 0.18, 4, wood_light, wood_dark)
	var lid_xf := Transform3D(Basis.from_euler(Vector3(0.0, PI * 0.25, 0.0)), Vector3(0.0, 0.09, 0.32))
	lid_parts.append({"mesh": lid_body, "transform": lid_xf, "color": Color.WHITE})

	for sx: float in [-0.24, 0.24]:
		var strap: ArrayMesh = MeshMergerUtils.build_tapered_prism(0.05, 0.045, 0.20, 4, iron, iron.lightened(0.2))
		lid_parts.append({"mesh": strap, "transform": Transform3D(Basis.IDENTITY, Vector3(sx, 0.10, 0.32)), "color": Color.WHITE})

	var lid_mi := MeshInstance3D.new()
	lid_mi.mesh = MeshMergerUtils.merge_primitives(lid_parts, base_mat)
	_lid_pivot.add_child(lid_mi)

	_glow_light = OmniLight3D.new()
	_glow_light.position = Vector3(0.0, 0.52, 0.0)
	_glow_light.light_color = Color(0.45, 0.85, 1.0)
	_glow_light.light_energy = 0.45
	_glow_light.omni_range = 3.8
	add_child(_glow_light)

	var col_area := Area3D.new()
	col_area.name = &"ChestSensor"
	col_area.collision_layer = 0
	col_area.collision_mask = 1
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.6
	shape.shape = sphere
	col_area.add_child(shape)
	add_child(col_area)
