extends Resource
## Stage-specific weights, time windows, and optional Trial of Echoes opponent.

const EventDefinition = preload("res://data/definitions/event_definition.gd")
const EliteVariantDefinition = preload("res://data/definitions/elite_variant_definition.gd")

@export var entries: Array[EventDefinition] = []
@export var weights: Dictionary[StringName, int] = {}
@export var windows: Array[Vector2] = [Vector2(35, 65), Vector2(95, 145)]
@export var trial_elite: EliteVariantDefinition
@export_range(1, 6) var maximum_events := 2
@export var allow_repeat_kinds := false
