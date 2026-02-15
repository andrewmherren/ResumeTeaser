extends SubViewport

enum ActiveScene {
	SCENE_2D,
	SCENE_3D,
	SCENE_BREAKOUT
}

signal scene_changed(scene: ActiveScene)

@export var screen_2d_texture_rect: TextureRect
@export var screen_3d_texture_rect: TextureRect
@export var screen_breakout_texture_rect: TextureRect
@export var scene_3d_viewport: SubViewport
@export var scene_breakout_viewport: SubViewport
@export var intro_duration: float = 3.0 ## Duration of intro before switching to 3D scene
@export var scene_fade_duration: float = 0.25 ## Duration of fade in/out transitions

var texture_rect_global_rect: Rect2
var viewport_size: Vector2i
var can_set_mouse_viewport_pos: bool = false
var current_scene: ActiveScene = ActiveScene.SCENE_2D
var last_viewport_pos: Vector2 # Store last position for click handling
var is_transitioning: bool = false # Prevent overlapping transitions
var shader_material_2d: ShaderMaterial
var shader_material_3d: ShaderMaterial
var shader_material_breakout: ShaderMaterial
var _is_debug: bool = OS.has_feature("debug")

func _ready() -> void:
	if screen_3d_texture_rect != null:
		texture_rect_global_rect = screen_3d_texture_rect.get_global_rect()
	if scene_3d_viewport != null:
		viewport_size = scene_3d_viewport.size
		can_set_mouse_viewport_pos = scene_3d_viewport.has_method("set_mouse_viewport_pos")
	
	# Get shader materials for fade control
	if screen_2d_texture_rect != null:
		shader_material_2d = screen_2d_texture_rect.material as ShaderMaterial
	if screen_3d_texture_rect != null:
		shader_material_3d = screen_3d_texture_rect.material as ShaderMaterial
	if screen_breakout_texture_rect != null:
		shader_material_breakout = screen_breakout_texture_rect.material as ShaderMaterial
	
	# Ensure all scenes start fully visible
	if shader_material_2d:
		shader_material_2d.set_shader_parameter("fade", 0.0)
	if shader_material_3d:
		shader_material_3d.set_shader_parameter("fade", 0.0)
	if shader_material_breakout:
		shader_material_breakout.set_shader_parameter("fade", 0.0)
	
	# Wire Breakout's primary_screen export (Breakout root script wires to playfield)
	if scene_breakout_viewport != null:
		scene_breakout_viewport.primary_screen = self
	
	# Start with 2D scene (use 0.0 to force instant setup even though current_scene defaults to SCENE_2D)
	switch_to_scene(ActiveScene.SCENE_2D, 0.0)
	# Note: start_intro_sequence() is called by main_scene after TV power-up animation

func start_intro_sequence() -> void:
	"""Start the intro sequence - wait intro_duration then transition from 2D to 3D"""
	if _is_debug:
		print("Starting intro timer (", intro_duration, " seconds)")
	
	# Wait intro_duration seconds before switching to 3D scene
	await get_tree().create_timer(intro_duration).timeout
	switch_to_scene(ActiveScene.SCENE_3D)

func switch_to_scene(scene: ActiveScene, fade_duration: float = -1.0) -> void:
	"""Switch between 2D and 3D scenes with optional fade to black transition
	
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
		if screen_2d_texture_rect != null:
			screen_2d_texture_rect.visible = (scene == ActiveScene.SCENE_2D)
		if screen_3d_texture_rect != null:
			screen_3d_texture_rect.visible = (scene == ActiveScene.SCENE_3D)
		if screen_breakout_texture_rect != null:
			screen_breakout_texture_rect.visible = (scene == ActiveScene.SCENE_BREAKOUT)
		
		current_scene = scene
		scene_changed.emit(scene)
		if _is_debug:
			var scene_name = "2D" if scene == ActiveScene.SCENE_2D else "3D" if scene == ActiveScene.SCENE_3D else "BREAKOUT"
			print("Switched to scene: ", scene_name)
		return
	
	# Fade transition
	if is_transitioning:
		return
	
	is_transitioning = true
	
	# Get the materials for current and target scenes
	var current_material: ShaderMaterial = null
	var target_material: ShaderMaterial = null
	var target_texture_rect: TextureRect = null
	
	if current_scene == ActiveScene.SCENE_2D:
		current_material = shader_material_2d
		target_material = shader_material_3d if scene == ActiveScene.SCENE_3D else shader_material_breakout
		target_texture_rect = screen_3d_texture_rect if scene == ActiveScene.SCENE_3D else screen_breakout_texture_rect
	elif current_scene == ActiveScene.SCENE_3D:
		current_material = shader_material_3d
		target_material = shader_material_2d if scene == ActiveScene.SCENE_2D else shader_material_breakout
		target_texture_rect = screen_2d_texture_rect if scene == ActiveScene.SCENE_2D else screen_breakout_texture_rect
	else: # current_scene == SCENE_BREAKOUT
		current_material = shader_material_breakout
		target_material = shader_material_2d if scene == ActiveScene.SCENE_2D else shader_material_3d
		target_texture_rect = screen_2d_texture_rect if scene == ActiveScene.SCENE_2D else screen_3d_texture_rect
	
	if current_material == null or target_material == null:
		push_warning("Shader materials not found, falling back to instant switch")
		is_transitioning = false
		switch_to_scene(scene, 0.0) # Recursive call with no fade
		return
	
	# Phase 1: Fade current scene to black
	var fade_out_tween = create_tween()
	fade_out_tween.tween_method(
		func(value: float): current_material.set_shader_parameter("fade", value),
		0.0, 1.0, fade_duration
	)
	await fade_out_tween.finished
	
	# Phase 2: Switch scenes (invisible to user since faded to black)
	if target_texture_rect != null:
		target_texture_rect.visible = true
		target_material.set_shader_parameter("fade", 1.0) # Start target faded out
	
	# Hide the old scene
	if current_scene == ActiveScene.SCENE_2D and screen_2d_texture_rect != null:
		screen_2d_texture_rect.visible = false
	elif current_scene == ActiveScene.SCENE_3D and screen_3d_texture_rect != null:
		screen_3d_texture_rect.visible = false
	elif current_scene == ActiveScene.SCENE_BREAKOUT and screen_breakout_texture_rect != null:
		screen_breakout_texture_rect.visible = false
	
	# Update current scene
	current_scene = scene
	scene_changed.emit(scene)
	
	# Phase 3: Fade new scene from black
	var fade_in_tween = create_tween()
	fade_in_tween.tween_method(
		func(value: float): target_material.set_shader_parameter("fade", value),
		1.0, 0.0, fade_duration
	)
	await fade_in_tween.finished
	
	# Reset source scene fade for next transition
	current_material.set_shader_parameter("fade", 0.0)
	
	is_transitioning = false
	if _is_debug:
		var scene_name = "2D" if scene == ActiveScene.SCENE_2D else "3D" if scene == ActiveScene.SCENE_3D else "BREAKOUT"
		print("Faded to scene: ", scene_name)

func set_mouse_position(mouse_pos: Vector2) -> void:
	if texture_rect_global_rect.size.x <= 0.0 or texture_rect_global_rect.size.y <= 0.0:
		return
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	
	# Mouse position is in PostProcessScene viewport coords. Map to TextureRect local space.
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
	
	# Route mouse position to the active scene
	match current_scene:
		ActiveScene.SCENE_3D:
			if scene_3d_viewport != null and scene_3d_viewport.has_method("set_mouse_viewport_pos"):
				scene_3d_viewport.set_mouse_viewport_pos(viewport_pos)
		ActiveScene.SCENE_BREAKOUT:
			if scene_breakout_viewport != null and scene_breakout_viewport.has_method("set_mouse_viewport_pos"):
				scene_breakout_viewport.set_mouse_viewport_pos(viewport_pos)
	
	# Store for click handling
	last_viewport_pos = viewport_pos

func handle_click(_mouse_pos: Vector2) -> void:
	"""Handle click events, routing to the active scene"""
	# _mouse_pos is in viewport coordinates (0 to viewport_size)
	# We use last_viewport_pos since we continuously update it via set_mouse_position
	match current_scene:
		ActiveScene.SCENE_3D:
			if scene_3d_viewport != null and scene_3d_viewport.has_method("handle_click"):
				scene_3d_viewport.handle_click(last_viewport_pos)
		ActiveScene.SCENE_BREAKOUT:
			if scene_breakout_viewport != null and scene_breakout_viewport.has_method("handle_click"):
				scene_breakout_viewport.handle_click(last_viewport_pos)
