extends MeshInstance3D

# Blink settings
@export var blink_interval: float = 4.0 # Time between blinks in seconds
@export var blink_duration: float = 0.15 # How long the blink lasts in seconds
@export var eye_material_left_slot: int = 3 # Material slot for left eye
@export var eye_material_right_slot: int = 4 # Material slot for right eye
@export var blink_material: Material # Material to use for blinking (closed eyes)

# Materials
var original_eye_material_left: Material
var original_eye_material_right: Material

# Blinking state
var is_blinking: bool = false
var blink_timer: float = 0.0
var time_until_next_blink: float = 0.0

func _ready():
	# Store the original eye materials
	original_eye_material_left = get_active_material(eye_material_left_slot).duplicate()
	original_eye_material_right = get_active_material(eye_material_right_slot).duplicate()
	
	if not blink_material:
		push_error("Blink material not assigned! Please assign a material in the inspector.")
		return
	
	# Initialize the blink timer
	time_until_next_blink = blink_interval

func _process(delta: float):
	if not blink_material:
		return
	
	# Update time until next blink
	time_until_next_blink -= delta
	
	# If it's time to blink
	if time_until_next_blink <= 0.0 and not is_blinking:
		start_blink()
	
	# If currently blinking, update blink state
	if is_blinking:
		blink_timer -= delta
		if blink_timer <= 0.0:
			end_blink()

func start_blink() -> void:
	"""Start the blink animation"""
	is_blinking = true
	blink_timer = blink_duration
	
	# Swap to blink material
	set_surface_override_material(eye_material_left_slot, blink_material)
	set_surface_override_material(eye_material_right_slot, blink_material)

func end_blink() -> void:
	"""End the blink animation"""
	is_blinking = false
	
	# Restore original eye materials
	set_surface_override_material(eye_material_left_slot, original_eye_material_left)
	set_surface_override_material(eye_material_right_slot, original_eye_material_right)
	
	# Reset the blink timer with some randomness for natural blinking
	time_until_next_blink = blink_interval + randf_range(-0.5, 1.0)
