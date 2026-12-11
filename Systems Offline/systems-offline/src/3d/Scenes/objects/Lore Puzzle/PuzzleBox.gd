@tool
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

@export_group("Lore Reward")
@export var lore_reward: Node3D
@export var lore_reward_interactable: InteractableComponent
@export var lore_start: Marker3D
@export var lore_end: Marker3D
@export var lore_collision_shapes: Array[CollisionShape3D] = []
@export var lore_reward_light: OmniLight3D
@export var lore_release_duration: float = 1.2
@export var lore_release_sound: AudioStreamPlayer3D

var _completed: bool = false
var _lore_releasing: bool = false
var _lore_released: bool = false

var _lore_collision_objects: Array[CollisionObject3D] = []
var _original_collision_layers: Dictionary = {}
var _original_collision_masks: Dictionary = {}


# --------------------------------------------------
# INITIALIZATION
# --------------------------------------------------

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	_setup_audio_players()

	inspect_type = InspectType.MONITOR

	if lightning_off:
		lightning_off.visible = false

	SaveManager.multitool_part_completed.connect(
		_on_puzzle_box_unlock
	)

	update_availability()
	_setup_lore_reward()
	_setup_viewport_texture.call_deferred()


# --------------------------------------------------
# VIEWPORT TEXTURE
# --------------------------------------------------

func _setup_viewport_texture() -> void:
	if not is_instance_valid(screen_viewport) \
	or not is_instance_valid(screen_mesh):
		push_warning("[PuzzleBox] Missing screen or viewport!")
		return

	var material := screen_mesh.get_active_material(0)

	if material == null:
		push_warning(
			"[PuzzleBox] Missing screen material: "
			+ lore_puzzle_id
		)
		return

	# Create a unique material for each puzzle box.
	material = material.duplicate() as Material

	var screen_shader: ShaderMaterial = null

	# Prefer the Next Pass shader.
	if material.next_pass is ShaderMaterial:
		screen_shader = (
			material.next_pass.duplicate()
			as ShaderMaterial
		)

		material.next_pass = screen_shader

	# Otherwise, check the material itself.
	elif material is ShaderMaterial:
		screen_shader = material as ShaderMaterial

	if screen_shader == null:
		push_warning(
			"[PuzzleBox] No screen shader found: "
			+ lore_puzzle_id
		)
		return

	if screen_shader.shader == null:
		push_warning(
			"[PuzzleBox] Shader resource missing: "
			+ lore_puzzle_id
		)
		return

	# Verify that this is actually the screen shader.
	var has_screen_texture: bool = false

	for uniform in screen_shader.shader.get_shader_uniform_list():
		if uniform.get("name") == "screen_tex":
			has_screen_texture = true
			break

	if not has_screen_texture:
		push_warning(
			"[PuzzleBox] Shader has no screen_tex uniform: "
			+ lore_puzzle_id
		)
		return

	if screen_mesh.material_override != null:
		screen_mesh.material_override = material
	else:
		screen_mesh.set_surface_override_material(0, material)

	screen_viewport.render_target_update_mode = (
		SubViewport.UPDATE_WHEN_VISIBLE
	)

	screen_shader.set_shader_parameter(
		"screen_tex",
		screen_viewport.get_texture()
	)

	print(
		"[PuzzleBox] Viewport texture assigned: ",
		lore_puzzle_id
	)

func _debug_viewport() -> void:
	if not screen_viewport or not screen_mesh:
		return

	var material := StandardMaterial3D.new()

	material.shading_mode = (
		BaseMaterial3D.SHADING_MODE_UNSHADED
	)

	material.albedo_texture = screen_viewport.get_texture()
	screen_mesh.material_override = material


# --------------------------------------------------
# LORE REWARD SETUP
# --------------------------------------------------

func _setup_lore_reward() -> void:
	if not is_instance_valid(lore_reward):
		return

	# Discover interaction components and collision objects.
	_collect_lore_nodes(lore_reward)

	# Automatically find the light.
	if not is_instance_valid(lore_reward_light):
		lore_reward_light = (
			lore_reward.get_node_or_null("OmniLight3D")
			as OmniLight3D
		)

	# Store original collision settings.
	for collider in _lore_collision_objects:
		_original_collision_layers[collider] = (
			collider.collision_layer
		)

		_original_collision_masks[collider] = (
			collider.collision_mask
		)

	# Hide and disable the reward.
	_set_lore_visibility(false)
	_set_lore_interaction(false)

	if not lore_start or not lore_end:
		push_warning("PuzzleBox: Missing lore markers!")
		return

	_lore_releasing = false

	if _completed:
		# Restore the reward from a completed save.
		lore_reward.global_position = lore_end.global_position

		_lore_released = true

		_set_lore_visibility(true)
		_set_lore_interaction(true)

	else:
		# Keep the reward inside the puzzle box.
		lore_reward.global_position = lore_start.global_position

		_lore_released = false

		_set_lore_visibility(false)
		_set_lore_interaction(false)


func _collect_lore_nodes(node: Node) -> void:
	# Find the interaction script without invalid casts.
	if node is InteractableComponent:
		if not is_instance_valid(lore_reward_interactable):
			lore_reward_interactable = node

	# Find all collision bodies and areas.
	if node is CollisionObject3D:
		if not _lore_collision_objects.has(node):
			_lore_collision_objects.append(node)

	# Find all collision shapes.
	if node is CollisionShape3D:
		if not lore_collision_shapes.has(node):
			lore_collision_shapes.append(node)

	# Search the complete lore hierarchy.
	for child in node.get_children():
		_collect_lore_nodes(child)


# --------------------------------------------------
# LORE VISIBILITY
# --------------------------------------------------

func _set_lore_visibility(enabled: bool) -> void:
	if not is_instance_valid(lore_reward):
		return

	lore_reward.visible = enabled

	if is_instance_valid(lore_reward_light):
		lore_reward_light.visible = enabled


# --------------------------------------------------
# LORE INTERACTION
# --------------------------------------------------

func _set_lore_interaction(enabled: bool) -> void:
	if not is_instance_valid(lore_reward):
		return

	# The player's raycast uses this group to identify
	# lore rewards that must not be interacted with.
	if enabled:
		lore_reward.remove_from_group("locked_lore_reward")
	else:
		lore_reward.add_to_group("locked_lore_reward")

	# Disable the actual interaction script.
	if is_instance_valid(lore_reward_interactable):
		lore_reward_interactable.can_interact = enabled

	# Disable all collision objects belonging to the reward.
	for collider in _lore_collision_objects:
		if not is_instance_valid(collider):
			continue

		var original_layer: int = (
			_original_collision_layers.get(collider, 0)
		)

		var original_mask: int = (
			_original_collision_masks.get(collider, 0)
		)

		collider.set_deferred(
			"collision_layer",
			original_layer if enabled else 0
		)

		collider.set_deferred(
			"collision_mask",
			original_mask if enabled else 0
		)

		collider.set_deferred(
			"input_ray_pickable",
			enabled
		)

	# Disable all collision shapes.
	for shape in lore_collision_shapes:
		if is_instance_valid(shape):
			shape.set_deferred(
				"disabled",
				not enabled
			)


# --------------------------------------------------
# LORE RELEASE ANIMATION
# --------------------------------------------------

func _release_lore_reward() -> void:
	if not is_instance_valid(lore_reward):
		return

	if not lore_start or not lore_end:
		return

	if _lore_releasing or _lore_released:
		return

	_lore_releasing = true

	_set_lore_interaction(false)

	# Only change position.
	# Preserve the original scale and rotation.
	lore_reward.global_position = lore_start.global_position

	_set_lore_visibility(true)

	# Keep the light disabled during the animation.
	if is_instance_valid(lore_reward_light):
		lore_reward_light.visible = false

	if lore_release_sound:
		lore_release_sound.play()

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		lore_reward,
		"global_position",
		lore_end.global_position,
		lore_release_duration
	)

	await tween.finished

	if not is_instance_valid(lore_reward):
		return

	lore_reward.global_position = lore_end.global_position

	_lore_releasing = false
	_lore_released = true

	_set_lore_visibility(true)
	_set_lore_interaction(true)

	SaveManager.save_game()

	print(
		"[PuzzleBox] Lore reward released: ",
		lore_puzzle_id
	)


# --------------------------------------------------
# PUZZLE AVAILABILITY
# --------------------------------------------------

func update_availability() -> void:
	var unlocked := SaveManager.can_translate()

	_completed = (
		lore_puzzle_id != ""
		and SaveManager.is_puzzle_completed(lore_puzzle_id)
	)

	if main_screen:
		main_screen.visible = unlocked

	if locked_screen:
		locked_screen.visible = not unlocked

	can_interact = not _completed

	if not unlocked:
		_set_lighting(locked_color)

	elif _completed:
		_set_lighting(completed_color)

	else:
		_set_lighting(available_color)


func _on_puzzle_box_unlock(part_id: String) -> void:
	if part_id in [
		"pickup_multitool",
		"comms_upgrade"
	]:
		update_availability()


# --------------------------------------------------
# INTERACTION
# --------------------------------------------------

func interact() -> void:
	if not can_interact:
		return

	if not SaveManager.can_translate():
		return

	enter_monitor()


# --------------------------------------------------
# PUZZLE COMPLETION
# --------------------------------------------------

func mark_solved() -> void:
	if _completed:
		return

	if not SaveManager.can_translate():
		push_warning(
			"Attempted to solve locked PuzzleBox: "
			+ lore_puzzle_id
		)
		return

	_completed = true
	can_interact = false

	_set_lighting(completed_color)

	if lore_puzzle_id != "":
		SaveManager.complete_puzzle(lore_puzzle_id)

	SaveManager.save_game()

	await _release_lore_reward()


# --------------------------------------------------
# LIGHTING
# --------------------------------------------------

func _set_lighting(color: Color) -> void:
	for mesh in light_up_components:
		if not is_instance_valid(mesh):
			continue

		var material = mesh.get_active_material(0)

		if material is StandardMaterial3D:
			material = material.duplicate()

			material.emission_enabled = true
			material.emission = color

			mesh.set_surface_override_material(
				0,
				material
			)


# --------------------------------------------------
# INTERACTION MESSAGE
# --------------------------------------------------

func get_interaction_message() -> String:
	if _completed:
		return "Puzzle completed"

	if not SaveManager.can_translate():
		return "Translation upgrade required"

	return "Press [E] to interact"
