extends Control

signal puzzle_completed

@export_group("Puzzle Settings")
@export var correct_code: String = "1234"
@export var feedback_duration: float = 1.2

@export_group("UI References")
@export var reboot_button: Button
@export var title_label: Label
@export var subtitle_label: Label

@export_group("Feedback Colors")
@export var idle_color: Color = Color("#FFB547")
@export var digit_color: Color = Color("#FFD18A")
@export var error_color: Color = Color("#FF414E")
@export var success_color: Color = Color("#4ADE80")

@export_group("Audio")
@export var correct_sound: AudioStreamPlayer
@export var incorrect_sound: AudioStreamPlayer
@export var dial_sound: AudioStreamPlayer

@onready var dial_row: HBoxContainer = %DialRow

var digits: Array[int] = [0, 0, 0, 0]

var digit_labels: Array[Label] = []
var dial_panels: Array[PanelContainer] = []
var arrow_buttons: Array[Button] = []

var completed: bool = false
var feedback_active: bool = false


func _ready() -> void:
	setup_dials()

	if reboot_button:
		reboot_button.pressed.connect(check_code)


# --------------------------------------------------
# DIAL SETUP
# --------------------------------------------------

func setup_dials() -> void:
	for i in range(dial_row.get_child_count()):
		var panel := dial_row.get_child(i) as PanelContainer
		var dial := panel.get_child(0)

		var up_button: Button = dial.get_node("UpButton")
		var down_button: Button = dial.get_node("DownButton")
		var digit_label: Label = dial.get_node("PanelContainer/Label")

		dial_panels.append(panel)
		digit_labels.append(digit_label)

		arrow_buttons.append(up_button)
		arrow_buttons.append(down_button)

		up_button.pressed.connect(change_digit.bind(i, 1))
		down_button.pressed.connect(change_digit.bind(i, -1))

		digit_label.text = str(digits[i])

		# Give each panel its own style resource.
		var style := panel.get_theme_stylebox("panel").duplicate()
		panel.add_theme_stylebox_override("panel", style)


# --------------------------------------------------
# DIAL INPUT
# --------------------------------------------------

func change_digit(index: int, amount: int) -> void:
	if completed or feedback_active:
		return

	digits[index] = posmod(digits[index] + amount, 10)
	digit_labels[index].text = str(digits[index])

	if dial_sound:
		dial_sound.play()


func get_entered_code() -> String:
	var code: String = ""

	for digit in digits:
		code += str(digit)

	return code


# --------------------------------------------------
# CODE VALIDATION
# --------------------------------------------------

func check_code() -> void:
	if completed or feedback_active:
		return

	var entered_code := get_entered_code()

	print("Entered code: ", entered_code)

	if entered_code == correct_code:
		correct_feedback()
	else:
		incorrect_feedback()


# --------------------------------------------------
# CORRECT CODE
# --------------------------------------------------

func correct_feedback() -> void:
	completed = true

	print("Correct")

	set_feedback_color(success_color)
	set_buttons_disabled(true)

	if title_label:
		title_label.text = "ACCESS GRANTED"

	if subtitle_label:
		subtitle_label.text = "AUTHORIZATION CODE ACCEPTED"

	if reboot_button:
		reboot_button.text = "REBOOT AUTHORIZED"

	if correct_sound:
		correct_sound.play()

	await get_tree().create_timer(feedback_duration).timeout

	puzzle_completed.emit()


# --------------------------------------------------
# INCORRECT CODE
# --------------------------------------------------

func incorrect_feedback() -> void:
	feedback_active = true

	print("Incorrect")

	set_feedback_color(error_color)
	set_buttons_disabled(true)

	if title_label:
		title_label.text = "ACCESS DENIED"

	if subtitle_label:
		subtitle_label.text = "INVALID AUTHORIZATION CODE"

	if reboot_button:
		reboot_button.text = "AUTHORIZATION FAILED"

	if incorrect_sound:
		incorrect_sound.play()

	shake_dials()

	await get_tree().create_timer(feedback_duration).timeout

	reset_feedback()

	feedback_active = false


# --------------------------------------------------
# COLORS
# --------------------------------------------------

func set_feedback_color(color: Color) -> void:
	for panel in dial_panels:
		var style := panel.get_theme_stylebox("panel") as StyleBoxFlat

		if style:
			style.border_color = color

	for label in digit_labels:
		label.add_theme_color_override("font_color", color)

	if title_label:
		title_label.add_theme_color_override("font_color", color)

	if reboot_button:
		reboot_button.add_theme_color_override("font_color", color)
		reboot_button.add_theme_color_override("font_disabled_color", color)

		for state in ["normal", "disabled"]:
			var style := reboot_button.get_theme_stylebox(state).duplicate() as StyleBoxFlat

			if style:
				style.border_color = color
				style.set_border_width_all(2)
				style.bg_color = color.darkened(0.8)

				reboot_button.add_theme_stylebox_override(
					state, style
				)


# --------------------------------------------------
# SHAKE ANIMATION
# --------------------------------------------------

func shake_dials() -> void:
	var tween := create_tween().set_parallel(true)

	for panel in dial_panels:
		panel.pivot_offset = panel.size / 2.0

		var shake := tween.tween_property(
			panel,
			"rotation",
			deg_to_rad(3),
			0.05
		)

	# Alternate rotation.
	tween.chain().set_parallel(true)

	for panel in dial_panels:
		tween.tween_property(
			panel, "rotation", deg_to_rad(-3), 0.1
		)

	tween.chain().set_parallel(true)

	for panel in dial_panels:
		tween.tween_property(
			panel, "rotation", deg_to_rad(2), 0.1
		)

	tween.chain().set_parallel(true)

	for panel in dial_panels:
		tween.tween_property(
			panel, "rotation", 0.0, 0.1
		)


# --------------------------------------------------
# BUTTON STATES
# --------------------------------------------------

func set_buttons_disabled(disabled: bool) -> void:
	for button in arrow_buttons:
		button.disabled = disabled

	if reboot_button:
		reboot_button.disabled = disabled


# --------------------------------------------------
# RESET FEEDBACK
# --------------------------------------------------

func reset_feedback() -> void:
	set_feedback_color(idle_color)

	for label in digit_labels:
		label.add_theme_color_override("font_color", digit_color)

	if title_label:
		title_label.text = "REBOOT REQUIRED"

	if subtitle_label:
		subtitle_label.text = "ENTER 4-DIGIT AUTHORIZATION CODE"

	if reboot_button:
		reboot_button.text = "INITIATE REBOOT"

	set_buttons_disabled(false)
