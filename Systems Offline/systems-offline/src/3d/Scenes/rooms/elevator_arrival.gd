
extends Node3D

@export_group("Elevator Arrival")
@export var arrival_from_above: bool = false
@export var target_y: float = 0.61
@export var travel_time: float = 5.0
@export var start_delay: float = 0.5

var is_moving: bool = false
var has_arrived: bool = false

var bottom_y: float
var top_y: float

var elevator_tween: Tween


func _ready() -> void:
	add_to_group("elevator_arrival")

	# Preserve compatibility with the developer menu.
	if not arrival_from_above:
		add_to_group("room2_elevator")

	if arrival_from_above:
		top_y = position.y
		bottom_y = target_y
	else:
		bottom_y = position.y
		top_y = target_y

	# Normal scene loads start with the elevator
	# aligned with the room floor.
	if arrival_from_above:
		position.y = bottom_y
	else:
		position.y = top_y

	has_arrived = true


func prepare_arrival() -> void:
	if arrival_from_above:
		position.y = top_y
	else:
		position.y = bottom_y

	has_arrived = false
	reset_physics_interpolation()


func play_arrival() -> void:
	await get_tree().create_timer(start_delay).timeout

	if not is_inside_tree():
		return

	if arrival_from_above:
		await move_elevator_down()
	else:
		await move_elevator_up()


func move_elevator_up() -> void:
	await _move_elevator(top_y)


func move_elevator_down() -> void:
	await _move_elevator(bottom_y)


func _move_elevator(destination_y: float) -> void:
	if is_moving:
		return

	if is_equal_approx(position.y, destination_y):
		return

	is_moving = true

	elevator_tween = create_tween()

	elevator_tween.set_process_mode(
		Tween.TWEEN_PROCESS_PHYSICS
	)

	elevator_tween.set_trans(Tween.TRANS_SINE)
	elevator_tween.set_ease(Tween.EASE_IN_OUT)

	elevator_tween.tween_property(
		self,
		"position:y",
		destination_y,
		travel_time
	)

	await elevator_tween.finished

	is_moving = false

	has_arrived = is_equal_approx(
		position.y,
		target_y
	)
