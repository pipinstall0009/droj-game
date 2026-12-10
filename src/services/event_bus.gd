extends Node
## Межмодульная шина событий (Autoload: EventBus).
## Не зависит ни от одного другого Autoload.

signal player_hp_changed(current: float, max_value: float)
signal player_stamina_changed(current: float, max_value: float)
signal player_warmth_changed(body_temp: float, frost_ratio: float)
signal player_dash_cooldown_changed(remaining: float, total: float)
signal player_died
signal player_rhythm_triggered(state: StringName, combo_step: int)
signal player_strike_landed(enemy: Node3D, damage: float, is_crit: bool)
signal camera_impulse_requested(direction: Vector3, strength: float)

signal ability_cast(ability_id: StringName)
signal ability_slots_updated(snapshots: Array[Dictionary])

signal inventory_changed(slots: Array[Dictionary], coins: int)
signal crafting_completed(recipe_id: StringName, output_id: StringName)
signal crafting_panel_requested(near_campfire: bool)
signal quest_updated(quest_id: StringName, current: int, required: int, completed: bool)
signal zone_changed(zone_title_key: StringName)
signal weather_changed(weather_title_key: StringName, snow_intensity: float, fog_mult: float)
signal interaction_prompt_changed(prompt_key: StringName, arg: String)

signal dialogue_started(dialogue_def: DialogueDef)
signal dialogue_ended(dialogue_id: StringName)
signal dialogue_action_requested(action_type: StringName, action_arg: StringName, action_count: int)

signal enemy_spawned(enemy: Node3D)
signal enemy_died(enemy: Node3D)
signal target_progress_changed(cleared: int, total: int)
signal level_completed


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
