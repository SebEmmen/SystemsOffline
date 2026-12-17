
extends Node3D
class_name CommsMessagePuzzle

signal puzzle_solved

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
# CHECK OUTGOING MESSAGE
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

	if message != correct_message:
		_on_incorrect_message()
		return

	awaiting_response = true

	delivery_tube.set_awaiting_response(true)

	print(
		"[CommsMessagePuzzle] Correct message sent!"
	)

	Notification.show_message(
		"Message sent. Waiting for a response...",
		true
	)

	await get_tree().create_timer(response_delay).timeout

	if not is_instance_valid(delivery_tube):
		awaiting_response = false
		return

	var received: bool = await delivery_tube.receive_message(
		response_message.duplicate()
	)

	if not received:
		push_warning(
			"[CommsMessagePuzzle] Failed to receive response."
		)

	delivery_tube.set_awaiting_response(false)

	awaiting_response = false


# --------------------------------------------------
# INCORRECT MESSAGE
# --------------------------------------------------

func _on_incorrect_message() -> void:
	print(
		"[CommsMessagePuzzle] Incorrect message."
	)

	Notification.show_message(
		"Message sent.",
		true
	)


# --------------------------------------------------
# RESPONSE COLLECTED
# --------------------------------------------------

func _on_response_collected(
	message: Array[String]
) -> void:

	if message != response_message:
		return

	print(
		"[CommsMessagePuzzle] Response collected: ",
		" ".join(message)
	)

	if SaveManager.is_puzzle_completed(puzzle_id):
		return

	SaveManager.complete_puzzle(puzzle_id)
	SaveManager.save_game()

	puzzle_solved.emit()

	print(
		"[CommsMessagePuzzle] Puzzle completed!"
	)
