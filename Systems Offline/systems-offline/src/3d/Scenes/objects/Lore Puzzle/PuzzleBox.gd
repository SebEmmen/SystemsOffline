class_name PuzzleBoxComponent
extends InspectComponent

@export var light_up_components: Array[MeshInstance3D] = []
@export var completed_color: Color = Color.GREEN
@export var lore_puzzle_id: String

func _ready() -> void:
	_setup_audio_players()
	inspect_type = InspectType.MONITOR

	if main_screen:
		main_screen.visible = true
	if lightning_off:
		lightning_off.visible = false

	if lore_puzzle_id != "" and SaveManager.is_puzzle_completed(puzzle_id):
		can_interact = false
		_set_completed_lighting()


func interact() -> void:
	if not can_interact:
		return
	enter_monitor()


func mark_solved() -> void:
	can_interact = false
	_set_completed_lighting()

	if lore_puzzle_id != "":
		SaveManager.complete_puzzle(puzzle_id)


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
