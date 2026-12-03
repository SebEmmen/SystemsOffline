
extends Node

signal scene_loaded(path: String)
signal scene_load_failed(path: String)

var requested_scenes: Dictionary = {}
var loaded_scenes: Dictionary = {}
var failed_scenes: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func preload_scene(path: String) -> void:
	if loaded_scenes.has(path):
		return

	if requested_scenes.has(path):
		return

	failed_scenes.erase(path)

	var error := ResourceLoader.load_threaded_request(
		path,
		"PackedScene",
		false
	)

	if error != OK:
		failed_scenes[path] = true
		push_error("SceneLoader: Could not request " + path)
		scene_load_failed.emit(path)
		return

	requested_scenes[path] = Time.get_ticks_msec()

	print("[SceneLoader] Started loading: ", path)


func _process(_delta: float) -> void:
	for path in requested_scenes.keys():
		var status := ResourceLoader.load_threaded_get_status(path)

		match status:
			ResourceLoader.THREAD_LOAD_LOADED:
				var scene := ResourceLoader.load_threaded_get(path) as PackedScene

				var duration: float = (
					Time.get_ticks_msec() - requested_scenes[path]
				) / 1000.0

				requested_scenes.erase(path)

				if scene == null:
					failed_scenes[path] = true
					scene_load_failed.emit(path)
					continue

				loaded_scenes[path] = scene

				print(
					"[SceneLoader] Loaded: ",
					path,
					" in ",
					duration,
					" seconds"
				)

				scene_loaded.emit(path)

			ResourceLoader.THREAD_LOAD_FAILED, \
			ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				requested_scenes.erase(path)
				failed_scenes[path] = true

				push_error("SceneLoader: Loading failed: " + path)
				scene_load_failed.emit(path)


func is_scene_loaded(path: String) -> bool:
	return loaded_scenes.has(path)


func has_failed(path: String) -> bool:
	return failed_scenes.has(path)


func get_loaded_scene(path: String) -> PackedScene:
	return loaded_scenes.get(path) as PackedScene


func get_loading_progress(path: String) -> float:
	if loaded_scenes.has(path):
		return 1.0

	if not requested_scenes.has(path):
		return 0.0

	var progress: Array = []

	ResourceLoader.load_threaded_get_status(path, progress)

	if progress.is_empty():
		return 0.0

	return float(progress[0])


func release_scene(path: String) -> void:
	loaded_scenes.erase(path)
	failed_scenes.erase(path)

	print("[SceneLoader] Released: ", path)


func clear_cache() -> void:
	loaded_scenes.clear()
	failed_scenes.clear()
