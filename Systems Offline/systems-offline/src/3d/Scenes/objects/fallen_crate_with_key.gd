extends Node3D

@export_group("Crate Physics")
@export var crate_body: RigidBody3D
@export var crate_lid: RigidBody3D

@export_group("Tutorial Key")
@export var tutorial_key: RigidBody3D
@export var fallen_key_marker: Marker3D

@export_group("Debug")
@export var debug_enabled: bool = true

@export_group("Sound")
@export var impact_delay: float = 1.0

@onready var impact_sound: AudioStreamPlayer3D = \
	$CrateBody/ImpactSound

var _released: bool = false


func _ready() -> void:
	add_to_group("opening_cinematic_crate")

	crate_body.freeze = true
	crate_lid.freeze = true

	restore_crate_state(
		SaveManager.opening_crate_state
	)


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not debug_enabled:
		return

	if event is InputEventKey \
	and event.pressed \
	and not event.echo \
	and event.keycode == KEY_G:
		release_crate()


# --------------------------------------------------
# RELEASE CRATE
# --------------------------------------------------

func release_crate() -> void:
	if _released:
		return

	_released = true

	crate_body.freeze = false
	crate_lid.freeze = false

	crate_body.sleeping = false
	crate_lid.sleeping = false

	crate_body.apply_central_impulse(
		Vector3(-35.0, 0.0, 0.0)
	)

	crate_lid.apply_central_impulse(
		Vector3(-5.1, 0.0, 0.0)
	)

	await get_tree().create_timer(impact_delay).timeout

	if is_instance_valid(impact_sound):
		impact_sound.play()


# --------------------------------------------------
# SAVE STATE
# --------------------------------------------------

func get_crate_state() -> Dictionary:
	var state: Dictionary = {
		"released": _released,
		"body": _serialize_body(crate_body),
		"lid": _serialize_body(crate_lid)
	}

	# Save the tutorial key after the crate has fallen.
	if _released and is_instance_valid(tutorial_key):
		state["key"] = _serialize_body(tutorial_key)

	return state


func _serialize_body(body: RigidBody3D) -> Dictionary:
	var pos := body.global_position
	var rot := body.global_rotation

	return {
		"position": [pos.x, pos.y, pos.z],
		"rotation": [rot.x, rot.y, rot.z]
	}


# --------------------------------------------------
# RESTORE STATE
# --------------------------------------------------

func restore_crate_state(data: Dictionary) -> void:
	if not data.has("body") or not data.has("lid"):
		return

	_released = data.get("released", false)

	_restore_body(crate_body, data["body"])
	_restore_body(crate_lid, data["lid"])

	if _released:
		_restore_key_state(data)


func _restore_key_state(data: Dictionary) -> void:
	if not is_instance_valid(tutorial_key):
		return

	# Restore the key from a newer save file.
	if data.has("key"):
		_restore_body(tutorial_key, data["key"])

		print("[Crate] Restored tutorial key position")
		return

	# Compatibility with older save files.
	if is_instance_valid(fallen_key_marker):
		tutorial_key.freeze = true
		tutorial_key.linear_velocity = Vector3.ZERO
		tutorial_key.angular_velocity = Vector3.ZERO

		tutorial_key.global_position = \
			fallen_key_marker.global_position

		tutorial_key.global_rotation = \
			fallen_key_marker.global_rotation

		tutorial_key.reset_physics_interpolation()

		print("[Crate] Restored key using fallback marker")

	else:
		push_warning(
			"[Crate] No saved key state or fallback marker!"
		)


func _restore_body(
	body: RigidBody3D,
	data: Dictionary
) -> void:
	if not is_instance_valid(body):
		return

	var pos: Array = data.get("position", [])
	var rot: Array = data.get("rotation", [])

	if pos.size() != 3 or rot.size() != 3:
		return

	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO

	body.global_position = Vector3(
		pos[0], pos[1], pos[2]
	)

	body.global_rotation = Vector3(
		rot[0], rot[1], rot[2]
	)

	body.reset_physics_interpolation()
