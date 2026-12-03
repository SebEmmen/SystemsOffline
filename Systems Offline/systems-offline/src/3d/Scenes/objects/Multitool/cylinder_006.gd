extends MeshInstance3D

@export_group("Edge Glow")
@export var edge_shader: Shader
@export var glow_color: Color = Color(0.0, 0.8, 1.0)
@export_range(0.5, 10.0) var edge_power: float = 3.0

@export_group("Pulse")
@export var pulse_enabled: bool = true
@export var min_glow: float = 0.2
@export var max_glow: float = 4.0
@export var pulse_duration: float = 4.0
@export var phase_offset: float = 0.0

var glow_material: ShaderMaterial
var elapsed_time: float = 0.0


func _ready() -> void:
	if edge_shader == null:
		push_warning("Edge glow shader not assigned!")
		set_process(false)
		return

	glow_material = ShaderMaterial.new()
	glow_material.shader = edge_shader

	glow_material.set_shader_parameter("glow_color", glow_color)
	glow_material.set_shader_parameter("edge_power", edge_power)
	glow_material.set_shader_parameter("glow_strength", min_glow)

	material_overlay = glow_material


func _process(delta: float) -> void:
	if not pulse_enabled:
		return

	elapsed_time += delta

	var pulse: float = (
		1.0 - cos(
			elapsed_time * TAU / maxf(pulse_duration, 0.01)
			+ phase_offset
		)
	) * 0.5

	var strength: float = lerpf(min_glow, max_glow, pulse)

	glow_material.set_shader_parameter("glow_strength", strength)
	
