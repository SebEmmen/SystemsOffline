extends Control

@onready var journal_icon: TextureRect = $JournalIcon
@onready var notification_dot: Panel = $JournalIcon/NotificationDot
@onready var pencil_sound: AudioStreamPlayer = $PencilSound

@export var notification_text_offset := Vector2(-270, 0)
@export var notification_text_width: float = 260.0

@export_group("Notification Timing")
@export var notification_duration: float = 5.0
@export var fade_duration: float = 0.6

var notification_tween: Tween

var quest_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	journal_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notification_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	quest_label = Label.new()
	quest_label.name = "LatestQuestLabel"
	journal_icon.add_child(quest_label)
	quest_label.position = notification_text_offset
	quest_label.custom_minimum_size.x = notification_text_width
	quest_label.size.x = notification_text_width
	quest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_label.add_theme_font_size_override("font_size", 12)
	quest_label.add_theme_color_override("font_color", Color("#f4e4c4"))
	quest_label.add_theme_color_override("font_outline_color", Color("#211c16"))
	quest_label.add_theme_constant_override("outline_size", 5)

	QuestManager.unread_changed.connect(_update_visibility)
	QuestManager.journal_update.connect(_on_journal_update)
	_update_visibility()

func show_temporary_notification() -> void:
	# Cancel any previous fade animation.
	if notification_tween and notification_tween.is_valid():
		notification_tween.kill()

	visible = true
	modulate.a = 1.0

	notification_tween = create_tween()

	# Keep the notification visible.
	notification_tween.tween_interval(
		notification_duration
	)

	# Fade out smoothly.
	notification_tween.tween_property(
		self,
		"modulate:a",
		0.0,
		fade_duration
	)

	notification_tween.tween_callback(
		_hide_notification
	)


func _hide_notification() -> void:
	visible = false
	modulate.a = 1.0

func _update_visibility() -> void:
	var has_unread := QuestManager.has_unread_quests()

	notification_dot.visible = has_unread

	if not has_unread:
		if notification_tween and notification_tween.is_valid():
			notification_tween.kill()

		_hide_notification()


func _on_journal_update(_quest_id: String) -> void:
	if pencil_sound.stream != null:
		pencil_sound.stop()
		pencil_sound.play()
	show_temporary_notification()
