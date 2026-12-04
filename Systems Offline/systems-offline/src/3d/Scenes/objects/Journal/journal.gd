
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

const MAIN_QUEST = preload(
	"res://src/2d/Scenes/JournalPages/Quests/MainQuest.tscn"
)

const TUTORIAL_QUEST = preload(
	"res://src/2d/Scenes/JournalPages/Quests/TutorialQuest.tscn"
)

const ELEVATOR_QUEST = preload(
	"res://src/2d/Scenes/JournalPages/Quests/ElevatorQuest.tscn"
)

const COMMUNICATIONS_QUEST = preload(
	"res://src/2d/Scenes/JournalPages/Quests/CommunicationsQuest.tscn"
)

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

var quest_scene_lookup: Dictionary = {
	"main": MAIN_QUEST,
	"tutorial": TUTORIAL_QUEST,
	"elevator": ELEVATOR_QUEST,
	"communications": COMMUNICATIONS_QUEST
}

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

var previous_mouse_mode: Input.MouseMode
var was_paused: bool = false


# --------------------------------------------------
# READY
# --------------------------------------------------

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	journal_ui.visible = false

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
		current_spread = 0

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
		var completed_count: int = QuestManager.get_completed_quests().size()

		# Spread 0 is Main + Active.
		# Every additional spread contains two completed quests.
		return ceili(float(completed_count) / 2.0)

	return maxi(
		0,
		(get_active_pages().size() - 1) / 2
	)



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
		current_spread = 0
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





func show_quest_page() -> void:
	clear_content(left_content)
	clear_content(right_content)

	var completed_quests: Array[String] = QuestManager.get_completed_quests()

	if current_spread == 0:
		# Page 1: Main Quest (always visible).
		add_quest_to_page("main", left_content)

		# Page 2: Current active side quest.
		var active_quest: String = QuestManager.get_active_quest()

		if active_quest != "" and active_quest != "main":
			if not QuestManager.is_quest_completed(active_quest):
				add_quest_to_page(active_quest, right_content)

	else:
		# Pages 3 onward: Completed quests.
		var first_index: int = (current_spread - 1) * 2
		var second_index: int = first_index + 1

		if first_index < completed_quests.size():
			add_quest_to_page(
				completed_quests[first_index],
				left_content
			)

		if second_index < completed_quests.size():
			add_quest_to_page(
				completed_quests[second_index],
				right_content
			)


func mark_visible_quests_read() -> void:
	if current_tab != JournalTab.QUESTS:
		return

	if current_spread == 0:
		# Main quest is displayed on the left page.
		QuestManager.mark_quest_read("main")

		# Active quest is displayed on the right page.
		var active_quest: String = QuestManager.get_active_quest()

		if active_quest != "" and active_quest != "main":
			QuestManager.mark_quest_read(active_quest)

	else:
		# Completed quests appear on later spreads.
		var completed_quests: Array[String] = QuestManager.get_completed_quests()
		var first_index: int = (current_spread - 1) * 2

		for i in range(first_index, mini(first_index + 2, completed_quests.size())):
			QuestManager.mark_quest_read(completed_quests[i])



func update_quest_checkboxes(
	quest_page: Control,
	quest_id: String
) -> void:
	var objectives_node := quest_page.get_node_or_null(
		"MarginContainer/VBoxContainer/Objectives"
	)

	if objectives_node == null:
		push_warning("Quest objectives container missing: " + quest_id)
		return

	var objective_ids := QuestManager.get_objective_ids(quest_id)

	for i in range(objective_ids.size()):
		var checkbox := objectives_node.get_node_or_null(
			"Objective" + str(i + 1)
		) as CheckBox

		if checkbox == null:
			continue

		var objective_id := objective_ids[i]

		# Decide whether the player can see this objective.
		checkbox.visible = QuestManager.is_objective_visible(
			quest_id,
			objective_id
		)

		# Display progress without allowing manual completion.
		checkbox.button_pressed = QuestManager.is_objective_completed(
			quest_id,
			objective_id
		)

		checkbox.disabled = true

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
		current_tab = saved_tab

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
	
func _on_quest_progress_changed() -> void:
	if current_tab != JournalTab.QUESTS:
		return

	current_spread = clampi(
		current_spread,
		0,
		get_max_spread()
	)

	tab_spreads[current_tab] = current_spread
	update_pages()
	
	
	

func add_quest_to_page(
	quest_id: String,
	container: Control
) -> void:
	if not quest_scene_lookup.has(quest_id):
		push_warning("No quest scene found for: " + quest_id)
		return

	var quest_scene: PackedScene = quest_scene_lookup[quest_id]
	var quest_page: Control = quest_scene.instantiate()

	container.add_child(quest_page)

	quest_page.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	update_quest_checkboxes(quest_page, quest_id)
	
# --------------------------------------------------
# CLEANUP
# --------------------------------------------------

func _exit_tree() -> void:
	if is_open and current_tab == JournalTab.NOTES:
		save_current_pages()

	tab_spreads[current_tab] = current_spread
	save_journal()
