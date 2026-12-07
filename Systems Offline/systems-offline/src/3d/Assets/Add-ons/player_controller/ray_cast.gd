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

func _ready() -> void:
	_resolve_hud_references()

func _resolve_hud_references() -> void:
	if crosshair == null:
		crosshair = get_node_or_null("../../../../HUD/Crosshair")
	if crosshair_view == null:
		crosshair_view = get_node_or_null("../../../../HUD/ViewCrosshair")
	if crosshair_hand == null:
		crosshair_hand = get_node_or_null("../../../../HUD/HandCrosshair")
	if interaction_label == null:
		interaction_label = get_node_or_null("../../../../HUD/InteractionLabel")
	if view_label == null:
		view_label = get_node_or_null("../../../../HUD/ViewLabel")
	var scene_root := get_tree().current_scene
	if scene_root:
		var hud := scene_root.find_child("HUD", true, false)
		if hud:
			if crosshair == null:
				crosshair = hud.find_child("Crosshair", true, false)
			if crosshair_view == null:
				crosshair_view = hud.find_child("ViewCrosshair", true, false)
			if crosshair_hand == null:
				crosshair_hand = hud.find_child("HandCrosshair", true, false)
			if interaction_label == null:
				interaction_label = hud.find_child("InteractionLabel", true, false)
			if view_label == null:
				view_label = hud.find_child("ViewLabel", true, false)

func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not player.controls_enabled:
		_hide_all_ui()
		return
	var pressed := Input.is_action_just_pressed("interact")
	if not is_colliding():
		if debug_interactions and pressed:
			print("[RAYCAST] No collision. Mask: ", collision_mask)
		_reset_ui()
		return
	var hit_obj := get_collider() as Node
	if not is_instance_valid(hit_obj):
		_reset_ui()
		return
	var interactable := _get_interactable_node(hit_obj)
	if debug_interactions and pressed:
		print("[RAYCAST] Collider: ", hit_obj.get_path())
		print("[RAYCAST] Locked lore: ", _is_locked_lore_reward(hit_obj))
		if is_instance_valid(interactable):
			print("[RAYCAST] Component: ", interactable.get_path())
			if "can_interact" in interactable:
				print("[RAYCAST] Can interact: ", interactable.can_interact)
		else:
			print("[RAYCAST] No interaction component resolved")
	if not is_instance_valid(interactable) or _is_locked_lore_reward(interactable):
		_reset_ui()
		return
	if "can_interact" in interactable and not interactable.can_interact:
		_reset_ui()
		return
	if interactable is InteractableComponent and interactable.lore_data != null:
		_set_ui_state(false, true, false)
		if view_label is Label:
			view_label.text = "Press [E] to read"
	elif interactable is InspectComponent and interactable.inspect_type == InspectComponent.InspectType.CRATE:
		if interactable.is_interacting:
			_hide_all_ui()
			return
		if not interactable.open and not interactable.lid_animating:
			_set_ui_state(true, false, true)
			if interaction_label:
				interaction_label.text = interactable.get_interaction_message()
		else:
			_set_ui_state(false, true, false)
			if view_label is Label:
				view_label.text = "Press [E] to view"
	elif "interaction_type" in interactable and interactable.interaction_type == InteractableComponent.InteractionType.INSPECT:
		_set_ui_state(false, true, false)
		if view_label is Label:
			view_label.text = interactable.get_interaction_message() if interactable.has_method("get_interaction_message") else "Press [E] to view"
	else:
		_set_ui_state(true, false, false)
		if interaction_label:
			interaction_label.text = interactable.get_interaction_message() if interactable.has_method("get_interaction_message") else "Press [E] to interact"
	if pressed and interactable.has_method("interact"):
		interactable.interact()

func _is_locked_lore_reward(node: Node) -> bool:
	var current: Node = node
	while is_instance_valid(current):
		if current.is_in_group("locked_lore_reward"):
			return true
		current = current.get_parent()
	if node is InteractableComponent:
		return node.is_locked_lore_reward()
	return false

func _get_interactable_node(node: Node) -> Node:
	if not is_instance_valid(node) or _is_locked_lore_reward(node):
		return null
	var current: Node = node
	while is_instance_valid(current):
		if current is GravityPad or current.is_in_group("player") or _is_locked_lore_reward(current):
			return null
		if current.has_method("interact"):
			return current
		# Find components on the collider or its ancestors, but do not
		# search unrelated nested objects elsewhere in the room.
		for child in current.get_children():
			if child is GravityPad or _is_locked_lore_reward(child):
				continue
			if not child.has_method("interact"):
				continue
			if child is InteractableComponent:
				var ref: Node3D = child.object_ref
				if is_instance_valid(ref) and ref != node and ref != current and not ref.is_ancestor_of(node):
					continue
				if not is_instance_valid(ref) and current != node and child is Node3D:
					continue
				return child
			if current == node:
				return child
		current = current.get_parent()
		if current == get_tree().current_scene:
			break
	return null

func _set_ui_state(interact_active: bool, view_active: bool, hand_active: bool = false) -> void:
	if interaction_label:
		interaction_label.visible = interact_active
	if view_label:
		view_label.visible = view_active
	if crosshair_hand:
		crosshair_hand.visible = hand_active
		if crosshair:
			crosshair.visible = interact_active and not hand_active
	else:
		if crosshair:
			crosshair.visible = interact_active or hand_active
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
