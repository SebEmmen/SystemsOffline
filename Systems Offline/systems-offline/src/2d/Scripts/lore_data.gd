class_name LoreData
extends Resource

@export_group("Lore Content")
@export var title: String = ""
@export var subtitle: String = ""
@export_multiline var body: String = ""
@export var is_recipe: bool = false

@export_group("Translation")
@export var requires_translation: bool = true
@export var alien_font: Font
