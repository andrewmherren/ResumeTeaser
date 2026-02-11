extends SubViewport

@export var scene_camera: Camera3D
@export var mouse_target_marker: Marker3D
@export var point_at_marker: Marker3D # For arm IK - lerps between zone markers
@export var enable_zone_system: bool = true
@export var zones_config: Array[Zone] = []
@export var lerp_duration: float = 0.5
@export var target_distance: float = 2.0
@export var debug_mouse_coords: bool = false
@export var debug_zone_visualization: bool = true

var target_plane_origin: Vector3
var debug_frame_count: int = 0
var last_mouse_viewport_pos: Vector2
var current_zone: Zone = null
var lerp_progress: float = 0.0
var lerp_start_transform: Transform3D
var lerp_target_transform: Transform3D
var debug_raycast_marker: Node3D
var debug_zone_meshes: Array[MeshInstance3D] = []

func _ready() -> void:
	if scene_camera == null:
		scene_camera = get_node_or_null("Camera3D")
		if scene_camera == null:
			push_error("Camera3D not found in 3DScene SubViewport!")
	
	if mouse_target_marker == null:
		mouse_target_marker = get_node_or_null("AndrewLookAtTarget")
		if mouse_target_marker == null:
			push_error("Marker3D not found in 3DScene SubViewport!")
	
	if mouse_target_marker != null:
		target_plane_origin = mouse_target_marker.global_position
	
	if enable_zone_system:
		# Ensure all zone rects are up to date
		for zone in zones_config:
			zone.update_rect()
		
		# Setup debug visualization if enabled
		if debug_zone_visualization:
			_setup_debug_visualization()

func _process(delta: float) -> void:
	if enable_zone_system and lerp_progress < 1.0 and point_at_marker != null:
		lerp_progress += delta / lerp_duration
		if current_zone != null:
			var target_marker = current_zone.get_target_marker(self )
			if target_marker != null:
				var lerp_amount = clamp(lerp_progress, 0.0, 1.0)
				point_at_marker.global_transform = lerp_start_transform.interpolate_with(lerp_target_transform, lerp_amount)

func _find_zone_for_viewport_pos(viewport_pos: Vector2) -> Zone:
	var pos_i = Vector2i(int(viewport_pos.x), int(viewport_pos.y))
	for zone in zones_config:
		if zone.rect.has_point(pos_i):
			return zone
	return null

func set_mouse_viewport_pos(viewport_pos: Vector2) -> void:
	if scene_camera == null or mouse_target_marker == null:
		return
	
	last_mouse_viewport_pos = viewport_pos
	
	# Debug mouse coordinates
	if debug_mouse_coords:
		debug_frame_count += 1
		if debug_frame_count >= 60:
			print("=== 3DSCENE DEBUG ===")
			print("Received viewport_pos from PrimaryScreen: ", viewport_pos)
			print("SubViewport size: ", size)
			print("Target plane origin: ", target_plane_origin)
			debug_frame_count = 0
	
	# Check for zone changes if zone system is enabled
	if enable_zone_system:
		var new_zone = _find_zone_for_viewport_pos(viewport_pos)
		if new_zone != current_zone:
			current_zone = new_zone
			if current_zone != null and point_at_marker != null:
				var target_marker = current_zone.get_target_marker(self )
				if target_marker != null:
					# Start lerp to the new zone's marker for arm pointing
					lerp_start_transform = point_at_marker.global_transform
					lerp_target_transform = target_marker.global_transform
					lerp_progress = 0.0
					print("Zone changed to: ", current_zone.zone_name)
	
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
	
	# Debug visualization
	if debug_zone_visualization:
		_update_debug_visualization(viewport_pos, target_position, ray_origin, ray_direction)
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

func _update_debug_visualization(viewport_pos: Vector2, world_pos: Vector3, _ray_origin: Vector3, _ray_direction: Vector3) -> void:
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
		
		# Debug: Print zone corner positions every 60 frames
		debug_frame_count += 1
		if debug_frame_count >= 60 and i == 0:
			print("=== Frame Debug ===")
			print("Mouse viewport pos: ", viewport_pos)
			print("Mouse world pos: ", world_pos)
			for j in range(4):
				print("  Zone corner ", j, " viewport: ", corners_viewport[j], " world: ", corners_world[j])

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
