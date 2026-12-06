extends Resource
## Authored identity, movement, combat, and presentation for a playable character.

const AbilityCatalog = preload("res://data/ability_catalog.gd")
const CharacterTalent = preload("res://features/player/talents/character_talent.gd")

@export var id: StringName
@export var display_name: String
@export var title: String
@export_multiline var description: String
@export var playstyle: String
@export var mobility: String
@export var offense: String
@export var portrait: Texture2D
@export var accent_color := Color("#7467ac")
@export var visual_scene: PackedScene
@export_range(1.0, 1000.0, 1.0) var move_speed: float = 190.0
@export_range(1, 1000) var max_health: int = 100
@export_range(0.0, 5.0, 0.05) var damage_invulnerability: float = 0.45

@export var starting_abilities: Dictionary[StringName, int] = {}
@export var talent_id: StringName
@export var talent_name: String
@export_multiline var talent_description: String
@export var talent_script: Script
@export var talent_values: Dictionary = {}
@export_range(0, 1000000) var unlock_cost := 0


func validation_error() -> String:
	if id.is_empty() or display_name.strip_edges().is_empty() or title.strip_edges().is_empty():
		return "Character ID, display name, and title are required."
	if portrait == null or visual_scene == null or not visual_scene.can_instantiate():
		return "%s needs a portrait and a character visual scene." % id
	if max_health <= 0 or not is_finite(move_speed) or move_speed <= 0.0 \
			or not is_finite(damage_invulnerability) or damage_invulnerability < 0.0 or unlock_cost < 0:
		return "Invalid stats or unlock cost for %s." % id
	if not talent_id.is_empty() or talent_script != null:
		if talent_id.is_empty() or talent_name.is_empty() or talent_description.is_empty() \
				or not _valid_talent_script():
			return "Invalid talent configuration for %s." % id
	var loadout_issue := AbilityCatalog.loadout_error(starting_abilities)
	return "" if loadout_issue.is_empty() else "%s: %s" % [id, loadout_issue]


func _valid_talent_script() -> bool:
	if talent_script == null or not talent_script.can_instantiate():
		return false
	var base := talent_script.get_base_script()
	while base != null:
		if base == CharacterTalent:
			return true
		base = base.get_base_script()
	return false
