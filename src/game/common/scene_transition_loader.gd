class_name SceneTransitionLoader
extends CanvasLayer
## Неблокирующий фоновый загрузчик сцен через ResourceLoader.load_threaded_request с оверлеем прогресса.

signal load_completed(scene_path: String)
signal load_failed(scene_path: String)

var _target_path: String = ""
var _is_loading: bool = false
var _progress_arr: Array = [0.0]

var _overlay: ColorRect = null
var _status_label: Label = null
var _progress_bar: ProgressBar = null


func _ready() -> void:
	layer = 100
	process_mode = PROCESS_MODE_ALWAYS
	_build_overlay()
	_overlay.visible = false
	set_process(false)


func start_threaded_transition(scene_path: String) -> Error:
	if _is_loading:
		return ERR_BUSY
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_error("[SceneTransitionLoader] Missing scene: " + scene_path)
		return ERR_FILE_NOT_FOUND

	var err: Error = ResourceLoader.load_threaded_request(scene_path, "", false)
	if err != OK:
		push_error("[SceneTransitionLoader] Threaded request failed (%d) for %s" % [err, scene_path])
		return err

	_target_path = scene_path
	_is_loading = true
	_progress_bar.value = 0.0
	_overlay.visible = true
	set_process(true)
	return OK


func _process(_delta: float) -> void:
	if not _is_loading or _target_path.is_empty():
		set_process(false)
		return

	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_path, _progress_arr)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var pct: float = float(_progress_arr[0]) * 100.0 if not _progress_arr.is_empty() else 0.0
			_progress_bar.value = pct
		ResourceLoader.THREAD_LOAD_LOADED:
			_progress_bar.value = 100.0
			var loaded_res: Resource = ResourceLoader.load_threaded_get(_target_path)
			_finish_loading()
			if loaded_res is PackedScene:
				get_tree().change_scene_to_packed(loaded_res as PackedScene)
				load_completed.emit(_target_path)
			else:
				load_failed.emit(_target_path)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("[SceneTransitionLoader] Load failed for " + _target_path)
			var failed_path: String = _target_path
			_finish_loading()
			load_failed.emit(failed_path)


func _finish_loading() -> void:
	_is_loading = false
	_overlay.visible = false
	set_process(false)


func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0.03, 0.05, 0.09, 0.96)
	add_child(_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(420.0, 80.0)
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	_status_label = Label.new()
	_status_label.text = tr(&"UI_LOADING_WORLD")
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_status_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.custom_minimum_size = Vector2(420.0, 24.0)
	vbox.add_child(_progress_bar)
