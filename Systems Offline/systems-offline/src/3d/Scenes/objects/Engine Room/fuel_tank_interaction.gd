@tool
class_name FuelTankInteraction
extends InteractableComponent

signal fuel_added

@export_group("Tank Components")
@export var tank_cap: Node3D
@export var tank_valve: Node3D
@export var cap_open_position: Marker3D
@export var pour_position: Marker3D

@export_group("Tank Liquid")
@export var tank_liquid: TankLiquidLevel

@export_group("Animation Settings")
@export var valve_rotation: Vector3 = Vector3(0, 180, 0)
@export var valve_duration: float = 0.8
@export var cap_duration: float = 0.8
@export var beaker_move_duration: float = 0.8
@export var pour_duration: float = 2.0
@export var pour_rotation: Vector3 = Vector3(0, 0, -110)
@export var cap_lift_height: float = 0.15

@export_group("Puzzle Settings")
@export var fuel_puzzle_id: String = "fuel_adding_puzzle"

@export_group("Sounds")
@export var valve_sound: AudioStreamPlayer3D
@export var cap_sound: AudioStreamPlayer3D
@export var pouring_sound: AudioStreamPlayer3D

var is_refuelling: bool = false
var is_fuelled: bool = false

var closed_cap_transform: Transform3D
var closed_valve_rotation: Vector3


func _ready() -> void:
	_setup_audio_players()

	interaction_type = InteractionType.BUTTON

	if tank_cap:
		closed_cap_transform = tank_cap.transform

	if tank_valve:
		closed_valve_rotation = tank_valve.rotation_degrees

	# Listen for changes to the saved puzzle state.
	if not SaveManager.puzzle_completed.is_connected(
		_on_saved_puzzle_completed
	):
		SaveManager.puzzle_completed.connect(
			_on_saved_puzzle_completed
		)

	apply_saved_state()


# ---------------------------------
# INTERACTION
# ---------------------------------

func interact() -> void:
	if not can_interact or is_refuelling or is_fuelled:
		return

	var holder := get_tree().get_first_node_in_group(
		"flask_holder"
	) as FlaskHolder

	if holder == null:
		return

	if holder.is_drinking:
		return

	if not holder.has_flask():
		Notification.say(
			"I need to find something to fuel this tank.",
			"MC",
			3.5
		)
		return

	var flask := holder.held_flask

	if not flask.is_output_beaker:
		Notification.say(
			"I probably need to mix something first.",
			"MC",
			3.5
		)
		return

	if flask.liquid_type == LiquidData.Type.COFFEE:
		Notification.say(
			"I'm not wasting good coffee on this.",
			"MC",
			3.5
		)
		return

	if flask.liquid_type != LiquidData.Type.ENGINE_FUEL:
		Notification.say(
			"I don't think this is the right fuel.",
			"MC",
			3.5
		)
		return

	if not flask.has_liquid:
		return

	# Validate required components.
	if not tank_cap or not tank_valve:
		push_error("[FuelTank] Cap or valve missing")
		return

	if not cap_open_position or not pour_position:
		push_error("[FuelTank] Animation markers missing")
		return

	if not is_instance_valid(tank_liquid):
		push_error("[FuelTank] TankLiquidLevel not assigned")
		return

	if not is_instance_valid(flask.object_ref):
		return

	if fuel_puzzle_id.is_empty():
		push_error("[FuelTank] Fuel puzzle ID is empty")
		return

	if get_tree().current_scene == null:
		return

	start_refuelling(holder, flask)


# ---------------------------------
# LIQUID LEVEL
# ---------------------------------

func set_liquid_level(value: float) -> void:
	if is_instance_valid(tank_liquid):
		tank_liquid.set_fill_level(value)


# ---------------------------------
# SAVE STATE
# ---------------------------------

func apply_saved_state() -> void:
	is_fuelled = (
		not fuel_puzzle_id.is_empty()
		and SaveManager.is_puzzle_completed(fuel_puzzle_id)
	)

	can_interact = not is_fuelled and not is_refuelling

	# Do not change the liquid level here.
	# The fuel distribution puzzle handles restoring
	# all three physical tank levels.


func _on_saved_puzzle_completed(id: String) -> void:
	if id != fuel_puzzle_id:
		return

	apply_saved_state()


# ---------------------------------
# REFUELLING SEQUENCE
# ---------------------------------

func start_refuelling(
	holder: FlaskHolder,
	flask: FlaskPickup
) -> void:

	is_refuelling = true
	can_interact = false

	# Release the beaker from the player's hand.
	holder.release_flask()

	var beaker := flask.object_ref

	# Preserve the beaker's global transform.
	beaker.reparent(get_tree().current_scene, true)

	Notification.hide_message()

	Notification.say(
		"Let's see if this works...",
		"MC",
		3.0
	)

	# Play the refuelling sequence.
	await open_valve()
	await open_cap()
	await move_beaker(beaker)
	await pour_fuel(flask)
	await close_cap()
	await close_valve()

	# Permanently disable the cap interaction.
	is_fuelled = true
	is_refuelling = false
	can_interact = false

	# Complete ONLY the fuel addition puzzle.
	# The distribution puzzle remains incomplete.
	SaveManager.complete_puzzle(fuel_puzzle_id)

	# Update quest progression.
	if quest_event_id != "":
		QuestManager.record_event(quest_event_id)

	# Persist the completed fuel addition puzzle.
	SaveManager.save_game()

	fuel_added.emit()

	Notification.say(
		"That should do it. The engine has fuel now.",
		"MC",
		4.0
	)

	print("[FuelTank] Refuelling completed")
	print("[FuelTank] Saved puzzle: ", fuel_puzzle_id)


# ---------------------------------
# OPEN VALVE
# ---------------------------------

func open_valve() -> void:
	if valve_sound:
		valve_sound.play()

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		tank_valve,
		"rotation_degrees",
		closed_valve_rotation + valve_rotation,
		valve_duration
	)

	await tween.finished


# ---------------------------------
# OPEN CAP
# ---------------------------------

func open_cap() -> void:
	if cap_sound:
		cap_sound.play()

	var lifted_position := (
		tank_cap.global_position
		+ Vector3.UP * cap_lift_height
	)

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	# Lift the cap.
	tween.tween_property(
		tank_cap,
		"global_position",
		lifted_position,
		cap_duration * 0.4
	)

	# Move the cap to the side.
	tween.tween_property(
		tank_cap,
		"global_position",
		cap_open_position.global_position,
		cap_duration * 0.6
	)

	await tween.finished


# ---------------------------------
# MOVE BEAKER
# ---------------------------------

func move_beaker(beaker: Node3D) -> void:
	var target_basis := (
		pour_position.global_basis.orthonormalized()
	)

	var current_scale := beaker.global_basis.get_scale()

	var target_transform := Transform3D(
		target_basis.scaled_local(current_scale),
		pour_position.global_position
	)

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		beaker,
		"global_transform",
		target_transform,
		beaker_move_duration
	)

	await tween.finished


# ---------------------------------
# POUR FUEL
# ---------------------------------

func pour_fuel(flask: FlaskPickup) -> void:
	var beaker := flask.object_ref
	var original_rotation := beaker.rotation_degrees

	# Tilt the beaker.
	var tilt_tween := create_tween()

	tilt_tween.set_trans(Tween.TRANS_SINE)
	tilt_tween.set_ease(Tween.EASE_IN_OUT)

	tilt_tween.tween_property(
		beaker,
		"rotation_degrees",
		original_rotation + pour_rotation,
		0.6
	)

	await tilt_tween.finished

	if pouring_sound:
		pouring_sound.play()

	# Fill physical Tank 1 gradually.
	# TankLiquidLevel handles the mesh transformation.
	var fill_tween := create_tween()

	fill_tween.set_trans(Tween.TRANS_LINEAR)

	fill_tween.tween_method(
		set_liquid_level,
		tank_liquid.fill_level,
		1.0,
		pour_duration
	)

	await fill_tween.finished

	# Ensure the tank is completely filled.
	tank_liquid.set_level_instant(1.0)

	# Empty the beaker.
	flask.remove_liquid()

	if pouring_sound:
		pouring_sound.stop()

	# Return the beaker upright.
	var return_tween := create_tween()

	return_tween.set_trans(Tween.TRANS_SINE)
	return_tween.set_ease(Tween.EASE_IN_OUT)

	return_tween.tween_property(
		beaker,
		"rotation_degrees",
		original_rotation,
		0.6
	)

	await return_tween.finished

	# Return the empty beaker to the mixer.
	flask.consume_output()


# ---------------------------------
# CLOSE CAP
# ---------------------------------

func close_cap() -> void:
	if cap_sound:
		cap_sound.play()

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		tank_cap,
		"transform",
		closed_cap_transform,
		cap_duration
	)

	await tween.finished


# ---------------------------------
# CLOSE VALVE
# ---------------------------------

func close_valve() -> void:
	if valve_sound:
		valve_sound.play()

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		tank_valve,
		"rotation_degrees",
		closed_valve_rotation,
		valve_duration
	)

	await tween.finished


# ---------------------------------
# INTERACTION PROMPT
# ---------------------------------

func get_interaction_message() -> String:
	if is_fuelled:
		return ""

	if is_refuelling:
		return "Refuelling..."

	return "Press [E] to refuel tank"
