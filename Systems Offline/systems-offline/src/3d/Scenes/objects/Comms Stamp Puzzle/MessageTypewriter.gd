
extends Node3D
class_name MessageTypewriter

signal stamp_added(abbreviation: String)
signal stamp_rejected
signal message_reset

@export_group("Typewriter")
@export var keys: Array[TypewriterKey] = []
@export var current_sheet: MessageSheet

@export_group("Audio")
@export var stamp_sound: AudioStreamPlayer3D
@export var error_sound: AudioStreamPlayer3D
@export var reset_sound: AudioStreamPlayer3D

@export_group("Settings")
@export var is_enabled: bool = true


func _ready() -> void:
	for key in keys:
		if not is_instance_valid(key):
			continue

		if not key.key_pressed.is_connected(_on_key_pressed):
			key.key_pressed.connect(_on_key_pressed)


func _on_key_pressed(key: TypewriterKey) -> void:
	if not is_enabled:
		return

	if not is_instance_valid(current_sheet):
		reject_stamp()
		return

	if key.key_type == TypewriterKey.KeyType.RESET:
		reset_message()
		return

	var success: bool = current_sheet.add_stamp(
		key.abbreviation
	)

	if success:
		if stamp_sound:
			stamp_sound.play()

		stamp_added.emit(key.abbreviation)
	else:
		reject_stamp()


func reset_message() -> void:
	if not is_instance_valid(current_sheet):
		return

	current_sheet.clear_message()

	if reset_sound:
		reset_sound.play()

	message_reset.emit()


func reject_stamp() -> void:
	if error_sound:
		error_sound.play()

	stamp_rejected.emit()


func set_current_sheet(sheet: MessageSheet) -> void:
	current_sheet = sheet


func remove_current_sheet() -> MessageSheet:
	var removed_sheet: MessageSheet = current_sheet
	current_sheet = null

	return removed_sheet
