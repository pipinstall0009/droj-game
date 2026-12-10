class_name InventoryModel
extends RefCounted
## Чистая модель инвентаря с ограниченным числом слотов, стакованием и сериализацией.

const DEFAULT_CAPACITY: int = 16

var capacity: int = DEFAULT_CAPACITY
var coins: int = 0
var _slots: Array[Dictionary] = []


func _init(slot_capacity: int = DEFAULT_CAPACITY) -> void:
	capacity = maxi(slot_capacity, 1)


## Добавляет предмет в инвентарь. Возвращает остаток, который не поместился.
func add_item(item_def: ItemDef, amount: int) -> int:
	if item_def == null or amount <= 0:
		return maxi(amount, 0)

	var remaining: int = amount
	for slot: Dictionary in _slots:
		if StringName(slot["item_id"]) != item_def.item_id:
			continue
		var space: int = item_def.max_stack - int(slot["count"])
		if space <= 0:
			continue
		var add_now: int = mini(space, remaining)
		slot["count"] = int(slot["count"]) + add_now
		remaining -= add_now
		if remaining == 0:
			return 0

	while remaining > 0 and _slots.size() < capacity:
		var stack_now: int = mini(item_def.max_stack, remaining)
		_slots.append({"item_id": String(item_def.item_id), "count": stack_now})
		remaining -= stack_now

	return remaining


## Удаляет count единиц предмета item_id. Возвращает true при успехе.
func remove_item(item_id: StringName, count: int = 1) -> bool:
	if count <= 0 or get_item_count(item_id) < count:
		return false
	var to_remove: int = count
	var idx: int = _slots.size() - 1
	while idx >= 0 and to_remove > 0:
		if StringName(_slots[idx]["item_id"]) == item_id:
			var cur: int = int(_slots[idx]["count"])
			if cur <= to_remove:
				to_remove -= cur
				_slots.remove_at(idx)
			else:
				_slots[idx]["count"] = cur - to_remove
				to_remove = 0
		idx -= 1
	return true


func get_item_count(item_id: StringName) -> int:
	var total: int = 0
	for slot: Dictionary in _slots:
		if StringName(slot["item_id"]) == item_id:
			total += int(slot["count"])
	return total


func get_slots() -> Array[Dictionary]:
	return _slots.duplicate(true)


func serialize() -> Array[Dictionary]:
	return _slots.duplicate(true)


func restore(saved_slots: Array[Dictionary]) -> void:
	_slots.clear()
	for entry: Dictionary in saved_slots:
		if _slots.size() >= capacity:
			break
		if entry.has("item_id") and entry.has("count"):
			var cnt: int = maxi(int(entry["count"]), 0)
			if cnt > 0:
				_slots.append({"item_id": str(entry["item_id"]), "count": cnt})
