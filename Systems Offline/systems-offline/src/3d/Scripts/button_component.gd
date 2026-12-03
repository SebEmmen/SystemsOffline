extends InteractableComponent

enum ButtonType{
	KEYPAD_BUTTON,
	ELEVATOR_BUTTON
}

@export var button_type: ButtonType

@export_group("Elevator Button")
var active := false
var inside := false
@export var elevator_chamber: Node3D
@export var elevator_door: Node3D
@export var travel_distance: float = 5.0  # Height to travel up in meters
@export var travel_time: float = 5.0     # Time in seconds to reach top
var is_moving: bool = false

@export var destination_spawn: SaveManager.Spawn = SaveManager.Spawn.ROOM2_ELEVATOR
@export var transition_delay: float = 1.0

var elevator_tween: Tween
var original_elevator_y: float

@export_group("Elevator Player Position")
@export var player_target: Marker3D
@export var player_align_duration: float = 0.8
@export var player_target_yaw: float = 0.0
@export var player_target_pitch: float = 0.0

@export_group("Keypad Button")
@export var key_value: String
@export var button_mesh: MeshInstance3D
@export var hover_material: Material

func _ready() -> void:
	_setup_audio_players()
	interaction_type = InteractionType.BUTTON

func interact() -> void:
	match button_type:
		ButtonType.KEYPAD_BUTTON:
			keypad_button_interact()
		ButtonType.ELEVATOR_BUTTON:
			if !SaveManager.dial_puzzle_completed:
				return
			elevator_button_interact()

#region Elevator Button Functions
func elevator_button_interact() -> void:
	if active or is_moving:
		return

	if not SaveManager.is_puzzle_completed("elevator"):
		return

	active = true

	var path: String = SaveManager.SPAWNS[
		destination_spawn
	]["scene"]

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

	print("I'm inside ", inside, " and button is pressed ", active)


func _on_area_3d_body_exited(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	inside = false
	print("I'm inside ", inside, " and button is pressed ", active)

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

	if not SaveManager.is_puzzle_completed("elevator"):
		return

	if SaveManager.is_changing_room:
		return

	if not is_instance_valid(player):
		return

	is_moving = true

	player.disable_controls()
	player.velocity = Vector3.ZERO

	# Move the player to the center of the elevator.
	await align_player_to_elevator()

	if not is_inside_tree():
		return

	play_primary_se()

	original_elevator_y = elevator_chamber.position.y

	# Determine the travel direction.
	var direction: float = (
		1.0 if travel_direction == TravelDirection.UP else -1.0
	)

	var target_y: float = (
		original_elevator_y + travel_distance * direction
	)

	elevator_tween = create_tween()

	elevator_tween.set_process_mode(
		Tween.TWEEN_PROCESS_PHYSICS
	)

	elevator_tween.set_trans(Tween.TRANS_SINE)
	elevator_tween.set_ease(Tween.EASE_IN_OUT)

	elevator_tween.tween_property(
		elevator_chamber,
		"position:y",
		target_y,
		travel_time
	)

	await get_tree().create_timer(
		transition_delay
	).timeout

	if not is_inside_tree():
		return

	await _go_to_lab()




func _go_to_lab() -> void:
	if not is_inside_tree():
		return

	var path: String = SaveManager.SPAWNS[
		destination_spawn
	]["scene"]

	while not SceneLoader.is_scene_loaded(path):
		if not is_inside_tree():
			return

		if SceneLoader.has_failed(path):
			_cancel_elevator_travel()
			return

		await get_tree().process_frame

	if not is_inside_tree():
		return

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

	if is_instance_valid(player):
		player.enable_controls()

	Notification.show_message(
		"Elevator malfunction. Please try again.",
		true
	)
	
#endregion

#region Keypad Button Functions
func keypad_button_interact() -> void:
	var keypad = get_parent().get_parent().get_parent()

	if not keypad.is_interacting:
		return

	print("Hit node: ", name, " | key value: ", key_value)
	play_primary_se()
	keypad.press_key(key_value)

func set_hovered(hovered: bool) -> void:
	if hovered:
		button_mesh.material_overlay = hover_material
	else:
		button_mesh.material_overlay = null
#endregion
