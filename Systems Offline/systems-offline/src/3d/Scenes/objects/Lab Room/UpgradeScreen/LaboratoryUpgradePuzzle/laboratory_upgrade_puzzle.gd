extends Control

signal solved
@export var correct_code: String = "25124"
@export var power_puzzle_id: String = "lab"
@export var completion_puzzle_id: String = "laboratory_upgrade"
@onready var code_slots: HBoxContainer = $CodeSlots
@onready var status: Label = $Status
@onready var verify_button: Button = $Verify
var digits: Array[int] = [0, 0, 0, 0, 0]
var completed := false

func _ready() -> void:
	for i in range(5):
		var slot := code_slots.get_child(i)
		var up := slot.get_node("Up") as Button
		var down := slot.get_node("Down") as Button
		up.pressed.connect(_change_digit.bind(i, 1))
		down.pressed.connect(_change_digit.bind(i, -1))
	verify_button.pressed.connect(_verify_code)
	SaveManager.puzzle_completed.connect(_on_puzzle_completed)
	_update_state()

func _change_digit(index: int, amount: int) -> void:
	if completed or not SaveManager.is_puzzle_completed(power_puzzle_id):
		return
	digits[index] = posmod(digits[index] + amount, 10)
	status.text = "ENTER ACCESS CODE"
	status.modulate = Color.WHITE
	_update_digits()

func _update_digits() -> void:
	for i in range(5):
		var label := code_slots.get_child(i).get_node("Digit") as Label
		label.text = str(digits[i])

func _verify_code() -> void:
	if completed or not SaveManager.is_puzzle_completed(power_puzzle_id):
		return
	var code := ""
	for digit in digits:
		code += str(digit)
	if code != correct_code:
		status.text = "ACCESS DENIED"
		status.modulate = Color(1.0, 0.35, 0.35)
		return
	SaveManager.complete_puzzle(completion_puzzle_id)
	SaveManager.save_game()
	_update_state()
	solved.emit()

func _update_state() -> void:
	completed = SaveManager.is_puzzle_completed(completion_puzzle_id)
	var powered := SaveManager.is_puzzle_completed(power_puzzle_id)
	var locked := completed or not powered
	for slot in code_slots.get_children():
		(slot.get_node("Up") as Button).disabled = locked
		(slot.get_node("Down") as Button).disabled = locked
	verify_button.disabled = locked
	verify_button.text = "COMPLETE" if completed else "VERIFY CODE"
	if completed:
		for i in range(5):
			digits[i] = int(correct_code.substr(i, 1))
		status.text = "UPGRADE INSTALLED"
		status.modulate = Color(0.5, 1.0, 0.6)
	elif not powered:
		status.text = "NO POWER"
		status.modulate = Color(1.0, 0.35, 0.35)
	else:
		status.text = "ENTER ACCESS CODE"
		status.modulate = Color.WHITE
	_update_digits()

func _on_puzzle_completed(id: String) -> void:
	if id == power_puzzle_id or id == completion_puzzle_id:
		_update_state()
