class_name DrojDialogueScripts
extends RefCounted

## Сюжетные диалоги ключевых NPC «Дрожи» с проверкой предметов/репутации и ветвлением квестов.


static func register_all(dialogue_core: DialogueTreeCore) -> void:
	dialogue_core.register_graph(_build_scout_torin())
	dialogue_core.register_graph(_build_master_halvar())
	dialogue_core.register_graph(_build_commander_veld())
	dialogue_core.register_graph(_build_rift_altar())


static func _build_scout_torin() -> DialogueTreeCore.DialogueGraph:
	var g := DialogueTreeCore.DialogueGraph.new(&"dlg_scout_torin", &"start")

	var n0 := DialogueTreeCore.DialogueNode.new(
		&"start",
		"Разведчик Торин",
		"Ты... справился со Стражем у ворот? Бастион пал, но печать Дозора всё ещё при мне.",
		&"vo_torin_01",
		&"injured"
	)
	n0.choices.append(DialogueTreeCore.DialogueChoice.new(
		&"give_vial",
		"[Отдать багровый эликсир] Держи, я не брошу своих в руинах.",
		&"saved",
		{"flag": "has_crimson_vial", "value": true},
		{"has_crimson_vial": false, "torin_survived": true},
		{"quest_id": &"main_01_awakening_of_ash", "choice_id": &"save_scout"},
		{"event": &"npc_dialogue_finished", "payload": {"npc_id": &"npc_scout_torin"}}
	))
	n0.choices.append(DialogueTreeCore.DialogueChoice.new(
		&"take_seal",
		"Мне нужна печать бастиона. Без неё врата Цитадели не открыть.",
		&"sealed",
		{},
		{"torin_survived": false},
		{"quest_id": &"main_01_awakening_of_ash", "choice_id": &"take_seal"},
		{"event": &"npc_dialogue_finished", "payload": {"npc_id": &"npc_scout_torin"}}
	))

	var n1 := DialogueTreeCore.DialogueNode.new(
		&"saved",
		"Разведчик Торин",
		"Благодарю, брат. Встретимся у подножия Цитадели — я покажу тебе тайный спуск.",
		&"vo_torin_02",
		&"grateful"
	)
	n1.choices.append(DialogueTreeCore.DialogueChoice.new(&"close", "Береги силы. Я выдвигаюсь.", &""))

	var n2 := DialogueTreeCore.DialogueNode.new(
		&"sealed",
		"Разведчик Торин",
		"Холодный ты человек... Пусть эта печать сослужит тебе службу лучше, чем мне.",
		&"vo_torin_03",
		&"bitter"
	)
	n2.choices.append(DialogueTreeCore.DialogueChoice.new(&"close", "Прощай.", &""))

	g.nodes[&"start"] = n0
	g.nodes[&"saved"] = n1
	g.nodes[&"sealed"] = n2
	return g


static func _build_master_halvar() -> DialogueTreeCore.DialogueGraph:
	var g := DialogueTreeCore.DialogueGraph.new(&"dlg_master_halvar", &"start")

	var n0 := DialogueTreeCore.DialogueNode.new(
		&"start",
		"Мастер Хальвар",
		"Сумрачная руда звенит правильно. Но без финальной закалки клинок расколется о броню Иерарха.",
		&"vo_halvar_01",
		&"focused"
	)
	n0.choices.append(DialogueTreeCore.DialogueChoice.new(
		&"frost",
		"Закалить Инеем — мне нужен контроль стойки и хладнокровие.",
		&"done_frost",
		{},
		{"blade_element_frost": true},
		{"quest_id": &"main_02_blade_of_dusk", "choice_id": &"temper_frost"},
		{"event": &"npc_dialogue_finished", "payload": {"npc_id": &"npc_master_halvar"}}
	))
	n0.choices.append(DialogueTreeCore.DialogueChoice.new(
		&"cinder",
		"Закалить Пеплом — пусть каждый удар пробивает щиты.",
		&"done_cinder",
		{},
		{"blade_element_cinder": true},
		{"quest_id": &"main_02_blade_of_dusk", "choice_id": &"temper_cinder"},
		{"event": &"npc_dialogue_finished", "payload": {"npc_id": &"npc_master_halvar"}}
	))

	var n1 := DialogueTreeCore.DialogueNode.new(&"done_frost", "Мастер Хальвар", "Лёд лёг в сталь чисто. Береги кромку.", &"vo_halvar_02", &"proud")
	n1.choices.append(DialogueTreeCore.DialogueChoice.new(&"close", "Спасибо, мастер.", &""))

	var n2 := DialogueTreeCore.DialogueNode.new(&"done_cinder", "Мастер Хальвар", "Жар пепла опасен даже для владельца. Не дрогни.", &"vo_halvar_03", &"stern")
	n2.choices.append(DialogueTreeCore.DialogueChoice.new(&"close", "Сталь выдержит.", &""))

	g.nodes[&"start"] = n0
	g.nodes[&"done_frost"] = n1
	g.nodes[&"done_cinder"] = n2
	return g


static func _build_commander_veld() -> DialogueTreeCore.DialogueGraph:
	var g := DialogueTreeCore.DialogueGraph.new(&"dlg_commander_veld", &"start")
	var n0 := DialogueTreeCore.DialogueNode.new(
		&"start",
		"Командир Вельд",
		"Рубеж очищен. Дозор помнит тех, кто держит строй в самую тёмную ночь.",
		&"vo_veld_01",
		&"commanding"
	)
	n0.choices.append(DialogueTreeCore.DialogueChoice.new(
		&"report",
		"Доложить о зачистке передовых постов.",
		&"",
		{},
		{},
		{},
		{"event": &"npc_dialogue_finished", "payload": {"npc_id": &"npc_commander_veld"}}
	))
	g.nodes[&"start"] = n0
	return g


static func _build_rift_altar() -> DialogueTreeCore.DialogueGraph:
	var g := DialogueTreeCore.DialogueGraph.new(&"dlg_rift_altar", &"start")
	var n0 := DialogueTreeCore.DialogueNode.new(
		&"start",
		"Алтарь Разлома",
		"Ядро пульсирует обжигающим гулом. Одно движение клинка — и его сила либо угаснет, либо вольётся в тебя.",
		&"",
		&"ominous"
	)
	n0.choices.append(DialogueTreeCore.DialogueChoice.new(
		&"seal",
		"Разрубить ядро и запечатать Разлом.",
		&"",
		{},
		{"rift_sealed": true},
		{"quest_id": &"main_03_whisper_of_the_rift", "choice_id": &"seal_rift"},
		{"event": &"clue_inspected", "payload": {"clue_id": &"clue_rift_altar"}}
	))
	n0.choices.append(DialogueTreeCore.DialogueChoice.new(
		&"absorb",
		"Поглотить энергию Разлома клинком.",
		&"",
		{},
		{"rift_absorbed": true},
		{"quest_id": &"main_03_whisper_of_the_rift", "choice_id": &"absorb_rift"},
		{"event": &"clue_inspected", "payload": {"clue_id": &"clue_rift_altar"}}
	))
	g.nodes[&"start"] = n0
	return g
