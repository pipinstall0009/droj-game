class_name QuestDef
extends Resource
## Описание квеста в данных (.tres).

enum ObjectiveType {
	ELIMINATE_ENEMIES,
	COLLECT_ITEMS,
	SURVIVE_TIME,
}

@export var quest_id: StringName = &"quest_main_clear"
@export var title: String = "Зачистить сектор"
@export var description: String = "Уничтожьте враждебных роботов."
@export var objective_type: ObjectiveType = ObjectiveType.ELIMINATE_ENEMIES
@export var target_item_id: StringName = &""
@export_range(1, 500, 1) var required_count: int = 12
@export_range(0, 10000, 10) var reward_coins: int = 100


func validate() -> Error:
	if quest_id == &"" or title.is_empty() or required_count <= 0:
		return ERR_INVALID_DATA
	if objective_type == ObjectiveType.COLLECT_ITEMS and target_item_id == &"":
		return ERR_INVALID_DATA
	return OK
