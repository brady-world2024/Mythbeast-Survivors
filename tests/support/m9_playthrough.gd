extends SceneTree
## Runs the real screens and combat with an isolated profile and staged test milestones.

const Fixture := preload("res://tests/support/app_fixture.gd")
const Actor := preload("res://features/enemies/enemy_actor.gd")
const Boss := preload("res://features/bosses/ancient_grove_beast.gd")
const Player := preload("res://features/player/player.gd")
const Health := preload("res://features/combat/health.gd")
const SLIME := preload("res://features/enemies/forest_slime.tscn")
const Timeline := preload("res://features/levels/run_timeline.gd")

var _app: Node
var _arena: Node
var _hero: Player
var _timeline: Timeline
var _folder := ""
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		_folder = arguments[0]
	_app = Fixture.instantiate()
	root.add_child(_app)
	await _ticks(4)
	_press(_app.get("_screen"), "Play")
	await _ticks(4)
	_press(_app.get("_screen"), "Continue")
	await _ticks(4)
	await _snap("stage-selection")
	_press(_app.get("_screen"), "StartAdventure")
	await _ticks(4)
	var node_counts: Array[int] = []
	for attempt in 3:
		if not _bind():
			break
		node_counts.append(get_node_count())
		var completed := await _play_run(attempt == 0)
		if not completed:
			break
	if not _folder.is_empty() and _failures == 0:
		await _capture_additional_abilities()
	print("M9 playthrough: %d checks, %d failures, fresh-run nodes=%s" % [_checks, _failures, node_counts])
	_app.call("request_quit", 0 if _failures == 0 else 1)


func _bind() -> bool:
	_arena = _app.get("_screen")
	_hero = _arena.get_node_or_null("%Player") as Player
	_timeline = _arena.get_node_or_null("%RunTimeline") as Timeline
	return _check(_hero != null and _timeline != null, "Normal opens the actual Whispering Grove scene")


func _play_run(capture: bool) -> bool:
	var old_arena := _arena
	var service: Variant = _app.get("service")
	var prior_essence: int = service.balance()
	var spot := _hero.position
	Input.action_press(&"move_right")
	await _ticks(12)
	Input.action_release(&"move_right")
	_check(_hero.position.x > spot.x + 20.0, "The hero moves in the active scene")
	_arena.get_node("%WaveSpawner").call("clear_enemies")
	_arena.get_node("%WaveSpawner").set("_time_until_spawn", 5.0)
	_arena.call("_clear_projectiles")
	var slime := SLIME.instantiate() as Actor
	slime.position = _hero.position + Vector2(95.0, 0.0)
	slime.target = _hero
	_hero.get_parent().add_child(slime)
	slime.set_physics_process(false)
	slime.health.configure(10)
	var progress := _arena.get_node("%Progression")
	_arena.call("_track_enemy_reward", slime)
	await _ticks(90)
	_check(_timeline.enemies_defeated > 0, "Real Arcane Bolt attacks defeat a regular Slime")
	Input.action_press(&"move_right")
	await _ticks(27)
	Input.action_release(&"move_right")
	_check(int(progress.get("current_xp")) > 0, "Moving over the gem collects real XP")
	var basic := _hero.get_node("BasicAttack")
	# Keep the reward pool deterministic while test milestones are staged.
	_hero.set("_invulnerability_remaining", 60.0)
	basic.set_physics_process(false)
	if not await _choose_skill(&"spirit_blades", "new-ability", capture):
		return false
	if capture:
		await _snap("spirit-blades")

	var emerald := await _encounter(&"emerald_slime", 45.1)
	if emerald == null:
		return false
	if capture:
		emerald.position = _hero.position + Vector2(-125, -50)
		await _snap("emerald-slime")
		var music := _app.get_node("Music") as AudioStreamPlayer
		_check(music.stream.resource_path.ends_with("grove_walk.wav"), "The elite entrance keeps survival music active")
	emerald.health.damage(emerald.health.maximum)
	if not await _open_chest("treasure", capture):
		return false
	if not _choose_card(&"star_essence_cache", true):
		return false
	await _ticks(9)
	_check(service.balance() == prior_essence, "Chest essence remains pending until settlement")

	for id in [&"chain_lightning", &"frost_touch"]:
		for rank in 3:
			_hero.abilities.apply_upgrade(id)
	if not await _choose_skill(&"frozen_storm", "evolution-choice", capture):
		return false
	_check(_hero.abilities.has_evolution(&"frozen_storm"), "Selecting the evolution changes this run")

	var royal := await _encounter(&"royal_fangling", 125.1)
	if royal == null:
		return false
	if capture:
		royal.position = _hero.position + Vector2(-120, 70)
		await _snap("royal-fangling")
	royal.health.damage(royal.health.maximum)
	if not await _open_chest("second-treasure", false):
		return false
	if not _choose_card(&"arcane_surge", true):
		return false
	await _ticks(9)
	_check(_hero.abilities.magic_damage(100.0) == 112, "The second chest applies one Arcane Surge")

	_advance(180.0)
	await _ticks(150)
	var boss := _arena.get("_boss") as Boss
	if not _check(is_instance_valid(boss) and _timeline.phase == Timeline.Phase.BOSS_FIGHT, "The guardian fights after the existing introduction"):
		return false
	var health := boss.get_node("Health") as Health
	var origin := boss.global_position - Vector2(90.0, 0.0)
	_hero.abilities.on_bolt_hit(null, origin, 20)
	_check(health.current < health.maximum, "Frozen Storm damages the active guardian")
	health.damage(maxi(0, health.current - 30))
	if capture:
		boss.position = Vector2(-50, 30)
		_hero.position = boss.position + Vector2(0, 101)
		for frame in 160:
			if boss.attack_state == Boss.State.STOMP_WARNING or boss.attack_state == Boss.State.CHARGE_WARNING:
				await _snap("boss-phase-two")
				break
			await physics_frame
	boss.set_physics_process(false)
	_hero.position = boss.position + Vector2(0.0, 94.0)
	basic.set_physics_process(true)
	for frame in 180:
		if _timeline.is_finished():
			break
		await physics_frame
	if not _check(_timeline.phase == Timeline.Phase.VICTORY and service.balance() >= prior_essence + 50,
			"Real attacks finish the weakened guardian and one chest cache is settled with the victory"):
		return false
	var reward := _arena.get_node("%VictoryRewards")
	var chest_label := reward.find_child("TreasureBonus", true, false) as Label
	_check(chest_label != null and chest_label.visible and chest_label.text.contains("10"), "Victory shows the ten Essence chest bonus")
	if capture:
		await _snap("victory")
	_press(_arena, "PlayAgain")
	await _ticks(8)
	if not _bind():
		return false
	return _check(not is_instance_valid(old_arena) and not _hero.abilities.has_evolution(&"frozen_storm")
		and _hero.abilities.rank_of(&"spirit_blades") == 0 and _hero.abilities.magic_damage(100.0) == 100,
		"Replay frees the old arena, companion effects, rank, evolution and temporary damage state")


func _capture_additional_abilities() -> void:
	_arena.get_node("%WaveSpawner").call("clear_enemies")
	_arena.get_node("%WaveSpawner").stop()
	_hero.get_node("BasicAttack").set_physics_process(false)
	_hero.position = Vector2(0, 70)
	for offset: Vector2 in [Vector2(165, 0), Vector2(160, 39), Vector2(70, -60)]:
		var slime := SLIME.instantiate() as Actor
		slime.position = _hero.position + offset
		slime.target = _hero
		_hero.get_parent().add_child(slime)
		slime.set_physics_process(false)
		slime.health.configure(1000)
	for id in [&"thorn_volley", &"meteor_bloom", &"healing_sprite", &"flame_aura", &"iron_guard"]:
		for rank in 3:
			_hero.abilities.apply_upgrade(id)
	_hero.abilities.apply_evolution(&"inferno_barrier")
	await _snap("thorn-and-healing-sprite")
	await _snap("meteor-warning")
	await _ticks(9)
	await _snap("meteor-impact")
	_hero.receive_damage(18)
	await _snap("inferno-barrier")


func _choose_skill(id: StringName, screenshot: String, capture: bool) -> bool:
	var local := RandomNumberGenerator.new()
	for index in 100:
		local.seed = index
		var offers := _hero.abilities.roll_upgrade_choices(local)
		if offers.any(func(ability: Resource) -> bool: return ability.get("id") == id):
			_arena.get("_upgrade_random").seed = index
			break
	var progress := _arena.get_node("%Progression")
	progress.call("grant_xp", int(progress.get("required_xp")) - int(progress.get("current_xp")))
	await _ticks(6)
	if capture:
		await _snap(screenshot)
	var chosen := _choose_card(id, false)
	await _ticks(10)
	return chosen


func _encounter(id: StringName, at: float) -> Actor:
	_hero.health.heal(_hero.health.maximum)
	_advance(at)
	await _ticks(10)
	for candidate in get_nodes_in_group(&"combat_enemies"):
		var enemy := candidate as Actor
		if enemy != null and enemy.elite != null and enemy.elite.id == id:
			_check(true, "%s enters at its scheduled survival time" % id)
			return enemy
	_check(false, "%s enters at its scheduled survival time" % id)
	return null


func _open_chest(screenshot: String, capture: bool) -> bool:
	var chests := get_nodes_in_group(&"treasure_chests")
	if not _check(chests.size() == 1, "The defeated elite drops one chest"):
		return false
	_hero.health.heal(_hero.health.maximum)
	if capture:
		await _snap("chest-in-arena")
	_hero.global_position = chests[0].global_position
	await _ticks(12)
	var upgrade := _arena.get_node("%UpgradePicker") as Control
	if upgrade.visible:
		_press(upgrade, "Choice1")
		await _ticks(12)
	if capture:
		await _snap(screenshot)
	var picker := _arena.get_node_or_null("%TreasurePicker") as Control
	return _check(paused and picker != null and picker.visible, "Walking to treasure opens the exclusive reward modal")


func _choose_card(id: StringName, treasure: bool) -> bool:
	var picker := _arena.get_node_or_null("%TreasurePicker" if treasure else "%UpgradePicker") as Control
	if not _check(picker != null and picker.visible, "The expected selection screen is active"):
		return false
	var offer: Array = picker.get("_offered_ids")
	var seat := offer.find(id)
	if not _check(seat >= 0, "%s is available in the chosen test selection" % id):
		return false
	_press(picker, "Choice%d" % (seat + 1))
	return true


func _advance(seconds: float) -> void:
	_timeline.advance(maxf(0.0, seconds - _timeline.elapsed))


func _press(host: Node, name: String) -> void:
	var button := host.find_child(name, true, false) as Button
	if _check(button != null and button.is_visible_in_tree() and not button.disabled, "Usable action: %s" % name):
		button.pressed.emit()


func _ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func _snap(name: String) -> void:
	if _folder.is_empty():
		return
	for frame in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(_folder.path_join(name + ".png")) == OK, "Rendered screenshot: %s" % name)


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(label)
	return condition
