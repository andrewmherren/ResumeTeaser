extends Node3D

@export var look_at_target: NodePath
@export var pointer_target: NodePath
@export var left_arm_target: NodePath
@export var right_arm_target: NodePath
@export var left_leg_target: NodePath
@export var right_leg_target: NodePath

@onready var look_at_modifier_3d: LookAtModifier3D = get_node_or_null("Body/Face/Skeleton3D/LookAtModifier3D")
@onready var default_look_at_target: Marker3D = get_node_or_null("Body/Face/Skeleton3D/LookAtIKTarget")
@onready var body_skeleton: Skeleton3D = get_node_or_null("Body/Skeleton3D")
@onready var pointer_target_marker: Node3D = get_node_or_null("PointerTarget")
@onready var left_arm_ik: TwoBoneIK3D = get_node_or_null("Body/Skeleton3D/LeftArmIK")
@onready var right_arm_ik: TwoBoneIK3D = get_node_or_null("Body/Skeleton3D/RightArmIK")
@onready var left_leg_ik: TwoBoneIK3D = get_node_or_null("Body/Skeleton3D/LeftLegIK")
@onready var right_leg_ik: TwoBoneIK3D = get_node_or_null("Body/Skeleton3D/RightLegIK")
@onready var left_arm_ik_target: Marker3D = get_node_or_null("Body/Skeleton3D/LeftArmIKTarget")
@onready var right_arm_ik_target: Marker3D = get_node_or_null("Body/Skeleton3D/RightArmIKTarget")
@onready var left_leg_ik_target: Marker3D = get_node_or_null("Body/Skeleton3D/LeftLegIKTarget")
@onready var right_leg_ik_target: Marker3D = get_node_or_null("Body/Skeleton3D/RightLegIKTarget")

var look_at_target_node_ref: Node3D
var pointer_target_node_ref: Node3D
var left_arm_target_node_ref: Node3D
var right_arm_target_node_ref: Node3D
var left_leg_target_node_ref: Node3D
var right_leg_target_node_ref: Node3D

func _ready():
	var look_at_target_path := look_at_target if look_at_target else default_look_at_target.get_path()
	_ensure_skeleton_modifiers_enabled(body_skeleton)
	
	if look_at_target_path:
		# Resolve from Andrew root, then remap to a path relative to the modifier
		look_at_target_node_ref = get_node_or_null(look_at_target_path)
		if look_at_target_node_ref == null:
			push_error("Andrew: LookAt target node not found: %s" % look_at_target_path)
			return
		look_at_modifier_3d.target_node = look_at_modifier_3d.get_path_to(look_at_target_node_ref)
		
	_setup_ik_target(left_arm_ik, left_arm_ik_target, "LeftArm")
	_setup_ik_target(right_arm_ik, right_arm_ik_target, "RightArm")
	_setup_ik_target(left_leg_ik, left_leg_ik_target, "LeftLeg")
	_setup_ik_target(right_leg_ik, right_leg_ik_target, "RightLeg")

	pointer_target_node_ref = _resolve_external_target(pointer_target, "Pointer")
	left_arm_target_node_ref = _resolve_external_target(left_arm_target, "LeftArm")
	right_arm_target_node_ref = _resolve_external_target(right_arm_target, "RightArm")
	left_leg_target_node_ref = _resolve_external_target(left_leg_target, "LeftLeg")
	right_leg_target_node_ref = _resolve_external_target(right_leg_target, "RightLeg")

func _setup_ik_target(ik: TwoBoneIK3D, target_marker: Marker3D, label: String) -> void:
	if ik == null or target_marker == null:
		return
	if ik.setting_count < 1:
		push_error("Andrew: %s IK has no settings configured" % label)
		return

	var skeleton: Node = ik.get_parent()
	if skeleton == null:
		push_error("Andrew: %s IK has no parent Skeleton3D" % label)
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

func _enable_ik_modifier(ik: TwoBoneIK3D) -> void:
	if ik == null:
		return
	if ik.has_method("set_enabled"):
		ik.set_enabled(true)
	if ik.has_method("set_active"):
		ik.set_active(true)
	if _has_property(ik, "enabled"):
		ik.set("enabled", true)
	if _has_property(ik, "active"):
		ik.set("active", true)
	if _has_property(ik, "influence"):
		ik.set("influence", 1.0)

func _has_property(obj: Object, property_name: String) -> bool:
	if obj == null:
		return false
	for prop in obj.get_property_list():
		if prop.has("name") and prop.name == property_name:
			return true
	return false


func _resolve_external_target(target_path: NodePath, label: String) -> Node3D:
	if target_path.is_empty():
		return null
	var target_node = get_node_or_null(target_path)
	if target_node == null:
		push_error("Andrew: %s external target node not found: %s" % [label, target_path])
		return null
	return target_node

func _process(_delta: float) -> void:
	if pointer_target_node_ref != null and pointer_target_marker != null:
		pointer_target_marker.global_transform = pointer_target_node_ref.global_transform
	if left_arm_target_node_ref != null and left_arm_ik_target != null:
		left_arm_ik_target.global_transform = left_arm_target_node_ref.global_transform
	if right_arm_target_node_ref != null and right_arm_ik_target != null:
		right_arm_ik_target.global_transform = right_arm_target_node_ref.global_transform
	if left_leg_target_node_ref != null and left_leg_ik_target != null:
		left_leg_ik_target.global_transform = left_leg_target_node_ref.global_transform
	if right_leg_target_node_ref != null and right_leg_ik_target != null:
		right_leg_ik_target.global_transform = right_leg_target_node_ref.global_transform
