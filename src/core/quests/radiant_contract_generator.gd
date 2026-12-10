class_name RadiantContractGenerator
extends RefCounted

## Детерминированный генератор процедурных контрактов (охота, сбор реликвий, зачистка форпостов)
## с инъекцией RandomNumberGenerator (без глобального RNG).

const REGIONS: Array[Dictionary] = [
	{"id": &"ash_steppe", "name": "Пепельная Степь", "danger": 1},
	{"id": &"frost_hollow", "name": "Морозная Лощина", "danger": 2},
	{"id": &"cinder_citadel", "name": "Пепельная Цитадель", "danger": 3},
	{"id": &"storm_spire", "name": "Штормовой Шпиль", "danger": 4},
]

const BOUNTY_TARGETS: Array[Dictionary] = [
	{"id": &"ash_stalker", "title": "Пепельный Ловчий", "count": 4},
	{"id": &"iron_raider", "title": "Железный Налётчик", "count": 5},
	{"id": &"rime_warden", "title": "Страж Инея", "count": 2},
	{"id": &"ember_bowman", "title": "Стрелок Углей", "count": 6},
]

const RELIC_TARGETS: Array[Dictionary] = [
	{"id": &"runic_core", "title": "Рунное Ядро", "count": 3},
	{"id": &"warden_seal", "title": "Печать Дозора", "count": 2},
	{"id": &"cinder_tome", "title": "Фолиант Пепла", "count": 1},
]


static func generate_contract(rng: RandomNumberGenerator, player_level: int, contract_index: int) -> QuestGraphCore.QuestDef:
	var safe_level: int = maxi(1, player_level)
	var eligible_regions: Array[Dictionary] = []
	for reg: Dictionary in REGIONS:
		if int(reg["danger"]) <= maxi(1, (safe_level + 1) / 2):
			eligible_regions.append(reg)
	if eligible_regions.is_empty():
		eligible_regions.append(REGIONS[0])

	var region: Dictionary = eligible_regions[rng.randi_range(0, eligible_regions.size() - 1)]
	var danger: int = int(region["danger"])
	var is_bounty: bool = rng.randi_range(0, 1) == 0

	var q := QuestGraphCore.QuestDef.new()
	q.id = StringName("radiant_contract_%d" % contract_index)
	q.category = QuestGraphCore.QuestCategory.RADIANT_CONTRACT
	q.recommended_level = danger * 2
	q.reward_xp = 140 * danger + safe_level * 15
	q.reward_currency = 90 * danger + safe_level * 10
	q.reward_faction_rep = {&"watchmen": 15 * danger}

	var s_hunt := QuestGraphCore.QuestStageDef.new(&"execute", "", "")
	var s_done := QuestGraphCore.QuestStageDef.new(&"done", "Контракт выполнен", "Доска заказов закрыта, награда получена.")
	s_done.is_terminal_success = true

	if is_bounty:
		var tgt: Dictionary = BOUNTY_TARGETS[rng.randi_range(0, BOUNTY_TARGETS.size() - 1)]
		var req_count: int = int(tgt["count"]) + danger - 1
		q.title = "Заказ: %s (%s)" % [String(tgt["title"]), String(region["name"])]
		q.summary = "Устраните угрозу в локации %s и подтвердите выполнение." % String(region["name"])
		s_hunt.title = "Очистка сектора"
		s_hunt.journal_entry = "Необходимо нейтрализовать противников типа '%s'." % String(tgt["title"])
		s_hunt.objectives.append(QuestGraphCore.QuestObjectiveDef.new(
			&"obj_hunt",
			&"kill",
			StringName(String(tgt["id"])),
			req_count,
			"Уничтожить: %s" % String(tgt["title"])
		))
	else:
		var relic: Dictionary = RELIC_TARGETS[rng.randi_range(0, RELIC_TARGETS.size() - 1)]
		var req_items: int = int(relic["count"])
		q.title = "Поиск: %s (%s)" % [String(relic["title"]), String(region["name"])]
		q.summary = "Соберите утраченные реликвии в регионе %s." % String(region["name"])
		s_hunt.title = "Сбор реликвий"
		s_hunt.journal_entry = "Отыщите артефакты в зоне %s." % String(region["name"])
		s_hunt.objectives.append(QuestGraphCore.QuestObjectiveDef.new(
			&"obj_collect",
			&"collect",
			StringName(String(relic["id"])),
			req_items,
			"Собрать: %s" % String(relic["title"])
		))

	s_hunt.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))
	q.start_stage_id = &"execute"
	q.stages[&"execute"] = s_hunt
	q.stages[&"done"] = s_done
	return q
