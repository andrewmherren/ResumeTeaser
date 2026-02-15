extends SubViewport

@export var primary_screen: Node # Reference to primary_screen for scene switching
@export var scene_camera: Camera3D
@export var mouse_target_marker: Marker3D
@export var display_board_viewport: SubViewport
@export var point_at_marker: Marker3D # For arm IK - lerps between zone markers
@export var default_pointer_target: Node3D # Target position when not in any zone
@export var zones_config: Array[Zone] = []
@export var lerp_duration: float = 0.5
@export var target_distance: float = 2.0
@export var debug_mouse_coords: bool = false
@export var debug_zone_visualization: bool = true
@export var publish_zone_clicks_to_js: bool = true

var target_plane_origin: Vector3
var debug_frame_count: int = 0
var _is_debug: bool = OS.has_feature("debug")
var last_mouse_viewport_pos: Vector2
var current_zone: Zone = null
var lerp_progress: float = 0.0
var lerp_start_transform: Transform3D
var lerp_target_transform: Transform3D
var is_at_target: bool = true # Whether point_at_marker has reached its target
var debug_raycast_marker: Node3D
var debug_zone_meshes: Array[MeshInstance3D] = []

func _ready() -> void:
	if scene_camera == null:
		push_error("3DScene: scene_camera export not set")
	if mouse_target_marker == null:
		push_error("3DScene: mouse_target_marker export not set")
	if display_board_viewport == null:
		push_warning("3DScene: display_board_viewport export not set; board updates will be ignored")
	
	if mouse_target_marker != null:
		target_plane_origin = mouse_target_marker.global_position
	
	# Ensure all zone rects are up to date
	for zone in zones_config:
		zone.update_rect()
	
	# Setup debug visualization if enabled (disabled in release builds)
	if _is_debug and debug_zone_visualization:
		_setup_debug_visualization()

func _process(delta: float) -> void:
	if not is_at_target and point_at_marker != null:
		lerp_progress += delta / lerp_duration
		var lerp_amount = clamp(lerp_progress, 0.0, 1.0)
		point_at_marker.global_transform = lerp_start_transform.interpolate_with(lerp_target_transform, lerp_amount)
		
		# Check if we've reached the target
		if lerp_progress >= 1.0:
			is_at_target = true
			lerp_progress = 0.0

func _find_zone_for_viewport_pos(viewport_pos: Vector2) -> Zone:
	var pos_i = Vector2i(int(viewport_pos.x), int(viewport_pos.y))
	for zone in zones_config:
		if zone.rect.has_point(pos_i):
			return zone
	return null

func set_mouse_viewport_pos(viewport_pos: Vector2) -> void:
	"""Main entry point for mouse viewport position updates"""
	if scene_camera == null or mouse_target_marker == null:
		return
	
	last_mouse_viewport_pos = viewport_pos
	
	_update_zone_and_arm_marker(viewport_pos)
	_update_head_target_marker(viewport_pos)

func handle_click(viewport_pos: Vector2) -> void:
	"""Handle click events in zones"""
	var clicked_zone = _find_zone_for_viewport_pos(viewport_pos)
	if clicked_zone != null:
		if _is_debug:
			print("Clicked zone: ", clicked_zone.zone_name, " action: ", clicked_zone.click_action)
		_execute_zone_action(clicked_zone)
		# Only publish to JS if this zone is configured as a web handler
		if clicked_zone.click_action == Zone.ZoneAction.WEB_HANDLER:
			_publish_zone_click(clicked_zone, viewport_pos)

func _publish_zone_click(zone: Zone, viewport_pos: Vector2) -> void:
	if not publish_zone_clicks_to_js:
		return
	if not OS.has_feature("web"):
		return
	if zone.click_action != Zone.ZoneAction.WEB_HANDLER:
		return
	
	var payload = {
		"zone_name": zone.zone_name,
		"action": int(zone.click_action),
		"viewport_x": viewport_pos.x,
		"viewport_y": viewport_pos.y
	}
	
	var window = JavaScriptBridge.get_interface("window")
	if window != null:
		var json_string = JSON.stringify(payload)
		JavaScriptBridge.eval("window.handleGodotZoneClick(" + json_string + ")")

func _execute_zone_action(zone: Zone) -> void:
	"""Execute the action associated with a zone"""
	match zone.click_action:
		Zone.ZoneAction.NONE:
			# No action
			pass
		Zone.ZoneAction.CHANGE_BOARD_CONTENT:
			_update_display_board(zone.board_content)
		Zone.ZoneAction.SWITCH_SCENE:
			_switch_to_scene(zone.scene_target)
		Zone.ZoneAction.WEB_HANDLER:
			# WEB_HANDLER actions are only published to JavaScript, not executed in Godot
			pass

func _update_display_board(board_content: Zone.BoardContent) -> void:
	"""Update the DisplayBoard viewport to show different content"""
	if display_board_viewport == null or not display_board_viewport.has_method("show_content"):
		if _is_debug:
			print("DisplayBoardViewport not found or doesn't have show_content method")
		return
	
	# Map enum to actual panel name
	var panel_name: String
	match board_content:
		Zone.BoardContent.MAIN_BOARD:
			panel_name = "MainBoardCanvas"
		_:
			push_warning("Unknown board content: " + str(board_content))
			return
	
	display_board_viewport.show_content(panel_name)

func _switch_to_scene(scene_target: Zone.SceneTarget) -> void:
	"""Switch to a different scene (e.g., Breakout, or back to 3D)"""
	if primary_screen == null:
		push_warning("primary_screen not set in 3d_scene exports")
		return
	
	if not primary_screen.has_method("switch_to_scene"):
		push_warning("primary_screen doesn't have switch_to_scene method")
		return
	
	# Map zone enum to primary_screen enum
	match scene_target:
		Zone.SceneTarget.SCENE_2D:
			primary_screen.switch_to_scene(primary_screen.ActiveScene.SCENE_2D)
		Zone.SceneTarget.SCENE_BREAKOUT:
			primary_screen.switch_to_scene(primary_screen.ActiveScene.SCENE_BREAKOUT)
		_:
			push_warning("Unknown scene target: " + str(scene_target))

func _update_zone_and_arm_marker(viewport_pos: Vector2) -> void:
	"""Handle 2D zone detection for discrete arm pointing"""
	var new_zone = _find_zone_for_viewport_pos(viewport_pos)
	
	# Update current zone and determine target
	if new_zone != current_zone:
		current_zone = new_zone
		if _is_debug:
			print("Zone changed to: ", current_zone.zone_name if current_zone != null else "None")
	
	# Get the target marker - either from current zone or default
	var target_marker: Node3D = null
	if current_zone != null:
		target_marker = current_zone.get_target_marker(self )
	else:
		target_marker = default_pointer_target
	
	# If we have a valid target, check if we need to start/continue lerping
	if target_marker != null and point_at_marker != null:
		var target_transform = target_marker.global_transform
		
		# If target changed or we're not at target yet, start/continue lerping
		if target_transform != lerp_target_transform or not is_at_target:
			if target_transform != lerp_target_transform:
				# Target changed - start new lerp from current position
				lerp_start_transform = point_at_marker.global_transform
				lerp_target_transform = target_transform
				lerp_progress = 0.0
				is_at_target = false
			elif not is_at_target:
				# Continue existing lerp (already being handled in _process)
				pass

func _update_head_target_marker(viewport_pos: Vector2) -> void:
	"""Handle raycasting for continuous head/eye tracking"""
	# Get the ray from camera through mouse position
	var ray_origin = scene_camera.project_ray_origin(viewport_pos)
	var ray_direction = scene_camera.project_ray_normal(viewport_pos)
	
	# Intersect the ray with a plane in front of the camera to keep motion stable
	var plane_normal = - scene_camera.global_transform.basis.z
	var denom = ray_direction.dot(plane_normal)
	var target_position: Vector3
	if abs(denom) > 0.0001:
		var t = (target_plane_origin - ray_origin).dot(plane_normal) / denom
		if t > 0.0:
			target_position = ray_origin + ray_direction * t
		else:
			target_position = ray_origin + ray_direction * target_distance
	else:
		target_position = ray_origin + ray_direction * target_distance

	mouse_target_marker.global_position = target_position
	
	# Debug visualization (disabled in release builds)
	if _is_debug:
		if debug_zone_visualization:
			_update_debug_visualization(viewport_pos, ray_origin, ray_direction)
		elif debug_mouse_coords:
			debug_frame_count += 1
			if debug_frame_count >= 60:
				print("Viewport pos: ", viewport_pos, " World pos: ", target_position)
				for zone in zones_config:
					var zone_rect = Rect2i(zone.x, zone.y, zone.width, zone.height)
					var is_hit = zone_rect.has_point(Vector2i(int(viewport_pos.x), int(viewport_pos.y)))
					print("  Zone '", zone.zone_name, "': rect=", zone_rect, " hit=", is_hit)
				debug_frame_count = 0

func _setup_debug_visualization() -> void:
	# Create meshes for each zone rectangle
	for zone in zones_config:
		var mesh_instance = MeshInstance3D.new()
		mesh_instance.name = "DebugZone_" + zone.zone_name
		add_child(mesh_instance)
		debug_zone_meshes.append(mesh_instance)

func _update_debug_visualization(viewport_pos: Vector2, _ray_origin: Vector3, _ray_direction: Vector3) -> void:
	# Update zone rectangle visualizations
	if debug_zone_meshes.size() != zones_config.size():
		return
	
	for i in range(zones_config.size()):
		var zone = zones_config[i]
		var mesh_instance = debug_zone_meshes[i]
		
		# Convert viewport rect corners to world space
		# Note: viewport coordinates are (x_left, y_top) to (x_right, y_bottom)
		var corners_viewport = [
			Vector2(zone.x, zone.y),
			Vector2(zone.x + zone.width, zone.y),
			Vector2(zone.x + zone.width, zone.y + zone.height),
			Vector2(zone.x, zone.y + zone.height)
		]
		
		var corners_world = []
		for corner_vp in corners_viewport:
			var corner_world = _viewport_to_world(corner_vp)
			corners_world.append(corner_world)
		
		# Create a rectangle mesh from the corners
		var mesh = _create_rectangle_mesh(corners_world)
		mesh_instance.mesh = mesh
		
		# Color based on whether this zone is currently hit
		var is_hit = zone.rect.has_point(Vector2i(int(viewport_pos.x), int(viewport_pos.y)))
		var material = StandardMaterial3D.new()
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if is_hit:
			material.albedo_color = Color.GREEN
		else:
			material.albedo_color = Color(1, 1, 0, 0.5) # Yellow with transparency
		# Solid material is sufficient for zone outlines at this stage.
		mesh_instance.set_material_override(material)

func _viewport_to_world(viewport_pos: Vector2) -> Vector3:
	"""Convert a viewport position to world space on the target plane"""
	if scene_camera == null:
		return Vector3.ZERO
	
	var ray_origin = scene_camera.project_ray_origin(viewport_pos)
	var ray_direction = scene_camera.project_ray_normal(viewport_pos)
	var plane_normal = - scene_camera.global_transform.basis.z
	var denom = ray_direction.dot(plane_normal)
	
	if abs(denom) > 0.0001:
		var t = (target_plane_origin - ray_origin).dot(plane_normal) / denom
		if t > 0.0:
			return ray_origin + ray_direction * t
	
	return target_plane_origin

func _create_rectangle_mesh(corners: Array) -> Mesh:
	"""Create a simple rectangle mesh from 4 corners in world space"""
	var mesh = ArrayMesh.new()
	var vertices = PackedVector3Array(corners)
	var indices = PackedInt32Array([0, 1, 1, 2, 2, 3, 3, 0]) # Draw outline
	
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh
