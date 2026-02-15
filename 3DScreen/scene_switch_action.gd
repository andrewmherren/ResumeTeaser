extends ZoneAction
class_name SceneSwitchAction
## Switches to a different scene in the primary screen viewport

enum SceneType {
	SCENE_PRESENTED_BY, ## Switch to 2D intro scene
	SCENE_3D, ## Switch to 3D scene (default)
	SCENE_BREAKOUT ## Switch to Breakout game
}

@export var target_scene: SceneType = SceneType.SCENE_3D

func execute(context: Dictionary) -> void:
	var primary_scene = context.get("primary_scene")
	if not ValidationHelper.assert_required(primary_scene, "primary_scene not provided in context", "SceneSwitchAction"):
		return
	
	# Map our enum to primary_scene's ActiveScene enum
	var scene_id: int
	match target_scene:
		SceneType.SCENE_PRESENTED_BY:
			scene_id = primary_scene.ActiveScene.SCENE_PRESENTED_BY
		SceneType.SCENE_3D:
			scene_id = primary_scene.ActiveScene.SCENE_3D
		SceneType.SCENE_BREAKOUT:
			scene_id = primary_scene.ActiveScene.SCENE_BREAKOUT
		_:
			ValidationHelper.error_missing("scene type: %d" % target_scene, "SceneSwitchAction")
			return
	
	primary_scene.switch_to_scene(scene_id)
