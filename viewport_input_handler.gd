extends SubViewport
class_name ViewportInputHandler
## Base class for SubViewports that need to handle mouse input
## Provides standardized interface for mouse position updates and click events

## Emitted when mouse position changes within this viewport
signal mouse_moved(viewport_pos: Vector2)

## Emitted when a click occurs within this viewport
signal clicked(viewport_pos: Vector2)

## Called when mouse position is updated. Override in derived classes.
func handle_mouse_input(viewport_pos: Vector2) -> void:
	mouse_moved.emit(viewport_pos)

## Called when a click event occurs. Override in derived classes.
func handle_mouse_click(viewport_pos: Vector2) -> void:
	clicked.emit(viewport_pos)
