class_name LiquidMixer
extends Node3D

signal mixing_started
signal mixing_completed(result: int)
signal mixer_ready_changed(is_ready: bool)


@export_group("Mixer Configuration")
@export var slots: Array[MixerSlot] = []
@export var output_beaker: FlaskPickup
@export var mixing_duration: float = 3.0
@export var coffee_enabled: bool = true

@export_group("Visuals")
@export var animation_player: AnimationPlayer
@export var mixing_sound: AudioStreamPlayer3D
@export var button_light: MeshInstance3D

@export var ready_color: Color = Color.GREEN
@export var unavailable_color: Color = Color.RED
@export var mixing_color: Color = Color.YELLOW

var button_material: StandardMaterial3D

var is_mixing := false


func _ready() -> void:
	for slot in slots:
		if slot:
			slot.slot_changed.connect(update_mixer_state)

	if button_light:
		var material := button_light.get_active_material(0)

		if material is StandardMaterial3D:
			button_material = material.duplicate() as StandardMaterial3D
		else:
			button_material = StandardMaterial3D.new()

		button_light.material_override = button_material
		button_material.emission_enabled = true

	if output_beaker:
		output_beaker.set_inactive()

	var holder := get_tree().get_first_node_in_group(
		"flask_holder"
	) as FlaskHolder

	if holder:
		holder.held_flask_changed.connect(
			_on_held_flask_changed
		)

	update_mixer_state()


# ---------------------------------
# VALIDATION
# ---------------------------------

func all_slots_filled() -> bool:
	if slots.size() != 3:
		return false

	for slot in slots:
		if slot == null or not slot.is_filled():
			return false

		if not slot.inserted_flask.has_liquid:
			return false

		if slot.get_liquid_type() == LiquidData.Type.NONE:
			return false

	return true


func output_available() -> bool:
	if output_beaker == null:
		return false

	return output_beaker.liquid_type != LiquidData.Type.NONE


func can_mix() -> bool:
	return (
		not is_mixing
		and output_beaker != null
		and all_slots_filled()
		and not output_available()
	)


# ---------------------------------
# MIXING
# ---------------------------------

func start_mixing() -> void:
	if is_mixing:
		return

	if output_beaker == null:
		push_error("LiquidMixer: Output beaker missing")
		return

	if output_available():
		Notification.show_message(
			"Empty the previous mixture first.",
			false
		)
		return

	if not all_slots_filled():
		Notification.show_message(
			"All three ingredient slots must be filled.",
			false
		)
		return

	is_mixing = true

	var ingredients: Array[int] = []

	for slot in slots:
		slot.set_locked(true)
		ingredients.append(slot.get_liquid_type())

	var result := LiquidData.get_result(
		ingredients,
		coffee_enabled
	)

	update_mixer_state()

	mixing_started.emit()

	Notification.show_message(
		"Mixing ingredients...",
		false
	)

	if mixing_sound:
		mixing_sound.play()

	if animation_player:
		if animation_player.has_animation("mix"):
			animation_player.play("mix")

	# Drain all ingredient flasks.
	for slot in slots:
		if slot.is_filled():
			slot.inserted_flask.remove_liquid()

	await get_tree().create_timer(mixing_duration).timeout

	# Activate the finished mixture.
	output_beaker.activate_output(result)

	# Refill and return ingredient flasks.
	for slot in slots:
		if slot.is_filled():
			slot.inserted_flask.refill_liquid()

		slot.return_inserted_flask()
		slot.set_locked(false)

	if mixing_sound:
		mixing_sound.stop()

	is_mixing = false

	update_mixer_state()

	Notification.show_message(
		"Mixture created: " +
		LiquidData.get_liquid_name(result),
		false
	)

	mixing_completed.emit(result)

# ---------------------------------
# BUTTON LIGHT
# ---------------------------------

func update_mixer_state() -> void:
	var ready_to_mix := can_mix()

	if is_mixing:
		set_button_color(mixing_color)

	elif ready_to_mix:
		set_button_color(ready_color)

	else:
		set_button_color(unavailable_color)

	mixer_ready_changed.emit(ready_to_mix)


func set_button_color(color: Color) -> void:
	if button_material:
		button_material.albedo_color = color
		button_material.emission = color
		button_material.emission_energy_multiplier = 1.5


func _on_held_flask_changed(
	_flask: FlaskPickup
) -> void:
	update_mixer_state.call_deferred()
