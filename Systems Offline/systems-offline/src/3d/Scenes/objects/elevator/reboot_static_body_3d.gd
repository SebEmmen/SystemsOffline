class_name RebootSubViewportScreen
extends StaticBody3D

@export_group("Screen References")
@export_range(0, 3) var rotation_steps := 3
@export var sub_viewport: SubViewport
@export var screen_mesh: MeshInstance3D
@export var inspect: RebootComponent

@export_group("Click Mapping")
@export var flip_u := false
@export var flip_v := false
@export var swap_uv := false
@export var use_2d_override_scale := false

@export_group("Debug")
@export var debug := true

var enabled := false
var _held := false
var _last_pos := Vector2.ZERO


func _ready() -> void:
	input_ray_pickable = true
	get_viewport().physics_object_picking = true

	if not sub_viewport or not screen_mesh or not inspect:
		push_error("[RebootScreen] Missing references!")
		return

	input_event.connect(_on_input_event)

	inspect.monitor_entered.connect(_on_monitor_entered)
	inspect.monitor_exited.connect(_on_monitor_exited)

	if debug:
		print("[RebootScreen] Ready")
		print("[RebootScreen] Viewport size: ", sub_viewport.size)


# --------------------------------------------------
# MONITOR INTERACTION
# --------------------------------------------------

func _on_monitor_entered() -> void:
	enabled = true

	if debug:
		print("[RebootScreen] Monitor ENTERED")
		print("[RebootScreen] Unlocked: ", inspect.is_unlocked())


func _on_monitor_exited() -> void:
	enabled = false
	_held = false

	if debug:
		print("[RebootScreen] Monitor EXITED")


func _can_receive_input() -> bool:
	return (
		enabled
		and is_instance_valid(inspect)
		and is_instance_valid(sub_viewport)
		and is_instance_valid(screen_mesh)
		and inspect.monitor_active
		and inspect.is_unlocked()
		and inspect.can_interact
		and screen_mesh.is_visible_in_tree()
		and not sub_viewport.gui_disable_input
	)


# --------------------------------------------------
# MOUSE INPUT
# --------------------------------------------------

func _on_input_event(
	_cam: Node,
	event: InputEvent,
	world_pos: Vector3,
	_normal: Vector3,
	_idx: int
) -> void:

	if not event is InputEventMouse:
		return

	if debug and event is InputEventMouseButton:
		print(
			"[RebootScreen] Ray hit. Button: ",
			event.button_index,
			" Pressed: ", event.pressed,
			" Enabled: ", enabled
		)

	if not _can_receive_input():
		return

	var p := _to_viewport_pos(world_pos)

	var ev := event.duplicate() as InputEventMouse
	ev.position = p
	ev.global_position = p

	if ev is InputEventMouseMotion:
		ev.relative = p - _last_pos

	_last_pos = p

	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			# Avoid forwarding a release twice.
			if not ev.pressed and not _held:
				return

			_held = ev.pressed

		if debug and ev.pressed:
			print("[RebootScreen] Viewport click: ", p)

	sub_viewport.push_input(ev, true)


# --------------------------------------------------
# RELEASE FALLBACK
# --------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _can_receive_input():
		return

	if not _held:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT \
				and not event.pressed:

			_held = false

			var ev := event.duplicate() as InputEventMouseButton

			ev.position = _last_pos
			ev.global_position = _last_pos

			sub_viewport.push_input(ev, true)


# --------------------------------------------------
# WORLD POSITION TO VIEWPORT POSITION
# --------------------------------------------------

func _to_viewport_pos(world_pos: Vector3) -> Vector2:
	var local := (
		screen_mesh.global_transform.affine_inverse()
		* world_pos
	)

	var aabb := screen_mesh.get_aabb()

	# Find the two main axes of the screen.
	var axes: Array[int] = [0, 1, 2]

	# Remove the thinnest axis.
	axes.erase(aabb.size.min_axis_index())

	var ua := axes[0]
	var va := axes[1]

	if swap_uv:
		var t := ua
		ua = va
		va = t

	# Prevent division by zero.
	if is_zero_approx(aabb.size[ua]) \
			or is_zero_approx(aabb.size[va]):
		return Vector2.ZERO

	var u := (
		(local[ua] - aabb.position[ua])
		/ aabb.size[ua]
	)

	var v := (
		(local[va] - aabb.position[va])
		/ aabb.size[va]
	)

	if flip_u:
		u = 1.0 - u

	if flip_v:
		v = 1.0 - v

	var uv := Vector2(u, v)

	# Match the screen shader rotation.
	uv -= Vector2(0.5, 0.5)

	for i in rotation_steps:
		uv = Vector2(uv.y, -uv.x)

	uv += Vector2(0.5, 0.5)

	var target := Vector2(sub_viewport.size)

	if use_2d_override_scale \
			and sub_viewport.size_2d_override != Vector2i.ZERO:

		target = Vector2(sub_viewport.size_2d_override)

	return uv * target
