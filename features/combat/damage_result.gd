extends RefCounted
## One authoritative HP resolution. Presentation reads this after mitigation.

var requested: int
var calculated: int
var actual: int
var before: int
var after: int
var reason: StringName
var target_id: int
var context: Dictionary

var accepted: bool:
	get:
		return actual > 0
var lethal: bool:
	get:
		return accepted and after == 0


func _init(amount: int, health_before: int, health_after: int, target: int,
		outcome: StringName, details: Dictionary) -> void:
	requested = int(details.get("requested_damage", amount))
	calculated = amount
	before = health_before
	after = health_after
	actual = before - after
	reason = outcome
	target_id = target
	context = details.duplicate()
	var source: Variant = context.get("source")
	if source is Node and is_instance_valid(source):
		context["source_id"] = source.get_instance_id()
	context.erase("source")
