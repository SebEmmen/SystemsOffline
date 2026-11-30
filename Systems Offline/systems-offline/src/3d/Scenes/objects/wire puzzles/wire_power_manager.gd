
class_name WirePowerManager
extends Node

var stationary_wires: Array[WirePuzzleStationary] = []
var bridges: Array[PuzzleBridge] = []
var sockets: Array[WireSocket] = []


func _ready() -> void:
	# Wait until all puzzle nodes have finished their _ready().
	call_deferred("_initialize")


func _initialize() -> void:
	for node in get_tree().get_nodes_in_group("stationary_wires"):
		if node is WirePuzzleStationary and node.get_viewport() == get_viewport():
			stationary_wires.append(node)

	for node in get_tree().get_nodes_in_group("wire_sockets"):
		if node is WireSocket and node.get_viewport() == get_viewport():
			sockets.append(node)

	for node in get_tree().get_nodes_in_group("puzzle_bridges"):
		if node is PuzzleBridge and node.get_viewport() == get_viewport():
			bridges.append(node)

			node.bridge_connected.connect(_on_bridge_connected)
			node.bridge_disconnected.connect(_on_bridge_disconnected)

	recalculate_power()


func _on_bridge_connected(
	_socket_a: WireSocket,
	_socket_b: WireSocket
) -> void:
	recalculate_power()


func _on_bridge_disconnected() -> void:
	recalculate_power()


func recalculate_power() -> void:
	var powered_wires: Dictionary = {}
	var powered_bridges: Dictionary = {}

	# STEP 1:
	# Find all original power sources.
	for wire in stationary_wires:
		if wire.core_on_by_default:
			powered_wires[wire] = true

	# STEP 2:
	# Propagate electricity through connected bridges.
	var changed := true

	while changed:
		changed = false

		for bridge in bridges:
			if not bridge.is_bridged:
				continue

			var socket_a := bridge.connected_socket_1
			var socket_b := bridge.connected_socket_2

			if socket_a == null or socket_b == null:
				continue

			var wire_a := socket_a.connected_wire_segment
			var wire_b := socket_b.connected_wire_segment

			if wire_a == null or wire_b == null:
				continue

			var a_powered := powered_wires.has(wire_a)
			var b_powered := powered_wires.has(wire_b)

			# Neither side has electricity.
			if not a_powered and not b_powered:
				continue

			# At least one side has electricity.
			powered_bridges[bridge] = true

			if not a_powered:
				powered_wires[wire_a] = true
				changed = true

			if not b_powered:
				powered_wires[wire_b] = true
				changed = true

	# STEP 3:
	# Apply the calculated power states to the wires.
	for wire in stationary_wires:
		wire.set_powered(powered_wires.has(wire))

	# STEP 4:
	# Apply the calculated power states to the bridges.
	for bridge in bridges:
		bridge.set_powered(powered_bridges.has(bridge))

	# STEP 5:
	# Update the socket lights.
	for socket in sockets:
		var wire := socket.connected_wire_segment

		socket.set_powered(
			wire != null and powered_wires.has(wire)
		)
