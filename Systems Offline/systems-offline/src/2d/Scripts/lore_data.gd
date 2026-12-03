class_name LoreData
extends Resource

## Reusable data container for a single in-game lore entry displayed on LoreViewer.
@export var title: String = ""
@export var subtitle: String = ""
@export_multiline var body: String = ""
@export var is_recipe: bool = false
