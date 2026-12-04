class_name EnginePuzzle
extends Control

signal puzzle_completed
signal puzzle_exited


@export_group("Starting Configuration")
@export var starting_slot_indices: Array[int] = [
	3, 5, 0, 4, 1, 2
]

@export var starting_rotations: Array[float] = [
	135.0, 45.0, 270.0, 90.0, 225.0, 315.0
]
@export_group("3D Completion Feedback")
@export var valid: Node3D
@export var invalid: Node3D

@export_group("Multitool")
@export var multitool_piece: Node3D
@export var piece_movement: Vector3 = Vector3(0, 0.3, 0)
@export var piece_duration: float = 3.0

@export_group("Camera Transition")
@export var transition_camera: Camera3D
@export var camera_duration: float = 0.7
@export var return_duration: float = 0.5

var _pan_tween: Tween
var _return_tween: Tween
var _panning := false
var _pan_cancelled := false
var _active := false
var _completion_sequence_running := false
var _upgrade_home := Vector3.ZERO
var _upgrade_home_set := false
var _camera_original_transform: Transform3D
var _camera_original_top_level := false
var _camera_original_fov := 75.0
var _previous_camera: Camera3D

@export_group("Inspection")
@export var inspect_component: InspectComponent
@export var upgrade_item_id: String = "strength_upgrade"
@export var reveal_delay: float = 0.2

@export_group("Puzzle Progress")
@export var puzzle_id: String = "engine_upgrade"

@export_group("Completion Feedback")
@export var completion_panel: Control
@export var completion_label: Label
@export var completion_sound: AudioStreamPlayer
@export var completion_flash_count: int = 3
@export var completion_flash_duration: float = 0.25
@export var completion_green := Color(0.3, 1.0, 0.6)

@export_group("Puzzle Components")
@export var rings: Array[EngineRing] = []
@export var slots: Array[EngineSlot] = []
@export var dots: Array[EngineDot] = []

@export_group("Settings")
@export var connection_distance: float = 6.0
@export var completion_delay: float = 1.0

var selected_ring: EngineRing
var completed := false
var _swapping := false
var _completion_pending := false

var start_dot: EngineDot
var end_dot: EngineDot


func _ready() -> void:
	if completion_panel:
		completion_panel.hide()
	for dot in dots:
		if dot.is_start:
			start_dot = dot
		if dot.is_end:
			end_dot = dot
	for ring in rings:
		ring.clicked.connect(_on_ring_clicked)
		ring.rotation_changed.connect(recalculate_power)
	_assign_initial_slots()
	_set_interaction(false)
	if is_instance_valid(inspect_component):
		inspect_component.monitor_entered.connect(activate)
		inspect_component.monitor_exited.connect(deactivate)
	else:
		push_warning("[EnginePuzzle] InspectComponent not assigned")
	_initialize_3d_state.call_deferred()
	if SaveManager.is_puzzle_completed(puzzle_id):
		_restore_completed_state()
	else:
		recalculate_power()


func _initialize_3d_state() -> void:
	if is_instance_valid(multitool_piece) and not _upgrade_home_set:
		_upgrade_home = multitool_piece.global_position
		_upgrade_home_set = true
	_set_completion_meshes(completed)
	_set_upgrade_available(completed and not SaveManager.is_multitool_part_complete(upgrade_item_id))
	if completed and is_instance_valid(multitool_piece) and multitool_piece.visible:
		multitool_piece.global_position = _upgrade_home + piece_movement
	print("[EnginePuzzle] Ready | valid=", valid, " | upgrade=", multitool_piece, " | camera=", transition_camera, " | inspect=", inspect_component)
	if is_instance_valid(inspect_component) and inspect_component.monitor_active:
		activate()


func _set_completion_meshes(solved: bool) -> void:
	if is_instance_valid(valid):
		valid.visible = solved
		# Your model has a Valid mesh inside a parent also named Valid.
		var parent := valid.get_parent() as Node3D
		if solved and parent != null and parent.name == valid.name:
			parent.show()
		if solved:
			for child in valid.get_children():
				if child is MeshInstance3D and child.name == valid.name:
					child.show()
			print("[EnginePuzzle] Valid visible in tree: ", valid.is_visible_in_tree())
			if not valid.is_visible_in_tree():
				push_warning("[EnginePuzzle] Valid has a hidden ancestor")
	else:
		push_warning("[EnginePuzzle] Valid node not assigned")
	if is_instance_valid(invalid):
		invalid.visible = not solved


func _set_upgrade_available(
	available: bool,
	interactable: bool = true
) -> void:

	if not is_instance_valid(multitool_piece):
		push_warning("[EnginePuzzle] Multitool piece missing!")
		return

	if SaveManager.is_multitool_part_complete(upgrade_item_id):
		available = false

	multitool_piece.visible = available

	# Update the pickup component.
	if "can_interact" in multitool_piece:
		multitool_piece.set(
			"can_interact",
			available and interactable
		)

	# Also update the actual physical model.
	if "object_ref" in multitool_piece:
		var model := multitool_piece.get("object_ref") as Node3D

		if is_instance_valid(model):
			model.visible = available

	print("[EnginePuzzle] Upgrade available: ", available)
	print("[EnginePuzzle] Upgrade visible: ",
		multitool_piece.is_visible_in_tree()
	)


func activate() -> void:
	_active = true
	print("[EnginePuzzle] ACTIVATED")
	if not completed and not _swapping:
		_set_interaction(true)
		recalculate_power()


func deactivate() -> void:
	_active = false
	cancel_pan()
	_set_interaction(false)
	if selected_ring:
		selected_ring.set_selected(false)
		selected_ring = null


func is_completion_sequence_running() -> bool:
	return _completion_sequence_running or _panning


func debug_complete() -> void:
	if not OS.is_debug_build() or not _active or is_completion_sequence_running() or _swapping:
		return
	if completed:
		# Replay only the reveal; never grant or recreate a collected item.
		_set_completion_meshes(true)
		if is_instance_valid(multitool_piece) and not SaveManager.is_multitool_part_complete(upgrade_item_id):
			_set_upgrade_available(true, false)
			await pan_to_multitool_piece()
			_set_upgrade_available(true)
		return
	_complete_puzzle()


func reset_puzzle() -> void:
	if completed or _swapping or not _active:
		return

	if selected_ring:
		selected_ring.set_selected(false)
		selected_ring = null

	_assign_initial_slots()
	_set_interaction(_active and not completed)
	recalculate_power()
# ---------------------------------
# INITIAL RING PLACEMENT
# ---------------------------------

func _assign_initial_slots() -> void:
	if starting_slot_indices.size() != rings.size():
		push_error("Incorrect number of starting slot indices")
		return

	if starting_rotations.size() != rings.size():
		push_error("Incorrect number of starting rotations")
		return

	var used_slots: Array[int] = []

	for slot_index in starting_slot_indices:
		if slot_index < 0 or slot_index >= slots.size():
			push_error("Invalid starting slot index")
			return

		if used_slots.has(slot_index):
			push_error("Duplicate starting slot index")
			return

		used_slots.append(slot_index)

	for slot in slots:
		slot.occupied_ring = null

	for i in range(rings.size()):
		var ring := rings[i]
		var slot := slots[starting_slot_indices[i]]

		# Assign ring to slot
		ring.current_slot = slot
		slot.occupied_ring = ring

		# Set starting position
		ring.global_position = slot.global_position

		# Set starting rotation
		ring.rotation_degrees = starting_rotations[i]

		ring.set_selected(false)

# ---------------------------------
# SELECTION AND SWAPPING
# ---------------------------------

func _on_ring_clicked(ring: EngineRing) -> void:
	if completed or _swapping or not _active:
		return

	if selected_ring == null:
		selected_ring = ring
		ring.set_selected(true)
		return

	if selected_ring == ring:
		ring.set_selected(false)
		selected_ring = null
		return

	var first_ring := selected_ring

	first_ring.set_selected(false)
	selected_ring = null

	await _swap_rings(first_ring, ring)


func _swap_rings(
	first: EngineRing,
	second: EngineRing
) -> void:
	var first_slot := first.current_slot
	var second_slot := second.current_slot

	if first_slot == null or second_slot == null:
		return

	_swapping = true
	_set_interaction(false)

	first_slot.occupied_ring = second
	second_slot.occupied_ring = first

	first.move_to_slot(second_slot)
	second.move_to_slot(first_slot)

	recalculate_power()

	while first.is_moving or second.is_moving:
		await get_tree().process_frame

	_swapping = false
	_set_interaction(_active and not completed)

	recalculate_power()


func _set_interaction(value: bool) -> void:
	for ring in rings:
		ring.interaction_enabled = value


# ---------------------------------
# CONNECTION DETECTION
# ---------------------------------

func _find_connected_dot(
	endpoint: Vector2
) -> EngineDot:
	var nearest_dot: EngineDot
	var nearest_distance := connection_distance

	for dot in dots:
		var distance := endpoint.distance_to(
			dot.global_position
		)

		if distance <= nearest_distance:
			nearest_distance = distance
			nearest_dot = dot

	return nearest_dot


func _get_connections(ring: EngineRing) -> Array:
	if ring.is_moving:
		return [null, null]

	if ring.current_slot == null:
		return [null, null]

	if ring.current_slot.is_extra_slot:
		return [null, null]

	var endpoints := ring.get_endpoints()

	return [
		_find_connected_dot(endpoints[0]),
		_find_connected_dot(endpoints[1])
	]


# ---------------------------------
# POWER PROPAGATION
# ---------------------------------

func recalculate_power() -> void:
	if completed or start_dot == null:
		return

	var powered_dots: Dictionary = {}
	var powered_rings: Dictionary = {}
	var connections: Dictionary = {}

	for ring in rings:
		connections[ring] = _get_connections(ring)

	var queue: Array[EngineDot] = [start_dot]

	powered_dots[start_dot] = true

	while not queue.is_empty():
		var current: EngineDot = queue.pop_front()

		for ring in rings:
			var connection: Array = connections[ring]

			var dot_a: EngineDot = connection[0]
			var dot_b: EngineDot = connection[1]

			if current != dot_a and current != dot_b:
				continue

			powered_rings[ring] = true

			for connected_dot in connection:
				if connected_dot == null:
					continue

				if powered_dots.has(connected_dot):
					continue

				powered_dots[connected_dot] = true
				queue.append(connected_dot)

	# Update dot visuals
	for dot in dots:
		dot.set_powered(powered_dots.has(dot))

	# Update connector visuals
	for ring in rings:
		var powered := powered_rings.has(ring)
		ring.set_powered(powered, powered)

	_check_completion()


# ---------------------------------
# PUZZLE COMPLETION
# ---------------------------------

func _is_solved() -> bool:
	if end_dot == null or not end_dot.powered:
		return false

	for dot in dots:
		if dot.required_for_completion and not dot.powered:
			return false

	return true


func _check_completion() -> void:
	if completed or _completion_pending or _swapping or not _active:
		return
	if not _is_solved():
		return
	_completion_pending = true
	await get_tree().create_timer(completion_delay).timeout
	_completion_pending = false
	if _active and _is_solved() and not _swapping:
		_complete_puzzle()


func _complete_puzzle() -> void:
	if completed:
		return

	completed = true
	_completion_sequence_running = true

	_set_interaction(false)

	if selected_ring:
		selected_ring.set_selected(false)
		selected_ring = null

	SaveManager.complete_puzzle(puzzle_id)

	_set_completion_meshes(true)

	if completion_sound:
		completion_sound.play()

	var upgrade_available := (
		is_instance_valid(multitool_piece)
		and not SaveManager.is_multitool_part_complete(
			upgrade_item_id
		)
	)

	if upgrade_available:
		_set_upgrade_available(true, false)

		if _active:
			await pan_to_multitool_piece()

		if is_instance_valid(multitool_piece):
			if not SaveManager.is_multitool_part_complete(
				upgrade_item_id
			):
				if _upgrade_home_set:
					multitool_piece.global_position = (
						_upgrade_home + piece_movement
					)

				_set_upgrade_available(true)

	_completion_sequence_running = false

	SaveManager.save_game()

	puzzle_completed.emit()

	if is_instance_valid(inspect_component):
		if inspect_component.monitor_active:
			inspect_component.exit_monitor()

	print("[EnginePuzzle] Completion sequence finished")


func _play_completion_animation() -> void:
	var powered_visuals: Array[CanvasItem] = []

	# Collect powered dots.
	for dot in dots:
		if dot.powered:
			powered_visuals.append(dot)

	# Collect powered connectors.
	for ring in rings:
		var connections := _get_connections(ring)

		var ring_powered := false

		for dot in connections:
			if dot != null and dot.powered:
				ring_powered = true
				break

		if not ring_powered:
			continue

		if ring.connector_a:
			powered_visuals.append(ring.connector_a)

		if ring.connector_b:
			powered_visuals.append(ring.connector_b)

	if powered_visuals.is_empty():
		return

	var original_colors: Dictionary = {}

	for visual in powered_visuals:
		original_colors[visual] = visual.modulate

	var tween := create_tween().set_parallel(true)

	for i in range(completion_flash_count):
		# Increase brightness.

		for visual in powered_visuals:
			tween.tween_property(
				visual,
				"modulate",
				completion_green * Color(2.0, 2.0, 2.0, 1.0),
				completion_flash_duration
			)

		# Return to original powered color.
		tween.chain()

		for visual in powered_visuals:
			tween.tween_property(
				visual,
				"modulate",
				original_colors[visual],
				completion_flash_duration
			)

		if i < completion_flash_count - 1:
			tween.chain()

	await tween.finished

func _show_completion_panel() -> void:
	if not completion_panel:
		return

	if completion_label:
		completion_label.text = (
			"ENGINE CONNECTION ESTABLISHED\n\n"
			+ "STRENGTH UPGRADE AVAILABLE"
		)

	completion_panel.show()
	completion_panel.modulate.a = 0.0

	var tween := create_tween()

	tween.tween_property(
		completion_panel,
		"modulate:a",
		1.0,
		0.5
	)

	await tween.finished

func _restore_completed_state() -> void:
	completed = true

	_set_interaction(false)

	for ring in rings:
		ring.hide()

	for dot in dots:
		dot.set_powered(true)

	if completion_label:
		completion_label.text = (
			"ENGINE CONNECTION ESTABLISHED\n\n"
			+ "SYSTEM ONLINE"
		)

	if completion_panel:
		completion_panel.show()
		completion_panel.modulate.a = 1.0

func pan_to_multitool_piece() -> void:
	if _panning:
		return

	if not is_instance_valid(multitool_piece):
		push_error("[EnginePuzzle] Multitool piece not assigned!")
		return

	if not is_instance_valid(transition_camera):
		push_error("[EnginePuzzle] Transition camera not assigned!")
		return

	var inspect_camera := get_tree().root.get_camera_3d()

	if inspect_camera == null or inspect_camera == transition_camera:
		push_error("[EnginePuzzle] No valid inspect camera!")
		return

	multitool_piece.visible = true

	_panning = true
	_pan_cancelled = false

	# Store camera properties.
	_previous_camera = inspect_camera
	_camera_original_transform = transition_camera.transform
	_camera_original_top_level = transition_camera.top_level
	_camera_original_fov = transition_camera.fov

	var start_transform := inspect_camera.global_transform.orthonormalized()
	var target_transform := transition_camera.global_transform.orthonormalized()

	var start_fov := inspect_camera.fov
	var target_fov := transition_camera.fov

	# Start from the inspection camera.
	transition_camera.top_level = true
	transition_camera.global_transform = start_transform
	transition_camera.fov = start_fov
	transition_camera.make_current()

	# Calculate the multitool destination.
	if not _upgrade_home_set:
		_upgrade_home = multitool_piece.global_position
		_upgrade_home_set = true

	var piece_target := _upgrade_home + piece_movement

	# Pan towards the multitool.
	_pan_tween = create_tween()
	_pan_tween.set_parallel(true)
	_pan_tween.set_trans(Tween.TRANS_QUAD)
	_pan_tween.set_ease(Tween.EASE_IN_OUT)

	_pan_tween.tween_property(
		transition_camera,
		"global_transform",
		target_transform,
		camera_duration
	)

	_pan_tween.tween_property(
		transition_camera,
		"fov",
		target_fov,
		camera_duration
	)

	# Animate the multitool out of its holder.
	_pan_tween.tween_property(
		multitool_piece,
		"global_position",
		piece_target,
		piece_duration
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await _pan_tween.finished

	# Return to the inspection camera.
	if not _pan_cancelled:
		_return_tween = create_tween()
		_return_tween.set_parallel(true)
		_return_tween.set_trans(Tween.TRANS_QUAD)
		_return_tween.set_ease(Tween.EASE_IN_OUT)

		_return_tween.tween_property(
			transition_camera,
			"global_transform",
			start_transform,
			return_duration
		)

		_return_tween.tween_property(
			transition_camera,
			"fov",
			start_fov,
			return_duration
		)

		await _return_tween.finished

	_restore_camera()

	_panning = false


func _restore_camera() -> void:
	if not is_instance_valid(transition_camera):
		return
	if transition_camera.current and is_instance_valid(_previous_camera) and _previous_camera.is_inside_tree():
		_previous_camera.make_current()
	transition_camera.top_level = _camera_original_top_level
	transition_camera.transform = _camera_original_transform
	transition_camera.fov = _camera_original_fov


func cancel_pan() -> void:
	if not _panning:
		return

	_pan_cancelled = true

	if _pan_tween and _pan_tween.is_valid():
		_pan_tween.custom_step(9999.0)

	if _return_tween and _return_tween.is_valid():
		_return_tween.custom_step(9999.0)


func _exit_tree() -> void:
	if _panning:
		_pan_cancelled = true
		if _pan_tween and _pan_tween.is_valid():
			_pan_tween.kill()
		if _return_tween and _return_tween.is_valid():
			_return_tween.kill()
		_restore_camera()
		_panning = false
