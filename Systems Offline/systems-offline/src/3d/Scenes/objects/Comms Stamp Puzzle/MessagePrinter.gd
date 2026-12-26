@tool
extends InteractableComponent
class_name MessagePrinter

signal printing_started
signal printing_finished
signal printed_message_collected(message: Array[String])

@export_group("References")
@export var typewriter: MessageTypewriter
@export var roll_scene: PackedScene

@export_group("Printer Positions")
@export var print_start: Marker3D
@export var print_output: Marker3D

@export_group("Printer Settings")
@export_range(0.05, 10.0, 0.05) var printing_duration: float = 1.5
@export var output_rotation_degrees: Vector3 = Vector3.ZERO
@export_range(0.01, 5.0, 0.01) var output_scale: float = 1.0

@export_group("Printer Visuals")
@export var status_label: Label3D
@export var status_light: MeshInstance3D
@export var highlight_mesh: MeshInstance3D
@export var hover_material: Material

@export_group("Status Colors")
@export var idle_color: Color = Color(0.3, 0.8, 0.9)
@export var ready_color: Color = Color(0.3, 1.0, 0.5)
@export var printing_color: Color = Color(1.0, 0.7, 0.2)

@export_group("Printer Audio")
@export var print_sound: AudioStreamPlayer3D
@export var finished_sound: AudioStreamPlayer3D

var is_printing: bool = false
var printed_roll: MessageRoll
var _light_material: StandardMaterial3D

func _ready() -> void:
	interaction_type = InteractionType.BUTTON
	if Engine.is_editor_hint():
		return

	can_interact = false
	super._ready()

	if is_instance_valid(status_light):
		var material := status_light.get_active_material(0) as StandardMaterial3D
		if material != null:
			_light_material = material.duplicate() as StandardMaterial3D
			status_light.material_override = _light_material

	if is_instance_valid(typewriter):
		typewriter.collection_availability_changed.connect(_on_collection_availability_changed)
		typewriter.power_state_changed.connect(_on_power_state_changed)
	else:
		push_warning("[Printer] Assign the MessageTypewriter in the room instance.")

	_refresh_availability()

func has_power() -> bool:
	return is_instance_valid(typewriter) and typewriter.is_powered

func _on_collection_availability_changed(_available: bool) -> void:
	_refresh_availability()

func _on_power_state_changed(_powered: bool) -> void:
	_refresh_availability()

func _refresh_availability() -> void:
	if not has_power():
		can_interact = false
		if is_instance_valid(status_label):
			status_label.hide()
		_set_light(Color(0.08, 0.13, 0.14), false)
	elif is_printing:
		can_interact = false
		_set_status("PRINTING...", printing_color)
	elif is_instance_valid(printed_roll):
		can_interact = true
		_set_status("COLLECT SCROLL", ready_color)
	elif typewriter.can_collect_message():
		can_interact = true
		_set_status("READY TO PRINT", ready_color)
	else:
		can_interact = false
		_set_status("AWAITING MESSAGE", idle_color)

	if not can_interact:
		set_hovered(false)

func interact() -> void:
	if Engine.is_editor_hint():
		return
	if not has_power() or not can_interact or is_printing or is_locked_lore_reward():
		return
	if is_instance_valid(printed_roll):
		collect_printed_message()
	elif typewriter.can_collect_message():
		print_message()

func print_message() -> void:
	if not has_power() or is_printing or is_instance_valid(printed_roll):
		return
	if not typewriter.can_collect_message():
		return
	if roll_scene == null or not is_instance_valid(print_start) or not is_instance_valid(print_output):
		push_warning("[Printer] Assign the roll scene and both print markers.")
		return

	var instance: Node = roll_scene.instantiate()
	var roll := instance as MessageRoll
	if roll == null:
		instance.free()
		push_error("[Printer] Roll scene root must use MessageRoll.gd.")
		return

	is_printing = true
	_refresh_availability()

	var message: Array[String] = typewriter.collect_message()
	if message.is_empty():
		roll.free()
		is_printing = false
		_refresh_availability()
		return

	print_output.add_child(roll)
	roll.position = print_output.to_local(print_start.global_position)
	roll.rotation_degrees = output_rotation_degrees
	roll.scale *= output_scale
	roll.set_message(message)
	roll.set_collision_enabled(false)
	printed_roll = roll

	print("[Printer] Printing: ", " ".join(message))
	printing_started.emit()
	if is_instance_valid(print_sound):
		print_sound.play()

	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(roll, "position", Vector3.ZERO, printing_duration)
	await tween.finished

	is_printing = false
	if is_instance_valid(print_sound):
		print_sound.stop()
	if is_instance_valid(finished_sound):
		finished_sound.play()
	_refresh_availability()
	if is_instance_valid(printed_roll):
		printing_finished.emit()

func collect_printed_message() -> void:
	if not has_power() or is_printing or not is_instance_valid(printed_roll):
		return
	var holder := get_tree().get_first_node_in_group("message_roll_holder") as MessageRollHolder
	if not is_instance_valid(holder):
		push_warning("[Printer] MessageRollHolder not found.")
		return
	if not holder.can_pick_up_roll():
		Notification.show_message("I need to free my hands first.", true)
		return

	var message: Array[String] = printed_roll.get_message()
	if not holder.pick_up_roll(message):
		return
	printed_roll.queue_free()
	printed_roll = null
	play_primary_se()
	record_quest_event()
	_refresh_availability()
	printed_message_collected.emit(message.duplicate())
	print("[Printer] Message collected: ", " ".join(message))

func _set_status(status: String, color: Color) -> void:
	if is_instance_valid(status_label):
		status_label.show()
		status_label.text = status
		status_label.modulate = color
	_set_light(color, true)

func _set_light(color: Color, powered: bool) -> void:
	if is_instance_valid(_light_material):
		_light_material.albedo_color = color
		_light_material.emission_enabled = powered
		_light_material.emission = color
		_light_material.emission_energy_multiplier = 1.25 if powered else 0.0

func set_hovered(hovered: bool) -> void:
	if is_instance_valid(highlight_mesh):
		highlight_mesh.material_overlay = hover_material if hovered and can_interact else null
