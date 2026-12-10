class_name DrojSideAndFactionQuests
extends RefCounted

## Побочные и фракционные квесты «Дрожи» (6 разветвлённых заданий: гильдия кузнецов,
## Дозор, охота на элитных боссов, спасение каравана на время).


static func register_side_and_faction(core: QuestGraphCore) -> void:
	core.register_quest(_build_s01_smiths_debt())
	core.register_quest(_build_s02_shadow_of_the_warden())
	core.register_quest(_build_s03_shards_of_the_beacon())
	core.register_quest(_build_s04_oath_of_the_watch())
	core.register_quest(_build_s05_crimson_caravan_timed())
	core.register_quest(_build_s06_archers_of_ember_pass())


static func _build_s01_smiths_debt() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"side_01_smiths_debt"
	q.title = "Долг Кузнеца"
	q.summary = "Вернуть похищенные чертежи закалки из логова контрабандистов."
	q.category = QuestGraphCore.QuestCategory.FACTION
	q.recommended_level = 2
	q.reward_xp = 280
	q.reward_currency = 180
	q.reward_faction_rep = {&"smith_guild": 35}

	var s1 := QuestGraphCore.QuestStageDef.new(&"find_ledger", "Тайник контрабандистов", "Отыщите книгу чертежей в старой шахте.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"collect_ledger", &"collect", &"smith_blueprint_ledger", 1, "Найти книгу чертежей"))
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_thugs", &"kill", &"ash_stalker", 3, "Разогнать охрану тайника"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"return_choice"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"return_choice", "Сделка или честь", "Вернуть чертежи Хальвару или продать их скупщику.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"talk_halvar", &"talk_npc", &"npc_master_halvar", 1, "Решить судьбу чертежей"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done_honest", &"return_to_smith", {}, {&"smith_guild": 40}))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done_sold", &"sell_to_broker", {}, {&"smith_guild": -30}))

	var s3a := QuestGraphCore.QuestStageDef.new(&"done_honest", "Честь мастера", "Хальвар открыл вам доступ к редким рунам закалки.")
	s3a.is_terminal_success = true

	var s3b := QuestGraphCore.QuestStageDef.new(&"done_sold", "Звонкая монета", "Скупщик щедро заплатил, но кузня закрыла перед вами двери.")
	s3b.is_terminal_success = true

	q.start_stage_id = &"find_ledger"
	q.stages[&"find_ledger"] = s1
	q.stages[&"return_choice"] = s2
	q.stages[&"done_honest"] = s3a
	q.stages[&"done_sold"] = s3b
	return q


static func _build_s02_shadow_of_the_warden() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"side_02_shadow_warden"
	q.title = "Тень Стража"
	q.summary = "Выследить обезумевшего рыцаря Морозной Лощины и прервать его проклятие."
	q.category = QuestGraphCore.QuestCategory.BOSS_HUNT
	q.recommended_level = 5
	q.reward_xp = 520
	q.reward_currency = 360
	q.reward_items = [&"frost_warden_crest"]

	var s1 := QuestGraphCore.QuestStageDef.new(&"investigate_ruins", "Следы инея", "Изучите три замёрзших обелиска в лощине.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"clues", &"inspect_clue", &"clue_frozen_obelisk", 3, "Осмотреть замёрзшие обелиски (3)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"duel_warden"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"duel_warden", "Поединок в тумане", "Победите Стража Инея, используя парирование.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"deflect_3", &"deflect", &"rime_warden", 3, "Парировать 3 выпада Стража"))
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_rime", &"kill", &"rime_warden", 1, "Сразить Стража Инея"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"done", "Покой рыцаря", "Душа Стража освобождена от вечной стужи.")
	s3.is_terminal_success = true

	q.start_stage_id = &"investigate_ruins"
	q.stages[&"investigate_ruins"] = s1
	q.stages[&"duel_warden"] = s2
	q.stages[&"done"] = s3
	return q


static func _build_s03_shards_of_the_beacon() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"side_03_shards_beacon"
	q.title = "Осколки Маяка"
	q.summary = "Восстановить сигнальный маяк на побережье, чтобы рассеять пепельный туман."
	q.category = QuestGraphCore.QuestCategory.SIDE_STORY
	q.recommended_level = 3
	q.reward_xp = 310
	q.reward_currency = 210

	var s1 := QuestGraphCore.QuestStageDef.new(&"gather_lenses", "Линзы маяка", "Найдите 2 хрустальные линзы в затопленном форте.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"lenses", &"collect", &"beacon_crystal_lens", 2, "Собрать хрустальные линзы (2)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"ignite_beacon"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"ignite_beacon", "Вершина маяка", "Доберитесь до жаровни маяка и зажгите огонь.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"reach_top", &"reach_zone", &"zone_beacon_lantern", 1, "Подняться к жаровне маяка"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"done", "Луч сквозь пепел", "Маяк осветил путь кораблям и караванам.")
	s3.is_terminal_success = true

	q.start_stage_id = &"gather_lenses"
	q.stages[&"gather_lenses"] = s1
	q.stages[&"ignite_beacon"] = s2
	q.stages[&"done"] = s3
	return q


static func _build_s04_oath_of_the_watch() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"side_04_oath_watch"
	q.title = "Клятва Дозора"
	q.summary = "Подтвердить верность Дозору, зачистив три передовых поста секты Пепла."
	q.category = QuestGraphCore.QuestCategory.FACTION
	q.recommended_level = 4
	q.required_faction_rep = {&"watchmen": 20}
	q.reward_xp = 440
	q.reward_currency = 290
	q.reward_faction_rep = {&"watchmen": 50}

	var s1 := QuestGraphCore.QuestStageDef.new(&"purge_posts", "Зачистка постов", "Уничтожьте дозорных секты на восточном рубеже.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_cult", &"kill", &"cinder_zealot", 6, "Нейтрализовать фанатиков Пепла (6)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"report_commander"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"report_commander", "Доклад командиру", "Доложите командиру Вельду об успехе операции.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"talk_veld", &"talk_npc", &"npc_commander_veld", 1, "Поговорить с командиром Вельдом"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"done", "Знак Дозора", "Вы приняты в элитный круг Дозорных.")
	s3.is_terminal_success = true

	q.start_stage_id = &"purge_posts"
	q.stages[&"purge_posts"] = s1
	q.stages[&"report_commander"] = s2
	q.stages[&"done"] = s3
	return q


static func _build_s05_crimson_caravan_timed() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"side_05_crimson_caravan"
	q.title = "Срочный караван"
	q.summary = "Успеть прорваться к перевалу за 120 секунд и отбить нападение."
	q.category = QuestGraphCore.QuestCategory.SIDE_STORY
	q.recommended_level = 4
	q.reward_xp = 390
	q.reward_currency = 260

	var s1 := QuestGraphCore.QuestStageDef.new(&"sprint_to_pass", "Прорыв к перевалу", "Доберитесь до перевала до окончания таймера.")
	s1.time_limit_sec = 120.0
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"reach_pass", &"reach_zone", &"zone_crimson_pass", 1, "Достичь Багрового перевала"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"defend_wagons"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"defend_wagons", "Оборона обоза", "Отбейте атаку налётчиков у перевала.")
	s2.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_bandits", &"kill", &"iron_raider", 5, "Уничтожить налётчиков (5)"))
	s2.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s3 := QuestGraphCore.QuestStageDef.new(&"done", "Обоз спасён", "Припасы благополучно доставлены в крепость.")
	s3.is_terminal_success = true

	q.start_stage_id = &"sprint_to_pass"
	q.stages[&"sprint_to_pass"] = s1
	q.stages[&"defend_wagons"] = s2
	q.stages[&"done"] = s3
	return q


static func _build_s06_archers_of_ember_pass() -> QuestGraphCore.QuestDef:
	var q := QuestGraphCore.QuestDef.new()
	q.id = &"side_06_ember_archers"
	q.title = "Стрелы Угольного Перевала"
	q.summary = "Продемонстрируйте мастерство клинка, отражая стрелы на подступах к башне."
	q.category = QuestGraphCore.QuestCategory.SIDE_STORY
	q.recommended_level = 5
	q.reward_xp = 420
	q.reward_currency = 240
	q.reward_items = [&"wind_deflector_charm"]

	var s1 := QuestGraphCore.QuestStageDef.new(&"deflect_arrows", "Отражение залпа", "Отбейте стрелы Стрелков Углей клинком и зачистите гребень.")
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"deflect_proj", &"deflect", &"ember_bowman", 3, "Отразить 3 выстрела Стрелков"))
	s1.objectives.append(QuestGraphCore.QuestObjectiveDef.new(&"kill_archers", &"kill", &"ember_bowman", 4, "Устранить Стрелков Углей (4)"))
	s1.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"done"))

	var s2 := QuestGraphCore.QuestStageDef.new(&"done", "Гребень свободен", "Снайперы больше не контролируют перевал.")
	s2.is_terminal_success = true

	q.start_stage_id = &"deflect_arrows"
	q.stages[&"deflect_arrows"] = s1
	q.stages[&"done"] = s2
	return q
