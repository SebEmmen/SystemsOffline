@tool
class_name InspectComponent
extends InteractableComponent


enum InspectType{
	POSTER,
	CRATE,
	PUZZLE,
	MONITOR
	}


	
@export var inspect_type: InspectType
#region Inspect Variables
@export_group("Inspect")
@export var inspect_camera : Camera3D
#endregion

@export_group("Quest Discovery")
@export var inspection_quest_event: String = ""
@export var powered_inspection_quest_event: String = ""
@export var translated_inspection_quest_event: String = ""
@export var completion_quest_event: String = ""

#region Poster Variable
#region Poster Variable
@export_group("Poster")
var default_font: Font = ThemeDB.fallback_font

@export var alien_language_screen: MeshInstance3D
@export var human_language_screen: MeshInstance3D
@export var poster_text: Label3D

@export_subgroup("Power Dependent Poster")
@export var requires_engine_power: bool = false

@export var required_engine_puzzles: Array[String] = [
	"strength_upgrade",
	"fuel_adding_puzzle"
]

@export var poster_power_off_alien: Node3D
@export var poster_power_off_human: Node3D
@export var poster_power_off_icon: Node3D
#endregion
#endregion

#region Crate Variables
@export_group("Crate")
@export var number_label: Label3D
@export var number : String = "0"
@export var crate_lid: Node3D
@export var lid_target: Marker3D

@onready var lid_position: Vector3 
@onready var lid_rotation: Vector3
@onready var open:= false

var lid_animating: bool = false
#endregion

#region Puzzle Variable
@export_group("Puzzle")
@export var puzzle_overlay_scene: PackedScene
@export_file("*.tscn") var puzzle_scene: String = "res://src/3d/Scenes/objects/.scn"
@export var puzzle_id: String = ""
@export var power_off: Node3D
@export var power_on: Node3D
@export var elevator_on: MeshInstance3D
@export var elevator_off: MeshInstance3D
@export var wire_cover: RigidBody3D
@export var movable_objects: Node3D
@export var cover: MeshInstance3D
@export var bridge_controls_scene: PackedScene
@export var electrical_sparks: Node3D

var cover_home: Transform3D
var fixed: bool = false

var cover_removed: bool = false
var cover_drop_time: float = 0.0

var puzzle_layer: CanvasLayer
var puzzle_viewport: SubViewport
var puzzle_instance: Node
#endregion

#region Monitor Variables
@export_group("Monitor")
@export var lightning_off: Node3D
@export var main_screen: MeshInstance3D
@export var side_screen: MeshInstance3D
@export var puzzle_dependent: String
@export var monitor_icon: Sprite3D
@export var engine_puzzle: Node
@export var monitor_puzzle: Node
@export var monitor_spotlight: OmniLight3D



@export_subgroup("Monitor Translation")
@export var monitor_alien_screen: Node3D
@export var monitor_human_screen: Node3D
@export var monitor_power_off_screen: Node3D
@export var translation_puzzle: DialPuzzle2D


signal monitor_entered
signal monitor_exited

var monitor_active := false
#endregion
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_setup_audio_players()

	match inspect_type:
		InspectType.POSTER:
			SaveManager.multitool_part_completed.connect(
				_on_multitool_part_completed
			)

			if requires_engine_power:
				SaveManager.puzzle_completed.connect(
					_on_poster_puzzle_completed
				)


			translate()

		InspectType.CRATE:
			ready_crate()

		InspectType.PUZZLE:
			ready_puzzle()

		InspectType.MONITOR:
			SaveManager.puzzle_completed.connect(
				func(_id): update_monitor()
			)

			SaveManager.multitool_part_completed.connect(
				_on_multitool_part_completed
			)

			if is_instance_valid(monitor_puzzle):
				if monitor_puzzle.has_signal("puzzle_exited"):
					monitor_puzzle.connect(
						"puzzle_exited",
						exit_monitor
					)

			if translation_puzzle:
				translation_puzzle.correct_attempt.connect(
					play_secondary_se
				)

				translation_puzzle.wrong_attempt.connect(
					play_tertiary_se
				)

				_connect_puzzle_completion(translation_puzzle)

			if is_instance_valid(monitor_puzzle):
				_connect_puzzle_completion(monitor_puzzle)

			if is_instance_valid(engine_puzzle):
				_connect_puzzle_completion(engine_puzzle)

			update_monitor()

func _connect_puzzle_completion(puzzle: Node) -> void:
	if not is_instance_valid(puzzle):
		return

	if completion_quest_event.is_empty():
		return

	var completion_signals: Array[String] = [
		"solved",
		"puzzle_completed",
		"puzzle_solved"
	]

	for signal_name in completion_signals:
		if puzzle.has_signal(signal_name):

			if not puzzle.is_connected(
				signal_name,
				_record_puzzle_completion_quest
			):
				puzzle.connect(
					signal_name,
					_record_puzzle_completion_quest
				)

			print(
				"[QUEST] Connected ",
				puzzle.name,
				" to ",
				completion_quest_event
			)

			return

func _record_puzzle_completion_quest() -> void:
	if Engine.is_editor_hint():
		return

	if completion_quest_event.is_empty():
		return

	record_specific_quest_event(completion_quest_event)

	print("[QUEST] Puzzle completed: ", completion_quest_event)

	SaveManager.save_game()


func interact() -> void:
	if Engine.is_editor_hint() or not can_interact or is_locked_lore_reward():
		return

	if lore_data != null:
		super.interact()
		return

	match inspect_type:
		InspectType.POSTER:
			inspect_poster()

		InspectType.CRATE:
			if is_interacting or is_transitioning:
				return

			if not open and not lid_animating:
				open_crate()
			else:
				enter_crate()
		
		InspectType.PUZZLE:
			enter_puzzle()
		InspectType.MONITOR:
			enter_monitor()

func _record_inspection_quest() -> void:
	if Engine.is_editor_hint():
		return

	record_quest_event()

	record_specific_quest_event(
		inspection_quest_event
	)

	var powered := true

	if inspect_type == InspectType.MONITOR:
		powered = (
			puzzle_dependent.is_empty()
			or SaveManager.is_puzzle_completed(
				puzzle_dependent
			)
		)

		if powered:
			record_specific_quest_event(
				powered_inspection_quest_event
			)

	# Support translated monitors AND posters.
	if inspect_type in [
		InspectType.MONITOR,
		InspectType.POSTER
	]:
		if powered and SaveManager.can_translate():
			record_specific_quest_event(
				translated_inspection_quest_event
			)

func _on_multitool_part_completed(part_id: String) -> void:
	if part_id != "pickup_multitool" and part_id != "comms_upgrade":
		return

	match inspect_type:
		InspectType.POSTER:
			translate()

		InspectType.MONITOR:
			update_monitor()
#region Inspect Functions

#func interact_inspect() -> void:
	#object_ref.enter_inspect()


func enter_inspect() -> void:
	if is_interacting or is_transitioning:
		return
	is_interacting = true
	
	player.disable_controls()
	player.visible = false

	# Hide mouse AFTER disabling controls
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	await get_tree().process_frame
	await transition(player_camera, inspect_camera)




func exit_inspect() -> void:
	if not is_interacting or is_transitioning:
		return


	await transition(inspect_camera, player_camera)
	player.visible = true

	is_interacting = false

	await get_tree().process_frame
	player.enable_controls()



func get_interaction_message() -> String:
	match inspect_type:
		InspectType.CRATE:
			if not open and not lid_animating:
				return "Press [E] to move"
			return "Press [E] to view"

		InspectType.POSTER:
			return "Press [E] to view"
		
	return "Press [E] to interact"



#endregion

#region Crate Functions

func ready_crate() -> void:
	if number_label:
		number_label.text = number
	elif inspect_type == InspectType.CRATE:
		push_warning("InspectComponent: 'number_label' is not assigned on " + name)
		
	if crate_lid:
		lid_position = crate_lid.position
		lid_rotation = crate_lid.rotation
	elif inspect_type == InspectType.CRATE:
		push_warning("InspectComponent: 'crate_lid' is not assigned on " + name)

func place_lid_next() -> void:
	if crate_lid == null or lid_target == null:
		return

	var tween_lid := create_tween()
	tween_lid.set_parallel(true)

	tween_lid.tween_property(
		crate_lid,
		"global_position",
		lid_target.global_position,
		0.5
	)

	tween_lid.tween_property(
		crate_lid,
		"global_rotation",
		lid_target.global_rotation,
		0.5
	)

	await tween_lid.finished




func enter_crate() -> void:
	if not open and not lid_animating:
		return

	if is_interacting or is_transitioning:
		return

	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	await enter_inspect()
	_record_inspection_quest()

	


func exit_crate() -> void:
	if not is_interacting or is_transitioning:
		return

	await exit_inspect()

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func open_crate() -> void:
	play_primary_se()
	if open or lid_animating:
		return

	if crate_lid == null or lid_target == null:
		return

	open = true
	lid_animating = true

	# Position tween: X first, then Y.
	var position_tween := create_tween()
	position_tween.set_trans(Tween.TRANS_QUAD)
	position_tween.set_ease(Tween.EASE_IN_OUT)

	position_tween.tween_property(
		crate_lid,
		"position:x",
		lid_target.position.x,
		0.5
	)

	position_tween.tween_property(
		crate_lid,
		"position:y",
		lid_target.position.y,
		0.9
	)


	var rotation_tween := create_tween()

	rotation_tween.set_trans(Tween.TRANS_QUINT)
	rotation_tween.set_ease(Tween.EASE_IN_OUT)

	rotation_tween.tween_property(
		crate_lid,
		"rotation",
		lid_target.rotation,
		1.4
	)

	await position_tween.finished
	await rotation_tween.finished

	lid_animating = false


#endregion

#region Poster Functions

func inspect_poster() -> void:
	if is_interacting or is_transitioning:
		return

	is_interacting = true
	player.disable_controls()
	player.visible = false

	# Visible so the player can see and use the cursor
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	await get_tree().process_frame
	await transition(player_camera, inspect_camera)
	_record_inspection_quest()
	

func exit_poster() -> void:
	if not is_interacting or is_transitioning:
		return

	await transition(inspect_camera, player_camera)
	player.visible = true

	is_interacting = false
		
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await get_tree().process_frame
	player.enable_controls()
	

func translate() -> void:
	var can_translate := SaveManager.can_translate()

	# Special power-dependent poster
	if requires_engine_power:
		update_power_dependent_poster()
		return

	# Regular poster behaviour
	if is_instance_valid(alien_language_screen):
		alien_language_screen.visible = not can_translate

	if is_instance_valid(human_language_screen):
		human_language_screen.visible = can_translate


func is_poster_engine_powered() -> bool:
	if required_engine_puzzles.is_empty():
		return false

	for id in required_engine_puzzles:
		if not SaveManager.is_puzzle_completed(id):
			return false

	return true


func update_power_dependent_poster() -> void:
	var translated := SaveManager.can_translate()
	var powered := is_poster_engine_powered()

	# State 1: Untranslated power off screen
	if is_instance_valid(poster_power_off_alien):
		poster_power_off_alien.visible = (
			not powered and not translated
		)

	# State 2: Translated power off screen
	if is_instance_valid(poster_power_off_human):
		poster_power_off_human.visible = (
			not powered and translated
		)

	# State 3: Powered human language screen
	if is_instance_valid(human_language_screen):
		human_language_screen.visible = (
			powered and translated
		)

	# Red lightning bolt
	if is_instance_valid(poster_power_off_icon):
		poster_power_off_icon.visible = not powered

	# Optional powered alien language screen
	if is_instance_valid(alien_language_screen):
		alien_language_screen.visible = (
			powered and not translated
		)


func _on_poster_puzzle_completed(id: String) -> void:
	if id in required_engine_puzzles:
		translate()

#endregion

#region Puzzle Functions
func ready_puzzle() -> void:
	if puzzle_id == "":
		push_warning("InspectComponent: puzzle_id not set on " + name)

	fixed = SaveManager.is_puzzle_completed(puzzle_id)
	cover_removed = SaveManager.is_cover_removed(puzzle_id)

	if wire_cover:
		cover_home = wire_cover.global_transform   # original spot on the panel
		if fixed:
			wire_cover.freeze = true
			cover_removed = false
		elif cover_removed:
			var saved: Variant = SaveManager.get_cover_transform(puzzle_id)
			var s := wire_cover.global_transform.basis.get_scale()
			wire_cover.global_transform = Transform3D(saved.basis.scaled(s), saved.origin)
			wire_cover.freeze = true

	can_interact = not fixed
	if power_on:
		power_on.visible = fixed
	if power_off:
		power_off.visible = not fixed

	if elevator_on and elevator_off:
		elevator_on.visible = fixed
		elevator_off.visible = not fixed
	if is_instance_valid(electrical_sparks):
		electrical_sparks.visible = not fixed

func _return_cover() -> void:
	if wire_cover == null:
		return
	cover_removed = false
	wire_cover.freeze = true
	wire_cover.linear_velocity = Vector3.ZERO
	wire_cover.angular_velocity = Vector3.ZERO

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(wire_cover, "global_transform", cover_home, 0.6)

func _open_puzzle_viewport() -> void:
	if puzzle_overlay_scene == null:
		push_error("[PUZZLE] No puzzle overlay scene assigned.")
		exit_puzzle()
		return

	var scene := load(puzzle_scene) as PackedScene

	if scene == null:
		push_error("[PUZZLE] Could not load: " + puzzle_scene)
		exit_puzzle()
		return

	puzzle_layer = puzzle_overlay_scene.instantiate()

	puzzle_viewport = puzzle_layer.get_node_or_null(
		"SubViewportContainer/SubViewport"
	) as SubViewport

	if puzzle_viewport == null:
		push_error("[PUZZLE] SubViewport not found.")
		exit_puzzle()
		return

	puzzle_instance = scene.instantiate()
	puzzle_viewport.add_child(puzzle_instance)

	var emitter := _find_puzzle_emitter(puzzle_instance)

	if emitter == null:
		push_error(
			"[PUZZLE] No node with puzzle_completed found in "
			+ puzzle_scene
		)
		exit_puzzle()
		return

	# Connect signals before entering the scene tree.
	print("[PUZZLE] Connecting to: ", emitter.name)

	if not emitter.is_connected(
		"puzzle_completed",
		_on_puzzle_completed
	):
		emitter.connect(
			"puzzle_completed",
			_on_puzzle_completed
		)

	if emitter.has_signal("puzzle_exited"):
		if not emitter.is_connected(
			"puzzle_exited",
			exit_puzzle
		):
			emitter.connect(
				"puzzle_exited",
				exit_puzzle
			)

	# Add the bridge controls.
	if bridge_controls_scene:
		var bridge_controls := bridge_controls_scene.instantiate()
		puzzle_layer.add_child(bridge_controls)

		if bridge_controls is CanvasLayer:
			bridge_controls.layer = puzzle_layer.layer + 1

	# Finally, add the overlay to the scene tree.
	get_tree().root.add_child(puzzle_layer)

	print("[PUZZLE] Opened: ", puzzle_id)

func _find_puzzle_emitter(root: Node) -> Node:
	if root.has_signal("puzzle_completed"):
		return root
	for child in root.find_children("*", "", true, false):
		if child.has_signal("puzzle_completed"):
			return child
	return null

func enter_puzzle() -> void:
	if is_interacting or is_transitioning:
		return

	if wire_cover and not cover_removed:
		cover_removed = true
		cover_drop_time = Time.get_ticks_msec() / 1000.0

		wire_cover.fall_off()
		play_primary_se()

		_record_inspection_quest()
		return

	# Cover still falling: ignore the press.
	if not _cover_is_settled():
		return

	_record_inspection_quest()

	is_interacting = true
	player.disable_controls()

	if wire_cover:
		SaveManager.set_cover_transform(
			puzzle_id,
			wire_cover.global_transform
		)

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_puzzle_viewport()

func _cover_is_settled() -> bool:
	if wire_cover == null:
		return true
	var elapsed := Time.get_ticks_msec() / 1000.0 - cover_drop_time
	return elapsed > 0.5 and (wire_cover.sleeping or wire_cover.linear_velocity.length() < 0.05)

func exit_puzzle() -> void:
	print("exit_wires_puzzle, is_interacting = ", is_interacting)
	if not is_interacting:
		return

	if puzzle_layer:
		puzzle_layer.queue_free()
		puzzle_layer = null
		puzzle_viewport = null
		puzzle_instance = null

	is_interacting = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	SaveManager.save_game()
	await get_tree().process_frame
	player.enable_controls()

func _on_puzzle_completed() -> void:
	SaveManager.complete_puzzle(puzzle_id)
	record_specific_quest_event(completion_quest_event)

	fixed = true

	if is_instance_valid(electrical_sparks):
		electrical_sparks.visible = false

	can_interact = false

	if movable_objects:
		movable_objects.visible = true

	if cover:
		cover.visible = true

	if power_on:
		power_on.visible = true

	if power_off:
		power_off.visible = false

	if elevator_on and elevator_off:
		elevator_on.visible = true
		elevator_off.visible = false

	exit_puzzle()
	_return_cover()
	_record_inspection_quest()


#endregion

#region Monitor Functions

func enter_monitor() -> void:
	if is_interacting or is_transitioning:
		return

	is_interacting = true
	player.disable_controls()
	player.visible = false

	# Visible so the player can see and use the cursor
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	await get_tree().process_frame
	await transition(player_camera, inspect_camera)

	monitor_active = true
	_record_inspection_quest()
	monitor_entered.emit()

func update_monitor() -> void:
	var powered := (
		puzzle_dependent.is_empty()
		or SaveManager.is_puzzle_completed(puzzle_dependent)
	)

	var translated := SaveManager.can_translate()

	# Existing monitor screens
	if main_screen:
		main_screen.visible = powered

	if side_screen:
		side_screen.visible = powered

	# Alien language screen
	if monitor_alien_screen:
		monitor_alien_screen.visible = powered and not translated

	# Human language screen
	if monitor_human_screen:
		monitor_human_screen.visible = powered and translated

	# Power off screen
	if monitor_power_off_screen:
		monitor_power_off_screen.visible = not powered

	# Power off warning
	if lightning_off:
		lightning_off.visible = not powered

	# Monitor icon
	if monitor_icon:
		monitor_icon.visible = powered

	# Monitor spotlight
	if is_instance_valid(monitor_spotlight):
		monitor_spotlight.visible = powered

func exit_monitor() -> void:
	if not monitor_active or is_transitioning:
		return

	if is_instance_valid(engine_puzzle):
		if engine_puzzle.has_method("is_completion_sequence_running"):
			if engine_puzzle.call("is_completion_sequence_running"):
				return

	if is_instance_valid(monitor_puzzle):
		if monitor_puzzle.has_method("is_completion_sequence_running"):
			if monitor_puzzle.call("is_completion_sequence_running"):
				return

	monitor_active = false
	monitor_exited.emit()

	await transition(inspect_camera, player_camera)

	player.visible = true
	is_interacting = false

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	await get_tree().process_frame
	player.enable_controls()

	if is_instance_valid(engine_puzzle) and engine_puzzle.get("completed"):
		SaveManager.save_game()
#endregion
func _input(event: InputEvent) -> void:
	if not is_interacting or is_transitioning:
		return

	if OS.is_debug_build() and monitor_active and is_instance_valid(engine_puzzle):
		if event is InputEventKey and event.keycode == KEY_F10 and event.pressed and not event.echo:
			engine_puzzle.call("debug_complete")
			get_viewport().set_input_as_handled()
			return

	if inspect_type == InspectType.PUZZLE:
		if event.is_action_pressed("ui_cancel"):
			exit_puzzle()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		match inspect_type:
			InspectType.CRATE:
				exit_crate()
				get_viewport().set_input_as_handled()
			InspectType.POSTER:
				exit_poster()
				get_viewport().set_input_as_handled()
			InspectType.MONITOR:
				exit_monitor()
				get_viewport().set_input_as_handled()
		
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
