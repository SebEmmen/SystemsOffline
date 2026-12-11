
extends CanvasLayer

const SAVE_PATH := "user://journal.json"
const TOTAL_PAGES := 20

@export var birds: Array[JournalBird] = [
	JournalBird.new(), JournalBird.new(), JournalBird.new(),
	JournalBird.new(), JournalBird.new(), JournalBird.new()
]

var left_bird_page: VBoxContainer
var right_bird_page: VBoxContainer

# --------------------------------------------------
# QUEST SCENES
# --------------------------------------------------

# Keep the original enum values for save compatibility.
enum JournalTab {
	BIRDS,
	DIARY,
	QUESTS,
	NOTES
}

# --------------------------------------------------
# NODE REFERENCES
# --------------------------------------------------

@onready var journal_ui: Control = $JournalUI

@onready var left_text: TextEdit = $JournalUI/CenterContainer/JournalBook/LeftPage/LeftText
@onready var right_text: TextEdit = $JournalUI/CenterContainer/JournalBook/RightPage/RightText

@onready var left_content: Control = $JournalUI/CenterContainer/JournalBook/LeftPage/LeftContent
@onready var right_content: Control = $JournalUI/CenterContainer/JournalBook/RightPage/RightContent

@onready var previous_button: Button = $JournalUI/CenterContainer/JournalBook/PreviousButton
@onready var next_button: Button = $JournalUI/CenterContainer/JournalBook/NextButton
@onready var close_button: Button = $JournalUI/CenterContainer/JournalBook/CloseButton

@onready var left_number: Label = $JournalUI/CenterContainer/JournalBook/LeftPage/LeftNumber
@onready var right_number: Label = $JournalUI/CenterContainer/JournalBook/RightPage/RightNumber

@onready var quests_tab: Button = $JournalUI/CenterContainer/JournalBook/TabBar/QuestsTab
@onready var diary_tab: Button = $JournalUI/CenterContainer/JournalBook/TabBar/DiaryTab
@onready var birds_tab: Button = $JournalUI/CenterContainer/JournalBook/TabBar/BirdsTab
@onready var notes_tab: Button = $JournalUI/CenterContainer/JournalBook/TabBar/NotesTab

@onready var hud: CanvasLayer = get_tree().current_scene.find_child(
	"HUD", true, false
)

# --------------------------------------------------
# DATA
# --------------------------------------------------

var pages: Array[String] = []


var diary_pages: Array[String] = []

var current_tab: JournalTab = JournalTab.NOTES
var current_spread: int = 0

var tab_spreads := {
	JournalTab.BIRDS: 0,
	JournalTab.DIARY: 0,
	JournalTab.QUESTS: 0,
	JournalTab.NOTES: 0
}

var is_open: bool = false
var updating_pages: bool = false
var _previous_arrow_color: Color
var _next_arrow_color: Color

var previous_mouse_mode: Input.MouseMode
var was_paused: bool = false


# --------------------------------------------------
# READY
# --------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	journal_ui.visible = false
	_previous_arrow_color = previous_button.modulate
	_next_arrow_color = next_button.modulate

	# Create the 20 editable notes pages.
	for i in range(TOTAL_PAGES):
		pages.append("")

	initialize_collections()
	load_journal()

	# Navigation buttons.
	previous_button.pressed.connect(previous_spread)
	next_button.pressed.connect(next_spread)
	close_button.pressed.connect(close_journal)

	# Bookmark buttons.
	quests_tab.pressed.connect(
		func(): switch_tab(JournalTab.QUESTS)
	)

	diary_tab.pressed.connect(
		func(): switch_tab(JournalTab.DIARY)
	)

	birds_tab.pressed.connect(
		func(): switch_tab(JournalTab.BIRDS)
	)

	notes_tab.pressed.connect(
		func(): switch_tab(JournalTab.NOTES)
	)
	
	QuestManager.progress_changed.connect(
		_on_quest_progress_changed
	)

	# Track changes to editable notes.
	left_text.text_changed.connect(save_current_pages)
	right_text.text_changed.connect(save_current_pages)

	style_handwriting(left_text)
	style_handwriting(right_text)
	align_quest_content(left_content, left_text)
	align_quest_content(right_content, right_text)

	birds.resize(6)
	for index in range(birds.size()):
		if birds[index] == null:
			birds[index] = JournalBird.new()
	left_bird_page = build_bird_page(left_text, 0)
	right_bird_page = build_bird_page(right_text, 3)

	update_tab_content()
	


# --------------------------------------------------
# INPUT
# --------------------------------------------------
func _input(event: InputEvent) -> void:
	var dev_options := get_node_or_null("/root/DevOptions")
	if dev_options != null and dev_options.call("is_menu_open") == true:
		return

	if event.is_action_pressed("journal") and not event.is_echo():
		if is_open:
			close_journal()
		else:
			open_journal()

		get_viewport().set_input_as_handled()

	elif event.is_action_pressed("ui_cancel") and is_open:
		close_journal()
		get_viewport().set_input_as_handled()


# --------------------------------------------------
# OPEN / CLOSE
# --------------------------------------------------

func open_journal() -> void:
	if is_open:
		return

	if hud:
		hud.hide()

	is_open = true

	previous_mouse_mode = Input.mouse_mode
	was_paused = get_tree().paused

	journal_ui.visible = true

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true

	# Open the Quests tab when there are unread updates.
	if QuestManager.has_unread_quests():
		current_tab = JournalTab.QUESTS
		current_spread = get_latest_quest_spread()

	update_tab_content()

	left_text.release_focus()
	right_text.release_focus()

func close_journal() -> void:
	if not is_open:
		return
		
	if hud:
		hud.show()

	if current_tab == JournalTab.NOTES:
		save_current_pages()

	tab_spreads[current_tab] = current_spread
	save_journal()

	left_text.release_focus()
	right_text.release_focus()

	is_open = false
	journal_ui.visible = false

	get_tree().paused = was_paused
	Input.mouse_mode = previous_mouse_mode


# --------------------------------------------------
# COLLECTION DATA
# --------------------------------------------------

func initialize_collections() -> void:
	diary_pages = [
		"Dialogue History\n\nPreviously heard conversations appear here.",
		"No dialogue recorded yet.",
		"Day 1\n\nShip systems are offline.",
		"Day 2\n\nCommunications remain unavailable."
	]


func get_active_pages() -> Array[String]:
	match current_tab:
		JournalTab.DIARY:
			return diary_pages

		JournalTab.NOTES:
			return pages

	return []




func get_max_spread() -> int:
	if current_tab == JournalTab.BIRDS:
		return 0
	if current_tab == JournalTab.QUESTS:
		return maxi(0, ceili(float(get_quest_page_ids().size()) / 2.0) - 1)
	return maxi(0, ceili(float(get_active_pages().size()) / 2.0) - 1)


# --------------------------------------------------
# TAB SWITCHING
# --------------------------------------------------

func switch_tab(new_tab: JournalTab) -> void:
	if current_tab == new_tab:
		return

	# Save notes before leaving the Notes tab.
	if current_tab == JournalTab.NOTES:
		save_current_pages()

	# Remember the previous tab's spread.
	tab_spreads[current_tab] = current_spread

	current_tab = new_tab

	if current_tab == JournalTab.QUESTS:
		current_spread = get_latest_quest_spread()
	else:
		current_spread = tab_spreads[current_tab]

	current_spread = clampi(
		current_spread,
		0,
		get_max_spread()
	)

	update_tab_content()
	save_journal()


func update_tab_content() -> void:
	var editable := current_tab == JournalTab.NOTES

	left_text.editable = editable
	right_text.editable = editable

	update_pages()
	update_tab_buttons()


func update_tab_buttons() -> void:
	quests_tab.button_pressed = current_tab == JournalTab.QUESTS
	diary_tab.button_pressed = current_tab == JournalTab.DIARY
	birds_tab.button_pressed = current_tab == JournalTab.BIRDS
	notes_tab.button_pressed = current_tab == JournalTab.NOTES


# --------------------------------------------------
# PAGE CONTENT
# --------------------------------------------------

func clear_content(container: Control) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()





func get_quest_page_ids() -> Array[String]:
	var result: Array[String] = ["main"]
	var completed: Array[String] = []
	for quest_id in QuestManager.get_visible_quests():
		if quest_id == "main":
			continue
		if QuestManager.is_quest_completed(quest_id):
			completed.append(quest_id)
		else:
			result.append(quest_id)
	result.append_array(completed)
	return result


func align_quest_content(content: Control, reference: Control) -> void:
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		content.set_anchor(side, reference.get_anchor(side))
		content.set_offset(side, reference.get_offset(side))


func get_latest_quest_spread() -> int:
	var ids := get_quest_page_ids()
	var index := ids.find(QuestManager.get_latest_unread_quest())
	return floori(float(index) / 2.0) if index >= 0 else 0


func show_quest_page() -> void:
	var ids := get_quest_page_ids()
	var first := current_spread * 2
	if first < ids.size():
		add_quest_to_page(ids[first], left_content)
	if first + 1 < ids.size():
		add_quest_to_page(ids[first + 1], right_content)


func mark_visible_quests_read() -> void:
	if current_tab != JournalTab.QUESTS:
		return
	var ids := get_quest_page_ids()
	var first := current_spread * 2
	for i in range(first, mini(first + 2, ids.size())):
		QuestManager.mark_quest_read(ids[i])


func update_quest_checkboxes(
	quest_page: Control,
	quest_id: String
) -> void:

	var objectives := quest_page.get_node(
		"MarginContainer/ScrollContainer/VBoxContainer/Objectives"
	) as VBoxContainer

	for objective_id in QuestManager.get_objective_ids(quest_id):

		if not QuestManager.is_objective_visible(
			quest_id, objective_id
		):
			continue

		var completed := QuestManager.is_objective_completed(
			quest_id, objective_id
		)

		var unread := (
			is_open
			and QuestManager.is_objective_unread(
				quest_id, objective_id
			)
		)

		var objective_text := QuestManager.get_objective_text(
			quest_id, objective_id
		)

		var label := RichTextLabel.new()

		label.bbcode_enabled = true
		label.fit_content = true
		label.scroll_active = false
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		# Preserve handwriting font.
		label.add_theme_font_override(
			"normal_font",
			left_text.get_theme_font("font")
		)

		label.add_theme_font_size_override(
			"normal_font_size", 23
		)

		# Completed objectives.
		if completed:
			objective_text = "[s]" + objective_text + "[/s]"
			objective_text = (
				"[color=#95836c]"
				+ objective_text
				+ "[/color]"
			)

		# Newly updated objectives.
		elif unread:
			objective_text = (
				"[color=#a05a20]"
				+ objective_text
				+ " *[/color]"
			)

		# Normal objectives.
		else:
			objective_text = (
				"[color=#493526]"
				+ objective_text
				+ "[/color]"
			)

		label.add_theme_color_override("default_color", Color("#493526"))
		label.add_theme_constant_override("line_separation", 0)
		label.text = "- " + objective_text

		objectives.add_child(label)


func build_bird_page(text_field: TextEdit, first_index: int) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	var theme_style := Theme.new()
	theme_style.default_font = text_field.get_theme_font("font")
	theme_style.default_font_size = 16
	theme_style.set_color("font_color", "Label", Color("#493526"))
	page.theme = theme_style
	text_field.get_parent().add_child(page)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		page.set_anchor(side, text_field.get_anchor(side))
		page.set_offset(side, text_field.get_offset(side))

	for index in range(first_index, first_index + 3):
		page.add_child(build_bird_entry(birds[index], index))
	return page


func build_bird_entry(bird: JournalBird, index: int) -> HBoxContainer:
	var entry := HBoxContainer.new()
	entry.size_flags_vertical = Control.SIZE_EXPAND_FILL
	entry.add_theme_constant_override("separation", 10)

	var photo := CenterContainer.new()
	photo.custom_minimum_size = Vector2(92, 82)
	photo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	entry.add_child(photo)

	var portrait := TextureRect.new()
	portrait.texture = bird.portrait
	portrait.custom_minimum_size = Vector2(92, 82)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.add_child(portrait)

	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", 0)
	entry.add_child(details)

	var heading := Label.new()
	heading.text = bird.bird_name if not bird.bird_name.is_empty() else "Bird %d" % (index + 1)
	heading.add_theme_font_size_override("font_size", 20)
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.tooltip_text = heading.text
	details.add_child(heading)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 8)
	details.add_child(columns)

	var middle := GridContainer.new()
	middle.columns = 2
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	middle.add_theme_constant_override("h_separation", 4)
	middle.add_theme_constant_override("v_separation", 1)
	columns.add_child(middle)
	add_bird_rating(middle, "Speed", bird.speed)
	add_bird_rating(middle, "Strength", bird.strength)
	add_bird_rating(middle, "Eyesight", bird.eyesight)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 1)
	columns.add_child(right)

	var right_ratings := GridContainer.new()
	right_ratings.columns = 2
	right_ratings.add_theme_constant_override("h_separation", 4)
	right_ratings.add_theme_constant_override("v_separation", 1)
	right.add_child(right_ratings)
	add_bird_rating(right_ratings, "Camouflage", bird.camouflage)
	add_bird_rating(right_ratings, "Wingspan", bird.Wingspan)

	var food := Label.new()
	food.text = "Diet: " + bird.Diet
	food.add_theme_font_size_override("font_size", 14)
	food.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	food.tooltip_text = food.text
	right.add_child(food)

	return entry


func add_bird_rating(grid: GridContainer, caption: String, rating: int) -> void:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 13)
	grid.add_child(label)

	var bar := HBoxContainer.new()
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_constant_override("separation", 2)
	bar.tooltip_text = "%s: %d / 5" % [caption, rating]
	grid.add_child(bar)
	for index in range(5):
		var segment := ColorRect.new()
		segment.custom_minimum_size = Vector2(6, 5)
		segment.color = Color("#765333") if index < rating else Color("#c8b18f")
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(segment)


func update_pages() -> void:
	updating_pages = true
	var show_birds := current_tab == JournalTab.BIRDS
	left_bird_page.visible = show_birds
	right_bird_page.visible = show_birds

	# Remove content from the previous spread.
	clear_content(left_content)
	clear_content(right_content)

	# ----------------------------------------------
	# QUESTS: Scene-based pages
	# ----------------------------------------------

	if current_tab == JournalTab.QUESTS:
		left_text.visible = false
		right_text.visible = false

		left_content.visible = true
		right_content.visible = true

		show_quest_page()
		
		if is_open:
			mark_visible_quests_read()

		left_number.text = str(current_spread * 2 + 1)
		right_number.text = str(current_spread * 2 + 2)

		update_navigation_buttons()

		updating_pages = false
		return

	# ----------------------------------------------
	# BIRDS: Illustrated spread
	# ----------------------------------------------

	left_content.visible = false
	right_content.visible = false

	left_text.visible = not show_birds
	right_text.visible = not show_birds
	if show_birds:
		left_number.text = "1"
		right_number.text = "2"
		update_navigation_buttons()
		updating_pages = false
		return

	# DIARY / NOTES: Text-based pages.

	var collection := get_active_pages()

	var left_index := current_spread * 2
	var right_index := left_index + 1

	left_text.text = ""
	right_text.text = ""

	if left_index < collection.size():
		left_text.text = collection[left_index]

	if right_index < collection.size():
		right_text.text = collection[right_index]

	left_number.text = str(left_index + 1)
	right_number.text = str(right_index + 1)

	update_navigation_buttons()

	left_text.scroll_vertical = 0
	right_text.scroll_vertical = 0

	updating_pages = false


# --------------------------------------------------
# NOTES SAVING
# --------------------------------------------------

func save_current_pages() -> void:
	# Only the Notes tab may modify saved pages.
	if current_tab != JournalTab.NOTES:
		return

	if updating_pages:
		return

	var left_index := current_spread * 2
	var right_index := left_index + 1

	if left_index < pages.size():
		pages[left_index] = left_text.text

	if right_index < pages.size():
		pages[right_index] = right_text.text


# --------------------------------------------------
# PAGE NAVIGATION
# --------------------------------------------------

func next_spread() -> void:
	if current_spread >= get_max_spread():
		return

	if current_tab == JournalTab.NOTES:
		save_current_pages()

	current_spread += 1
	tab_spreads[current_tab] = current_spread

	update_pages()


func previous_spread() -> void:
	if current_spread <= 0:
		return

	if current_tab == JournalTab.NOTES:
		save_current_pages()

	current_spread -= 1
	tab_spreads[current_tab] = current_spread

	update_pages()


# --------------------------------------------------
# SAVE
# --------------------------------------------------

func save_journal() -> void:
	var data := {
		"pages": pages,
		"current_spread": tab_spreads[JournalTab.NOTES],
		"current_tab": current_tab,
		"tab_spreads": {
			"birds": tab_spreads[JournalTab.BIRDS],
			"diary": tab_spreads[JournalTab.DIARY],
			"quests": tab_spreads[JournalTab.QUESTS],
			"notes": tab_spreads[JournalTab.NOTES]
		}
	}

	var file := FileAccess.open(
		SAVE_PATH,
		FileAccess.WRITE
	)

	if file == null:
		push_error("Journal: Failed to save journal.")
		return

	file.store_string(JSON.stringify(data, "\t"))
	file.close()

	#print("Journal saved!")


# --------------------------------------------------
# LOAD
# --------------------------------------------------

func load_journal() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file := FileAccess.open(
		SAVE_PATH,
		FileAccess.READ
	)

	if file == null:
		push_error("Journal: Failed to load journal.")
		return

	var data = JSON.parse_string(file.get_as_text())
	file.close()

	if not data is Dictionary:
		push_warning("Journal: Invalid save data.")
		return

	# Restore existing notes.
	var saved_pages = data.get("pages", [])

	if saved_pages is Array:
		for i in range(mini(saved_pages.size(), TOTAL_PAGES)):
			pages[i] = str(saved_pages[i])

	# Support older journal saves.
	var old_spread := int(
		data.get("current_spread", 0)
	)

	var saved_spreads = data.get("tab_spreads", {})

	if saved_spreads is Dictionary:
		tab_spreads[JournalTab.BIRDS] = int(
			saved_spreads.get("birds", 0)
		)

		tab_spreads[JournalTab.DIARY] = int(
			saved_spreads.get("diary", 0)
		)

		tab_spreads[JournalTab.QUESTS] = int(
			saved_spreads.get("quests", 0)
		)

		tab_spreads[JournalTab.NOTES] = int(
			saved_spreads.get("notes", old_spread)
		)

	current_tab = JournalTab.NOTES

	var saved_tab := int(
		data.get("current_tab", JournalTab.NOTES)
	)

	if saved_tab >= JournalTab.BIRDS and saved_tab <= JournalTab.NOTES:
		current_tab = saved_tab as JournalTab

	current_spread = tab_spreads[current_tab]

	current_spread = clampi(
		current_spread,
		0,
		get_max_spread()
	)

	tab_spreads[current_tab] = current_spread

	#print("Journal loaded!")


# --------------------------------------------------
# HANDWRITING STYLE
# --------------------------------------------------

func style_handwriting(text_edit: TextEdit) -> void:
	var font := load(
		"res://src/2d/Assets/Journal/Font/Caveat-Regular.ttf"
	) as Font

	if font:
		text_edit.add_theme_font_override("font", font)

	text_edit.add_theme_font_size_override(
		"font_size",
		26
	)

	text_edit.add_theme_color_override(
		"font_color",
		Color("#493526")
	)

	text_edit.add_theme_color_override(
		"caret_color",
		Color("#493526")
	)

	text_edit.add_theme_constant_override(
		"line_spacing",
		6
	)

	var empty := StyleBoxEmpty.new()

	text_edit.add_theme_stylebox_override(
		"normal",
		empty
	)

	text_edit.add_theme_stylebox_override(
		"focus",
		empty
	)

	text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_edit.scroll_smooth = true
	text_edit.minimap_draw = false

func update_navigation_buttons() -> void:
	var has_previous := current_spread > 0
	var has_next := current_spread < get_max_spread()

	previous_button.visible = has_previous
	previous_button.disabled = not has_previous

	next_button.visible = has_next
	next_button.disabled = not has_next
	previous_button.modulate = _previous_arrow_color
	next_button.modulate = _next_arrow_color
	previous_button.tooltip_text = "Previous pages"
	next_button.tooltip_text = "Next pages"
	if current_tab == JournalTab.QUESTS:
		var ids := get_quest_page_ids()
		for quest_id in QuestManager.get_unread_quests():
			var index := ids.find(quest_id)
			if index < 0:
				continue
			var spread := floori(float(index) / 2.0)
			if spread < current_spread:
				previous_button.modulate = Color("#e8ae55")
				previous_button.tooltip_text = "Unread quest on previous pages"
			elif spread > current_spread:
				next_button.modulate = Color("#e8ae55")
				next_button.tooltip_text = "Unread quest on later pages"
	
func _on_quest_progress_changed() -> void:
	if updating_pages:
		return

	if current_tab != JournalTab.QUESTS:
		return

	current_spread = clampi(
		current_spread,
		0,
		get_max_spread()
	)

	tab_spreads[current_tab] = current_spread

	update_pages()
	
	
	

func add_quest_to_page(quest_id: String, container: Control) -> void:
	var quest_page := Control.new()
	quest_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_page.clip_contents = true
	var page_theme := Theme.new()
	page_theme.default_font = left_text.get_theme_font("font")
	page_theme.default_font_size = 23
	page_theme.set_color("font_color", "Label", Color("#493526"))
	quest_page.theme = page_theme
	container.add_child(quest_page)
	quest_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.name = "MarginContainer"
	quest_page.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Keep long quest pages inside the physical book.
	var scroll := ScrollContainer.new()
	scroll.name = "ScrollContainer"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.name = "VBoxContainer"
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 7)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(vbox)

	var title := Label.new()
	title.text = QuestManager.get_quest_title(quest_id)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 30)
	vbox.add_child(title)

	var status := Label.new()
	status.add_theme_font_size_override("font_size", 18)
	if QuestManager.is_quest_completed(quest_id):
		status.text = "Quest completed"
		status.add_theme_color_override("font_color", Color("#65764B"))
	elif is_open and QuestManager.is_quest_unread(quest_id):
		title.add_theme_color_override("font_color", Color("#a05a20"))
		status.text = "New journal entry"
		status.add_theme_color_override("font_color", Color("#a05a20"))
	else:
		status.text = "In progress"
		status.add_theme_color_override("font_color", Color("#6B5943"))
	vbox.add_child(status)
	vbox.add_child(HSeparator.new())

	var description := Label.new()
	description.text = QuestManager.get_quest_description(quest_id)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(description)

	var objectives := VBoxContainer.new()
	objectives.name = "Objectives"
	objectives.add_theme_constant_override("separation", 4)
	objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(objectives)
	update_quest_checkboxes(quest_page, quest_id)

	_fit_quest_page.call_deferred(scroll, vbox, title, status, description, objectives)


func _fit_quest_page(page_id: int) -> void:
	if not is_instance_id_valid(page_id):
		return

	var quest_page := instance_from_id(page_id) as Control

	if not _is_quest_page_valid(quest_page):
		return

	var scroll := quest_page.get_node_or_null(
		"MarginContainer/ScrollContainer"
	) as ScrollContainer

	if not is_instance_valid(scroll):
		return

	var vbox := scroll.get_node_or_null(
		"VBoxContainer"
	) as VBoxContainer

	if not is_instance_valid(vbox):
		return

	if vbox.get_child_count() < 5:
		return

	var title := vbox.get_child(0) as Label
	var status := vbox.get_child(1) as Label
	var description := vbox.get_child(3) as Label
	var objectives := vbox.get_node_or_null(
		"Objectives"
	) as VBoxContainer

	if not title or not status or not description or not objectives:
		return

	# Try progressively smaller fonts.
	# Keep scrolling as a fallback.
	for body_size in range(23, 19, -1):
		if not _is_quest_page_valid(quest_page):
			return

		title.add_theme_font_size_override(
			"font_size", body_size + 7
		)

		status.add_theme_font_size_override(
			"font_size", body_size - 5
		)

		description.add_theme_font_size_override(
			"font_size", body_size
		)

		for objective in objectives.get_children():
			objective.add_theme_font_size_override(
				"normal_font_size", body_size
			)

		# Wait for the container layout to update.
		await get_tree().process_frame

		if not _is_quest_page_valid(quest_page):
			return

		await get_tree().process_frame

		if not _is_quest_page_valid(quest_page):
			return

		if vbox.get_combined_minimum_size().y <= scroll.size.y:
			return


func _is_quest_page_valid(page: Variant) -> bool:
	if not is_instance_valid(page):
		return false

	if not page is Control:
		return false

	if page.is_queued_for_deletion():
		return false

	if not page.is_inside_tree():
		return false

	if not page.is_visible_in_tree():
		return false

	return true


# --------------------------------------------------
# CLEANUP
# --------------------------------------------------

func _exit_tree() -> void:
	if is_open and current_tab == JournalTab.NOTES:
		save_current_pages()

	tab_spreads[current_tab] = current_spread
	save_journal()
