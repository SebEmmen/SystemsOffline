class_name PuzzleBoxComponent
extends InspectComponent

@export_group("Puzzle Box")
@export var light_up_components: Array[MeshInstance3D] = []
@export var completed_color: Color = Color.GREEN
@export var lore_puzzle_id: String

@export_group("Unlock Requirements")
@export var puzzle_box_root: Node3D
@export var collision_shapes: Array[CollisionShape3D] = []

func _ready() -> void:
	_setup_audio_players()
	inspect_type = InspectType.MONITOR

	if main_screen:
		main_screen.visible = true

	if lightning_off:
		lightning_off.visible = false

	# Listen for Multitool upgrades.
	SaveManager.multitool_part_completed.connect(
		_on_puzzle_box_unlock
	)

	update_availability()


func update_availability() -> void:
	var unlocked := SaveManager.can_translate()

	var completed := (
		lore_puzzle_id != ""
		and SaveManager.is_puzzle_completed(lore_puzzle_id)
	)

	# Show or hide the entire PuzzleBox.
	if puzzle_box_root:
		puzzle_box_root.visible = unlocked

	# Disable collisions while locked.
	for shape in collision_shapes:
		if is_instance_valid(shape):
			shape.set_deferred("disabled", not unlocked)

	# Only allow interaction if unlocked and not completed.
	can_interact = unlocked and not completed

	# Restore completed lighting.
	if completed:
		_set_completed_lighting()


func _on_puzzle_box_unlock(part_id: String) -> void:
	if part_id == "pickup_multitool" or part_id == "comms_upgrade":
		update_availability()


func interact() -> void:
	if not can_interact:
		return

	enter_monitor()


func mark_solved() -> void:
	can_interact = false
	_set_completed_lighting()

	if lore_puzzle_id != "":
		SaveManager.complete_puzzle(lore_puzzle_id)


func _set_completed_lighting() -> void:
	for mesh in light_up_components:
		if not is_instance_valid(mesh):
			continue

		var material = mesh.get_active_material(0)

		if material is StandardMaterial3D:
			material = material.duplicate()
			material.emission_enabled = true
			material.emission = completed_color

			mesh.set_surface_override_material(0, material)
