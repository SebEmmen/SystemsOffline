extends Node3D

signal puzzle_completed
signal puzzle_exited

@export_group("Puzzle Settings")
@export var required_powered_wires: Array[WirePuzzleStationary] = []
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

	print("Bridges: ", bridges.size())
	print("Required powered wires: ", required_powered_wires.size())


## Group members that live in the same viewport as this puzzle.
func _my_nodes(group: StringName) -> Array:
	return get_tree().get_nodes_in_group(group).filter(
		func(n): return n.get_viewport() == get_viewport()
	)


func _on_bridge_connected(_a: WireSocket, _b: WireSocket) -> void:
	check_puzzle_completion.call_deferred()


func _on_bridge_disconnected() -> void:
	check_puzzle_completion.call_deferred()


func _is_puzzle_correct() -> bool:
	print("--- Checking lab puzzle ---")

	if required_powered_wires.is_empty():
		print("ERROR: No required wires assigned!")
		return false

	var all_powered := true

	for wire in required_powered_wires:
		if not is_instance_valid(wire):
			print("ERROR: Invalid wire reference")
			all_powered = false
			continue

		print(wire.name, " | Powered: ", wire.is_lit)

		if not wire.is_lit:
			all_powered = false

	print("Puzzle correct: ", all_powered)

	return all_powered


func check_puzzle_completion() -> void:
	if completed or _exiting or not _is_puzzle_correct():
		return

	completed = true

	await get_tree().create_timer(completion_delay).timeout

	if _exiting:
		return

	# Check again in case the player unplugged a bridge.
	if not _is_puzzle_correct():
		completed = false
		return

	print("Lab wire puzzle completed!")

	_exiting = true
	puzzle_completed.emit()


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
