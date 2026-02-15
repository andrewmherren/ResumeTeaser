extends Resource
class_name Zone

@export var zone_name: String = "Zone"
@export var x: int = 0
@export var y: int = 0
@export var width: int = 100
@export var height: int = 512
@export var target_marker_path: NodePath = NodePath() ## Use scene-unique names (%) for hierarchy independence
@export var action: ZoneAction = null ## Action to execute when zone is clicked (SceneSwitchAction, BoardContentAction, etc.)

var rect: Rect2i

func _init(p_name: String = "", p_x: int = 0, p_y: int = 0, p_width: int = 100, p_height: int = 512, p_marker_path: NodePath = NodePath()):
	zone_name = p_name
	x = p_x
	y = p_y
	width = p_width
	height = p_height
	target_marker_path = p_marker_path
	rect = Rect2i(x, y, width, height)

func update_rect():
	rect = Rect2i(x, y, width, height)

func get_target_marker(scene_root: Node) -> Marker3D:
	"""Get the IK target marker for this zone.
	Returns null if path is empty or node not found.
	Use scene-unique names (%) in target_marker_path for hierarchy-independent references."""
	if target_marker_path.is_empty():
		return null
	
	var marker = scene_root.get_node_or_null(target_marker_path) as Marker3D
	if not ValidationHelper.assert_optional(marker, "Target marker not found at path '%s'" % target_marker_path, zone_name):
		return null
	return marker
