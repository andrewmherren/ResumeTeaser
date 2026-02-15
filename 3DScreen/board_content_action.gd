extends ZoneAction
class_name BoardContentAction
## Updates the content displayed on the DisplayBoard viewport

@export var content_panel_name: String = "MainBoardCanvas" ## Name of the CanvasLayer to show in DisplayBoard

func execute(context: Dictionary) -> void:
	var display_board = context.get("display_board_viewport")
	if display_board == null:
		push_error("BoardContentAction: display_board_viewport not provided in context")
		return
	
	if content_panel_name.is_empty():
		push_warning("BoardContentAction: content_panel_name is empty")
		return
	
	display_board.show_content(content_panel_name)
