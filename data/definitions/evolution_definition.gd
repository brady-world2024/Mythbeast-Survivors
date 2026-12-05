extends "res://data/definitions/ability_definition.gd"
## A one-time upgrade offer unlocked by base ability ranks.

@export var enhanced_ability: StringName
@export var prerequisites: Dictionary = {}
@export var recipe_caption := ""
@export var damage_multiplier := 1.0
@export var radius_multiplier := 1.0
@export var slow_chain_targets := false
@export var retaliation_damage := 0.0
@export var retaliation_radius := 0.0
@export var retaliation_interval := 4.0
