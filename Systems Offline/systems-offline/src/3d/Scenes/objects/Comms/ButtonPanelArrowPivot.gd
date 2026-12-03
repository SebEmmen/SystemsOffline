@tool
extends Node3D

@export_group("Preview")
@export var preview_in_editor: bool = true:
	set(value):
		preview_in_editor = value

		if Engine.is_editor_hint() and is_node_ready():
			if value:
				random_rotate()
			else:
				stop_rotation()

@export_group("Rotation Limits")
@export var min_rotation: float = -45.0
@export var max_rotation: float = 45.0

@export_group("Timing")
@export var min_duration: float = .1
@export var max_duration: float = .5
@export var min_pause: float = 0.0
@export var max_pause: float = 1.0

var rotation_tween: Tween


func _ready() -> void:
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	random_rotate()


func random_rotate() -> void:
	if not is_inside_tree():
		return

	if Engine.is_editor_hint() and not preview_in_editor:
		return

	stop_rotation()

	var target_rotation := randf_range(
		min_rotation, max_rotation
	)

	var duration := maxf(
		randf_range(min_duration, max_duration), 0.01
	)

	rotation_tween = create_tween()
	rotation_tween.set_trans(Tween.TRANS_SINE)
	rotation_tween.set_ease(Tween.EASE_IN_OUT)

	rotation_tween.tween_property(
		self,
		"rotation_degrees:z",
		target_rotation,
		duration
	)

	rotation_tween.tween_interval(
		maxf(randf_range(min_pause, max_pause), 0.0)
	)

	rotation_tween.tween_callback(random_rotate)


func stop_rotation() -> void:
	if rotation_tween and rotation_tween.is_valid():
		rotation_tween.kill()
		rotation_tween = null
