extends Node

# Existing signals
signal notification(item_data: Variant)
signal drop_notification(item_data: Variant)
signal locked
signal message(text: String, top: bool)
signal hide_requested  # Renamed from 'hide' to avoid engine conflict

# New subtitle signal
signal subtitle(text: String, speaker: String, duration: float)

var queue: Array = []
var busy = false
var dialogue_audio_player = AudioStreamPlayer.new()

# -------------------------------
# EXISTING NOTIFICATIONS
# -------------------------------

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
	hide_requested.emit()  # Updated to emit the new signal name


# -------------------------------
# CHARACTER SUBTITLES
# -------------------------------

func say(
	text: String,
	speaker: String = "PLAYER // COMMS",
	duration: float = 3.5
) -> void:
	queue.append([text, speaker, duration])
	if not busy:
		process_queue()


func say_after_delay(
	text: String,
	delay: float,
	speaker: String = "PLAYER // COMMS",
	duration: float = 3.5
) -> void:
	await get_tree().create_timer(delay).timeout
	say(text, speaker, duration)


func dialogue_sequence(
	messages: Array, 
	dialogue_audio: AudioStream,
	delay: float = 0.0
) -> void:
	dialogue_audio_player.stream = dialogue_audio
	add_child(dialogue_audio_player)
	await get_tree().create_timer(delay).timeout
	dialogue_audio_player.play()
	for entry in messages:
		say(entry[0], entry[1], entry[2])


func process_queue() -> void:
	busy = true
	while not queue.is_empty():
		var entry = queue.pop_front()
		subtitle.emit(entry[0], entry[1], entry[2])
		await get_tree().create_timer(entry[2]).timeout
	busy = false
