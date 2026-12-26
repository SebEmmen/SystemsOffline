@tool
extends InteractableComponent
class_name MessageDeliveryTube

signal message_sent(tube_id: String, message: Array[String])
signal message_received(message: Array[String])
signal response_collected(message: Array[String])

@export_group("Delivery Tube")
@export var tube_id: String = "tube_middle"
@export var insert_position: Marker3D
@export var exit_position: Marker3D
@export var insertion_duration: float = 0.4
@export var travel_duration: float = 1.2
@export var send_delay: float = 0.3

@export_group("Scroll Transform")
@export var scroll_rotation_degrees: Vector3 = Vector3.ZERO:
	set(value):
		scroll_rotation_degrees = value
		_update_scroll_transform()

# Absolute local scale relative to InsertPosition, not the held scroll scale.
@export_range(0.001, 10.0, 0.001, "or_greater") var scroll_scale: float = 1.0:
	set(value):
		scroll_scale = maxf(value, 0.001)
		_update_scroll_transform()

@export_group("Tube Door")
@export var door_open_mesh: Node3D
@export var door_closed_mesh: Node3D

@export_group("Incoming Messages")
@export var response_roll_scene: PackedScene
@export var receive_duration: float = 1.5
@export var response_sound: AudioStreamPlayer3D
@export var collection_sound: AudioStreamPlayer3D

@export_group("Tube Lights")
@export var green_light_on: Node3D
@export var green_light_off: Node3D
@export var red_light_on: Node3D
@export var red_light_off: Node3D

@export_group("Glass Emission")
@export var glass_mesh: MeshInstance3D
@export var glass_surface_index: int = 0
@export var glass_emission_color: Color = Color(0.1, 0.8, 0.85)
@export var glass_emission_off: float = 0.0
@export var glass_emission_on: float = 0.8
@export var glass_emission_sending: float = 1.5
@export var glass_power_duration: float = 0.8

@export_group("Hover")
@export var highlight_mesh: MeshInstance3D
@export var hover_material: Material

@export_group("Availability")
@export var typewriter: MessageTypewriter
@export var tube_enabled: bool = true

var is_sending: bool = false
var is_receiving: bool = false
var awaiting_response: bool = false

var incoming_roll: MessageRoll

var _glass_material: StandardMaterial3D
var _glass_tween: Tween


func _ready() -> void:
	interaction_type = InteractionType.BUTTON

	if Engine.is_editor_hint():
		return

	can_interact = false

	super._ready()

	_setup_glass_material()

	if not SaveManager.puzzle_completed.is_connected(
		_on_puzzle_completed
	):
		SaveManager.puzzle_completed.connect(
			_on_puzzle_completed
		)

	_refresh_availability(false)


# --------------------------------------------------
# SCROLL TRANSFORM
# --------------------------------------------------

func _update_scroll_transform() -> void:
	# The incoming response can be adjusted while travelling or waiting.
	if not is_instance_valid(incoming_roll):
		return

	_apply_scroll_transform(incoming_roll)


func _apply_scroll_transform(roll: MessageRoll) -> void:
	if not is_instance_valid(roll):
		return

	roll.rotation_degrees = scroll_rotation_degrees
	roll.scale = Vector3.ONE * scroll_scale


# --------------------------------------------------
# ENGINE POWER
# --------------------------------------------------

func has_power() -> bool:
	if not is_instance_valid(typewriter):
		return false

	return typewriter.has_engine_power()


func _on_puzzle_completed(_id: String) -> void:
	_refresh_availability()


# --------------------------------------------------
# AVAILABILITY
# --------------------------------------------------

func _refresh_availability(
	animate: bool = true
) -> void:

	var powered: bool = has_power()

	_update_glass_emission(powered, animate)

	# Engine offline.
	if not powered:
		can_interact = false
		set_tube_lights(false, false)
		set_door_open(false)
		set_hovered(false)
		return

	# Tube disabled.
	if not tube_enabled:
		can_interact = false
		set_tube_lights(false, true)
		set_door_open(false)
		set_hovered(false)
		return

	# Sending, receiving or waiting for a response.
	if is_sending or is_receiving or awaiting_response:
		can_interact = false
		set_tube_lights(false, true)
		set_door_open(false)
		set_hovered(false)
		return

	# Available for sending or collecting.
	can_interact = true
	set_tube_lights(true, false)
	set_door_open(true)


func set_awaiting_response(waiting: bool) -> void:
	awaiting_response = waiting
	_refresh_availability()


# --------------------------------------------------
# INTERACTION
# --------------------------------------------------

func interact() -> void:
	if Engine.is_editor_hint():
		return

	if not has_power() or not tube_enabled:
		return

	if not can_interact:
		return

	if is_sending or is_receiving or awaiting_response:
		return

	if is_locked_lore_reward():
		return

	var holder := get_tree().get_first_node_in_group(
		"message_roll_holder"
	) as MessageRollHolder

	if not is_instance_valid(holder):
		push_warning("[DeliveryTube] Holder not found.")
		return

	# Collecting a response takes priority.
	if is_instance_valid(incoming_roll):
		collect_response(holder)
		return

	# Otherwise, send the held message.
	if not holder.is_holding_roll():
		Notification.show_message(
			"I need a message to send.",
			true
		)
		return

	if not is_instance_valid(insert_position):
		push_warning("[DeliveryTube] Missing insert marker.")
		return

	if not is_instance_valid(exit_position):
		push_warning("[DeliveryTube] Missing exit marker.")
		return

	var roll: MessageRoll = holder.take_roll()

	if not is_instance_valid(roll):
		return

	send_roll(roll)


# --------------------------------------------------
# OUTGOING MESSAGES
# --------------------------------------------------

func send_roll(roll: MessageRoll) -> void:
	if not is_instance_valid(roll):
		return

	is_sending = true
	_refresh_availability()

	# Keep the door open during insertion.
	set_door_open(true)

	var message: Array[String] = roll.get_message()

	print(
		"[DeliveryTube] Sending through ",
		tube_id,
		": ",
		" ".join(message)
	)

	# Detach the roll from the player's camera.
	roll.reparent(insert_position, true)
	roll.set_collision_enabled(false)

	play_primary_se()

	# Move the roll into the tube.
	var insertion_tween := create_tween()

	insertion_tween.set_trans(Tween.TRANS_SINE)
	insertion_tween.set_ease(Tween.EASE_IN_OUT)
	insertion_tween.set_parallel(true)

	insertion_tween.tween_property(
		roll,
		"position",
		Vector3.ZERO,
		insertion_duration
	)

	insertion_tween.tween_property(
		roll,
		"rotation_degrees",
		scroll_rotation_degrees,
		insertion_duration
	)

	insertion_tween.tween_property(
		roll,
		"scale",
		Vector3.ONE * scroll_scale,
		insertion_duration
	)

	await insertion_tween.finished

	if not is_instance_valid(roll):
		is_sending = false
		_refresh_availability()
		return

	# Reapply current Inspector values in case they changed during insertion.
	_apply_scroll_transform(roll)

	print("[DeliveryTube] Scroll transform | Rotation: ",
		roll.rotation_degrees, " | Scale: ", roll.scale)

	# Close the door once the roll is inside.
	set_door_open(false)

	await get_tree().create_timer(send_delay).timeout

	if not is_instance_valid(roll):
		is_sending = false
		_refresh_availability()
		return

	play_secondary_se()

	# Send the roll upwards.
	var send_tween := create_tween()

	send_tween.set_trans(Tween.TRANS_QUAD)
	send_tween.set_ease(Tween.EASE_IN)

	send_tween.tween_property(
		roll,
		"global_position",
		exit_position.global_position,
		travel_duration
	)

	await send_tween.finished

	if is_instance_valid(roll):
		roll.queue_free()

	play_tertiary_se()

	print(
		"[DeliveryTube] Message delivered: ",
		" ".join(message)
	)

	is_sending = false

	record_quest_event()

	# Allow the puzzle controller to decide whether
	# the tube should wait for a response.
	message_sent.emit(
		tube_id,
		message.duplicate()
	)

	_refresh_availability()


# --------------------------------------------------
# INCOMING MESSAGES
# --------------------------------------------------

func receive_message(message: Array[String]) -> bool:
	if not has_power() or not tube_enabled:
		return false

	if is_sending or is_receiving:
		return false

	if is_instance_valid(incoming_roll):
		return false

	if response_roll_scene == null:
		push_warning(
			"[DeliveryTube] Response roll scene not assigned."
		)
		return false

	if not is_instance_valid(insert_position):
		push_warning("[DeliveryTube] Missing insert marker.")
		return false

	if not is_instance_valid(exit_position):
		push_warning("[DeliveryTube] Missing exit marker.")
		return false

	var instance: Node = response_roll_scene.instantiate()
	var roll := instance as MessageRoll

	if roll == null:
		instance.free()

		push_error(
			"[DeliveryTube] Invalid response roll scene."
		)
		return false

	is_receiving = true
	awaiting_response = false

	_refresh_availability()

	# Use InsertPosition as the transform reference throughout the journey.
	# Spawn at the exit in world space, keeping the same orientation and size
	# as the outgoing scroll inside the tube.
	insert_position.add_child(roll)

	roll.global_position = exit_position.global_position
	incoming_roll = roll
	_apply_scroll_transform(roll)

	roll.set_message(message)
	roll.set_collision_enabled(false)

	if response_sound:
		response_sound.play()

	print(
		"[DeliveryTube] Receiving message: ",
		" ".join(message)
	)

	# Move the response down through the tube.
	var receive_tween := create_tween()

	receive_tween.set_trans(Tween.TRANS_QUAD)
	receive_tween.set_ease(Tween.EASE_OUT)

	receive_tween.tween_property(
		roll,
		"global_position",
		insert_position.global_position,
		receive_duration
	)

	await receive_tween.finished

	if not is_instance_valid(roll):
		incoming_roll = null
		is_receiving = false
		_refresh_availability()
		return false

	# The response is already parented to InsertPosition.
	roll.position = Vector3.ZERO
	_apply_scroll_transform(roll)

	print("[DeliveryTube] Response transform | Rotation: ",
		roll.rotation_degrees, " | Scale: ", roll.scale)

	is_receiving = false

	_refresh_availability()

	message_received.emit(message.duplicate())

	Notification.show_message(
		"A response has arrived!",
		true
	)

	print("[DeliveryTube] Response ready for collection.")

	return true


# --------------------------------------------------
# RESPONSE COLLECTION
# --------------------------------------------------

func collect_response(
	holder: MessageRollHolder
) -> void:

	if is_receiving:
		return

	if not is_instance_valid(incoming_roll):
		return

	if not is_instance_valid(holder):
		return

	if not holder.can_pick_up_roll():
		Notification.show_message(
			"I need to free my hands first.",
			true
		)
		return

	var message: Array[String] = (
		incoming_roll.get_message()
	)

	if not holder.pick_up_roll(message):
		return

	incoming_roll.queue_free()
	incoming_roll = null

	if collection_sound:
		collection_sound.play()

	_refresh_availability()

	response_collected.emit(message.duplicate())

	print(
		"[DeliveryTube] Response collected: ",
		" ".join(message)
	)


# --------------------------------------------------
# TUBE DOOR
# --------------------------------------------------

func set_door_open(open: bool) -> void:
	if is_instance_valid(door_open_mesh):
		door_open_mesh.visible = open

	if is_instance_valid(door_closed_mesh):
		door_closed_mesh.visible = not open


# --------------------------------------------------
# INDICATOR LIGHTS
# --------------------------------------------------

func set_tube_lights(
	green: bool,
	red: bool
) -> void:

	if is_instance_valid(green_light_on):
		green_light_on.visible = green

	if is_instance_valid(green_light_off):
		green_light_off.visible = not green

	if is_instance_valid(red_light_on):
		red_light_on.visible = red

	if is_instance_valid(red_light_off):
		red_light_off.visible = not red


# --------------------------------------------------
# GLASS MATERIAL
# --------------------------------------------------

func _setup_glass_material() -> void:
	if not is_instance_valid(glass_mesh):
		return

	if glass_mesh.mesh == null:
		return

	if glass_surface_index < 0:
		return

	if glass_surface_index >= glass_mesh.mesh.get_surface_count():
		return

	var material: Material = glass_mesh.get_active_material(
		glass_surface_index
	)

	if not material is StandardMaterial3D:
		push_warning(
			"[DeliveryTube] Glass requires StandardMaterial3D."
		)
		return

	_glass_material = material.duplicate() as StandardMaterial3D

	_glass_material.emission_enabled = true
	_glass_material.emission = glass_emission_color
	_glass_material.emission_energy_multiplier = glass_emission_off

	if glass_mesh.material_override != null:
		glass_mesh.material_override = _glass_material
	else:
		glass_mesh.set_surface_override_material(
			glass_surface_index,
			_glass_material
		)


func _update_glass_emission(
	powered: bool,
	animate: bool = true
) -> void:

	if not is_instance_valid(_glass_material):
		return

	var target_emission: float = glass_emission_off

	if powered:
		if is_sending or is_receiving:
			target_emission = glass_emission_sending
		else:
			target_emission = glass_emission_on

	if _glass_tween and _glass_tween.is_valid():
		_glass_tween.kill()

	if not animate:
		_glass_material.emission_energy_multiplier = target_emission
		return

	_glass_tween = create_tween()

	_glass_tween.tween_property(
		_glass_material,
		"emission_energy_multiplier",
		target_emission,
		glass_power_duration
	).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)


# --------------------------------------------------
# HOVER
# --------------------------------------------------

func set_hovered(hovered: bool) -> void:
	if not is_instance_valid(highlight_mesh):
		return

	if hovered and can_interact:
		highlight_mesh.material_overlay = hover_material
	else:
		highlight_mesh.material_overlay = null
