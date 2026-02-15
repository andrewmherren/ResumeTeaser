extends ColorRect

signal brick_broken(brick_id: String)

@export var brick_id: String = ""
@export var word: String = ""
@export var is_broken: bool = false

func setup(p_id: String, p_word: String, rect: Rect2, shade: float) -> void:
	brick_id = p_id
	word = p_word
	position = rect.position
	size = rect.size
	color = Color(shade, shade, shade, 1.0)
	visible = true
	is_broken = false

func break_brick() -> void:
	if is_broken:
		return
	is_broken = true
	visible = false
	brick_broken.emit(brick_id)
