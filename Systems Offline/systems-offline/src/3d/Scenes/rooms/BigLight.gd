extends SpotLight3D

@export_group("Pulse Settings")
@export var pulse_enabled: bool = true
@export_range(0.1, 30.0) var pulse_duration: float = 6.0
@export var random_phase: bool = true

@export_group("Light Energy")
@export var min_energy: float = 0.8
@export var max_energy: float = 1.2

@export_group("Volumetric Halo")
@export var min_fog_energy: float = 0.5
@export var max_fog_energy: float = 2.0

var elapsed_time: float = 0.0


func _ready() -> void:
	if random_phase:
		elapsed_time = randf_range(0.0, pulse_duration)


func _process(delta: float) -> void:
	if not pulse_enabled:
		return

	elapsed_time += delta

	var pulse: float = (
		1.0 - cos(elapsed_time * TAU / pulse_duration)
	) * 0.5

	light_energy = lerpf(
		min_energy,
		max_energy,
		pulse
	)

	light_volumetric_fog_energy = lerpf(
		min_fog_energy,
		max_fog_energy,
		pulse
	)
