class_name ChunkPool
extends RefCounted
## Пул корневых Node3D чанков: переиспользование узлов вместо new()/queue_free() на каждом цикле стриминга.

const MAX_FREE_ROOTS: int = 8

var _free_roots: Array[Node3D] = []


## Возвращает чистый корень чанка, готовый к добавлению в дерево сцены.
func acquire(coord: Vector2i) -> Node3D:
	var node: Node3D = null
	if not _free_roots.is_empty():
		node = _free_roots.pop_back()
	else:
		node = Node3D.new()
	node.name = "Chunk_%d_%d" % [coord.x, coord.y]
	return node


## Освобождает корень: дети удаляются сразу, сам узел уходит в пул.
func release(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	if _free_roots.size() < MAX_FREE_ROOTS:
		_free_roots.append(node)
	else:
		node.queue_free()


## Освобождает всё содержимое пула (вызывается при выходе из дерева).
func clear() -> void:
	for node: Node3D in _free_roots:
		if is_instance_valid(node):
			node.queue_free()
	_free_roots.clear()
