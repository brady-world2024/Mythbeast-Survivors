extends RefCounted
## Authored base abilities shared by run initialization and character validation.

const AbilityDefinition = preload("res://data/definitions/ability_definition.gd")
const BASE_CAPACITY := 6
const DEFINITIONS: Array[AbilityDefinition] = [
	preload("res://data/abilities/arcane_bolt.tres"),
	preload("res://data/abilities/chain_lightning.tres"),
	preload("res://data/abilities/flame_aura.tres"),
	preload("res://data/abilities/frost_touch.tres"),
	preload("res://data/abilities/swift_steps.tres"),
	preload("res://data/abilities/iron_guard.tres"),
	preload("res://data/abilities/spirit_blades.tres"),
	preload("res://data/abilities/meteor_bloom.tres"),
	preload("res://data/abilities/thorn_volley.tres"),
	preload("res://data/abilities/healing_sprite.tres"),
]


static func definition_for(id: StringName) -> AbilityDefinition:
	for ability in DEFINITIONS:
		if ability.id == id:
			return ability
	return null


static func loadout_error(loadout: Dictionary[StringName, int], capacity: int = BASE_CAPACITY,
		catalog: Array[AbilityDefinition] = DEFINITIONS) -> String:
	if loadout.size() > capacity:
		return "Starting abilities exceed the base slot capacity."
	var has_offense := false
	for id in loadout:
		var ability: AbilityDefinition
		for entry in catalog:
			if entry != null and entry.id == id:
				ability = entry
				break
		if ability == null or not ability.available:
			return "Unknown or unavailable starting ability: %s." % id
		var rank := loadout[id]
		if rank < 1 or rank > mini(ability.max_rank, ability.rank_values.size()):
			return "Invalid starting rank for %s." % id
		if not ability.required_ability.is_empty() and loadout.get(ability.required_ability, 0) <= 0:
			return "%s needs %s in its starting loadout." % [id, ability.required_ability]
		has_offense = has_offense or ability.offensive
	return "" if has_offense else "Choose at least one offensive starting ability."
