class_name TankLiquidLevel
extends MeshInstance3D

@export_group("Liquid Settings")
@export_range(0.0, 1.0, 0.01)
var initial_fill: float = 0.0

@export var mesh_height: float = 1.5
@export var animation_duration: float = 0.4

var full_transform: Transform3D
var fill_level: float = 0.0
var fill_tween: Tween
var _initialized := false


func _ready() -> void:
	_initialize()
	set_fill_level(initial_fill)


func _initialize() -> void:
	if _initialized:
		return

	full_transform = transform

	# Automatically determine the cylinder height.
	if mesh is CylinderMesh:
		mesh_height = mesh.height

	_initialized = true


# ---------------------------------
# SET LIQUID LEVEL
# ---------------------------------

func set_fill_level(value: float) -> void:
	_initialize()

	fill_level = clampf(value, 0.0, 1.0)

	if fill_level <= 0.001:
		hide()
		return

	show()

	var new_transform := full_transform

	# Scale vertically.
	new_transform.basis = (
		full_transform.basis.scaled_local(
			Vector3(1.0, fill_level, 1.0)
		)
	)

	# Keep the bottom fixed.
	new_transform.origin = (
		full_transform.origin
		- full_transform.basis.y
		* mesh_height
		* (1.0 - fill_level)
		* 0.5
	)

	transform = new_transform


# ---------------------------------
# ANIMATED LIQUID LEVEL
# ---------------------------------

func animate_to_level(
	value: float,
	duration: float = -1.0
) -> void:

	if fill_tween and fill_tween.is_valid():
		fill_tween.kill()

	var target := clampf(value, 0.0, 1.0)

	var time := (
		animation_duration
		if duration < 0.0
		else duration
	)

	if time <= 0.0:
		set_fill_level(target)
		return

	fill_tween = create_tween()

	fill_tween.set_trans(Tween.TRANS_LINEAR)

	fill_tween.tween_method(
		set_fill_level,
		fill_level,
		target,
		time
	)


func set_level_instant(value: float) -> void:
	if fill_tween and fill_tween.is_valid():
		fill_tween.kill()

	set_fill_level(value)
