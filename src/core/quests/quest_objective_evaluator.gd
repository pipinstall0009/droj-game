class_name QuestObjectiveEvaluator
extends RefCounted

## Чистый вычислитель условий ветвления квестов (ALL / ANY / NOT / FLAG / STAT / FACTION)
## и преобразователь игровых событий (убийства, парирования, зоны, диалоги) в прогресс целей.


static func evaluate_condition_tree(expr: Dictionary, context: Dictionary) -> bool:
	if expr.is_empty():
		return true

	if expr.has("all"):
		var list_all: Array = expr["all"]
		for sub: Variant in list_all:
			if sub is Dictionary and not evaluate_condition_tree(sub as Dictionary, context):
				return false
		return true

	if expr.has("any"):
		var list_any: Array = expr["any"]
		for sub: Variant in list_any:
			if sub is Dictionary and evaluate_condition_tree(sub as Dictionary, context):
				return true
		return false

	if expr.has("not"):
		var sub_not: Variant = expr["not"]
		if sub_not is Dictionary:
			return not evaluate_condition_tree(sub_not as Dictionary, context)
		return true

	if expr.has("flag"):
		var flag_name: String = String(expr["flag"])
		var expected: bool = bool(expr.get("value", true))
		var flags: Dictionary = context.get("flags", {})
		return bool(flags.get(flag_name, false)) == expected

	if expr.has("min_stat"):
		var stat_name: String = String(expr["min_stat"])
		var min_val: float = float(expr.get("value", 0.0))
		var stats: Dictionary = context.get("stats", {})
		return float(stats.get(stat_name, 0.0)) >= min_val

	if expr.has("min_faction"):
		var fac_name: String = String(expr["min_faction"])
		var min_rep: int = int(expr.get("value", 0))
		var reps: Dictionary = context.get("faction_rep", {})
		return int(reps.get(fac_name, 0)) >= min_rep

	return false


static func map_gameplay_event_to_objective(event_name: StringName, payload: Dictionary) -> Dictionary:
	match event_name:
		&"enemy_killed":
			return {"kind": &"kill", "target": StringName(String(payload.get("archetype", "*"))), "amount": 1}
		&"perfect_deflect_landed":
			return {"kind": &"deflect", "target": StringName(String(payload.get("enemy_id", "*"))), "amount": 1}
		&"item_collected":
			return {"kind": &"collect", "target": StringName(String(payload.get("item_id", "*"))), "amount": int(payload.get("count", 1))}
		&"zone_entered":
			return {"kind": &"reach_zone", "target": StringName(String(payload.get("zone_id", "*"))), "amount": 1}
		&"npc_dialogue_finished":
			return {"kind": &"talk_npc", "target": StringName(String(payload.get("npc_id", "*"))), "amount": 1}
		&"clue_inspected":
			return {"kind": &"inspect_clue", "target": StringName(String(payload.get("clue_id", "*"))), "amount": 1}
		&"boss_phase_cleared":
			return {"kind": &"boss_phase", "target": StringName(String(payload.get("boss_id", "*"))), "amount": 1}
	return {}
