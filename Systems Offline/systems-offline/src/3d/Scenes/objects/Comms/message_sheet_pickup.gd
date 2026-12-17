
@tool
extends InteractableComponent
class_name MessageSheetPickup

@export_group("Message Collection")
@export var typewriter: MessageTypewriter
@export var highlight_mesh: MeshInstance3D
@export var hover_material: Material


func _ready() -> void:
	interaction_type = InteractionType.BUTTON

	if Engine.is_editor_hint():
		return

	super._ready()

	if is_instance_valid(typewriter):
		typewriter.collection_availability_changed.connect(
			_on_collection_availability_changed
		)

		typewriter.power_state_changed.connect(
			_on_power_state_changed
		)

	_refresh_availability()


func _refresh_availability() -> void:
	can_interact = (
		is_instance_valid(typewriter)
		and typewriter.can_collect_message()
	)

	print(
		"[MessageSheetPickup] Can interact: ",
		can_interact
	)

	if not can_interact:
		set_hovered(false)


func _on_collection_availability_changed(
	available: bool
) -> void:

	print(
		"[MessageSheetPickup] Collection available: ",
		available
	)

	_refresh_availability()


func _on_power_state_changed(
	_powered: bool
) -> void:
	_refresh_availability()



func interact() -> void:
	if Engine.is_editor_hint():
		return

	print("[MessageSheetPickup] Interaction detected!")

	if not can_interact:
		print("[MessageSheetPickup] Cannot interact.")
		return

	if is_locked_lore_reward():
		print("[MessageSheetPickup] Object is locked.")
		return

	if not is_instance_valid(typewriter):
		push_warning(
			"[MessageSheetPickup] Typewriter not assigned!"
		)
		return

	if not typewriter.can_collect_message():
		print(
			"[MessageSheetPickup] Message not ready."
		)
		return

	var holder := get_tree().get_first_node_in_group(
		"message_roll_holder"
	) as MessageRollHolder

	if not is_instance_valid(holder):
		push_warning(
			"[MessageSheetPickup] Holder not found!"
		)
		return

	print("[MessageSheetPickup] Holder found.")

	if holder.is_holding_roll():
		Notification.show_message(
			"You are already holding a message.",
			true
		)
		return

	if not holder.can_pick_up_roll():
		print(
			"[MessageSheetPickup] Holder cannot pick up roll."
		)

		Notification.show_message(
			"I cannot pick up the message right now.",
			true
		)
		return

	var message: Array[String] = (
		typewriter.current_sheet.get_message()
	)

	print("[MessageSheetPickup] Collecting: ", message)

	if not holder.pick_up_roll(message):
		push_warning(
			"[MessageSheetPickup] Failed to spawn roll!"
		)
		return

	typewriter.collect_message()

	play_primary_se()
	record_quest_event()

	_refresh_availability()

	print("[MessageSheetPickup] Pickup successful!")



func set_hovered(hovered: bool) -> void:
	if not is_instance_valid(highlight_mesh):
		return

	if hovered and can_interact:
		highlight_mesh.material_overlay = hover_material
	else:
		highlight_mesh.material_overlay = null
