class_name DrojWorldLoreQuests
extends RefCounted

## Дополнительные мировые и гильдейские квесты «Дрожи» (5 многоступенчатых квестов,
## доводящих общий авторский пул до 15 заданий).


static func register_world_lore_quests(core: QuestGraphCore) -> void:
	core.register_quest(_build_w01_forge_pact())
	core.register_quest(_build_w02_echo_of_the_well())
	core.register_quest(_build_w03_pathfinder_trail())
	core.register_quest(_build_w04_trial_of_ash())
	core.register_quest(_build_w05_blade_mastery_trial())


static func _build_w01_forge_pact() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"world_01_forge_pact"
	q.title = "Пакт Кузницы"
	q.summary = "Доставить редкий хладокамень в кузницу Ветров и испытать новую броню."
	q.category = QuestGraphCore.QuestCategory.FACTION
	q.recommended_level = 4
	q.required_faction_rep = {&"smith_guild": 25}
	q.reward_xp = 410
	q.reward_currency = 280
	q.reward_items = [&"tempered_bastion_cuirass"]

	var s1 := QuestGraphCore.QuestStageDef.new(&"mine_coldstone", "Добыча хладокамня", "Спуститесь в ледяную расселину и соберите 3 кристалла хладокамня.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"get_stone", &"collect", &"coldstone_crystal", 3, "Добыть кристаллы хладокамня (3)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"deliver"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"deliver", "Испытание закалки", "Передайте кристаллы Хальвару.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"talk_h", &"talk_npc", &"npc_master_halvar", 1, "Отдать хладокамень Хальвару"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"done", "Броня готова", "Кираса Бастиона выкована и передана вам.")
	s3.is_terminal_success = true

	q.start_stage_id = &"mine_coldstone"
	q.stages[&"mine_coldstone"] = s1
	q.stages[&"deliver"] = s2
	q.stages[&"done"] = s3
	return q


static func _build_w02_echo_of_the_well() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"world_02_echo_well"
	q.title = "Эхо Колодца"
	q.summary = "Раскрыть причину подземных толчков у древнего колодца Дрожи."
	q.category = QuestGraphCore.QuestCategory.SIDE_STORY
	q.recommended_level = 3
	q.reward_xp = 330
	q.reward_currency = 190

	var s1 := QuestGraphCore.QuestStageDef.new(&"descend", "Спуск в глубину", "Исследуйте рунические плиты на дне колодца.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"zone_well", &"reach_zone", &"zone_tremor_well", 1, "Спуститься в колодец Дрожи"))
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"inspect_runes", &"inspect_clue", &"clue_well_seal", 2, "Осмотреть рунические печати (2)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Исток Дрожи", "Вы зафиксировали следы древнего резонанса под степью.")
	s2.is_terminal_success = true

	q.start_stage_id = &"descend"
	q.stages[&"descend"] = s1
	q.stages[&"done"] = s2
	return q


static func _build_w03_pathfinder_trail() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"world_03_pathfinder"
	q.title = "Тропа Следопыта"
	q.summary = "Найти пропавшую экспедицию в Морозной Лощине и забрать журнал наблюдений."
	q.category = QuestGraphCore.QuestCategory.SIDE_STORY
	q.recommended_level = 5
	q.reward_xp = 470
	q.reward_currency = 275

	var s1 := QuestGraphCore.QuestStageDef.new(&"find_camp", "Заброшенный лагерь", "Найдите лагерь следопытов и соберите уцелевшие записи.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"camp", &"reach_zone", &"zone_frozen_camp", 1, "Найти лагерь экспедиции"))
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"logbook", &"collect", &"expedition_logbook", 1, "Забрать журнал наблюдений"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Хроника спасена", "Записи экспедиции проливают свет на природу Разлома.")
	s2.is_terminal_success = true

	q.start_stage_id = &"find_camp"
	q.stages[&"find_camp"] = s1
	q.stages[&"done"] = s2
	return q


static func _build_w04_trial_of_ash() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"world_04_trial_ash"
	q.title = "Суд Пепла"
	q.summary = "Уничтожить элитных знаменосцев Культа Пепла до завершения ритуала."
	q.category = QuestGraphCore.QuestCategory.BOSS_HUNT
	q.recommended_level = 7
	q.reward_xp = 720
	q.reward_currency = 460

	var s1 := QuestGraphCore.QuestStageDef.new(&"purge_banners", "Знаменосцы", "Сразите трёх знаменосцев на площади Пепла.")
	s1.time_limit_sec = 180.0
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_banners", &"kill", &"ash_banneret", 3, "Победить знаменосцев Пепла (3)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Знамена повержены", "Ритуал Культа Пепла сорван.")
	s2.is_terminal_success = true

	q.start_stage_id = &"purge_banners"
	q.stages[&"purge_banners"] = s1
	q.stages[&"done"] = s2
	return q


static func _build_w05_blade_mastery_trial() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"world_05_blade_mastery"
	q.title = "Испытание Клинка"
	q.summary = "Доказать абсолютное владение парированием, отразив 8 атак подряд без провала."
	q.category = QuestGraphCore.QuestCategory.SIDE_STORY
	q.recommended_level = 6
	q.reward_xp = 650
	q.reward_currency = 400
	q.reward_items = [&"master_parry_charm"]

	var s1 := QuestGraphCore.QuestStageDef.new(&"parry_mastery", "Танец стали", "Выполните 8 идеальных парирований против любых противников.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"parry_8", &"deflect", &"*", 8, "Идеальных парирований: 8"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Непоколебимая стойка", "Ваша техника парирования достигла совершенства.")
	s2.is_terminal_success = true

	q.start_stage_id = &"parry_mastery"
	q.stages[&"parry_mastery"] = s1
	q.stages[&"done"] = s2
	return q
