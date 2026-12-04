extends Control

signal solved
signal puzzle_exited

@export_group("Puzzle")
@export var correct_code: String = "25124"
@export var power_puzzle_id: String = "lab"
@export var completion_puzzle_id: String = "laboratory_upgrade"

@export_group("Multitool")
@export var multitool_piece: Node3D
@export var piece_movement: Vector3 = Vector3(0, 0.3, 0)
@export var piece_duration: float = 3.0

@export_group("Camera Transition")
@export var transition_camera: Camera3D
@export var camera_duration: float = 0.7
@export var return_duration: float = 0.5

@onready var code_slots: HBoxContainer = $CodeSlots
@onready var status: Label = $Status
@onready var verify_button: Button = $Verify

var digits: Array[int] = [0, 0, 0, 0, 0]
var completed := false
var _active := true

var _pan_tween: Tween
var _return_tween: Tween
var _panning := false
var _pan_cancelled := false


func _ready() -> void:
	for i in range(5):
		var slot := code_slots.get_child(i)
		var up := slot.get_node("Up") as Button
		var down := slot.get_node("Down") as Button

		up.pressed.connect(_change_digit.bind(i, 1))
		down.pressed.connect(_change_digit.bind(i, -1))

	verify_button.pressed.connect(_verify_code)

	SaveManager.puzzle_completed.connect(
		_on_puzzle_completed
	)

	_update_state()


# ==========================================
# ACTIVATION
# ==========================================

func activate() -> void:
	_active = true
	_update_state()


func deactivate() -> void:
	_active = false
	cancel_pan()
	_update_state()


func _exit_tree() -> void:
	cancel_pan()


# ==========================================
# CODE PUZZLE
# ==========================================

func _change_digit(index: int, amount: int) -> void:
	if not _active or completed:
		return

	if not SaveManager.is_puzzle_completed(power_puzzle_id):
		return

	digits[index] = posmod(digits[index] + amount, 10)

	status.text = "ENTER ACCESS CODE"
	status.modulate = Color.WHITE

	_update_digits()


func _update_digits() -> void:
	for i in range(5):
		var label := code_slots.get_child(i).get_node("Digit") as Label
		label.text = str(digits[i])


func _verify_code() -> void:
	if not _active or completed or _panning:
		return

	if not SaveManager.is_puzzle_completed(power_puzzle_id):
		return

	var code := ""

	for digit in digits:
		code += str(digit)

	if code != correct_code:
		status.text = "ACCESS DENIED"
		status.modulate = Color(1.0, 0.35, 0.35)
		return

	completed = true

	SaveManager.complete_puzzle(completion_puzzle_id)
	SaveManager.save_game()

	_update_state()

	print("[LaboratoryPuzzle] Correct code entered")

	await pan_to_multitool_piece()

	print("[LaboratoryPuzzle] Camera transition finished")

	solved.emit()

	if _active:
		puzzle_exited.emit()

func is_completion_sequence_running() -> bool:
	return _panning
# ==========================================
# PUZZLE STATE
# ==========================================

func _update_state() -> void:
	completed = SaveManager.is_puzzle_completed(
		completion_puzzle_id
	)

	var powered := SaveManager.is_puzzle_completed(
		power_puzzle_id
	)

	var locked := completed or not powered or not _active

	for slot in code_slots.get_children():
		(slot.get_node("Up") as Button).disabled = locked
		(slot.get_node("Down") as Button).disabled = locked

	verify_button.disabled = locked
	verify_button.text = "COMPLETE" if completed else "VERIFY CODE"

	if completed:
		for i in range(5):
			digits[i] = int(correct_code.substr(i, 1))

		status.text = "UPGRADE INSTALLED"
		status.modulate = Color(0.5, 1.0, 0.6)

	elif not powered:
		status.text = "NO POWER"
		status.modulate = Color(1.0, 0.35, 0.35)

	else:
		status.text = "ENTER ACCESS CODE"
		status.modulate = Color.WHITE

	_update_digits()


func _on_puzzle_completed(id: String) -> void:
	if id == power_puzzle_id or id == completion_puzzle_id:
		_update_state()


# ==========================================
# MULTITOOL CAMERA TRANSITION
# ==========================================

func pan_to_multitool_piece() -> void:
	if _panning:
		return

	if not is_instance_valid(multitool_piece):
		push_error("[LaboratoryPuzzle] Multitool piece not assigned!")
		return

	multitool_piece.visible = true

	if "can_interact" in multitool_piece:
		multitool_piece.set("can_interact", true)

	if not is_instance_valid(transition_camera):
		push_error("[LaboratoryPuzzle] Transition camera not assigned!")
		return

	var inspect_camera := get_tree().root.get_camera_3d()

	if inspect_camera == null or inspect_camera == transition_camera:
		push_error("[LaboratoryPuzzle] No valid inspect camera!")
		return

	_panning = true
	_pan_cancelled = false

	# Store camera properties
	var start_transform := inspect_camera.global_transform.orthonormalized()
	var target_transform := transition_camera.global_transform.orthonormalized()

	var original_transform := transition_camera.transform
	var original_top_level := transition_camera.top_level

	var start_fov := inspect_camera.fov
	var target_fov := transition_camera.fov

	# Start from the inspection camera
	transition_camera.top_level = true
	transition_camera.global_transform = start_transform
	transition_camera.fov = start_fov
	transition_camera.make_current()

	# Calculate the multitool's destination
	var piece_target := multitool_piece.global_position + piece_movement

	# Pan towards the multitool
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

	# Animate the multitool out of its holder
	_pan_tween.tween_property(
		multitool_piece,
		"global_position",
		piece_target,
		piece_duration
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await _pan_tween.finished

	# Return to the original inspection camera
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

	# Restore inspection camera ownership
	if not _pan_cancelled and transition_camera.current:
		if is_instance_valid(inspect_camera):
			if inspect_camera.is_inside_tree():
				inspect_camera.make_current()

	# Restore the transition camera
	transition_camera.top_level = original_top_level
	transition_camera.transform = original_transform
	transition_camera.fov = target_fov

	_panning = false


# ==========================================
# CANCEL CAMERA TRANSITION
# ==========================================

func cancel_pan() -> void:
	if not _panning:
		return

	_pan_cancelled = true

	if _pan_tween and _pan_tween.is_valid():
		_pan_tween.custom_step(9999.0)

	if _return_tween and _return_tween.is_valid():
		_return_tween.custom_step(9999.0)


# ==========================================
# DEBUG
# ==========================================

func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return

	if event is InputEventKey:
		if event.keycode == KEY_F9 and event.pressed and not event.echo:
			if _active and is_visible_in_tree() and not _panning:
				print("[LaboratoryPuzzle] Debug camera transition")
				pan_to_multitool_piece()
