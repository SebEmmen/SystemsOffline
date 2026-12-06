extends RayCast3D

@export_group("HUD")
@export var interaction_label: Label
@export var crosshair: Label
@export var crosshair_view: Control
@export var crosshair_hand: Control
@export var view_label: Control

@export_group("Debug")
@export var debug_interactions: bool = false

@onready var player: CharacterBody3D = owner


# --------------------------------------------------
# INITIALIZATION
# --------------------------------------------------

func _ready() -> void:
	_resolve_hud_references()


func _resolve_hud_references() -> void:
	if crosshair == null:
		crosshair = get_node_or_null(
			"../../../../HUD/Crosshair"
		)

	if crosshair_view == null:
		crosshair_view = get_node_or_null(
			"../../../../HUD/ViewCrosshair"
		)

	if crosshair_hand == null:
		crosshair_hand = get_node_or_null(
			"../../../../HUD/HandCrosshair"
		)

	if interaction_label == null:
		interaction_label = get_node_or_null(
			"../../../../HUD/InteractionLabel"
		)

	if view_label == null:
		view_label = get_node_or_null(
			"../../../../HUD/ViewLabel"
		)

	var scene_root := get_tree().current_scene

	if scene_root:
		var hud := scene_root.find_child(
			"HUD", true, false
		)

		if hud:
			if crosshair == null:
				crosshair = hud.find_child(
					"Crosshair", true, false
				)

			if crosshair_view == null:
				crosshair_view = hud.find_child(
					"ViewCrosshair", true, false
				)

			if crosshair_hand == null:
				crosshair_hand = hud.find_child(
					"HandCrosshair", true, false
				)

			if interaction_label == null:
				interaction_label = hud.find_child(
					"InteractionLabel", true, false
				)

			if view_label == null:
				view_label = hud.find_child(
					"ViewLabel", true, false
				)


# --------------------------------------------------
# INTERACTION PROCESSING
# --------------------------------------------------

func _process(_delta: float) -> void:
	if not player.controls_enabled:
		_hide_all_ui()
		return

	if not is_colliding():
		_reset_ui()
		return

	var hit_obj := get_collider() as Node

	if not is_instance_valid(hit_obj):
		_reset_ui()
		return

	# Never interact with an unreleased lore reward.
	if _is_locked_lore_reward(hit_obj):
		_reset_ui()
		return

	var interactable := _get_interactable_node(hit_obj)

	if not is_instance_valid(interactable):
		_reset_ui()
		return

	# Check the resolved interaction component as well.
	if _is_locked_lore_reward(interactable):
		_reset_ui()
		return

	# Disabled objects cannot display prompts or interact.
	if "can_interact" in interactable:
		if not interactable.can_interact:
			_reset_ui()
			return

	# Crates have their own interaction messages.
	if (
		interactable is InspectComponent
		and interactable.inspect_type
		== InspectComponent.InspectType.CRATE
	):
		if interactable.is_interacting:
			_hide_all_ui()
			return

		if not interactable.open and not interactable.lid_animating:
			_set_ui_state(true, false, true)

			if interaction_label:
				interaction_label.text = (
					interactable.get_interaction_message()
				)

		else:
			_set_ui_state(false, true, false)

			if view_label is Label:
				view_label.text = "Press [E] to view"

	# Other inspectable objects.
	elif (
		"interaction_type" in interactable
		and interactable.interaction_type
		== InteractableComponent.InteractionType.INSPECT
	):
		_set_ui_state(false, true, false)

		if view_label is Label:
			view_label.text = "Press [E] to view"

	# All other interactable objects.
	else:
		_set_ui_state(true, false, false)

		if interaction_label:
			if interactable.has_method(
				"get_interaction_message"
			):
				interaction_label.text = (
					interactable.get_interaction_message()
				)
			else:
				interaction_label.text = (
					"Press [E] to interact"
				)

	# Trigger the interaction.
	if (
		Input.is_action_just_pressed("interact")
		and interactable.has_method("interact")
	):
		if debug_interactions:
			print("======= INTERACTION DEBUG =======")
			print("Collider: ", hit_obj.get_path())
			print("Interactable: ", interactable.get_path())
			print("Script: ", interactable.get_script())
			print("=================================")

		interactable.interact()


# --------------------------------------------------
# LOCKED LORE REWARDS
# --------------------------------------------------

func _is_locked_lore_reward(node: Node) -> bool:
	var current: Node = node

	# Search the object's entire parent hierarchy.
	while is_instance_valid(current):
		if current.is_in_group("locked_lore_reward"):
			return true

		current = current.get_parent()

	return false


# --------------------------------------------------
# HUD STATE
# --------------------------------------------------

func _set_ui_state(
	interact_active: bool,
	view_active: bool,
	hand_active: bool = false
) -> void:

	if interaction_label:
		interaction_label.visible = interact_active

	if view_label:
		view_label.visible = view_active

	if crosshair_hand:
		crosshair_hand.visible = hand_active

		if crosshair:
			crosshair.visible = (
				interact_active and not hand_active
			)

	else:
		if crosshair:
			crosshair.visible = (
				interact_active or hand_active
			)

			crosshair.text = "✋" if hand_active else "."

	if crosshair_view:
		crosshair_view.visible = view_active


func _reset_ui() -> void:
	if interaction_label:
		interaction_label.visible = false

	if view_label:
		view_label.visible = false

	if crosshair:
		crosshair.visible = true
		crosshair.text = "."

	if crosshair_view:
		crosshair_view.visible = false

	if crosshair_hand:
		crosshair_hand.visible = false


func _hide_all_ui() -> void:
	if interaction_label:
		interaction_label.visible = false

	if view_label:
		view_label.visible = false

	if crosshair:
		crosshair.visible = false
		crosshair.text = "."

	if crosshair_view:
		crosshair_view.visible = false

	if crosshair_hand:
		crosshair_hand.visible = false


# --------------------------------------------------
# INTERACTABLE DETECTION
# --------------------------------------------------

func _get_interactable_node(node: Node) -> Node:
	if not is_instance_valid(node):
		return null

	# Stop searching if this is a locked lore reward.
	if _is_locked_lore_reward(node):
		return null

	# Ignore hidden objects.
	if node is Node3D:
		if not node.is_visible_in_tree():
			return null

	# Gravity pads are activated by standing on them.
	if node is GravityPad:
		return null

	# Check for interactable objects.
	if (
		"interaction_type" in node
		or node.has_method("interact")
	):
		if "can_interact" in node:
			if not node.can_interact:
				return null

		return node

	# Check direct children of the collision body.
	if node == get_collider():
		for child in node.get_children():
			if (
				child is FlaskPickup
				or child is MixerSlot
				or child is LiquidInteraction
				or child is FuelTankInteraction
			):
				if _is_locked_lore_reward(child):
					continue

				if "can_interact" in child:
					if not child.can_interact:
						continue

				return child

	# Continue searching upwards.
	return _get_interactable_node(node.get_parent())
