extends Node2D
## Run-local state for a configured automatic ability.

signal cast

const AbilityDefinition = preload("res://data/definitions/ability_definition.gd")
const Health = preload("res://features/combat/health.gd")

var definition: AbilityDefinition
var health: Health
var projectile_parent: Node2D
var rank := 0
var _magic_damage: Callable


func configure(ability: AbilityDefinition, hero_health: Health, damage_calculation: Callable) -> void:
	definition = ability
	health = hero_health
	_magic_damage = damage_calculation


func set_rank(new_rank: int) -> void:
	rank = new_rank


func value(property: String, fallback: float = 0.0) -> float:
	return definition.value_at(rank, property, fallback)


func magic_damage(base_damage: float) -> int:
	return int(_magic_damage.call(base_damage))


func clear_transient() -> void:
	pass
