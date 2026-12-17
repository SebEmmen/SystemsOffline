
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

var message_ready_for_collection: bool = false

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

var is_powered: bool = false

var abbreviation_lookup: Dictionary = {}


func _ready() -> void:
	_setup_keys()

	if not SaveManager.puzzle_completed.is_connected(
		_on_puzzle_completed
	):
		SaveManager.puzzle_completed.connect(
			_on_puzzle_completed
		)

	refresh_power_state(false)


# --------------------------------------------------
# KEY SETUP
# --------------------------------------------------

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
			push_warning(
				"[Typewriter] Duplicate abbreviation: "
				+ key.abbreviation
			)
			continue

		abbreviation_lookup[key.abbreviation] = key


# --------------------------------------------------
# ENGINE POWER
# --------------------------------------------------

func has_engine_power() -> bool:
	if not requires_engine_power:
		return true

	if required_puzzle_ids.size() != 3:
		return false

	var checked_ids: Array[String] = []

	for puzzle_id in required_puzzle_ids:
		if puzzle_id.is_empty():
			return false

		if checked_ids.has(puzzle_id):
			return false

		checked_ids.append(puzzle_id)

		if not SaveManager.is_puzzle_completed(puzzle_id):
			return false

	return true


func _on_puzzle_completed(_id: String) -> void:
	refresh_power_state()


func refresh_power_state(
	animate: bool = true
) -> void:

	var was_powered: bool = is_powered

	is_powered = is_enabled and has_engine_power()

	for key in keys:
		if not is_instance_valid(key):
			continue

		key.can_interact = is_powered

		if not is_powered and key.has_method("set_hovered"):
			key.call("set_hovered", false)

	if is_instance_valid(current_sheet):
		current_sheet.set_powered(
			is_powered,
			animate and was_powered != is_powered
		)

	if was_powered != is_powered:
		if is_powered and animate:
			if is_instance_valid(power_on_sound):
				power_on_sound.play()

		power_state_changed.emit(is_powered)

	print(
		"[Typewriter] Power state: ",
		"ONLINE" if is_powered else "OFFLINE"
	)


# --------------------------------------------------
# KEY INPUT
# --------------------------------------------------

func _on_key_pressed(key: TypewriterKey) -> void:
	print(
		"[Typewriter] Key pressed: ",
		key.abbreviation,
		" | Type: ",
		key.key_type
	)

	if not is_enabled or not is_powered:
		print("[Typewriter] No power or disabled.")
		return

	if not is_instance_valid(current_sheet):
		print("[Typewriter] No message sheet assigned.")
		reject_stamp()
		return

	match key.key_type:

		TypewriterKey.KeyType.RESET:
			reset_message()

		TypewriterKey.KeyType.SUBMIT:
			print("[Typewriter] Submit key detected!")
			submit_message()

		_:
			add_stamp(key)


func add_stamp(key: TypewriterKey) -> void:
	if message_ready_for_collection:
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


# --------------------------------------------------
# MESSAGE SUBMISSION
# --------------------------------------------------

func submit_message() -> void:
	if not is_enabled or not is_powered:
		return
	
	if message_ready_for_collection:
		return
		
	if not is_instance_valid(current_sheet):
		reject_stamp()
		return

	if submit_sound:
		submit_sound.play()

	var message: Array[String] = current_sheet.get_message()

	print(
		"[Typewriter] Submitted message: ",
		" ".join(message)
	)

	message_submitted.emit(message.duplicate())

	var message_keys: Array[TypewriterKey] = []

	for abbreviation in message:

		if not abbreviation_lookup.has(abbreviation):
			_reject_message("UNKNOWN ABBREVIATION")
			return

		var key := abbreviation_lookup.get(
			abbreviation
		) as TypewriterKey

		if not is_instance_valid(key):
			_reject_message("UNKNOWN ABBREVIATION")
			return

		message_keys.append(key)

	var result: MessageValidator.ValidationResult = (
		MessageValidator.validate_message(message_keys)
	)

	var feedback: String = (
		MessageValidator.get_feedback(result)
	)

	if result == MessageValidator.ValidationResult.VALID:
		_accept_message(message, feedback)
	else:
		_reject_message(feedback)


func _accept_message(
	message: Array[String],
	feedback: String
) -> void:

	message_ready_for_collection = true

	current_sheet.show_feedback(
		"COLLECT SHEET",
		true
	)

	if accepted_sound:
		accepted_sound.play()

	print("[Typewriter] Message ready for collection.")

	collection_availability_changed.emit(true)
	message_accepted.emit(message.duplicate())


func _reject_message(feedback: String) -> void:
	message_ready_for_collection = false

	collection_availability_changed.emit(false)

	current_sheet.show_feedback(feedback, false)

	if error_sound:
		error_sound.play()

	print("[Typewriter] Message rejected: ", feedback)

	message_rejected.emit(feedback)

func can_collect_message() -> bool:
	return (
		is_enabled
		and is_powered
		and message_ready_for_collection
		and is_instance_valid(current_sheet)
	)


func collect_message() -> Array[String]:
	if not can_collect_message():
		return []

	var collected_message: Array[String] = (
		current_sheet.get_message()
	)

	reset_message()

	message_collected.emit(
		collected_message.duplicate()
	)

	print(
		"[Typewriter] Message collected: ",
		" ".join(collected_message)
	)

	return collected_message

# --------------------------------------------------
# RESET
# --------------------------------------------------

func reset_message() -> void:
	if not is_powered:
		return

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


# --------------------------------------------------
# SHEET MANAGEMENT
# --------------------------------------------------

func set_current_sheet(sheet: MessageSheet) -> void:
	current_sheet = sheet

	if is_instance_valid(current_sheet):
		current_sheet.set_powered(is_powered, false)


func remove_current_sheet() -> MessageSheet:
	var removed_sheet: MessageSheet = current_sheet
	current_sheet = null

	return removed_sheet
