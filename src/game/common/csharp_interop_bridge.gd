class_name CSharpInteropBridge
extends Node
## Безопасный мост к C# (.NET 8) подсистемам: использует DrojBridgeNode в Godot .NET
## и прозрачно откатывается на чистые GDScript-модели, если проект открыт в обычной сборке Godot.

const CS_BRIDGE_PATH: String = "res://src_cs/Game/Interop/DrojBridgeNode.cs"

var _cs_node: Node = null
var _fallback_grid: SpatialHashGrid = SpatialHashGrid.new(12.0)
var _is_dotnet_active: bool = false


func _ready() -> void:
	if ClassDB.class_exists(&"CSharpScript") and ResourceLoader.exists(CS_BRIDGE_PATH):
		var script_res: Resource = ResourceLoader.load(CS_BRIDGE_PATH)
		if script_res != null and script_res.has_method("new"):
			var inst: Variant = script_res.call("new")
			if inst is Node:
				_cs_node = inst as Node
				add_child(_cs_node)
				_is_dotnet_active = true


func is_dotnet_bridge_active() -> bool:
	return _is_dotnet_active and is_instance_valid(_cs_node)


func upsert_entity(entity_id: int, pos: Vector3) -> void:
	if is_dotnet_bridge_active():
		_cs_node.call(&"UpsertEntity", entity_id, pos.x, pos.z)
	else:
		_fallback_grid.upsert(entity_id, Vector2(pos.x, pos.z))


func query_radius(pos: Vector3, radius: float) -> Array[int]:
	if is_dotnet_bridge_active():
		var raw: Variant = _cs_node.call(&"QueryRadius", pos.x, pos.z, radius)
		if typeof(raw) == TYPE_ARRAY:
			var out: Array[int] = []
			for item: Variant in (raw as Array):
				out.append(int(item))
			return out
	return _fallback_grid.query_radius(Vector2(pos.x, pos.z), radius)
