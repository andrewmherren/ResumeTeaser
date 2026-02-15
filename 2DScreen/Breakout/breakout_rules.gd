## Handles game rules, brick state, and win conditions
class_name BreakoutRules

# State
var bricks: Dictionary = {} # Dictionary mapping brick_id to brick data
var bricks_remaining: int = 0

signal brick_broken(brick_id: String)
signal game_won


func register_bricks(brick_dict: Dictionary) -> void:
	"""Register all bricks in the game"""
	bricks = brick_dict
	bricks_remaining = bricks.size()


func on_brick_hit(brick_id: String) -> bool:
	"""
	Handle a brick being hit.
	Returns true if this was the winning brick, false otherwise.
	"""
	if not bricks.has(brick_id):
		return false
	
	var brick = bricks[brick_id]
	if brick.get("is_broken", false):
		return false
	
	# Mark brick as broken
	brick["is_broken"] = true
	bricks_remaining -= 1
	brick_broken.emit(brick_id)
	
	# Check win condition
	if bricks_remaining <= 0:
		game_won.emit()
		return true
	
	return false


func reset() -> void:
	"""Reset all bricks to unbroken state"""
	for brick_id in bricks.keys():
		bricks[brick_id]["is_broken"] = false
	bricks_remaining = bricks.size()


func get_remaining_brick_count() -> int:
	"""Get number of unbroken bricks"""
	return bricks_remaining


func has_won() -> bool:
	"""Check if game is won"""
	return bricks_remaining <= 0
