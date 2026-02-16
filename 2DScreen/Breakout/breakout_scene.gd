extends ViewportInputHandler
## Coordinator script for Breakout.tscn root node
## Wires the primary_scene reference to the Playfield script on ready
## Forwards mouse/click input from primary_scene to playfield

@export var primary_scene: Node = null
@export var playfield: Node

func _ready() -> void:
	if not ValidationHelper.assert_required(playfield, "playfield export not set", "Breakout"):
		return
	
	ValidationHelper.assert_optional(primary_scene, "primary_scene export not set", "Breakout")
	
	# Wire playfield to primary_scene for scene switching
	if playfield != null and primary_scene != null:
		playfield.primary_scene = primary_scene
	
	# Subscribe to scene changes and sync initial active state
	if primary_scene != null:
		if not primary_scene.scene_changed.is_connected(_on_scene_changed):
			primary_scene.scene_changed.connect(_on_scene_changed)
		
		# Sync initial active state from current scene
		var current_scene = primary_scene.get("current_scene")
		if current_scene != null:
			_on_scene_changed(current_scene)

func handle_mouse_input(viewport_pos: Vector2, is_touch: bool = false) -> void:
	"""Forward mouse position updates from primary_scene to playfield"""
	if playfield != null:
		playfield.handle_mouse_input(viewport_pos, is_touch)

func handle_mouse_click(viewport_pos: Vector2, is_touch: bool = false) -> void:
	"""Forward click events from primary_scene to playfield"""
	if playfield != null:
		playfield.handle_mouse_click(viewport_pos, is_touch)

func _on_scene_changed(scene: int) -> void:
	var is_active = false
	if primary_scene != null:
		is_active = scene == primary_scene.ActiveScene.SCENE_BREAKOUT
	if playfield != null:
		playfield.set_active(is_active)
