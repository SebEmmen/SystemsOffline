
extends CanvasLayer

var frozen_frame: TextureRect


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	frozen_frame = TextureRect.new()

	add_child(frozen_frame)

	frozen_frame.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	frozen_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frozen_frame.stretch_mode = TextureRect.STRETCH_SCALE
	frozen_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	frozen_frame.hide()


func capture_frame() -> void:
	frozen_frame.hide()

	await RenderingServer.frame_post_draw

	var image: Image = get_viewport().get_texture().get_image()

	if image == null or image.is_empty():
		return

	frozen_frame.texture = ImageTexture.create_from_image(image)

	frozen_frame.show()


func release_frame() -> void:
	await RenderingServer.frame_post_draw

	frozen_frame.hide()
	frozen_frame.texture = null
