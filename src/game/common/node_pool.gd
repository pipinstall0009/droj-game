class_name NodePool
extends Node
## Обобщённый пул 3D-узлов с предварительным прогревом, контрактом reset() и телеметрией.

var _factory: Callable
var _parent_container: Node = null
var _idle: Array[Node3D] = []
var _active: Array[Node3D] = []
var _max_size: int = 128
var _metrics: PoolMetricsModel = null


func setup(
	pool_name: StringName,
	factory_callable: Callable,
	parent_container: Node,
	prewarm_count: int = 8,
	max_pool_size: int = 128
) -> void:
	_factory = factory_callable
	_parent_container = parent_container
	_max_size = maxi(max_pool_size, 1)
	_metrics = PoolMetricsModel.new(pool_name, prewarm_count)
	_prewarm(prewarm_count)


func acquire() -> Node3D:
	var item: Node3D = null
	var was_overflow: bool = false

	if not _idle.is_empty():
		item = _idle.pop_back()
	else:
		was_overflow = true
		item = _create_instance()

	if item == null:
		return null

	if item.has_method(&"reset"):
		item.call(&"reset")
	item.visible = true
	item.set_physics_process(true)
	item.set_process(true)
	_active.append(item)
	if _metrics != null:
		_metrics.record_acquire(was_overflow)
	return item


func release(item: Node3D) -> void:
	if item == null or not is_instance_valid(item):
		return
	var idx: int = _active.find(item)
	if idx >= 0:
		_active.remove_at(idx)

	if item.has_method(&"deactivate"):
		item.call(&"deactivate")
	item.visible = false
	item.set_physics_process(false)
	item.set_process(false)

	if _idle.size() < _max_size:
		_idle.append(item)
	else:
		item.queue_free()

	if _metrics != null:
		_metrics.record_release()


func release_all() -> void:
	var copy: Array[Node3D] = _active.duplicate()
	for item: Node3D in copy:
		release(item)


func get_metrics_snapshot() -> Dictionary[String, Variant]:
	return _metrics.get_snapshot() if _metrics != null else {}


func _prewarm(count: int) -> void:
	for _i: int in range(maxi(count, 0)):
		var item: Node3D = _create_instance()
		if item == null:
			continue
		if item.has_method(&"deactivate"):
			item.call(&"deactivate")
		item.visible = false
		item.set_physics_process(false)
		item.set_process(false)
		_idle.append(item)


func _create_instance() -> Node3D:
	if not _factory.is_valid():
		return null
	var node: Variant = _factory.call()
	if not (node is Node3D):
		return null
	var inst: Node3D = node as Node3D
	if _parent_container != null and inst.get_parent() == null:
		_parent_container.add_child(inst)
	return inst
