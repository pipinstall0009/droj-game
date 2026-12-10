class_name DrojGuildBountyArcs
extends RefCounted

## Элитные гильдейские заказы и эндгейм-охоты «Дрожи» (5 многоэтапных квестов).


static func register_guild_bounties(core: QuestGraphCore) -> void:
	core.register_quest(_build_g01_blood_miller())
	core.register_quest(_build_g02_ash_colossus())
	core.register_quest(_build_g03_forgotten_bastion())
	core.register_quest(_build_g04_northern_caravan())
	core.register_quest(_build_g05_crown_of_storm())


static func _build_g01_blood_miller() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"guild_01_blood_miller"
	q.title = "Заказ: Кровавый Мельник"
	q.summary = "Выследить дезертира-берсерка на старой водяной мельнице."
	q.category = QuestGraphCore.QuestCategory.BOSS_HUNT
	q.recommended_level = 5
	q.reward_xp = 540
	q.reward_currency = 340

	var s1 := QuestGraphCore.QuestStageDef.new(&"track_mill", "Старая мельница", "Осмотрите следы на мельнице и сразите берсерка.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"reach_mill", &"reach_zone", &"zone_old_mill", 1, "Добраться до старой мельницы"))
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_miller", &"kill", &"boss_blood_miller", 1, "Победить Кровавого Мельника"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Заказ закрыт", "Угроза у мельницы устранена.")
	s2.is_terminal_success = true
	q.start_stage_id = &"track_mill"
	q.stages[&"track_mill"] = s1
	q.stages[&"done"] = s2
	return q


static func _build_g02_ash_colossus() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"guild_02_ash_colossus"
	q.title = "Охота: Пепельный Исполин"
	q.summary = "Сломить броню ожившего колосса в котловине углей."
	q.category = QuestGraphCore.QuestCategory.BOSS_HUNT
	q.recommended_level = 7
	q.reward_xp = 780
	q.reward_currency = 520

	var s1 := QuestGraphCore.QuestStageDef.new(&"hunt_colossus", "Котловина углей", "Пробейте две фазы Пепельного Исполина.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"p2", &"boss_phase", &"boss_ash_colossus", 2, "Прорвать броню Исполина (2 фазы)"))
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_col", &"kill", &"boss_ash_colossus", 1, "Уничтожить Пепельного Исполина"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Исполин повержен", "Сердце колосса доставлено гильдии.")
	s2.is_terminal_success = true
	q.start_stage_id = &"hunt_colossus"
	q.stages[&"hunt_colossus"] = s1
	q.stages[&"done"] = s2
	return q


static func _build_g03_forgotten_bastion() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"guild_03_forgotten_bastion"
	q.title = "Тайна Забытого Бастиона"
	q.summary = "Отыскать три утраченные хроники Дозора в северных казематах."
	q.category = QuestGraphCore.QuestCategory.FACTION
	q.recommended_level = 6
	q.reward_xp = 490
	q.reward_currency = 310
	q.reward_faction_rep = {&"watchmen": 45}

	var s1 := QuestGraphCore.QuestStageDef.new(&"collect_chronicles", "Северные казематы", "Найдите 3 свитка хроник и зачистите стражу.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"scrolls", &"collect", &"watch_chronicle_scroll", 3, "Собрать хроники Дозора (3)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Архив восстановлен", "Хроники возвращены в библиотеку Дозора.")
	s2.is_terminal_success = true
	q.start_stage_id = &"collect_chronicles"
	q.stages[&"collect_chronicles"] = s1
	q.stages[&"done"] = s2
	return q


static func _build_g04_northern_caravan() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"guild_04_northern_caravan"
	q.title = "Последний Караван Севера"
	q.summary = "Сопроводить и защитить последний обоз с рудой через ледяное ущелье."
	q.category = QuestGraphCore.QuestCategory.SIDE_STORY
	q.recommended_level = 6
	q.reward_xp = 510
	q.reward_currency = 360

	var s1 := QuestGraphCore.QuestStageDef.new(&"clear_gorge", "Ледяное ущелье", "Устраните засаду налётчиков и стрелков в ущелье.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_r", &"kill", &"iron_raider", 4, "Победить налётчиков (4)"))
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_a", &"kill", &"ember_bowman", 3, "Победить стрелков (3)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Путь открыт", "Караван без потерь достиг крепости.")
	s2.is_terminal_success = true
	q.start_stage_id = &"clear_gorge"
	q.stages[&"clear_gorge"] = s1
	q.stages[&"done"] = s2
	return q


static func _build_g05_crown_of_storm() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"guild_05_crown_of_storm"
	q.title = "Корона Бури"
	q.summary = "Активировать три громоотвода на Шпиле, чтобы ослабить ауру Первородного Стража."
	q.category = QuestGraphCore.QuestCategory.SIDE_STORY
	q.recommended_level = 8
	q.prerequisites = [&"main_03_whisper_of_the_rift"]
	q.reward_xp = 890
	q.reward_currency = 600
	q.reward_items = [&"storm_seal_ring"]

	var s1 := QuestGraphCore.QuestStageDef.new(&"activate_pylons", "Громоотводы Шпиля", "Изучите и активируйте 3 громоотвода на склоне.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"pylons", &"inspect_clue", &"clue_storm_pylon", 3, "Активировать громоотводы (3)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Гроза укрощена", "Электрический щит Стража ослаблен.")
	s2.is_terminal_success = true
	q.start_stage_id = &"activate_pylons"
	q.stages[&"activate_pylons"] = s1
	q.stages[&"done"] = s2
	return q
