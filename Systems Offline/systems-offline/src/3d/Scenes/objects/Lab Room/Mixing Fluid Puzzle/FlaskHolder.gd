class_name FlaskHolder
extends Node

signal held_flask_changed(flask: FlaskPickup)

@export var hold_position: Marker3D

var held_flask: FlaskPickup = null


func _ready() -> void:
	add_to_group("flask_holder")


func has_flask() -> bool:
	return is_instance_valid(held_flask)


func pick_up(flask: FlaskPickup) -> void:
	if not is_instance_valid(flask):
		return

	if not is_instance_valid(hold_position):
		push_error("FlaskHolder: Missing hold position")
		return

	if held_flask == flask:
		return

	# Return the previous flask before picking up another.
	if has_flask():
		return_held_flask()

	held_flask = flask
	flask.move_to_hand(hold_position)

	Notification.show_message(
		LiquidData.get_liquid_name(flask.liquid_type),
		false
	)

	held_flask_changed.emit(held_flask)


func release_flask() -> FlaskPickup:
	var flask := held_flask

	held_flask = null

	Notification.hide_message()
	held_flask_changed.emit(null)

	return flask


func return_held_flask() -> void:
	if not has_flask():
		return

	var flask := release_flask()
	flask.return_home()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("return_flask"):
		if has_flask():
			return_held_flask()
			get_viewport().set_input_as_handled()
