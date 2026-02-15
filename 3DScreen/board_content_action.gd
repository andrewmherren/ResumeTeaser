extends ZoneAction
class_name BoardContentAction
## Updates the content displayed on the DisplayBoard viewport

@export var content_panel_name: String = "MainBoardCanvas" ## Name of the CanvasLayer to show in DisplayBoard

func execute(context: Dictionary) -> void:
	var display_board = context.get("display_board_viewport")
	if not ValidationHelper.assert_required(display_board, "display_board_viewport not provided in context", "BoardContentAction"):
		return
	
	if not ValidationHelper.assert_optional(content_panel_name, "content_panel_name is empty", "BoardContentAction"):
		return
	
	display_board.show_content(content_panel_name)
