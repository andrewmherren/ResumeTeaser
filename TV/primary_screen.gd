extends SubViewport

@export var screen_3d_texture_rect: TextureRect
@export var scene_3d_viewport: SubViewport

var texture_rect_global_rect: Rect2
var viewport_size: Vector2i
var can_set_mouse_viewport_pos: bool = false

func _ready() -> void:
	if screen_3d_texture_rect != null:
		texture_rect_global_rect = screen_3d_texture_rect.get_global_rect()
	if scene_3d_viewport != null:
		viewport_size = scene_3d_viewport.size
		can_set_mouse_viewport_pos = scene_3d_viewport.has_method("set_mouse_viewport_pos")

func set_mouse_position(mouse_pos: Vector2) -> void:
	# we only care about the mouse position if we are using the screen_3d
	if not can_set_mouse_viewport_pos:
		return
	
	if texture_rect_global_rect.size.x <= 0.0 or texture_rect_global_rect.size.y <= 0.0:
		return
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	
	# Mouse position is in PostProcessScene viewport coords. Map to TextureRect local space.
	var local_pos = mouse_pos - texture_rect_global_rect.position
	
	# Clamp to the rect bounds to avoid out-of-range values
	var max_rect = texture_rect_global_rect.size - Vector2.ONE
	local_pos.x = clamp(local_pos.x, 0.0, max_rect.x)
	local_pos.y = clamp(local_pos.y, 0.0, max_rect.y)
	
	# Map to the 3D SubViewport pixel coordinates
	# local_pos is now in TextureRect space (0 to rect.size)
	# We need to convert to viewport space (0 to viewport_size)
	var viewport_pos = Vector2(
		(local_pos.x / texture_rect_global_rect.size.x) * float(viewport_size.x),
		(local_pos.y / texture_rect_global_rect.size.y) * float(viewport_size.y)
	)
	
	# Pass the mapped position down to the 3D scene controller
	scene_3d_viewport.set_mouse_viewport_pos(viewport_pos)
