@tool
class_name InteractableComponent
extends Node

enum InteractionType { PICKUP, INSPECT, UNLOCKABLE, KEYPAD, BUTTON, TURNABLE }

@export var object_ref: Node3D
@export var interaction_type: InteractionType = InteractionType.PICKUP
@export var player: CharacterBody3D
@export var player_camera: Camera3D
@export var transition_camera: Camera3D
var can_interact: bool = true
var is_interacting: bool = false
var is_transitioning := false

@export_group("PickUp")
@export var is_multitool_key: bool = false
@export var is_part_of_tutorial: bool = false
@export var is_holdable: bool = false
@export var item_data: ItemData
@export var lore_data: LoreData
@export var pickup_message: String

@export_group("Knob")
@export var rotation_speed: float = 0.05

@export_group("Sound Effects")
var primary_audio_player: AudioStreamPlayer3D
var secondary_audio_player: AudioStreamPlayer3D
var tertiary_audio_player: AudioStreamPlayer3D
var array_audio_player: AudioStreamPlayer3D
@export var primary_se: AudioStream
@export var secondary_se: AudioStream
@export var tertiary_se: AudioStream
@export var array_sounds: Array[AudioStream] = []

@export_group("Quest Progress")
@export var quest_event_id: String = ""

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_setup_audio_players()
	if interaction_type != InteractionType.PICKUP or lore_data != null:
		return
	if is_part_of_tutorial and SaveManager.tutorial_puzzle_completed:
		if is_instance_valid(object_ref):
			object_ref.queue_free()
		return
	if is_multitool_key and (SaveManager.is_multitool_part_complete("open_multitool") or SaveManager.is_multitool_part_complete("pickup_multitool_key")):
		if is_instance_valid(object_ref):
			object_ref.queue_free()

func _setup_audio_players() -> void:
	if Engine.is_editor_hint():
		return
	if primary_se and not is_instance_valid(primary_audio_player):
		primary_audio_player = AudioStreamPlayer3D.new()
		primary_audio_player.stream = primary_se
		primary_audio_player.bus = "SFX"
		add_child(primary_audio_player)
	if secondary_se and not is_instance_valid(secondary_audio_player):
		secondary_audio_player = AudioStreamPlayer3D.new()
		secondary_audio_player.stream = secondary_se
		secondary_audio_player.bus = "SFX"
		add_child(secondary_audio_player)
	if tertiary_se and not is_instance_valid(tertiary_audio_player):
		tertiary_audio_player = AudioStreamPlayer3D.new()
		tertiary_audio_player.stream = tertiary_se
		tertiary_audio_player.bus = "SFX"
		add_child(tertiary_audio_player)
	if not array_sounds.is_empty() and not is_instance_valid(array_audio_player):
		array_audio_player = AudioStreamPlayer3D.new()
		add_child(array_audio_player)

func play_primary_se() -> void:
	if primary_audio_player:
		primary_audio_player.play()

func play_secondary_se() -> void:
	if secondary_audio_player:
		secondary_audio_player.play()

func play_tertiary_se() -> void:
	if tertiary_audio_player:
		tertiary_audio_player.play()

func random_array_se() -> void:
	if array_audio_player and not array_sounds.is_empty():
		array_audio_player.stream = array_sounds.pick_random()
		array_audio_player.play()

func record_quest_event() -> void:
	record_specific_quest_event(quest_event_id)

func record_specific_quest_event(event_id: String) -> void:
	if Engine.is_editor_hint() or event_id.is_empty():
		return
	QuestManager.record_event(event_id)

func is_locked_lore_reward() -> bool:
	var current: Node = self
	while is_instance_valid(current):
		if current.is_in_group("locked_lore_reward"):
			return true
		current = current.get_parent()
	if is_instance_valid(object_ref):
		current = object_ref
		while is_instance_valid(current):
			if current.is_in_group("locked_lore_reward"):
				return true
			current = current.get_parent()
	return false

func interact() -> void:
	if Engine.is_editor_hint() or not can_interact or is_locked_lore_reward():
		return
	if lore_data:
		play_primary_se()
		record_quest_event()
		_open_lore_viewer()
		return
	match interaction_type:
		InteractionType.PICKUP:
			if is_multitool_key:
				SaveManager.complete_multitool_part("pickup_multitool_key")
				if object_ref:
					object_ref.visible = false
			play_primary_se()
			if item_data:
				Notification.show_pickup_notification(item_data)
				Inventory.add_item(item_data)
			record_quest_event()
			can_interact = false
			queue_free()
		InteractionType.INSPECT:
			record_quest_event()
		InteractionType.UNLOCKABLE:
			pass

func _open_lore_viewer() -> void:
	var viewer := get_tree().get_first_node_in_group("lore_viewer")
	if viewer == null:
		viewer = load("res://src/2d/Scenes/Lore/LoreViewer.tscn").instantiate()
		get_tree().current_scene.add_child(viewer)
	viewer.open_lore(lore_data)

func transition(from: Camera3D, target: Camera3D) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	transition_camera.global_transform = from.global_transform
	transition_camera.make_current()
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(transition_camera, "global_transform", target.global_transform, 0.5)
	await tween.finished
	target.make_current()
	is_transitioning = false

func _unhandled_input(_event: InputEvent) -> void:
	if not is_interacting or is_transitioning:
		return

func _process(_delta: float) -> void:
	pass
