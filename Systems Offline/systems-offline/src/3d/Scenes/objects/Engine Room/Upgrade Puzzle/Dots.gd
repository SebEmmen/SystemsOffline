class_name EngineDot
extends Sprite2D

@export var is_start := false
@export var is_end := false
@export var required_for_completion := true

@export_group("Visuals")
@export var unpowered_color := Color.WHITE
@export var powered_color := Color(0.3, 1.0, 0.6)
@export var transition_duration := 0.15

var powered := false
var _color_tween: Tween


func _ready() -> void:
	modulate = unpowered_color


func set_powered(value: bool) -> void:
	if powered == value:
		return

	powered = value

	if _color_tween:
		_color_tween.kill()

	_color_tween = create_tween()

	_color_tween.tween_property(
		self,
		"modulate",
		powered_color if powered else unpowered_color,
		transition_duration
	)
