extends SceneTree
## Runs the production screens against a disposable profile. Optional PNGs come from the real renderer.

const Fixture := preload("res://tests/support/app_fixture.gd")
const Store := preload("res://core/persistence/save_store.gd")
const Player := preload("res://features/player/player.gd")
const Enemy := preload("res://features/enemies/enemy_actor.gd")
const Ranged := preload("res://features/enemies/ranged_enemy.gd")
const Shard := preload("res://features/combat/crystal_shard.gd")
const Guardian := preload("res://features/bosses/prismheart_guardian.gd")
const Timeline := preload("res://features/levels/run_timeline.gd")
const Hazard := preload("res://features/levels/hazards/timed_hazard.gd")
const Silhouette := preload("res://features/combat/silhouette/combat_silhouette.gd")
const Geometry := preload("res://features/combat/silhouette/silhouette_geometry.gd")

const GROVE := &"whispering_grove"
const CAVERNS := &"crystal_caverns"
const NORMAL := &"normal"
const HARD := &"hard"

var _app: Node
var _arena: Node2D
var _hero: Player
var _timeline: Timeline
var _spawner: Node2D
var _folder := ""
var _profile_path: String
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		_folder = ProjectSettings.globalize_path(args[0])
		if not _check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "Capture folder is writable"):
			quit(1)
			return
	_profile_path = Fixture.isolated_path()
	var profile := Store.default_snapshot()
	profile.profile.star_essence = 250
	profile.settings.music_volume = 0.0
	profile.settings.sfx_volume = 0.0
	if not _check(Store.new(_profile_path).save_snapshot(profile), "Disposable profile starts with currency and no records"):
		quit(1)
		return
	_aid("Initial profile funds Bram and Lumi. Their unlocks use the real card buttons.")
	await _launch()
	if await _unlock_caverns() and await _play_caverns() and await _verify_saved_progress():
		await _alternate_hero(&"bram", Vector2i(372, 806))
		await _alternate_hero(&"lumi", Vector2i(520, 716))
	print("M11 playthrough: %d checks, %d failures" % [_checks, _failures])
	_app.call("request_quit", int(_failures > 0))


func _launch() -> void:
	_app = Fixture.instantiate(_profile_path)
	root.add_child(_app)
	await _ticks(6)


func _select_hero(id: StringName) -> bool:
	if not await _press("Play") or not await _press(String(id).capitalize()):
		return false
	var service = _app.get("service")
	if not service.character_unlocked(id) and not await _press("HeroAction"):
		return false
	if service.selected_character_id() != id and not await _press("HeroAction"):
		return false
	return _check(service.selected_character_id() == id, "%s is selected" % id) and await _press("Continue")


func _unlock_caverns() -> bool:
	if not await _select_hero(&"aster"):
		return false
	var card := _button("CrystalCaverns")
	if not _check(card != null and card.disabled and card.accessibility_description.contains("Clear Whispering Grove on Normal"),
			"New profiles show the correct Caverns lock requirement"):
		return false
	await _snap("01-caverns-locked")
	if not await _press("StartAdventure") or not _bind(GROVE, &"aster", NORMAL):
		return false
	_aid("Grove clock jumps to 180 seconds. Direct HP damage stages the prerequisite victory.")
	_advance(180.0)
	if not await _wait_for(func() -> bool: return _timeline.phase == Timeline.Phase.BOSS_FIGHT, 240, "Grove boss starts"):
		return false
	var boss: Node = _arena.get("_boss")
	var health: Node = boss.get_node("Health")
	health.call("damage", health.get("current"))
	if not await _wait_for(func() -> bool: return _timeline.phase == Timeline.Phase.VICTORY, 90, "Grove victory settles"):
		return false
	var notice := _arena.get_node("%VictoryRewards").find_child("RewardMessage", true, false) as Label
	_check(notice.visible and notice.text.contains("Crystal Caverns Unlocked"), "Grove victory advertises the Caverns unlock")
	await _snap("02-grove-unlocks-caverns")
	if not await _press("VictoryStages") or not await _press("CrystalCaverns"):
		return false
	if not _check(_button("Hard").disabled and not _button("Normal").disabled, "Caverns starts with Normal unlocked and Hard locked"):
		return false
	await _snap("03-caverns-unlocked")
	return true


func _play_caverns() -> bool:
	var service = _app.get("service")
	var balance_before: int = service.balance()
	if not await _press("StartAdventure") or not _bind(CAVERNS, &"aster", NORMAL):
		return false
	var hud := _arena.get_node("%HUD")
	_check(_arena.has_node("World/Environment/CavernEnvironment") and hud.get_node("%GroveName").text == "Crystal Caverns",
		"The Caverns environment and stage headline load")
	var field := _arena.get_node("World/HazardField")
	if not _check(field.get_child_count() > 0, "The Caverns place Resonance Crystals"):
		return false
	await _snap("04-caverns-awakening")
	if not await _xp_and_upgrade() or not await _dodge_crystal(field) or not await _waves_and_chest():
		return false
	if not await _fight_guardian():
		return false
	var record: Dictionary = service.character_record(&"aster", CAVERNS, NORMAL)
	var reward := _arena.get_node("%VictoryRewards")
	var earned := reward.find_child("Earned", true, false) as Label
	var treasure := reward.find_child("TreasureBonus", true, false) as Label
	_check(record.get("clears", 0) == 1 and service.balance() > balance_before and earned.visible and treasure.visible
		and treasure.text.contains("10"), "Victory records the clear and credits the shown Essence and chest bonus")
	_check(field.get_child_count() == 0 and not _arena.get_node("%HUD").get_node("%BossWarning").visible,
		"Victory leaves no hazard or boss warning")
	await _verify_result_message("VictoryMessage", "Crystal Caverns Cleared!", "Aster · Normal")
	await _snap("15-caverns-victory")
	var old_run := _arena
	if not await _press("PlayAgain") or not _bind(CAVERNS, &"aster", NORMAL):
		return false
	_check(not is_instance_valid(old_run) and _timeline.elapsed < 2.0 and _hero.health.current == _hero.health.maximum,
		"Play Again starts a fresh run on the same stage and difficulty")
	await _snap("16-caverns-replay")
	return await _press("PauseButton") and await _press("BackToMenu")


func _xp_and_upgrade() -> bool:
	_aid("Four naturally spawned mites are staged at 72 px with 1 HP and movement held. Hero projectiles finish them. Their real gems are picked up through attraction.")
	_hero.global_position = Vector2(0, 80)
	for index in 4:
		_spawner.set("_time_until_spawn", 0.01)
		if not await _wait_for(func() -> bool: return _enemy(&"crystal_mite") != null, 60, "Crystal Mite spawns in Wave 1"):
			return false
		var mite := _enemy(&"crystal_mite")
		_spawner.set("_time_until_spawn", 30.0)
		mite.global_position = _hero.global_position + Vector2(72, 0)
		mite.set_physics_process(false)
		mite.health.damage(mite.health.current - 1)
		if not await _wait_for(func() -> bool: return _timeline.enemies_defeated == index + 1, 170, "Hero attacks defeat mite %d" % (index + 1)):
			return false
		await _ticks(28)
	var picker := _arena.get_node("%UpgradePicker") as Control
	if not _check(picker.visible and paused and _arena.get_node("%Progression").get("level") == 2,
			"Real gem pickups reach level 2 and open the upgrade picker"):
		return false
	await _snap("05-caverns-level-up")
	var id: StringName = picker.get("_offered_ids")[0]
	var old_rank := _hero.abilities.rank_of(id)
	return await _choose(picker, 0) and _check(_hero.abilities.rank_of(id) == old_rank + 1, "The selected level-up card grants a rank")


func _dodge_crystal(field: Node) -> bool:
	_aid("A placed crystal's idle timer is shortened to one physics frame. Normal movement carries the hero's entire silhouette out of the ring.")
	var crystal := field.get_child(0) as Hazard
	var bounds: Rect2 = _arena.get("_field_bounds")
	var radius := crystal.definition.radius
	var direction := Vector2.ZERO
	var finish := Vector2.INF
	for trial: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP]:
		# A lateral dodge must clear the hood and cloak. An upward dodge only has the feet behind.
		var clearance := 70.0 if trial.y == 0.0 else 24.0
		var candidate := crystal.global_position + trial * (radius + clearance)
		if bounds.grow(-16.0).has_point(candidate) and _path_clear(
				crystal.global_position + trial * (radius - 26.0), candidate):
			direction = trial
			finish = candidate
			break
	if not _check(direction != Vector2.ZERO, "The crystal has a walkable exit"):
		return false
	_hero.global_position = crystal.global_position + direction * (radius - 26.0)
	crystal.set("_remaining", 0.01)
	if not await _wait_for(func() -> bool: return crystal.state == Hazard.State.WARNING, 15, "Crystal shows its warning before dealing damage"):
		return false
	var before := _hero.health.current
	var remaining := crystal.phase_progress()
	if not await _press("PauseButton"):
		return false
	await _ticks(15)
	_check(is_equal_approx(remaining, crystal.phase_progress()), "Crystal warning holds while the game is paused")
	if not await _press("Resume"):
		return false
	await _snap("06-resonance-crystal-warning")
	await _walk_toward(finish, 38, 4.0)
	if not await _wait_for(func() -> bool: return crystal.state == Hazard.State.RECOVERY, 60, "Warned crystal pulses"):
		return false
	return _check(not Silhouette.circle(_hero, crystal.global_position, radius) and _hero.health.current == before,
		"Walking the full silhouette outside the warning ring avoids damage")


func _waves_and_chest() -> bool:
	_aid("The survival clock jumps to 60.1, 75.1 and 120.1 seconds, then runs normally at each checkpoint. Wave selection uses a seeded RNG. Extra level-ups choose the first available card.")
	_hero.global_position = Vector2(0, 90)
	_advance(60.1)
	_spawner.set("_time_until_spawn", 0.01)
	if not await _wait_for(func() -> bool: return _enemy(&"glimmer_bat") != null, 500, "Wave 2 spawns a Glimmer Bat", true):
		return false
	await _snap("07-glimmer-bat")
	_spawner.call("clear_enemies")
	_spawner.set("_time_until_spawn", 30.0)
	_advance(75.1)
	if not await _wait_for(func() -> bool: return _enemy(&"crystal_mite", &"prismatic_mite") != null, 70, "Scheduled Prismatic Mite spawns"):
		return false
	var elite := _enemy(&"crystal_mite", &"prismatic_mite")
	elite.global_position = Vector2(-96, 89)
	elite.set_physics_process(false)
	await _snap("08-prismatic-mite")
	_aid("The elite is moved into frame and held. The fixture heals Aster and stages the elite at 1 HP so a normal auto-attack finishes it.")
	_hero.health.heal(_hero.health.maximum)
	elite.health.damage(elite.health.current - 1)
	if not await _wait_for(func() -> bool: return get_nodes_in_group(&"treasure_chests").size() == 1, 140, "Defeating the elite drops exactly one chest"):
		return false
	await _snap("09-caverns-chest")
	var chest := get_first_node_in_group(&"treasure_chests") as Node2D
	await _walk_toward(chest.global_position, 42, 21.0)
	var treasure := _arena.get_node("%TreasurePicker") as Control
	if not await _wait_for(func() -> bool: return treasure.visible and paused, 30, "Walking into the chest opens the treasure picker"):
		return false
	await _snap("10-caverns-treasure")
	var cards: Array = treasure.get("_offered_ids")
	var seat := cards.find(&"star_essence_cache")
	if not _check(seat >= 0, "The treasure includes a Star Essence Cache") or not await _choose(treasure, seat):
		return false
	_check(not paused, "Choosing the cache resumes the fight")
	_advance(120.1)
	_spawner.set("_time_until_spawn", 0.01)
	if not await _wait_for(func() -> bool: return _enemy(&"geode_sentinel") != null, 520, "Wave 3 spawns a Geode Sentinel", true):
		return false
	if not await _dodge_shard(_enemy(&"geode_sentinel") as Ranged):
		return false
	return await _scheduled_sentinel_elite()


func _dodge_shard(sentinel: Ranged) -> bool:
	_aid("The Sentinel and hero are aligned across an open lane. Other enemies are dismissed and new ordinary spawns are postponed to isolate the shard.")
	for value in get_nodes_in_group(&"combat_enemies"):
		var enemy := value as Enemy
		if is_instance_valid(enemy) and enemy != sentinel:
			enemy.dismiss()
	_spawner.set("_time_until_spawn", 30.0)
	_hero.health.heal(_hero.health.maximum)
	_hero.global_position = Vector2(0, 73)
	sentinel.global_position = Vector2(163, 73)
	if not await _wait_for(func() -> bool: return sentinel.get("_phase") == Ranged.Phase.WIND_UP, 130, "Sentinel telegraphs its Crystal Shard", true):
		return false
	var before := _hero.health.current
	await _snap("11-before-sentinel-warning")
	await _drive(Vector2.UP, 19)
	if not await _wait_for(func() -> bool: return _active_shard(), 65, "Sentinel releases an actual projectile"):
		return false
	await _snap("11-sentinel-shard", 16)
	await _ticks(43)
	return _check(_hero.health.current == before, "Leaving the locked Sentinel line dodges its projectile")


func _scheduled_sentinel_elite() -> bool:
	_aid("The clock jumps to 139.5, then crosses 140 seconds at the ordinary rate. For the finishing hit, the elite is held in view at 1 HP.")
	_spawner.call("clear_enemies")
	_spawner.set("_time_until_spawn", 30.0)
	_arena.call("_clear_projectiles")
	_hero.global_position = Vector2(0, 72)
	_advance(139.5)
	await _ticks(12)
	_check(_timeline.elapsed < 140.0 and _enemy(&"geode_sentinel", &"prismatic_sentinel") == null,
		"Prismatic Sentinel stays absent before its scheduled time")
	if not await _wait_for(func() -> bool: return _enemy(&"geode_sentinel", &"prismatic_sentinel") != null, 105,
			"Prismatic Sentinel spawns once its 140-second encounter opens", true):
		return false
	var elite := _enemy(&"geode_sentinel", &"prismatic_sentinel")
	elite.global_position = Vector2(151, 72)
	elite.set_physics_process(false)
	_check(_timeline.elapsed >= 140.0 and get_nodes_in_group(&"treasure_chests").is_empty()
		and _timeline.elites_defeated == 1, "The second elite arrives after the first chest is collected")
	await _snap("11x-prismatic-sentinel")
	elite.health.damage(elite.health.current - 1)
	if not await _wait_for(func() -> bool: return _timeline.elites_defeated == 2, 140,
			"Hero attacks defeat the Prismatic Sentinel", true):
		return false
	await _ticks(24)
	_check(get_nodes_in_group(&"treasure_chests").size() == 1, "Prismatic Sentinel drops exactly one chest")
	await _snap("11y-prismatic-sentinel-chest")
	return true


func _fight_guardian() -> bool:
	_aid("The clock jumps to 180 seconds. The boss introduction plays normally. Uncollected rewards are cleared after their drop checks to keep reward menus out of the dodges. Attacks run on their ordinary clocks.")
	for gem in get_nodes_in_group(&"xp_gems"):
		gem.queue_free()
	for chest in get_nodes_in_group(&"treasure_chests"):
		chest.queue_free()
	_advance(180.0)
	var hud := _arena.get_node("%HUD")
	var intro := hud.get_node("%BossWarning") as Control
	if not await _wait_for(func() -> bool: return intro.visible, 120, "Prismheart introduction appears at 180 seconds"):
		return false
	await _snap("12-prismheart-introduction")
	var boss := _arena.get("_boss") as Guardian
	if not _check(boss != null and _arena.get_node("World/HazardField").get_child_count() == 0, "Prismheart replaces the waves and environment strikes"):
		return false
	boss.global_position = Vector2(-105, 65)
	_hero.global_position = Vector2(145, 65)
	if not await _wait_for(func() -> bool: return boss.attack_state == Guardian.State.LANCE_WARNING,
			260, "Phase 1 starts with a Crystal Lance warning", true):
		return false
	_check(hud.get_node("%BossVitals").visible and hud.get_node("%BossPhase").text == "Phase 1", "The named boss bar shows Phase 1")
	await _snap("13a-prismheart-lance")
	var hp := _hero.health.current
	await _drive(Vector2.UP, 23)
	if not await _wait_for(func() -> bool: return boss.attack_state == Guardian.State.RECOVERY, 180,
			"Crystal Lance completes before Shardfall"):
		return false
	_check(_hero.health.current == hp, "Leaving the locked Lance line avoids a hit")
	_aid("During Lance recovery, the next dodge starts in the open central cavern. Shardfall still chooses and resolves its own markers.")
	boss.global_position = Vector2(-155, 46)
	_hero.global_position = Vector2(22, -12)
	if not await _wait_for(func() -> bool: return boss.attack_state == Guardian.State.SHARDFALL_WARNING, 230, "Phase 1 also warns before Shardfall"):
		return false
	await _snap("13b-prismheart-shardfall")
	var points: PackedVector2Array = boss.get("_shard_points")
	var dodge := _shardfall_escape(points, float(boss.definition.get("shard_radius")), boss)
	var shardfall_hp := _hero.health.current
	if not _check(dodge.is_finite(), "Shardfall leaves a reachable clear point"):
		return false
	await _walk_toward(dodge, 44, 4.0)
	if not await _wait_for(func() -> bool: return boss.attack_state == Guardian.State.RECOVERY, 75, "Shardfall resolves before the next attack"):
		return false
	_check(_hero.health.current == shardfall_hp, "Walking out of the Shardfall markers avoids a hit")
	_check(boss.health.current < boss.health.maximum, "Hero auto-attacks hit the active guardian")
	_aid("Direct damage moves the guardian just below half HP and positions both actors before Phase 2. The dodge uses ordinary movement and the final blow comes from the hero.")
	boss.health.damage(boss.health.current - int(boss.health.maximum * 0.5) + 1)
	boss.global_position = Vector2(-150, 0)
	_hero.global_position = Vector2(110, 0)
	if not _check(boss.phase == 2 and hud.get_node("%BossPhase").text == "Phase 2", "Half HP triggers and labels Phase 2"):
		return false
	if not await _wait_for(func() -> bool: return boss.attack_state == Guardian.State.RESONANCE_WARNING, 170, "Phase 2 telegraphs Resonance Burst"):
		return false
	await _snap("14a-prismheart-resonance-warning")
	var origin: Vector2 = boss.get("_origin")
	var angle: float = boss.get("_gap_angle")
	var target := _resonance_escape(origin, angle, boss._gap_half_angle(), boss)
	var wave_hp := _hero.health.current
	if not _check(target.is_finite(), "The displayed Resonance gap leaves a reachable full-body dodge"):
		return false
	await _walk_toward(target, 48, 3.0)
	if not await _wait_for(func() -> bool: return boss.attack_state == Guardian.State.RESONANCE_WAVE, 90, "Resonance expands into the displayed sector"):
		return false
	await _snap("14b-prismheart-resonance-wave", 23)
	if not await _wait_for(func() -> bool: return boss.attack_state == Guardian.State.RECOVERY, 130, "Resonance Burst completes"):
		return false
	_check(_hero.health.current == wave_hp, "Moving into the displayed Resonance Burst gap avoids damage")
	_aid("The guardian is lowered to 1 HP after observing both phases. A normal hero projectile delivers the finishing hit.")
	boss.health.damage(boss.health.current - 1)
	return await _wait_for(func() -> bool: return _timeline.phase == Timeline.Phase.VICTORY, 190, "Hero kills the guardian and triggers Caverns Victory")


func _verify_saved_progress() -> bool:
	_app.queue_free()
	await _ticks(6)
	await _launch()
	if not await _select_hero(&"aster") or not await _press("CrystalCaverns"):
		return false
	var service = _app.get("service")
	_check(service.record(CAVERNS, NORMAL).get("clears", 0) == 1 and _button("CrystalCaverns").accessibility_description.contains("Cleared"),
		"Relaunching reloads the Caverns clear")
	if not await _press("Hard"):
		return false
	_check(service.can_start(CAVERNS, HARD), "Caverns Hard unlocks after the Caverns Normal clear")
	var scroll := _app.get("_screen").get_node("SafeArea/Layout/Scroll") as ScrollContainer
	scroll.ensure_control_visible(_button("Hard"))
	await _snap("17-caverns-hard-unlocked")
	if not await _press("StartAdventure") or not _bind(CAVERNS, &"aster", HARD):
		return false
	var difficulty: Resource = _arena.get("_difficulty")
	var hazards: Node = _arena.get_node("World/HazardField")
	if not _check(difficulty.boss_hp_multiplier > 1.0 and hazards.get_child_count() > 0, "Hard starts with its scaling and Caverns hazards"):
		return false
	return await _lose_and_retry_hard(hazards)


func _lose_and_retry_hard(hazards: Node) -> bool:
	_aid("Aster starts at 1 HP and stands at the staged crystal. Its idle wait is shortened. The live warned pulse delivers the lethal hit.")
	_spawner.call("clear_enemies")
	_spawner.set("_time_until_spawn", 30.0)
	_hero.health.damage(_hero.health.current - 1)
	var crystal := hazards.get_child(0) as Hazard
	_hero.global_position = crystal.global_position
	var pulse := {"hit": false}
	crystal.pulsed.connect(func(hit: bool) -> void: pulse["hit"] = hit, CONNECT_ONE_SHOT)
	crystal.set("_remaining", 0.01)
	if not await _wait_for(func() -> bool: return _timeline.phase == Timeline.Phase.DEFEAT, 100,
			"A live Resonance Crystal pulse ends Caverns Hard"):
		return false
	_check(pulse.hit and paused and not _hero.health.is_alive() and hazards.get_child_count() == 0,
		"The lethal pulse opens defeat and clears active hazards")
	var service = _app.get("service")
	var lost: Dictionary = service.character_record(&"aster", CAVERNS, HARD)
	_check(not lost.is_empty() and lost.get("clears", -1) == 0 and service.can_start(CAVERNS, HARD),
		"The Hard defeat records the attempt and keeps the difficulty unlocked")
	await _verify_result_message("GameOverMessage", "Crystal Caverns", "Aster · Hard")
	await _snap("17a-caverns-hard-defeat")
	var old_run := _arena
	var previous_run_id: int = _arena.get("run_id")
	if not await _press("TryAgain") or not _bind(CAVERNS, &"aster", HARD):
		return false
	_check(not is_instance_valid(old_run) and _arena.get("run_id") > previous_run_id
		and _timeline.elapsed < 2.0 and _hero.health.current == _hero.health.maximum,
		"Try Again creates a fresh Caverns Hard run with the same hero")
	await _snap("17b-caverns-hard-try-again")
	return await _press("PauseButton") and await _press("BackToMenu")


func _verify_result_message(node_name: String, stage: String, details: String) -> void:
	await _ticks(3)
	var label := _arena.get_node("%" + node_name) as Label
	var panel := label.get_parent().get_parent() as Control
	var viewport := root.get_visible_rect()
	_check(label.is_visible_in_tree() and label.text == "%s\n%s" % [stage, details],
		"%s shows the selected stage, character and difficulty" % node_name)
	_check(viewport.encloses(panel.get_global_rect()) and panel.get_global_rect().encloses(label.get_global_rect()),
		"%s and its result panel fit inside the viewport" % node_name)


func _alternate_hero(id: StringName, size: Vector2i) -> bool:
	root.size = size
	await _ticks(14)
	if not await _select_hero(id) or not await _press("CrystalCaverns") or not await _press("Normal") or not await _press("StartAdventure"):
		return false
	if not _bind(CAVERNS, id, NORMAL):
		return false
	_spawner.call("clear_enemies")
	_spawner.set("_time_until_spawn", 30.0)
	var bounds: Rect2 = _arena.get("_field_bounds")
	var start := _hero.global_position
	await _drive(Vector2.RIGHT, 15)
	_check(_hero.global_position.x > start.x + 22.0 and bounds.has_point(_hero.global_position)
		and _hero.has_node("CharacterTalent"), "%s moves with their own talent on the resized Caverns" % id)
	var area := _arena.get_node("%HUD").get_node("%MovementArea") as Control
	_check(area.get_global_rect().has_area() and _arena.get_node("World/HazardField").get_child_count() > 0,
		"%s resized layout preserves a play area and hazards" % id)
	if DisplayServer.get_name() != "headless":
		var actual_ratio := float(root.size.x) / float(root.size.y)
		_check(absf(actual_ratio - float(size.x) / float(size.y)) < 0.04, "Caverns rendered at the requested %s aspect" % size)
		print("M11 viewport: %s window %s logical %s" % [id, root.size, get_root().get_visible_rect().size])
	await _snap("18-caverns-%s-%dx%d" % [id, size.x, size.y])
	return await _press("PauseButton") and await _press("BackToMenu")


func _bind(stage: StringName, character: StringName, difficulty: StringName) -> bool:
	_arena = _app.get("_screen") as Node2D
	_hero = _arena.get_node_or_null("%Player") as Player if _arena != null else null
	_timeline = _arena.get_node_or_null("%RunTimeline") as Timeline if _arena != null else null
	if not _check(_hero != null and _timeline != null and _hero.definition.id == character
			and _arena.get("definition").id == stage and _arena.get("_difficulty").id == difficulty,
			"Starts %s as %s on %s" % [stage, character, difficulty]):
		return false
	_spawner = _arena.get_node("%WaveSpawner")
	var random: RandomNumberGenerator = _spawner.get("_random")
	random.seed = 1117
	var upgrade_random: RandomNumberGenerator = _arena.get("_upgrade_random")
	upgrade_random.seed = 1118
	return true


func _enemy(id: StringName, elite_id: StringName = &"") -> Enemy:
	for value in get_nodes_in_group(&"combat_enemies"):
		var enemy := value as Enemy
		if enemy == null or not enemy.health.is_alive() or enemy.definition.id != id:
			continue
		if (elite_id.is_empty() and enemy.elite == null) or (enemy.elite != null and enemy.elite.id == elite_id):
			return enemy
	return null


func _active_shard() -> bool:
	for node in _arena.get_node("%Effects").get_children():
		if node is Shard:
			return true
	return false


func _shardfall_escape(points: PackedVector2Array, radius: float, boss: Guardian) -> Vector2:
	var bounds: Rect2 = _arena.get("_field_bounds")
	var current := Silhouette.pose(_hero)
	for step: float in [80.0, 100.0, 122.0, 138.0]:
		for index in 12:
			var motion := Vector2.from_angle(float(index) * TAU / 12.0) * step
			var candidate := _hero.global_position + motion
			if not bounds.grow(-17.0).has_point(candidate) or not _path_clear(_hero.global_position, candidate):
				continue
			if _boss_blocks_dodge(current, motion, boss):
				continue
			var pose: Transform2D = current.transform
			pose.origin += motion
			var clear := true
			for point in points:
				if Geometry.circle(current.mask, pose, point, radius + 10.0):
					clear = false
					break
			if clear:
				return candidate
	return Vector2.INF


func _resonance_escape(origin: Vector2, angle: float, gap: float, boss: Guardian) -> Vector2:
	var bounds: Rect2 = _arena.get("_field_bounds")
	var current := Silhouette.pose(_hero)
	for step: float in [60.0, 80.0, 100.0, 120.0, 140.0]:
		for index in 12:
			var motion := Vector2.from_angle(float(index) * TAU / 12.0) * step
			var candidate := _hero.global_position + motion
			if not bounds.grow(-17.0).has_point(candidate) or not _path_clear(_hero.global_position, candidate):
				continue
			if _boss_blocks_dodge(current, motion, boss):
				continue
			var pose: Transform2D = current.transform
			pose.origin += motion
			if not Geometry.ring_sector(current.mask, pose, origin, 0.0, 800.0, angle, gap - 0.12):
				return candidate
	return Vector2.INF


func _boss_blocks_dodge(current: Dictionary, motion: Vector2, boss: Guardian) -> bool:
	var target := Silhouette.pose(boss)
	var separation: Vector2 = (current.bounds as Rect2).get_center() - (target.bounds as Rect2).get_center()
	return not Geometry.sweep(current.mask, current.transform, motion, target.mask, target.transform,
		false, separation.dot(motion) > 0.0).is_empty()


func _path_clear(start: Vector2, finish: Vector2) -> bool:
	var space := _arena.get_world_2d().direct_space_state
	var side := start.direction_to(finish).orthogonal() * 17.0
	for offset: Vector2 in [Vector2.ZERO, side, -side]:
		var ray := PhysicsRayQueryParameters2D.create(start + offset, finish + offset, 1)
		if not space.intersect_ray(ray).is_empty():
			return false
	return true


func _walk_toward(target: Vector2, max_frames: int, tolerance: float = 8.0) -> void:
	for index in max_frames:
		var offset := target - _hero.global_position
		if offset.length() <= tolerance:
			break
		_set_movement(offset.normalized())
		await physics_frame
	_set_movement(Vector2.ZERO)


func _drive(direction: Vector2, frames: int) -> void:
	_set_movement(direction)
	await _ticks(frames)
	_set_movement(Vector2.ZERO)


func _set_movement(direction: Vector2) -> void:
	var strength := [maxf(0.0, -direction.x), maxf(0.0, direction.x),
		maxf(0.0, -direction.y), maxf(0.0, direction.y)]
	var actions := [&"move_left", &"move_right", &"move_up", &"move_down"]
	for index in actions.size():
		if strength[index] > 0.05:
			Input.action_press(actions[index], strength[index])
		else:
			Input.action_release(actions[index])


func _choose(picker: Control, seat: int) -> bool:
	var button := picker.get_node_or_null("%%Choice%d" % (seat + 1)) as Button
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "Reward card %d is usable" % (seat + 1)):
		return false
	button.pressed.emit()
	await _ticks(8)
	return true


func _button(name: String) -> Button:
	var screen: Node = _app.get("_screen")
	return screen.find_child(name, true, false) as Button if screen != null else null


func _press(name: String) -> bool:
	var button := _button(name)
	if not _check(button != null and button.is_visible_in_tree() and not button.disabled, "Usable action: %s" % name):
		return false
	button.pressed.emit()
	await _ticks(8)
	return true


func _advance(seconds: float) -> void:
	_timeline.advance(maxf(0.0, seconds - _timeline.elapsed))


func _wait_for(condition: Callable, frames: int, label: String, accept_upgrades := false) -> bool:
	for index in frames:
		if accept_upgrades:
			var picker := _arena.get_node("%UpgradePicker") as Control
			if picker.visible and not await _choose(picker, 0):
				return false
		if condition.call():
			return _check(true, label)
		await physics_frame
	return _check(bool(condition.call()), label)


func _ticks(count: int) -> void:
	for index in count:
		await physics_frame


func _snap(name: String, settle := 6) -> void:
	if _folder.is_empty():
		return
	for index in settle:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(_folder.path_join(name + ".png")) == OK, "Rendered %s" % name)


func _aid(description: String) -> void:
	print("M11 QA aid: %s" % description)


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("M11 check failed: %s" % label)
	return condition
