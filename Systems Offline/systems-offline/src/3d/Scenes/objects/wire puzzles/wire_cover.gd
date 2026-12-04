extends RigidBody3D

@export_group("Physics")
@export var push_force: float = 3.0
@export var upward_force: float = 1.0
@export var directional: String = "z"

@export_group("Quest Discovery")
@export var removal_quest_event: String = ""


func fall_off() -> void:
	freeze = false

	var direction := Vector3.ZERO

	match directional:
		"z":
			direction = global_transform.basis.z.normalized()
		"-z":
			direction = -global_transform.basis.z.normalized()
		"x":
			direction = global_transform.basis.x.normalized()
		"-x":
			direction = -global_transform.basis.x.normalized()

	var impulse := (
		direction * push_force
		+ Vector3.UP * upward_force
	)

	apply_central_impulse(impulse)
	apply_torque_impulse(global_transform.basis.x * 0.5)

	_record_quest_discovery()


func _record_quest_discovery() -> void:
	if removal_quest_event.is_empty():
		return

	if QuestManager.has_event(removal_quest_event):
		return

	QuestManager.record_event(removal_quest_event)

	print("[QUEST] Discovered by removing lid: ", removal_quest_event)
