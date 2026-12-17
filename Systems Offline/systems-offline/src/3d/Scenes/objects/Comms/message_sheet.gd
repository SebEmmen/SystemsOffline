
extends Node3D
class_name MessageSheet

signal message_changed(message: Array[String])
signal sheet_full
signal sheet_cleared

@export_group("Message Slots")
@export var slots: Array[Label3D] = []

var message: Array[String] = []


func _ready() -> void:
	update_slots()


func add_stamp(abbreviation: String) -> bool:
	if is_full():
		return false

	if abbreviation.is_empty():
		return false

	message.append(abbreviation)
	update_slots()

	message_changed.emit(message.duplicate())

	if is_full():
		sheet_full.emit()

	return true


func clear_message() -> void:
	message.clear()
	update_slots()

	message_changed.emit(message.duplicate())
	sheet_cleared.emit()


func update_slots() -> void:
	for i in range(slots.size()):
		if not is_instance_valid(slots[i]):
			continue

		if i < message.size():
			slots[i].text = message[i]
		else:
			slots[i].text = ""


func is_full() -> bool:
	return message.size() >= slots.size()


func is_empty() -> bool:
	return message.is_empty()


func get_message() -> Array[String]:
	return message.duplicate()


func get_message_text() -> String:
	return " ".join(message)
