# ProtoController v1.0 by Brackeys
# CC0 License
# Intended for rapid prototyping of first-person games.
# Happy prototyping!

extends CharacterBody3D

@export var camera: Camera3D
@export var arm: Node3D
var arm_show := false 
@export var ray: RayCast3D
@export var can_move: bool = true
@export var has_gravity: bool = true
@export var can_sprint: bool = true
@export var can_shrink: bool = false
@export var is_shrunk: bool = false
@export var can_gravity_invert: bool = true
@export var gravity_invert: bool = false
@export var has_strength: bool = false
var base_fov: float = 75.0
const SHRUNK_FOV_OFFSET := 35.0  # was 110 - 75

@export_group("Debug")
@export var debug_fuel_puzzle_id: String = "fuel_adding_puzzle"
@export var debug_fuel_puzzle: Node
@export var debug_auto_save: bool = true

#region Held Items
@export_group("Held Items")
@export var hand_marker: Marker3D
@export var input_drop: String = "drop"

@export var message_roll_holder: MessageRollHolder

var current_held_item: HoldableInteractableComponent = null
#endregion

#region Speeds
@export_group("Speeds")

@export var look_speed: float = 0.002
@export var base_speed: float = 5.0
@export var sprint_speed: float = 7.0


@export_group("Sprint Camera Effects")
@export var sprint_fov_bonus: float = 7.0
@export var sprint_fov_speed: float = 6.0

@export var head_bob_frequency: float = 12.0
@export var head_bob_amplitude: float = 0.025

@export var camera_tilt_degrees: float = 2.0
@export var camera_tilt_speed: float = 7.0

var head_bob_time: float = 0.0
var camera_base_position: Vector3
var camera_base_rotation_z: float = 0.0

#endregion
#region Input Actions
@export_group("Input Actions")

@export var input_left: String = "move_left"
@export var input_right: String = "move_right"
@export var input_forward: String = "move_forward"
@export var input_back: String = "move_back"
@export var input_sprint: String = "sprint"
#endregion

#region Sound Effects Variables
@export_group("Sound Effects")
var primary_audio_player: AudioStreamPlayer3D

@export var primary_se: AudioStream
#endregion

#region Save System

func get_save_data() -> Dictionary:
	return {
		"position": [
			global_position.x,
			global_position.y,
			global_position.z
		],

		"rotation": [
			rotation.x,
			rotation.y,
			rotation.z
		],

		"head_rotation": [
			head.rotation.x,
			head.rotation.y,
			head.rotation.z
		],

		"is_shrunk": is_shrunk,
		"gravity_invert": gravity_invert,
		"look_yaw": look_rotation.y
	}


func load_save_data(data: Dictionary) -> void:

	# Restore position
	var pos = data.get("position", [0, 0, 0])
	global_position = Vector3(pos[0], pos[1], pos[2])

	# Restore player rotation
	var rot = data.get("rotation", [0, 0, 0])
	rotation = Vector3(rot[0], rot[1], rot[2])

	# Restore head rotation
	var head_rot = data.get("head_rotation", [0, 0, 0])
	head.rotation = Vector3(head_rot[0], head_rot[1], head_rot[2])

	# Synchronize mouse movement
	look_rotation.y = rotation.y
	look_rotation.x = head.rotation.x

	# Restore shrinking
	is_shrunk = data.get("is_shrunk", false)

	if is_shrunk:
		scale = Vector3.ONE * 0.1
		camera.fov = base_fov + SHRUNK_FOV_OFFSET
		ray.scale = Vector3.ONE * 0.2
	else:
		scale = Vector3.ONE
		camera.fov = base_fov
		ray.scale = Vector3.ONE * 2.0

	# Restore gravity and orientation.
	if gravity_rotation_tween and gravity_rotation_tween.is_valid():
		gravity_rotation_tween.kill()
	gravity_invert = data.get("gravity_invert", false)
	up_direction = Vector3.DOWN if gravity_invert else Vector3.UP
	gravity_roll = PI if gravity_invert else 0.0
	if data.has("look_yaw"):
		look_rotation.y = float(data["look_yaw"])
	else:
		var saved_forward := -transform.basis.z.normalized()
		look_rotation.y = atan2(-saved_forward.x, -saved_forward.z)
	gravity_rotation_finished = true
	_update_player_orientation()
	reset_physics_interpolation()

	velocity = Vector3.ZERO
	gravity_flipping = false
	left_surface = false
	controls_enabled = true
	restore_multitool_abilities()

#endregion
#region Step
@export_group("Step Height")
@export var MAX_STEP_HEIGHT = 0.5 # Raycasts length should match this. StairsAhead one should be slightly longer.
var _snapped_to_stairs_last_frame := false
var _last_frame_was_on_floor = -INF
#endregion


var mouse_captured: bool = false
var look_rotation: Vector2
var move_speed: float = 0.0
@export_group("Gravity Animation")
@export var gravity_flip_duration: float = 0.8
@export var gravity_launch_speed: float = 2.0
var gravity_roll: float = 0.0
var gravity_rotation_tween: Tween
var gravity_rotation_finished := true
var gravity_flipping := false
var left_surface := false
var current_move_dir := Vector3.ZERO

var controls_enabled := true

@onready var head: Node3D = $Head
@onready var collider: CollisionShape3D = $Collider
@export_group("HUD")
@export var my_crosshairs: Array[Control]
@export var my_HUD_labels: Array[Label]


func _ready() -> void:
	_setup_audio_players()
	check_input_mappings()
	arm.visible = arm_show
	look_rotation.y = rotation.y
	look_rotation.x = head.rotation.x
	
	if owner != null and owner.scene_file_path == SaveManager.START_SCENE:
		var spawn: Dictionary = SaveManager.SPAWNS[SaveManager.Spawn.ROOM1_TUT]

		global_position = spawn["position"]

		set_spawn_rotation(
			float(spawn["yaw"]),
			float(spawn["pitch"])
		)
		

	
	gravity_roll = PI if gravity_invert else 0.0
	up_direction = Vector3.DOWN if gravity_invert else Vector3.UP
	_update_player_orientation()

	camera_base_position = camera.position
	camera_base_rotation_z = camera.rotation.z

	capture_mouse()

	if not SaveManager.multitool_part_completed.is_connected(_on_multitool_part_completed):
		SaveManager.multitool_part_completed.connect(_on_multitool_part_completed)
	restore_multitool_abilities()

func restore_multitool_abilities() -> void:
	var owns_multitool := SaveManager.is_multitool_part_complete("pickup_multitool")
	can_gravity_invert = owns_multitool and SaveManager.is_multitool_part_complete("gravity_upgrade")
	can_shrink = owns_multitool and SaveManager.is_multitool_part_complete("shrink_upgrade")
	has_strength = owns_multitool and SaveManager.is_multitool_part_complete("strength_upgrade")
	print("[PLAYER] Multitool: ", owns_multitool, " | Gravity: ", can_gravity_invert, " | Shrink: ", can_shrink, " | Strength: ", has_strength)
	print("[PLAYER] Controls enabled: ", controls_enabled)


func _on_multitool_part_completed(_id: String) -> void:
	restore_multitool_abilities()


func set_base_fov(value: float) -> void:
	base_fov = value
	camera.fov = base_fov + (SHRUNK_FOV_OFFSET if is_shrunk else 0.0)
# Dynamically instantiates AudioStreamPlayer3D nodes for assigned streams
func _setup_audio_players() -> void:
	if primary_se:
		primary_audio_player = AudioStreamPlayer3D.new()
		primary_audio_player.stream = primary_se
		add_child(primary_audio_player)

#region Audio Helper Functions
func play_primary_se() -> void:
	if primary_audio_player:
		primary_audio_player.play()
#endregion

func _input(event: InputEvent) -> void:
	# Diagnostic only: do not consume equipment or gravity inputs.
	if not event.is_echo():
		if event.is_action_pressed("equip_multitool") or event.is_action_pressed("gravity_invert"):
			print("[PLAYER INPUT] Ownership: ", SaveManager.is_multitool_part_complete("pickup_multitool"), " | Controls: ", controls_enabled, " | Gravity unlocked: ", can_gravity_invert)
			print("[PLAYER INPUT] Camera current: ", is_instance_valid(camera) and camera.current, " | On floor: ", is_on_floor(), " | Gravity flipping: ", gravity_flipping)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_9:
		if debug_fuel_puzzle_id != "" and not SaveManager.is_puzzle_completed(debug_fuel_puzzle_id):
			SaveManager.complete_puzzle(debug_fuel_puzzle_id)
			if debug_auto_save:
				SaveManager.save_game()
			print("[DEBUG] Completed fuel puzzle: ", debug_fuel_puzzle_id)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return

	# Capture mouse when clicking inside the game.
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			capture_mouse()

	# Look around.
	if mouse_captured and event is InputEventMouseMotion:
		rotate_look(event.relative)

	if event.is_action_pressed(input_drop) and not event.is_echo():

		# Gravity takes priority if both actions share a key.
		if event.is_action_pressed("gravity_invert"):
			return

		# Return held flask.
		var holder := get_node_or_null("FlaskHolder") as FlaskHolder

		if holder and holder.has_flask():
			if not holder.is_drinking:
				holder.return_held_flask()

			get_viewport().set_input_as_handled()
			return

		# Discard held message roll.
		if is_holding_message_roll():
			message_roll_holder.discard_roll()

			get_viewport().set_input_as_handled()
			return

		# Drop regular held object.
		if is_instance_valid(current_held_item):
			current_held_item.drop_item()
			current_held_item = null

			get_viewport().set_input_as_handled()


func get_held_item_id() -> String:
	if current_held_item == null:
		return ""
	return current_held_item.item_data.item_id

func delete_held_item() -> void:
	if is_instance_valid(current_held_item):
		current_held_item.queue_free()
	current_held_item = null

func is_holding_message_roll() -> bool:
	return (
		is_instance_valid(message_roll_holder)
		and message_roll_holder.is_holding_roll()
	)


func is_holding_any_item() -> bool:
	if is_instance_valid(current_held_item):
		return true

	var holder := get_node_or_null("FlaskHolder") as FlaskHolder

	if is_instance_valid(holder):
		if holder.has_flask():
			return true

	if is_holding_message_roll():
		return true

	return false

func _physics_process(delta: float) -> void:
	if is_on_floor(): _last_frame_was_on_floor = Engine.get_physics_frames()
	


	# Apply gravity using Godot's current definition of floor.
	if has_gravity and (not is_on_floor() or gravity_flipping):
		var gravity_vector := get_gravity()
		velocity += (-gravity_vector if gravity_invert else gravity_vector) * delta

	# Shrinking: retain the existing upgrade's is_shrunk state.
	if can_shrink and controls_enabled and Input.is_action_just_pressed("shrink"):
		if is_shrunk:
			scale = Vector3.ONE * 0.1
			camera.fov = base_fov + SHRUNK_FOV_OFFSET
			ray.scale = Vector3.ONE * 0.2
		else:
			scale = Vector3.ONE
			camera.fov = base_fov
			ray.scale = Vector3.ONE * 2.0

	# Gravity inversion.
	if Input.is_action_just_pressed("gravity_invert"):
		if can_gravity_invert and controls_enabled and not gravity_flipping:

			if not is_on_gravity_pad():
				Notification.show_message(
					"Stand on a gravity pad to invert gravity.",
					true
				)

			elif is_on_floor() and has_gravity:
				Notification.hide_message()
				
				if not SaveManager.has_played_dialogue("Using_Gravity"):
					SaveManager.mark_dialogue_played("Using_Gravity")
					Notification.dialogue_sequence(DialogueLines.Using_Gravity, DialogueLines.Using_Gravity_Audio, 2.0)
				start_gravity_flip()

	# Sprinting
	if can_sprint and controls_enabled and Input.is_action_pressed(input_sprint):
		move_speed = sprint_speed
	else:
		move_speed = base_speed


	# Movement
	if can_move and controls_enabled:

		var input_dir := Input.get_vector(
			input_left,
			input_right,
			input_forward,
			input_back
		)

		current_move_dir = (
			transform.basis *
			Vector3(input_dir.x, 0, input_dir.y)
		).normalized()


		if current_move_dir:
			velocity.x = current_move_dir.x * move_speed
			velocity.z = current_move_dir.z * move_speed
			
			if primary_audio_player and not primary_audio_player.playing:
				play_primary_se()

		else:
			velocity.x = move_toward(
				velocity.x,
				0,
				move_speed
			)

			velocity.z = move_toward(
				velocity.z,
				0,
				move_speed
			)

	else:
		velocity.x = 0
		velocity.z = 0
	if primary_audio_player:
		if primary_audio_player.playing and (velocity.x == 0 and velocity.z == 0):
			primary_audio_player.stop()

			
	if not gravity_flipping and not gravity_invert:
		_snap_up_stairs_check(delta)
	move_and_slide()
	if not gravity_flipping and not gravity_invert:
		_snap_down_to_stairs_check()

	update_sprint_camera(delta)

	# Floor means the destination surface under the new up_direction.
	# No need to observe a separate airborne frame (short gaps can skip it).
	if gravity_flipping:
		if not is_on_floor():
			left_surface = true
		if is_on_floor() and gravity_rotation_finished:
			gravity_flipping = false
			left_surface = false
			controls_enabled = true
			velocity = Vector3.ZERO
			print("[GRAVITY] Landed; controls restored")


func start_gravity_flip() -> void:
	gravity_invert = not gravity_invert
	up_direction = Vector3.DOWN if gravity_invert else Vector3.UP
	gravity_flipping = true
	gravity_rotation_finished = false
	left_surface = false
	controls_enabled = false
	_snapped_to_stairs_last_frame = false
	_last_frame_was_on_floor = -INF
	velocity = -up_direction * gravity_launch_speed

	var target_roll: float = PI if gravity_invert else 0.0
	if gravity_rotation_tween and gravity_rotation_tween.is_valid():
		gravity_rotation_tween.kill()
	gravity_rotation_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	gravity_rotation_tween.set_trans(Tween.TRANS_SINE)
	gravity_rotation_tween.set_ease(Tween.EASE_IN_OUT)
	gravity_rotation_tween.tween_method(_apply_gravity_roll, gravity_roll, target_roll, maxf(gravity_flip_duration, 0.01))
	await gravity_rotation_tween.finished
	_apply_gravity_roll(target_roll)
	gravity_rotation_finished = true


func _apply_gravity_roll(value: float) -> void:
	gravity_roll = value
	_update_player_orientation()


func _update_player_orientation() -> void:
	var current_scale := scale
	var yaw_basis := Basis(Vector3.UP, look_rotation.y)
	var roll_basis := Basis(Vector3.FORWARD, gravity_roll)
	transform.basis = (yaw_basis * roll_basis).scaled_local(current_scale)
	head.rotation = Vector3(look_rotation.x, 0.0, 0.0)


func rotate_look(rot_input: Vector2) -> void:
	look_rotation.x -= rot_input.y * look_speed
	look_rotation.x = clampf(look_rotation.x, deg_to_rad(-85), deg_to_rad(85))
	if gravity_invert:
		look_rotation.y += rot_input.x * look_speed
	else:
		look_rotation.y -= rot_input.x * look_speed
	_update_player_orientation()


func capture_mouse() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	mouse_captured = true


func release_mouse() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	mouse_captured = false
	
func toggle_mouse() -> void:
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func set_spawn_rotation(yaw: float, pitch: float = 0.0) -> void:
	look_rotation.y = deg_to_rad(yaw)
	look_rotation.x = deg_to_rad(clampf(pitch, -85.0, 85.0))

	_update_player_orientation()

	reset_physics_interpolation()

func disable_controls() -> void:
	controls_enabled = false
	if ray and ray.has_method("_hide_all_ui"):
		ray._hide_all_ui()
	else:
		for n in my_crosshairs:
			if n: n.hide()
		for m in my_HUD_labels:
			if m: m.hide()
	
	release_mouse()


func enable_controls() -> void:
	controls_enabled = true
	if ray and ray.has_method("_reset_ui"):
		ray._reset_ui()
	else:
		for n in my_crosshairs:
			if n: n.show()
		for m in my_HUD_labels:
			if m: m.show()

	capture_mouse()

func toggle_controls() -> void:
	controls_enabled = !controls_enabled
	toggle_mouse()

func hide_player() -> void:
	visible = false
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	collider.set_deferred("disabled", true)


func show_player() -> void:
	visible = true
	collider.set_deferred("disabled", false)
	set_physics_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)


func update_sprint_camera(delta: float) -> void:
	if not is_instance_valid(camera):
		return

	# Don't apply camera effects during gravity flips or inspections.
	if gravity_flipping or not controls_enabled:
		return

	var movement_input: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)

	var is_moving: bool = movement_input.length() > 0.1
	var is_sprinting: bool = Input.is_action_pressed("sprint") and is_moving

	# --------------------------------
	# FOV CHANGE
	# --------------------------------

	var target_fov: float = base_fov + (SHRUNK_FOV_OFFSET if is_shrunk else 0.0)

	if is_sprinting:
		target_fov += sprint_fov_bonus

	camera.fov = lerpf(
		camera.fov,
		target_fov,
		clampf(delta * sprint_fov_speed, 0.0, 1.0)
	)

	# --------------------------------
	# HEAD BOBBING
	# --------------------------------

	var target_position: Vector3 = camera_base_position

	if is_sprinting and is_on_floor():
		head_bob_time += delta * head_bob_frequency

		target_position.y += sin(head_bob_time) * head_bob_amplitude

	else:
		head_bob_time = 0.0

	camera.position = camera.position.lerp(
		target_position,
		clampf(delta * 10.0, 0.0, 1.0)
	)

	# --------------------------------
	# CAMERA TILT
	# --------------------------------

	var target_tilt: float = camera_base_rotation_z

	if is_sprinting:
		target_tilt += deg_to_rad(
			-movement_input.x * camera_tilt_degrees
		)

	camera.rotation.z = lerp_angle(
		camera.rotation.z,
		target_tilt,
		clampf(delta * camera_tilt_speed, 0.0, 1.0)
	)


func check_input_mappings() -> void:

	if can_move and not InputMap.has_action(input_left):
		push_error(
			"Movement disabled. No InputAction found for input_left: "
			+ input_left
		)
		can_move = false


	if can_move and not InputMap.has_action(input_right):
		push_error(
			"Movement disabled. No InputAction found for input_right: "
			+ input_right
		)
		can_move = false


	if can_move and not InputMap.has_action(input_forward):
		push_error(
			"Movement disabled. No InputAction found for input_forward: "
			+ input_forward
		)
		can_move = false


	if can_move and not InputMap.has_action(input_back):
		push_error(
			"Movement disabled. No InputAction found for input_back: "
			+ input_back
		)
		can_move = false


	if can_sprint and not InputMap.has_action(input_sprint):
		push_error(
			"Sprinting disabled. No InputAction found for input_sprint: "
			+ input_sprint
		)
		can_sprint = false

#region Gravity Pads

var gravity_pads: Array[Node3D] = []


func enter_gravity_pad(pad: Node3D) -> void:
	if not gravity_pads.has(pad):
		gravity_pads.append(pad)

	print("[PLAYER] Entered gravity pad")


func exit_gravity_pad(pad: Node3D) -> void:
	gravity_pads.erase(pad)

	print("[PLAYER] Left gravity pad")


func is_on_gravity_pad() -> bool:
	for pad in gravity_pads:
		if not is_instance_valid(pad):
			continue

		if pad.has_method("can_use_pad"):
			if pad.can_use_pad(self):
				return true

	return false

#endregion

#region step
func is_surface_too_steep(normal: Vector3) -> bool:
	return normal.angle_to(Vector3.UP) > self.floor_max_angle
	
func _run_body_test_motion(from : Transform3D, motion : Vector3, result = null) -> bool:
	if not result: result = PhysicsTestMotionResult3D.new()
	var params = PhysicsTestMotionParameters3D.new()
	params.from = from
	params.motion = motion
	return PhysicsServer3D.body_test_motion(self.get_rid(), params, result)
	
func _snap_down_to_stairs_check() -> void:
	var did_snap := false
	# Modified slightly from tutorial. I don't notice any visual difference but I think this is correct.
	# Since it is called after move_and_slide, _last_frame_was_on_floor should still be current frame number.
	# After move_and_slide off top of stairs, on floor should then be false. Update raycast incase it's not already.
	%StairsBelowRayCast3D.force_raycast_update()
	var floor_below : bool = %StairsBelowRayCast3D.is_colliding() and not is_surface_too_steep(%StairsBelowRayCast3D.get_collision_normal())
	var was_on_floor_last_frame = Engine.get_physics_frames() == _last_frame_was_on_floor
	if not is_on_floor() and velocity.y <= 0 and (was_on_floor_last_frame or _snapped_to_stairs_last_frame) and floor_below:
		var body_test_result = KinematicCollision3D.new()
		if self.test_move(self.global_transform, Vector3(0,-MAX_STEP_HEIGHT,0), body_test_result):
			#_save_camera_pos_for_smoothing()
			var translate_y = body_test_result.get_travel().y
			self.position.y += translate_y
			apply_floor_snap()
			did_snap = true
	_snapped_to_stairs_last_frame = did_snap
	
func _snap_up_stairs_check(delta) -> bool:
	if not is_on_floor() and not _snapped_to_stairs_last_frame: return false
	# Don't snap stairs if trying to jump, also no need to check for stairs ahead if not moving
	if self.velocity.y > 0 or (self.velocity * Vector3(1,0,1)).length() == 0: return false
	var expected_move_motion = self.velocity * Vector3(1,0,1) * delta
	var step_pos_with_clearance = self.global_transform.translated(expected_move_motion + Vector3(0, MAX_STEP_HEIGHT * 2, 0))
	# Run a body_test_motion slightly above the pos we expect to move to, towards the floor.
	#  We give some clearance above to ensure there's ample room for the player.
	#  If it hits a step <= MAX_STEP_HEIGHT, we can teleport the player on top of the step
	#  along with their intended motion forward.
	var down_check_result = KinematicCollision3D.new()
	if (self.test_move(step_pos_with_clearance, Vector3(0,-MAX_STEP_HEIGHT*2,0), down_check_result)
	and (down_check_result.get_collider().is_class("StaticBody3D") or down_check_result.get_collider().is_class("CSGShape3D"))):
		var step_height = ((step_pos_with_clearance.origin + down_check_result.get_travel()) - self.global_position).y
		# Note I put the step_height <= 0.01 in just because I noticed it prevented some physics glitchiness
		# 0.02 was found with trial and error. Too much and sometimes get stuck on a stair. Too little and can jitter if running into a ceiling.
		# The normal character controller (both jolt & default) seems to be able to handled steps up of 0.1 anyway
		if step_height > MAX_STEP_HEIGHT or step_height <= 0.01 or (down_check_result.get_position() - self.global_position).y > MAX_STEP_HEIGHT: return false
		%StairsAheadRayCast3D.global_position = down_check_result.get_position() + Vector3(0,MAX_STEP_HEIGHT,0) + expected_move_motion.normalized() * 0.1
		%StairsAheadRayCast3D.force_raycast_update()
		if %StairsAheadRayCast3D.is_colliding() and not is_surface_too_steep(%StairsAheadRayCast3D.get_collision_normal()):
			#_save_camera_pos_for_smoothing()
			self.global_position = step_pos_with_clearance.origin + down_check_result.get_travel()
			apply_floor_snap()
			_snapped_to_stairs_last_frame = true
			return true
	return false
	
#func _save_camera_pos_for_smoothing():
	#if _saved_camera_global_pos == null:
		#_saved_camera_global_pos = %CameraSmooth.global_position

#endregion



#func debug_collision_scales(node: Node = null) -> void:
	#if node == null:
		#node = get_tree().current_scene
#
	#if not is_instance_valid(node):
		#return
#
	#if node is StaticBody3D or node is CollisionShape3D:
		#var node_3d := node as Node3D
		#var s: Vector3 = node_3d.global_transform.basis.get_scale().abs()
#
		#var local_scale: Vector3 = node_3d.scale.abs()
#
		#var non_uniform_global: bool = not (
			#is_equal_approx(s.x, s.y)
			#and is_equal_approx(s.y, s.z)
		#)
#
		#var non_uniform_local: bool = not (
			#is_equal_approx(local_scale.x, local_scale.y)
			#and is_equal_approx(local_scale.y, local_scale.z)
		#)
#
		#if non_uniform_global or non_uniform_local:
			#print("\n================================")
			#print("[COLLISION SCALE] ", node.get_path())
			#print("Type: ", node.get_class())
			#print("Instance ID: ", node.get_instance_id())
			#print("Local scale: ", local_scale)
			#print("Global scale: ", s)
#
			#if node is CollisionShape3D:
				#var collision := node as CollisionShape3D
				#if collision.shape:
					#print("Shape type: ", collision.shape.get_class())
#
			#print("--------------------------------")
#
			#var parent: Node = node
#
			#while parent != null:
				#if parent is Node3D:
					#var parent_3d := parent as Node3D
#
					#print(
						#parent_3d.name,
						#" | Local: ", parent_3d.scale,
						#" | Global: ",
						#parent_3d.global_transform.basis.get_scale()
					#)
#
				#parent = parent.get_parent()
#
			#print("================================\n")
#
	#for child in node.get_children():
		#debug_collision_scales(child)
