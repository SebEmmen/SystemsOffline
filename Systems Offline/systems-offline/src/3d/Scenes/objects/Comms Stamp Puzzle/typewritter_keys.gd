
@tool
class_name TypewriterKey
extends InteractableComponent

signal key_pressed(key: TypewriterKey)

enum KeyType {
	OPENER,
	CONTENT,
	CLOSER,
	RESET,
	SUBMIT
}

@export_group("Key Information")
@export var abbreviation: String = "":
	set(value):
		abbreviation = value
		_update_label()

@export var meaning: String = ""
@export var key_type: KeyType = KeyType.CONTENT

@export_group("Message Rules")
@export var is_question: bool = false
@export var is_demand: bool = false
@export var asks_for_location: bool = false

@export_group("Key Visuals")
@export var abbreviation_label: Label3D:
	set(value):
		abbreviation_label = value
		_update_label()

@export_group("Key Animation")
@export var press_distance: float = 0.015
@export var press_duration: float = 0.08

var _is_pressed: bool = false
var _original_position: Vector3


func _ready() -> void:
	interaction_type = InteractionType.BUTTON

	_update_label()

	if Engine.is_editor_hint():
		return

	super._ready()

	if is_instance_valid(object_ref):
		_original_position = object_ref.position


func interact() -> void:
	if Engine.is_editor_hint():
		return

	if not can_interact or _is_pressed:
		return

	if is_locked_lore_reward():
		return

	press()


func press() -> void:
	if Engine.is_editor_hint():
		return

	if not can_interact or _is_pressed:
		return

	_is_pressed = true

	play_primary_se()

	key_pressed.emit(self)

	record_quest_event()

	if is_instance_valid(object_ref):
		await _animate_press()

	_is_pressed = false


func _animate_press() -> void:
	var pressed_position: Vector3 = (
		_original_position
		+ Vector3.DOWN * press_distance
	)

	var tween: Tween = create_tween()

	tween.tween_property(
		object_ref,
		"position",
		pressed_position,
		press_duration
	).set_trans(Tween.TRANS_QUAD)

	tween.tween_property(
		object_ref,
		"position",
		_original_position,
		press_duration
	).set_trans(Tween.TRANS_QUAD)

	await tween.finished


func _update_label() -> void:
	if is_instance_valid(abbreviation_label):
		abbreviation_label.text = abbreviation
