extends Resource
## Schedules one elite against the active survival clock.

const EliteVariantDefinition = preload("res://data/definitions/elite_variant_definition.gd")

@export_range(0.0, 900.0) var at_seconds := 45.0
@export_range(0.25, 15.0) var deferral_seconds := 8.0
@export var variant: EliteVariantDefinition
