class_name EngineRing
extends Node2D

signal clicked(ring: EngineRing)
signal rotation_changed

@export_group("Connection Points")
@export var end_a: Marker2D
@export var end_b: Marker2D

@export_group("Interaction")
@export var grab_radius: float = 18.0
@export var drag_threshold: float = 4.0
@export var swap_duration: float = 0.25

@export_group("Visuals")
@export var ring_sprite: Sprite2D
@export var connector_a: Sprite2D
@export var connector_b: Sprite2D

@export var normal_color := Color.WHITE
@export var powered_color := Color(0.3, 1.0, 0.6)
@export var selected_color := Color(1.4, 1.4, 1.4)

var current_slot: EngineSlot
var interaction_enabled := true
var is_selected := false
var is_moving := false

var _pressed := false
var _dragging := false
var _press_position := Vector2.ZERO
var _start_angle := 0.0
var _start_rotation := 0.0


func _input(event: InputEvent) -> void:
	if not interaction_enabled or is_moving:
		return

	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return

		if event.pressed:
			_try_grab()
		elif _pressed:
			_release()

	elif event is InputEventMouseMotion:
		if _pressed:
			_handle_drag()


func _try_grab() -> void:
	var mouse := get_global_mouse_position()

	if get_local_mouse_position().length() > grab_radius:
		return

	_pressed = true
	_dragging = false

	_press_position = mouse
	_start_rotation = rotation
	_start_angle = (
		mouse - global_position
	).angle()


func _handle_drag() -> void:
	var mouse := get_global_mouse_position()

	if not _dragging:
		if mouse.distance_to(_press_position) < drag_threshold:
			return

		_dragging = true

	var current_angle := (
		mouse - global_position
	).angle()

	rotation = _start_rotation + (
		current_angle - _start_angle
	)

	rotation_changed.emit()


func _release() -> void:
	_pressed = false

	if not _dragging:
		clicked.emit(self)

	_dragging = false


func set_selected(value: bool) -> void:
	is_selected = value

	if ring_sprite:
		ring_sprite.modulate = (
			selected_color if value
			else normal_color
		)


func move_to_slot(slot: EngineSlot) -> void:
	current_slot = slot
	is_moving = true

	var tween := create_tween()

	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)

	tween.tween_property(
		self,
		"global_position",
		slot.global_position,
		swap_duration
	)

	await tween.finished

	is_moving = false


func set_powered(a: bool, b: bool) -> void:
	if connector_a:
		connector_a.modulate = (
			powered_color if a else normal_color
		)

	if connector_b:
		connector_b.modulate = (
			powered_color if b else normal_color
		)


func get_endpoints() -> Array[Vector2]:
	return [
		end_a.global_position,
		end_b.global_position
	]
