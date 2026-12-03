extends InteractableComponent

enum ButtonType {
	KEYPAD_BUTTON,
	ELEVATOR_BUTTON
}

@export var button_type: ButtonType


@export_group("Elevator Button")
@export var wires_puzzle_id: String = "elevator"
@export var required_puzzle_id: String = "reboot_elevator"
@export var elevator_chamber: Node3D
@export var elevator_door: Node3D
@export var travel_distance: float = 5.0
@export var travel_time: float = 5.0

var active := false
var inside := false
var is_moving := false


@export_group("Elevator Lights")
@export var red_light_on: Node3D
@export var red_light_off: Node3D
@export var green_light_on: Node3D
@export var green_light_off: Node3D


@export_group("Button Animation")
@export var animated_button: Node3D
@export var press_direction: Vector3 = Vector3(0, 0, -1)
@export var press_distance: float = 0.025
@export var press_duration: float = 0.1
@export var release_duration: float = 0.2
@export var hold_duration: float = 0.1

var button_rest_position: Vector3
var button_animating := false


@export_group("Keypad Button")
@export var key_value: String
@export var button_mesh: MeshInstance3D
@export var hover_material: Material


func _ready() -> void:
	_setup_audio_players()
	interaction_type = InteractionType.BUTTON

	if animated_button:
		button_rest_position = animated_button.position

	if button_type == ButtonType.ELEVATOR_BUTTON:
		SaveManager.puzzle_completed.connect(
			_on_puzzle_completed
		)

		update_elevator_availability()


# --------------------------------------------------
# INTERACTION
# --------------------------------------------------

func interact() -> void:
	match button_type:
		ButtonType.KEYPAD_BUTTON:
			keypad_button_interact()

		ButtonType.ELEVATOR_BUTTON:
			if not is_elevator_unlocked():
				return

			elevator_button_interact()


# --------------------------------------------------
# ELEVATOR AVAILABILITY
# --------------------------------------------------

func is_elevator_unlocked() -> bool:
	return (
		SaveManager.is_puzzle_completed(wires_puzzle_id)
		and SaveManager.is_puzzle_completed(required_puzzle_id)
	)


func _on_puzzle_completed(id: String) -> void:
	if id == wires_puzzle_id or id == required_puzzle_id:
		update_elevator_availability()


func update_elevator_availability() -> void:
	var powered := SaveManager.is_puzzle_completed(
		wires_puzzle_id
	)

	var rebooted := SaveManager.is_puzzle_completed(
		required_puzzle_id
	)

	# STATE 1: No power
	if not powered:
		set_elevator_lights(false, false)
		can_interact = false

		print("[Elevator] STATE: NO POWER")

	# STATE 2: Powered, but reboot required
	elif not rebooted:
		set_elevator_lights(true, false)
		can_interact = false

		print("[Elevator] STATE: REBOOT REQUIRED")

	# STATE 3: Fully operational
	else:
		set_elevator_lights(false, true)
		can_interact = not active

		print("[Elevator] STATE: OPERATIONAL")

	print("[Elevator] Wires ID: ", wires_puzzle_id)
	print("[Elevator] Wires completed: ", powered)
	print("[Elevator] Reboot ID: ", required_puzzle_id)
	print("[Elevator] Reboot completed: ", rebooted)

func set_elevator_lights(
	red_on: bool,
	green_on: bool
) -> void:

	if red_light_on:
		red_light_on.visible = red_on

	if red_light_off:
		red_light_off.visible = not red_on

	if green_light_on:
		green_light_on.visible = green_on

	if green_light_off:
		green_light_off.visible = not green_on

	print("[Elevator] Red light on: ", red_on)
	print("[Elevator] Green light on: ", green_on)
# --------------------------------------------------
# BUTTON PRESS ANIMATION
# --------------------------------------------------

func animate_button_press() -> void:
	if not animated_button or button_animating:
		return

	button_animating = true

	var pressed_position := (
		button_rest_position
		+ press_direction.normalized() * press_distance
	)

	var tween := create_tween()

	# Push the button inward.
	tween.tween_property(
		animated_button,
		"position",
		pressed_position,
		press_duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Briefly hold the button.
	tween.tween_interval(hold_duration)

	# Return to its original position.
	tween.tween_property(
		animated_button,
		"position",
		button_rest_position,
		release_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	await tween.finished

	button_animating = false


# --------------------------------------------------
# ELEVATOR BUTTON
# --------------------------------------------------

func elevator_button_interact() -> void:
	if not is_elevator_unlocked():
		return

	if active or is_moving or button_animating:
		return

	active = true
	can_interact = false

	animate_button_press()

	Notification.show_message(
		"The elevator is leaving soon! Step inside!",
		true
	)

	# Also handles the case where the player
	# is already inside the elevator.
	move_elevator()


func _on_area_3d_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	player = body
	inside = true

	move_elevator()

	print(
		"I'm inside ", inside,
		" and button is pressed ", active
	)


func _on_area_3d_body_exited(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	inside = false

	print(
		"I'm inside ", inside,
		" and button is pressed ", active
	)


func move_elevator() -> void:
	if not elevator_chamber or is_moving:
		return

	if not active or not inside:
		return

	if not is_elevator_unlocked():
		return

	is_moving = true

	play_primary_se()
	player.disable_controls()

	var target_y: float = (
		elevator_chamber.position.y + travel_distance
	)

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		elevator_chamber,
		"position:y",
		target_y,
		travel_time
	)

	tween.finished.connect(
		func(): is_moving = false
	)

	# Transition to the next room.
	get_tree().create_timer(1.0).timeout.connect(
		_go_to_lab
	)


func _go_to_lab() -> void:
	if not is_inside_tree():
		return

	SaveManager.change_room(
		SaveManager.Spawn.ROOM2_ELEVATOR
	)


# --------------------------------------------------
# KEYPAD BUTTON
# --------------------------------------------------

func keypad_button_interact() -> void:
	var keypad = get_parent().get_parent().get_parent()

	if not keypad.is_interacting:
		return

	print("Hit node: ", name, " | key value: ", key_value)

	play_primary_se()
	keypad.press_key(key_value)


func set_hovered(hovered: bool) -> void:
	if not button_mesh:
		return

	if button_type == ButtonType.ELEVATOR_BUTTON:
		if not is_elevator_unlocked() or active:
			button_mesh.material_overlay = null
			return

	if hovered:
		button_mesh.material_overlay = hover_material
	else:
		button_mesh.material_overlay = null
