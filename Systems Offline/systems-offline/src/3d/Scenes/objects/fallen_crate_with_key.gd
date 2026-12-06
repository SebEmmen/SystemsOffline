extends Node3D

@export_group("Crate Physics")
@export var crate_body: RigidBody3D
@export var crate_lid: RigidBody3D

@export_group("Debug")
@export var debug_enabled: bool = true

@export_group("Sound")
@export var impact_delay: float = 1.0
@onready var impact_sound: AudioStreamPlayer3D = $CrateBody/ImpactSound

var _released: bool = false

func _ready() -> void:
	add_to_group("opening_cinematic_crate")
	crate_body.freeze = true
	crate_lid.freeze = true
	restore_crate_state(SaveManager.opening_crate_state)

func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not debug_enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
		release_crate()

func release_crate() -> void:
	if _released:
		return
	_released = true
	crate_body.freeze = false
	crate_lid.freeze = false
	crate_body.sleeping = false
	crate_lid.sleeping = false
	crate_body.apply_central_impulse(Vector3(-35.0, 0.0, 0.0))
	crate_lid.apply_central_impulse(Vector3(-5.1, 0.0, 0.0))
	await get_tree().create_timer(impact_delay).timeout
	if is_instance_valid(impact_sound):
		impact_sound.play()

func get_crate_state() -> Dictionary:
	return {
		"released": _released,
		"body": _serialize_body(crate_body),
		"lid": _serialize_body(crate_lid)
	}

func _serialize_body(body: RigidBody3D) -> Dictionary:
	var pos := body.global_position
	var rot := body.global_rotation
	return {
		"position": [pos.x, pos.y, pos.z],
		"rotation": [rot.x, rot.y, rot.z]
	}

func restore_crate_state(data: Dictionary) -> void:
	# Ignore older single-transform saves.
	if not data.has("body") or not data.has("lid"):
		return
	_released = data.get("released", false)
	_restore_body(crate_body, data["body"])
	_restore_body(crate_lid, data["lid"])

func _restore_body(body: RigidBody3D, data: Dictionary) -> void:
	var pos: Array = data.get("position", [])
	var rot: Array = data.get("rotation", [])
	if pos.size() != 3 or rot.size() != 3:
		return
	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.global_position = Vector3(pos[0], pos[1], pos[2])
	body.global_rotation = Vector3(rot[0], rot[1], rot[2])
	body.reset_physics_interpolation()
