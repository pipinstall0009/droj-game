class_name LootPickup
extends Area3D
## Физический объект лута в мире (монеты или предметы) в виде огранённого рунического кристалла.

@export var item_def: ItemDef
@export var quantity: int = 1
@export var coin_bonus: int = 0

var _bob_phase: float = 0.0


func _ready() -> void:
	add_to_group(&"loot_pickups")
	_build_visual()


func _process(delta: float) -> void:
	_bob_phase += delta * 2.5
	position.y = 0.45 + sin(_bob_phase) * 0.12
	rotation.y += delta * 1.4


func get_display_name() -> String:
	if item_def != null:
		return "%s x%d" % [item_def.display_name, quantity]
	return "+%d" % coin_bonus


func collect_into(inventory: InventoryModel) -> void:
	if inventory != null:
		inventory.coins += coin_bonus
		if item_def != null:
			inventory.add_item(item_def, quantity)
	queue_free()


func _build_visual() -> void:
	var color: Color = item_def.icon_color if item_def != null else Color(0.95, 0.80, 0.25)
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = ParametricMeshBuilder.build_lathe_mesh(
		[
			Vector2(0.01, -0.24),
			Vector2(0.18, -0.06),
			Vector2(0.20, 0.06),
			Vector2(0.01, 0.26),
		],
		6,
		color.darkened(0.22),
		color.lightened(0.25)
	)
	mesh_inst.material_override = MaterialKit.flat(color, 0.22, 0.45, color, 1.35)
	add_child(mesh_inst)
