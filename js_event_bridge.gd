class_name JSEventBridge extends Node
## Utility class for standardized JavaScript bridge communication
##
## Handles bidirectional communication between Godot and JavaScript:
## - register_callback(): Register Godot functions that JS can call
## - publish_event(): Send events from Godot to JS
## 
## Automatically handles web platform checks and callback lifecycle management
## to prevent garbage collection issues.

var _callbacks: Dictionary = {} ## Store callbacks to prevent GC

func register_callback(callback_name: String, callable: Callable) -> void:
	"""Register a Godot callable that JavaScript can invoke
	
	Args:
		callback_name: Name to expose on window object (e.g., "godotSetMousePosition")
		callable: The Godot function to call when JS invokes the callback
	
	Example:
		js_bridge.register_callback("godotSetMousePosition", _on_js_mouse_position)
		// JavaScript can now call: window.godotSetMousePosition([x, y])
	"""
	if not OS.has_feature("web"):
		return
	
	# Create JavaScript-compatible callback
	var js_callback = JavaScriptBridge.create_callback(callable)
	
	# Store to prevent garbage collection
	_callbacks[callback_name] = js_callback
	
	# Register with window object
	var window = JavaScriptBridge.get_interface("window")
	if window:
		window.set(callback_name, js_callback)
	else:
		push_warning("JSEventBridge: Could not get window interface for callback '%s'" % callback_name)

func publish_event(event_name: String, data: Dictionary = {}) -> void:
	"""Publish an event from Godot to JavaScript
	
	Args:
		event_name: Name of the JavaScript function to call on window object
		data: Dictionary payload to pass (will be JSON-stringified)
	
	Example:
		js_bridge.publish_event("handleGodotZoneClick", {"zone": "contact", "action": 2})
		// JavaScript receives: window.handleGodotZoneClick({"zone": "contact", "action": 2})
	"""
	if not OS.has_feature("web"):
		return
	
	var window = JavaScriptBridge.get_interface("window")
	if window == null:
		push_warning("JSEventBridge: Could not get window interface for event '%s'" % event_name)
		return
	
	var json_string = JSON.stringify(data)
	JavaScriptBridge.eval("window.%s(%s)" % [event_name, json_string])

func unregister_callback(callback_name: String) -> void:
	"""Remove a registered callback (useful for cleanup)
	
	Args:
		callback_name: Name of the callback to remove
	"""
	if not OS.has_feature("web"):
		return
	
	if _callbacks.has(callback_name):
		_callbacks.erase(callback_name)
		
		var window = JavaScriptBridge.get_interface("window")
		if window:
			window.set(callback_name, null)

func _exit_tree() -> void:
	"""Cleanup all callbacks when bridge is destroyed"""
	_callbacks.clear()
