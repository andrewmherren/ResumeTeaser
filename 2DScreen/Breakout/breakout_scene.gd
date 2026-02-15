extends SubViewport
## Coordinator script for Breakout.tscn root node
## Wires the primary_screen reference to the Playfield script on ready
## Forwards mouse/click input from primary_screen to playfield

@export var primary_screen: Node = null:
	set = _set_primary_screen
@export var playfield: Node

func _ready() -> void:
	if playfield == null:
		playfield = get_node_or_null("Breakout/Playfield")
	
	if playfield != null and primary_screen != null:
		playfield.primary_screen = primary_screen
	elif playfield == null:
		push_error("Breakout: Playfield node not found at Breakout/Playfield")
	elif primary_screen == null:
		push_warning("Breakout: primary_screen export not set")

	_bind_primary_screen()

func set_mouse_viewport_pos(viewport_pos: Vector2) -> void:
	"""Forward mouse position updates from primary_screen to playfield"""
	if playfield != null and playfield.has_method("set_mouse_viewport_pos"):
		playfield.set_mouse_viewport_pos(viewport_pos)

func handle_click(viewport_pos: Vector2) -> void:
	"""Forward click events from primary_screen to playfield"""
	if playfield != null and playfield.has_method("handle_click"):
		playfield.handle_click(viewport_pos)

func _on_scene_changed(scene: int) -> void:
	var is_active = false
	if primary_screen != null:
		is_active = scene == primary_screen.ActiveScene.SCENE_BREAKOUT
	if playfield != null and playfield.has_method("set_active"):
		playfield.set_active(is_active)

func _set_primary_screen(value: Node) -> void:
	if primary_screen == value:
		return
	if primary_screen != null and primary_screen.has_signal("scene_changed"):
		if primary_screen.scene_changed.is_connected(_on_scene_changed):
			primary_screen.scene_changed.disconnect(_on_scene_changed)
	primary_screen = value
	_bind_primary_screen()

func _bind_primary_screen() -> void:
	if primary_screen == null:
		return
	if primary_screen.has_signal("scene_changed"):
		if not primary_screen.scene_changed.is_connected(_on_scene_changed):
			primary_screen.scene_changed.connect(_on_scene_changed)
	_sync_active_state()

func _sync_active_state() -> void:
	if primary_screen == null:
		return
	var current_scene = primary_screen.get("current_scene")
	if current_scene != null:
		_on_scene_changed(current_scene)
