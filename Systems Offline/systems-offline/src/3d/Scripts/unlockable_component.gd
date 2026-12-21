@tool
class_name UnlockableComponent
extends InteractableComponent

enum UnlockableType{
	DOOR,
	COVER,
	CASE
}

@export var unlockable_type: UnlockableType

#region Unlockable Specific Variables
@export_group("Unlockable")
@onready var default_position: Vector3 = object_ref.position
@export var locked: bool = true
@onready var open: bool = false
#endregion

#region Door Specific Variables
@export_group("Door Quest Events")
@export var door_opened_quest_event: String = ""
@export_group("Door Panels")
@export var requires_strength: bool = false
@export var left_door: Node3D
@export var right_door: Node3D
@export var slide_distance: float = 5
@export var slide_duration: float = 2
@export var trigger_area: Area3D

@export_group("Jammed Door")
@export var jammed_door: bool = false
@export_range(0.0, 1.0, 0.001) var jammed_open_amount: float = 0.5:
	set(value):
		jammed_open_amount = value

		if Engine.is_editor_hint():
			return

		if is_node_ready():
			_update_jammed_position()
@export var force_open_duration: float = 2
@export var jammed_crate: Node3D
@export var crate_target: Marker3D
@export var crate_x_duration: float = 1
@export var crate_z_duration: float = 2

var permanently_open: bool = false

@export_group("Jammed Door Effects")
@export var jammed_sparks: Array[GPUParticles3D] = []
@export var spark_interval_min: float = 0.3
@export var spark_interval_max: float = 0.8

var sparks_active: bool = false

@export_group("Door Handles")
@export var left_handle: Node3D
@export var right_handle: Node3D
@export var handle_push_distance: float = -0.059
@export var handle_duration: float = 0.25
@export var handle_hide_delay: float = 1.0

@export var left_button_mesh: MeshInstance3D
@export var right_button_mesh: MeshInstance3D
@export var handle_light_on: Array[MeshInstance3D]
@export var handle_light_off: Array[MeshInstance3D]

var first_time := true
var want_open := false
var is_open: bool = false
var is_moving: bool = false
var left_closed_position: Vector3
var right_closed_position: Vector3
var left_handle_original_position: Vector3
var right_handle_original_position: Vector3

var hide_timer_version: int = 0
#endregion
var audiotimer: bool = false
#region Cover Specific Variables
@export_group("Cover")
@export var cover_fade_duration: float = 0.5
@export var keypad: KeypadComponent
@export var key: RigidBody3D
@export var pivot_left: Node3D
@export var pivot_right: Node3D
@export var cover_body: StaticBody3D

@export_group("Key Animation")
@export var key_start: Marker3D
@export var key_insert: Marker3D
@export var key_turn: Marker3D
@export var key_hanger_target: Marker3D
@export var key_arc_height: float = 0.8
@export var sliding_door: Node3D
@export var needskey_sounds: Array[AudioStream] = []
#@onready var needskey_sound_player: AudioStreamPlayer3D = $NeedsKeySoundPlayer


var cinematic_key_scale: Vector3 = Vector3.ONE

var closed_left_rotation: float
var closed_right_rotation: float

var original_collision_layer: int
var original_collision_mask: int

#endregion


#region Case Specific Variables
@export_group("Case")
@export var lid: Node3D
@export var lid_open_angle: float = 95.0
@export var lid_open_duration: float = 1.2
@export_enum("X", "Y", "Z") var lid_axis: int = 1

@export_group("Case Key Animation")
@export var case_key_scene: PackedScene = preload(
	"res://src/3d/Scenes/objects/Multitool/Multitool Key.tscn"
)
@export var case_key_start: Marker3D
@export var case_key_insert: Marker3D
@export var case_key_turn: Marker3D

var case_lid_closed_rotation: Vector3
#endregion




# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if Engine.is_editor_hint():
		return

	_setup_audio_players()


	match unlockable_type:
		UnlockableType.COVER:
			if pivot_left == null or pivot_right == null or cover_body == null:
				push_error("Cover is missing required node references!")
				return

			closed_left_rotation = pivot_left.rotation.z
			closed_right_rotation = pivot_right.rotation.z

			original_collision_layer = cover_body.collision_layer
			original_collision_mask = cover_body.collision_mask

			ready_cover()
		
		UnlockableType.DOOR:
			ready_door()
		UnlockableType.CASE:
			ready_case()

func interact() -> void:
	match unlockable_type:
		UnlockableType.DOOR:
			interact_door()
		UnlockableType.COVER:
			open_cover()
		UnlockableType.CASE:
			if locked:
				open_lid()
			else:
				tween_lid()

func random_sound_selector() -> void:
	if not audiotimer:
			audiotimer = true
			random_array_se()
			await get_tree().create_timer(2.0).timeout
			audiotimer = false
#region Door Functions

func ready_door() -> void:
	if not _validate_door_references():
		return

	left_closed_position = left_door.position
	right_closed_position = right_door.position

	left_handle_original_position = left_handle.position
	right_handle_original_position = right_handle.position

	# Restore a permanently opened door.
	if not door_opened_quest_event.is_empty():
		if QuestManager.has_event(
			door_opened_quest_event
		) and jammed_door:

			permanently_open = true
			jammed_door = false
			locked = false
			is_open = true
			open = true
			first_time = false
			want_open = true
			can_interact = false

			left_door.position = (
				left_closed_position
				+ Vector3.LEFT * slide_distance
			)

			right_door.position = (
				right_closed_position
				+ Vector3.RIGHT * slide_distance
			)

			if is_instance_valid(jammed_crate) \
			and is_instance_valid(crate_target):
				jammed_crate.global_position.x = (
					crate_target.global_position.x
				)
				jammed_crate.global_position.z = (
					crate_target.global_position.z
				)

			stop_jammed_sparks()
			toggle_handle_light(true, false)

			left_handle.hide()
			right_handle.hide()

			return
	toggle_handle_light(!locked, locked)

	if jammed_door:
		is_open = false
		requires_strength = true
		_update_jammed_position()

	if not Engine.is_editor_hint():
		start_jammed_sparks()

func interact_door() -> void:
	if permanently_open or is_moving:
		return

	if not _validate_door_references():
		return

	if jammed_door:
		if not player.has_strength:
			play_spark_burst()

			if not SaveManager.has_played_dialogue("Locked_Engine"):
				SaveManager.mark_dialogue_played("Locked_Engine")
				Notification.dialogue_sequence(DialogueLines.Locked_Engine, DialogueLines.Locked_Engine_Audio, 0.0, "engine_door_jammed")
				
			else:
				Notification.say("It's jammed. I need more strength to force it open.",
					"PLAYER",
					3.0)

			random_sound_selector()
			can_interact = true
			return

		await force_open_door()
		return

	if locked:
		record_quest_event()

		Notification.locked_notification()
		random_sound_selector()
		return

	if requires_strength and not player.has_strength:
		Notification.say(
			"This door is too heavy.",
			"PLAYER",
			3.0
		)

		random_sound_selector()
		can_interact = true
		return

	if first_time:
		first_time = false
		want_open = true
		open_door()
	else:
		_update_door()

	await get_tree().create_timer(1.0).timeout
	can_interact = true

func force_open_door() -> void:
	if is_moving or permanently_open:
		return

	if not player.has_strength:
		return

	is_moving = true
	can_interact = false

	#player.disable_controls()

	left_handle.show()
	right_handle.show()

	play_primary_se()
	await animate_handles(true)

	play_secondary_se()

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		left_door,
		"position",
		left_closed_position + Vector3.LEFT * slide_distance,
		force_open_duration
	)

	tween.tween_property(
		right_door,
		"position",
		right_closed_position + Vector3.RIGHT * slide_distance,
		force_open_duration
	)

	if is_instance_valid(jammed_crate) and is_instance_valid(crate_target):
		tween.tween_property(
			jammed_crate,
			"global_position:x",
			crate_target.global_position.x,
			crate_x_duration
		).set_delay(.5)

		tween.tween_property(
			jammed_crate,
			"global_position:z",
			crate_target.global_position.z,
			crate_z_duration
		).set_delay(.5 + crate_x_duration)

	await tween.finished
	stop_jammed_sparks()

	permanently_open = true
	jammed_door = false
	locked = false
	is_open = true
	open = true
	is_moving = false
	first_time = false
	want_open = true

	toggle_handle_light(true, false)
	hide_handles_after_delay()

	# Record successful door opening.
	record_specific_quest_event(
		door_opened_quest_event
	)

	SaveManager.save_game()

	#player.enable_controls()

func play_spark_burst() -> void:
	for sparks in jammed_sparks:
		if is_instance_valid(sparks):
			sparks.restart()
			sparks.emitting = true
			
func start_jammed_sparks() -> void:
	if sparks_active:
		return

	sparks_active = true

	while sparks_active:
		play_spark_burst()

		await get_tree().create_timer(
			randf_range(
				spark_interval_min,
				spark_interval_max
			)
		).timeout
		
func stop_jammed_sparks() -> void:
	sparks_active = false

	for sparks in jammed_sparks:
		if is_instance_valid(sparks):
			sparks.emitting = false

func open_door() -> void:
	if jammed_door or permanently_open:
		return

	if is_open or is_moving or locked:
		return

	if requires_strength and not player.has_strength:
		return

	is_moving = true
	left_handle.show()
	right_handle.show()

	play_primary_se()
	await animate_handles(true)
	play_secondary_se()
	await animate_doors(true)

	is_open = true
	is_moving = false

	# Record successful door opening.
	record_specific_quest_event(door_opened_quest_event)

	hide_handles_after_delay()
	_update_door()


func close_door() -> void:
	if jammed_door or permanently_open:
		return
		
	if not is_open or is_moving:
		return

	is_moving = true
	hide_timer_version += 1 # cancel pending handle hide

	left_handle.show()
	right_handle.show()

	await animate_doors(false)
	await animate_handles(false)

	is_open = false
	is_moving = false
	_update_door() # player came back mid-close? reopen now


func animate_handles(push: bool) -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	var left_target := left_handle_original_position
	var right_target := right_handle_original_position

	if push:
		left_target.y -= handle_push_distance
		right_target.y += handle_push_distance

	tween.tween_property(
		left_handle,
		"position",
		left_target,
		handle_duration
	)

	tween.tween_property(
		right_handle,
		"position",
		right_target,
		handle_duration
	)

	await tween.finished


func animate_doors(isopen: bool) -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	var left_target := left_closed_position
	var right_target := right_closed_position

	if isopen:
		left_target += Vector3.LEFT * slide_distance
		right_target += Vector3.RIGHT * slide_distance

	tween.tween_property(
		left_door,
		"position",
		left_target,
		slide_duration
	)

	tween.tween_property(
		right_door,
		"position",
		right_target,
		slide_duration
	)

	await tween.finished


func hide_handles_after_delay() -> void:
	hide_timer_version += 1
	var current_version := hide_timer_version

	await get_tree().create_timer(handle_hide_delay).timeout

	if current_version != hide_timer_version:
		return

	if is_open and not is_moving:
		left_handle.hide()
		right_handle.hide()


func unlock_door() -> void:
	locked = false
	toggle_handle_light(!locked, locked)

	left_handle.get_node("Cylinder").set_instance_shader_parameter("activated", 1.0)
	right_handle.get_node("Cylinder").set_instance_shader_parameter("activated", 1.0)

func _update_jammed_position() -> void:
	if not jammed_door or permanently_open or is_moving:
		return

	if not _validate_door_references():
		return

	left_door.position = (
		left_closed_position
		+ Vector3.LEFT * slide_distance * jammed_open_amount
	)

	right_door.position = (
		right_closed_position
		+ Vector3.RIGHT * slide_distance * jammed_open_amount
	)

func toggle_handle_light(on: bool, off: bool) -> void:
	for light in handle_light_on:
		light.visible = on
	for light in handle_light_off:
		light.visible = off

func _on_area_3d_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	want_open = true
	_update_door()

func _on_area_3d_body_exited(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	want_open = false
	_update_door()

func _update_door() -> void:
	if jammed_door or permanently_open:
		return

	if locked or is_moving or first_time:
		return

	want_open = _player_in_area()

	if want_open and not is_open:
		open_door()
	elif not want_open and is_open:
		close_door()
func _player_in_area() -> bool:
	if trigger_area == null:
		return want_open  # fallback to old behaviour
	for body in trigger_area.get_overlapping_bodies():
		if body.is_in_group("player"):
			return true
	return false

func _validate_door_references() -> bool:
	var missing: Array[String] = []

	if not is_instance_valid(left_door):
		missing.append("left_door")

	if not is_instance_valid(right_door):
		missing.append("right_door")

	if not is_instance_valid(left_handle):
		missing.append("left_handle")

	if not is_instance_valid(right_handle):
		missing.append("right_handle")

	if not missing.is_empty():
		push_error(
			"[DOOR] Missing references on: ",
			get_path(),
			" | Missing: ",
			", ".join(missing)
		)

		can_interact = false
		return false

	return true

#endregion

#region Cover Functions


func ready_cover() -> void:
	if not is_instance_valid(keypad):
		push_error("Tutorial cover: Keypad reference is missing!")
		return

	# The child cover can become ready before the keypad parent.
	# Read the saved completion flag rather than keypad.fixed.
	var solved := SaveManager.tutorial_puzzle_completed
	var unlocked := QuestManager.has_event("tutorial_cover_unlocked")

	is_interacting = false
	keypad.can_interact = false

	if solved:
		# Solved keypad: closed, unlocked and no longer interactable.
		pivot_left.rotation.z = closed_left_rotation
		pivot_right.rotation.z = closed_right_rotation
		cover_body.collision_layer = original_collision_layer
		cover_body.collision_mask = original_collision_mask
		locked = false
		open = false
		can_interact = false
	elif unlocked:
		# Key used, but the code is not yet solved.
		pivot_left.rotation.z = deg_to_rad(160.0)
		pivot_right.rotation.z = deg_to_rad(-160.0)
		cover_body.collision_layer = 0
		cover_body.collision_mask = 0
		locked = false
		open = true
		can_interact = false
		keypad.can_interact = true
	else:
		# New or not yet unlocked tutorial.
		pivot_left.rotation.z = closed_left_rotation
		pivot_right.rotation.z = closed_right_rotation
		cover_body.collision_layer = original_collision_layer
		cover_body.collision_mask = original_collision_mask
		locked = true
		open = false
		can_interact = true

	# The room key stays visible and physical until the player picks it up.
	if solved or unlocked:
		_restore_used_key.call_deferred()


func _key_marker_transform(marker: Marker3D) -> Transform3D:
	var result := marker.global_transform
	result.basis = result.basis.orthonormalized().scaled_local(cinematic_key_scale)
	return result


func _restore_used_key() -> void:
	if not is_instance_valid(key) or not is_instance_valid(key_hanger_target):
		push_warning("Tutorial cover: Assign the actual room key and hanger marker.")
		return
	cinematic_key_scale = key.global_transform.basis.get_scale()
	# Disable the pickup component even when it is on a child node.
	var root_node: Node = key
	if root_node is HoldableInteractableComponent:
		root_node.lock_for_cinematic()
	for child in key.find_children("*", "", true, false):
		if child is HoldableInteractableComponent:
			child.lock_for_cinematic()
	key.freeze = true
	key.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	key.linear_velocity = Vector3.ZERO
	key.angular_velocity = Vector3.ZERO
	key.collision_layer = 0
	key.collision_mask = 0
	var animation_parent := key_hanger_target.get_parent() as Node3D
	if is_instance_valid(animation_parent) and key.get_parent() != animation_parent:
		key.reparent(animation_parent, true)
	key.global_transform = _key_marker_transform(key_hanger_target)
	key.show()
	key.reset_physics_interpolation()


func open_cover() -> void:
	print("[COVER] Interaction received")
	print("[COVER] Locked: ", locked)
	print("[COVER] Open: ", open)
	print("[COVER] Is interacting: ", is_interacting)
	print("[COVER] Held item ID: ", player.get_held_item_id())
	print("[COVER] Current held item: ", player.current_held_item)

	if not can_interact or is_interacting or open:
		return
	if keypad and keypad.fixed:
		return


	if locked and player.get_held_item_id() != "tutorial_key":
		QuestManager.record_event("tutorial_keypad_locked")

		Notification.say(
			"It's locked... Maybe I can find a key somewhere."
		)

		random_sound_selector()
		return
	
	if not key_start or not key_insert \
	or not key_turn or not key_hanger_target:
		push_error("Key cinematic references are missing!")
		return

	var held := player.current_held_item as HoldableInteractableComponent
	if not is_instance_valid(held) or held.item_data == null or held.item_data.item_id != "tutorial_key":
		return
	var animation_parent := key_start.get_parent() as Node3D
	if not is_instance_valid(animation_parent):
		push_error("Key cinematic: Marker parent must be Node3D.")
		return
	var actual_key := held.take_for_cinematic(animation_parent)
	if not is_instance_valid(actual_key):
		push_error("Key cinematic: Held key must reference a RigidBody3D.")
		return
	key = actual_key
	cinematic_key_scale = key.global_transform.basis.get_scale()

	is_interacting = true
	can_interact = false
	keypad.can_interact = false
	player.disable_controls()

	# 1. Show key in front of keypad
	key.global_transform = _key_marker_transform(key_start)
	key.reset_physics_interpolation()
	key.show()
	play_tertiary_se()

	await get_tree().create_timer(0.25).timeout

	# 2. Insert key
	await move_key_to(key_insert, 0.8)

	await get_tree().create_timer(0.2).timeout

	# 3. Turn key
	play_secondary_se()
	await move_key_to(key_turn, 0.5)

	await get_tree().create_timer(0.25).timeout

	# 4. Open cover
	play_primary_se()
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		pivot_left,
		"rotation:z",
		deg_to_rad(160.0),
		cover_fade_duration
	)

	tween.tween_property(
		pivot_right,
		"rotation:z",
		deg_to_rad(-160.0),
		cover_fade_duration
	)

	await tween.finished

	cover_body.set_deferred("collision_layer", 0)
	cover_body.set_deferred("collision_mask", 0)

	# Successfully using the key unlocks the Tutorial Quest.
	QuestManager.record_event("tutorial_key_used")

	# The cover is now unlocked.
	QuestManager.record_event("tutorial_cover_unlocked")

	# 5. Fly key to hanger
	await fly_key_to_hanger()

	# 6. Leave key hanging
	key.global_transform = _key_marker_transform(key_hanger_target)

	# 7. Restore gameplay
	locked = false
	open = true
	is_interacting = false
	can_interact = false
	keypad.can_interact = not keypad.fixed
	player.enable_controls()
	SaveManager.save_game()
	
	



func close_cover() -> void:
	if is_interacting:
		return

	is_interacting = true
	can_interact = false
	keypad.can_interact = false

	await tween_cover()

	cover_body.set_deferred(
		"collision_layer", original_collision_layer
	)
	cover_body.set_deferred(
		"collision_mask", original_collision_mask
	)

	open = false
	locked = false
	is_interacting = false


func tween_cover():
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		pivot_left,
		"rotation:z",
		closed_left_rotation,
		cover_fade_duration
	)

	tween.tween_property(
		pivot_right,
		"rotation:z",
		closed_right_rotation,
		cover_fade_duration
	)

	await tween.finished

func whiplash() -> void:
	print("Whiplash!")

	var original_rotation := player_camera.rotation.x

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)

	# Quickly look down
	tween.tween_property(
		player_camera,
		"rotation:x",
		original_rotation + deg_to_rad(10.0),
		0.15
	)

	# Return to the original rotation
	tween.tween_property(
		player_camera,
		"rotation:x",
		original_rotation,
		0.4
	)

	await tween.finished


func move_key_to(target: Marker3D, duration: float) -> void:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		key,
		"global_transform",
		_key_marker_transform(target),
		duration
	)

	await tween.finished


func _update_key_flight(
	progress: float,
	start: Transform3D,
	target: Transform3D
) -> void:
	var position := start.origin.lerp(
		target.origin, progress
	)

	# Parabolic arc, highest at the midpoint
	position += Vector3.UP * (
		4.0 * key_arc_height * progress * (1.0 - progress)
	)

	var rotation := start.basis.orthonormalized().slerp(
		target.basis.orthonormalized(), progress
	).scaled_local(cinematic_key_scale)

	key.global_transform = Transform3D(rotation, position)


func fly_key_to_hanger() -> void:
	var start := key.global_transform
	var target := _key_marker_transform(key_hanger_target)

	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_method(
		Callable(self, "_update_key_flight").bind(start, target),
		0.0,
		1.0,
		1.2
	)

	await tween.finished

#endregion

#region Case Functions


func ready_case() -> void:
	if SaveManager.is_multitool_part_complete("open_multitool"):
		locked = false
		if SaveManager.is_multitool_part_complete("pickup_multitool"):
			can_interact = false
	if lid:
		case_lid_closed_rotation = lid.rotation


func open_lid() -> void:
	if is_open or is_moving:
		return

	record_quest_event()

	# Require the Multitool Case Key.
	if player.get_held_item_id() != "multitool_key":
		Notification.say(
			"Hmm it's locked... Maybe there is a key lying around somewhere.",
			"PLAYER",
			3.0
		)

		random_sound_selector()
		return

	# Require the Multitool Case Key.
	if not player.get_held_item_id() == "multitool_key":
		Notification.say("Hmm it's locked... Maybe there is a key lying around somewhere.", "PLAYER", 3.0)
		random_sound_selector()
		return
	
	player.delete_held_item()
	if lid == null or case_key_scene == null \
	or case_key_start == null \
	or case_key_insert == null \
	or case_key_turn == null:
		push_error("Multitool case: Missing animation references.")
		return
	
	is_moving = true
	can_interact = false
	locked = false

	# Create a visual version of the inventory key.
	var animated_key := case_key_scene.instantiate() as Node3D
	if animated_key == null:
		push_error("Multitool case: Key scene root must be Node3D.")
		is_moving = false
		can_interact = true
		return

	add_child(animated_key)
	animated_key.global_transform = case_key_start.global_transform

	# Disable collision on the animated key.
	for node in animated_key.find_children(
		"*", "CollisionObject3D", true, false
	):
		var collider := node as CollisionObject3D
		collider.collision_layer = 0
		collider.collision_mask = 0

	# Insert the key into the lock.
	var insert_tween := create_tween()
	insert_tween.set_trans(Tween.TRANS_SINE)
	insert_tween.set_ease(Tween.EASE_IN_OUT)
	insert_tween.tween_property(
		animated_key,
		"global_transform",
		case_key_insert.global_transform,
		0.8
	)
	await insert_tween.finished

	# Turn the key.
	var turn_tween := create_tween()
	turn_tween.set_trans(Tween.TRANS_SINE)
	turn_tween.set_ease(Tween.EASE_IN_OUT)
	turn_tween.tween_property(
		animated_key,
		"global_transform",
		case_key_turn.global_transform,
		0.5
	)
	play_secondary_se()
	await turn_tween.finished

	# Open Cylinder_006 using its hinge.
	var target_rotation := case_lid_closed_rotation
	target_rotation[lid_axis] += deg_to_rad(lid_open_angle)

	var lid_tween := create_tween()
	lid_tween.set_trans(Tween.TRANS_SINE)
	lid_tween.set_ease(Tween.EASE_IN_OUT)
	lid_tween.tween_property(
		lid,
		"rotation",
		target_rotation,
		lid_open_duration
	)
	play_tertiary_se()
	await lid_tween.finished
	SaveManager.complete_multitool_part("open_multitool")
	# Remove the temporary key animation.
	animated_key.queue_free()

	is_open = true
	open = true
	is_moving = false
	can_interact = false

	print("Multitool case opened!")

	# Allow the interaction raycast to reach the Multitool.
	var interaction_ray := get_tree().get_first_node_in_group(
		"player_interaction_ray"
	) as RayCast3D

	var case_body := get_node_or_null("StaticBody3D") as StaticBody3D

	if interaction_ray and case_body:
		interaction_ray.add_exception(case_body)
		interaction_ray.force_raycast_update()

func tween_lid() -> void:
	var target_rotation := case_lid_closed_rotation
	target_rotation[lid_axis] += deg_to_rad(lid_open_angle)

	var lid_tween := create_tween()
	lid_tween.set_trans(Tween.TRANS_SINE)
	lid_tween.set_ease(Tween.EASE_IN_OUT)
	lid_tween.tween_property(
		lid,
		"rotation",
		target_rotation,
		lid_open_duration
	)
	await lid_tween.finished
	
	is_open = true
	open = true
	is_moving = false
	can_interact = false
	
	var interaction_ray := get_tree().get_first_node_in_group(
		"player_interaction_ray"
	) as RayCast3D

	var case_body := get_node_or_null("StaticBody3D") as StaticBody3D

	if interaction_ray and case_body:
		interaction_ray.add_exception(case_body)
		interaction_ray.force_raycast_update()
#endregion

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
