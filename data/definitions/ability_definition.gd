extends Resource
## Immutable content and tuning for one run ability.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export_enum("Automatic", "Modifier", "Passive") var category := "Automatic"
@export var offensive := false
@export var required_ability: StringName
@export var icon: Texture2D
@export var effect_script: Script
@export_range(1, 5) var max_rank: int = 5
@export var available := true
@export var rank_values: Array[Dictionary] = []
@export var limits: Dictionary = {}
@export var rank_detail_template: String
@export var unlock_detail: String


func value_at(rank: int, property: String, fallback: float = 0.0) -> float:
	if rank <= 0 or rank > rank_values.size():
		return fallback
	return float(rank_values[rank - 1].get(property, fallback))


func describe_rank(rank: int) -> String:
	if rank <= 0 or rank > rank_values.size():
		return ""
	if rank == 1 and not unlock_detail.is_empty():
		return tr(unlock_detail)
	return tr(rank_detail_template).format(rank_values[rank - 1])


func describe_upgrade(rank: int) -> String:
	if rank <= 1 or rank > rank_values.size():
		return describe_rank(rank)
	var previous := rank_values[rank - 2]
	var preview := rank_values[rank - 1].duplicate()
	for key in preview:
		if previous.has(key) and previous[key] != preview[key]:
			preview[key] = "%s → %s" % [previous[key], preview[key]]
	return tr(rank_detail_template).format(preview)
