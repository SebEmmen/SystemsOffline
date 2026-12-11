@tool
class_name LiquidInteraction
extends InteractableComponent

signal engine_fueled
signal liquid_disposed
signal coffee_consumed


enum Action {
	MIX,
	FUEL_ENGINE,
	DISPOSE,
	DRINK_COFFEE
}


@export_group("Liquid Interaction")
@export var action: Action = Action.MIX
@export var mixer: LiquidMixer

@export_group("Engine")
@export var engine_puzzle_id: String = "engine_fueled"

var engine_already_fueled := false


func _ready() -> void:
	_setup_audio_players()

	interaction_type = InteractionType.BUTTON

	if action == Action.FUEL_ENGINE:
		engine_already_fueled = SaveManager.is_puzzle_completed(
			engine_puzzle_id
		)


func interact() -> void:
	if not can_interact:
		return

	# The mixer button does not require a held flask.
	if action == Action.MIX:
		if mixer:
			if mixer.can_mix():
				play_primary_se()

			mixer.start_mixing()

		return

	var holder := get_tree().get_first_node_in_group(
		"flask_holder"
	) as FlaskHolder

	if holder == null:
		return

	if not holder.has_flask():
		Notification.show_message(
			"You need to bring a mixture here.",
			false
		)
		return

	var flask := holder.held_flask

	match action:
		Action.FUEL_ENGINE:
			_fuel_engine(flask)

		Action.DISPOSE:
			_dispose_liquid(flask)

		Action.DRINK_COFFEE:
			_drink_coffee(flask)


# ---------------------------------
# ENGINE
# ---------------------------------

func _fuel_engine(flask: FlaskPickup) -> void:
	if engine_already_fueled:
		Notification.show_message(
			"The engine has already been fueled.",
			false
		)
		return

	if flask.liquid_type != LiquidData.Type.ENGINE_FUEL:
		play_secondary_se()

		Notification.show_message(
			"ERROR: Incompatible fuel detected.",
			false
		)
		return

	if not flask.is_output_beaker:
		return

	engine_already_fueled = true

	play_primary_se()

	flask.consume_output()

	SaveManager.complete_puzzle(engine_puzzle_id)

	if not quest_event_id.is_empty():
		QuestManager.record_event(quest_event_id)

	Notification.show_message(
		"Engine fuel accepted.",
		false
	)

	engine_fueled.emit()


# ---------------------------------
# DISPOSAL
# ---------------------------------

func _dispose_liquid(flask: FlaskPickup) -> void:
	if not flask.is_output_beaker:
		Notification.show_message(
			"Ingredient flasks cannot be disposed of.",
			false
		)
		return

	if flask.liquid_type == LiquidData.Type.COFFEE:
		Notification.show_message(
			"That smells like coffee. Maybe I should drink it.",
			false
		)
		return

	if flask.liquid_type != LiquidData.Type.MYSTERY_LIQUID:
		Notification.show_message(
			"I might need this mixture.",
			false
		)
		return

	play_primary_se()

	flask.consume_output()

	Notification.show_message(
		"Mixture disposed of.",
		false
	)

	liquid_disposed.emit()


# ---------------------------------
# COFFEE
# ---------------------------------

func _drink_coffee(flask: FlaskPickup) -> void:
	if not flask.is_output_beaker:
		return

	if flask.liquid_type != LiquidData.Type.COFFEE:
		Notification.show_message(
			"I'm not drinking that.",
			false
		)
		return

	play_primary_se()

	flask.consume_output()

	Notification.say(
		"Finally, something familiar.",
		"PLAYER",
		3.5
	)

	coffee_consumed.emit()

func get_interaction_message() -> String:
	match action:
		Action.MIX:
			return "Press [E] to mix ingredients"

		Action.FUEL_ENGINE:
			return "Press [E] to fill engine tank"

		Action.DISPOSE:
			return "Press [E] to dispose of mixture"

		Action.DRINK_COFFEE:
			return "Press [E] to drink coffee"

	return "Press [E] to interact"
