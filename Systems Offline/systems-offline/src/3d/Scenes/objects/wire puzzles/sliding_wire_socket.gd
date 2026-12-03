class_name SlidingWireSocket
extends WireSocket

@export_group("Rail Settings")
@export var rail_start: Marker3D
@export var rail_end: Marker3D
@export var drag_smoothing: float = 18.0

var is_dragging: bool = false
var target_position: Vector3
var drag_offset: Vector3
var initial_position: Vector3

func _ready() -> void:
	super._ready()

	initial_position = global_position
	target_position = global_position

	input_event.connect(_on_socket_input_event)

func _on_socket_input_event(
	camera: Node,
	event: InputEvent,
	_event_position: Vector3,
	_normal: Vector3,
	_shape_idx: int
) -> void:

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and camera is Camera3D:
				start_drag(camera, event.position)


func start_drag(
	camera: Camera3D,
	mouse_position: Vector2
) -> void:

	if occupied:
		return

	if rail_start == null or rail_end == null:
		return

	var mouse_world = get_mouse_world_position(
		camera,
		mouse_position
	)

	if mouse_world == null:
		return

	drag_offset = global_position - mouse_world
	is_dragging = true


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if not event.pressed:
				is_dragging = false


func _process(delta: float) -> void:
	if occupied:
		is_dragging = false
		target_position = global_position
		return

	if is_dragging:
		var camera := get_viewport().get_camera_3d()

		if camera != null:
			update_drag(camera)

	global_position = global_position.lerp(
		target_position,
		1.0 - exp(-drag_smoothing * delta)
	)


func update_drag(camera: Camera3D) -> void:
	var mouse_world = get_mouse_world_position(
		camera,
		get_viewport().get_mouse_position()
	)

	if mouse_world == null:
		return

	var desired_position: Vector3 = mouse_world + drag_offset

	target_position = clamp_to_rail(desired_position)


func clamp_to_rail(desired_position: Vector3) -> Vector3:
	var start := rail_start.global_position
	var end := rail_end.global_position

	# Preserve the original height of the socket
	start.y = initial_position.y
	end.y = initial_position.y

	var rail_direction := (end - start).normalized()
	var rail_length := start.distance_to(end)

	if rail_length < 0.0001:
		return initial_position

	# Preserve the original offset perpendicular to the rails
	var initial_progress := (
		initial_position - start
	).dot(rail_direction)

	var initial_projection := (
		start + rail_direction * initial_progress
	)

	var offset := initial_position - initial_projection

	start += offset
	end += offset

	# Project the desired position onto the rail
	var progress := (
		desired_position - start
	).dot(rail_direction)

	progress = clampf(progress, 0.0, rail_length)

	return start + rail_direction * progress


func get_mouse_world_position(
	camera: Camera3D,
	mouse_position: Vector2
) -> Variant:

	var ray_origin := camera.project_ray_origin(mouse_position)
	var ray_direction := camera.project_ray_normal(mouse_position)

	var drag_plane := Plane(
		Vector3.UP,
		initial_position.y
	)

	return drag_plane.intersects_ray(
		ray_origin,
		ray_direction
	)

func connect_wire() -> void:
	super.connect_wire()

	is_dragging = false
	target_position = global_position
