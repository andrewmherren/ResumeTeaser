extends Resource
class_name Zone

enum ZoneAction {
	NONE,
	CHANGE_BOARD_CONTENT, ## Updates DisplayBoardViewport content
	SWITCH_SCENE, ## Changes which scene is visible in primary screen
	WEB_HANDLER ## Publishes zone click to JavaScript handler only
}

enum SceneTarget {
	SCENE_2D,
	SCENE_BREAKOUT
}

enum BoardContent {
	MAIN_BOARD
}

@export var zone_name: String = "Zone"
@export var x: int = 0
@export var y: int = 0
@export var width: int = 100
@export var height: int = 512
@export var target_marker_path: NodePath = NodePath() ## Use scene-unique names (%) for hierarchy independence
@export var click_action: ZoneAction = ZoneAction.NONE
@export var board_content: BoardContent = BoardContent.MAIN_BOARD
@export var scene_target: SceneTarget = SceneTarget.SCENE_2D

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
	if marker == null:
		push_warning("Zone '%s': Target marker not found at path '%s'" % [zone_name, target_marker_path])
	return marker
