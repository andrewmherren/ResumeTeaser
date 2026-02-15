extends Node3D

@export var primary_screen: SubViewport
@export var screen_camera: Camera3D
@export var screen_display_mesh: MeshInstance3D
@export var screen_raycast_curvature_adjust_x: float = 0.0
@export var screen_raycast_curvature_adjust_y: float = 0.0
@export var pre_power_on_delay: float = 1.0 ## Delay before TV power-up animation starts
@export var power_up_duration: float = 1.0 ## Duration of TV power-up animation
@export var wait_for_js_ready: bool = true ## If true, waits for JavaScript to call startTVPowerUp() before powering on

var main_viewport: Viewport
var main_viewport_size: Vector2
var can_set_mouse_position: bool = false
var last_scaled_mouse_pos: Vector2 # Store for click handling
var js_mouse_override: Vector2 = Vector2(-1, -1) # Mouse position from JavaScript
var js_mouse_override_set: bool = false # Track whether JS has provided a position
var js_mouse_callback: JavaScriptObject # Keep callback alive to prevent garbage collection
var js_ready_callback: JavaScriptObject # Callback for JS ready signal
var screen_shader_material: ShaderMaterial # TV screen shader material
var tv_powered_up: bool = false # Track if TV has already powered up

func _ready() -> void:
	main_viewport = get_viewport()
	main_viewport_size = main_viewport.get_visible_rect().size
	
	if primary_screen != null:
		can_set_mouse_position = primary_screen.has_method("set_mouse_position")
	
	# Get the TV screen shader material
	if screen_display_mesh != null:
		screen_shader_material = screen_display_mesh.get_active_material(0) as ShaderMaterial
		if screen_shader_material:
			# Start TV powered off
			screen_shader_material.set_shader_parameter("power", 0.0)
	
	# Setup JavaScript callbacks for web builds
	if OS.has_feature("web"):
		_setup_js_mouse_tracking()
		_setup_js_ready_callback()
	
	# Start TV power-up sequence (immediately if not waiting for JS, or on non-web builds)
	if not wait_for_js_ready or not OS.has_feature("web"):
		start_tv_power_up()

func _input(event: InputEvent) -> void:
	"""Handle mouse click events and pass to primary screen"""
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if can_set_mouse_position and primary_screen.has_method("handle_click"):
			primary_screen.handle_click(last_scaled_mouse_pos)

func _process(_delta: float) -> void:
	if not can_set_mouse_position:
		return
	
	var raw_mouse_pos: Vector2
	
	# Use JavaScript mouse override if available (web builds with page-level tracking)
	if js_mouse_override_set:
		raw_mouse_pos = js_mouse_override
	else:
		# Get mouse position in the main viewport (1440x1200 or whatever window size)
		raw_mouse_pos = main_viewport.get_mouse_position()
	
	# Clamp mouse to viewport bounds (allows mouse anywhere on monitor to map to window)
	var mouse_pos = Vector2(
		clamp(raw_mouse_pos.x, 0.0, main_viewport_size.x),
		clamp(raw_mouse_pos.y, 0.0, main_viewport_size.y)
	)
	
	# Raycast from camera to the TV screen to get UV coordinates
	var screen_uv = _raycast_to_screen(mouse_pos)
	
	# If raycast failed (e.g., mouse at edges where collision shape doesn't cover),
	# use direct viewport-to-UV mapping as fallback
	if screen_uv == null:
		screen_uv = Vector2(
			mouse_pos.x / main_viewport_size.x,
			mouse_pos.y / main_viewport_size.y
		)

	var primary_screen_size = primary_screen.size
	var scaled_mouse_pos = Vector2(
		screen_uv.x * primary_screen_size.x,
		screen_uv.y * primary_screen_size.y
	)
	
	# Store for click handling
	last_scaled_mouse_pos = scaled_mouse_pos

	# Pass the mapped position to primary_screen
	primary_screen.set_mouse_position(scaled_mouse_pos)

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

func _setup_js_mouse_tracking() -> void:
	"""Setup JavaScript callback that gets called from page-level mouse tracking"""
	if not OS.has_feature("web"):
		return
	
	# Create a callable that JavaScript can invoke
	# CRITICAL: Store the callback as a member variable to prevent garbage collection!
	js_mouse_callback = JavaScriptBridge.create_callback(_on_js_mouse_position)
	
	# Register the callback with the window object
	var window = JavaScriptBridge.get_interface("window")
	
	if window:
		window.godotSetMousePosition = js_mouse_callback
	else:
		push_warning("MouseTracking: Could not get window interface for JS callback.")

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
	else:
		push_warning("MouseTracking: JS callback received no args.")

func _setup_js_ready_callback() -> void:
	"""Setup JavaScript callback for page ready signal (e.g., TV scrolled into view)"""
	if not OS.has_feature("web"):
		return
	
	# Create callback for JS to signal it's ready to power up the TV
	js_ready_callback = JavaScriptBridge.create_callback(_on_js_ready)
	
	# Register with window object
	var window = JavaScriptBridge.get_interface("window")
	if window:
		window.godotStartTVPowerUp = js_ready_callback
	else:
		push_warning("TV PowerUp: Could not get window interface for JS ready callback.")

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
	"""Animate TV power-up effect on the screen shader, then start primary_screen intro
	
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
		if primary_screen and primary_screen.has_method("start_intro_sequence"):
			primary_screen.start_intro_sequence()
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
	
	# Once power-up is complete, tell primary_screen to start its intro sequence
	if primary_screen and primary_screen.has_method("start_intro_sequence"):
		primary_screen.start_intro_sequence()
