extends RefCounted
## One validated registry for authored heroes.

const CharacterDefinition = preload("res://data/definitions/character_definition.gd")
const DEFAULT_ID := &"aster"
const AUTHORED: Array[CharacterDefinition] = [
	preload("res://data/characters/grove_keeper.tres"),
	preload("res://data/characters/bram.tres"),
	preload("res://data/characters/lumi.tres"),
]

var _by_id: Dictionary[StringName, CharacterDefinition] = {}
var _errors: PackedStringArray = []


func _init(definitions: Array[CharacterDefinition] = AUTHORED) -> void:
	for character in definitions:
		var error := validation_error(character)
		if not error.is_empty():
			_errors.append(error)
		elif _by_id.has(character.id):
			_errors.append("Duplicate character ID: %s." % character.id)
		else:
			_by_id[character.id] = character


func characters() -> Array[CharacterDefinition]:
	return _by_id.values()


func find(id: StringName) -> CharacterDefinition:
	return _by_id.get(id)


func errors() -> PackedStringArray:
	return _errors.duplicate()


func validation_error(character: CharacterDefinition) -> String:
	return "Missing character resource." if character == null else character.validation_error()
