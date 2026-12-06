class_name LoreViewer
extends CanvasLayer

const LORE_TEXTURE := preload("res://src/2d/Assets/Lore_box_layout_4.png")
const RECIPE_TEXTURE := preload("res://src/2d/Assets/Lore_box_layout_2.png")

@export_group("Translation")
@export var default_alien_font: Font

@export_group("Font Sizes")
@export var human_title_size: int = 22
@export var human_subtitle_size: int = 20
@export var human_body_size: int = 18

@export var alien_title_size: int = 24
@export var alien_subtitle_size: int = 22
@export var alien_body_size: int = 22

@export var minimum_header_size: int = 10


@onready var background: TextureRect = $MarginContainer/AspectRatioContainer/Background
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var body_text: RichTextLabel = %BodyText
@onready var close_button: Button = %CloseButton

var is_open: bool = false
var was_paused: bool = false
var previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _hud_node: CanvasItem = null

# Translation variables
var _current_lore: LoreData

var _human_title_font: Font
var _human_subtitle_font: Font
var _human_body_font: Font
var _human_body_bbcode: bool

var _body_font_names: Array[String] = [
	"normal_font",
	"bold_font",
	"italics_font",
	"bold_italics_font",
	"mono_font"
]

var _original_body_fonts: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("lore_viewer")
	visible = false

	close_button.pressed.connect(close_lore)

	# Store the original fonts.
	_human_title_font = title_label.get_theme_font("font")
	_human_subtitle_font = subtitle_label.get_theme_font("font")
	_human_body_font = body_text.get_theme_font("normal_font")
	_human_body_bbcode = body_text.bbcode_enabled

	for font_name in _body_font_names:
		_original_body_fonts[font_name] = body_text.get_theme_font(
			font_name
		)

	SaveManager.multitool_part_completed.connect(
		_on_multitool_part_completed
	)


# ---------------------------------
# OPEN LORE
# ---------------------------------

func open_lore(data: LoreData) -> void:
	if is_open or data == null:
		return

	_current_lore = data

	_apply_layout(data.is_recipe)
	_update_translation()

	body_text.scroll_to_line(0)

	was_paused = get_tree().paused
	previous_mouse_mode = Input.mouse_mode

	var scene_root := get_tree().current_scene

	if scene_root:
		_hud_node = scene_root.find_child(
			"HUD", true, false
		) as CanvasItem

		if _hud_node:
			_hud_node.hide()

	var player := get_tree().get_first_node_in_group("player")

	if player and player.has_method("disable_controls"):
		player.disable_controls()

	is_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# ---------------------------------
# TRANSLATION
# ---------------------------------

func _update_translation() -> void:
	if _current_lore == null:
		return

	var translated: bool = (
		not _current_lore.requires_translation
		or SaveManager.can_translate()
	)

	if translated:
		_display_human_text()
	else:
		_display_alien_text()

	_fit_lore_headers()


func _display_human_text() -> void:
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	body_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Keep the rest of your existing function.
	# Restore the original fonts.
	title_label.add_theme_font_override(
		"font", _human_title_font
	)

	subtitle_label.add_theme_font_override(
		"font", _human_subtitle_font
	)
	
	title_label.add_theme_font_size_override(
	"font_size", human_title_size
	)

	subtitle_label.add_theme_font_size_override(
		"font_size", human_subtitle_size
	)

	body_text.add_theme_font_size_override(
		"normal_font_size", human_body_size
	)

	for font_name in _body_font_names:
		body_text.add_theme_font_override(
			font_name,
			_original_body_fonts[font_name]
		)

	body_text.bbcode_enabled = _human_body_bbcode

	# Restore the original text.
	title_label.text = _current_lore.title
	subtitle_label.text = _current_lore.subtitle
	body_text.text = _current_lore.body


func _display_alien_text() -> void:
	title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	body_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY

	# Keep the rest of your existing function.
	var font: Font = _current_lore.alien_font

	if font == null:
		font = default_alien_font

	if font == null:
		push_warning("LoreViewer: No alien font assigned!")

		title_label.text = "???"
		subtitle_label.text = "???"
		body_text.text = "Translation unavailable."
		return

	# Apply the alien font to all text.
	title_label.add_theme_font_override("font", font)
	subtitle_label.add_theme_font_override("font", font)
	title_label.add_theme_font_size_override(
	"font_size", alien_title_size
)

	subtitle_label.add_theme_font_size_override(
		"font_size", alien_subtitle_size
	)

	body_text.add_theme_font_size_override(
		"normal_font_size", alien_body_size
	)

	for font_name in _body_font_names:
		body_text.add_theme_font_override(
			font_name, font
		)

	# Remove BBCode formatting before converting.
	var plain_body: String = _current_lore.body

	if _human_body_bbcode:
		body_text.bbcode_enabled = true
		body_text.text = _current_lore.body
		plain_body = body_text.get_parsed_text()

	body_text.bbcode_enabled = false

	# Convert the displayed text to alien formatting.
	title_label.text = _convert_to_alien(
		_current_lore.title
	)

	subtitle_label.text = _convert_to_alien(
		_current_lore.subtitle
	)

	body_text.text = _convert_to_alien(plain_body)


func _convert_to_alien(text: String) -> String:
	var result := text.to_lower()

	# Remove spaces and tabs.
	result = result.replace(" ", "")
	result = result.replace("\t", "")

	# Preserve paragraph breaks.
	return result


func _on_multitool_part_completed(part_id: String) -> void:
	if part_id not in [
		"pickup_multitool",
		"comms_upgrade"
	]:
		return

	if is_open:
		_update_translation()


# ---------------------------------
# CLOSE LORE
# ---------------------------------

func close_lore() -> void:
	if not is_open:
		return

	is_open = false
	visible = false
	_current_lore = null

	get_tree().paused = was_paused

	if _hud_node and is_instance_valid(_hud_node):
		_hud_node.show()

	_hud_node = null

	# Prevent the same input from reopening the lore.
	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player")

	if player and player.has_method("enable_controls"):
		player.enable_controls()
	else:
		Input.mouse_mode = previous_mouse_mode


func _input(event: InputEvent) -> void:
	if not is_open:
		return

	if event.is_action_pressed("ui_cancel") \
	or event.is_action_pressed("interact"):

		get_viewport().set_input_as_handled()
		close_lore()


# ---------------------------------
# LAYOUT
# ---------------------------------

func _fit_header(label: Label, preferred_size: int) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	var font: Font = label.get_theme_font("font")
	var font_size: int = preferred_size

	var available_width: float = label.size.x - 12.0
	var available_height: float = label.size.y - 4.0

	while font_size > minimum_header_size:
		var text_width: float = font.get_string_size(
			label.text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size
		).x

		var text_height: float = font.get_height(font_size)

		if (
			text_width <= available_width
			and text_height <= available_height
		):
			break

		font_size -= 1

	label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	label.clip_text = true

func _fit_lore_headers() -> void:
	await get_tree().process_frame

	if _current_lore == null:
		return

	var translated: bool = (
		not _current_lore.requires_translation
		or SaveManager.can_translate()
	)

	if translated:
		_fit_header(title_label, human_title_size)
		_fit_header(subtitle_label, human_subtitle_size)
	else:
		_fit_header(title_label, alien_title_size)
		_fit_header(subtitle_label, alien_subtitle_size)

func _apply_layout(is_recipe: bool) -> void:
	background.texture = RECIPE_TEXTURE if is_recipe else LORE_TEXTURE
	subtitle_label.visible = not is_recipe

	if is_recipe:
		_set_anchors(title_label, 0.245, 0.088, 0.725, 0.19)
		_set_anchors(body_text, 0.085, 0.25, 0.915, 0.91)
	else:
		_set_anchors(title_label, 0.175, 0.082, 0.515, 0.14)
		_set_anchors(body_text, 0.085, 0.35, 0.915, 0.91)


func _set_anchors(
	ctrl: Control,
	left: float,
	top: float,
	right: float,
	bottom: float
) -> void:

	ctrl.anchor_left = left
	ctrl.anchor_top = top
	ctrl.anchor_right = right
	ctrl.anchor_bottom = bottom
