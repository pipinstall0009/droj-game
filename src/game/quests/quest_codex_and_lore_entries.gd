class_name QuestCodexAndLoreEntries
extends RefCounted

## Кодекс лора и бестиарий «Дрожи»: автоматически открывает статьи о боссах,
## фракциях и реликвиях при завершении квестов и боевых достижений.


class CodexEntry:
	var id: StringName
	var title: String
	var category: StringName
	var body_text: String
	var unlock_quest_id: StringName
	var unlocked: bool = false

	func _init(p_id: StringName, p_title: String, p_cat: StringName, p_body: String, p_quest: StringName) -> void:
		id = p_id
		title = p_title
		category = p_cat
		body_text = p_body
		unlock_quest_id = p_quest


var _entries: Dictionary[StringName, CodexEntry] = {}


func _init() -> void:
	_register_defaults()


func _register_defaults() -> void:
	_add(&"lore_ash_bastion", "Падение Пепельного Бастиона", &"history",
		"Северный бастион пал в ночь первого Разлома, когда жар подземных трещин расплавил железные ворота.",
		&"main_01_awakening_of_ash")
	_add(&"lore_dusk_steel", "Сумрачная руда", &"craft",
		"Редкий сплав, способный удерживать закалку как Инеем, так и Пеплом без потери упругости клинка.",
		&"main_02_blade_of_dusk")
	_add(&"lore_cinder_hierophant", "Иерарх Пепла", &"bestiary",
		"Верховный жрец Разлома. В бою наказывает попытки исцеления на средней дистанции стремительным выпадом.",
		&"main_03_whisper_of_the_rift")
	_add(&"lore_prime_warden", "Первородный Страж Шпиля", &"bestiary",
		"Древний хранитель Штормового Шпиля, чья стойка ломается только серией идеальных парирований.",
		&"main_04_heart_of_the_storm")
	_add(&"lore_rime_warden", "Рыцарь Морозной Лощины", &"bestiary",
		"Проклятый дуэлянт. Опасен быстрыми выпадами, уязвим к контратаке Микири.",
		&"side_02_shadow_warden")


func _add(id: StringName, title: String, cat: StringName, body: String, quest_id: StringName) -> void:
	_entries[id] = CodexEntry.new(id, title, cat, body, quest_id)


func on_quest_completed(quest_id: StringName) -> Array[StringName]:
	var newly_unlocked: Array[StringName] = []
	for eid: StringName in _entries.keys():
		var e: CodexEntry = _entries[eid]
		if not e.unlocked and e.unlock_quest_id == quest_id:
			e.unlocked = true
			newly_unlocked.append(eid)
	return newly_unlocked


func get_unlocked_entries() -> Array[CodexEntry]:
	var out: Array[CodexEntry] = []
	for e: CodexEntry in _entries.values():
		if e.unlocked:
			out.append(e)
	return out
