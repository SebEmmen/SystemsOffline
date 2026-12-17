
extends Node3D
class_name MessageRoll

signal message_assigned(message: Array[String])

var message: Array[String] = []


func set_message(new_message: Array[String]) -> void:
	message = new_message.duplicate()
	message_assigned.emit(message.duplicate())


func get_message() -> Array[String]:
	return message.duplicate()


func get_message_text() -> String:
	return " ".join(message)


func set_collision_enabled(enabled: bool) -> void:
	var shapes := find_children(
		"*",
		"CollisionShape3D",
		true,
		false
	)

	for shape in shapes:
		var collision := shape as CollisionShape3D

		if collision:
			collision.set_deferred(
				"disabled",
				not enabled
			)
