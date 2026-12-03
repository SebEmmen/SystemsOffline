@tool
extends MeshInstance3D

@export_group("Preview")
@export var preview_in_editor: bool = true:
	set(value):
		preview_in_editor = value

		if Engine.is_editor_hint() and is_node_ready():
			if value:
				random_move()
			else:
				stop_movement()

@export_group("Position Limits")
@export var min_y: float = 8.095
@export var max_y: float = 9.415

@export_group("Timing")
@export var min_duration: float = 2.0
@export var max_duration: float = 6.0
@export var min_pause: float = 0.0
@export var max_pause: float = 1.0

var movement_tween: Tween


func _ready() -> void:
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	random_move()


func random_move() -> void:
	if not is_inside_tree():
		return

	if Engine.is_editor_hint() and not preview_in_editor:
		return

	stop_movement()

	var target_y := randf_range(min_y, max_y)
	var duration := maxf(
		randf_range(min_duration, max_duration), 0.01
	)

	movement_tween = create_tween()
	movement_tween.set_trans(Tween.TRANS_SINE)
	movement_tween.set_ease(Tween.EASE_IN_OUT)

	movement_tween.tween_property(
		self,
		"position:y",
		target_y,
		duration
	)

	movement_tween.tween_interval(
		maxf(randf_range(min_pause, max_pause), 0.0)
	)

	movement_tween.tween_callback(random_move)


func stop_movement() -> void:
	if movement_tween and movement_tween.is_valid():
		movement_tween.kill()
		movement_tween = null
