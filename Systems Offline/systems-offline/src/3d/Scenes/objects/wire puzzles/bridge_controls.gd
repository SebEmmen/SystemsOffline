extends CanvasLayer

@onready var panel: PanelContainer = $Panel

var tutorial_completed := false


func _ready() -> void:
	panel.modulate.a = 0.0

	var tween = create_tween()
	tween.tween_property(
		panel, "modulate:a", 1.0, 0.4
	)


func complete_tutorial() -> void:
	if tutorial_completed:
		return

	tutorial_completed = true

	var tween = create_tween()
	tween.tween_interval(1.5)
	tween.tween_property(
		panel, "modulate:a", 0.0, 0.6
	)
