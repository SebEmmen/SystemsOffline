extends Node3D

signal puzzle_completed
signal puzzle_exited

@export_group("Puzzle Settings")
@export var required_powered_wires: Array[WirePuzzleStationary] = []
@export var required_connected_wires: Array[PuzzleWire] = []
@export var bridges: Array[PuzzleBridge] = []
@export var completion_delay: float = 1.0

var completed := false
var _exiting := false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	for bridge in bridges:
		if bridge != null:
			bridge.bridge_connected.connect(_on_bridge_connected)
			bridge.bridge_disconnected.connect(_on_bridge_disconnected)

	for wire in required_connected_wires:
		if wire != null:
			wire.wire_connected.connect(_on_wire_connected)
			wire.wire_disconnected.connect(_on_wire_disconnected)

	print("Engine puzzle initialized")
	print("Bridges: ", bridges.size())
	print("Required powered wires: ", required_powered_wires.size())
	print("Required connected wires: ", required_connected_wires.size())


# ------------------------------------------------ Connection signals

func _on_bridge_connected(_a: WireSocket, _b: WireSocket) -> void:
	check_puzzle_completion.call_deferred()


func _on_bridge_disconnected() -> void:
	check_puzzle_completion.call_deferred()


func _on_wire_connected(_socket: WireSocket) -> void:
	check_puzzle_completion.call_deferred()


func _on_wire_disconnected() -> void:
	check_puzzle_completion.call_deferred()


# ------------------------------------------------ Completion conditions

func _is_puzzle_correct() -> bool:
	print("--- Checking engine puzzle ---")

	if required_powered_wires.is_empty() and required_connected_wires.is_empty():
		print("ERROR: No required wires assigned!")
		return false

	var all_correct := true

	# Check all required stationary wires.
	for wire in required_powered_wires:
		if not is_instance_valid(wire):
			print("ERROR: Invalid stationary wire reference")
			all_correct = false
			continue

		print(wire.name, " | Powered: ", wire.is_lit)

		if not wire.is_lit:
			all_correct = false

	# Check all required draggable wires.
	for wire in required_connected_wires:
		if not is_instance_valid(wire):
			print("ERROR: Invalid draggable wire reference")
			all_correct = false
			continue

		var correctly_connected := (
			wire.is_plugged
			and wire.is_unlocked
			and is_instance_valid(wire.connected_socket)
		)

		if correctly_connected:
			correctly_connected = (
				wire.connected_socket.socket_id
				== wire.correct_socket_id
			)

		print(wire.name, " | Connected: ", correctly_connected)

		if not correctly_connected:
			all_correct = false

	print("Engine puzzle correct: ", all_correct)

	return all_correct


func check_puzzle_completion() -> void:
	if completed or _exiting or not _is_puzzle_correct():
		return

	completed = true

	await get_tree().create_timer(completion_delay).timeout

	if _exiting:
		return

	# Check again in case the player disconnected something.
	if not _is_puzzle_correct():
		completed = false
		return

	print("Engine wire puzzle completed!")

	_exiting = true
	puzzle_completed.emit()


# ------------------------------------------------ Exiting

func _unhandled_input(event: InputEvent) -> void:
	if _exiting:
		return

	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_exit_puzzle()


func _exit_puzzle() -> void:
	if _exiting:
		return

	_exiting = true
	puzzle_exited.emit()
