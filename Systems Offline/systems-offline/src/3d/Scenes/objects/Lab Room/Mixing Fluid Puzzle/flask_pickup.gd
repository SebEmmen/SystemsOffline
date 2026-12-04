class_name FlaskPickup
extends InteractableComponent


enum FlaskState {
	HOME,
	HELD,
	IN_MIXER,
	INACTIVE
}


@export_group("Liquid Settings")
@export var liquid_type: LiquidData.Type = LiquidData.Type.NONE
@export var liquid_mesh: MeshInstance3D
@export var curved_label: MeshInstance3D
@export var flat_label: Label3D
@export var is_output_beaker: bool = false

@export_group("Holding Settings")
@export var hold_offset: Vector3 = Vector3.ZERO
@export var hold_rotation: Vector3 = Vector3.ZERO


var state: FlaskState = FlaskState.HOME

var home_parent: Node
var home_transform: Transform3D

var liquid_material: ShaderMaterial

var collision_shapes: Array[CollisionShape3D] = []


func _ready() -> void:
	_setup_audio_players()

	interaction_type = InteractionType.PICKUP

	if object_ref == null:
		push_error("FlaskPickup: Object reference missing")
		can_interact = false
		return

	# Remember the original position permanently.
	home_parent = object_ref.get_parent()
	home_transform = object_ref.transform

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
	if not can_interact:
		return

	if state != FlaskState.HOME:
		return

	var holder := get_tree().get_first_node_in_group(
		"flask_holder"
	) as FlaskHolder

	if holder == null:
		push_warning("FlaskPickup: FlaskHolder not found")
		return

	play_primary_se()
	holder.pick_up(self)


# ---------------------------------
# MOVEMENT
# ---------------------------------

func move_to_hand(target: Marker3D) -> void:
	state = FlaskState.HELD
	can_interact = false

	object_ref.visible = true
	_set_collision_enabled(false)

	object_ref.reparent(target, false)
	object_ref.position = hold_offset
	object_ref.rotation_degrees = hold_rotation


func move_to_slot(target: Marker3D) -> void:
	state = FlaskState.IN_MIXER
	can_interact = false

	_set_collision_enabled(false)

	object_ref.reparent(target, false)
	object_ref.position = Vector3.ZERO
	object_ref.rotation = Vector3.ZERO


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

	object_ref.visible = false
	_set_collision_enabled(false)


# ---------------------------------
# LIQUID VISUALS
# ---------------------------------

func set_liquid(new_type: int) -> void:
	liquid_type = new_type as LiquidData.Type
	update_liquid_visuals()


func update_liquid_visuals() -> void:
	var liquid_name := LiquidData.get_liquid_name(liquid_type)
	var liquid_color := LiquidData.get_liquid_color(liquid_type)

	if liquid_mesh:
		liquid_mesh.visible = liquid_type != LiquidData.Type.NONE

	if liquid_material:
		liquid_material.set_shader_parameter(
			"liquid_color",
			liquid_color
		)

	if curved_label:
		var text_mesh := curved_label.mesh as TextMesh

		if text_mesh:
			text_mesh.text = liquid_name

	if flat_label:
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

	return_home()
	set_liquid(LiquidData.Type.NONE)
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
