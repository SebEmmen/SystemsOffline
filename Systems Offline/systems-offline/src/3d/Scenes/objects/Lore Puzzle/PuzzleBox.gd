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

@export_group("Viewport")
@export var screen_viewport: SubViewport
@export var screen_mesh: MeshInstance3D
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

	_setup_viewport_texture.call_deferred()

func _setup_viewport_texture() -> void:
	if not screen_viewport or not screen_mesh:
		push_warning("PuzzleBox: Missing screen or viewport!")
		return

	var material := screen_mesh.get_active_material(0)

	if material == null:
		push_warning("PuzzleBox: Missing screen material!")
		return

	# Make the material unique to this PuzzleBox.
	material = material.duplicate() as Material

	# Get the Next Pass shader.
	var screen_shader := material.next_pass as ShaderMaterial

	if screen_shader == null:
		push_warning("PuzzleBox: Missing Next Pass shader!")
		return

	screen_shader = screen_shader.duplicate() as ShaderMaterial
	material.next_pass = screen_shader

	# Assign the unique material.
	screen_mesh.set_surface_override_material(0, material)

	# Force the viewport to render.
	screen_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	# Assign the actual viewport texture.
	screen_shader.set_shader_parameter(
		"screen_tex",
		screen_viewport.get_texture()
	)

	print("[PuzzleBox] Viewport texture assigned: ", name)

func _debug_viewport() -> void:
	var material := StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = screen_viewport.get_texture()

	screen_mesh.material_override = material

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
	if _completed:
		return

	if not SaveManager.can_translate():
		push_warning(
			"Attempted to solve locked PuzzleBox: " + lore_puzzle_id
		)
		return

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
