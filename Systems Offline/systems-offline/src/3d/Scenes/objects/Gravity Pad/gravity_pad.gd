class_name GravityPad
extends Node3D

@export_group("References")
@export var detection_area: Area3D
@export var light_green: Node3D
@export var light_red: Node3D

@export_group("Settings")
@export var required_upgrade_id: String = "gravity_upgrade"

var players_inside: Array[Node3D] = []


func _ready() -> void:
	detection_area.body_entered.connect(_on_body_entered)
	detection_area.body_exited.connect(_on_body_exited)

	SaveManager.multitool_part_completed.connect(
		_on_multitool_part_completed
	)

	_update_lights()


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	if not players_inside.has(body):
		players_inside.append(body)

	if body.has_method("enter_gravity_pad"):
		body.enter_gravity_pad(self)

	_update_lights()

	print("[GravityPad] Player entered")


func _on_body_exited(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	players_inside.erase(body)

	if body.has_method("exit_gravity_pad"):
		body.exit_gravity_pad(self)

	_update_lights()

	print("[GravityPad] Player exited")


func _on_multitool_part_completed(_id: String) -> void:
	_update_lights()


func _process(_delta: float) -> void:
	_update_lights()


func _update_lights() -> void:
	var available := false

	for body in players_inside:
		if not is_instance_valid(body):
			continue

		if can_use_pad(body):
			available = true
			break

	if is_instance_valid(light_green):
		light_green.visible = available

	if is_instance_valid(light_red):
		light_red.visible = not available


func can_use_pad(body: Node3D) -> bool:
	if not players_inside.has(body):
		return false

	if not SaveManager.is_multitool_part_complete(
		required_upgrade_id
	):
		return false

	if not body is CharacterBody3D:
		return false

	if not body.is_on_floor():
		return false

	if body.get("gravity_flipping"):
		return false

	return true


func _exit_tree() -> void:
	for body in players_inside:
		if is_instance_valid(body):
			if body.has_method("exit_gravity_pad"):
				body.exit_gravity_pad(self)
