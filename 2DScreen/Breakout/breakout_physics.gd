## Handles ball physics, collision detection, and paddle interaction
class_name BreakoutPhysics

# Physics parameters
var playfield_size: Vector2
var ball_speed: float
var paddle_width: float
var paddle_height: float
var paddle_y: float
var ball_size: float
var brick_top_padding: float

# State
var ball_velocity: Vector2 = Vector2(0.2, -1.0).normalized()
var ball_position: Vector2 = Vector2.ZERO
var paddle_x: float = 0.0

# References
var bricks: Dictionary = {} # Dictionary of brick data with "position" and "size" keys

signal ball_missed
signal ball_hit_paddle
signal ball_hit_brick(brick_id: String, collision_side: String) # collision_side: "top", "bottom", "left", "right"
signal ball_velocity_changed(new_velocity: Vector2)


func _init(p_playfield_size: Vector2, p_ball_speed: float, p_paddle_width: float, p_paddle_height: float,
		   p_paddle_y: float, p_ball_size: float, p_brick_top_padding: float = 0.0) -> void:
	playfield_size = p_playfield_size
	ball_speed = p_ball_speed
	paddle_width = p_paddle_width
	paddle_height = p_paddle_height
	paddle_y = p_paddle_y
	ball_size = p_ball_size
	brick_top_padding = p_brick_top_padding


func reset_ball(respawn_angle_deg: float, respawn_variance_deg: float) -> void:
	"""Reset ball to center with random angle"""
	var angle = respawn_angle_deg + randf_range(-respawn_variance_deg, respawn_variance_deg)
	angle = clamp(angle, -170.0, -10.0)
	ball_velocity = Vector2.from_angle(deg_to_rad(angle)).normalized()
	ball_position = Vector2((playfield_size.x - ball_size) * 0.5, paddle_y - 30.0)


func set_paddle_position(x: float) -> void:
	"""Update paddle X position"""
	paddle_x = clamp(x - (paddle_width * 0.5), 0.0, playfield_size.x - paddle_width)


func update(delta: float) -> bool:
	"""
	Update ball physics for one frame.
	Returns true if ball was missed (went past bottom), false otherwise.
	"""
	var new_pos = ball_position + (ball_velocity * ball_speed * delta)
	var ball_rect = Rect2(new_pos, Vector2(ball_size, ball_size))
	
	# Wall collision
	if new_pos.x <= 0.0:
		new_pos.x = 0.0
		_set_velocity(Vector2(abs(ball_velocity.x), ball_velocity.y))
	if new_pos.x + ball_size >= playfield_size.x:
		new_pos.x = playfield_size.x - ball_size
		_set_velocity(Vector2(-abs(ball_velocity.x), ball_velocity.y))
	
	var top_edge = max(0.0, brick_top_padding)
	if new_pos.y <= top_edge:
		new_pos.y = top_edge
		_set_velocity(Vector2(ball_velocity.x, abs(ball_velocity.y)))
	
	# Check for miss (ball past bottom)
	if new_pos.y > playfield_size.y:
		ball_missed.emit()
		return true
	
	# Paddle collision
	var paddle_rect = Rect2(Vector2(paddle_x, paddle_y), Vector2(paddle_width, paddle_height))
	ball_rect.position = new_pos
	if ball_velocity.y > 0.0 and ball_rect.intersects(paddle_rect):
		new_pos.y = paddle_y - ball_size
		_set_velocity(calculate_paddle_bounce(new_pos))
		ball_hit_paddle.emit()
	
	# Brick collision
	ball_rect.position = new_pos
	for brick_id in bricks.keys():
		var brick = bricks[brick_id]
		if brick.get("is_broken", false):
			continue
		
		var brick_rect = Rect2(brick["position"], brick["size"])
		if ball_rect.intersects(brick_rect):
			var overlap_x = min(ball_rect.end.x, brick_rect.end.x) - max(ball_rect.position.x, brick_rect.position.x)
			var overlap_y = min(ball_rect.end.y, brick_rect.end.y) - max(ball_rect.position.y, brick_rect.position.y)
			
			var collision_side = "top"
			if overlap_x < overlap_y:
				# Horizontal collision
				_set_velocity(Vector2(-ball_velocity.x, ball_velocity.y))
				if ball_rect.position.x < brick_rect.position.x:
					new_pos.x = brick_rect.position.x - ball_size
					collision_side = "left"
				else:
					new_pos.x = brick_rect.end.x
					collision_side = "right"
			else:
				# Vertical collision
				_set_velocity(Vector2(ball_velocity.x, -ball_velocity.y))
				if ball_rect.position.y < brick_rect.position.y:
					new_pos.y = brick_rect.position.y - ball_size
					collision_side = "top"
				else:
					new_pos.y = brick_rect.end.y
					collision_side = "bottom"
			
			ball_position = new_pos
			ball_hit_brick.emit(brick_id, collision_side)
			return false
	
	ball_position = new_pos
	return false


func calculate_paddle_bounce(ball_pos: Vector2) -> Vector2:
	"""Calculate bounce velocity based on where ball hits paddle"""
	var ball_center_x = ball_pos.x + (ball_size * 0.5)
	var paddle_center_x = paddle_x + (paddle_width * 0.5)
	var hit_ratio = (ball_center_x - paddle_center_x) / (paddle_width * 0.5)
	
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


func _set_velocity(new_velocity: Vector2) -> void:
	"""Internal helper to set velocity and emit signal"""
	ball_velocity = new_velocity
	ball_velocity_changed.emit(new_velocity)


func is_ball_visible_in_playfield() -> bool:
	"""Check if ball is within vertical bounds for rendering"""
	return ball_position.y <= playfield_size.y
