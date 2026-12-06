extends Node

signal objective_completed(quest_id: String, objective_id: String)
signal quest_unlocked(quest_id: String)
signal quest_completed(quest_id: String)
signal progress_changed
signal journal_update(quest_id: String)
signal unread_changed
signal translation_available

var _debug_all_quests_unlocked := false
var _evaluating_progression: bool = false

const QUEST_ORDER: Array[String] = [
	"main",
	"tutorial",
	"elevator",
	"communications",
	"laboratory",
	"engine_repair",
	"engine_terminal",
	"multitool"
]

const QUESTS := {
	"main": {
		"title": "Escape the Spaceship",
		"objectives": {
			"escape_room": "tutorial_room_escaped",
			"explore_ship": "engine_room_instructed",
			"reach_engine": "engine_room_reached",
			"alternate_route": "engine_room_reached",
			"gravity_pads": "gravity_route_used",
			"repair_engine": "boiler_completed",
			"reach_telescope": "telescope_room_reached",
			"escape_spaceship": "spaceship_escaped"
		}
	},

	"tutorial": {
		"title": "Escape the Room",
		"objectives": {
			"find_key": "tutorial_key_found",
			"escape": "tutorial_room_escaped"
		}
	},

	"elevator": {
		"title": "Restore the Elevator",
		"objectives": {
			"power": "elevator_power_on",
			"multitool": "elevator_reboot_discovered",
			"reboot": "elevator_rebooted"
		}
	},

	"communications": {
		"title": "Restore Communications",
		"objectives": {
			"power": "comms_power_on",
			"puzzle": "comms_puzzle_completed"
		}
	},

	"laboratory": {
		"title": "Investigate the Laboratory",
		"objectives": {
			"explore": "lab_terminal_discovered",
			"power": "lab_power_on",
			"puzzle": "lab_puzzle_completed"
		}
	},

	"engine_terminal": {
		"title": "Investigate the Engine Terminal",
		"objectives": {
			"power": "engine_terminal_power_on",
			"puzzle": "engine_upgrade_puzzle_completed",
			"door": "engine_door_opened"
		}
	},

	"engine_repair": {
		"title": "Restore the Engine",
		"objectives": {
			"fuel": "engine_fuel_added",
			"pipes": "engine_pipes_connected",
			"levels": "engine_levels_corrected"
		}
	},

	"multitool": {
		"title": "Complete the Multitool",
		"objectives": {
			"key": "multitool_key_found",
			"body": "multitool_acquired",
			"translation": "translation_upgrade_acquired",
			"gravity": "gravity_upgrade_acquired",
			"strength": "strength_upgrade_acquired",
			"shrink": "shrink_upgrade_acquired"
		}
	}
}


const OBJECTIVE_ORDER := {
	"main": [
		"escape_room",
		"explore_ship",
		"reach_engine",
		"alternate_route",
		"gravity_pads",
		"repair_engine",
		"reach_telescope",
		"escape_spaceship"
	],

	"tutorial": [
		"find_key",
		"escape"
	],

	"elevator": [
		"power",
		"multitool",
		"reboot"
	],

	"communications": [
		"power",
		"puzzle"
	],

	"laboratory": [
		"explore",
		"power",
		"puzzle"
	],

	"engine_terminal": [
		"power",
		"puzzle",
		"door"
	],

	"engine_repair": [
		"fuel",
		"pipes",
		"levels"
	],

	"multitool": [
		"key",
		"body",
		"translation",
		"gravity",
		"strength",
		"shrink"
	]
}

const OBJECTIVE_NAMES := {
	"main": {
		"escape_room": "Find a way out of this room",
		"explore_ship": "Explore the ship for a way out",
		"reach_engine": "Reach the engine room",
		"alternate_route": "Find another way into the engine room",
		"gravity_pads": "Investigate the gravity pads around the ship",
		"repair_engine": "Restore the engine",
		"reach_telescope": "Reach the telescope room",
		"escape_spaceship": "Escape the spaceship"
	},

	"tutorial": {
		"find_key": "Find the key",
		"escape": "Find a way to open the door"
	},

	"elevator": {
		"power": "Restore power to the elevator",
		"multitool": "Find a way to operate the elevator",
		"reboot": "Reboot the elevator"
	},

	"communications": {
		"power": "Restore power to the screens",
		"puzzle": "Decipher the communications panel"
	},

	"laboratory": {
		"explore": "Search the laboratory for anything useful",
		"power": "Restore power to the laboratory terminal",
		"puzzle": "Solve the laboratory terminal puzzle"
	},

	"engine_terminal": {
		"power": "Restore power to the engine room terminal",
		"puzzle": "Solve the engine room terminal puzzle",
		"door": "Open the jammed door between the laboratory and engine room"
	},

	"engine_repair": {
		"fuel": "Fill the tank with engine fuel",
		"pipes": "Reconnect the pipes",
		"levels": "Adjust the fuel tank levels"
	},

	"multitool": {
		"key": "Find the container key",
		"body": "Obtain the mysterious device",
		"translation": "Translation upgrade",
		"gravity": "Gravity upgrade",
		"strength": "Strength upgrade",
		"shrink": "Shrink upgrade"
	}
}
var completed_events: Dictionary = {}
var unread_quests: Dictionary = {}
var unread_objectives: Dictionary = {}
var unread_order: Array[String] = []
var progress_dirty: bool = false


func _ready() -> void:
	reset_progress()

	SaveManager.multitool_part_completed.connect(
		_on_multitool_part_completed
	)

	SaveManager.puzzle_completed.connect(
		_on_puzzle_completed
	)

func _on_multitool_part_completed(id: String) -> void:

	match id:
		"pickup_multitool_key":
			record_event("multitool_key_found")

		"open_multitool":
			record_event("multitool_container_opened")

		"pickup_multitool":
			record_event("multitool_acquired")

		"comms_upgrade":
			record_event("translation_upgrade_acquired")

		"gravity_upgrade":
			record_event("gravity_upgrade_acquired")

		"strength_upgrade":
			record_event("strength_upgrade_acquired")

		"shrink_upgrade":
			record_event("shrink_upgrade_acquired")

func _on_puzzle_completed(id: String) -> void:
	match id:
		"elevator", "wires_puzzle_elevator":
			record_event("elevator_power_on")

		"comms", "wires_puzzle_comms":
			record_event("comms_power_on")

		"reboot_elevator":
			record_event("elevator_rebooted")

		"lab", "wires_puzzle_lab":
			record_event("lab_power_on")

		"lab_upgrade", "gravity_upgrade":
			record_event("lab_puzzle_completed")

		"engine", "wires_puzzle_engine":
			record_event("engine_terminal_power_on")

		"engine_upgrade", "strength_upgrade":
			record_event("engine_upgrade_puzzle_completed")

		"fuel_adding_puzzle":
			record_event("engine_fuel_added")

		"Pipes":
			record_event("engine_pipes_connected")

		"fuel_fill_puzzle":
			record_event("engine_levels_corrected")
			record_event("boiler_completed")

		"boiler":
			record_event("boiler_completed")

# --------------------------------------------------
# RESET
# --------------------------------------------------

func reset_progress() -> void:
	debug_quest_step = 0
	_debug_all_quests_unlocked = false
	completed_events.clear()
	unread_quests.clear()
	unread_objectives.clear()
	unread_order.clear()
	progress_dirty = false

	unread_changed.emit()
	progress_changed.emit()

func _evaluate_progression() -> void:

	if _evaluating_progression:
		return

	_evaluating_progression = true

	# Both multitool components have been acquired.
	if has_translation_capability():

		if not has_event("translation_available"):
			record_event("translation_available")
			translation_available.emit()

	# The player can now operate the elevator controls.
	# The player has actually understood the reboot instructions.
	if (
		has_event("elevator_power_on")
		and has_translation_capability()
		and (
			has_event("elevator_reboot_screen_inspected")
			or has_event("elevator_reboot_poster_inspected")
		)
	) or has_event("elevator_rebooted"):
		record_event("elevator_reboot_discovered")

	# Infer only gameplay prerequisites, never dialogue completion.
	if has_event("lab_power_on") or has_event("lab_puzzle_completed") or has_event("gravity_upgrade_acquired"):
		record_event("lab_terminal_discovered")
		record_event("gravity_upgrade_discovered")
	if has_event("engine_terminal_power_on") or has_event("engine_upgrade_puzzle_completed") or has_event("strength_upgrade_acquired"):
		record_event("engine_terminal_discovered")
		record_event("strength_upgrade_discovered")
	if has_event("engine_room_reached"):
		record_event("gravity_route_used")

	_evaluating_progression = false
# --------------------------------------------------
# RECORD GAMEPLAY EVENTS
# --------------------------------------------------



func record_event(event_id: String) -> void:
	if event_id.is_empty():
		return

	if completed_events.has(event_id):
		return

	# Remember quest states before recording the event.
	var previous_unlocked: Dictionary = {}
	var previous_completed: Dictionary = {}
	var previous_visible: Dictionary = {}

	for quest_id in QUEST_ORDER:
		previous_unlocked[quest_id] = is_quest_unlocked(quest_id)
		previous_completed[quest_id] = is_quest_completed(quest_id)

		for objective_id in get_objective_ids(quest_id):
			var key: String = quest_id + ":" + objective_id

			previous_visible[key] = is_objective_visible(
				quest_id,
				objective_id
			)

	# Record the gameplay event.
	completed_events[event_id] = true
	progress_dirty = true

	print("Quest event recorded: ", event_id)

	# Emit signals for completed objectives.
	# These do NOT trigger Journal notifications.
	for quest_id in QUEST_ORDER:
		if not is_quest_unlocked(quest_id):
			continue

		var objectives: Dictionary = QUESTS[quest_id]["objectives"]

		for objective_id in objectives.keys():
			if objectives[objective_id] == event_id and is_objective_visible(quest_id, str(objective_id)):
				objective_completed.emit(
					quest_id,
					str(objective_id)
				)

	# Emit signals for completed quests.
	# These do NOT directly trigger Journal notifications.
	for quest_id in QUEST_ORDER:
		if not bool(previous_completed[quest_id]) \
		and is_quest_completed(quest_id):
			quest_completed.emit(quest_id)

	# Emit signals for newly unlocked quests.
	for quest_id in QUEST_ORDER:
		if not bool(previous_unlocked[quest_id]) \
		and is_quest_unlocked(quest_id):
			quest_unlocked.emit(quest_id)

	# ----------------------------------------------
	# DETECT NEW OR COMPLETED OBJECTIVES
	# ----------------------------------------------
	for quest_id in QUEST_ORDER:
		if not is_quest_unlocked(quest_id):
			continue
		var changed := not bool(previous_unlocked[quest_id])
		var objectives: Dictionary = QUESTS[quest_id]["objectives"]
		var updated: Array = unread_objectives.get(quest_id, [])
		for objective_id in get_objective_ids(quest_id):
			var key: String = quest_id + ":" + objective_id
			var newly_visible := not bool(previous_visible[key]) and is_objective_visible(quest_id, objective_id)
			var just_completed := str(objectives[objective_id]) == event_id and is_objective_visible(quest_id, objective_id)
			if newly_visible or just_completed:
				changed = true
				if not updated.has(objective_id):
					updated.append(objective_id)
		if changed:
			unread_objectives[quest_id] = updated
			mark_quest_unread(quest_id)

	progress_changed.emit()

	# Evaluate combined progression requirements.
	_evaluate_progression()

# --------------------------------------------------
# JOURNAL NOTIFICATIONS
# --------------------------------------------------


# --------------------------------------------------
# LAB / ENGINE INTERACTION HOOKS
# --------------------------------------------------

func discover_upgrade_terminal(terminal: String, inspect_screen: bool = false) -> void:
	match terminal:
		"lab":
			record_event("lab_terminal_discovered")
			record_event("gravity_upgrade_discovered")
			if inspect_screen and has_event("lab_power_on"):
				record_event("lab_terminal_inspected")
		"engine":
			record_event("engine_terminal_discovered")
			record_event("strength_upgrade_discovered")
			if inspect_screen and has_event("engine_terminal_power_on"):
				record_event("engine_terminal_inspected")


func mark_quest_unread(quest_id: String) -> void:
	if not QUESTS.has(quest_id):
		return

	#print("[JOURNAL DEBUG] Marking unread: ", quest_id)
	#print("[JOURNAL DEBUG] Called from:")
	#print_stack()

	unread_quests[quest_id] = true
	unread_order.erase(quest_id)
	unread_order.append(quest_id)
	progress_dirty = true

	unread_changed.emit()
	journal_update.emit(quest_id)



func mark_quest_read(quest_id: String) -> void:
	if not unread_quests.has(quest_id):
		return

	unread_quests.erase(quest_id)
	unread_order.erase(quest_id)
	unread_objectives.erase(quest_id)
	progress_dirty = true

	unread_changed.emit()


func is_quest_unread(quest_id: String) -> bool:
	return unread_quests.has(quest_id)


func has_unread_quests() -> bool:
	return not unread_quests.is_empty()


func get_unread_quests() -> Array[String]:
	var result: Array[String] = []

	for quest_id in QUEST_ORDER:
		if unread_quests.has(quest_id):
			result.append(quest_id)

	return result

func get_latest_unread_quest() -> String:
	for i in range(unread_order.size() - 1, -1, -1):
		if is_quest_unread(unread_order[i]) and is_quest_unlocked(unread_order[i]):
			return unread_order[i]
	return ""


func is_objective_unread(quest_id: String, objective_id: String) -> bool:
	var ids: Array = unread_objectives.get(quest_id, [])
	return ids.has(objective_id)


func has_event(event_id: String) -> bool:
	return completed_events.has(event_id)


# --------------------------------------------------
# QUEST UNLOCKING
# --------------------------------------------------

func is_quest_unlocked(quest_id: String) -> bool:
	if _debug_all_quests_unlocked:
		return QUESTS.has(quest_id)

	match quest_id:
		"main":
			return true

		"tutorial":
			return (
				has_event("tutorial_stuck")
				or has_event("tutorial_keypad_locked")
				or has_event("tutorial_key_found")
				or has_event("tutorial_room_escaped")
			)

		"elevator":
			return (
				has_event("elevator_discovered")
				or has_event("elevator_power_on")
			)

		"communications":
			return (
				has_event("comms_discovered")
				or has_event("comms_power_on")
				or has_event("comms_puzzle_completed")
			)

		"laboratory":
			return has_event("engine_door_jammed") or has_event("lab_terminal_discovered") or has_event("lab_power_on") or has_event("lab_puzzle_completed")

		"engine_terminal":
			return has_event("engine_terminal_discovered") or has_event("engine_terminal_power_on") or has_event("engine_upgrade_puzzle_completed") or has_event("strength_upgrade_acquired")

		"engine_repair":
			return has_event("boiler_inspected") or has_event("boiler_completed")

		"multitool":
			return (
				has_event("multitool_container_discovered")
				or has_event("multitool_key_found")
				or has_event("multitool_acquired")
				or has_event("translation_upgrade_acquired")
			)

	return false

func get_main_quest_description() -> String:
	if has_event("spaceship_escaped"):
		return "Escape successful."

	if has_event("telescope_room_reached"):
		return "Investigate the telescope room."
	if has_event("telescope_room_instructed"):
		return "Find the telescope room."
	if has_event("boiler_completed"):
		return "The engine is operational again."
	if has_event("engine_repair_instructed"):
		return "Find out what is wrong with the engine and repair it."
	if has_event("engine_room_reached"):
		return "Investigate the engine room."
	if has_event("gravity_use_instructed"):
		return "Those unusual pads might help me reach the engine room."
	if has_event("engine_door_jammed"):
		return "The door is jammed. Search for another way into the engine room."
	if has_event("lab_entered"):
		return "Find the door to the engine room."

	if has_event("engine_room_instructed"):
		if has_event("elevator_rebooted"):
			return "Take the elevator to the engine room."
		return "Find a way to reach the engine room."

	if has_event("tutorial_room_escaped"):
		return "Explore the ship for a way out."

	if has_event("opening_cinematic_completed"):
		return "I don't know where I am. I need to find a way out."

	return "Escape the spaceship."


func is_objective_visible(
	quest_id: String,
	objective_id: String
) -> bool:

	if not is_quest_unlocked(quest_id):
		return false

	if _debug_all_quests_unlocked:
		return objective_id in get_objective_ids(quest_id)

	# Route hints are only relevant if the player received them.
	# Main quest route progression.
	if quest_id == "main":

		if objective_id == "reach_engine":
			if has_event("engine_door_jammed"):
				return false

		if objective_id == "alternate_route":
			if not has_event("engine_door_jammed"):
				return false

		if objective_id == "gravity_pads":
			if not has_event("gravity_use_instructed"):
				return false

		# Never hide an objective already completed.
		if is_objective_completed(quest_id, objective_id):
			return true

	match quest_id:

		"main":
			match objective_id:
				"escape_room":
					return (
						has_event("opening_cinematic_completed")
						or has_event("tutorial_keypad_locked")
					)

				"explore_ship":
					return has_event("tutorial_room_escaped")
				"reach_engine":
					return (
						has_event("engine_room_instructed")
						and not has_event("engine_door_jammed")
					)

				"alternate_route":
					return has_event("engine_door_jammed")
					
				"gravity_pads":
					return has_event("gravity_use_instructed")

				"repair_engine":
					return has_event("engine_repair_instructed")

				"reach_telescope":
					return has_event("telescope_room_instructed")

				"escape_spaceship":
					return false

		"tutorial":
			match objective_id:
				"find_key":
					return true

				"escape":
					return has_event("tutorial_key_found")

		"elevator":
			match objective_id:
				"power":
					return true

				"multitool":
					return has_event("elevator_power_on")

				"reboot":
					return has_event("elevator_reboot_discovered")

		"communications":
			match objective_id:
				"power":
					return true

				"puzzle":
					return (
						has_event("comms_power_on")
						and has_event("comms_panel_inspected")
					)

		"laboratory":
			match objective_id:
				"explore":
					return has_event("engine_door_jammed")

				"power":
					return has_event("lab_terminal_discovered")

				"puzzle":
					return has_event("lab_power_on") and has_event("lab_terminal_inspected")

		"engine_terminal":
			match objective_id:
				"power":
					return has_event("engine_terminal_discovered")

				"puzzle":
					return has_event("engine_terminal_power_on") and has_event("engine_terminal_inspected")

				"door":
					return has_event("strength_upgrade_acquired")

		"engine_repair":
			match objective_id:
				"fuel":
					return has_event("boiler_inspected")

				"pipes":
					return has_event("boiler_inspected")

				"levels":
					return has_event("boiler_inspected")

		"multitool":
			match objective_id:
				"key":
					return has_event(
						"multitool_container_discovered"
					)

				"body":
					return (
						has_event("multitool_key_found")
						and has_event("multitool_container_discovered")
					)

				"translation":
					return (
						has_event("translation_upgrade_acquired")
						or has_event("translation_upgrade_discovered")
					)

				"gravity":
					return has_event("gravity_upgrade_discovered")

				"strength":
					return has_event("strength_upgrade_discovered")

				"shrink":
					return has_event("shrink_upgrade_discovered")

	return false

func has_multitool_body() -> bool:
	return SaveManager.is_multitool_part_complete(
		"pickup_multitool"
	)


func has_translation_upgrade() -> bool:
	return SaveManager.is_multitool_part_complete(
		"comms_upgrade"
	)


func has_translation_capability() -> bool:
	return SaveManager.can_translate()

func is_quest_completed(quest_id: String) -> bool:
	if not QUESTS.has(quest_id):
		return false

	if not is_quest_unlocked(quest_id):
		return false

	var objectives: Dictionary = QUESTS[quest_id]["objectives"]

	for objective_id in objectives.keys():
		if quest_id == "main" and objective_id in ["alternate_route", "gravity_pads"]:
			continue
		var event_id: String = objectives[objective_id]

		if not has_event(event_id):
			return false

	return true


# --------------------------------------------------
# OBJECTIVES
# --------------------------------------------------

func get_objective_ids(quest_id: String) -> Array[String]:
	var result: Array[String] = []

	if not OBJECTIVE_ORDER.has(quest_id):
		return result

	for objective_id in OBJECTIVE_ORDER[quest_id]:
		result.append(str(objective_id))

	return result


func is_objective_completed(
	quest_id: String,
	objective_id: String
) -> bool:
	if not QUESTS.has(quest_id):
		return false

	var objectives: Dictionary = QUESTS[quest_id]["objectives"]

	if not objectives.has(objective_id):
		return false

	return has_event(str(objectives[objective_id]))




func all_objectives_completed(quest_id: String) -> bool:
	return is_quest_completed(quest_id)


# --------------------------------------------------
# QUEST LIST
# --------------------------------------------------

func get_visible_quests() -> Array[String]:
	var result: Array[String] = []

	for quest_id in QUEST_ORDER:
		if is_quest_unlocked(quest_id):
			result.append(quest_id)

	return result


func get_active_quest() -> String:
	# Prioritize the current story quest over the Main Quest.
	for quest_id in QUEST_ORDER:
		if quest_id == "main":
			continue

		if is_quest_unlocked(quest_id) \
		and not is_quest_completed(quest_id):
			for objective_id in get_objective_ids(quest_id):
				if is_objective_visible(quest_id, objective_id) and not is_objective_completed(quest_id, objective_id):
					return quest_id

	if not is_quest_completed("main"):
		return "main"

	return ""


func get_quest_title(quest_id: String) -> String:

	if not QUESTS.has(quest_id):
		return ""

	if quest_id == "multitool":

		if not has_multitool_body():

			if has_translation_upgrade():
				return "Mysterious Component"

			return "Mysterious Device"

		return "Complete the Multitool"

	return str(QUESTS[quest_id]["title"])

func get_completed_quests() -> Array[String]:
	var completed: Array[String] = []

	for quest_id in QUEST_ORDER:
		if quest_id == "main":
			continue

		if is_quest_completed(quest_id):
			completed.append(quest_id)

	return completed

func get_objective_text(
	quest_id: String,
	objective_id: String
) -> String:

	var names: Dictionary = OBJECTIVE_NAMES.get(
		quest_id, {}
	)

	return str(names.get(
		objective_id,
		objective_id.replace("_", " ").capitalize()
	))

func get_quest_description(quest_id: String) -> String:

	match quest_id:

		"main":
			return get_main_quest_description()

		"tutorial":
			if is_quest_completed("tutorial"):
				return "I managed to get out of the room."

			if has_event("tutorial_key_found"):
				return "Perhaps this key will help me open the door."

			return "The door is locked. There must be a way out."

		"elevator":
			if has_event("elevator_rebooted"):
				return "The elevator is operational again."

			if has_event("elevator_reboot_discovered"):
				return "It seems the elevator needs to be rebooted."

			if (
				has_event("elevator_power_on")
				and has_translation_capability()
			):
				return "I might be able to understand the elevator controls with this device."

			if has_event("elevator_power_on"):
				return "The screen displays a symbol I don't understand."

			return "The elevator doesn't seem to have any power."

		"communications":
			if has_event("comms_puzzle_completed"):
				return "I managed to decipher the communications system."

			if has_event("comms_power_on"):
				return "The screens are working. I should investigate them."

			return "None of these screens seem to be working."

		"laboratory":
			if has_event("lab_puzzle_completed"):
				return "The terminal is working. There is a new multitool component."
			if has_event("lab_power_on"):
				return "The terminal has power. I should investigate its screen."
			if has_event("lab_terminal_discovered"):
				return "The terminal has no power. Perhaps I can restore it."
			return "There might be something in the laboratory that can help me."

		"engine_terminal":
			if has_event("engine_door_opened"):
				return "The passage between the laboratory and engine room is open."
			if has_event("strength_upgrade_acquired"):
				return "The new upgrade might help me open that jammed door."
			if has_event("engine_upgrade_puzzle_completed"):
				return "The terminal has released another multitool component."
			if has_event("engine_terminal_power_on"):
				return "The terminal is powered. I should investigate the screen."
			return "I need to restore power to this terminal."

		"engine_repair":
			if is_quest_completed("engine_repair"):
				return "All three boiler checks are complete."
			if has_event("engine_fuel_added") and has_event("engine_pipes_connected"):
				return "The fuel and pipes are ready. I can now adjust the tank levels."
			return "The boiler needs fuel, connected pipes and correct tank levels."

		"multitool":
			if is_quest_completed("multitool"):
				return "I've recovered all components of the multitool."

			if has_translation_capability():
				return "There seem to be more components for this device."

			if has_multitool_body():
				return "This device seems to be missing some components."

			if has_translation_upgrade():
				return "I've found a strange component. It must belong to something."

			if has_event("multitool_key_found"):
				return "This key might open the mysterious container."

			return "There is something unusual inside this container."

	return ""
# --------------------------------------------------
# SAVE / LOAD
# --------------------------------------------------


func get_save_data() -> Dictionary:
	return {
		"completed_events": completed_events.duplicate(true),
		"unread_quests": get_unread_quests(),
		"unread_order": unread_order.duplicate(),
		"unread_objectives": unread_objectives.duplicate(true)
	}


func load_save_data(data: Dictionary) -> void:
	completed_events.clear()
	unread_quests.clear()
	unread_objectives.clear()
	unread_order.clear()

	var events = data.get("completed_events", {})

	if events is Dictionary:
		for event_id in events.keys():
			if events[event_id] == true:
				completed_events[str(event_id)] = true

	var saved_unread = data.get("unread_quests", [])

	if saved_unread is Array:
		for quest_id in saved_unread:
			var id := str(quest_id)

			if QUESTS.has(id):
				unread_quests[id] = true

	var saved_order = data.get("unread_order", get_unread_quests())
	if saved_order is Array:
		for quest_id in saved_order:
			var id := str(quest_id)
			if unread_quests.has(id) and not unread_order.has(id):
				unread_order.append(id)
	for id in get_unread_quests():
		if not unread_order.has(id):
			unread_order.append(id)
	var saved_objectives = data.get("unread_objectives", {})
	if saved_objectives is Dictionary:
		for id in saved_objectives:
			if unread_quests.has(id) and saved_objectives[id] is Array:
				unread_objectives[id] = saved_objectives[id].duplicate()

	progress_dirty = false

	unread_changed.emit()
	progress_changed.emit()


func debug_unlock_all_quests() -> void:
	if not OS.is_debug_build() or _debug_all_quests_unlocked:
		return

	_debug_all_quests_unlocked = true
	progress_changed.emit()


func synchronize_saved_progress() -> void:

	var part_ids: Array[String] = [
		"pickup_multitool_key",
		"open_multitool",
		"pickup_multitool",
		"comms_upgrade",
		"gravity_upgrade",
		"strength_upgrade",
		"shrink_upgrade"
	]

	for id in part_ids:
		if SaveManager.is_multitool_part_complete(id):
			_on_multitool_part_completed(id)

	var puzzle_ids: Array[String] = [
		"elevator",
		"comms",
		"wires_puzzle_elevator",
		"wires_puzzle_comms",
		"reboot_elevator",
		"lab",
		"wires_puzzle_lab",
		"lab_upgrade",
		"gravity_upgrade",
		"engine",
		"wires_puzzle_engine",
		"engine_upgrade",
		"strength_upgrade",
		"fuel_adding_puzzle",
		"Pipes",
		"fuel_fill_puzzle",
		"boiler"
	]

	for id in puzzle_ids:
		if SaveManager.is_puzzle_completed(id):
			_on_puzzle_completed(id)

	if SaveManager.dial_puzzle_completed:
		record_event("comms_puzzle_completed")

	_evaluate_progression()
	if has_translation_capability():
		if not has_event("engine_room_instructed"):
			translation_available.emit()



var debug_quest_step: int = 0

const DEBUG_QUEST_EVENTS: Array[String] = [
	"tutorial_keypad_locked",
	"tutorial_key_found",
	"tutorial_room_escaped",
	"elevator_discovered",
	"elevator_power_on",
	"comms_discovered",
	"comms_power_on",
	"comms_panel_inspected",
	"multitool_container_discovered",
	"comms_puzzle_completed",
	"translation_upgrade_acquired",
	"multitool_key_found",
	"multitool_acquired",
	"engine_room_instructed",
	"elevator_reboot_screen_inspected",
	"elevator_rebooted",
	"lab_entered",
	"engine_door_jammed",
	"lab_terminal_discovered",
	"gravity_upgrade_discovered",
	"lab_power_on",
	"lab_terminal_inspected",
	"lab_puzzle_completed",
	"gravity_upgrade_acquired",
	"gravity_use_instructed",
	"gravity_route_used",
	"engine_room_reached",
	"engine_repair_instructed",
	"boiler_inspected",
	"engine_terminal_discovered",
	"strength_upgrade_discovered",
	"engine_terminal_power_on",
	"engine_terminal_inspected",
	"engine_upgrade_puzzle_completed",
	"strength_upgrade_acquired",
	"engine_door_opened",
	"engine_fuel_added",
	"engine_pipes_connected",
	"engine_levels_corrected",
	"boiler_completed",
	"telescope_room_instructed",
	"telescope_room_reached"
]


func _unhandled_key_input(event: InputEvent) -> void:

	if not OS.is_debug_build():
		return

	if event is InputEventKey:
		if event.pressed and not event.echo:

			if event.keycode == KEY_F6:
				debug_next_quest_step()



func debug_next_quest_step() -> void:

	if debug_quest_step >= DEBUG_QUEST_EVENTS.size():
		print("[QUEST DEBUG] All steps completed.")
		return

	var event_id := DEBUG_QUEST_EVENTS[debug_quest_step]

	match event_id:
		"multitool_key_found":
			SaveManager.complete_multitool_part(
				"pickup_multitool_key"
			)

		"multitool_acquired":
			SaveManager.complete_multitool_part(
				"pickup_multitool"
			)

		"translation_upgrade_acquired":
			SaveManager.complete_multitool_part(
				"comms_upgrade"
			)

		"gravity_upgrade_acquired":
			SaveManager.complete_multitool_part("gravity_upgrade")
		"strength_upgrade_acquired":
			SaveManager.complete_multitool_part("strength_upgrade")
		_:
			record_event(event_id)

	debug_quest_step += 1

	print(
		"[QUEST DEBUG] Step ",
		debug_quest_step,
		": ",
		event_id
	)

func debug_test_journal() -> void:

	if not OS.is_debug_build():
		return

	record_event("tutorial_keypad_locked")
	record_event("tutorial_key_found")
	record_event("tutorial_room_escaped")

	record_event("elevator_discovered")
	record_event("elevator_power_on")

	record_event("comms_discovered")
	record_event("comms_power_on")
	record_event("comms_panel_inspected")

	record_event("multitool_container_discovered")
