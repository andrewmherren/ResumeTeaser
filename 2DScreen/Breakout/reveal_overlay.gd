extends Control

class_name RevealOverlay

@export var overlay_color: Color = Color(0, 0, 0, 0.85)
@export var reveal_duration: float = 0.25
@export var overlay_y_offset: float = 5.0

var reveal_blocks: Dictionary = {}

func setup(reveal_data: Dictionary) -> void:
	for child in get_children():
		child.queue_free()
	reveal_blocks.clear()
	for brick_id in reveal_data.keys():
		var blocks: Array = []
		var rects: Array = reveal_data[brick_id]
		for rect in rects:
			var block := ColorRect.new()
			block.color = overlay_color
			block.position = rect.position + Vector2(0.0, overlay_y_offset)
			block.size = Vector2(rect.size.x, max(0.0, rect.size.y - overlay_y_offset))
			block.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(block)
			blocks.append(block)
		reveal_blocks[brick_id] = blocks

func reveal_brick(brick_id: String) -> void:
	if not reveal_blocks.has(brick_id):
		return
	var blocks: Array = reveal_blocks[brick_id]
	for block in blocks:
		var tween := create_tween()
		tween.tween_property(block, "modulate:a", 0.0, reveal_duration)
		tween.tween_callback(Callable(block, "queue_free"))
	reveal_blocks.erase(brick_id)
