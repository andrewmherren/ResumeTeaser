extends Resource
class_name ZoneAction
## Base class for zone click actions
## Subclasses implement specific behaviors (scene switching, board updates, etc.)

## Execute the action. Override in subclasses.
## @param _context: Dictionary with references to needed nodes (primary_screen, display_board, etc.)
func execute(_context: Dictionary) -> void:
	push_warning("ZoneAction.execute() not implemented in subclass: %s" % get_script().resource_path)
