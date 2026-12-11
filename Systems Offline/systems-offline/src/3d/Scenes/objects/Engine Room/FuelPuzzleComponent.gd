@tool
class_name FuelPuzzleComponent
extends InspectComponent

@export var fuel_puzzle: Node

@export_group("Fuel Requirements")
@export var fuel_puzzle_id: String = "fuel_adding_puzzle"

@onready var red_face: MeshInstance3D = $"../Final_Boiler/Face"
@onready var green_face: MeshInstance3D = $"../Final_Boiler/Face Green"

var fuel_added: bool = false
var boiler_solved: bool = false


func _ready() -> void:
	_setup_audio_players()

	inspect_type = InspectType.MONITOR

	if main_screen:
		main_screen.visible = true

	if lightning_off:
		lightning_off.visible = false

	# Listen for SaveManager puzzle updates.
	if not SaveManager.puzzle_completed.is_connected(
		_on_saved_puzzle_completed
	):
		SaveManager.puzzle_completed.connect(
			_on_saved_puzzle_completed
		)

	# Listen for the actual boiler puzzle completion.
	if is_instance_valid(fuel_puzzle):
		if fuel_puzzle.has_signal("solved"):
			fuel_puzzle.connect(
				"solved",
				_on_fuel_puzzle_solved
			)

		elif fuel_puzzle.has_signal("puzzle_solved"):
			fuel_puzzle.connect(
				"puzzle_solved",
				_on_fuel_puzzle_solved
			)

	apply_saved_state.call_deferred()


# ---------------------------------
# INTERACTION
# ---------------------------------

func interact() -> void:
	if not can_interact:
		return

	enter_monitor()


# ---------------------------------
# SAVE STATE
# ---------------------------------

func apply_saved_state() -> void:
	# Fuel tank completion.
	fuel_added = SaveManager.is_puzzle_completed(
		fuel_puzzle_id
	)

	# Entire boiler puzzle completion.
	boiler_solved = (
		puzzle_id != ""
		and SaveManager.is_puzzle_completed(puzzle_id)
	)

	can_interact = not boiler_solved

	# Only turn green when the entire boiler is solved.
	set_face(boiler_solved)

	# Update the fuel-related error independently.
	update_fuel_status()

	# Restore the fully completed boiler puzzle.
	if boiler_solved:
		if is_instance_valid(fuel_puzzle):
			if fuel_puzzle.has_method("set_solved"):
				fuel_puzzle.call("set_solved")


func _on_saved_puzzle_completed(id: String) -> void:
	# Only the fuel tank has been completed.
	if id == fuel_puzzle_id:
		fuel_added = true
		update_fuel_status()
		return

	# The entire boiler puzzle has been completed.
	if puzzle_id != "" and id == puzzle_id:
		boiler_solved = true
		can_interact = false
		set_face(true)


# ---------------------------------
# FUEL STATUS
# ---------------------------------

func update_fuel_status() -> void:
	if not is_instance_valid(fuel_puzzle):
		return

	if fuel_puzzle.has_method("set_fuel_added"):
		fuel_puzzle.call("set_fuel_added", fuel_added)

	print("[BOILER] Fuel added: ", fuel_added)
	print("[BOILER] Boiler solved: ", boiler_solved)


# ---------------------------------
# BOILER FACE
# ---------------------------------

func set_face(is_on: bool) -> void:
	if red_face:
		red_face.visible = not is_on

	if green_face:
		green_face.visible = is_on


# ---------------------------------
# BOILER PUZZLE COMPLETION
# ---------------------------------

func _on_fuel_puzzle_solved() -> void:
	mark_solved()


func mark_solved() -> void:
	if boiler_solved:
		return

	boiler_solved = true
	can_interact = false

	set_face(true)

	if puzzle_id != "":
		SaveManager.complete_puzzle(puzzle_id)
