extends CanvasLayer

signal loading_started(scene_path: String)
signal loading_finished(scene_path: String)
signal loading_failed(scene_path: String)

@export_group("Settings")
@export var fade_duration: float = 0.4
@export var progress_speed: float = 150.0
@export var minimum_loading_time: float = 0.8

@export_group("Node References")
@export var background: ColorRect
@export var content: Control
@export var progress_bar: ProgressBar
@export var loading_label: Label

var _is_loading: bool = false
var _scene_path: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	hide()


func is_loading() -> bool:
	return _is_loading


# --------------------------------------------------
# LOAD SCENE
# --------------------------------------------------

func load_scene(
	scene_path: String,
	preloaded_scene: PackedScene = null,
	keep_visible: bool = false
) -> bool:

	if _is_loading:
		return false

	if not _validate_references():
		return false

	_is_loading = true
	_scene_path = scene_path

	progress_bar.value = 0.0
	loading_label.text = "LOADING... 0%"

	background.modulate.a = 0.0
	content.modulate.a = 0.0

	show()

	loading_started.emit(scene_path)

	var start_time := Time.get_ticks_msec()

	await _fade(1.0)

	var packed_scene := preloaded_scene

	# Use an existing preloaded scene if available.
	if packed_scene == null:

		var load_error := ResourceLoader.load_threaded_request(
			scene_path
		)

		if load_error != OK:
			await _handle_error()
			return false

		while true:
			var progress: Array = []

			var status := ResourceLoader.load_threaded_get_status(
				scene_path,
				progress
			)

			match status:

				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					if not progress.is_empty():
						var target := float(progress[0]) * 100.0

						_update_progress(
							move_toward(
								progress_bar.value,
								target,
								progress_speed * get_process_delta_time()
							)
						)

				ResourceLoader.THREAD_LOAD_LOADED:
					packed_scene = ResourceLoader.load_threaded_get(
						scene_path
					) as PackedScene

					break

				ResourceLoader.THREAD_LOAD_FAILED, \
				ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
					await _handle_error()
					return false

			await get_tree().process_frame

	if packed_scene == null:
		await _handle_error()
		return false

	# Smoothly complete the loading bar.
	while progress_bar.value < 100.0:
		_update_progress(
			move_toward(
				progress_bar.value,
				100.0,
				progress_speed * get_process_delta_time()
			)
		)

		await get_tree().process_frame

	var elapsed := (
		Time.get_ticks_msec() - start_time
	) / 1000.0

	if elapsed < minimum_loading_time:
		await get_tree().create_timer(
			minimum_loading_time - elapsed
		).timeout

	loading_label.text = "INITIALIZING..."

	# Render the completed loading screen.
	await get_tree().process_frame
	await get_tree().process_frame

	var scene_error := get_tree().change_scene_to_packed(
		packed_scene
	)

	if scene_error != OK:
		await _handle_error()
		return false

	await get_tree().scene_changed

	if not keep_visible:
		await finish_loading()

	return true


# --------------------------------------------------
# UPDATE PROGRESS
# --------------------------------------------------

func _update_progress(value: float) -> void:
	progress_bar.value = value

	loading_label.text = "LOADING... %d%%" % int(value)


# --------------------------------------------------
# FINISH LOADING
# --------------------------------------------------

func finish_loading() -> void:
	if not _is_loading:
		return

	_update_progress(100.0)

	loading_label.text = "READY"

	await get_tree().process_frame
	await get_tree().process_frame

	await _fade(0.0)

	hide()

	_is_loading = false

	loading_finished.emit(_scene_path)


# --------------------------------------------------
# FADE
# --------------------------------------------------

func _fade(target_alpha: float) -> void:
	var tween := create_tween()

	tween.set_parallel(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	tween.tween_property(
		background,
		"modulate:a",
		target_alpha,
		fade_duration
	)

	tween.tween_property(
		content,
		"modulate:a",
		target_alpha,
		fade_duration
	)

	await tween.finished


# --------------------------------------------------
# ERROR HANDLING
# --------------------------------------------------

func _handle_error() -> void:
	push_error(
		"[LoadingScreen] Failed to load: " + _scene_path
	)

	loading_label.text = "LOADING FAILED"

	await get_tree().create_timer(1.5).timeout
	await _fade(0.0)

	hide()

	_is_loading = false

	loading_failed.emit(_scene_path)


func _validate_references() -> bool:
	if not is_instance_valid(background):
		push_error("[LoadingScreen] Background not assigned!")
		return false

	if not is_instance_valid(content):
		push_error("[LoadingScreen] Content not assigned!")
		return false

	if not is_instance_valid(progress_bar):
		push_error("[LoadingScreen] ProgressBar not assigned!")
		return false

	if not is_instance_valid(loading_label):
		push_error("[LoadingScreen] LoadingLabel not assigned!")
		return false

	return true
