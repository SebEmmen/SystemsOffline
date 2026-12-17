@tool
class_name AnimatedWire
extends Path3D

@export_category("Wire")

@export var wire_radius: float = 0.025:
	set(value):
		wire_radius = value
		update_wire()

@export_range(3, 16) var wire_sides: int = 8:
	set(value):
		wire_sides = value
		update_wire()

@export_range(0.001, 2.0, 0.001) var minimum_bend_radius: float = 0.1:
	set(value):
		minimum_bend_radius = value
		update_wire()

@export_range(3, 32) var bend_segments: int = 12:
	set(value):
		bend_segments = value
		update_wire()

@export_group("Emission")

@export_range(0.0, 10.0, 0.1)
var emission_strength: float = 5:
	set(value):
		emission_strength = value
		update_wire()
		
@export_category("Animation")

@export var animation_duration: float = 2.0

@export var wire_shader: Shader:
	set(value):
		wire_shader = value
		update_wire()


var wire_material: ShaderMaterial
var unlock_tween: Tween
var is_unlocked: bool = false

@onready var wire_mesh: MeshInstance3D = $WireMesh


func _ready() -> void:
	if curve != null:
		if not curve.changed.is_connected(update_wire):
			curve.changed.connect(update_wire)

	update_wire()


func update_wire() -> void:
	if not is_node_ready():
		return

	if curve == null or curve.point_count < 2:
		wire_mesh.mesh = null
		return

	var points := round_wire_corners(get_wire_points())

	if points.size() < 2:
		wire_mesh.mesh = null
		return

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Calculate total wire length.
	var total_length := 0.0

	for i in range(1, points.size()):
		total_length += points[i - 1].distance_to(points[i])

	var current_length := 0.0
	var previous_axis := Vector3.ZERO

	# Generate the wire geometry.
	for i in range(points.size()):

		if i > 0:
			current_length += points[i - 1].distance_to(points[i])

		var direction: Vector3

		# Calculate a smooth direction for each ring.
		if i == 0:
			direction = (
				points[1] - points[0]
			).normalized()

		elif i == points.size() - 1:
			direction = (
				points[i] - points[i - 1]
			).normalized()

		else:
			var incoming := (
				points[i] - points[i - 1]
			).normalized()

			var outgoing := (
				points[i + 1] - points[i]
			).normalized()

			direction = (incoming + outgoing).normalized()

			if direction.is_zero_approx():
				direction = outgoing

		# Preserve ring orientation along the wire.
		var axis: Vector3

		if i == 0:
			axis = direction.cross(Vector3.UP)
		else:
			axis = previous_axis - direction * (
				previous_axis.dot(direction)
			)

		if axis.length_squared() < 0.001:
			axis = direction.cross(Vector3.UP)

		if axis.length_squared() < 0.001:
			axis = direction.cross(Vector3.RIGHT)

		axis = axis.normalized()
		previous_axis = axis

		var second_axis := direction.cross(axis).normalized()

		# Generate circular vertices.
		for j in range(wire_sides):

			var angle := TAU * float(j) / float(wire_sides)

			var normal := (
				axis * cos(angle)
				+ second_axis * sin(angle)
			)

			var offset := normal * wire_radius

			# UV.y represents distance along the wire.
			surface.set_uv(Vector2(
				float(j) / float(wire_sides),
				current_length / maxf(total_length, 0.0001)
			))

			surface.set_normal(normal)
			surface.add_vertex(points[i] + offset)

		# Connect adjacent rings.
		if i > 0:
			var previous := (i - 1) * wire_sides
			var current := i * wire_sides

			for j in range(wire_sides):

				var next_j := (j + 1) % wire_sides

				surface.add_index(previous + j)
				surface.add_index(current + j)
				surface.add_index(previous + next_j)

				surface.add_index(current + j)
				surface.add_index(current + next_j)
				surface.add_index(previous + next_j)

	# Create a unique shader material for this wire.
	if wire_shader != null:

		if wire_material == null or wire_material.shader != wire_shader:
			wire_material = ShaderMaterial.new()
			wire_material.shader = wire_shader
			wire_material.set_shader_parameter("emission_strength", emission_strength)

			wire_material.set_shader_parameter(
				"progress",
				1.0 if is_unlocked else 0.0
			)

		surface.set_material(wire_material)

	wire_mesh.mesh = surface.commit()


# Get the original path points.
func get_wire_points() -> PackedVector3Array:

	var has_bezier_handles := false

	for i in range(curve.point_count):

		if not curve.get_point_in(i).is_zero_approx():
			has_bezier_handles = true
			break

		if not curve.get_point_out(i).is_zero_approx():
			has_bezier_handles = true
			break

	var source := PackedVector3Array()

	# Preserve manually created Bezier curves.
	if has_bezier_handles:
		source = curve.get_baked_points()
	else:
		for i in range(curve.point_count):
			source.append(curve.get_point_position(i))

	# Remove duplicate points.
	var points := PackedVector3Array()

	for point in source:
		if points.is_empty():
			points.append(point)
		elif points[points.size() - 1].distance_to(point) > 0.00001:
			points.append(point)

	return points


# Replace sharp corners with circular bends.
func round_wire_corners(
	points: PackedVector3Array
) -> PackedVector3Array:

	if points.size() < 3:
		return points

	var result := PackedVector3Array()
	result.append(points[0])

	# Keep the bend radius larger than the wire radius.
	var radius := maxf(
		minimum_bend_radius,
		wire_radius * 1.1
	)

	for i in range(1, points.size() - 1):

		var previous := points[i - 1]
		var corner := points[i]
		var next := points[i + 1]

		var incoming := (corner - previous).normalized()
		var outgoing := (next - corner).normalized()

		var angle := incoming.angle_to(outgoing)

		# Ignore straight sections and degenerate turns.
		if angle < 0.01 or angle > PI - 0.01:
			result.append(corner)
			continue

		var axis := incoming.cross(outgoing).normalized()

		var tangent_distance := radius * tan(angle * 0.5)

		# Prevent neighboring bends from overlapping.
		tangent_distance = minf(
			tangent_distance,
			previous.distance_to(corner) * 0.49
		)

		tangent_distance = minf(
			tangent_distance,
			corner.distance_to(next) * 0.49
		)

		var actual_radius := tangent_distance / tan(angle * 0.5)

		var start := corner - incoming * tangent_distance

		var center := start + (
			axis.cross(incoming) * actual_radius
		)

		var radial := start - center

		# Generate the circular bend.
		for j in range(bend_segments + 1):

			var weight := float(j) / float(bend_segments)

			var arc_point := center + radial.rotated(
				axis,
				angle * weight
			)

			result.append(arc_point)

	result.append(points[points.size() - 1])

	return result


# Animate green color from keypad to door.
func set_unlocked(instant: bool = false) -> void:

	if Engine.is_editor_hint():
		return

	is_unlocked = true

	if wire_material == null:
		return

	if unlock_tween and unlock_tween.is_running():
		unlock_tween.kill()

	if instant:
		set_wire_progress(1.0)
		return

	var start_progress: float = wire_material.get_shader_parameter(
		"progress"
	)

	unlock_tween = create_tween()

	unlock_tween.tween_method(
		set_wire_progress,
		start_progress,
		1.0,
		animation_duration
	)


# Update the shader's animation progress.
func set_wire_progress(value: float) -> void:

	if wire_material != null:
		wire_material.set_shader_parameter("progress", value)


# Reset wire to locked (red).
func set_locked() -> void:

	if unlock_tween and unlock_tween.is_running():
		unlock_tween.kill()

	is_unlocked = false
	set_wire_progress(0.0)
