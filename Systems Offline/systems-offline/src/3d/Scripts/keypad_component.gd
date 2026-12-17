@tool
class_name KeypadComponent
extends InteractableComponent

enum KeypadType{
	BUTTON_KEYPAD
}

@export var keypad_type: KeypadType

#region KeyPad Specific Variables
@export_group("KeyPad")
@export var screen_label: Label3D
@export var keypad_camera: Camera3D
@export var sliding_door: Node3D
@export var lock_led: MeshInstance3D
var entered_code := ""
var fixed: bool = false
@export var correct_code : String
@export var keypad_collision: CollisionShape3D
@export var connected_wire: Path3D
@export var wire_camera: Camera3D

@onready var cover: UnlockableComponent = $Cover
var is_finishing: bool = false

#endregion

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	super._ready()
	match keypad_type:
		KeypadType.BUTTON_KEYPAD:
			ready_button_keypad()

func interact() -> void:
	match keypad_type:
		KeypadType.BUTTON_KEYPAD:
			if !can_interact:
				return
			object_ref.enter_button_keypad()


#region Button_KeyPad Functions
func ready_button_keypad() -> void:
	fixed = SaveManager.tutorial_puzzle_completed
	if fixed:
		can_interact = false
		cover.can_interact = false
		sliding_door.unlock_door()
		if connected_wire:
			connected_wire.set_unlocked(true)
	update_screen()
	update_led()


func enter_button_keypad() -> void:
	if not can_interact or is_interacting or is_transitioning:
		return

	is_interacting = true

	player.disable_controls()
	player.hide_player()

	if keypad_collision:
		keypad_collision.disabled = true

	# Transition into keypad view.
	await transition(player_camera, keypad_camera)

	# The player has successfully inspected the exposed keypad.
	QuestManager.record_event("tutorial_keypad_inspected_open")


func exit_button_keypad() -> void:
	if not is_interacting or is_transitioning:
		return

	# Keep controls disabled during transition
	await transition(keypad_camera, player_camera)

	# Restore the player
	player.show_player()

	if keypad_collision:
		keypad_collision.set_deferred("disabled", false)

	is_interacting = false
	is_finishing = false
	player.enable_controls()



func get_button_under_mouse() -> Object:
	var mouse_position := get_viewport().get_mouse_position()

	var ray_origin := keypad_camera.project_ray_origin(mouse_position)
	var ray_direction := keypad_camera.project_ray_normal(mouse_position)
	var ray_end := ray_origin + ray_direction * 5.0

	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	var result : Dictionary = keypad_camera.get_world_3d().direct_space_state.intersect_ray(query)

	if result:
		return result.collider

	return null

func click_keypad_button() -> void:
	var button := get_button_under_mouse()

	if button == null:
		return

	print("Mouse hit: ", button.name)

	if button.has_method("interact"):
		button.interact()

func press_key(key: String) -> void:
	if key == "C":
		entered_code = ""

	elif key == "OK":
		check_code()
		return

	elif entered_code.length() < correct_code.length():
		entered_code += key

	update_screen()

func update_screen() -> void:
	var empty_slots := correct_code.length() - entered_code.length()
	screen_label.text = "-".repeat(empty_slots) + entered_code


func check_code() -> void:
	if is_finishing:
		return

	if entered_code == correct_code:
		SaveManager.tutorial_puzzle_completed = true
		
		# Correct access code successfully entered.
		QuestManager.record_event("tutorial_code_discovered")
		print(SaveManager.tutorial_puzzle_completed)
		fixed = true
		can_interact = false
		cover.can_interact = false
		is_finishing = true
		print("Correct code!")
		play_primary_se()
		play_tertiary_se()
		sliding_door.unlock_door()
		flash_enter()

		update_led()

		if connected_wire != null:
			connected_wire.set_unlocked()

		await pan_camera_left()

	else:
		play_secondary_se()
		await flash_error()
		entered_code = ""
		update_screen()

	
func flash_enter():
	screen_label.text = "ENTER"
	screen_label.modulate = Color("00c700")

	await get_tree().create_timer(1.0).timeout
	screen_label.modulate = Color("ffffff")
	screen_label.text = correct_code
	
func flash_error():
	screen_label.text = "ERROR"
	screen_label.modulate = Color("f00000ff")
	
	await get_tree().create_timer(1.0).timeout
	screen_label.modulate = Color("ffffff")
	screen_label.text = entered_code
	
func update_led() -> void:
	var material := lock_led.get_active_material(0) as StandardMaterial3D

	if sliding_door.locked:
		material.albedo_color = Color.RED
		material.emission = Color.RED
	else:
		material.albedo_color = Color.GREEN
		material.emission = Color.GREEN
		

func pan_camera_left() -> void:
	if wire_camera != null:
		await transition(keypad_camera, wire_camera)
		await get_tree().create_timer(1.0).timeout
		await transition(wire_camera, keypad_camera)

	# Close the keypad cover
	await cover.close_cover()

	# Return control to the player
	await exit_button_keypad()

	
#endregion


func _unhandled_input(event: InputEvent) -> void:
	if not is_interacting or is_transitioning or is_finishing:
		return

	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		
		match keypad_type:
			KeypadType.BUTTON_KEYPAD:
				exit_button_keypad()
				get_viewport().set_input_as_handled()
		
		return
	# Mouse clicking is only needed for keypad
	if keypad_type == KeypadType.BUTTON_KEYPAD:
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				click_keypad_button()
				get_viewport().set_input_as_handled()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
