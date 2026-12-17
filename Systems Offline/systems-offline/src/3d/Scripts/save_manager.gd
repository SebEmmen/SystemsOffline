
extends Node

const SAVE_PATH = "user://savegame.json"
const START_SCENE = "res://src/3d/Scenes/rooms/Room1.tscn"
const SETTINGS_FILE = "user://settings.json"
const INTRO_CUTSCENE = "res://src/2d/Assets/Cutscenes/Intro_Cutscene.tscn"
const DEFAULT_FOV := 75.0
#region Spawn points
enum Spawn {
	ROOM1_TUT,
	ROOM1_ELEVATOR,
	ROOM2_ELEVATOR,
	ROOM2_ENGINE,
	ROOM1_COMMS,
	ROOM1_GRAVITY_PAD
}

const SPAWNS := {
	Spawn.ROOM1_TUT: {
		"scene": "res://src/3d/Scenes/rooms/Room1.tscn",
		"position": Vector3(-1.764964, 0.005407, 5.785537),
		"yaw": 0.00,
		"pitch": 5,
	},
	Spawn.ROOM1_ELEVATOR: {
		"scene": "res://src/3d/Scenes/rooms/Room1.tscn",
		"position": Vector3(-2.089805, 0.005000, -28.601564),
		"yaw": 0,
		"pitch": 0,
	},
	Spawn.ROOM1_COMMS: {
		"scene": "res://src/3d/Scenes/rooms/Room1.tscn",
		"position": Vector3(-1.625242, 0.005000, -50.200500),
		"yaw": 0,
		"pitch": 0,
	},
	Spawn.ROOM2_ELEVATOR: {
		"scene": "res://src/3d/Scenes/rooms/Room2.tscn",
		"position": Vector3(-10.126553, -9.707790, 8.245829),
		"yaw": 0,
		"pitch": 0,
	},
	Spawn.ROOM2_ENGINE: {
		"scene": "res://src/3d/Scenes/rooms/Room2.tscn",
		"position": Vector3(17.947350, 0.005000, 6.134831),
		"yaw": 0,
		"pitch": 0
	},
	Spawn.ROOM1_GRAVITY_PAD: {
		"scene": "res://src/3d/Scenes/rooms/Room1.tscn",
		"position": Vector3(-10.0, 0.005000, -6.0),
		"yaw": 0,
		"pitch": 0
	}}

var is_changing_room: bool = false
#endregion

signal puzzle_completed(id: String)
signal multitool_part_completed(id: String)
var return_scene: String = ""

#region Multitool Progress
var multitool: Dictionary = {}
#endregion

#region Comms Puzzles
# Dial Puzzle
var dial_puzzle_completed: bool = false

# Wires
var current_puzzle_id: String = ""

# id -> { completed, cover_removed, cover_pos, cover_rot }
var puzzles: Dictionary = {}
#endregion

#region Tutorial Puzzle
var tutorial_puzzle_completed: bool = false
# Keypad
# Key
#endregion

#region Dialogue
# dialogue name -> true, for every dialogue that has already played
var played_dialogues: Dictionary = {}
#endregion


var play_opening_cinematic: bool = false
var opening_crate_state: Dictionary = {}

var in_subscene = false

var return_player_state: Dictionary = {}
var save_data: Dictionary = {}


# --------------------------------------------------
# SAVE FILE
# --------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func get_player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D


# --------------------------------------------------
# SAVE GAME
# --------------------------------------------------

func save_game() -> void:
	var player = get_player()

	if player == null:
		push_error("SaveManager: Player not found!")
		return
	store_opening_crate_state()
	save_data = {
		"scene": get_tree().current_scene.scene_file_path,
		"player": player.get_save_data(),

		"tutorial_puzzle_completed": tutorial_puzzle_completed,
		"dial_puzzle_completed": dial_puzzle_completed,

		"puzzles": _puzzles_to_json(),
		"multitool": _multitool_to_json(),
		"played_dialogues": played_dialogues,
		"opening_crate_state": opening_crate_state,
		# QUEST MANAGER: Save completed gameplay events.
		"quest_progress": QuestManager.get_save_data()
	}

	print("--- [SAVE] Starting save_game() ---")
	print("[SAVE] Multitool dictionary to save: ", save_data["multitool"])

	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)

	if file == null:
		push_error("SaveManager: Could not create save file!")
		return

	file.store_string(JSON.stringify(save_data, "\t"))
	file.close()

	QuestManager.progress_dirty = false

	print("[SAVE] Game successfully saved to: ", SAVE_PATH)


# --------------------------------------------------
# LOAD GAME
# --------------------------------------------------

func load_game() -> void:
	if is_changing_room or LoadingScreen.is_loading():
		return

	if not has_save():
		print("[LOAD] No save file found at: ", SAVE_PATH)
		return

	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)

	if file == null:
		push_error("SaveManager: Could not open save file!")
		return

	var loaded_data = JSON.parse_string(file.get_as_text())
	file.close()

	if not loaded_data is Dictionary:
		push_error("SaveManager: Invalid save file!")
		return

	if not loaded_data.has("scene") or not loaded_data.has("player"):
		push_error("SaveManager: Missing save data!")
		return

	save_data = loaded_data
	play_opening_cinematic = false
	var crate_data = save_data.get("opening_crate_state", {})
	opening_crate_state = crate_data.duplicate(true) if crate_data is Dictionary else {}
	
	print("--- [LOAD] Starting load_game() ---")
	print("[LOAD] Raw loaded multitool data: ", save_data.get("multitool", {}))

	tutorial_puzzle_completed = save_data.get("tutorial_puzzle_completed", false)
	dial_puzzle_completed = save_data.get("dial_puzzle_completed", false)
	_puzzles_from_json(save_data.get("puzzles", {}))
	_multitool_from_json(save_data.get("multitool", {}))
	var dialogue_data = save_data.get("played_dialogues", {})
	played_dialogues = dialogue_data if dialogue_data is Dictionary else {}


	# ----------------------------------------------
	# QUEST MANAGER: Restore quest progress.
	# ----------------------------------------------

	var quest_data = save_data.get("quest_progress", {})

	if quest_data is Dictionary:
		QuestManager.load_save_data(quest_data)
	else:
		push_warning(
			"SaveManager: Invalid quest data. Resetting quests."
		)
		QuestManager.reset_progress()
	# ----------------------------------------------
	# LOAD SCENE
	# ----------------------------------------------

	var success: bool = await LoadingScreen.load_scene(
		str(save_data["scene"]),
		null,
		true
	)

	if not success:
		push_error("SaveManager: Could not load saved scene!")
		return

	var player = get_player()

	if player == null:
		push_error("SaveManager: Player not found after loading!")
		await LoadingScreen.finish_loading()
		return

	player.load_save_data(save_data["player"])

	QuestManager.synchronize_saved_progress()

	await LoadingScreen.finish_loading()

	print("Game loaded!")
	print(
		"Loaded tutorial flag: ",
		tutorial_puzzle_completed,
		" raw: ",
		save_data.get("tutorial_puzzle_completed")
	)

	print(
		"Active quest: ",
		QuestManager.get_active_quest()
	)


# --------------------------------------------------
# PUZZLE SERIALIZATION
# --------------------------------------------------

func _puzzles_to_json() -> Dictionary:
	var out := {}

	for id in puzzles:
		var p: Dictionary = puzzles[id]

		out[id] = {
			"completed": p["completed"],
			"cover_removed": p["cover_removed"],
			"cover_pos": [
				p["cover_pos"].x,
				p["cover_pos"].y,
				p["cover_pos"].z
			],
			"cover_rot": [
				p["cover_rot"].x,
				p["cover_rot"].y,
				p["cover_rot"].z
			]
		}

	return out


func _puzzles_from_json(data: Dictionary) -> void:
	puzzles.clear()

	for id in data:
		var d: Dictionary = data[id]
		var pos: Array = d.get("cover_pos", [0, 0, 0])
		var rot: Array = d.get("cover_rot", [0, 0, 0])

		puzzles[id] = {
			"completed": d.get("completed", false),
			"cover_removed": d.get("cover_removed", false),
			"cover_pos": Vector3(
				pos[0], pos[1], pos[2]
			),
			"cover_rot": Vector3(
				rot[0], rot[1], rot[2]
			)
		}


# --------------------------------------------------
# MULTITOOL SERIALIZATION
# --------------------------------------------------

func _multitool_to_json() -> Dictionary:
	var out := {}

	for id in multitool:
		var m: Dictionary = multitool[id]

		out[id] = {
			"completed": m["completed"]
		}

	return out


func _multitool_from_json(data: Dictionary) -> void:
	multitool.clear()

	for id in data:
		var d: Dictionary = data[id]

		multitool[id] = {
			"completed": d.get("completed", false)
		}
	print("[PROGRESS] Restored multitool state into memory -> ", multitool)


# --------------------------------------------------
# SUBSCENES
# --------------------------------------------------

func enter_subscene(
	scene_path: String,
	puzzle_id: String,
	cover: RigidBody3D = null
) -> void:
	if is_changing_room or LoadingScreen.is_loading():
		return

	var player = get_player()

	if player == null:
		push_error("SaveManager: Player not found!")
		return

	current_puzzle_id = puzzle_id

	if cover != null:
		set_cover_transform(
			puzzle_id,
			cover.global_transform
		)

	return_scene = get_tree().current_scene.scene_file_path
	return_player_state = player.get_save_data()

	in_subscene = true
	store_opening_crate_state()

	var success: bool = await LoadingScreen.load_scene(scene_path)
	if not success:
		in_subscene = false
		push_error("SaveManager: Could not enter subscene!")


func return_from_subscene() -> void:
	if is_changing_room or LoadingScreen.is_loading():
		return

	if return_scene == "":
		push_error("SaveManager: No scene to return to!")
		return

	var success: bool = await LoadingScreen.load_scene(
		return_scene, null, true
	)

	if not success:
		push_error("SaveManager: Could not return to scene!")
		return

	var player = get_player()

	if player == null:
		push_error(
			"SaveManager: Player not found after returning!"
		)
		await LoadingScreen.finish_loading()
		return

	player.load_save_data(return_player_state)
	in_subscene = false

	# Persist everything after returning to the main room.
	# This now includes QuestManager progress.
	save_game()
	await LoadingScreen.finish_loading()


# --------------------------------------------------
# RESET PROGRESS
# --------------------------------------------------

func reset_progress() -> void:
	print("[SaveManager] Resetting game progress...")

	# Never reset progression during a room transition.
	if is_changing_room:
		push_error(
			"[SaveManager] Blocked reset during room transition!"
		)
		return

	save_data.clear()

	tutorial_puzzle_completed = false
	dial_puzzle_completed = false

	puzzles.clear()
	multitool.clear()
	played_dialogues.clear()
	opening_crate_state.clear()
	current_puzzle_id = ""
	return_scene = ""
	return_player_state = {}
	in_subscene = false

	QuestManager.reset_progress()

	print("[SaveManager] Progress reset successfully")


func change_room(
	spawn: Spawn,
	elevator_arrival: bool = false
) -> void:

	if is_changing_room or LoadingScreen.is_loading():
		return

	if not SPAWNS.has(spawn):
		push_error("[SaveManager] Invalid spawn point!")
		return

	is_changing_room = true

	var data: Dictionary = SPAWNS[spawn]
	var path: String = data["scene"]

	# ==========================================
	# PRESERVE GAME PROGRESSION
	# ==========================================

	var preserved_multitool := multitool.duplicate(true)
	var preserved_puzzles := puzzles.duplicate(true)

	var preserved_dial := dial_puzzle_completed
	var preserved_tutorial := tutorial_puzzle_completed

	var preserved_quests: Dictionary = (
		QuestManager.get_save_data().duplicate(true)
	)

	print("======= BEFORE ROOM CHANGE =======")
	print("Destination: ", path)
	print("Multitool: ", preserved_multitool)
	print("Puzzles: ", preserved_puzzles)
	print("Dial completed: ", preserved_dial)
	print("Tutorial completed: ", preserved_tutorial)
	print("==================================")

	# Preserve whether the multitool is equipped.
	var was_equipped := false

	var old_equipment := get_tree().get_first_node_in_group(
		"multitool_equipment"
	)

	if is_instance_valid(old_equipment):
		was_equipped = old_equipment.get("is_equipped") == true

	# Save current progress before unloading the scene.
	save_game()

	# ==========================================
	# LOAD DESTINATION
	# ==========================================

	var packed_scene := SceneLoader.get_loaded_scene(path)
	var start_time := Time.get_ticks_msec()

	if elevator_arrival:
		await SceneTransition.capture_frame()

	var success: bool = await LoadingScreen.load_scene(
		path, packed_scene, true
	)

	if not success:
		push_error("[SaveManager] Could not load room: " + path)
		SceneLoader.release_scene(path)
		var current_player := get_player()
		if is_instance_valid(current_player):
			current_player.enable_controls()
		if elevator_arrival:
			await SceneTransition.release_frame()
		is_changing_room = false
		return

	SceneLoader.release_scene(path)

	# ==========================================
	# VERIFY AND RESTORE PROGRESSION
	# ==========================================

	print("======= AFTER SCENE LOADING =======")
	print("Multitool: ", multitool)
	print("Puzzles: ", puzzles)
	print("Dial completed: ", dial_puzzle_completed)
	print("===================================")

	if multitool != preserved_multitool:
		push_warning(
			"[SaveManager] Multitool progress changed during scene loading!"
		)

	if puzzles != preserved_puzzles:
		push_warning(
			"[SaveManager] Puzzle progress changed during scene loading!"
		)

	# Restore the progression snapshot.
	multitool = preserved_multitool
	puzzles = preserved_puzzles

	dial_puzzle_completed = preserved_dial
	tutorial_puzzle_completed = preserved_tutorial

	QuestManager.load_save_data(preserved_quests)

	# ==========================================
	# RESTORE PLAYER
	# ==========================================

	var player := get_player()

	if player == null:
		push_error(
			"[SaveManager] Player not found after room change!"
		)

		if elevator_arrival:
			await SceneTransition.release_frame()

		await LoadingScreen.finish_loading()
		is_changing_room = false
		return

	var elevator := get_tree().get_first_node_in_group(
		"elevator_arrival"
	) as Node3D

	var spawn_position: Vector3 = data["position"]

	# Keep controls disabled until the loading screen is removed.
	player.disable_controls()
	# Prepare the elevator before spawning the player.
	if elevator_arrival and is_instance_valid(elevator):
		elevator.call("prepare_arrival")

	# Position the player inside the elevator.
	player.global_position = spawn_position
	player.velocity = Vector3.ZERO

	player.set_spawn_rotation(
		float(data.get("yaw", 0.0)),
		float(data.get("pitch", 0.0))
	)

	player.reset_physics_interpolation()

	# Restore unlocked abilities.
	if player.has_method("restore_multitool_abilities"):
		player.call("restore_multitool_abilities")

	# Restore equipped multitool and upgrades.
	var equipment := get_tree().get_first_node_in_group(
		"multitool_equipment"
	)

	if is_instance_valid(equipment):
		equipment.set("is_equipped", was_equipped)

		if equipment.has_method("restore_multitool_state"):
			equipment.call("restore_multitool_state")

	# Notify listeners about restored progression.
	for id in multitool.keys():
		if is_multitool_part_complete(id):
			multitool_part_completed.emit(id)

	for id in puzzles.keys():
		if is_puzzle_completed(id):
			puzzle_completed.emit(id)

	# ==========================================
	# FINISH ELEVATOR ARRIVAL
	# ==========================================

	if elevator_arrival:
		await SceneTransition.release_frame()

	await LoadingScreen.finish_loading()

	print(
		"[SaveManager] Scene transition completed in ",
		(Time.get_ticks_msec() - start_time) / 1000.0,
		" seconds"
	)

	# Only play the elevator arrival animation once.
	if elevator_arrival and is_instance_valid(elevator):
		await elevator.call("play_arrival")

	# Restore controls for both elevator and forcefield travel.
	if is_instance_valid(player):
		player.velocity = Vector3.ZERO
		player.enable_controls()

	# Record successful arrival in the engine room.
	if spawn == Spawn.ROOM2_ENGINE:
		QuestManager.record_event("gravity_route_used")
		QuestManager.record_event("engine_room_reached")

	# Save the destination room and restored progression.
	save_game()

	print("======= ROOM CHANGE COMPLETE =======")
	print("Multitool: ", multitool)
	print("Puzzles: ", puzzles)
	print("Dial completed: ", dial_puzzle_completed)
	print("Tutorial completed: ", tutorial_puzzle_completed)
	print("====================================")

	is_changing_room = false


# --------------------------------------------------
# SETTINGS
# --------------------------------------------------

func _reset_fov_setting() -> void:
	var data := {}

	if FileAccess.file_exists(SETTINGS_FILE):
		var f = FileAccess.open(
			SETTINGS_FILE,
			FileAccess.READ
		)

		if f:
			var parsed = JSON.parse_string(f.get_as_text())
			f.close()

			if parsed is Dictionary:
				data = parsed

	data["fov"] = DEFAULT_FOV

	var out = FileAccess.open(
		SETTINGS_FILE,
		FileAccess.WRITE
	)

	if out:
		out.store_string(JSON.stringify(data, "\t"))
		out.close()


# --------------------------------------------------
# NEW GAME
# --------------------------------------------------

func initialize_new_game() -> bool:
	if is_changing_room:
		push_error(
			"[SaveManager] Cannot initialize a new game during room transition!"
		)
		return false

	reset_progress()
	_reset_fov_setting()

	return true


func new_game() -> void:
	if LoadingScreen.is_loading():
		return

	if not initialize_new_game():
		return

	play_opening_cinematic = true

	print("[SaveManager] Opening cinematic enabled!")

	# Start loading Room1 in the background.
	SceneLoader.preload_scene(START_SCENE)

	# Play the opening cutscene.
	var success: bool = await LoadingScreen.load_scene(
		INTRO_CUTSCENE
	)

	if not success:
		play_opening_cinematic = false


func finish_cutscene() -> void:
	play_opening_cinematic = true

	var packed_scene: PackedScene = SceneLoader.get_loaded_scene(
		START_SCENE
	)

	var success: bool = await LoadingScreen.load_scene(
		START_SCENE,
		packed_scene
	)

	if not success:
		push_error(
			"[SaveManager] Could not load Room1!"
		)

		play_opening_cinematic = false
	


# --------------------------------------------------
# MULTITOOL PROGRESS
# --------------------------------------------------

func _multitool(id: String) -> Dictionary:
	if not multitool.has(id):
		multitool[id] = {
			"completed": false
		}

	return multitool[id]


func is_multitool_part_complete(id: String) -> bool:
	return _multitool(id)["completed"]


func complete_multitool_part(id: String) -> void:
	var m := _multitool(id)
	m["completed"] = true
	print("[PROGRESS] Multitool part marked complete -> ID: ", id)
	
	multitool_part_completed.emit(id)
	
func can_translate() -> bool:
	return (
		is_multitool_part_complete("pickup_multitool")
		and is_multitool_part_complete("comms_upgrade")
	)
#endregion


# --------------------------------------------------
# PUZZLE STATE
# --------------------------------------------------

func _puzzle(id: String) -> Dictionary:
	if not puzzles.has(id):
		puzzles[id] = {
			"completed": false,
			"cover_removed": false,
			"cover_pos": Vector3.ZERO,
			"cover_rot": Vector3.ZERO
		}

	return puzzles[id]


func is_puzzle_completed(id: String) -> bool:
	return _puzzle(id)["completed"]


func complete_puzzle(id: String) -> void:
	var p := _puzzle(id)

	p["completed"] = true
	p["cover_removed"] = false
	puzzle_completed.emit(id)


func is_cover_removed(id: String) -> bool:
	return _puzzle(id)["cover_removed"]


func set_cover_transform(
	id: String,
	t: Transform3D
) -> void:
	var p := _puzzle(id)

	p["cover_removed"] = true
	p["cover_pos"] = t.origin
	p["cover_rot"] = t.basis.orthonormalized().get_euler()


func get_cover_transform(id: String) -> Transform3D:
	var p := _puzzle(id)

	return Transform3D(
		Basis.from_euler(p["cover_rot"]),
		p["cover_pos"]
	)

func store_opening_crate_state() -> void:
	var crate := get_tree().get_first_node_in_group("opening_cinematic_crate")
	if is_instance_valid(crate) and crate.has_method("get_crate_state"):
		opening_crate_state = crate.get_crate_state()


# --------------------------------------------------
# DIALOGUE STATE
# --------------------------------------------------

func has_played_dialogue(id: String) -> bool:
	return played_dialogues.has(id)


func mark_dialogue_played(id: String) -> void:
	played_dialogues[id] = true
