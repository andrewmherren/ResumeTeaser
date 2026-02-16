extends ViewportInputHandler

@export var primary_scene: Node # Reference to primary_scene for scene switching
@export var scene_camera: Camera3D
@export var mouse_target_marker: Marker3D
@export var display_board_viewport: SubViewport
@export var js_bridge: JSEventBridge ## Reference to JSEventBridge for web communication
@export var point_at_marker: Marker3D # For arm IK - lerps between zone markers
@export var default_pointer_target: Node3D # Target position when not in any zone
@export var zones_config: Array[Zone] = []
@export var lerp_duration: float = 0.5
@export var debug_mouse_coords: bool = false
@export var debug_zone_visualization: bool = false

const target_distance: float = 2.0 # Distance from camera for head tracking when ray doesn't hit plane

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
var touch_lock_active: bool = false
var touch_locked_zone: Zone = null

func _ready() -> void:
	ValidationHelper.assert_required(scene_camera, "scene_camera export not set", "3DScene")
	ValidationHelper.assert_required(mouse_target_marker, "mouse_target_marker export not set", "3DScene")
	ValidationHelper.assert_optional(display_board_viewport, "display_board_viewport export not set; board updates will be ignored", "3DScene")
	
	if mouse_target_marker != null:
		target_plane_origin = mouse_target_marker.global_position
	
	# Ensure all zone rects are up to date
	for zone in zones_config:
		zone.update_rect()
	
	# Setup debug visualization if enabled (disabled in release builds)
	if _is_debug and debug_zone_visualization:
		_setup_debug_visualization()

func _process(delta: float) -> void:
	# if pointer is lerping towards a target, continue the lerp
	if not is_at_target and point_at_marker != null:
		lerp_progress += delta / lerp_duration
		var lerp_amount = clamp(lerp_progress, 0.0, 1.0)
		point_at_marker.global_transform = lerp_start_transform.interpolate_with(lerp_target_transform, lerp_amount)
		
		# Check if we've reached the target
		if lerp_progress >= 1.0:
			is_at_target = true
			lerp_progress = 0.0

##
## Utility methods
##
func _find_zone_for_viewport_pos(viewport_pos: Vector2) -> Zone:
	"""Check if the given viewport position is within any defined zones and return that zone"""
	var pos_i = Vector2i(int(viewport_pos.x), int(viewport_pos.y))
	for zone in zones_config:
		if zone.rect.has_point(pos_i):
			return zone
	return null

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

##
## Mouse movement handling
##
func handle_mouse_input(viewport_pos: Vector2, is_touch: bool = false) -> void:
	"""Main entry point for mouse viewport position updates"""
	if scene_camera == null or mouse_target_marker == null:
		return

	if touch_lock_active and not is_touch:
		# Mouse input overrides touch lock.
		touch_lock_active = false
		touch_locked_zone = null
	
	last_mouse_viewport_pos = viewport_pos

	if touch_lock_active:
		_update_zone_and_arm_marker(viewport_pos)
		_update_head_target_marker(viewport_pos)
		return

	_update_zone_and_arm_marker(viewport_pos)
	_update_head_target_marker(viewport_pos)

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

##
## Mouse click handling
##
func handle_mouse_click(viewport_pos: Vector2, is_touch: bool = false) -> void:
	"""Handle click events in zones"""
	var clicked_zone = _find_zone_for_viewport_pos(viewport_pos)
	if is_touch:
		touch_locked_zone = clicked_zone
		touch_lock_active = (clicked_zone != null)
		if clicked_zone != null:
			_update_zone_and_arm_marker(viewport_pos)
			_update_head_target_marker(viewport_pos)
		else:
			current_zone = null
			is_at_target = true
			lerp_progress = 0.0
			lerp_target_transform = Transform3D()
			lerp_start_transform = Transform3D()
	if clicked_zone != null:
		if _is_debug:
			var action_name = clicked_zone.action.get_script().resource_path.get_file() if clicked_zone.action else "None"
			print("Clicked zone: ", clicked_zone.zone_name, " action: ", action_name)
		
		# Publish zone click to JS - web actions publish full details, others publish generic notification
		_publish_zone_click(clicked_zone, viewport_pos)

		_execute_zone_action(clicked_zone)

func _publish_zone_click(zone: Zone, viewport_pos: Vector2) -> void:
	"""Publish zone click to JavaScript
	
	For WebHandlerAction: publishes full action details
	For all other actions: publishes generic notification that TV is handling something
	"""
	if not OS.has_feature("web"):
		return
	if js_bridge == null:
		return
	
	if zone.action is WebHandlerAction:
		# Web actions: send detailed payload to JS for web content to handle
		var payload = {
			"zone_name": zone.zone_name,
			"action": int(zone.click_action),
			"viewport_x": viewport_pos.x,
			"viewport_y": viewport_pos.y
		}
		js_bridge.publish_event("handleGodotZoneClick", payload)
	else:
		# Non-web actions: send generic notification so JS can hide any web content
		var payload = {
			"zone_name": zone.zone_name,
			"action_type": zone.action.get_script().resource_path.get_file().trim_suffix(".gd")
		}
		js_bridge.publish_event("handleGodotGenericAction", payload)

func _execute_zone_action(zone: Zone) -> void:
	"""Execute the action associated with a zone"""
	if zone.action == null:
		return
	
	# Prepare execution context with references to needed nodes
	var context = {
		"primary_scene": primary_scene,
		"display_board_viewport": display_board_viewport,
		"scene_3d": self
	}
	
	# Execute the action
	zone.action.execute(context)

##
## Debug visualization methods
##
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
