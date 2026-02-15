## Validation Helper - Centralized error and warning handling
## Provides consistent patterns for checking required nodes/resources and logging messages

class_name ValidationHelper

## Check if a required node/resource is null and log error
## Returns true if valid (not null), false if missing
static func assert_required(node: Variant, description: String, context: String = "") -> bool:
	if node == null:
		var message = description
		if context:
			message = "%s: %s" % [context, description]
		push_error(message)
		return false
	return true

## Check if node is null and log warning (non-fatal)
## Returns true if valid (not null), false if missing
static func assert_optional(node: Variant, description: String, context: String = "") -> bool:
	if node == null:
		var message = description
		if context:
			message = "%s: %s" % [context, description]
		push_warning(message)
		return false
	return true

## Log an error for a missing item
static func error_missing(item: String, context: String = "") -> void:
	var message = "Missing %s" % item
	if context:
		message = "%s: Missing %s" % [context, item]
	push_error(message)

## Log a warning for a missing item
static func warn_missing(item: String, context: String = "") -> void:
	var message = "Missing %s" % item
	if context:
		message = "%s: Missing %s" % [context, item]
	push_warning(message)
