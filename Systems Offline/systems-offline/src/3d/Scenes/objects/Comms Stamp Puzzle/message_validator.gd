
class_name MessageValidator
extends RefCounted

enum ValidationResult {
	VALID,
	INCOMPLETE,
	INVALID_OPENER,
	INVALID_CONTENT,
	INVALID_CLOSER,
	LOCATION_REQUEST,
	DEMAND_NOT_ALLOWED,
	QUESTION_REQUIRED,
	UNKNOWN_ABBREVIATION
}


static func validate_message(
	message: Array[TypewriterKey]
) -> ValidationResult:

	# Rule 1: Exactly three abbreviations.
	if message.size() != 3:
		return ValidationResult.INCOMPLETE

	for key in message:
		if not is_instance_valid(key):
			return ValidationResult.UNKNOWN_ABBREVIATION

	# Rule 2: Start with an opener.
	if message[0].key_type != TypewriterKey.KeyType.OPENER:
		return ValidationResult.INVALID_OPENER

	# Rule 3: Content in the middle.
	if message[1].key_type != TypewriterKey.KeyType.CONTENT:
		return ValidationResult.INVALID_CONTENT

	# Rule 4: End with a closer.
	if message[2].key_type != TypewriterKey.KeyType.CLOSER:
		return ValidationResult.INVALID_CLOSER

	# Rule 5: No location requests.
	for key in message:
		if key.asks_for_location:
			return ValidationResult.LOCATION_REQUEST

	# Rule 6: No demands.
	for key in message:
		if key.is_demand:
			return ValidationResult.DEMAND_NOT_ALLOWED

	# Rule 7: End with a question.
	if not message[2].is_question:
		return ValidationResult.QUESTION_REQUIRED

	return ValidationResult.VALID


static func get_feedback(
	result: ValidationResult
) -> String:

	match result:

		ValidationResult.VALID:
			return "MESSAGE ACCEPTED"

		ValidationResult.INCOMPLETE:
			return "MESSAGE INCOMPLETE"

		ValidationResult.INVALID_OPENER:
			return "INVALID MESSAGE OPENER"

		ValidationResult.INVALID_CONTENT:
			return "INVALID MESSAGE CONTENT"

		ValidationResult.INVALID_CLOSER:
			return "INVALID MESSAGE CLOSER"

		ValidationResult.LOCATION_REQUEST:
			return "LOCATION REQUEST DENIED"

		ValidationResult.DEMAND_NOT_ALLOWED:
			return "DEMANDS NOT PERMITTED"

		ValidationResult.QUESTION_REQUIRED:
			return "QUESTION REQUIRED"

		ValidationResult.UNKNOWN_ABBREVIATION:
			return "UNKNOWN ABBREVIATION"

	return "UNKNOWN ERROR"
