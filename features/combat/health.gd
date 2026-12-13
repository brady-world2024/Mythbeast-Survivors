extends Node

const DamageResult = preload("res://features/combat/damage_result.gd")

signal changed(current: int, maximum: int)
signal damaged(amount: int)
signal damage_resolved(result: DamageResult)
signal healed(amount: int)
signal depleted

var current: int
var maximum: int


func configure(max_health: int) -> void:
	maximum = maxi(1, max_health)
	current = maximum
	changed.emit(current, maximum)


func damage(amount: int, context: Dictionary = {}) -> DamageResult:
	if not is_alive():
		return reject_damage(amount, &"dead", context)
	if context.get("contact_confirmed", true) == false:
		return reject_damage(amount, &"miss", context)
	if amount <= 0:
		return reject_damage(amount, &"no_damage", context)
	var before := current
	current = maxi(0, current - amount)
	var result := DamageResult.new(amount, before, current, _target_id(), &"applied", context)
	changed.emit(current, maximum)
	damaged.emit(result.actual)
	damage_resolved.emit(result)
	if result.lethal:
		depleted.emit()
	return result


func reject_damage(amount: int, reason: StringName, context: Dictionary = {}) -> DamageResult:
	var result := DamageResult.new(amount, current, current, _target_id(), reason, context)
	damage_resolved.emit(result)
	return result


func heal(amount: int) -> int:
	if amount <= 0 or not is_alive() or current == maximum:
		return 0
	var restored := mini(amount, maximum - current)
	current += restored
	changed.emit(current, maximum)
	healed.emit(restored)
	return restored


func is_alive() -> bool:
	return current > 0


func _target_id() -> int:
	var owner_node := get_parent()
	return owner_node.get_instance_id() if owner_node != null else get_instance_id()
