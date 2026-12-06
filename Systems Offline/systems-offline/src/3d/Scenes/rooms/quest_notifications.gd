extends Node

@export var notification_ui: Node


func _ready() -> void:
	QuestManager.objective_completed.connect(
		_on_objective_completed
	)

	QuestManager.quest_completed.connect(
		_on_quest_completed
	)

	QuestManager.quest_unlocked.connect(
		_on_quest_unlocked
	)


func show_quest_notification(message: String) -> void:

	if notification_ui == null:
		return

	if not notification_ui.has_method(
		"show_message_top_center"
	):
		return

	notification_ui.show_message_top_center(
		message, true
	)


func _on_objective_completed(
	quest_id: String,
	objective_id: String
) -> void:

	var objective_name := QuestManager.get_objective_text(
		quest_id,
		objective_id
	)

	show_quest_notification(
		"Objective completed: " + objective_name
	)


func _on_quest_completed(quest_id: String) -> void:

	show_quest_notification(
		"Quest completed: " +
		QuestManager.get_quest_title(quest_id)
	)


func _on_quest_unlocked(quest_id: String) -> void:

	show_quest_notification(
		"New quest: " +
		QuestManager.get_quest_title(quest_id)
	)
