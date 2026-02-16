extends ViewportInputHandler

enum ActiveScene {
	SCENE_PRESENTED_BY,
	SCENE_3D,
	SCENE_BREAKOUT
}

signal scene_changed(scene: ActiveScene)

## Internal class to hold scene configuration
class SceneConfig:
	var texture_rect: TextureRect
	var shader_material: ShaderMaterial
	
	func _init(rect: TextureRect, material: ShaderMaterial) -> void:
		texture_rect = rect
		shader_material = material

@export var screen_presented_by_texture_rect: TextureRect
@export var screen_3d_texture_rect: TextureRect
@export var screen_breakout_texture_rect: TextureRect
@export var scene_3d_viewport: ViewportInputHandler
@export var scene_breakout_viewport: ViewportInputHandler
@export var intro_duration: float = 3.0 ## Duration of intro before switching to 3D scene
@export var scene_fade_duration: float = 0.25 ## Duration of fade in/out transitions

var texture_rect_global_rect: Rect2
var viewport_size: Vector2i
var current_scene: ActiveScene = ActiveScene.SCENE_PRESENTED_BY
var last_viewport_pos: Vector2 # Store last position for click handling
var is_transitioning: bool = false # Prevent overlapping transitions
var scenes: Dictionary = {} # Maps ActiveScene enum -> SceneConfig
var _is_debug: bool = OS.has_feature("debug")

func _ready() -> void:
	if screen_3d_texture_rect != null:
		texture_rect_global_rect = screen_3d_texture_rect.get_global_rect()
	if scene_3d_viewport != null:
		viewport_size = scene_3d_viewport.size
	
	# Initialize scene registry
	if screen_presented_by_texture_rect != null:
		var material_2d = screen_presented_by_texture_rect.material as ShaderMaterial
		scenes[ActiveScene.SCENE_PRESENTED_BY] = SceneConfig.new(screen_presented_by_texture_rect, material_2d)
		if material_2d:
			material_2d.set_shader_parameter("fade", 0.0)
	
	if screen_3d_texture_rect != null:
		var material_3d = screen_3d_texture_rect.material as ShaderMaterial
		scenes[ActiveScene.SCENE_3D] = SceneConfig.new(screen_3d_texture_rect, material_3d)
		if material_3d:
			material_3d.set_shader_parameter("fade", 0.0)
	
	if screen_breakout_texture_rect != null:
		var material_breakout = screen_breakout_texture_rect.material as ShaderMaterial
		scenes[ActiveScene.SCENE_BREAKOUT] = SceneConfig.new(screen_breakout_texture_rect, material_breakout)
		if material_breakout:
			material_breakout.set_shader_parameter("fade", 0.0)
	
	# Wire Breakout's primary_scene export
	if scene_breakout_viewport != null:
		scene_breakout_viewport.primary_scene = self
	
	# Start with PresentedBy scene (use 0.0 to force instant setup even though current_scene defaults to SCENE_PRESENTED_BY)
	switch_to_scene(ActiveScene.SCENE_PRESENTED_BY, 0.0)

# Note: start_intro_sequence() is called by main_scene after TV power-up animation
func start_intro_sequence() -> void:
	"""Start the intro sequence - wait intro_duration then transition from PresentedBy to 3D"""
	if _is_debug:
		print("Starting intro timer (", intro_duration, " seconds)")
	
	# Wait intro_duration seconds before switching to 3D scene
	await get_tree().create_timer(intro_duration).timeout
	switch_to_scene(ActiveScene.SCENE_3D)

func switch_to_scene(scene: ActiveScene, fade_duration: float = -1.0) -> void:
	"""Switch between scenes with optional fade to black transition
	
	Args:
		scene: The scene to switch to
		fade_duration: Duration of fade effect. -1.0 uses scene_fade_duration (default), 0.0 for instant switch
	"""
	# Use scene_fade_duration if default value passed
	if fade_duration < 0.0:
		fade_duration = scene_fade_duration
	
	# Skip if already on this scene and using fade (fade transitions don't re-apply)
	if scene == current_scene and fade_duration > 0.0:
		return
	
	# Instant switch if no fade requested
	if fade_duration == 0.0:
		# Hide all scenes
		for scene_key in scenes:
			var config: SceneConfig = scenes[scene_key]
			if config.texture_rect != null:
				config.texture_rect.visible = (scene_key == scene)
		
		current_scene = scene
		scene_changed.emit(scene)
		if _is_debug:
			var scene_name = _get_scene_name(scene)
			print("Switched to scene: ", scene_name)
		return
	
	# If already in the process of transitioning, ignore new requests to prevent overlap
	if is_transitioning:
		return
	
	# Validate scene configs exist
	if not scenes.has(current_scene) or not scenes.has(scene):
		push_warning("Scene configuration not found, falling back to instant switch")
		switch_to_scene(scene, 0.0) # Recursive call with no fade. The scene may exist but not be in the registry.
		return
	
	var current_config: SceneConfig = scenes[current_scene]
	var target_config: SceneConfig = scenes[scene]
	
	if current_config.shader_material == null or target_config.shader_material == null:
		push_warning("Shader materials not found, falling back to instant switch")
		switch_to_scene(scene, 0.0) # Recursive call with no fade. The scene may exist but not have a shader material.
		return
	
	is_transitioning = true
	
	# Phase 1: Fade current scene to black
	var fade_out_tween = create_tween()
	fade_out_tween.tween_method(
		func(value: float): current_config.shader_material.set_shader_parameter("fade", value),
		0.0, 1.0, fade_duration
	)
	await fade_out_tween.finished
	
	# Phase 2: Switch scenes (invisible to user since faded to black)
	# Show target scene but keep it faded out
	if target_config.texture_rect != null:
		target_config.texture_rect.visible = true
		target_config.shader_material.set_shader_parameter("fade", 1.0) # Start target faded out
	
	# Hide the old scene
	if current_config.texture_rect != null:
		current_config.texture_rect.visible = false
	
	# Update current scene
	current_scene = scene
	scene_changed.emit(scene)
	
	# Phase 3: Fade new scene from black
	var fade_in_tween = create_tween()
	fade_in_tween.tween_method(
		func(value: float): target_config.shader_material.set_shader_parameter("fade", value),
		1.0, 0.0, fade_duration
	)
	await fade_in_tween.finished
	
	# Reset source scene fade for next transition
	current_config.shader_material.set_shader_parameter("fade", 0.0)
	
	is_transitioning = false
	if _is_debug:
		var scene_name = _get_scene_name(scene)
		print("Faded to scene: ", scene_name)

func _get_scene_name(scene: ActiveScene) -> String:
	"""Helper to convert scene enum to readable name"""
	match scene:
		ActiveScene.SCENE_PRESENTED_BY:
			return "2D"
		ActiveScene.SCENE_3D:
			return "3D"
		ActiveScene.SCENE_BREAKOUT:
			return "BREAKOUT"
		_:
			return "UNKNOWN"

func handle_mouse_input(mouse_pos: Vector2, is_touch: bool = false) -> void:
	"""Handle mouse position updates from parent and route to active scene"""
	if texture_rect_global_rect.size.x <= 0.0 or texture_rect_global_rect.size.y <= 0.0:
		return
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	
	# Mouse position is in PrimaryScene viewport coords. Map to TextureRect local space.
	var local_pos = mouse_pos - texture_rect_global_rect.position
	
	# Clamp to the rect bounds to avoid out-of-range values
	var max_rect = texture_rect_global_rect.size - Vector2.ONE
	local_pos.x = clamp(local_pos.x, 0.0, max_rect.x)
	local_pos.y = clamp(local_pos.y, 0.0, max_rect.y)
	
	# Map to viewport pixel coordinates (0 to viewport_size)
	var viewport_pos = Vector2(
		(local_pos.x / texture_rect_global_rect.size.x) * float(viewport_size.x),
		(local_pos.y / texture_rect_global_rect.size.y) * float(viewport_size.y)
	)
	
	# Store for click handling
	last_viewport_pos = viewport_pos
	
	# Route mouse position to the active scene
	match current_scene:
		ActiveScene.SCENE_3D:
			if scene_3d_viewport != null:
				scene_3d_viewport.handle_mouse_input(viewport_pos, is_touch)
		ActiveScene.SCENE_BREAKOUT:
			if scene_breakout_viewport != null:
				scene_breakout_viewport.handle_mouse_input(viewport_pos, is_touch)

func handle_mouse_click(mouse_pos: Vector2, is_touch: bool = false) -> void:
	"""Handle click events and route to the active scene"""
	# Use stored last_viewport_pos for consistency with mouse tracking
	var click_pos = last_viewport_pos if last_viewport_pos != Vector2.ZERO else mouse_pos
	
	match current_scene:
		ActiveScene.SCENE_3D:
			if scene_3d_viewport != null:
				scene_3d_viewport.handle_mouse_click(click_pos, is_touch)
		ActiveScene.SCENE_BREAKOUT:
			if scene_breakout_viewport != null:
				scene_breakout_viewport.handle_mouse_click(click_pos, is_touch)
