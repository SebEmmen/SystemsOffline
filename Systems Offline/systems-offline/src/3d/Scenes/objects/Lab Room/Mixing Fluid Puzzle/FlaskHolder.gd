class_name FlaskHolder
extends Node

signal held_flask_changed(flask: FlaskPickup)

@export var hold_position: Marker3D

var held_flask: FlaskPickup = null


func _ready() -> void:
	add_to_group("flask_holder")
	print("[HOLDER] Registered")
	print("[HOLDER] FlaskHoderPosition: ", hold_position)


func has_flask() -> bool:
	return is_instance_valid(held_flask)


func pick_up(flask: FlaskPickup) -> void:
	print("[HOLDER] Pickup requested")

	if not is_instance_valid(flask):
		push_error("[HOLDER] Invalid flask")
		return

	if not is_instance_valid(hold_position):
		push_error("[HOLDER] HandMarker not assigned!")
		return

	if held_flask == flask:
		return

	if has_flask():
		return_held_flask()

	var controller := get_parent()

	if "current_held_item" in controller:
		if is_instance_valid(controller.current_held_item):
			controller.current_held_item.drop_item()
			controller.current_held_item = null

	held_flask = flask

	print("[HOLDER] Moving flask to hand")

	flask.move_to_hand(hold_position)

	print("[HOLDER] Flask parent: ", flask.object_ref.get_parent())
	print("[HOLDER] Flask position: ", flask.object_ref.global_position)
	print("[HOLDER] Hand position: ", hold_position.global_position)

	Notification.show_message(
		"Holding: " + LiquidData.get_liquid_name(flask.liquid_type),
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
