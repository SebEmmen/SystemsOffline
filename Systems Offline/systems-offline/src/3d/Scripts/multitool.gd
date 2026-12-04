class_name Multitool
extends InteractableComponent



enum MultitoolPart{
	BODY,
	COMMS,
	GRAVITY,
	STRENGTH,
	SHRINK,
	ARM
}

@export var multitool_part: MultitoolPart
@export var multitool_id: String

func _ready() -> void:
	# Never apply world pickup logic to the
	# multitool attached to the player.
	if _is_equipped_model():
		can_interact = false
		return

	match multitool_part:
		MultitoolPart.BODY:
			if SaveManager.is_multitool_part_complete(
				"pickup_multitool"
			):
				queue_free()
				return

		MultitoolPart.COMMS:
			if SaveManager.is_multitool_part_complete(
				item_data.item_id
			):
				queue_free()
				return

			if not SaveManager.dial_puzzle_completed:
				can_interact = false
				object_ref.visible = false

		MultitoolPart.GRAVITY:
			if SaveManager.is_multitool_part_complete(
				item_data.item_id
			):
				can_interact = false
				object_ref.visible = false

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
	match multitool_part:
		MultitoolPart.BODY:
			body_interact()
		MultitoolPart.COMMS:
			if !SaveManager.dial_puzzle_completed:
				return
			interact_upgrade()
		MultitoolPart.GRAVITY:
			interact_upgrade()

#region Body functions
func body_interact() -> void:
	if not can_interact:
		return

	var equipment := get_tree().get_first_node_in_group(
		"multitool_equipment"
	)

	if equipment == null:
		push_warning(
			"Multitool equipment system not found."
		)
		return

	equipment.collect_multitool()

	can_interact = false

	Notification.show_pickup_notification(item_data)

	Notification.show_message_after_delay(
		"Press '1' to view the Multitool",
		true,
		2.1
	)

	Inventory.add_item(item_data)

	print("Object has been picked up!")

	SaveManager.save_game()

	queue_free()
#endregion

#region Upgrade functions
func interact_upgrade() -> void:
	object_ref.visible = false
	Notification.show_pickup_notification(item_data)
	SaveManager.complete_multitool_part(item_data.item_id)
	
	queue_free()
#endregion
