extends Control

signal game_won

const BRICK_SCENE = preload("uid://cyoqd8pkejlds")

@export var playfield_size: Vector2 = Vector2(512, 512)
@export var ball_speed: float = 260.0
@export var paddle_width: float = 96.0
@export var paddle_height: float = 12.0
@export var paddle_y: float = 468.0
@export var ball_size: float = 10.0
@export var respawn_delay: float = 0.5
@export var respawn_angle_deg: float = -90.0
@export var respawn_angle_variance_deg: float = 20.0
@export var brick_top_padding: float = 0.0
@export var brick_text_padding: Vector2 = Vector2(12.0, 6.0)
@export var brick_gap: float = 10.0
@export var win_text: String = "YOU WIN"
@export var countdown_enabled: bool = true
@export var countdown_seconds: int = 3
@export var ball: ColorRect
@export var paddle: ColorRect
@export var bricks_root: Control
@export var word_layer: Control
@export var reveal_overlay: Control
@export var continue_button: Button
@export var back_button: Button
@export var win_label: Label

enum GameState {
	IDLE, ## Inactive - scene not visible or game not started
	COUNTDOWN, ## Counting down before play starts
	PLAYING, ## Active gameplay
	RESPAWNING, ## Ball missed, waiting to respawn
	WON ## Game won, showing end UI
}

var primary_screen: Node
var ball_velocity: Vector2 = Vector2(0.2, -1.0).normalized()
var bricks: Dictionary = {}
var bricks_remaining: int = 0
var current_state: GameState = GameState.IDLE
var last_mouse_viewport_pos: Vector2 = Vector2(256, 256)
var win_label_runtime: Label = null
var brick_labels: Dictionary = {}
var countdown_label: Label = null

func _ready() -> void:
	if ball == null or paddle == null or bricks_root == null or word_layer == null or reveal_overlay == null or continue_button == null or back_button == null:
		push_error("Breakout: Missing required exports. Please wire Ball, Paddle, Bricks, WordLayer, RevealOverlay, ContinueButton, and BackButton in the editor.")
		return

	randomize()
	
	size = playfield_size
	custom_minimum_size = playfield_size
	paddle.size = Vector2(paddle_width, paddle_height)
	ball.size = Vector2(ball_size, ball_size)
	continue_button.visible = false
	continue_button.text = "Replay"
	continue_button.pressed.connect(_on_replay_pressed)
	back_button.visible = false
	back_button.text = "Back"
	back_button.pressed.connect(_on_back_pressed)
	_position_end_buttons()
	if win_label != null:
		win_label.visible = false
	
	# Note: primary_screen is set by parent after _ready(), so don't check here
	
	_build_bricks()
	_reset_ball()
	# Start in IDLE state - will transition to COUNTDOWN when set_active() is called

func _transition_state(new_state: GameState) -> void:
	"""Transition to a new game state"""
	if new_state == current_state:
		return
	
	var old_state = current_state
	current_state = new_state
	
	# State exit actions
	match old_state:
		GameState.COUNTDOWN:
			if countdown_label != null:
				countdown_label.visible = false
		GameState.WON:
			# Clean up win UI when leaving won state
			if win_label != null:
				win_label.visible = false
			if win_label_runtime != null:
				win_label_runtime.queue_free()
				win_label_runtime = null
			continue_button.visible = false
			back_button.visible = false
	
	# State entry actions
	match new_state:
		GameState.IDLE:
			ball.visible = true
		GameState.COUNTDOWN:
			if countdown_enabled:
				_run_countdown()
			else:
				# Skip directly to playing if countdown disabled
				_transition_state(GameState.PLAYING)
		GameState.PLAYING:
			ball.visible = true
			_reset_ball()
		GameState.RESPAWNING:
			_run_respawn()
		GameState.WON:
			ball_velocity = Vector2.ZERO
			_show_win_ui()

func _run_countdown() -> void:
	"""Execute countdown sequence then transition to PLAYING"""
	ball.visible = false
	var label = _get_countdown_label()
	label.visible = true
	for i in range(countdown_seconds, 0, -1):
		label.text = str(i)
		await get_tree().create_timer(1.0).timeout
		if current_state != GameState.COUNTDOWN:
			# User changed state during countdown
			label.visible = false
			return
	label.visible = false
	_transition_state(GameState.PLAYING)

func _run_respawn() -> void:
	"""Execute respawn delay then transition back to PLAYING"""
	if respawn_delay > 0.0:
		await get_tree().create_timer(respawn_delay).timeout
	if current_state == GameState.RESPAWNING:
		_transition_state(GameState.PLAYING)

func _show_win_ui() -> void:
	"""Display win screen with continue/back buttons"""
	_position_end_buttons()
	continue_button.visible = true
	continue_button.disabled = false
	back_button.visible = true
	back_button.disabled = false
	if win_label != null:
		win_label.text = win_text
		win_label.visible = true
	elif win_label_runtime == null and continue_button.get_parent() != null:
		var label := Label.new()
		label.text = win_text
		label.position = Vector2.ZERO
		label.size = playfield_size
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		continue_button.get_parent().add_child(label)
		win_label_runtime = label

func _physics_process(delta: float) -> void:
	match current_state:
		GameState.IDLE:
			_update_paddle()
		GameState.COUNTDOWN:
			_update_paddle()
		GameState.PLAYING:
			_update_paddle()
			_update_ball(delta)
		GameState.RESPAWNING:
			_update_paddle()
		GameState.WON:
			_update_paddle()

func _update_paddle() -> void:
	var x = clamp(last_mouse_viewport_pos.x - (paddle_width * 0.5), 0.0, playfield_size.x - paddle_width)
	paddle.position = Vector2(x, paddle_y)

func _update_ball(delta: float) -> void:
	var ball_pos = ball.position + (ball_velocity * ball_speed * delta)
	var ball_rect = Rect2(ball_pos, ball.size)

	# Walls
	if ball_pos.x <= 0.0:
		ball_pos.x = 0.0
		ball_velocity.x = abs(ball_velocity.x)
	if ball_pos.x + ball.size.x >= playfield_size.x:
		ball_pos.x = playfield_size.x - ball.size.x
		ball_velocity.x = - abs(ball_velocity.x)
	var top_edge = max(0.0, brick_top_padding)
	if ball_pos.y <= top_edge:
		ball_pos.y = top_edge
		ball_velocity.y = abs(ball_velocity.y)
	if ball_pos.y > playfield_size.y:
		_handle_miss()
		return

	# Paddle
	var paddle_rect = Rect2(paddle.position, paddle.size)
	ball_rect.position = ball_pos
	if ball_velocity.y > 0.0 and ball_rect.intersects(paddle_rect):
		ball_pos.y = paddle.position.y - ball.size.y
		ball_velocity = _paddle_bounce(ball_pos)

	# Bricks
	ball_rect.position = ball_pos
	for brick_id in bricks.keys():
		var brick = bricks[brick_id]
		if brick.is_broken:
			continue
		var brick_rect = Rect2(brick.position, brick.size)
		if ball_rect.intersects(brick_rect):
			var overlap_x = min(ball_rect.end.x, brick_rect.end.x) - max(ball_rect.position.x, brick_rect.position.x)
			var overlap_y = min(ball_rect.end.y, brick_rect.end.y) - max(ball_rect.position.y, brick_rect.position.y)
			if overlap_x < overlap_y:
				ball_velocity.x *= -1.0
				if ball_rect.position.x < brick_rect.position.x:
					ball_pos.x = brick_rect.position.x - ball.size.x
				else:
					ball_pos.x = brick_rect.end.x
			else:
				ball_velocity.y *= -1.0
				if ball_rect.position.y < brick_rect.position.y:
					ball_pos.y = brick_rect.position.y - ball.size.y
				else:
					ball_pos.y = brick_rect.end.y
			_brick_broken(brick_id)
			break

	ball.position = ball_pos

func _handle_miss() -> void:
	if current_state == GameState.RESPAWNING:
		return
	_transition_state(GameState.RESPAWNING)

func set_active(active: bool) -> void:
	"""Enable or pause gameplay updates based on scene visibility."""
	if active:
		# Scene is now visible - start countdown if not already playing/won
		if current_state == GameState.IDLE:
			_transition_state(GameState.COUNTDOWN)
	else:
		# Scene is hidden - pause to IDLE state
		if current_state != GameState.WON:
			_transition_state(GameState.IDLE)

func _paddle_bounce(ball_pos: Vector2) -> Vector2:
	var ball_center_x = ball_pos.x + (ball.size.x * 0.5)
	var paddle_center_x = paddle.position.x + (paddle.size.x * 0.5)
	var hit_ratio = (ball_center_x - paddle_center_x) / (paddle.size.x * 0.5)
	var angle_deg: float
	if hit_ratio <= -0.6:
		angle_deg = -150.0
	elif hit_ratio <= -0.2:
		angle_deg = -135.0
	elif hit_ratio <= 0.2:
		angle_deg = -90.0
	elif hit_ratio <= 0.6:
		angle_deg = -45.0
	else:
		angle_deg = -30.0
	return Vector2.from_angle(deg_to_rad(angle_deg)).normalized()

func _brick_broken(brick_id: String) -> void:
	var brick = bricks[brick_id]
	brick.break_brick()
	if reveal_overlay.has_method("reveal_brick"):
		reveal_overlay.reveal_brick(brick_id)
	if brick_labels.has(brick_id):
		var labels = brick_labels[brick_id]
		if labels.has("word"):
			labels["word"].visible = false
		if labels.has("reveal"):
			labels["reveal"].visible = true
	bricks_remaining -= 1
	if bricks_remaining <= 0:
		_on_game_won()

func _on_game_won() -> void:
	_transition_state(GameState.WON)
	game_won.emit()

func _position_end_buttons() -> void:
	if continue_button == null or back_button == null:
		return
	var target_y = paddle_y - 80.0
	var button_size = continue_button.size
	if button_size == Vector2.ZERO:
		button_size = Vector2(120.0, 32.0)
	continue_button.size = button_size
	back_button.size = button_size
	var gap = 12.0
	var total_width = (button_size.x * 2.0) + gap
	var start_x = (playfield_size.x - total_width) * 0.5
	continue_button.position = Vector2(start_x, target_y)
	back_button.position = Vector2(start_x + button_size.x + gap, target_y)

func _on_replay_pressed() -> void:
	_reset_game()

func _on_back_pressed() -> void:
	if primary_screen != null:
		primary_screen.switch_to_scene(primary_screen.ActiveScene.SCENE_3D)

func handle_mouse_input(viewport_pos: Vector2) -> void:
	"""Receive mouse position updates from primary_screen"""
	last_mouse_viewport_pos = viewport_pos

func handle_mouse_click(viewport_pos: Vector2) -> void:
	"""Handle click events (for Continue button interaction)"""
	if continue_button.visible and Rect2(continue_button.position, continue_button.size).has_point(viewport_pos):
		_on_replay_pressed()
	elif back_button.visible and Rect2(back_button.position, back_button.size).has_point(viewport_pos):
		_on_back_pressed()

func _reset_ball() -> void:
	var angle = respawn_angle_deg + randf_range(-respawn_angle_variance_deg, respawn_angle_variance_deg)
	angle = clamp(angle, -170.0, -10.0)
	ball_velocity = Vector2.from_angle(deg_to_rad(angle)).normalized()
	ball.position = Vector2((playfield_size.x - ball.size.x) * 0.5, paddle_y - 30.0)
	ball.visible = true

func _reset_game() -> void:
	_build_bricks()
	_reset_ball()
	_transition_state(GameState.COUNTDOWN)

func _get_countdown_label() -> Label:
	if countdown_label != null:
		return countdown_label
	var label := Label.new()
	label.text = ""
	label.position = Vector2.ZERO
	label.size = playfield_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate = Color(0.95, 0.95, 0.95, 1)
	label.z_index = 5
	add_child(label)
	countdown_label = label
	return label

func _build_bricks() -> void:
	for child in bricks_root.get_children():
		child.queue_free()
	for child in word_layer.get_children():
		child.queue_free()
	bricks.clear()
	brick_labels.clear()

	var data = _default_bricks_data()
	var rows: Dictionary = {}
	for entry in data:
		var row_index: int = entry["row"]
		if not rows.has(row_index):
			rows[row_index] = []
		rows[row_index].append(entry)

	var row_indices = rows.keys()
	row_indices.sort()

	var font = word_layer.get_theme_font("font")
	var font_size = word_layer.get_theme_font_size("font_size")
	var default_text_size = Vector2(64.0, 20.0)
	var reveal_data: Dictionary = {}

	var current_y = brick_top_padding
	for row_index in row_indices:
		var entries: Array = rows[row_index]
		var word_sizes: Array = []
		var reveal_sizes: Array = []
		var brick_sizes: Array = []
		var row_text_height = 0.0
		for entry in entries:
			var word: String = entry["word"]
			var reveal_word: String = entry.get("reveal_word", word)
			var word_size = default_text_size
			var reveal_size = default_text_size
			if font != null:
				word_size = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
				word_size.y = font.get_height(font_size)
				reveal_size = font.get_string_size(reveal_word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
				reveal_size.y = font.get_height(font_size)
			word_sizes.append(word_size)
			reveal_sizes.append(reveal_size)
			var max_text_width = max(word_size.x, reveal_size.x)
			row_text_height = max(row_text_height, max(word_size.y, reveal_size.y))
			var brick_width = max(1.0, max_text_width + (brick_text_padding.x * 2.0))
			var brick_height = max(1.0, row_text_height + (brick_text_padding.y * 2.0))
			brick_sizes.append(Vector2(brick_width, brick_height))

		var row_height = row_text_height + max(0.0, brick_text_padding.y * 2.0)
		var total_brick_width = 0.0
		for brick_size in brick_sizes:
			total_brick_width += brick_size.x
		if brick_sizes.size() > 1:
			total_brick_width += brick_gap * float(brick_sizes.size() - 1)

		var start_x = (playfield_size.x - total_brick_width) * 0.5
		var x = start_x
		for i in range(entries.size()):
			var entry: Dictionary = entries[i]
			var brick_id: String = entry["id"]
			var word: String = entry["word"]
			var reveal_word: String = entry.get("reveal_word", word)
			var word_size = word_sizes[i]
			var reveal_size = reveal_sizes[i]
			var brick_size = brick_sizes[i]
			var brick_x = x
			var brick_width = brick_size.x
			var brick_height = brick_size.y
			var brick_y = current_y + ((row_height - brick_height) * 0.5)
			var rect = Rect2(Vector2(brick_x, brick_y), Vector2(brick_width, brick_height))
			var shade = float(entry.get("shade", 0.7))
			var brick = BRICK_SCENE.instantiate()
			brick.setup(brick_id, word, rect, shade)
			brick.brick_broken.connect(_on_brick_signal)
			bricks_root.add_child(brick)
			bricks[brick_id] = brick
			reveal_data[brick_id] = [rect]
			var text_y = current_y + ((row_height - word_size.y) * 0.5)
			var word_x = brick_x + ((brick_width - word_size.x) * 0.5)
			var word_rect = Rect2(Vector2(word_x, text_y), word_size)
			var word_label = _create_word_label(word, word_rect, 1, Color(0.0, 0.0, 0.0, 1.0))
			var reveal_y = current_y + ((row_height - reveal_size.y) * 0.5)
			var reveal_x = brick_x + ((brick_width - reveal_size.x) * 0.5)
			var reveal_rect = Rect2(Vector2(reveal_x, reveal_y), reveal_size)
			var reveal_label = _create_word_label(reveal_word, reveal_rect, 0, Color(0.95, 0.95, 0.95, 1))
			reveal_label.visible = false
			brick_labels[brick_id] = {"word": word_label, "reveal": reveal_label}
			x += brick_width + brick_gap

		current_y += row_height + brick_gap

	bricks_remaining = bricks.size()
	if reveal_overlay.has_method("setup"):
		reveal_overlay.setup(reveal_data)

func _on_brick_signal(_brick_id: String) -> void:
	# Signal kept for external hooks; internal flow handled directly.
	pass

func _create_word_label(word: String, rect: Rect2, layer_index: int, color: Color) -> Label:
	var label := Label.new()
	label.text = word
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.z_index = layer_index
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate = color
	word_layer.add_child(label)
	return label

func _default_bricks_data() -> Array:
	# Note: shade 0=black 1=white
	return [
		{"id": "b1", "word": "SYSTEM", "reveal_word": "SYSTEM", "shade": 1.0, "row": 0},
		{"id": "b2", "word": "ARCHITECT", "reveal_word": "ARCHITECT", "shade": 1.0, "row": 0},
		{"id": "b3", "word": "AWS", "reveal_word": "AWS", "shade": 1.0, "row": 0},
		{"id": "b4", "word": "SCALE", "reveal_word": "SCALE", "shade": 1.0, "row": 0},
		{"id": "b5", "word": "PRAGMATIST", "reveal_word": "PRAGMATIST", "shade": 1.0, "row": 1},
		{"id": "b6", "word": "GENERALIST", "reveal_word": "GENERALIST", "shade": 1.0, "row": 1},
		{"id": "b7", "word": "BUILDER", "reveal_word": "BUILDER", "shade": 1.0, "row": 1},
		{"id": "b8", "word": "MENTOR", "reveal_word": "MENTOR", "shade": 1.0, "row": 1},
		{"id": "b9", "word": "LEADER", "reveal_word": "LEADER", "shade": 1.0, "row": 2},
		{"id": "b10", "word": "COMPLEX", "reveal_word": "SIMPLE", "shade": 0.8, "row": 2},
		{"id": "b11", "word": "HARD", "reveal_word": "EASY", "shade": 0.8, "row": 2},
		{"id": "b12", "word": "START", "reveal_word": "END", "shade": 0.8, "row": 2}
	]
