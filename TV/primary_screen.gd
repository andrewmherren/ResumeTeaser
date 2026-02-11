extends SubViewport

@export var screen_3d_texture_rect: TextureRect
@export var scene_3d_viewport: SubViewport
@export var mouse_offset: Vector2 = Vector2.ZERO
@export var mouse_scale: Vector2 = Vector2.ONE
@export var debug_logs: bool = false
@export var debug_mouse_dot: ColorRect
@export var debug_draw_mouse: bool = false
var debug_frame_count: int = 0

func set_mouse_position(mouse_pos: Vector2) -> void:
	if screen_3d_texture_rect == null or scene_3d_viewport == null:
		return
	
	var rect = screen_3d_texture_rect.get_global_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var viewport_size = scene_3d_viewport.size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	
	# Debug output
	if debug_logs:
		debug_frame_count += 1
		if debug_frame_count >= 60:
			print("\n=== PRIMARY_SCREEN DEBUG ===")
			print("Screen mouse_pos (PostProcess coords): ", mouse_pos)
			print("TextureRect global_rect: position=", rect.position, " size=", rect.size)
			print("TextureRect local position in parent: ", screen_3d_texture_rect.position)
			print("TextureRect size: ", screen_3d_texture_rect.size)
			print("TextureRect scale: ", screen_3d_texture_rect.scale)
			print("3DScene viewport size: ", viewport_size)
			print("mouse_offset: ", mouse_offset, " mouse_scale: ", mouse_scale)
	
	# Mouse position is in PostProcessScene viewport coords. Map to TextureRect local space.
	var local_pos = mouse_pos - rect.position
	
	# Apply any manual offset/scale (usually zero)
	local_pos += mouse_offset
	local_pos.x *= mouse_scale.x
	local_pos.y *= mouse_scale.y
	
	if debug_logs and debug_frame_count >= 60:
		print("Local pos within TextureRect: ", local_pos)
	
	# Clamp to the rect bounds to avoid out-of-range values
	var max_rect = rect.size - Vector2.ONE
	local_pos.x = clamp(local_pos.x, 0.0, max_rect.x)
	local_pos.y = clamp(local_pos.y, 0.0, max_rect.y)

	# Draw debug dot in this layer
	if debug_mouse_dot != null:
		debug_mouse_dot.visible = debug_draw_mouse
		if debug_draw_mouse:
			debug_mouse_dot.position = local_pos - (debug_mouse_dot.size * 0.5)
	
	# Map to the 3D SubViewport pixel coordinates
	# local_pos is now in TextureRect space (0 to rect.size)
	# We need to convert to viewport space (0 to viewport_size)
	var viewport_pos = Vector2(
		(local_pos.x / rect.size.x) * float(viewport_size.x),
		(local_pos.y / rect.size.y) * float(viewport_size.y)
	)
	
	if debug_logs and debug_frame_count >= 60:
		print("Final viewport_pos for 3DScene: ", viewport_pos)
		debug_frame_count = 0
	
	# Pass the mapped position down to the 3D scene controller
	if scene_3d_viewport.has_method("set_mouse_viewport_pos"):
		scene_3d_viewport.set_mouse_viewport_pos(viewport_pos)

func set_mouse_uv(uv: Vector2) -> void:
	if scene_3d_viewport == null:
		return
	var viewport_size = scene_3d_viewport.size
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	
	var clamped_uv = Vector2(clamp(uv.x, 0.0, 1.0), clamp(uv.y, 0.0, 1.0))
	var viewport_pos = Vector2(
		clamped_uv.x * (viewport_size.x - 1.0),
		clamped_uv.y * (viewport_size.y - 1.0)
	)

	if debug_mouse_dot != null:
		debug_mouse_dot.visible = debug_draw_mouse
		if debug_draw_mouse and screen_3d_texture_rect != null:
			var rect_size = screen_3d_texture_rect.size
			var local_pos = Vector2(clamped_uv.x * (rect_size.x - 1.0), clamped_uv.y * (rect_size.y - 1.0))
			debug_mouse_dot.position = local_pos - (debug_mouse_dot.size * 0.5)

	if scene_3d_viewport.has_method("set_mouse_viewport_pos"):
		scene_3d_viewport.set_mouse_viewport_pos(viewport_pos)
