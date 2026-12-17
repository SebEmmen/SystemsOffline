extends Node

# Existing signals
signal notification(item_data: Variant)
signal drop_notification(item_data: Variant)
signal locked
signal message(text: String, top: bool)
signal hide_requested

# Dialogue signals
signal subtitle(text: String, speaker: String, duration: float)
signal dialogue_finished

@export_group("Debug")
@export var debug_skip_dialogue: bool = true

var queue: Array = []
var busy := false

var _skip_dialogue_requested: bool = false
var _dialogue_active: bool = false

var dialogue_audio_player := AudioStreamPlayer.new()
var _first_dialogue_pending := false


func _ready() -> void:
	dialogue_audio_player.bus = "Voices"
	dialogue_audio_player.process_mode = Node.PROCESS_MODE_PAUSABLE

	add_child(dialogue_audio_player)

	_connect_quest_signals.call_deferred()


func _connect_quest_signals() -> void:
	QuestManager.translation_available.connect(
		_on_translation_available
	)


# ==========================================
# STORY DIALOGUE
# ==========================================

func _on_translation_available() -> void:
	if _first_dialogue_pending:
		return

	if QuestManager.has_event("engine_room_instructed"):
		return

	_first_dialogue_pending = true

	dialogue_sequence(
		DialogueLines.First_Dialogue,
		DialogueLines.First_Dialogue_Audio,
		4.2,
		"engine_room_instructed"
	)


# ==========================================
# EXISTING NOTIFICATIONS
# ==========================================

func locked_notification() -> void:
	locked.emit()


func show_pickup_notification(item_data: Variant) -> void:
	notification.emit(item_data)


func show_drop_notification(item_data: Variant) -> void:
	drop_notification.emit(item_data)


func show_message(text: String, top: bool) -> void:
	message.emit(text, top)


func show_message_after_delay(
	text: String,
	top: bool,
	delay: float
) -> void:
	await get_tree().create_timer(delay).timeout

	show_message(text, top)


func hide_message() -> void:
	hide_requested.emit()


# ==========================================
# CHARACTER SUBTITLES
# ==========================================

func say(
	text: String,
	speaker: String = "PLAYER // COMMS",
	duration: float = 3.5
) -> void:

	queue.append({
		"type": "subtitle",
		"text": text,
		"speaker": speaker,
		"duration": duration
	})

	if not busy:
		process_queue()


func say_after_delay(
	text: String,
	delay: float,
	speaker: String = "PLAYER // COMMS",
	duration: float = 3.5
) -> void:

	await get_tree().create_timer(delay, false).timeout

	say(text, speaker, duration)


# ==========================================
# DIALOGUE SEQUENCES
# ==========================================

func dialogue_sequence(
	messages: Array,
	dialogue_audio: AudioStream,
	delay: float = 0.0,
	completion_event: String = ""
) -> void:

	queue.append({
		"type": "dialogue",
		"messages": messages,
		"audio": dialogue_audio,
		"delay": delay,
		"completion_event": completion_event
	})

	if not busy:
		process_queue()


# ==========================================
# QUEUE PROCESSING
# ==========================================

func process_queue() -> void:
	if busy:
		return

	busy = true

	while not queue.is_empty():
		var entry: Dictionary = queue.pop_front()

		# Reset skipping for every new entry.
		_skip_dialogue_requested = false
		_dialogue_active = true

		match entry["type"]:

			"subtitle":
				subtitle.emit(
					entry["text"],
					entry["speaker"],
					entry["duration"]
				)

				await _wait_dialogue(
					entry["duration"]
				)

				if _skip_dialogue_requested:
					_clear_subtitle()

			"dialogue":
				await _play_dialogue(entry)

		_dialogue_active = false
		_skip_dialogue_requested = false

	busy = false


# ==========================================
# PLAY DIALOGUE
# ==========================================

func _play_dialogue(entry: Dictionary) -> void:

	var delay: float = entry["delay"]

	# Initial dialogue delay can also be skipped.
	if delay > 0.0:
		await _wait_dialogue(delay)

	# Only start audio if the dialogue hasn't been skipped.
	if not _skip_dialogue_requested:

		dialogue_audio_player.stream = entry["audio"]

		if dialogue_audio_player.stream != null:
			dialogue_audio_player.play()

	# Play each subtitle.
	for line in entry["messages"]:

		if _skip_dialogue_requested:
			break

		subtitle.emit(
			line[0],
			line[1],
			line[2]
		)

		await _wait_dialogue(line[2])

	# Wait for the remaining audio, but allow skipping.
	while (
		dialogue_audio_player.playing
		and not _skip_dialogue_requested
	):
		await get_tree().process_frame

	# Stop audio and clear subtitles if skipped.
	if _skip_dialogue_requested:
		dialogue_audio_player.stop()
		_clear_subtitle()

		print("[Dialogue] Dialogue skipped")

	# ALWAYS execute completion logic,
	# even if the dialogue was skipped.
	var completion_event: String = entry["completion_event"]

	if not completion_event.is_empty():

		QuestManager.record_event(completion_event)

		if completion_event == "engine_room_instructed":
			_first_dialogue_pending = false

		SaveManager.save_game()

		print(
			"[Dialogue] Completion event: ",
			completion_event
		)

	dialogue_finished.emit()


# ==========================================
# SKIPPABLE DIALOGUE TIMER
# ==========================================

func _wait_dialogue(duration: float) -> void:
	var elapsed: float = 0.0

	while elapsed < duration:

		if _skip_dialogue_requested:
			return

		await get_tree().process_frame

		# Keep subtitles synchronized with paused audio.
		if not get_tree().paused:
			elapsed += get_process_delta_time()


# ==========================================
# CLEAR SUBTITLES
# ==========================================

func _clear_subtitle() -> void:
	subtitle.emit("", "", 0.0)


# ==========================================
# DEBUG DIALOGUE SKIPPING
# ==========================================

func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return

	if not debug_skip_dialogue:
		return

	if not _dialogue_active:
		return

	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_K:
				_skip_dialogue_requested = true

				dialogue_audio_player.stop()

				get_viewport().set_input_as_handled()

				print("[Dialogue] Skip requested")
