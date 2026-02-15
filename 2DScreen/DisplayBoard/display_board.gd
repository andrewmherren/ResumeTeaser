extends SubViewport

## Manages DisplayBoard content by switching between different CanvasLayer panels.
## Each content panel should be a child CanvasLayer with a unique name as its identifier.
## Note: not currently used but maybe in the future?

## Dictionary mapping content IDs to their CanvasLayer nodes
## Populated automatically in _ready() by discovering child CanvasLayers
var content_panels: Dictionary = {}

## Currently visible content ID
var current_content_id: String = ""
var _is_debug: bool = OS.has_feature("debug")


func _ready() -> void:
	# Discover all CanvasLayer children and map them by name
	for child in get_children():
		if child is CanvasLayer:
			var content_id = child.name
			content_panels[content_id] = child
			if _is_debug:
				print("DisplayBoard: Registered content panel '%s'" % content_id)
	
	# Show the first panel by default if any exist
	if content_panels.size() > 0:
		var first_id = content_panels.keys()[0]
		show_content(first_id)
	else:
		ValidationHelper.warn_missing("CanvasLayer children for content management", "DisplayBoard")


## Switches to the specified content panel by ID (CanvasLayer name).
## Hides all other content panels.
## @param content_id: The name of the CanvasLayer to display
func show_content(content_id: String) -> void:
	if not content_panels.has(content_id):
		ValidationHelper.warn_missing("content ID '%s'" % content_id, "DisplayBoard")
		return
	
	# Hide all panels
	for panel in content_panels.values():
		panel.visible = false
	
	# Show requested panel
	content_panels[content_id].visible = true
	current_content_id = content_id
	if _is_debug:
		print("DisplayBoard: Switched to content '%s'" % content_id)


## Returns the currently visible content ID
func get_current_content() -> String:
	return current_content_id
