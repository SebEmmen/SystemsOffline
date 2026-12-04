@tool
class_name FlaskPickup
extends InteractableComponent

enum FlaskState {
	HOME,
	HELD,
	IN_MIXER,
	INACTIVE
}


@export_group("Liquid Settings")

@export var liquid_type: LiquidData.Type = LiquidData.Type.NONE:
	set(value):
		liquid_type = value
		_refresh_liquid.call_deferred()

@export var has_liquid: bool = true:
	set(value):
		has_liquid = value
		_refresh_liquid.call_deferred()

@export var liquid_mesh: MeshInstance3D:
	set(value):
		liquid_mesh = value
		_refresh_liquid.call_deferred()

@export var curved_label: MeshInstance3D:
	set(value):
		curved_label = value
		_refresh_liquid.call_deferred()

@export var flat_label: Label3D
@export var is_output_beaker: bool = false

@export_group("Holding Settings")
@export var hold_offset: Vector3 = Vector3.ZERO
@export var hold_rotation: Vector3 = Vector3.ZERO
@export var hold_scale: float = 1.0

@export_group("Slot Settings")
@export var slot_offset: Vector3 = Vector3.ZERO
@export var slot_rotation: Vector3 = Vector3.ZERO

var original_global_scale: Vector3 = Vector3.ONE

var state: FlaskState = FlaskState.HOME

var home_parent: Node
var home_transform: Transform3D

var liquid_material: ShaderMaterial

var collision_shapes: Array[CollisionShape3D] = []


func _ready() -> void:
	if Engine.is_editor_hint():
		update_liquid_visuals()
		return

	# Keep the rest of your existing _ready() below.
	_setup_audio_players()

	interaction_type = InteractionType.PICKUP

	if object_ref == null:
		push_error("FlaskPickup: Object reference missing")
		can_interact = false
		return

	# Remember the original position permanently.
	home_parent = object_ref.get_parent()
	home_transform = object_ref.transform
	original_global_scale = object_ref.global_basis.get_scale()

	_find_collision_shapes(object_ref)

	# Give every flask its own material.
	if liquid_mesh:
		var material := liquid_mesh.get_active_material(0)

		if material is ShaderMaterial:
			liquid_material = material.duplicate() as ShaderMaterial
			liquid_mesh.material_override = liquid_material

	# Give every flask its own text resource.
	if curved_label and curved_label.mesh is TextMesh:
		curved_label.mesh = curved_label.mesh.duplicate()

	update_liquid_visuals()

	if is_output_beaker:
		set_inactive()


# ---------------------------------
# INTERACTION
# ---------------------------------

func interact() -> void:
	print("[FLASK] Interaction received")

	if not can_interact:
		print("[FLASK] Cannot interact")
		return

	if state != FlaskState.HOME:
		print("[FLASK] Incorrect state: ", state)
		return

	var holder := get_tree().get_first_node_in_group(
		"flask_holder"
	) as FlaskHolder

	if holder == null:
		push_error("[FLASK] FlaskHolder not found!")
		return

	print("[FLASK] Holder found: ", holder)
	print("[FLASK] Hold position: ", holder.hold_position)

	play_primary_se()
	holder.pick_up(self)

# ---------------------------------
# MOVEMENT
# ---------------------------------

func move_to_hand(target: Marker3D) -> void:
	if not is_instance_valid(target):
		return

	state = FlaskState.HELD
	can_interact = false

	object_ref.visible = true
	_set_collision_enabled(false)

	object_ref.reparent(target, true)

	var target_basis := target.global_basis.orthonormalized()

	var rotation_offset := Basis.from_euler(
		hold_rotation * PI / 180.0
	)

	var final_basis := (
		target_basis * rotation_offset
	).scaled_local(original_global_scale * hold_scale)

	object_ref.global_transform = Transform3D(
		final_basis,
		target.global_position + target_basis * hold_offset
	)

	object_ref.reset_physics_interpolation()


func move_to_slot(target: Marker3D) -> void:
	if not is_instance_valid(target):
		push_error("[FLASK] Invalid SnapPoint!")
		return

	state = FlaskState.IN_MIXER
	can_interact = false

	_set_collision_enabled(false)

	object_ref.reparent(target, true)

	# Construct the target rotation without inheriting scale.
	var target_basis := target.global_basis.orthonormalized()

	var rotation_offset := Basis.from_euler(
		slot_rotation * PI / 180.0
	)

	var final_basis := (
		target_basis * rotation_offset
	).scaled_local(original_global_scale)

	# Position the flask at the SnapPoint.
	object_ref.global_transform = Transform3D(
		final_basis,
		target.global_position + target_basis * slot_offset
	)

	object_ref.show()
	object_ref.reset_physics_interpolation()

	print("[FLASK] Placed in mixer")
	print("[FLASK] SnapPoint: ", target.get_path())
	print("[FLASK] Target position: ", target.global_position)
	print("[FLASK] Actual position: ", object_ref.global_position)
	print("[FLASK] Original scale: ", original_global_scale)
	print("[FLASK] Current scale: ", object_ref.global_basis.get_scale())
	print("[FLASK] Visible: ", object_ref.is_visible_in_tree())


func return_home() -> void:
	if not is_instance_valid(home_parent):
		push_warning("FlaskPickup: Original parent no longer exists")
		return

	if object_ref.get_parent() != home_parent:
		object_ref.reparent(home_parent, false)

	object_ref.transform = home_transform
	object_ref.visible = true

	state = FlaskState.HOME
	can_interact = true

	_set_collision_enabled(true)


func set_inactive() -> void:
	state = FlaskState.INACTIVE
	can_interact = false

	if is_output_beaker:
		object_ref.show()
		set_liquid(LiquidData.Type.NONE)
	else:
		object_ref.hide()

	_set_collision_enabled(false)


# ---------------------------------
# LIQUID VISUALS
# ---------------------------------

func set_liquid(new_type: int) -> void:
	liquid_type = new_type as LiquidData.Type
	has_liquid = new_type != LiquidData.Type.NONE

	update_liquid_visuals()


func remove_liquid() -> void:
	has_liquid = false
	update_liquid_visuals()


func refill_liquid() -> void:
	has_liquid = true
	update_liquid_visuals()


func _refresh_liquid() -> void:
	if not is_inside_tree():
		return

	update_liquid_visuals()


func update_liquid_visuals() -> void:
	var liquid_name := LiquidData.get_liquid_name(liquid_type)
	var liquid_color := LiquidData.get_liquid_color(liquid_type)

	# ---------------------------------
	# LIQUID MESH
	# ---------------------------------

	if is_instance_valid(liquid_mesh):
		liquid_mesh.visible = (
			has_liquid
			and liquid_type != LiquidData.Type.NONE
		)

		if liquid_material == null:
			var material := liquid_mesh.get_active_material(0)

			if material is ShaderMaterial:
				liquid_material = material.duplicate() as ShaderMaterial

				liquid_mesh.material_override = liquid_material

		if liquid_material:
			liquid_material.set_shader_parameter(
				"liquid_color",
				liquid_color
			)

	# ---------------------------------
	# CURVED LABEL
	# ---------------------------------

	if is_instance_valid(curved_label):
		if curved_label.mesh is TextMesh:

			var text_mesh := curved_label.mesh.duplicate() as TextMesh

			text_mesh.text = liquid_name

			curved_label.mesh = text_mesh

	# ---------------------------------
	# FLAT LABEL
	# ---------------------------------

	if is_instance_valid(flat_label):
		flat_label.text = liquid_name


# ---------------------------------
# OUTPUT BEAKER
# ---------------------------------

func activate_output(new_type: int) -> void:
	set_liquid(new_type)
	return_home()


func consume_output() -> void:
	var holder := get_tree().get_first_node_in_group(
		"flask_holder"
	) as FlaskHolder

	if holder and holder.held_flask == self:
		holder.release_flask()

	# Return the beaker to the mixer.
	return_home()

	# Empty the beaker.
	set_liquid(LiquidData.Type.NONE)

	# Keep the empty beaker visible but non-interactable.
	set_inactive()


# ---------------------------------
# COLLISION
# ---------------------------------

func _find_collision_shapes(node: Node) -> void:
	if node is CollisionShape3D:
		collision_shapes.append(node)

	for child in node.get_children():
		_find_collision_shapes(child)


func _set_collision_enabled(enabled: bool) -> void:
	for shape in collision_shapes:
		if is_instance_valid(shape):
			shape.set_deferred("disabled", not enabled)

func get_interaction_message() -> String:
	return "Press [E] to pick up " + \
		LiquidData.get_liquid_name(liquid_type)
