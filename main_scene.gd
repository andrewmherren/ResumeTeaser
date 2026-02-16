extends Node3D

@export var primary_scene: ViewportInputHandler
@export var screen_camera: Camera3D
@export var screen_display_mesh: MeshInstance3D
@export var js_bridge: JSEventBridge ## Reference to JSEventBridge node for web communication
@export var screen_raycast_curvature_adjust_x: float = 0.0
@export var screen_raycast_curvature_adjust_y: float = 0.0
@export var pre_power_on_delay: float = 1.0 ## Delay before TV power-up animation starts
@export var power_up_duration: float = 1.0 ## Duration of TV power-up animation

var main_viewport: Viewport
var main_viewport_size: Vector2
var last_scaled_mouse_pos: Vector2 # Store for click handling
var js_mouse_override: Vector2 = Vector2(-1, -1) # Mouse position from JavaScript
var js_mouse_override_set: bool = false # Track whether JS has provided a position
var last_touch_viewport_pos: Vector2 = Vector2.ZERO
var last_mouse_viewport_pos: Vector2 = Vector2.ZERO
var input_source: int = 0
var screen_shader_material: ShaderMaterial # TV screen shader material
var tv_powered_up: bool = false # Track if TV has already powered up

enum InputSource {
	MOUSE,
	TOUCH
}

func _ready() -> void:
	main_viewport = get_viewport()
	main_viewport_size = main_viewport.get_visible_rect().size
	
	# Setup the TV screen shader material
	if screen_display_mesh != null:
		screen_shader_material = screen_display_mesh.get_active_material(0) as ShaderMaterial
		if screen_shader_material:
			# Start TV powered off
			screen_shader_material.set_shader_parameter("power", 0.0)
	
	# Setup JavaScript callbacks for web builds (if bridge is available)
	if js_bridge != null and OS.has_feature("web"):
		js_bridge.register_callback("godotSetMousePosition", _on_js_mouse_position)
		js_bridge.register_callback("godotStartTVPowerUp", _on_js_ready)
	
	# Start TV power-up sequence (immediately if on non-web builds)
	if not OS.has_feature("web"):
		start_tv_power_up()

func _input(event: InputEvent) -> void:
	"""Handle mouse click events and pass to primary screen"""
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		input_source = InputSource.MOUSE
		if primary_scene != null:
			primary_scene.handle_mouse_click(last_scaled_mouse_pos, false)
		return

	# Touch support (mobile/web): map touch to screen coords and forward click
	if event is InputEventScreenTouch:
		input_source = InputSource.TOUCH
		last_touch_viewport_pos = event.position
		if primary_scene == null:
			return
		var scaled_touch_pos = _map_viewport_pos_to_primary(event.position)
		last_scaled_mouse_pos = scaled_touch_pos
		primary_scene.handle_mouse_input(scaled_touch_pos, true)
		if event.pressed:
			primary_scene.handle_mouse_click(scaled_touch_pos, true)
		return

	if event is InputEventScreenDrag:
		input_source = InputSource.TOUCH
		last_touch_viewport_pos = event.position
		if primary_scene == null:
			return
		var scaled_drag_pos = _map_viewport_pos_to_primary(event.position)
		last_scaled_mouse_pos = scaled_drag_pos
		primary_scene.handle_mouse_input(scaled_drag_pos, true)

func _process(_delta: float) -> void:
	if primary_scene == null:
		return
	
	var raw_mouse_pos: Vector2
	
	# Use touch position if touch was the last active input source
	if input_source == InputSource.TOUCH:
		raw_mouse_pos = last_touch_viewport_pos
	# Use JavaScript mouse override if available (web builds with page-level tracking)
	elif js_mouse_override_set:
		raw_mouse_pos = js_mouse_override
	else:
		# Get mouse position in the main viewport (1440x1200 or whatever window size)
		raw_mouse_pos = main_viewport.get_mouse_position()
		if raw_mouse_pos != last_mouse_viewport_pos:
			input_source = InputSource.MOUSE
			last_mouse_viewport_pos = raw_mouse_pos
	
	# Clamp mouse to viewport bounds (allows mouse anywhere on monitor to map to window)
	var mouse_pos = Vector2(
		clamp(raw_mouse_pos.x, 0.0, main_viewport_size.x),
		clamp(raw_mouse_pos.y, 0.0, main_viewport_size.y)
	)
	
	var scaled_mouse_pos = _map_viewport_pos_to_primary(mouse_pos)
	
	# Store for click handling
	last_scaled_mouse_pos = scaled_mouse_pos

	# Pass the mapped position to primary_scene
	primary_scene.handle_mouse_input(scaled_mouse_pos, input_source == InputSource.TOUCH)

func _map_viewport_pos_to_primary(mouse_pos: Vector2) -> Vector2:
	"""Map a main viewport position to PrimaryScene viewport coordinates."""
	# Raycast from camera to the TV screen to get UV coordinates
	var screen_uv = _raycast_to_screen(mouse_pos)
	
	# If raycast failed (e.g., mouse at edges where collision shape doesn't cover),
	# use direct viewport-to-UV mapping as fallback
	if screen_uv == null:
		screen_uv = Vector2(
			mouse_pos.x / main_viewport_size.x,
			mouse_pos.y / main_viewport_size.y
		)

	var primary_scene_size = primary_scene.size
	return Vector2(
		screen_uv.x * primary_scene_size.x,
		screen_uv.y * primary_scene_size.y
	)

func _raycast_to_screen(mouse_pos: Vector2) -> Variant:
	"""Raycast from main camera through mouse position to TV screen collision.
	Returns UV coordinates (0-1) if hit, null otherwise."""
	if screen_camera == null or screen_display_mesh == null:
		return null
	
	# Get ray from camera through mouse position in main viewport
	var ray_origin = screen_camera.project_ray_origin(mouse_pos)
	var ray_direction = screen_camera.project_ray_normal(mouse_pos)
	var ray_end = ray_origin + ray_direction * 1000.0
	
	# Raycast using physics
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	var result = space_state.intersect_ray(query)
	
	if result.is_empty():
		return null
	
	var hit_position = result.get("position")
	var collider = result.get("collider")

	if hit_position == null or collider == null:
		return null

	# Ignore hits that are not part of the screen display mesh hierarchy.
	if not _is_screen_collider(collider):
		return null
	
	# Find the CollisionShape3D that was hit to get proper dimensions
	var collision_shape: CollisionShape3D = null
	var current = collider
	while current != null:
		if current is CollisionShape3D:
			collision_shape = current
			break
		# Check children
		for child in current.get_children():
			if child is CollisionShape3D:
				collision_shape = child
				break
		if collision_shape != null:
			break
		current = current.get_parent()
	
	if collision_shape == null or collision_shape.shape == null:
		return null
	
	# Get the collision shape's dimensions
	var shape_size = Vector3.ZERO
	if collision_shape.shape is BoxShape3D:
		shape_size = collision_shape.shape.size
	else:
		return null
	
	# Convert hit position to local coordinates relative to the collision shape
	var local_hit = collision_shape.to_local(hit_position)
	
	# Convert to UV coordinates (0-1)
	# Box collision is centered at origin, so we need to map from [-size/2, size/2] to [0, 1]
	var u = (local_hit.x + shape_size.x * 0.5) / shape_size.x
	var v = 1.0 - ((local_hit.y + shape_size.y * 0.5) / shape_size.y)
	
	# Apply curvature compensation independently for X and Y
	# Curved screens cause different distortion on different axes
	if screen_raycast_curvature_adjust_x > 0.0:
		var u_dist_from_center = abs(u - 0.5)
		var adjustment_factor = 1.0 - (screen_raycast_curvature_adjust_x * u_dist_from_center)
		u = 0.5 + (u - 0.5) * adjustment_factor
	
	if screen_raycast_curvature_adjust_y > 0.0:
		var v_dist_from_center = abs(v - 0.5)
		var adjustment_factor = 1.0 - (screen_raycast_curvature_adjust_y * v_dist_from_center)
		v = 0.5 + (v - 0.5) * adjustment_factor
	
	# Clamp to valid range
	u = clamp(u, 0.0, 1.0)
	v = clamp(v, 0.0, 1.0)
	
	return Vector2(u, v)

func _is_screen_collider(node: Node) -> bool:
	var current: Node = node
	while current != null:
		if current == screen_display_mesh:
			return true
		current = current.get_parent()
	return false

func _on_js_mouse_position(args: Array) -> void:
	"""Called from JavaScript with mouse position relative to canvas"""
	if args.size() >= 1:
		# The first arg is a JavaScriptObject wrapping the JavaScript array
		var js_array = args[0]
		
		# Access the JavaScript array elements using index notation
		var x = js_array[0]
		var y = js_array[1]
		
		js_mouse_override = Vector2(x, y)
		js_mouse_override_set = true
		input_source = InputSource.MOUSE
	else:
		push_warning("MouseTracking: JS callback received no args.")

func _on_js_ready(args: Array) -> void:
	"""Called from JavaScript when page is ready to power up TV"""
	# Trigger TV power-up (only if not already powered up)
	if not tv_powered_up:
		# Check if JS provided a custom delay
		var custom_delay: float = -1.0 # -1.0 means use export value
		if args.size() >= 1:
			# Extract delay from JavaScriptObject wrapper
			var js_value = args[0]
			if js_value is float or js_value is int:
				custom_delay = float(js_value)
				# Clamp between 0.0 and 3.0
				custom_delay = clamp(custom_delay, 0.0, 3.0)
		
		start_tv_power_up(custom_delay)

func start_tv_power_up(delay_override: float = -1.0) -> void:
	"""Animate TV power-up effect on the screen shader, then start primary_scene intro
	
	Args:
		delay_override: Custom delay before power-up. If -1.0 (default), uses pre_power_on_delay export value.
	"""
	# Prevent multiple power-ups
	if tv_powered_up:
		return
	
	tv_powered_up = true
	
	if not screen_shader_material:
		push_warning("TV power-up: No screen shader material found")
		# Fallback: start intro immediately if shader not available
		if primary_scene:
			primary_scene.start_intro_sequence()
		return
	
	# Determine which delay to use
	var actual_delay: float = pre_power_on_delay if delay_override < 0.0 else delay_override
	
	# Wait for pre-power-on delay
	if actual_delay > 0.0:
		await get_tree().create_timer(actual_delay).timeout
	
	# Animate power parameter from 0.0 to 1.0
	var power_tween = create_tween()
	power_tween.tween_method(
		func(value: float):
			screen_shader_material.set_shader_parameter("power", value),
		0.0,
		1.0,
		power_up_duration
	)
	await power_tween.finished
	
	# Once power-up is complete, tell primary_scene to start its intro sequence
	if primary_scene:
		primary_scene.start_intro_sequence()
