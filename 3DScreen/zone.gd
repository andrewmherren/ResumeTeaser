extends Resource
class_name Zone

enum ZoneAction {
	NONE,
	CHANGE_BOARD_CONTENT, ## Updates DisplayBoardViewport content
	SWITCH_SCENE, ## Changes which scene is visible in primary screen
	WEB_HANDLER ## Publishes zone click to JavaScript handler only
}

@export var zone_name: String = "Zone"
@export var x: int = 0
@export var y: int = 0
@export var width: int = 100
@export var height: int = 512
@export var target_marker_path: NodePath = NodePath()
@export var click_action: ZoneAction = ZoneAction.NONE
@export var action_data: String = "" ## Generic data for the action (content_id, scene_name, etc)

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
	if target_marker_path.is_empty():
		return null
	return scene_root.get_node_or_null(target_marker_path) as Marker3D
