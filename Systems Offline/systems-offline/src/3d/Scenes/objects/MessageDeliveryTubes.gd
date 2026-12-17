
@tool
extends InteractableComponent
class_name MessageDeliveryTube

signal message_sent(
	tube_id: String,
	message: Array[String]
)

@export_group("Delivery Tube")
@export var tube_id: String = "tube_1"

@export var insert_position: Marker3D
@export var exit_position: Marker3D

@export var insertion_duration: float = 0.4
@export var travel_duration: float = 1.2
@export var send_delay: float = 0.3

@export_group("Tube Lights")
@export var green_light_on: Node3D
@export var green_light_off: Node3D
@export var red_light_on: Node3D
@export var red_light_off: Node3D

@export_group("Hover")
@export var highlight_mesh: MeshInstance3D
@export var hover_material: Material

@export_group("Availability")
@export var typewriter: MessageTypewriter
@export var tube_enabled: bool = true

var is_sending: bool = false


func _ready() -> void:
	interaction_type = InteractionType.BUTTON

	if Engine.is_editor_hint():
		return

	super._ready()

	if is_instance_valid(typewriter):
		typewriter.power_state_changed.connect(
			_on_power_state_changed
		)

	_refresh_availability()


# --------------------------------------------------
# AVAILABILITY
# --------------------------------------------------

func has_power() -> bool:
	return (
		is_instance_valid(typewriter)
		and typewriter.is_powered
	)


func _refresh_availability() -> void:
	var powered: bool = has_power()

	can_interact = (
		powered
		and tube_enabled
		and not is_sending
	)

	set_tube_lights(
		can_interact,
		powered and not can_interact
	)

	if not can_interact:
		set_hovered(false)


func _on_power_state_changed(
	_powered: bool
) -> void:
	_refresh_availability()


# --------------------------------------------------
# INTERACTION
# --------------------------------------------------

func interact() -> void:
	if Engine.is_editor_hint():
		return

	if not can_interact or is_sending:
		return

	if is_locked_lore_reward():
		return

	if not is_instance_valid(insert_position):
		push_warning("[DeliveryTube] Missing insert marker.")
		return

	if not is_instance_valid(exit_position):
		push_warning("[DeliveryTube] Missing exit marker.")
		return

	var holder := get_tree().get_first_node_in_group(
		"message_roll_holder"
	) as MessageRollHolder

	if not is_instance_valid(holder):
		return

	if not holder.is_holding_roll():
		Notification.show_message(
			"I need a message to send.",
			true
		)
		return

	var roll: MessageRoll = holder.take_roll()

	if not is_instance_valid(roll):
		return

	send_roll(roll)


# --------------------------------------------------
# MESSAGE DELIVERY
# --------------------------------------------------

func send_roll(roll: MessageRoll) -> void:
	is_sending = true
	_refresh_availability()

	var message: Array[String] = roll.get_message()

	print(
		"[DeliveryTube] Sending through ",
		tube_id,
		": ",
		" ".join(message)
	)

	# Detach the roll from the player's camera.
	# Preserve its world transform for the animation.
	roll.reparent(insert_position, true)

	roll.set_collision_enabled(false)

	play_primary_se()

	# Move the roll from the player's hand into the tube.
	var insertion_tween := create_tween()

	insertion_tween.set_trans(Tween.TRANS_SINE)
	insertion_tween.set_ease(Tween.EASE_IN_OUT)

	insertion_tween.tween_property(
		roll,
		"transform",
		Transform3D.IDENTITY,
		insertion_duration
	)

	await insertion_tween.finished

	await get_tree().create_timer(send_delay).timeout

	if not is_instance_valid(roll):
		is_sending = false
		_refresh_availability()
		return

	play_secondary_se()

	# Send the roll upwards through the tube.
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

	roll.queue_free()

	play_tertiary_se()

	print(
		"[DeliveryTube] Message delivered: ",
		" ".join(message)
	)

	is_sending = false
	_refresh_availability()

	record_quest_event()

	message_sent.emit(
		tube_id,
		message.duplicate()
	)


# --------------------------------------------------
# LIGHTS
# --------------------------------------------------

func set_tube_lights(
	green: bool,
	red: bool
) -> void:

	if green_light_on:
		green_light_on.visible = green

	if green_light_off:
		green_light_off.visible = not green

	if red_light_on:
		red_light_on.visible = red

	if red_light_off:
		red_light_off.visible = not red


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
