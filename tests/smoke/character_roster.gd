extends SceneTree

const DEFINITION := preload("res://data/definitions/character_definition.gd")
const ROSTER_PATH := "res://data/character_roster.gd"
const PLAYER := preload("res://features/player/player.tscn")
const EXISTING := preload("res://data/characters/grove_keeper.tres")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if _check(ResourceLoader.exists(ROSTER_PATH), "The authored character roster exists"):
		var roster_script := load(ROSTER_PATH) as Script
		var roster: RefCounted = roster_script.new()
		var aster: Resource = roster.call("find", &"aster")
		_check(aster == EXISTING and aster.get("starting_abilities") == {&"arcane_bolt": 1},
			"The shared default exposes an authored Arcane Bolt loadout")
		_check(roster.call("find", &"unknown") == null, "Unknown characters cannot enter the roster")
		_check(aster.get("portrait") is Texture2D and aster.get("visual_scene") is PackedScene,
			"The same definition provides portrait and gameplay presentation")
		_check(roster.call("validation_error", aster).is_empty(), "Authored Aster passes validation")
		_check_invalid_loadout(roster, aster, {&"bad_id": 1}, "An unknown ability cannot start a run")
		_check_invalid_loadout(roster, aster, {&"arcane_bolt": 6}, "An out-of-range starter rank is rejected")
		_check_invalid_loadout(roster, aster, {&"healing_sprite": 1}, "A support-only loadout is rejected")
		_check_invalid_loadout(roster, aster, {}, "An empty loadout is rejected")
		_check_invalid_loadout(roster, aster, {&"spirit_blades": 1, &"frost_touch": 1},
			"A starter that depends on a missing ability is rejected")
		_check_invalid_loadout(roster, aster, {
			&"arcane_bolt": 1, &"chain_lightning": 1, &"flame_aura": 1, &"frost_touch": 1,
			&"iron_guard": 1, &"swift_steps": 1, &"healing_sprite": 1,
		}, "Starting abilities cannot exceed the base capacity")
		var invalid: Resource = aster.duplicate()
		invalid.set("max_health", 0)
		_check(not roster.call("validation_error", invalid).is_empty(), "A nonpositive character health value is rejected")
		invalid.set("max_health", aster.get("max_health"))
		invalid.set("visual_scene", null)
		_check(not roster.call("validation_error", invalid).is_empty(), "A missing visual scene is rejected")
		var duplicates: Array[DEFINITION] = []
		duplicates.assign([aster, aster])
		var duplicated_roster: RefCounted = roster_script.new(duplicates)
		_check(duplicated_roster.call("characters").size() == 1 and duplicated_roster.call("errors").size() == 1,
			"Duplicate authored IDs are diagnosed and never registered twice")
	_check_shared_player()
	print("Character roster smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_shared_player() -> void:
	var player := PLAYER.instantiate()
	if not _check(player.has_method("configure_run"), "The shared Player accepts a character before entering the tree"):
		player.free()
		return
	var config := EXISTING.duplicate() as DEFINITION
	var starters: Dictionary[StringName, int] = {&"spirit_blades": 1}
	config.starting_abilities = starters
	config.max_health = 120
	config.move_speed = 174.8
	var unsafe := config.duplicate() as DEFINITION
	var invalid_starters: Dictionary[StringName, int] = {&"healing_sprite": 1}
	unsafe.starting_abilities = invalid_starters
	_check(not player.configure_run(unsafe), "An invalid loadout cannot be assigned to the runtime")
	_check(player.configure_run(config, 10, 1.1, 1.03), "A valid non-Arcane build is accepted before setup")
	root.add_child(player)
	var abilities: Node = player.get_node("%Abilities")
	_check(player.health.maximum == 130 and is_equal_approx(player.effective_move_speed(), 174.8 * 1.03),
		"Character stats compose with permanent modifiers exactly once")
	var offers: Array = abilities.roll_choices(RandomNumberGenerator.new(), 20)
	var offered_ids := offers.map(func(ability: Resource): return ability.id)
	_check(abilities.rank_of(&"spirit_blades") == 1 and abilities.rank_of(&"arcane_bolt") == 0 and abilities.bolt == null,
		"Only the authored offensive starter is owned")
	_check(&"arcane_bolt" in offered_ids and &"chain_lightning" not in offered_ids and &"frost_touch" not in offered_ids
		and not abilities.apply_upgrade(&"chain_lightning") and not abilities.apply_upgrade(&"frost_touch"),
		"Bolt modifiers cannot occupy slots before the attack that triggers them")
	_check(abilities.apply_upgrade(&"arcane_bolt") and abilities.bolt.damage == 11,
		"Learning Arcane Bolt later uses the shared template and permanent magic")
	_check(abilities.can_upgrade(&"chain_lightning") and abilities.can_upgrade(&"frost_touch"),
		"Learning the trigger makes both modifiers available to the same hero")
	_check(not player.configure_run(config) and abilities.get_child_count() == 1,
		"A running Player cannot reinitialize its character or duplicate starter effects")
	_check(EXISTING.starting_abilities == {&"arcane_bolt": 1} and EXISTING.max_health == 100,
		"Shared Resource values are never mutated by another run")
	player.free()


func _check_invalid_loadout(roster: RefCounted, template: Resource, abilities: Dictionary, label: String) -> void:
	var candidate: Resource = template.duplicate()
	var ranks: Dictionary[StringName, int] = {}
	ranks.assign(abilities)
	candidate.set("starting_abilities", ranks)
	_check(not roster.call("validation_error", candidate).is_empty(), label)


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(label)
	return condition
