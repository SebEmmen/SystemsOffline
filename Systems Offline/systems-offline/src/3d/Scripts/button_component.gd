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
@export var travel_distance: float = 25.0
@export var travel_speed: float = 2.0
var active: bool = false
var inside: bool = false
var is_moving: bool = false
var active: bool = false
var inside: bool = false
@export var destination_spawn: SaveManager.Spawn = SaveManager.Spawn.ROOM2_ELEVATOR

var loading_start_time: int = 0
var movement_start_time: int = 0

var elevator_tween: Tween
var original_elevator_y: float

@export_group("Elevator Player Position")
@export var player_target: Marker3D
@export var player_align_duration: float = 0.8
@export var player_target_yaw: float = 0.0
@export var player_target_pitch: float = 0.0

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

	var path: String = SaveManager.SPAWNS[destination_spawn]["scene"]

	loading_start_time = Time.get_ticks_msec()

	print("[Elevator] Button pressed.")
	print("[Elevator] Requesting scene: ", path)

	SceneLoader.preload_scene(path)

	Notification.show_message(
		"The elevator is leaving soon! Step inside!",
		true
	)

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

func align_player_to_elevator() -> void:
	if not is_instance_valid(player_target):
		return

	if not is_instance_valid(player):
		return

	player.velocity = Vector3.ZERO

	var start_position: Vector3 = player.global_position
	var start_yaw: float = rad_to_deg(player.look_rotation.y)
	var start_pitch: float = rad_to_deg(player.look_rotation.x)

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_method(
		func(weight: float):
			player.global_position = start_position.lerp(
				player_target.global_position,
				weight
			)

			var yaw: float = rad_to_deg(
				lerp_angle(
					deg_to_rad(start_yaw),
					deg_to_rad(player_target_yaw),
					weight
				)
			)

			var pitch: float = lerpf(
				start_pitch,
				player_target_pitch,
				weight
			)

			player.set_spawn_rotation(yaw, pitch)
			player.velocity = Vector3.ZERO,
		0.0,
		1.0,
		player_align_duration
	)

	await tween.finished
	
enum TravelDirection {
	UP,
	DOWN
}

@export var travel_direction: TravelDirection = TravelDirection.UP



func move_elevator() -> void:
	if not elevator_chamber or is_moving:
		return

	if not active or not inside:
		return

	if not is_elevator_unlocked():
		return

	if SaveManager.is_changing_room:
		return

	if not is_instance_valid(player):
		return

	is_moving = true

	player.disable_controls()
	player.velocity = Vector3.ZERO

	var alignment_start := Time.get_ticks_msec()

	print("[Elevator] Aligning player...")

	await align_player_to_elevator()

	if not is_inside_tree():
		return

	print(
		"[Elevator] Player aligned in %.3f seconds."
		% ((Time.get_ticks_msec() - alignment_start) / 1000.0)
	)

	play_primary_se()

	original_elevator_y = elevator_chamber.position.y

	var direction: float = (
		1.0 if travel_direction == TravelDirection.UP else -1.0
	)

	var target_y: float = (
		original_elevator_y + travel_distance * direction
	)

	var distance: float = absf(
		target_y - original_elevator_y
	)

	var duration: float = distance / maxf(travel_speed, 0.01)

	movement_start_time = Time.get_ticks_msec()

	print("[Elevator] Movement started.")
	print("[Elevator] Start Y: ", original_elevator_y)
	print("[Elevator] Target Y: ", target_y)
	print("[Elevator] Travel speed: ", travel_speed, " m/s")
	print("[Elevator] Maximum travel duration: ", duration, " s")

	elevator_tween = create_tween()

	elevator_tween.set_process_mode(
		Tween.TWEEN_PROCESS_PHYSICS
	)

	elevator_tween.set_trans(Tween.TRANS_LINEAR)

	elevator_tween.tween_property(
		elevator_chamber,
		"position:y",
		target_y,
		duration
	)

	elevator_tween.finished.connect(
		func():
			print("[Elevator] Reached movement endpoint.")
	)

	# No fixed transition delay.
	# Switch as soon as the destination is loaded.
	await _go_to_lab()




func _go_to_lab() -> void:
	if not is_inside_tree():
		return

	var path: String = SaveManager.SPAWNS[destination_spawn]["scene"]

	var wait_start := Time.get_ticks_msec()
	var last_debug_print := wait_start

	print("[Elevator] Checking destination loading status...")

	while not SceneLoader.is_scene_loaded(path):
		if not is_inside_tree():
			return

		if SceneLoader.has_failed(path):
			print("[Elevator] ERROR: Scene loading failed.")
			_cancel_elevator_travel()
			return

		var now := Time.get_ticks_msec()

		# Print loading progress once per second.
		if now - last_debug_print >= 1000:
			var progress: float = (
				SceneLoader.get_loading_progress(path) * 100.0
			)

			print(
				"[Elevator] Loading: %.1f%% | Elapsed: %.3f s"
				% [
					progress,
					(now - loading_start_time) / 1000.0
				]
			)

			last_debug_print = now

		await get_tree().process_frame

	if not is_inside_tree():
		return

	var now := Time.get_ticks_msec()

	print("----------------------------------------")
	print("[Elevator] Destination scene ready.")

	print(
		"[Elevator] Time since button press: %.3f s"
		% ((now - loading_start_time) / 1000.0)
	)

	print(
		"[Elevator] Time spent waiting: %.3f s"
		% ((now - wait_start) / 1000.0)
	)

	print(
		"[Elevator] Movement elapsed: %.3f s"
		% ((now - movement_start_time) / 1000.0)
	)

	print(
		"[Elevator] Current Y: ",
		elevator_chamber.position.y
	)

	print("[Elevator] Switching scenes now.")
	print("----------------------------------------")

	SaveManager.call_deferred(
		"change_room",
		destination_spawn,
		true
	)


func _cancel_elevator_travel() -> void:
	if elevator_tween and elevator_tween.is_valid():
		elevator_tween.kill()

	if is_instance_valid(elevator_chamber):
		elevator_chamber.position.y = original_elevator_y

	active = false
	is_moving = false
	can_interact = true

	if is_instance_valid(player):
		player.enable_controls()

	Notification.show_message(
		"Elevator malfunction. Please try again.",
		true
	)
	
#endregion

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
