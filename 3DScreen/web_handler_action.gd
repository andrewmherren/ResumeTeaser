extends ZoneAction
class_name WebHandlerAction
## Publishes zone click event to JavaScript (web builds only)
## Does nothing in Godot - handled by 3d_scene's _publish_zone_click()

func execute(_context: Dictionary) -> void:
	# This action is handled specially by 3d_scene before execute() is called
	# The zone click is published to JavaScript and this does nothing
	pass
