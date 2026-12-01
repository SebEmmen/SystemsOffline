class_name WirePowerManager
extends Node

var stationary_wires: Array[WirePuzzleStationary] = []
var bridges: Array[PuzzleBridge] = []
var sockets: Array[WireSocket] = []
var puzzle_wires: Array[PuzzleWire] = []


func _ready() -> void:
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

	# NEW: Register draggable wires.
	for node in get_tree().get_nodes_in_group("puzzle_wires"):
		if node is PuzzleWire and node.get_viewport() == get_viewport():
			puzzle_wires.append(node)

			node.wire_connected.connect(_on_wire_connected)
			node.wire_disconnected.connect(_on_wire_disconnected)

	recalculate_power()


func _on_bridge_connected(
	_socket_a: WireSocket,
	_socket_b: WireSocket
) -> void:
	recalculate_power()


func _on_bridge_disconnected() -> void:
	recalculate_power()


func _on_wire_connected(_socket: WireSocket) -> void:
	recalculate_power()


func _on_wire_disconnected() -> void:
	recalculate_power()


func recalculate_power() -> void:
	var powered_wires: Dictionary = {}
	var powered_bridges: Dictionary = {}
	var powered_sockets: Dictionary = {}

	# STEP 1:
	# Find all original stationary power sources.
	for wire in stationary_wires:
		if wire.core_on_by_default:
			powered_wires[wire] = true

	# STEP 2:
	# Find power supplied by connected draggable wires.
	for wire in puzzle_wires:
		if not wire.is_plugged:
			continue

		var socket := wire.connected_socket

		if socket == null:
			continue

		powered_sockets[socket] = true

		# A draggable wire can also supply a stationary wire.
		if socket.connected_wire_segment != null:
			powered_wires[socket.connected_wire_segment] = true

	# STEP 3:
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

			var a_powered := (
				powered_sockets.has(socket_a)
				or (wire_a != null and powered_wires.has(wire_a))
			)

			var b_powered := (
				powered_sockets.has(socket_b)
				or (wire_b != null and powered_wires.has(wire_b))
			)

			# Neither side has electricity.
			if not a_powered and not b_powered:
				continue

			# The bridge receives electricity.
			powered_bridges[bridge] = true

			if not powered_sockets.has(socket_a):
				powered_sockets[socket_a] = true
				changed = true

			if not powered_sockets.has(socket_b):
				powered_sockets[socket_b] = true
				changed = true

			if wire_a != null and not powered_wires.has(wire_a):
				powered_wires[wire_a] = true
				changed = true

			if wire_b != null and not powered_wires.has(wire_b):
				powered_wires[wire_b] = true
				changed = true

	# STEP 4:
	# Apply power states to stationary wires.
	for wire in stationary_wires:
		wire.set_powered(powered_wires.has(wire))

	# STEP 5:
	# Apply power states to bridges.
	for bridge in bridges:
		bridge.set_powered(powered_bridges.has(bridge))

	# STEP 6:
	# Update all socket lights.
	for socket in sockets:
		var wire := socket.connected_wire_segment

		var powered := (
			powered_sockets.has(socket)
			or (wire != null and powered_wires.has(wire))
		)

		socket.set_powered(powered)
