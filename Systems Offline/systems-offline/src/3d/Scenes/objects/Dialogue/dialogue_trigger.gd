extends Area3D

@export var dialogue_name: String 
@export var dialogue_audio_name: String

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	body_entered.connect(on_body_entered)


func on_body_entered(body: Node3D) -> void:
	if SaveManager.has_played_dialogue(dialogue_name):
		return
	var dialogue_names = DialogueLines.new().get_script().get_script_constant_map()
	var dialogue_text = dialogue_names.get(dialogue_name)
	var dialogue_audio = dialogue_names.get(dialogue_audio_name)
	if dialogue_text == null:
		push_error("DialogueLines has no sequence named: " + dialogue_name)
		return

	SaveManager.mark_dialogue_played(dialogue_name)
	Notification.dialogue_sequence(dialogue_text, dialogue_audio)
