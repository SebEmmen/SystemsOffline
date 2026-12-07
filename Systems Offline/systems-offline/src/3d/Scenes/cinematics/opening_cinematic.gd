extends Node

@export_group("References")
@export var player: CharacterBody3D
@export var forcefield: MeshInstance3D
@export var fallen_crate: Node3D

@export_group("Camera")
@export var turn_duration: float = 1.5
@export var turn_angle: float = 180.0

@export_group("Debug")
@export var debug_enabled: bool = true

@export var forcefield_hum: AudioStreamPlayer3D
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var starting_rotation: float
var camera_tween: Tween
var cinematic_active: bool = false
var forcefield_tween: Tween
var forcefield_material: ShaderMaterial

func _ready() -> void:
	var should_play_intro: bool = SaveManager.play_opening_cinematic
	setup_forcefield()
	if should_play_intro:
		set_forcefield_parameters(0.0, 0.0)
	else:
		_restore_cinematic_state()
	await get_tree().process_frame
	if should_play_intro:
		var spawn: Dictionary = SaveManager.SPAWNS[SaveManager.Spawn.ROOM1_TUT]
		player.global_position = spawn["position"]
		player.velocity = Vector3.ZERO
		player.set_spawn_rotation(float(spawn["yaw"]), float(spawn["pitch"]))
		SaveManager.play_opening_cinematic = false
		start_cinematic()
	else:
		_restore_cinematic_state()

func _restore_cinematic_state() -> void:
	if QuestManager.has_event("opening_cinematic_completed"):
		set_forcefield_parameters(1.0, 1.0)
		start_forcefield_hum()
	else:
		set_forcefield_parameters(0.0, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not debug_enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		start_cinematic()

func start_cinematic() -> void:
	if cinematic_active or not is_instance_valid(player):
		return
	cinematic_active = true
	if forcefield_tween and forcefield_tween.is_valid():
		forcefield_tween.kill()
	set_forcefield_parameters(0.0, 0.0)
	if forcefield_hum:
		forcefield_hum.stop()
	starting_rotation = player.rotation.y
	player.disable_controls()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	animation_player.play("Opening")

func look_behind() -> void:
	rotate_player(starting_rotation + PI, true)

func look_forward() -> void:
	rotate_player(starting_rotation - deg_to_rad(30.0), false)
	drop_crate()

func look_straight_ahead() -> void:
	rotate_player(starting_rotation, true)

func drop_crate() -> void:
	if not is_instance_valid(fallen_crate):
		push_warning("OpeningCinematic: Fallen crate not assigned!")
		return
	fallen_crate.release_crate()

func rotate_player(target_rotation: float, left: bool) -> void:
	if camera_tween and camera_tween.is_valid():
		camera_tween.kill()
	camera_tween = create_tween()
	camera_tween.set_trans(Tween.TRANS_EXPO)
	camera_tween.set_ease(Tween.EASE_IN_OUT)
	var current_rotation: float = player.rotation.y
	var angle_difference := wrapf(target_rotation - current_rotation, -PI, PI)
	if left:
		if angle_difference < 0.0:
			angle_difference += TAU
	else:
		if angle_difference > 0.0:
			angle_difference -= TAU
	camera_tween.tween_property(player, "rotation:y", current_rotation + angle_difference, turn_duration)

func finish_cinematic() -> void:
	if camera_tween and camera_tween.is_valid():
		camera_tween.kill()
	if forcefield_tween and forcefield_tween.is_valid():
		forcefield_tween.kill()
	var head: Node3D = player.get_node("Head")
	player.set_spawn_rotation(rad_to_deg(starting_rotation), head.rotation_degrees.x)
	set_forcefield_parameters(1.0, 1.0)
	start_forcefield_hum()
	cinematic_active = false
	SaveManager.play_opening_cinematic = false
	player.enable_controls()
	QuestManager.record_event("opening_cinematic_completed")
	SaveManager.save_game()

func start_forcefield_hum() -> void:
	if not is_instance_valid(forcefield_hum):
		push_warning("ForcefieldHum is not assigned!")
		return
	if not forcefield_hum.playing:
		forcefield_hum.play()

func setup_forcefield() -> void:
	if not is_instance_valid(forcefield):
		push_warning("Forcefield not assigned!")
		return
	var material := forcefield.get_active_material(0) as ShaderMaterial
	if material == null:
		push_warning("Forcefield shader material not assigned!")
		return
	forcefield_material = material.duplicate() as ShaderMaterial
	forcefield.set_surface_override_material(0, forcefield_material)

func set_forcefield_activation(progress: float, flicker: float) -> void:
	set_forcefield_parameters(progress, flicker)

func set_forcefield_parameters(progress: float, flicker: float) -> void:
	if forcefield_material == null:
		return
	forcefield_material.set_shader_parameter("activation", 1.0)
	forcefield_material.set_shader_parameter("activation_progress", progress)
	forcefield_material.set_shader_parameter("activation_flicker", flicker)

func activate_forcefield() -> void:
	start_forcefield_hum()
	if forcefield_material == null:
		return
	if forcefield_tween and forcefield_tween.is_valid():
		forcefield_tween.kill()
	forcefield_tween = create_tween()
	var tween := forcefield_tween
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(
		func(value: float): set_forcefield_parameters(0.02, value),
		0.0, 1.0, 0.12
	)
	tween.tween_method(
		func(value: float): set_forcefield_parameters(0.02, value),
		1.0, 0.0, 0.08
	)
	tween.tween_method(
		func(value: float): set_forcefield_parameters(0.02, value),
		0.0, 1.0, 0.12
	)
	tween.tween_method(
		func(value: float): set_forcefield_parameters(value, 1.0),
		0.02, 1.0, 0.65
	)
