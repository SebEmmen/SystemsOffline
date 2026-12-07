extends Node3D

@export_group("Destination")
@export var goes_to_engine_room: bool = false

@export_group("References")
@export var forcefield: MeshInstance3D
@export var detection_area: Area3D

@export_group("Requirements")
@export var require_gravity_flip: bool = true

var _transitioning := false


func _ready() -> void:
	if detection_area == null:
		detection_area = get_node_or_null("Area3D") as Area3D

	if detection_area == null:
		push_error("[Forcefield] No detection area assigned!")
		return

	detection_area.monitoring = true


func _physics_process(_delta: float) -> void:
	if _transitioning or SaveManager.is_changing_room:
		return

	if not is_instance_valid(detection_area):
		return

	for body in detection_area.get_overlapping_bodies():
		if body.is_in_group("player"):
			_try_transition(body)


func _on_area_3d_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		print("[Forcefield] Player detected")
		print("[Forcefield] Inverted: ", body.get("gravity_invert"))
		print("[Forcefield] Flipping: ", body.get("gravity_flipping"))

		_try_transition(body)


func _try_transition(body: Node3D) -> void:
	if _transitioning or SaveManager.is_changing_room:
		return

	if not SaveManager.is_multitool_part_complete(
		"gravity_upgrade"
	):
		return

	if require_gravity_flip:
		if not body.get("gravity_flipping"):
			return

	if goes_to_engine_room:
		if not body.get("gravity_invert"):
			return

	_transitioning = true

	var destination: SaveManager.Spawn

	if goes_to_engine_room:
		destination = SaveManager.Spawn.ROOM2_ENGINE
		print("[Forcefield] Travelling to engine room")
	else:
		destination = SaveManager.Spawn.ROOM1_GRAVITY_PAD
		print("[Forcefield] Returning to tutorial room")

	body.disable_controls()
	body.velocity = Vector3.ZERO

	SaveManager.call_deferred(
		"change_room",
		destination,
		false
	)
	
