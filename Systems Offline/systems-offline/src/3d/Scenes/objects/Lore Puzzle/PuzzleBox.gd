class_name PuzzleBoxComponent
extends InspectComponent

@export_group("Puzzle Box")
@export var light_up_components: Array[MeshInstance3D] = []
@export var lore_puzzle_id: String
@export var locked_screen: Node3D

@export_group("Lighting")
@export var locked_color: Color = Color.RED
@export var available_color: Color = Color.YELLOW
@export var completed_color: Color = Color.GREEN

var _completed: bool = false


func _ready() -> void:
	_setup_audio_players()
	inspect_type = InspectType.MONITOR

	if lightning_off:
		lightning_off.visible = false

	SaveManager.multitool_part_completed.connect(
		_on_puzzle_box_unlock
	)

	update_availability()


func update_availability() -> void:
	var unlocked := SaveManager.can_translate()

	_completed = (
		lore_puzzle_id != ""
		and SaveManager.is_puzzle_completed(lore_puzzle_id)
	)

	# Screen visibility
	if main_screen:
		main_screen.visible = unlocked

	if locked_screen:
		locked_screen.visible = not unlocked

	# Keep interaction detection enabled for locked feedback.
	can_interact = not _completed

	# Update lighting
	if not unlocked:
		_set_lighting(locked_color)

	elif _completed:
		_set_lighting(completed_color)

	else:
		_set_lighting(available_color)


func _on_puzzle_box_unlock(part_id: String) -> void:
	if part_id == "pickup_multitool" or part_id == "comms_upgrade":
		update_availability()


func interact() -> void:
	if not can_interact:
		return

	if not SaveManager.can_translate():
		return

	enter_monitor()


func mark_solved() -> void:
	_completed = true
	can_interact = false

	_set_lighting(completed_color)

	if lore_puzzle_id != "":
		SaveManager.complete_puzzle(lore_puzzle_id)


func _set_lighting(color: Color) -> void:
	for mesh in light_up_components:
		if not is_instance_valid(mesh):
			continue

		var material = mesh.get_active_material(0)

		if material is StandardMaterial3D:
			material = material.duplicate()
			material.emission_enabled = true
			material.emission = color

			mesh.set_surface_override_material(0, material)


func get_interaction_message() -> String:
	if _completed:
		return "Puzzle completed"

	if not SaveManager.can_translate():
		return "Translation upgrade required"

	return "Press [E] to interact"
