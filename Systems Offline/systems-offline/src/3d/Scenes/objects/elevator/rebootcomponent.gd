@tool
class_name RebootComponent
extends InspectComponent

@export_group("Reboot Requirements")
@export var power_puzzle_id: String = "wires_puzzle_elevator"
@export var reboot_puzzle_id: String = "reboot_elevator"

@export_group("Reboot Screens")
@export var power_off_screen: Node3D
@export var multitool_screen: Node3D

@export_group("Viewport")
@export var screen_viewport: SubViewport
@export var screen_mesh: MeshInstance3D
@export var reboot_puzzle: Control

var _completed: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	monitor_entered.connect(update_availability)
	monitor_exited.connect(update_availability)
	_setup_audio_players()
	inspect_type = InspectType.MONITOR

	SaveManager.puzzle_completed.connect(
		_on_reboot_progress
	)

	SaveManager.multitool_part_completed.connect(
		_on_reboot_progress
	)

	if reboot_puzzle:
		reboot_puzzle.connect(
			"puzzle_completed",
			mark_solved
		)

	update_availability()

	_setup_viewport_texture.call_deferred()


# --------------------------------------------------
# VIEWPORT TEXTURE
# --------------------------------------------------

func _setup_viewport_texture() -> void:
	if Engine.is_editor_hint():
		return

	if not screen_viewport or not screen_mesh:
		push_warning("Reboot: Missing screen or viewport!")
		return

	var material := screen_mesh.get_active_material(0)

	if material == null:
		push_warning("Reboot: Missing screen material!")
		return

	# Make the material unique to this monitor.
	material = material.duplicate() as Material

	var viewport_texture := screen_viewport.get_texture()

	# Direct ShaderMaterial.
	if material is ShaderMaterial:
		material.set_shader_parameter(
			"screen_tex",
			viewport_texture
		)

	# ShaderMaterial assigned as Next Pass.
	elif material.next_pass is ShaderMaterial:
		var screen_shader := (
			material.next_pass.duplicate() as ShaderMaterial
		)

		material.next_pass = screen_shader

		screen_shader.set_shader_parameter(
			"screen_tex",
			viewport_texture
		)

	# StandardMaterial3D without a shader.
	elif material is StandardMaterial3D:
		material.albedo_texture = viewport_texture
		return

	# Apply the unique material.
	if screen_mesh.material_override != null:
		screen_mesh.material_override = material
	else:
		screen_mesh.set_surface_override_material(0, material)

	print("[Reboot] Viewport texture assigned: ", name)

# --------------------------------------------------
# REQUIREMENTS
# --------------------------------------------------

func has_power() -> bool:
	return SaveManager.is_puzzle_completed(
		power_puzzle_id
	)


func is_unlocked() -> bool:
	return has_power() and SaveManager.can_translate()


func _on_reboot_progress(_id: String) -> void:
	update_availability()


# --------------------------------------------------
# SCREEN AVAILABILITY
# --------------------------------------------------

func update_availability() -> void:
	var powered := has_power()
	var translated := SaveManager.can_translate()
	var unlocked := powered and translated

	_completed = (
		reboot_puzzle_id != ""
		and SaveManager.is_puzzle_completed(reboot_puzzle_id)
	)

	# Power off screen.
	if power_off_screen:
		power_off_screen.visible = not powered

	# Red lightning bolt.
	if lightning_off:
		lightning_off.visible = not powered

	# Monitor spotlight.
	if is_instance_valid(monitor_spotlight):
		monitor_spotlight.visible = powered

	# Multitool required screen.
	if multitool_screen:
		multitool_screen.visible = powered and not translated

	# Interactive reboot screen.
	if screen_mesh:
		screen_mesh.visible = unlocked

	# Allow inspection regardless of requirements.
	can_interact = not _completed

	# Only allow puzzle input when unlocked and inspecting.
	if screen_viewport:
		screen_viewport.gui_disable_input = (
			not unlocked
			or not monitor_active
			or _completed
		)

		screen_viewport.render_target_update_mode = (
			SubViewport.UPDATE_WHEN_VISIBLE
			if unlocked
			else SubViewport.UPDATE_DISABLED
		)


# --------------------------------------------------
# INTERACTION
# --------------------------------------------------

func interact() -> void:
	if not can_interact:
		return

	enter_monitor()


# --------------------------------------------------
# PUZZLE COMPLETION
# --------------------------------------------------

func mark_solved() -> void:
	if _completed:
		return

	if not is_unlocked():
		return

	_completed = true
	can_interact = false

	print("[Reboot] Authorization successful!")

	if reboot_puzzle_id != "":
		SaveManager.complete_puzzle(reboot_puzzle_id)

	SaveManager.save_game()

	await exit_monitor()

func get_interaction_message() -> String:
	if _completed:
		return ""

	return "Press [E] to inspect"
