
extends Node3D
class_name CommsMessagePuzzle

signal puzzle_solved
signal easter_egg_found

@export_group("Puzzle")
@export var puzzle_id: String = "comms_message_puzzle"

@export var correct_message: Array[String] = [
	"WNH",
	"TKSYS",
	"WTD"
]

@export var response_message: Array[String] = [
	"GTTO",
	"TDIO",
	"SUYC",
	"WAY"
]

@export_group("Coffee Easter Egg")
@export var easter_egg_enabled: bool = true

@export var easter_egg_message: Array[String] = [
	"WNH",
	"ILC",
	"WTD"
]

@export var easter_egg_response: Array[String] = [
	"ILC",
	"NCT",
	"TAM"
]

@export var easter_egg_feedback: String = (
	"At least we agree on coffee. "
	+ "I still need to explain what happened to the ship."
)

@export_group("Delivery")
@export var delivery_tube: MessageDeliveryTube
@export var response_delay: float = 4.0

var awaiting_response: bool = false


func _ready() -> void:
	if not is_instance_valid(delivery_tube):
		push_warning(
			"[CommsMessagePuzzle] Delivery tube not assigned."
		)
		return

	if not delivery_tube.message_sent.is_connected(
		_on_message_sent
	):
		delivery_tube.message_sent.connect(
			_on_message_sent
		)

	if not delivery_tube.response_collected.is_connected(
		_on_response_collected
	):
		delivery_tube.response_collected.connect(
			_on_response_collected
		)


# --------------------------------------------------
# OUTGOING MESSAGE
# --------------------------------------------------

func _on_message_sent(
	_tube_id: String,
	message: Array[String]
) -> void:

	if awaiting_response:
		return

	print(
		"[CommsMessagePuzzle] Checking message: ",
		" ".join(message)
	)

	# Correct puzzle solution.
	if message == correct_message:
		print("[CommsMessagePuzzle] Correct message!")

		await _send_response(response_message)
		return

	# Coffee Easter egg.
	if easter_egg_enabled and message == easter_egg_message:
		print("[CommsMessagePuzzle] Coffee Easter egg!")

		await _send_response(easter_egg_response)
		return

	# Valid message, but not a meaningful solution.
	_on_incorrect_message()


# --------------------------------------------------
# SEND RESPONSE
# --------------------------------------------------

func _send_response(
	response: Array[String]
) -> void:

	if not is_instance_valid(delivery_tube):
		return

	awaiting_response = true

	delivery_tube.set_awaiting_response(true)

	Notification.show_message(
		"Message sent. Waiting for a response...",
		true
	)

	await get_tree().create_timer(response_delay).timeout

	if not is_instance_valid(delivery_tube):
		awaiting_response = false
		return

	var received: bool = await delivery_tube.receive_message(
		response.duplicate()
	)

	if not received:
		push_warning(
			"[CommsMessagePuzzle] Failed to receive response."
		)

		Notification.show_message(
			"No response received. Try again.",
			true
		)

	# Always release the awaiting-response state.
	_reset_delivery_state()


# --------------------------------------------------
# INCORRECT MESSAGE
# --------------------------------------------------

func _on_incorrect_message() -> void:
	print(
		"[CommsMessagePuzzle] Valid message, "
		+ "but incorrect solution."
	)

	Notification.show_message(
		"Message sent. No response received. Try another message.",
		true
	)

	_reset_delivery_state()


# --------------------------------------------------
# RESET DELIVERY STATE
# --------------------------------------------------

func _reset_delivery_state() -> void:
	awaiting_response = false

	if is_instance_valid(delivery_tube):
		delivery_tube.set_awaiting_response(false)

	print(
		"[CommsMessagePuzzle] Delivery state reset."
	)


# --------------------------------------------------
# RESPONSE COLLECTED
# --------------------------------------------------

func _on_response_collected(
	message: Array[String]
) -> void:

	print(
		"[CommsMessagePuzzle] Response collected: ",
		" ".join(message)
	)

	_reset_delivery_state()

	# Handle the Easter egg.
	# This must never complete the puzzle.
	if message == easter_egg_response:
		print("[CommsMessagePuzzle] Easter egg discovered!")

		Notification.show_message(
			easter_egg_feedback,
			true
		)

		easter_egg_found.emit()
		return

	# Ignore any other unexpected response.
	if message != response_message:
		return

	# Complete the actual puzzle only once.
	if SaveManager.is_puzzle_completed(puzzle_id):
		return

	SaveManager.complete_puzzle(puzzle_id)
	SaveManager.save_game()

	puzzle_solved.emit()

	print("[CommsMessagePuzzle] Puzzle completed!")
