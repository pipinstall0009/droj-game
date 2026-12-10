extends Node
## Координатор игрового потока (Autoload: GameSession) с неблокирующей фоновой загрузкой сцен.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const WORLD_SCENE: String = "res://scenes/game/winter_world.tscn"
const MAIN_QUEST_DEF: QuestDef = preload("res://data/quests/quest_clear_sector.tres")
const BLIZZARD_QUEST_DEF: QuestDef = preload("res://data/quests/quest_survive_blizzard.tres")
const WARDEN_QUEST_DEF: QuestDef = preload("res://data/quests/quest_defeat_warden.tres")
const AUTOSAVE_SLOT: int = 0
const AUTOSAVE_INTERVAL_SEC: float = 60.0

enum AppState {
	MENU,
	GAMEPLAY,
	PAUSED,
	ENDED,
}

signal app_state_changed(new_state: AppState)

var current_state: AppState = AppState.MENU
var pending_load: Dictionary[String, Variant] = {}
var active_session: WorldSessionState = null
var _autosave_timer: float = 0.0
var _active_world_provider: Node = null
var _transition_loader: SceneTransitionLoader = null
var _pending_state_after_load: AppState = AppState.MENU


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_transition_loader = SceneTransitionLoader.new()
	add_child(_transition_loader)
	_transition_loader.load_completed.connect(_on_threaded_load_completed)
	_transition_loader.load_failed.connect(_on_threaded_load_failed)


func _process(delta: float) -> void:
	if current_state != AppState.GAMEPLAY or active_session == null:
		return
	active_session.advance_time(delta)
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL_SEC:
		_autosave_timer = 0.0
		save_current_game(AUTOSAVE_SLOT)


func register_world_provider(provider: Node) -> void:
	_active_world_provider = provider


func start_new_game(explicit_seed: int = 0) -> Error:
	pending_load = {}
	_autosave_timer = 0.0
	var seed_val: int = explicit_seed if explicit_seed > 0 else int(Time.get_unix_time_from_system())
	active_session = WorldSessionState.new(maxi(seed_val, 1), 12)
	_setup_quest_chain(active_session)
	return _change_scene(WORLD_SCENE, AppState.GAMEPLAY, true)


func load_game(slot: int) -> Error:
	var data: Dictionary[String, Variant] = SaveService.load_slot(slot)
	var err: int = int(data.get("error", ERR_INVALID_DATA))
	if err != OK:
		return err as Error

	pending_load = data
	_autosave_timer = 0.0
	active_session = WorldSessionState.new(int(data["world_seed"]), int(data["total_targets"]))
	active_session.playtime_sec = float(data["playtime_sec"])
	active_session.cleared_targets = int(data["targets_cleared"])
	_setup_quest_chain(active_session)
	active_session.quests.advance_objective(
		QuestDef.ObjectiveType.ELIMINATE_ENEMIES,
		active_session.cleared_targets
	)
	active_session.quest_chain.advance_objective(
		QuestDef.ObjectiveType.ELIMINATE_ENEMIES,
		active_session.cleared_targets
	)
	return _change_scene(WORLD_SCENE, AppState.GAMEPLAY, true)


func save_current_game(slot: int) -> Error:
	if active_session == null or active_session.outcome == WorldSessionState.Outcome.DEFEAT:
		return ERR_UNAVAILABLE
	if _active_world_provider == null or not _active_world_provider.has_method("collect_save_payload"):
		return ERR_UNAVAILABLE
	var payload: Variant = _active_world_provider.call("collect_save_payload")
	if typeof(payload) != TYPE_DICTIONARY:
		return ERR_INVALID_DATA
	var typed_payload: Dictionary[String, Variant] = payload
	return SaveService.save_slot(slot, typed_payload)


func set_paused(paused: bool) -> void:
	if current_state != AppState.GAMEPLAY and current_state != AppState.PAUSED:
		return
	get_tree().paused = paused
	current_state = AppState.PAUSED if paused else AppState.GAMEPLAY
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED)
	app_state_changed.emit(current_state)


func finish_round() -> void:
	current_state = AppState.ENDED
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	app_state_changed.emit(current_state)


func return_to_menu() -> Error:
	if current_state == AppState.GAMEPLAY:
		save_current_game(AUTOSAVE_SLOT)
	get_tree().paused = false
	_active_world_provider = null
	active_session = null
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	return _change_scene(MAIN_SCENE, AppState.MENU, false)


func take_pending_load() -> Dictionary[String, Variant]:
	var copy: Dictionary[String, Variant] = pending_load.duplicate(true)
	pending_load.clear()
	return copy


func _setup_quest_chain(session: WorldSessionState) -> void:
	session.quests.add_quest(MAIN_QUEST_DEF)
	session.quest_chain.register_stage(MAIN_QUEST_DEF, &"", 150, &"herb_warmth", 1)
	session.quest_chain.register_stage(BLIZZARD_QUEST_DEF, MAIN_QUEST_DEF.quest_id, 200, &"herb_warmth", 2)
	session.quest_chain.register_stage(WARDEN_QUEST_DEF, BLIZZARD_QUEST_DEF.quest_id, 450, &"herb_warmth", 3)


func _change_scene(scene_path: String, next_state: AppState, prefer_threaded: bool) -> Error:
	if prefer_threaded and _transition_loader != null:
		_pending_state_after_load = next_state
		var threaded_err: Error = _transition_loader.start_threaded_transition(scene_path)
		if threaded_err == OK:
			return OK

	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		Log.error(&"GameSession", "Failed to load scene '%s': %d" % [scene_path, err])
		return err
	get_tree().paused = false
	current_state = next_state
	app_state_changed.emit(current_state)
	return OK


func _on_threaded_load_completed(_scene_path: String) -> void:
	get_tree().paused = false
	current_state = _pending_state_after_load
	app_state_changed.emit(current_state)


func _on_threaded_load_failed(scene_path: String) -> void:
	Log.error(&"GameSession", "Threaded transition failed for '%s', falling back to sync load." % scene_path)
	_change_scene(scene_path, _pending_state_after_load, false)
