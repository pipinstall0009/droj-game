class_name TestDialogueModel
extends GdUnitTestSuite
## Модульные тесты графа диалогов (DialogueDef + DialogueModel).


func test_dialogue_branching_and_requirement_gating() -> void:
	var def := DialogueDef.new()
	def.dialogue_id = &"test_elder"
	def.speaker_key = &"NPC_ELDER_NAME"
	def.start_node_id = &"start"
	def.nodes = {
		&"start": {
			"text_key": &"TXT_START",
			"choices": [
				{
					"label_key": &"BTN_NEXT",
					"next_node_id": &"second",
					"action_type": &"grant_quest",
					"action_arg": &"q1",
					"action_count": 1,
				},
				{
					"label_key": &"BTN_LOCKED",
					"next_node_id": &"",
					"req_min_cleared": 5,
					"action_type": &"none",
				},
			],
		},
		&"second": {
			"text_key": &"TXT_SECOND",
			"choices": [
				{
					"label_key": &"BTN_CLOSE",
					"next_node_id": &"",
					"action_type": &"none",
				},
			],
		},
	}
	assert_int(def.validate()).is_equal(OK)

	var model := DialogueModel.new()
	assert_int(model.start_dialogue(def)).is_equal(OK)

	var inv := InventoryModel.new()
	var view: Dictionary[String, Variant] = model.get_current_view(inv, 1)
	assert_bool(bool(view["active"])).is_true()
	var choices: Array[Dictionary] = view["choices"] as Array[Dictionary]
	assert_bool(bool(choices[0]["available"])).is_true()
	assert_bool(bool(choices[1]["available"])).is_false()

	var locked_res: Dictionary[String, Variant] = model.select_choice(1, inv, 1)
	assert_bool(bool(locked_res["ok"])).is_false()

	var ok_res: Dictionary[String, Variant] = model.select_choice(0, inv, 1)
	assert_bool(bool(ok_res["ok"])).is_true()
	assert_bool(bool(ok_res["finished"])).is_false()
	assert_str(String(model.current_node_id)).is_equal("second")

	var end_res: Dictionary[String, Variant] = model.select_choice(0, inv, 1)
	assert_bool(bool(end_res["finished"])).is_true()
	assert_bool(model.is_active).is_false()
