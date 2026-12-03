class_name LoreViewer
extends CanvasLayer

## Reusable full-screen lore overlay that displays LoreData over Lore_box_layout_4.png.

const LORE_TEXTURE := preload("res://src/2d/Assets/Lore_box_layout_4.png")
const RECIPE_TEXTURE := preload("res://src/2d/Assets/Lore_box_layout_2.png")

@onready var background: TextureRect = $MarginContainer/AspectRatioContainer/Background
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var body_text: RichTextLabel = %BodyText
@onready var close_button: Button = %CloseButton

var is_open: bool = false
var was_paused: bool = false
var previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _hud_node: CanvasItem = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("lore_viewer")
	visible = false
	close_button.pressed.connect(close_lore)


func open_lore(data: LoreData) -> void:
	if is_open or data == null:
		return

	_apply_layout(data.is_recipe)
	title_label.text = data.title
	subtitle_label.text = data.subtitle
	body_text.text = data.body
	body_text.scroll_to_line(0)

	was_paused = get_tree().paused
	previous_mouse_mode = Input.mouse_mode

	var scene_root := get_tree().current_scene
	if scene_root:
		_hud_node = scene_root.find_child("HUD", true, false) as CanvasItem
		if _hud_node:
			_hud_node.hide()

	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("disable_controls"):
		player.disable_controls()

	is_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_lore() -> void:
	if not is_open:
		return

	is_open = false
	visible = false
	get_tree().paused = was_paused

	if _hud_node and is_instance_valid(_hud_node):
		_hud_node.show()
	_hud_node = null

	# Wait one frame so pressing [E] to close doesn't immediately re-trigger raycast interaction.
	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("enable_controls"):
		player.enable_controls()
	else:
		Input.mouse_mode = previous_mouse_mode


func _input(event: InputEvent) -> void:
	if not is_open:
		return

	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close_lore()


func _apply_layout(is_recipe: bool) -> void:
	background.texture = RECIPE_TEXTURE if is_recipe else LORE_TEXTURE
	subtitle_label.visible = not is_recipe

	if is_recipe:
		_set_anchors(title_label, 0.245, 0.088, 0.725, 0.19)
		_set_anchors(body_text, 0.085, 0.25, 0.915, 0.91)
	else:
		_set_anchors(title_label, 0.175, 0.082, 0.515, 0.14)
		_set_anchors(body_text, 0.085, 0.35, 0.915, 0.91)


func _set_anchors(ctrl: Control, left: float, top: float, right: float, bottom: float) -> void:
	ctrl.anchor_left = left
	ctrl.anchor_top = top
	ctrl.anchor_right = right
	ctrl.anchor_bottom = bottom
