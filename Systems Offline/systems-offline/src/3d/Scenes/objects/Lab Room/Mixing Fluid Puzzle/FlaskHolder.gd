class_name FlaskHolder
extends Node

signal held_flask_changed(flask: FlaskPickup)

@export var hold_position: Marker3D

@export_group("Drinking")
@export var drink_duration: float = 1.2
@export var drink_offset: Vector3 = Vector3(0, 0.15, 0.15)
@export var drink_angle: float = -45.0
@export var drink_animation_duration: float = 0.4
@export var drink_sound: AudioStreamPlayer3D

var held_flask: FlaskPickup = null
var is_drinking: bool = false


func _ready() -> void:
	add_to_group("flask_holder")

	print("[HOLDER] Registered")
	print("[HOLDER] FlaskHolderPosition: ", hold_position)


# ---------------------------------
# HOLDING
# ---------------------------------

func has_flask() -> bool:
	return is_instance_valid(held_flask)


func pick_up(flask: FlaskPickup) -> void:
	if is_drinking:
		return

	if not is_instance_valid(flask):
		push_error("[HOLDER] Invalid flask")
		return

	if not is_instance_valid(hold_position):
		push_error("[HOLDER] HandMarker not assigned!")
		return

	if held_flask == flask:
		return

	# Return the previous flask.
	if has_flask():
		return_held_flask()

	# Release any normal held item.
	var controller := get_parent()

	if "current_held_item" in controller:
		if is_instance_valid(controller.current_held_item):
			controller.current_held_item.drop_item()
			controller.current_held_item = null

	held_flask = flask

	flask.move_to_hand(hold_position)

	# Display the currently held liquid.
	var message := "Holding: " + \
		LiquidData.get_liquid_name(flask.liquid_type)

	# Show the drinking control for coffee.
	if flask.is_output_beaker:
		if flask.liquid_type == LiquidData.Type.COFFEE:
			message += "\n[F] Drink coffee"

	Notification.show_message(message, false)

	held_flask_changed.emit(held_flask)


func release_flask() -> FlaskPickup:
	if not has_flask():
		return null

	var flask := held_flask

	held_flask = null

	Notification.hide_message()
	held_flask_changed.emit(null)

	return flask


func return_held_flask() -> void:
	if is_drinking:
		return

	if not has_flask():
		return

	var flask := release_flask()

	if is_instance_valid(flask):
		flask.return_home()


# ---------------------------------
# DRINKING
# ---------------------------------

func drink_liquid() -> void:
	if is_drinking or not has_flask():
		return

	var flask := held_flask

	# Ingredient flasks cannot be drunk.
	if not flask.is_output_beaker:
		return

	# Only allow drinking coffee.
	if flask.liquid_type != LiquidData.Type.COFFEE:
		Notification.say(
			"Yeah... I'm not drinking that.",
			"MC",
			3.0
		)
		return

	if not flask.has_liquid:
		return

	var beaker := flask.object_ref

	if not is_instance_valid(beaker):
		return

	is_drinking = true

	Notification.hide_message()

	var original_position := beaker.position
	var original_rotation := beaker.rotation_degrees

	# ---------------------------------
	# RAISE BEAKER
	# ---------------------------------

	var raise_tween := create_tween().set_parallel(true)

	raise_tween.set_trans(Tween.TRANS_SINE)
	raise_tween.set_ease(Tween.EASE_IN_OUT)

	raise_tween.tween_property(
		beaker,
		"position",
		original_position + drink_offset,
		drink_animation_duration
	)

	raise_tween.tween_property(
		beaker,
		"rotation_degrees",
		original_rotation + Vector3(drink_angle, 0, 0),
		drink_animation_duration
	)

	await raise_tween.finished

	# ---------------------------------
	# DRINK COFFEE
	# ---------------------------------

	if drink_sound:
		drink_sound.play()

	await get_tree().create_timer(drink_duration).timeout

	if not is_instance_valid(flask) or not is_instance_valid(beaker):
		is_drinking = false
		return

	flask.remove_liquid()

	# ---------------------------------
	# LOWER BEAKER
	# ---------------------------------

	var lower_tween := create_tween().set_parallel(true)

	lower_tween.set_trans(Tween.TRANS_SINE)
	lower_tween.set_ease(Tween.EASE_IN_OUT)

	lower_tween.tween_property(
		beaker,
		"position",
		original_position,
		drink_animation_duration
	)

	lower_tween.tween_property(
		beaker,
		"rotation_degrees",
		original_rotation,
		drink_animation_duration
	)

	await lower_tween.finished

	# ---------------------------------
	# RESET BEAKER
	# ---------------------------------

	if is_instance_valid(flask):
		flask.consume_output()

	is_drinking = false

	# Player reaction.
	Notification.say(
		"Wow... this is so much better than the coffee back on Earth. How did they do this?",
		"MC",
		5.0
	)


# ---------------------------------
# INPUT
# ---------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var controller := get_parent()

	if "controls_enabled" in controller:
		if not controller.controls_enabled:
			return

	if event.is_echo():
		return

	if not has_flask():
		return

	# Prevent dropping or drinking again during animation.
	if is_drinking:
		return

	# Return flask to its original position.
	if event.is_action_pressed("return_flask"):
		get_viewport().set_input_as_handled()
		return_held_flask()
		return

	# Drink coffee.
	if event.is_action_pressed("drink_liquid"):
		get_viewport().set_input_as_handled()
		drink_liquid()
		return
