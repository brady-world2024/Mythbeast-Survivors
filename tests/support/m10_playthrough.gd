extends SceneTree
## Uses the shipped application with isolated, explicitly staged QA milestones.

const Fixture := preload("res://tests/support/app_fixture.gd")
const Store := preload("res://core/persistence/save_store.gd")
const Actor := preload("res://features/enemies/enemy_actor.gd")
const Boss := preload("res://features/bosses/ancient_grove_beast.gd")
const Player := preload("res://features/player/player.gd")
const Timeline := preload("res://features/levels/run_timeline.gd")
const SLIME := preload("res://features/enemies/forest_slime.tscn")

var _app: Node
var _hero: Player
var _arena: Node
var _timeline: Timeline
var _folder := ""
var _checks := 0
var _failures := 0
var _fresh_nodes: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_folder = args[0]
	var path := Fixture.isolated_path()
	var profile := Store.default_snapshot()
	profile.profile.star_essence = 250
	if not _check(Store.new(path).save_snapshot(profile), "A disposable profile funds the real unlocks"):
		quit(1)
		return
	_app = Fixture.instantiate(path)
	root.add_child(_app)
	await _ticks(6)
	for id in [&"aster", &"bram", &"lumi"]:
		if not await _start_character(id) or not await _play(id):
			break
	print("M10 playthrough: %d checks, %d failures, fresh-run nodes %s" % [_checks, _failures, _fresh_nodes])
	_app.call("request_quit", int(_failures > 0))


func _start_character(id: StringName) -> bool:
	if not await _press("Play") or not await _press(String(id).capitalize()):
		return false
	await _snap("%s-card" % id)
	var service = _app.get("service")
	if not service.character_unlocked(id):
		if not await _press("HeroAction"):
			return false
		_check(service.character_unlocked(id), "%s unlocks through the character card" % id)
	if service.selected_character_id() != id:
		if not await _press("HeroAction"):
			return false
		_check(service.selected_character_id() == id, "%s becomes the selected hero" % id)
	if not await _press("Continue") or not await _press("StartAdventure"):
		return false
	return _bind(id)


func _bind(id: StringName) -> bool:
	_arena = _app.get("_screen")
	_hero = _arena.get_node_or_null("%Player") as Player
	_timeline = _arena.get_node_or_null("%RunTimeline") as Timeline
	if not _check(_hero != null and _timeline != null and _hero.definition.id == id, "The normal arena starts with %s" % id):
		return false
	_fresh_nodes.append(get_node_count())
	_check(_hero.get_node("VisualAnchor").get_child_count() == 1 and _hero.has_node("CharacterTalent"),
		"%s has one runtime visual and talent" % id)
	return true


func _play(id: StringName) -> bool:
	var old_run := _arena
	Input.action_press(&"move_right")
	await _ticks(13)
	Input.action_release(&"move_right")
	var spawner := _arena.get_node("%WaveSpawner")
	spawner.call("clear_enemies")
	spawner.set("_time_until_spawn", 30.0)
	_arena.call("_clear_projectiles")
	_hero.position = Vector2(0, 95)
	var target := _spawn_slime(Vector2(73, 0), 220)
	var before := target.health.current
	for frame in 220:
		if target.health.current < before:
			break
		await physics_frame
	_check(target.health.current < before, "%s damages a living enemy with the starting build" % id)
	match id:
		&"aster":
			var talent := _hero.get_node("CharacterTalent")
			var flashed := false
			for frame in 230:
				if float(talent.get("_flash")) > 0.05:
					flashed = true
					await _snap("aster-echo", 4)
					break
				await physics_frame
			_check(flashed, "Starlit Echo appears after ordinary casts")
			_check(_hero.abilities.rank_of(&"arcane_bolt") == 1 and _hero.abilities.bolt != null, "Aster starts on Arcane Bolt")
		&"bram":
			_check(_hero.receive_damage(18), "Bram receives a real hit")
			var talent := _hero.get_node("CharacterTalent")
			_check(float(talent.get("_protection")) > 0.0, "Rooted Courage switches on after the hit")
			await _snap("bram-guard", 5)
			for ability in [&"flame_aura", &"iron_guard"]:
				for step in 3:
					_hero.abilities.apply_upgrade(ability)
			_check(_hero.abilities.apply_evolution(&"inferno_barrier"), "Bram can gain Inferno Barrier")
		&"lumi":
			_hero.receive_damage(20)
			var companion := _hero.abilities.get_node("HealingSprite")
			var talent := _hero.get_node("CharacterTalent")
			var pulsed := false
			for frame in 220:
				if float(talent.get("_pulse")) > 0.06:
					pulsed = true
					await _snap("lumi-companion", 4)
					break
				await physics_frame
			_check(pulsed, "Lumi's existing companion attacks during play")
			for frame in 620:
				if _hero.health.current > _hero.health.maximum - 20:
					break
				await physics_frame
			_check(_hero.health.current == _hero.health.maximum - 16, "Lumi's healing companion restores real HP")
			_hero.abilities.apply_upgrade(&"healing_sprite")
			_check(companion == _hero.abilities.get_node("HealingSprite"), "Upgrading healing retains one companion")

	target.queue_free()
	if id == &"aster" and not await _elite_and_chest():
		return false

	_advance(180.0)
	await _ticks(155)
	var boss := _arena.get("_boss") as Boss
	if not _check(is_instance_valid(boss) and _timeline.phase == Timeline.Phase.BOSS_FIGHT, "The 180-second guardian transition opens for %s" % id):
		return false
	boss.position = Vector2(-45, 0)
	boss.set_physics_process(false)
	_hero.position = boss.position + Vector2(70, 0)
	boss.health.damage(boss.health.current - 110)
	var initial := boss.health.current
	for frame in 230:
		if boss.health.current < initial:
			break
		await physics_frame
	if not _check(boss.health.current < initial, "%s lands a real hit on the active Boss" % id):
		return false
	await _snap("%s-boss" % id)
	for frame in 1450:
		if _timeline.is_finished():
			break
		await physics_frame
	if not _check(_timeline.phase == Timeline.Phase.VICTORY, "%s finishes the staged Boss with real attacks" % id):
		return false
	var service = _app.get("service")
	_check(service.character_record(id, &"whispering_grove", &"normal").get("clears", 0) == 1,
		"%s victory is credited to that hero" % id)
	if id == &"aster":
		var bonus := _arena.get_node("%VictoryRewards").find_child("TreasureBonus", true, false) as Label
		_check(bonus != null and bonus.visible and bonus.text.contains("10"), "The chest bonus appears in Aster's receipt")
	await _snap("%s-victory" % id)
	if not await _press("PlayAgain") or not _bind(id):
		return false
	_check(not is_instance_valid(old_run) and _hero.health.current == _hero.definition.max_health
		and not _hero.abilities.has_evolution(&"inferno_barrier"), "%s replay resets temporary state" % id)
	if not await _press("PauseButton") or not await _press("BackToMenu"):
		return false
	return true


func _elite_and_chest() -> bool:
	_hero.health.heal(_hero.health.maximum)
	_hero.set("_invulnerability_remaining", 30.0)
	_advance(45.1)
	await _ticks(10)
	var elite: Actor
	for candidate in get_nodes_in_group(&"combat_enemies"):
		var enemy := candidate as Actor
		if enemy != null and enemy.elite != null:
			elite = enemy
			break
	if not _check(is_instance_valid(elite) and elite.elite.id == &"emerald_slime", "Aster encounters Emerald Slime"):
		return false
	elite.position = _hero.position - Vector2(100, 45)
	await _snap("aster-elite")
	elite.health.damage(elite.health.maximum)
	var chests := get_nodes_in_group(&"treasure_chests")
	if not _check(chests.size() == 1, "The elite drops one real chest"):
		return false
	_hero.global_position = chests[0].global_position
	await _ticks(9)
	var upgrade := _arena.get_node("%UpgradePicker") as Control
	if upgrade.visible:
		(upgrade.get_node("%Choice1") as Button).pressed.emit()
		await _ticks(9)
	var treasure := _arena.get_node("%TreasurePicker") as Control
	if not _check(treasure.visible and paused, "The chest opens the exclusive reward UI"):
		return false
	await _snap("aster-treasure")
	var choices: Array = treasure.get("_offered_ids")
	var seat := choices.find(&"star_essence_cache")
	if not _check(seat >= 0, "The staged chest offers an Essence Cache"):
		return false
	(treasure.get_node("%%Choice%d" % (seat + 1)) as Button).pressed.emit()
	await _ticks(9)
	return _check(not paused, "Selecting a chest card resumes play")


func _spawn_slime(offset: Vector2, hp: int) -> Actor:
	var slime := SLIME.instantiate() as Actor
	slime.position = _hero.position + offset
	slime.target = _hero
	_hero.get_parent().add_child(slime)
	slime.health.configure(hp)
	slime.set_physics_process(false)
	return slime


func _press(name: String) -> bool:
	var node: Node = _app.get("_screen")
	var button := node.find_child(name, true, false) as Button
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "Usable action: %s" % name):
		return false
	button.pressed.emit()
	await _ticks(8)
	return true


func _advance(seconds: float) -> void:
	_timeline.advance(maxf(0.0, seconds - _timeline.elapsed))


func _ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func _snap(name: String, settle := 12) -> void:
	if _folder.is_empty():
		return
	for frame in settle:
		await process_frame
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	_check(rendered != null and rendered.save_png(_folder.path_join(name + ".png")) == OK, "Rendered %s" % name)


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(label)
	return condition
