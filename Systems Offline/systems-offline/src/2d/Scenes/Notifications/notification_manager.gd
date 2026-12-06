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

var queue: Array = []
var busy := false

var dialogue_audio_player := AudioStreamPlayer.new()
var _first_dialogue_pending := false


func _ready() -> void:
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


func process_queue() -> void:
	if busy:
		return

	busy = true

	while not queue.is_empty():
		var entry: Dictionary = queue.pop_front()

		match entry["type"]:

			"subtitle":
				subtitle.emit(
					entry["text"],
					entry["speaker"],
					entry["duration"]
				)

				await get_tree().create_timer(
					entry["duration"], false
				).timeout

			"dialogue":
				await _play_dialogue(entry)

	busy = false


func _play_dialogue(entry: Dictionary) -> void:

	var delay: float = entry["delay"]

	if delay > 0.0:
		await get_tree().create_timer(
			delay, false
		).timeout

	dialogue_audio_player.stream = entry["audio"]

	if dialogue_audio_player.stream != null:
		dialogue_audio_player.play()

	for line in entry["messages"]:

		subtitle.emit(
			line[0],
			line[1],
			line[2]
		)

		await get_tree().create_timer(
			line[2], false
		).timeout

	if dialogue_audio_player.playing:
		await dialogue_audio_player.finished

	var completion_event: String = entry["completion_event"]

	if not completion_event.is_empty():

		QuestManager.record_event(completion_event)

		if completion_event == "engine_room_instructed":
			_first_dialogue_pending = false

		SaveManager.save_game()

	dialogue_finished.emit()
