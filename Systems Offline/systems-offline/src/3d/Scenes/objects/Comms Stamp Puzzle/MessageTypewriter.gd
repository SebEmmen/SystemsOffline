extends Node3D
class_name MessageTypewriter

signal stamp_added(abbreviation: String)
signal stamp_rejected
signal message_reset
signal power_state_changed(powered: bool)
signal message_submitted(message: Array[String])
signal message_accepted(message: Array[String])
signal message_rejected(reason: String)
signal message_collected(message: Array[String])
signal collection_availability_changed(available: bool)

@export_group("Typewriter")
@export var keys: Array[TypewriterKey] = []
@export var current_sheet: MessageSheet

@export_group("Power Requirements")
@export var requires_engine_power: bool = true
@export var required_puzzle_ids: Array[String] = []

@export_group("Audio")
@export var stamp_sound: AudioStreamPlayer3D
@export var error_sound: AudioStreamPlayer3D
@export var reset_sound: AudioStreamPlayer3D
@export var power_on_sound: AudioStreamPlayer3D
@export var submit_sound: AudioStreamPlayer3D
@export var accepted_sound: AudioStreamPlayer3D

@export_group("Settings")
@export var is_enabled: bool = true
@export var debug_enabled: bool = true

var is_powered: bool = false
var message_ready_for_collection: bool = false
var abbreviation_lookup: Dictionary = {}

# Only the message that actually passed validation can be printed.
var _accepted_message: Array[String] = []


func _ready() -> void:
	_setup_keys()

	if not SaveManager.puzzle_completed.is_connected(_on_puzzle_completed):
		SaveManager.puzzle_completed.connect(_on_puzzle_completed)

	refresh_power_state(false)


# KEY SETUP

func _setup_keys() -> void:
	abbreviation_lookup.clear()

	for key in keys:
		if not is_instance_valid(key):
			continue

		if not key.key_pressed.is_connected(_on_key_pressed):
			key.key_pressed.connect(_on_key_pressed)

		if key.key_type == TypewriterKey.KeyType.RESET:
			continue
		if key.key_type == TypewriterKey.KeyType.SUBMIT:
			continue
		if key.abbreviation.is_empty():
			continue

		if abbreviation_lookup.has(key.abbreviation):
			push_warning("[Typewriter] Duplicate abbreviation: " + key.abbreviation)
			continue

		abbreviation_lookup[key.abbreviation] = key


# ENGINE POWER

func has_engine_power() -> bool:
	if not requires_engine_power:
		return true

	if required_puzzle_ids.size() != 3:
		return false

	var checked_ids: Array[String] = []
	for puzzle_id in required_puzzle_ids:
		if puzzle_id.is_empty() or checked_ids.has(puzzle_id):
			return false

		checked_ids.append(puzzle_id)

		if not SaveManager.is_puzzle_completed(puzzle_id):
			return false

	return true


func _on_puzzle_completed(_id: String) -> void:
	refresh_power_state()


func refresh_power_state(animate: bool = true) -> void:
	var was_powered: bool = is_powered
	is_powered = is_enabled and has_engine_power()

	for key in keys:
		if not is_instance_valid(key):
			continue

		key.can_interact = is_powered

		if not is_powered and key.has_method("set_hovered"):
			key.call("set_hovered", false)

	if is_instance_valid(current_sheet):
		# Do not reset the status display on unrelated puzzle events.
		if not animate or current_sheet.is_powered != is_powered:
			current_sheet.set_powered(is_powered, animate and was_powered != is_powered)

		# Restore accepted-message feedback if reapplying power.
		if is_powered and can_collect_message():
			current_sheet.show_feedback("READY TO PRINT", true)

	if was_powered != is_powered:
		if is_powered and animate and is_instance_valid(power_on_sound):
			power_on_sound.play()
		power_state_changed.emit(is_powered)
		collection_availability_changed.emit(can_collect_message())

	_log("Power state: " + ("ONLINE" if is_powered else "OFFLINE"))


# KEY INPUT

func _on_key_pressed(key: TypewriterKey) -> void:
	if not is_instance_valid(key):
		return

	_log("Key pressed: %s | Type: %s" % [key.abbreviation, key.key_type])

	if not _can_use_sheet():
		return

	match key.key_type:
		TypewriterKey.KeyType.RESET:
			reset_message()
		TypewriterKey.KeyType.SUBMIT:
			submit_message()
		_:
			add_stamp(key)


func _can_use_sheet() -> bool:
	if not is_enabled or not is_powered:
		_log("Input blocked: typewriter offline or disabled.")
		return false

	if not is_instance_valid(current_sheet):
		push_warning("[Typewriter] Current Sheet is missing!")
		return false

	# Keep the visual sheet synchronized with the actual machine power.
	if not current_sheet.is_powered:
		_log("Resynchronizing sheet power.")
		current_sheet.set_powered(true, false)

	if current_sheet.slots.is_empty():
		push_warning("[Typewriter] No Label3D slots assigned on Current Sheet.")
		return false

	return true


func add_stamp(key: TypewriterKey) -> void:
	if not _can_use_sheet() or not is_instance_valid(key):
		return

	_recover_collection_state()

	if message_ready_for_collection:
		_log("Input blocked: print the accepted message or press RESET.")
		return

	if current_sheet.is_full():
		_log("Input blocked: sheet full. Submit or reset the message.")
		reject_stamp()
		return

	if key.abbreviation.is_empty():
		reject_stamp()
		return

	if not current_sheet.add_stamp(key.abbreviation):
		_log("MessageSheet rejected stamp: " + key.abbreviation)
		reject_stamp()
		return

	if is_instance_valid(stamp_sound):
		stamp_sound.play()

	stamp_added.emit(key.abbreviation)
	_log("Stamp added: %s | Message: %s" % [
		key.abbreviation, current_sheet.get_message_text()
	])


# SUBMISSION AND VALIDATION

func submit_message() -> void:
	if not _can_use_sheet():
		return

	_recover_collection_state()

	if message_ready_for_collection:
		_log("Message already accepted. Print it or press RESET.")
		return

	if is_instance_valid(submit_sound):
		submit_sound.play()

	var message: Array[String] = current_sheet.get_message()
	_log("Submitted message: " + " ".join(message))

	message_submitted.emit(message.duplicate())

	var message_keys: Array[TypewriterKey] = []
	for abbreviation in message:
		var key := abbreviation_lookup.get(abbreviation) as TypewriterKey
		if not is_instance_valid(key):
			_reject_message("UNKNOWN ABBREVIATION")
			return
		message_keys.append(key)

	var result: MessageValidator.ValidationResult = (
		MessageValidator.validate_message(message_keys)
	)
	var feedback: String = MessageValidator.get_feedback(result)

	if result == MessageValidator.ValidationResult.VALID:
		_accept_message(message, feedback)
	else:
		_reject_message(feedback)


func _accept_message(message: Array[String], _feedback: String) -> void:
	_accepted_message = message.duplicate()
	message_ready_for_collection = true

	current_sheet.show_feedback("READY TO PRINT", true)

	if is_instance_valid(accepted_sound):
		accepted_sound.play()

	_log("Message ready for printing.")
	collection_availability_changed.emit(can_collect_message())
	message_accepted.emit(message.duplicate())


func _reject_message(feedback: String) -> void:
	_clear_collection_state()

	if is_instance_valid(current_sheet):
		current_sheet.show_feedback(feedback, false)

	if is_instance_valid(error_sound):
		error_sound.play()

	_log("Message rejected: " + feedback)
	collection_availability_changed.emit(false)
	message_rejected.emit(feedback)


# COLLECTION AND RESET

func can_collect_message() -> bool:
	return (
		is_enabled
		and is_powered
		and is_instance_valid(current_sheet)
		and current_sheet.is_powered
		and message_ready_for_collection
		and not _accepted_message.is_empty()
		and not current_sheet.is_empty()
		and current_sheet.get_message() == _accepted_message
	)


func _clear_collection_state() -> void:
	message_ready_for_collection = false
	_accepted_message.clear()


func _recover_collection_state() -> void:
	if not message_ready_for_collection:
		return

	if can_collect_message():
		return

	_clear_collection_state()

	if is_instance_valid(current_sheet):
		current_sheet.reset_feedback()

	collection_availability_changed.emit(false)
	_log("Recovered from stale collection state.")


func collect_message() -> Array[String]:
	if not can_collect_message():
		_log("Ignored collect_message(): no accepted message available.")
		if debug_enabled and OS.is_debug_build():
			print_stack()
		_recover_collection_state()
		return []

	# Copy first; clear the acceptance state BEFORE any reset signals.
	# This prevents a second/reentrant collection from consuming another message.
	var collected_message: Array[String] = _accepted_message.duplicate()
	_clear_collection_state()

	current_sheet.clear_message()

	collection_availability_changed.emit(false)
	message_reset.emit()
	message_collected.emit(collected_message.duplicate())

	_log("Message collected: " + " ".join(collected_message))
	return collected_message


func reset_message() -> void:
	if not _can_use_sheet():
		return

	_clear_collection_state()
	current_sheet.clear_message()

	if is_instance_valid(reset_sound):
		reset_sound.play()

	collection_availability_changed.emit(false)
	message_reset.emit()
	_log("Message reset. Ready for input.")


func reject_stamp() -> void:
	if is_instance_valid(error_sound):
		error_sound.play()
	stamp_rejected.emit()


# OPTIONAL SHEET MANAGEMENT

func set_current_sheet(sheet: MessageSheet) -> void:
	_clear_collection_state()
	current_sheet = sheet
	if is_instance_valid(current_sheet):
		current_sheet.set_powered(is_powered, false)
	collection_availability_changed.emit(false)


func remove_current_sheet() -> MessageSheet:
	var removed_sheet: MessageSheet = current_sheet
	current_sheet = null
	_clear_collection_state()
	collection_availability_changed.emit(false)
	return removed_sheet


func _log(message: String) -> void:
	if debug_enabled:
		print("[Typewriter] ", message)
