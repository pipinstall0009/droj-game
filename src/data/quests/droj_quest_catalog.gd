class_name DrojQuestCatalog
extends RefCounted

## Основная сюжетная арка «Дрожь» (4 многоступенчатых ветвящихся квеста с последствиями).


static func register_main_story(core: QuestGraphCore) -> void:
	core.register_quest(_build_q01_awakening_of_ash())
	core.register_quest(_build_q02_blade_of_dusk())
	core.register_quest(_build_q03_whisper_of_the_rift())
	core.register_quest(_build_q04_heart_of_the_storm())


static func _build_q01_awakening_of_ash() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"main_01_awakening_of_ash"
	q.title = "Пробуждение Пепла"
	q.summary = "Выбраться из разрушенного бастиона, освоить парирование и решить судьбу раненого разведчика."
	q.category = QuestGraphCore.QuestCategory.MAIN_STORY
	q.recommended_level = 1
	q.reward_xp = 350
	q.reward_currency = 150
	q.reward_items = [&"iron_warden_blade"]
	q.reward_faction_rep = {&"watchmen": 25}

	var s1 := QuestGraphCore.QuestStageDef.new(&"escape_crypt", "Выход из склепа", "Пройти через обрушенную галерею к вратам двора.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"reach_courtyard", &"reach_zone", &"zone_bastion_courtyard", 1, "Достичь двора бастиона"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"trial_of_steel"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"trial_of_steel", "Испытание сталью", "Отразите натиск Пепельного Дозорного идеальным парированием.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"deflect_warden", &"deflect", &"ash_sentinel", 2, "Выполнить идеальное парирование (2 раза)"))
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_warden", &"kill", &"ash_sentinel", 1, "Одолеть Пепельного Дозорного"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"scout_dilemma"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"scout_dilemma", "Судьба разведчика", "Раненый разведчик просит доставить печать либо отдать ему последний эликсир.")
	s3.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"talk_scout", &"talk_npc", &"npc_scout_torin", 1, "Поговорить с разведчиком Торином"))
	s3.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"end_saved", &"save_scout", {"flag": "has_crimson_vial", "value": true}, {&"watchmen": 35}))
	s3.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"end_seal", &"take_seal", {}, {&"cinder_cult": 20, &"watchmen": -15}))

	var s4a := QuestGraphCore.QuestStageDef.new(&"end_saved", "Милосердие Дозора", "Торин выжил и пообещал открыть тайный ход в Цитадель.")
	s4a.is_terminal_success = true

	var s4b := QuestGraphCore.QuestStageDef.new(&"end_seal", "Холодный расчёт", "Вы забрали печать бастиона, оставив разведчика в руинах.")
	s4b.is_terminal_success = true

	q.start_stage_id = &"escape_crypt"
	q.stages[&"escape_crypt"] = s1
	q.stages[&"trial_of_steel"] = s2
	q.stages[&"scout_dilemma"] = s3
	q.stages[&"end_saved"] = s4a
	q.stages[&"end_seal"] = s4b
	return q


static func _build_q02_blade_of_dusk() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"main_02_blade_of_dusk"
	q.title = "Клинок Сумрака"
	q.summary = "Проследить путь отступников и перековать древний клинок на наковальне Ветров."
	q.category = QuestGraphCore.QuestCategory.MAIN_STORY
	q.recommended_level = 3
	q.prerequisites = [&"main_01_awakening_of_ash"]
	q.reward_xp = 600
	q.reward_currency = 320
	q.reward_items = [&"dusk_runic_edge"]
	q.reward_faction_rep = {&"smith_guild": 40}

	var s1 := QuestGraphCore.QuestStageDef.new(&"track_ambush", "Следы засады", "Осмотрите повозку кузнеца на старом тракте.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"inspect_cart", &"inspect_clue", &"clue_broken_anvil_cart", 1, "Осмотреть разбитую повозку"))
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"clear_raiders", &"kill", &"iron_raider", 4, "Уничтожить Железных Налётчиков"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"recover_shards"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"recover_shards", "Осколки стали", "Соберите фрагменты сумрачной руды в Морозной Лощине.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"collect_ore", &"collect", &"dusk_ore_shard", 3, "Собрать осколки сумрачной руды"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"forge_choice"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"forge_choice", "Выбор на наковальне", "Решите, какой закалкой наделить клинок: Льдом или Пеплом.")
	s3.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"talk_smith", &"talk_npc", &"npc_master_halvar", 1, "Встретиться с мастером Хальваром"))
	s3.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"end_frost", &"temper_frost", {}, {&"watchmen": 25}))
	s3.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"end_cinder", &"temper_cinder", {}, {&"cinder_cult": 25}))

	var s4a := QuestGraphCore.QuestStageDef.new(&"end_frost", "Холодная кромка", "Клинок закалён инеем и замедляет стойку врагов.")
	s4a.is_terminal_success = true

	var s4b := QuestGraphCore.QuestStageDef.new(&"end_cinder", "Тлеющая сталь", "Клинок пропитан пеплом и пробивает тяжёлые щиты.")
	s4b.is_terminal_success = true

	q.start_stage_id = &"track_ambush"
	q.stages[&"track_ambush"] = s1
	q.stages[&"recover_shards"] = s2
	q.stages[&"forge_choice"] = s3
	q.stages[&"end_frost"] = s4a
	q.stages[&"end_cinder"] = s4b
	return q


static func _build_q03_whisper_of_the_rift() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"main_03_whisper_of_the_rift"
	q.title = "Шёпот Разлома"
	q.summary = "Проникнуть в Пепельную Цитадель и остановить ритуал пробуждения Разлома."
	q.category = QuestGraphCore.QuestCategory.MAIN_STORY
	q.recommended_level = 6
	q.prerequisites = [&"main_02_blade_of_dusk"]
	q.reward_xp = 950
	q.reward_currency = 500
	q.reward_items = [&"rift_breaker_talisman"]

	var s1 := QuestGraphCore.QuestStageDef.new(&"infiltrate_citadel", "Врата Цитадели", "Прорвитесь во внутренний двор Пепельной Цитадели.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"enter_citadel", &"reach_zone", &"zone_cinder_sanctum", 1, "Войти в святилище Цитадели"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"ritual_duel"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"ritual_duel", "Хранитель Разлома", "Одолейте Верховного Жреца Пепла в трёхфазном бою.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"boss_p2", &"boss_phase", &"boss_cinder_hierophant", 2, "Прорвать две фазы Хранителя"))
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_boss", &"kill", &"boss_cinder_hierophant", 1, "Сразить Хранителя Разлома"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"seal_fate"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"seal_fate", "Ядро Разлома", "Запечатать Разлом навсегда или поглотить его энергию.")
	s3.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"inspect_core", &"inspect_clue", &"clue_rift_altar", 1, "Изучить алтарь Разлома"))
	s3.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"end_sealed", &"seal_rift", {}, {&"watchmen": 60}))
	s3.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"end_absorbed", &"absorb_rift", {}, {&"cinder_cult": 60, &"watchmen": -40}))

	var s4a := QuestGraphCore.QuestStageDef.new(&"end_sealed", "Тишина над бездной", "Разлом запечатан, буря над степью стихла.")
	s4a.is_terminal_success = true

	var s4b := QuestGraphCore.QuestStageDef.new(&"end_absorbed", "Носитель Дрожи", "Энергия Разлома теперь течёт в вашем клинке.")
	s4b.is_terminal_success = true

	q.start_stage_id = &"infiltrate_citadel"
	q.stages[&"infiltrate_citadel"] = s1
	q.stages[&"ritual_duel"] = s2
	q.stages[&"seal_fate"] = s3
	q.stages[&"end_sealed"] = s4a
	q.stages[&"end_absorbed"] = s4b
	return q


static func _build_q04_heart_of_the_storm() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"main_04_heart_of_the_storm"
	q.title = "Сердце Бури"
	q.summary = "Финальное восхождение на Штормовой Шпиль и схватка с Первородным Стражем."
	q.category = QuestGraphCore.QuestCategory.BOSS_HUNT
	q.recommended_level = 9
	q.prerequisites = [&"main_03_whisper_of_the_rift"]
	q.reward_xp = 1800
	q.reward_currency = 1200
	q.reward_items = [&"crown_of_the_tremor"]

	var s1 := QuestGraphCore.QuestStageDef.new(&"ascend_spire", "Восхождение на Шпиль", "Поднимитесь на вершину Штормового Шпиля под ударами молний.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"reach_summit", &"reach_zone", &"zone_storm_summit", 1, "Достичь вершины Шпиля"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"final_warden"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"final_warden", "Первородный Страж", "Выдержите натиск и выполните смертельный рипост.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"deflect_final", &"deflect", &"boss_prime_warden", 4, "Парировать 4 удара Стража"))
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"slay_final", &"kill", &"boss_prime_warden", 1, "Победить Первородного Стража"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"victory"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"victory", "Рассвет после Дрожи", "Шпиль освобождён, мир вступает в новую эпоху.")
	s3.is_terminal_success = true

	q.start_stage_id = &"ascend_spire"
	q.stages[&"ascend_spire"] = s1
	q.stages[&"final_warden"] = s2
	q.stages[&"victory"] = s3
	return q
