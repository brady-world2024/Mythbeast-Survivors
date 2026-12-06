extends SceneTree
## Drives the application's real character, stage, and restart screens.

const Fixture := preload("res://tests/support/app_fixture.gd")
const Store := preload("res://core/persistence/save_store.gd")
const Service := preload("res://core/persistence/progression_service.gd")
const Player := preload("res://features/player/player.gd")

var _app: Node
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var path := Fixture.isolated_path()
	var snapshot := Store.default_snapshot()
	snapshot.profile.star_essence = 220
	snapshot.profile.permanent_upgrades["heartwood_vitality"] = 1
	snapshot.profile.best_records["whispering_grove"] = {
		"normal": {"clears": 1, "enemies_defeated": 20, "highest_level": 4, "survival_seconds": 180.0},
	}
	if not _check(Store.new(path).save_snapshot(snapshot), "The isolated initial profile supports purchases and Hard"):
		_finish()
		return
	_app = Fixture.instantiate(path)
	root.add_child(_app)
	await _frames()
	var service := _app.get("service") as Service
	_check(service.selected_character_id() == &"aster" and service.character_unlocked(&"aster")
		and not service.character_unlocked(&"bram") and not service.character_unlocked(&"lumi"),
		"A new roster defaults to Aster")
	if not await _press("Play"):
		_finish()
		return
	_check(_screen().name == &"CharacterSelect", "Play opens the actual character selection screen")
	if not await _press("Bram"):
		_finish()
		return
	_check(service.selected_character_id() == &"aster" and service.balance() == 220,
		"Previewing a locked hero changes neither selected hero nor balance")
	_check(not _app.call("_start_run", &"whispering_grove", &"normal", &"bram")
		and _screen().name == &"CharacterSelect" and service.balance() == 220,
		"An internal locked-character start request cannot replace the screen")
	await _press("HeroAction")
	_check(service.character_unlocked(&"bram") and service.balance() == 145
		and service.selected_character_id() == &"aster", "The actual purchase charges 75 and waits for an explicit selection")
	await _press("Lumi")
	await _press("HeroAction")
	_check(service.character_unlocked(&"lumi") and service.balance() == 45, "The second purchase charges 100")
	await _press("Bram")
	await _press("HeroAction")
	_check(Service.new(path).selected_character_id() == &"bram", "Selecting Bram survives a fresh profile loader")
	await _press("Continue")
	_check(_screen().name == &"StageSelect", "Continue opens the existing stage and difficulty screen")
	await _press("Hard")
	await _press("StartAdventure")
	var first := _hero()
	if not _check(first != null and first.definition.id == &"bram" and first.health.maximum == 130
			and first.abilities.rank_of(&"spirit_blades") == 1 and first.abilities.bolt == null,
		"Hard starts Bram with his real starting build and permanent bonus"):
		_finish()
		return
	_check(_screen().get("_difficulty").id == &"hard", "The chosen difficulty reaches the arena")
	first.abilities.apply_upgrade(&"spirit_blades")
	first.receive_damage(30)
	first.health.damage(1000)
	_check(Service.new(path).character_unlocked(&"bram"), "Bram's settled run retains his purchase")
	_check(service.select_character(&"lumi") == &"ok", "The saved preference can change independently of this run")
	await _press("TryAgain")
	var replay := _hero()
	if not _check(replay != null and replay.definition.id == &"bram" and replay.health.current == 130
			and replay.abilities.rank_of(&"spirit_blades") == 1 and _screen().get("_difficulty").id == &"hard"
			and not is_instance_valid(first), "Try Again retains Bram, stage, and Hard while clearing run state"):
		_finish()
		return

	await _press("PauseButton")
	await _press("BackToMenu")
	await _press("Play")
	_check(service.selected_character_id() == &"lumi", "Reopening the roster restores the other saved character")
	await _press("Continue")
	await _press("Back")
	_check(_screen().name == &"CharacterSelect", "Stage Back returns to the roster")
	await _press("Continue")
	await _press("StartAdventure")
	var second := _hero()
	_check(second != null and second.definition.id == &"lumi" and second.health.maximum == 100
		and second.abilities.rank_of(&"thorn_volley") == 1 and second.abilities.rank_of(&"healing_sprite") == 1
		and second.abilities.rank_of(&"spirit_blades") == 0 and second.abilities.bolt == null,
		"Switching to Lumi discards Bram's extra health and starting skill")
	_finish()


func _hero() -> Player:
	return _screen().get_node_or_null("%Player") as Player


func _screen() -> Node:
	return _app.get("_screen")


func _press(name: String) -> bool:
	var button := _screen().find_child(name, true, false) as Button
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "Usable action: %s" % name):
		return false
	button.pressed.emit()
	await _frames()
	return true


func _frames() -> void:
	for frame in 5:
		await process_frame


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(label)
	return condition


func _finish() -> void:
	print("Character navigation smoke: %d checks, %d failures" % [_checks, _failures])
	if _app == null:
		quit(1)
	else:
		_app.call("request_quit", int(_failures > 0))
