extends ColorRect

signal brick_broken(brick_id: String)

const DEFAULT_SHADE: float = 1.0 # 0=black, 1=white

@export var brick_id: String = ""
@export var word: String = ""
@export var reveal_word: String = ""
@export var is_broken: bool = false

func setup(p_id: String, p_word: String, p_reveal_word: String, rect: Rect2, shade: float = DEFAULT_SHADE) -> void:
	brick_id = p_id
	word = p_word
	reveal_word = p_reveal_word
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
