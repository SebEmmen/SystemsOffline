extends Node3D

enum ScreenState {
	POWER_OFF,
	MULTITOOL_REQUIRED,
	REBOOT
}

@export_group("Puzzle Requirements")
@export var power_puzzle_id: String = "wires_puzzle_elevator"

@export_group("Screen References")
@export var power_off_screen: Node3D
@export var red_lightning_bolt: Node3D
@export var multitool_screen: Node3D
@export var reboot_screen: Node3D
@export var reboot_viewport: SubViewport

var current_state: ScreenState = ScreenState.POWER_OFF


func _ready() -> void:
	SaveManager.puzzle_completed.connect(
		_on_puzzle_completed
	)

	SaveManager.multitool_part_completed.connect(
		_on_multitool_part_completed
	)

	update_screen()



# --------------------------------------------------
# PROGRESS SIGNALS
# --------------------------------------------------

func _on_puzzle_completed(_id: String) -> void:
	update_screen()


func _on_multitool_part_completed(_id: String) -> void:
	update_screen()


# --------------------------------------------------
# SCREEN STATE
# --------------------------------------------------

func update_screen() -> void:
	var has_power := SaveManager.is_puzzle_completed(
		power_puzzle_id
	)

	var has_multitool := SaveManager.can_translate()

	if not has_power:
		set_screen_state(ScreenState.POWER_OFF)

	elif not has_multitool:
		set_screen_state(ScreenState.MULTITOOL_REQUIRED)

	else:
		set_screen_state(ScreenState.REBOOT)


func set_screen_state(state: ScreenState) -> void:
	current_state = state

	if power_off_screen:
		power_off_screen.visible = (
			state == ScreenState.POWER_OFF
		)

	if red_lightning_bolt:
		red_lightning_bolt.visible = (
			state == ScreenState.POWER_OFF
		)

	if multitool_screen:
		multitool_screen.visible = (
			state == ScreenState.MULTITOOL_REQUIRED
		)

	if reboot_screen:
		reboot_screen.visible = (
			state == ScreenState.REBOOT
		)

	if reboot_viewport:
		reboot_viewport.gui_disable_input = (
			state != ScreenState.REBOOT
		)

		reboot_viewport.render_target_update_mode = (
			SubViewport.UPDATE_WHEN_VISIBLE
			if state == ScreenState.REBOOT
			else SubViewport.UPDATE_DISABLED
		)

	print("Reboot monitor state: ", ScreenState.keys()[state])


# --------------------------------------------------
# INTERACTION
# --------------------------------------------------

func can_access_reboot() -> bool:
	return current_state == ScreenState.REBOOT
