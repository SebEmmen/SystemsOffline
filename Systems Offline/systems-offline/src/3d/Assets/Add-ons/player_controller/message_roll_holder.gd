
extends Node3D
class_name MessageRollHolder

signal roll_picked_up(roll: MessageRoll)
signal roll_removed

@export_group("References")
@export var player: CharacterBody3D
@export var flask_holder: FlaskHolder
@export var hold_position: Marker3D

@export_group("Message Roll")
@export var roll_scene: PackedScene
@export var hold_rotation: Vector3 = Vector3.ZERO
@export var hold_scale: float = 1.0

var held_roll: MessageRoll


func _ready() -> void:
	add_to_group("message_roll_holder")

	if not is_instance_valid(player):
		player = get_parent() as CharacterBody3D

	print("======= MESSAGE ROLL HOLDER =======")
	print("Player: ", player)
	print("Flask holder: ", flask_holder)
	print("Hold position: ", hold_position)
	print("Roll scene: ", roll_scene)
	print("===================================")


# --------------------------------------------------
# AVAILABILITY
# --------------------------------------------------

func is_holding_roll() -> bool:
	return is_instance_valid(held_roll)


func can_pick_up_roll() -> bool:
	if is_holding_roll():
		print("[MessageRollHolder] Already holding a roll.")
		return false

	if not is_instance_valid(hold_position):
		push_warning("[MessageRollHolder] Hold position not assigned!")
		return false

	if roll_scene == null:
		push_warning("[MessageRollHolder] Roll scene not assigned!")
		return false

	if is_instance_valid(player):
		if is_instance_valid(player.current_held_item):
			print("[MessageRollHolder] Player is holding another item.")
			return false

	if is_instance_valid(flask_holder):
		if flask_holder.has_flask():
			print("[MessageRollHolder] Player is holding a flask.")
			return false

	print("[MessageRollHolder] Ready to pick up roll.")

	return true


# --------------------------------------------------
# PICKUP
# --------------------------------------------------

func pick_up_roll(message: Array[String]) -> bool:
	if not can_pick_up_roll():
		return false

	if message.is_empty():
		return false

	var instance: Node = roll_scene.instantiate()
	var roll := instance as MessageRoll

	if roll == null:
		instance.free()

		push_error(
			"[MessageRollHolder] Invalid roll scene."
		)

		return false

	held_roll = roll

	hold_position.add_child(held_roll)

	held_roll.position = Vector3.ZERO
	held_roll.rotation_degrees = hold_rotation
	held_roll.scale *= hold_scale

	held_roll.set_message(message)
	held_roll.set_collision_enabled(false)

	print(
		"[MessageRollHolder] Picked up: ",
		held_roll.get_message_text()
	)

	roll_picked_up.emit(held_roll)

	return true


# --------------------------------------------------
# MESSAGE CONTENT
# --------------------------------------------------

func get_held_message() -> Array[String]:
	if not is_holding_roll():
		return []

	return held_roll.get_message()


# --------------------------------------------------
# REMOVE ROLL
# --------------------------------------------------

func take_roll() -> MessageRoll:
	if not is_holding_roll():
		return null

	var roll: MessageRoll = held_roll
	held_roll = null

	roll_removed.emit()

	return roll


func discard_roll() -> void:
	if not is_holding_roll():
		return

	var roll: MessageRoll = take_roll()

	roll.queue_free()

	print("[MessageRollHolder] Roll discarded.")
