extends Node3D

@onready var multitool: Node3D = $Multitool

@export_group("Player References")
@export var camera: Camera3D
@export var player: Node

@export_group("Multitool Upgrades")
@export var upgrades: Array[Node3D]
@export var upgrades_ids: Array[String]
@export var upgrade_inputs: Array[StringName]

@export_group("Upgrade Indicator Colors")
@export var indicator_green: Color = Color(0.0, 1.0, 0.25)
@export var indicator_red: Color = Color(1.0, 0.02, 0.02)
@export var indicator_energy: float = 3.0

var has_multitool: bool = false
var is_equipped: bool = false

var upgrade_materials: Array[ShaderMaterial] = []
var upgrade_tweens: Array[Tween] = []
var upgrade_active_states: Array[bool] = []
var upgrade_unlocked_states: Array[bool] = []


# ---------------------------------
# INITIALIZATION
# ---------------------------------

func _ready() -> void:
	add_to_group("multitool_equipment")

	tree_exiting.connect(_on_tree_exiting)

	_find_player_references()
	_setup_upgrade_materials()

	# Restore ownership from SaveManager.
	restore_multitool_state()

	# Listen for new multitool parts.
	if not SaveManager.multitool_part_completed.is_connected(
		_on_multitool_part_completed
	):
		SaveManager.multitool_part_completed.connect(
			_on_multitool_part_completed
		)

	# Disable collisions on the held multitool.
	for node in multitool.find_children(
		"*", "CollisionObject3D", true, false
	):
		var collider := node as CollisionObject3D

		collider.collision_layer = 0
		collider.collision_mask = 0

	# Refresh after the entire player scene is initialized.
	_finish_initialization.call_deferred()


func _finish_initialization() -> void:
	_find_player_references()
	restore_multitool_state()

	print("[MULTITOOL] Initialized")
	print("[MULTITOOL] Ownership: ", has_multitool)
	print("[MULTITOOL] Player: ", player)
	print("[MULTITOOL] Camera: ", camera)
	print("[MULTITOOL] Save data: ", SaveManager.multitool)


func _find_player_references() -> void:
	# Find the camera through the node hierarchy.
	if not is_instance_valid(camera):
		var current := get_parent()

		while current != null:
			if current is Camera3D:
				camera = current as Camera3D
				break

			current = current.get_parent()

	# Find the player through the node hierarchy.
	if not is_instance_valid(player):
		var current := get_parent()

		while current != null:
			if current is CharacterBody3D:
				player = current
				break

			current = current.get_parent()

	# Fallback to the player group.
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")

	if not is_instance_valid(camera):
		if is_instance_valid(player):
			camera = player.get("camera") as Camera3D


# ---------------------------------
# RESTORE SAVED STATE
# ---------------------------------

func restore_multitool_state() -> void:
	has_multitool = SaveManager.is_multitool_part_complete(
		"pickup_multitool"
	)

	if not has_multitool:
		is_equipped = false

	_update_upgrades()
	_update_visibility()


func _on_multitool_part_completed(id: String) -> void:
	if id == "pickup_multitool":
		has_multitool = true

		print("[MULTITOOL] Ownership restored")

	_update_upgrades()
	_update_visibility()


# ---------------------------------
# COLLECT MULTITOOL
# ---------------------------------

func collect_multitool() -> void:
	has_multitool = true

	if not SaveManager.is_multitool_part_complete(
		"pickup_multitool"
	):
		SaveManager.complete_multitool_part(
			"pickup_multitool"
		)

	_update_upgrades()
	_update_visibility()

	print("[MULTITOOL] Multitool collected!")


# ---------------------------------
# INPUT
# ---------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return

	if not is_instance_valid(player):
		return

	if not is_instance_valid(camera):
		return

	if not has_multitool:
		return

	if not camera.current:
		return

	if player.get("controls_enabled") != true:
		return

	# Toggle multitool visibility.
	if event.is_action_pressed("equip_multitool"):
		is_equipped = not is_equipped

		_update_visibility()

		print("[MULTITOOL] Equipped: ", is_equipped)

		debug_visibility_chain()

		get_viewport().set_input_as_handled()
		return

	# Handle individual upgrades.
	for i in range(upgrade_inputs.size()):

		if i >= upgrades.size():
			break

		if i >= upgrades_ids.size():
			break

		# Only use collected upgrades.
		if not SaveManager.is_multitool_part_complete(
			upgrades_ids[i]
		):
			continue

		var action_name := upgrade_inputs[i]

		if action_name == &"":
			continue

		if not InputMap.has_action(action_name):
			continue

		if not event.is_action_pressed(action_name):
			continue

		# These upgrades are controlled automatically.
		if upgrades_ids[i] in [
			"comms_upgrade",
			"gravity_upgrade",
			"strength_upgrade"
		]:
			continue

		# Automatically equip the multitool.
		if not is_equipped:
			is_equipped = true
			_update_visibility()

		var new_state := not upgrade_active_states[i]

		_set_upgrade_active(i, new_state)

		# Do not consume the input here.
		# The player controller may also need this input
		# to activate gravity or shrinking.

		break


# ---------------------------------
# VISIBILITY
# ---------------------------------

func _process(_delta: float) -> void:
	# Ownership always follows SaveManager.
	has_multitool = SaveManager.is_multitool_part_complete(
		"pickup_multitool"
	)

	_update_visibility()
	_update_upgrades()


func _update_visibility() -> void:
	if not is_inside_tree():
		return

	if not is_instance_valid(multitool):
		return

	if not is_instance_valid(camera):
		return

	if not is_instance_valid(player):
		return

	var should_show: bool = (
		has_multitool
		and is_equipped
		and camera.current
		and (
			player.get("controls_enabled") == true
			or player.get("gravity_flipping") == true
		)
	)

	# Update the equipment container itself.
	self.visible = should_show

	# Update the multitool model.
	multitool.visible = should_show

	# Update the player's arm.
	var arm = player.get("arm")

	if is_instance_valid(arm):
		arm.visible = should_show


# ---------------------------------
# UPGRADE MATERIALS
# ---------------------------------

func _setup_upgrade_materials() -> void:
	upgrade_materials.clear()
	upgrade_tweens.clear()
	upgrade_active_states.clear()
	upgrade_unlocked_states.clear()

	for upgrade in upgrades:
		upgrade_active_states.append(false)
		upgrade_unlocked_states.append(false)
		upgrade_tweens.append(null)

		var mat: ShaderMaterial = null
		var mesh_inst: MeshInstance3D = null

		if upgrade is MeshInstance3D:
			mesh_inst = upgrade as MeshInstance3D

		elif is_instance_valid(upgrade):
			var meshes := upgrade.find_children(
				"*", "MeshInstance3D", true, false
			)

			if not meshes.is_empty():
				mesh_inst = meshes[0] as MeshInstance3D

		if is_instance_valid(mesh_inst):
			var active_mat := mesh_inst.get_active_material(0)

			if active_mat is ShaderMaterial:
				mat = active_mat.duplicate() as ShaderMaterial
				mesh_inst.set_surface_override_material(0, mat)

		upgrade_materials.append(mat)

		if mat == null:
			push_warning(
				"[MULTITOOL] Missing shader material for: "
				+ str(upgrade)
			)


# ---------------------------------
# UPGRADE VISIBILITY
# ---------------------------------

func _update_upgrades() -> void:
	if not is_inside_tree():
		return

	for i in range(upgrades_ids.size()):
		if i >= upgrades.size():
			break

		var upgrade := upgrades[i]

		if not is_instance_valid(upgrade):
			continue

		var upgrade_id := upgrades_ids[i]

		var unlocked := SaveManager.is_multitool_part_complete(
			upgrade_id
		)

		upgrade.visible = unlocked

		# Upgrade not collected.
		if not unlocked:
			upgrade_unlocked_states[i] = false
			_set_upgrade_active_if_needed(i, false)
			continue

		# Newly collected upgrade.
		if not upgrade_unlocked_states[i]:
			upgrade_unlocked_states[i] = true
			_set_upgrade_active(i, true)

		match upgrade_id:

			"comms_upgrade":
				_set_indicator_color(i, indicator_green)

			"gravity_upgrade":
				var gravity_available := _get_gravity_status()

				var target_color := (
					indicator_green
					if gravity_available
					else indicator_red
				)

				_set_indicator_color(i, target_color)

			"strength_upgrade":
				_set_indicator_color(i, indicator_green)

func _get_gravity_status() -> bool:
	if not is_instance_valid(player):
		return false

	if not SaveManager.is_multitool_part_complete(
		"gravity_upgrade"
	):
		return false

	# Player is currently upside down.
	if player.get("gravity_invert") == true:
		return true

	# Player is transitioning between gravity states.
	if player.get("gravity_flipping") == true:
		return true

	# Player is standing on a usable gravity pad.
	if player.has_method("is_on_gravity_pad"):
		if player.is_on_gravity_pad():
			return true

	return false

func _set_indicator_color(
	index: int,
	color: Color
) -> void:

	if index >= upgrade_materials.size():
		return

	var mat := upgrade_materials[index]

	if not is_instance_valid(mat):
		return

	var previous_tween := upgrade_tweens[index]

	if previous_tween and previous_tween.is_valid():
		previous_tween.kill()

	upgrade_active_states[index] = true

	mat.set_shader_parameter("glow_color", color)
	mat.set_shader_parameter("base_color", color.darkened(0.7))
	mat.set_shader_parameter("activation", 1.0)
	mat.set_shader_parameter("emission_energy", indicator_energy)

func _set_upgrade_active_if_needed(
	index: int,
	active: bool
) -> void:

	if upgrade_active_states[index] != active:
		_set_upgrade_active(index, active)


# ---------------------------------
# UPGRADE ACTIVATION
# ---------------------------------

func _set_upgrade_active(
	index: int,
	active: bool
) -> void:

	if index < 0 or index >= upgrades.size():
		return

	if index >= upgrade_active_states.size():
		return

	upgrade_active_states[index] = active

	var mat := upgrade_materials[index]

	if not is_instance_valid(mat):
		return

	var previous_tween := upgrade_tweens[index]

	if previous_tween and previous_tween.is_valid():
		previous_tween.kill()

	var target_val: float = 1.0 if active else 0.0

	var start_val := float(
		mat.get_shader_parameter("activation")
	)

	var tw := create_tween()

	upgrade_tweens[index] = tw

	tw.tween_method(
		func(value: float):
			if is_instance_valid(mat):
				mat.set_shader_parameter(
					"activation",
					value
				),
		start_val,
		target_val,
		0.3
	)

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("equip_multitool"):
		return

	print("======= MULTITOOL DEBUG =======")
	print("Scene: ", get_tree().current_scene.name)
	print("Ownership: ", has_multitool)
	print("Saved ownership: ",
		SaveManager.is_multitool_part_complete("pickup_multitool")
	)
	print("Equipped: ", is_equipped)
	print("Multitool valid: ", is_instance_valid(multitool))

	if is_instance_valid(multitool):
		print("Multitool visible: ", multitool.visible)
		print("Visible in tree: ", multitool.is_visible_in_tree())
		print("Children: ", multitool.get_child_count())

	if is_instance_valid(camera):
		print("Camera current: ", camera.current)

	if is_instance_valid(player):
		print("Controls enabled: ", player.get("controls_enabled"))

	print("===============================")


func debug_visibility_chain() -> void:
	var current: Node = multitool

	print("======= VISIBILITY CHAIN =======")

	while current != null:
		if current is Node3D:
			print(
				current.name,
				" | Visible: ", current.visible,
				" | Visible in tree: ", current.is_visible_in_tree()
			)
		else:
			print(current.name, " | ", current.get_class())

		current = current.get_parent()

	print("================================")
# ---------------------------------
# CLEANUP
# ---------------------------------

func _on_tree_exiting() -> void:
	set_process(false)
	set_process_unhandled_input(false)

	for tw in upgrade_tweens:
		if tw and tw.is_valid():
			tw.kill()
