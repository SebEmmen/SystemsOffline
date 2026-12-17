
extends Node3D
class_name MessageSheet

signal message_changed(message: Array[String])
signal sheet_full
signal sheet_cleared

@export_group("Message Slots")
@export var slots: Array[Label3D] = []
@export var empty_slot_text: String = "----"

@export_group("Screen Visuals")
@export var screen_mesh: MeshInstance3D
@export var status_label: Label3D
@export var power_light: OmniLight3D

@export var stamp_color: Color = Color(0.55, 1.0, 0.95)
@export var empty_slot_color: Color = Color(0.25, 0.65, 0.65)
@export var emission_energy: float = 1.5

@export_group("Power Animation")
@export var startup_duration: float = 0.8
@export var powered_light_energy: float = 0.3

@export_group("Message Feedback")
@export var neutral_color: Color = Color(0.55, 1.0, 0.95)
@export var success_color: Color = Color(0.3, 1.0, 0.5)
@export var error_color: Color = Color(1.0, 0.3, 0.3)

var message: Array[String] = []
var is_powered: bool = false

var _screen_material: ShaderMaterial
var _power_tween: Tween


func _ready() -> void:
	_setup_screen_material()
	set_powered(is_powered, false)


# --------------------------------------------------
# POWER STATE
# --------------------------------------------------

func set_powered(
	powered: bool,
	animate: bool = true
) -> void:

	is_powered = powered

	if _power_tween and _power_tween.is_valid():
		_power_tween.kill()

	update_slots()

	if is_instance_valid(status_label):
		status_label.visible = is_powered
		reset_feedback()

	var target_power: float = 1.0 if powered else 0.0

	if is_instance_valid(_screen_material):
		if animate:
			var current_power: float = float(
				_screen_material.get_shader_parameter("power")
			)

			_power_tween = create_tween()

			_power_tween.tween_method(
				_set_screen_power,
				current_power,
				target_power,
				startup_duration
			).set_trans(Tween.TRANS_SINE).set_ease(
				Tween.EASE_IN_OUT
			)
		else:
			_set_screen_power(target_power)
	else:
		_set_screen_power(target_power)


func _set_screen_power(value: float) -> void:
	if is_instance_valid(_screen_material):
		_screen_material.set_shader_parameter(
			"power",
			value
		)

	if is_instance_valid(power_light):
		power_light.visible = value > 0.0
		power_light.light_energy = (
			value * powered_light_energy
		)


func _setup_screen_material() -> void:
	if not is_instance_valid(screen_mesh):
		return

	var material: Material = (
		screen_mesh.get_active_material(0)
	)

	if material is ShaderMaterial:
		_screen_material = (
			material.duplicate() as ShaderMaterial
		)

		screen_mesh.set_surface_override_material(
			0,
			_screen_material
		)


# --------------------------------------------------
# STAMP INPUT
# --------------------------------------------------

func add_stamp(abbreviation: String) -> bool:
	if not is_powered:
		return false

	if is_full():
		return false

	if abbreviation.is_empty():
		return false

	message.append(abbreviation)
	update_slots()
	reset_feedback()

	message_changed.emit(message.duplicate())

	if is_full():
		sheet_full.emit()

	return true


func clear_message() -> void:
	message.clear()

	update_slots()
	reset_feedback()

	message_changed.emit(message.duplicate())
	sheet_cleared.emit()


# --------------------------------------------------
# DISPLAY
# --------------------------------------------------

func update_slots() -> void:
	for i in range(slots.size()):
		var slot: Label3D = slots[i]

		if not is_instance_valid(slot):
			continue

		slot.visible = is_powered

		if not is_powered:
			slot.text = ""
			continue

		if i < message.size():
			slot.text = message[i]
			slot.modulate = stamp_color
			slot.outline_modulate = Color.BLACK
		else:
			slot.text = empty_slot_text
			slot.modulate = empty_slot_color
			slot.outline_modulate = Color.BLACK


# --------------------------------------------------
# MESSAGE INFORMATION
# --------------------------------------------------

func is_full() -> bool:
	return message.size() >= slots.size()


func is_empty() -> bool:
	return message.is_empty()


func get_message() -> Array[String]:
	return message.duplicate()


func get_message_text() -> String:
	return " ".join(message)
	
func show_feedback(
	feedback: String,
	success: bool
) -> void:

	print("[MessageSheet] Received feedback: ", feedback)

	if not is_powered:
		push_warning("[MessageSheet] Screen is not powered!")
		return

	if not is_instance_valid(status_label):
		push_warning("[MessageSheet] Status Label is not assigned!")
		return

	status_label.show()
	status_label.text = feedback

	status_label.modulate = (
		success_color if success else error_color
	)

	print("[MessageSheet] Feedback displayed: ", status_label.text)


func reset_feedback() -> void:
	if not is_instance_valid(status_label):
		return

	status_label.text = "AWAITING INPUT"
	status_label.modulate = neutral_color
