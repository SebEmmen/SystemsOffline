class_name Multitool
extends InteractableComponent

enum MultitoolPart {
	BODY,
	COMMS,
	GRAVITY,
	STRENGTH,
	SHRINK,
	ARM
}

@export var multitool_part: MultitoolPart
@export var multitool_id: String

@export_group("Unlock Requirements")
@export var required_puzzle_id: String = ""

var _collected := false


func _ready() -> void:
	# Never apply pickup logic to the equipped model.
	if _is_equipped_model():
		can_interact = false
		return

	if multitool_part != MultitoolPart.BODY:
		SaveManager.puzzle_completed.connect(
			_on_puzzle_completed
		)

	_refresh_pickup_state()


func _refresh_pickup_state() -> void:
	if _collected:
		return

	if multitool_part == MultitoolPart.BODY:
		if SaveManager.is_multitool_part_complete(
			"pickup_multitool"
		):
			queue_free()
			return

		return

	var upgrade_id := _get_upgrade_id()

	if upgrade_id.is_empty():
		push_warning("[MULTITOOL] Missing upgrade ID")
		can_interact = false
		return

	# Already collected in a previous session.
	if SaveManager.is_multitool_part_complete(upgrade_id):
		can_interact = false

		if is_instance_valid(object_ref):
			object_ref.visible = false

		queue_free()
		return

	var unlocked := _is_pickup_unlocked()

	can_interact = unlocked

	if is_instance_valid(object_ref):
		object_ref.visible = unlocked


func _get_upgrade_id() -> String:
	# Explicit Inspector ID takes priority.
	if not multitool_id.is_empty():
		return multitool_id

	match multitool_part:
		MultitoolPart.BODY:
			return "pickup_multitool"

		MultitoolPart.COMMS:
			return "comms_upgrade"

		MultitoolPart.GRAVITY:
			return "gravity_upgrade"

		MultitoolPart.STRENGTH:
			return "strength_upgrade"

		MultitoolPart.SHRINK:
			return "shrink_upgrade"

		MultitoolPart.ARM:
			if item_data != null:
				return item_data.item_id

	return ""


func _is_pickup_unlocked() -> bool:
	if multitool_part == MultitoolPart.COMMS:
		if not SaveManager.dial_puzzle_completed:
			return false

	if not required_puzzle_id.is_empty():
		if not SaveManager.is_puzzle_completed(
			required_puzzle_id
		):
			return false

	return true


func _on_puzzle_completed(id: String) -> void:
	if id == required_puzzle_id:
		_refresh_pickup_state()


func _is_equipped_model() -> bool:
	var current := get_parent()

	while current != null:
		if current.has_method("collect_multitool"):
			return true

		if current.is_in_group("multitool_equipment"):
			return true

		current = current.get_parent()

	return false


func interact() -> void:
	print("[MULTITOOL] Interaction received: ", name)

	match multitool_part:
		MultitoolPart.BODY:
			body_interact()

		MultitoolPart.COMMS:
			if not SaveManager.dial_puzzle_completed:
				print("[MULTITOOL] Dial puzzle not completed")
				return
			
			if SaveManager.is_multitool_part_complete("pickup_multitool"):
				Notification.dialogue_sequence(DialogueLines.First_Dialogue, DialogueLines.First_Dialogue_Audio, 2.1)

			interact_upgrade()

		MultitoolPart.GRAVITY:
			Notification.dialogue_sequence(DialogueLines.Collecting_Gravity, DialogueLines.Collecting_Gravity_Audio, 2.1)
			
			interact_upgrade()

		MultitoolPart.STRENGTH:
			interact_upgrade()

		MultitoolPart.SHRINK:
			interact_upgrade()

		MultitoolPart.ARM:
			interact_upgrade()


# ==========================================
# BODY PICKUP
# ==========================================

func body_interact() -> void:
	if not can_interact or _collected:
		return

	var equipment := get_tree().get_first_node_in_group(
		"multitool_equipment"
	)

	if equipment == null:
		push_warning(
			"Multitool equipment system not found."
		)
		return

	_collected = true
	can_interact = false

	equipment.collect_multitool()
	QuestManager.record_event("multitool_acquired")

	Notification.show_pickup_notification(item_data)

	Notification.show_message_after_delay(
		"Press '1' to view the Multitool",
		true,
		2.1
	)
	
	if SaveManager.is_multitool_part_complete("comms_upgrade"):
		Notification.dialogue_sequence(DialogueLines.First_Dialogue, DialogueLines.First_Dialogue_Audio, 4.2)

	Inventory.add_item(item_data)

	print("[MULTITOOL] Body picked up!")

	SaveManager.save_game()

	queue_free()


# ==========================================
# UPGRADE PICKUP
# ==========================================

func interact_upgrade() -> void:
	var upgrade_id := _get_upgrade_id()

	if SaveManager.is_multitool_part_complete(upgrade_id):
		print("[MULTITOOL] Upgrade already collected")
		return

	if not _is_pickup_unlocked():
		print("[MULTITOOL] Pickup still locked")
		return

	print("[MULTITOOL] Collecting: ", upgrade_id)

	can_interact = false
	_collected = true

	if is_instance_valid(object_ref):
		object_ref.visible = false

	SaveManager.complete_multitool_part(upgrade_id)

	if item_data != null:
		Notification.show_pickup_notification(item_data)

	SaveManager.save_game()

	queue_free()

func unlock_pickup() -> void:
	var upgrade_id := _get_upgrade_id()

	if upgrade_id.is_empty():
		return

	if SaveManager.is_multitool_part_complete(upgrade_id):
		return

	if not _is_pickup_unlocked():
		return

	can_interact = true

	if is_instance_valid(object_ref):
		object_ref.visible = true

	print("[MULTITOOL] Pickup unlocked: ", upgrade_id)
