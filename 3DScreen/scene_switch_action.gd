extends ZoneAction
class_name SceneSwitchAction
## Switches to a different scene in the primary screen viewport

enum SceneType {
	SCENE_2D, ## Switch to 2D intro scene
	SCENE_3D, ## Switch to 3D scene (default)
	SCENE_BREAKOUT ## Switch to Breakout game
}

@export var target_scene: SceneType = SceneType.SCENE_3D

func execute(context: Dictionary) -> void:
	var primary_screen = context.get("primary_screen")
	if primary_screen == null:
		push_error("SceneSwitchAction: primary_screen not provided in context")
		return
	
	# Map our enum to primary_screen's ActiveScene enum
	var scene_id: int
	match target_scene:
		SceneType.SCENE_2D:
			scene_id = primary_screen.ActiveScene.SCENE_2D
		SceneType.SCENE_3D:
			scene_id = primary_screen.ActiveScene.SCENE_3D
		SceneType.SCENE_BREAKOUT:
			scene_id = primary_screen.ActiveScene.SCENE_BREAKOUT
		_:
			push_error("SceneSwitchAction: Unknown scene type: %d" % target_scene)
			return
	
	primary_screen.switch_to_scene(scene_id)
