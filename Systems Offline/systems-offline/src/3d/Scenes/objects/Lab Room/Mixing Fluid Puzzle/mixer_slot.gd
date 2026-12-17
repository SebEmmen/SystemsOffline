@tool
class_name MixerSlot
extends InteractableComponent

signal slot_changed

@export var snap_point: Marker3D

var inserted_flask: FlaskPickup = null
var locked := false


func _ready() -> void:
	_setup_audio_players()
	interaction_type = InteractionType.BUTTON


func is_filled() -> bool:
	return is_instance_valid(inserted_flask)


func interact() -> void:
	if locked or not can_interact:
		return

	if snap_point == null:
		push_warning("MixerSlot: Snap point missing")
		return

	var holder := get_tree().get_first_node_in_group(
		"flask_holder"
	) as FlaskHolder

	if holder == null:
		return

	# Player is holding a flask.
	if holder.has_flask():
		var flask := holder.held_flask

		# Only ingredients can go into mixer slots.
		if flask.is_output_beaker:
			Notification.show_message(
				"Only ingredient flasks fit here.",
				false
			)
			return

		# Swap if the slot already contains a flask.
		if is_filled():
			var previous := inserted_flask

			inserted_flask = holder.release_flask()
			inserted_flask.move_to_slot(snap_point)

			holder.pick_up(previous)

		else:
			inserted_flask = holder.release_flask()
			inserted_flask.move_to_slot(snap_point)

		play_primary_se()
		slot_changed.emit()

		return

	# Player has empty hands: retrieve the inserted flask.
	if is_filled():
		var flask := inserted_flask
		inserted_flask = null

		holder.pick_up(flask)

		play_secondary_se()
		slot_changed.emit()

	else:
		Notification.show_message(
			"Insert an ingredient flask.",
			false
		)


func get_liquid_type() -> int:
	if not is_filled():
		return LiquidData.Type.NONE

	return inserted_flask.liquid_type


func return_inserted_flask() -> void:
	if is_filled():
		inserted_flask.return_home()
		inserted_flask = null

	slot_changed.emit()


func set_locked(value: bool) -> void:
	locked = value
