extends Node3D

# Core components
@export var body_skeleton: Skeleton3D
@export var look_at_modifier_3d: LookAtModifier3D

# IK Modifiers
@export var left_arm_ik: TwoBoneIK3D
@export var right_arm_ik: TwoBoneIK3D
@export var left_leg_ik: TwoBoneIK3D
@export var right_leg_ik: TwoBoneIK3D

# Internal IK Targets (part of the skeleton hierarchy)
@export var left_arm_ik_target: Marker3D
@export var right_arm_ik_target: Marker3D
@export var left_leg_ik_target: Marker3D
@export var right_leg_ik_target: Marker3D
# Pointer target - parent of left arm IK visual (CSG cylinder + target)
@export var pointer_target: Node3D
# External tracking targets (continuously update internal targets)
@export var look_at_target: Node3D ## External node for head/eye tracking
@export var left_arm_track_target: Node3D ## External node to track with left arm
@export var right_arm_track_target: Node3D ## External node to track with right arm
@export var left_leg_track_target: Node3D ## External node to track with left leg
@export var right_leg_track_target: Node3D ## External node to track with right leg

func _ready():
	_ensure_skeleton_modifiers_enabled(body_skeleton)
	
	if look_at_modifier_3d != null and look_at_target != null:
		look_at_modifier_3d.target_node = look_at_modifier_3d.get_path_to(look_at_target)
		
	_setup_ik_target(left_arm_ik, left_arm_ik_target, "LeftArm")
	_setup_ik_target(right_arm_ik, right_arm_ik_target, "RightArm")
	_setup_ik_target(left_leg_ik, left_leg_ik_target, "LeftLeg")
	_setup_ik_target(right_leg_ik, right_leg_ik_target, "RightLeg")

func _setup_ik_target(ik: TwoBoneIK3D, target_marker: Marker3D, label: String) -> void:
	if not ValidationHelper.assert_optional(ik, "IK has no settings configured", "Character"):
		return
	if not ValidationHelper.assert_optional(target_marker, "%s target marker not found" % label, "Character"):
		return
	if ik.setting_count < 1:
		push_error("Character: %s IK has no settings configured" % label)
		return

	var skeleton: Node = ik.get_parent()
	if skeleton == null:
		push_error("Character: %s IK has no parent Skeleton3D" % label)
		return

	# Target path should be relative to the IK node, not the Skeleton3D.
	var resolved_path = ik.get_path_to(target_marker)
	ik.set_target_node(0, resolved_path)
	_enable_ik_modifier(ik)

func _ensure_skeleton_modifiers_enabled(skeleton: Skeleton3D) -> void:
	if skeleton == null:
		return
	if _has_property(skeleton, "modifier_callback_mode_process"):
		# 0 = physics, 1 = idle, 2 = manual
		skeleton.set("modifier_callback_mode_process", 1)

func _enable_ik_modifier(ik: IKModifier3D) -> void:
	"""Enable a SkeletonModifier3D IK modifier. Just needs to set the 'active' property."""
	if ik == null:
		return
	ik.active = true

func _has_property(obj: Object, property_name: String) -> bool:
	if obj == null:
		return false
	for prop in obj.get_property_list():
		if prop.has("name") and prop.name == property_name:
			return true
	return false

func _process(_delta: float) -> void:
	"""Continuously update internal targets from external tracking targets"""
	# Update pointer target (parent of left arm visual) from external tracking
	if left_arm_track_target != null and pointer_target != null:
		pointer_target.global_transform = left_arm_track_target.global_transform
	
	if right_arm_track_target != null and right_arm_ik_target != null:
		right_arm_ik_target.global_transform = right_arm_track_target.global_transform
	if left_leg_track_target != null and left_leg_ik_target != null:
		left_leg_ik_target.global_transform = left_leg_track_target.global_transform
	if right_leg_track_target != null and right_leg_ik_target != null:
		right_leg_ik_target.global_transform = right_leg_track_target.global_transform
