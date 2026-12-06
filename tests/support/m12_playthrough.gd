extends SceneTree
## Drives the live event flow through the application with isolated data. Captures are optional.

const Fixture := preload("res://tests/support/app_fixture.gd")
const Store := preload("res://core/persistence/save_store.gd")
const Arena := preload("res://features/levels/whispering_grove/whispering_grove.gd")
const Player := preload("res://features/player/player.gd")
const Enemy := preload("res://features/enemies/enemy_actor.gd")
const Guardian := preload("res://features/bosses/prismheart_guardian.gd")
const XpGem := preload("res://features/progression/xp_gem.gd")
const Timeline := preload("res://features/levels/run_timeline.gd")
const EventDirector := preload("res://features/events/event_director.gd")
const Schedule := preload("res://features/events/event_schedule.gd")
const Trial := preload("res://features/events/echo_trial.gd")
const Grove := preload("res://data/levels/whispering_grove.tres")
const Caverns := preload("res://data/levels/crystal_caverns.tres")
const XP_GEM := preload("res://features/progression/xp_gem.tscn")

const ASTER := &"aster"
const BRAM := &"bram"
const LUMI := &"lumi"
const SHRINE := &"mystic_shrine"
const ALTAR := &"risk_altar"
const CACHE := &"hidden_cache"
const SPIRIT := &"wandering_spirit"
const WINDS := &"swift_winds"
const ESSENCE := &"star_essence_cache"
const DIRECTIONS := [&"move_left", &"move_right", &"move_up", &"move_down"]

var _app: Node
var _arena: Arena
var _hero: Player
var _timeline: Timeline
var _events: EventDirector
var _folder := ""
var _resize_during_run := false
var _requested_seed := 0
var _checks := 0
var _failures := 0
var _shrine_position := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_resize_during_run = args.has("resize")
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		_folder = ProjectSettings.globalize_path(args[0])
		if not _check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "Capture directory is writable"):
			quit(1)
			return
	var profile := Store.default_snapshot()
	profile.profile.star_essence = 250
	profile.profile.best_records = {"whispering_grove": {"normal": {
		"clears": 1, "enemies_defeated": 10, "highest_level": 4, "survival_seconds": 180.0,
	}}}
	profile.character_progress.unlocked_characters = ["aster", "bram", "lumi"]
	profile.settings.music_volume = 0.0
	profile.settings.sfx_volume = 0.0
	var path := Fixture.isolated_path()
	if not _check(Store.new(path).save_snapshot(profile), "The disposable profile saves"):
		quit(1)
		return
	node_added.connect(_set_seed_on_entry)
	_app = Fixture.instantiate(path)
	root.add_child(_app)
	await _ticks(6)
	_aid("The isolated profile has a Grove clear, all three heroes and 250 Star Essence.")
	if await _grove_run() and await _caverns_success() and await _caverns_timeout():
		var saved := Store.new(path).load_snapshot()
		_check(saved.profile.best_records.whispering_grove.normal.clears == 2
			and saved.profile.best_records.crystal_caverns.normal.clears == 1
			and saved.profile.star_essence == _app.get("service").balance()
			and saved.character_progress.last_selected_character == String(BRAM),
			"Reopening the save preserves both clears, balance and selected hero")
		_check(saved.schema_version == Store.SCHEMA_VERSION and not saved.has("events"),
			"The persisted profile stays on the existing schema")
	_set_direction(Vector2.ZERO)
	print("M12 playthrough: %d checks, %d failures" % [_checks, _failures])
	_app.call("request_quit", int(_failures > 0))


func _grove_run() -> bool:
	if not await _enter(Grove, ASTER, SHRINE, CACHE):
		return false
	if not await _find(SHRINE):
		return false
	var marker: Node2D = _events.get("_marker")
	_shrine_position = marker.global_position
	await _snap("01-grove-discovery")
	if not await _approach():
		return false
	await _snap("02-grove-interact")
	_aid("Starting XP for one level is granted in the same frame as the shrine request.")
	var progress := _arena.get_node("%Progression")
	var show_upgrade := _arena.get_node("%UpgradePicker") as Control
	var show_event := _arena.get_node_or_null("%EventPicker") as Control
	if not _check(show_event != null, "The shrine has a shared choice panel"):
		return false
	var prompt := _button("Interact")
	if not _check(_click(prompt), "Interact accepts a simulated input release"):
		return false
	_click(prompt)
	progress.call("grant_xp", progress.get("required_xp"))
	if not await _wait_for(func() -> bool: return show_upgrade.visible and not show_event.visible and paused,
			45, "A pending level-up takes priority over the shrine"):
		return false
	await _snap("03-grove-priority-upgrade")
	if not await _choose(show_upgrade) or not await _wait_for(func() -> bool: return show_event.visible and not show_upgrade.visible and paused,
			45, "The shrine follows the upgrade without unpausing"):
		return false
	var still := _timeline.elapsed
	await _ticks(20)
	_check(is_equal_approx(_timeline.elapsed, still), "A shrine choice holds active survival time")
	await _snap("04-grove-shrine-choice")
	var prior_speed := _hero.effective_move_speed()
	if not await _choose(show_event, WINDS):
		return false
	_check(not paused and _hero.effective_move_speed() > prior_speed and _hero.event_effects.swift_remaining > 34.0
		and _events.completed == 1 and _events.activated == 1, "Swift Winds applies once and gameplay resumes")
	if not await _find(CACHE) or not await _approach():
		return false
	await _snap("05-grove-hidden-cache")
	var service = _app.get("service")
	var balance: int = service.balance()
	if not await _touch_interact() or not await _reward(ESSENCE, "06-grove-cache-reward"):
		return false
	var ledger: Object = _arena.get("_treasure_rewards")
	_check(ledger.get("pending_essence") > 0 and service.balance() == balance and _events.completed == 2,
		"The cache adds one Essence choice to the run ledger without changing the saved balance")
	if not await _boss("AncientGroveBeast", "07-grove-boss-intro", "08-grove-victory"):
		return false
	_check(service.balance() > balance and service.record(Grove.id, &"normal").clears == 2,
		"Grove victory settles the run and the pending cache")
	return await _press("VictoryMainMenu")


func _caverns_success() -> bool:
	await _resize(Vector2i(372, 806))
	if not await _enter(Caverns, LUMI, ALTAR, SPIRIT):
		return false
	_check(_arena.get_node_or_null("World/HazardField") != null, "Caverns still owns its environmental hazard field")
	if not await _find(ALTAR) or not await _approach():
		return false
	var marker: Node2D = _events.get("_marker")
	_check(marker.global_position.distance_to(_shrine_position) > 1.0, "The second seeded run uses a different world position")
	await _snap("09-caverns-altar")
	if not await _press("Interact"):
		return false
	var picker := _arena.get_node("%EventPicker") as Control
	await _snap("10-caverns-accept-or-leave")
	if not await _choose(picker, &"leave_trial"):
		return false
	if not _check(not paused and is_instance_valid(marker) and _events.completed == 0
			and not (_events.get("_trial") as Trial).is_active(), "Leaving an altar is penalty-free and keeps the discovery available"):
		return false
	if not await _begin_trial("11-caverns-trial-warning"):
		return false
	var trial := _events.get("_trial") as Trial
	var opponent: Enemy = trial.get("_opponent")
	_check(opponent.elite != null and opponent.elite.id == &"prismatic_mite", "Caverns chooses its authored challenge elite")
	await _snap("12-caverns-echo-trial")
	_aid("The trial's real elite is staged close at 1 HP. Lumi's normal automatic attacks finish it.")
	_hero.global_position = Vector2(0, 40)
	opponent.global_position = Vector2(105, 40)
	opponent.set_physics_process(false)
	opponent.health.damage(opponent.health.current - 1)
	if not await _wait_for(func() -> bool: return _events.challenges_won == 1, 400, "Defeating the trial elite grants one success"):
		return false
	_check(not trial.is_active() and get_nodes_in_group(&"treasure_chests").is_empty() and _events.completed == 1,
		"Trial success ends the encounter and creates no duplicate elite chest")
	if not await _reward(&"", "13-caverns-trial-reward") or not await _find(SPIRIT) or not await _approach():
		return false
	await _snap("14-caverns-wandering-spirit")
	if not await _press("Interact"):
		return false
	_check(not paused and _events.completed == 2 and _hero.event_effects.spirit_remaining > 29.0,
		"Spirit activation applies its timed gift without opening a modal")
	var gem := XP_GEM.instantiate() as XpGem
	var pickups := _arena.get_node("%Rewards") as Node2D
	var collected: Array[int] = []
	gem.position = pickups.to_local(_hero.global_position + Vector2(115, 0))
	gem.setup(_hero, 8)
	gem.collected.connect(_arena._collect_xp.bind(gem), CONNECT_ONE_SHOT)
	gem.collected.connect(func(amount: int) -> void: collected.append(amount), CONNECT_ONE_SHOT)
	pickups.add_child(gem)
	if not await _wait_for(func() -> bool: return not collected.is_empty(), 80, "Spirit draws in a real gem beyond the unbuffed range"):
		return false
	_check(collected == [8]
		and is_instance_valid(_hero.abilities.effect_for(&"healing_sprite")), "The collected gem grants unchanged XP alongside Lumi's companion")
	var upgrade := _arena.get_node("%UpgradePicker") as Control
	await _ticks(4)
	if upgrade.visible and not await _choose(upgrade):
		return false
	await _snap("15-caverns-spirit-follower")
	if not await _boss("PrismheartGuardian", "16-caverns-boss-intro", "18-caverns-victory"):
		return false
	var previous := _arena
	if not await _press("PlayAgain") or not _bind(Caverns.id, LUMI):
		return false
	_check(not is_instance_valid(previous) and _events.spawned == 0 and _events.completed == 0
		and _hero.event_effects.spirit_remaining == 0.0 and _hero.event_effects.swift_remaining == 0.0,
		"Play Again frees the old run and starts with no event states or temporary modifiers")
	return await _press("PauseButton") and await _press("BackToMenu")


func _caverns_timeout() -> bool:
	await _resize(Vector2i(520, 716))
	if not await _enter(Caverns, BRAM, ALTAR, CACHE) or not await _find(ALTAR) or not await _approach():
		return false
	if not await _begin_trial("19-wide-trial-warning"):
		return false
	var trial := _events.get("_trial") as Trial
	var opponent: Enemy = trial.get("_opponent")
	var remaining := trial.remaining
	if not await _press("PauseButton"):
		return false
	await _ticks(30)
	_check(absf(trial.remaining - remaining) < 0.4 and paused, "The trial clock holds when paused")
	await _snap("20-wide-trial-paused")
	if not await _press("Resume"):
		return false
	_aid("The live trial opponent is held outside Bram's attack range. Its normal 25-second countdown expires.")
	_hero.global_position = Vector2(0, 40)
	opponent.global_position = Vector2(-180, -100)
	opponent.set_physics_process(false)
	if not await _wait_for(func() -> bool: return not trial.is_active(), 1580, "The actual challenge countdown ends"):
		return false
	_check(_events.challenges_won == 0 and _events.completed == 0 and get_nodes_in_group(&"treasure_chests").is_empty()
		and not (_arena.get_node("%TreasurePicker") as Control).visible and not paused, "Timeout grants no treasure and leaves survival running")
	await _snap("21-wide-trial-timeout", 1)
	if not await _find(CACHE):
		return false
	_check(not paused and _events.activated == 1, "An ignored second event leaves the game running")
	await _snap("22-wide-ignored-cache")
	_advance(180.0)
	if not await _wait_for(func() -> bool: return _timeline.phase == Timeline.Phase.BOSS_INTRO, 40, "Ignoring an event does not delay the guardian"):
		return false
	_check(not is_instance_valid(_events.get("_marker")) and not trial.is_active(), "Boss introduction removes the unclaimed event and trial state")
	_hero.health.damage(_hero.health.current)
	if not await _wait_for(func() -> bool: return _timeline.phase == Timeline.Phase.DEFEAT, 45, "A staged lethal hit opens the real Defeat panel"):
		return false
	await _snap("23-wide-defeat")
	return true


func _begin_trial(capture: String) -> bool:
	if not await _press("Interact"):
		return false
	var picker := _arena.get_node("%EventPicker") as Control
	var offered: Array = picker.get("_offered_ids")
	if not _check(offered.size() == 2 and offered.has(&"leave_trial"), "Altar displays one acceptance and one leave action") \
			or not await _choose(picker, &"accept_trial"):
		return false
	var trial := _events.get("_trial") as Trial
	if not _check(not paused and trial.state == Trial.State.WARNING, "Accepting starts the trial warning while normal gameplay continues"):
		return false
	await _snap(capture, 1)
	return await _wait_for(func() -> bool: return trial.state == Trial.State.FIGHT, 330, "The warning precedes one valid challenge spawn")


func _reward(id: StringName, capture: String) -> bool:
	var picker := _arena.get_node("%TreasurePicker") as Control
	if not await _wait_for(func() -> bool: return picker.visible and paused, 65, "Event invokes the shared treasure choice"):
		return false
	await _snap(capture)
	return await _choose(picker, id) and _check(not picker.visible and not paused, "Taking one reward dismisses the treasure choice")


func _boss(expected: String, intro_capture: String, result_capture: String) -> bool:
	_advance(180.0)
	if not await _wait_for(func() -> bool: return is_instance_valid(_arena.get("_boss")), 45, "The authored guardian enters after survival"):
		return false
	var boss: Node2D = _arena.get("_boss")
	_check(String(boss.name) == expected and not is_instance_valid(_events.get("_marker"))
		and not (_events.get("_trial") as Trial).is_active(), "The expected guardian enters with the event director clean")
	await _snap(intro_capture)
	if not await _wait_for(func() -> bool: return _timeline.phase == Timeline.Phase.BOSS_FIGHT, 220, "The guardian leaves its protective introduction"):
		return false
	if expected == "PrismheartGuardian":
		_hero.global_position = Vector2(55, 35)
		boss.global_position = Vector2(-100, 35)
		var warn := func() -> bool:
			return is_instance_valid(boss) and boss.get("attack_state") in [Guardian.State.LANCE_WARNING, Guardian.State.SHARDFALL_WARNING]
		if not await _wait_for(warn, 250, "Prismheart uses its authored attack warning", true):
			return false
		await _snap("17-caverns-boss-warning")
	_aid("A staged hit defeats the active guardian so the genuine reward settlement and restart are exercised.")
	var health: Node = boss.get_node("Health")
	health.call("damage", health.get("current"))
	if not await _wait_for(func() -> bool: return _timeline.phase == Timeline.Phase.VICTORY, 100, "The active guardian resolves to Victory"):
		return false
	await _snap(result_capture)
	return true


func _enter(level: Resource, hero_id: StringName, first: StringName, second: StringName) -> bool:
	if not await _press("Play") or not await _press(String(hero_id).capitalize()):
		return false
	if _app.get("service").selected_character_id() != hero_id and not await _press("HeroAction"):
		return false
	if not await _press("Continue"):
		return false
	if not await _press("WhisperingGrove" if level.id == Grove.id else "CrystalCaverns"):
		return false
	_requested_seed = _choose_seed(level, first, second)
	_aid("Stage %s uses event seed %d. Active survival jumps to the seeded windows. Ordinary spawns are deferred at the checkpoints." % [level.id, _requested_seed])
	return _check(_requested_seed > 0, "A real stage pool supplies the requested event sequence") \
		and await _press("StartAdventure") and _bind(level.id, hero_id)


func _choose_seed(level: Resource, first: StringName, second: StringName) -> int:
	for seed_value in range(1, 800):
		var plan := Schedule.new(level.event_pool, level.id, level.survival_duration, seed_value)
		var event := plan.pick(plan.due_at())
		if event == null or event.id != first:
			continue
		plan.finish_opportunity(event)
		event = plan.pick(plan.due_at())
		if event != null and event.id == second:
			return seed_value
	return 0


func _set_seed_on_entry(node: Node) -> void:
	if node is Arena and _requested_seed != 0:
		node.set("event_seed", _requested_seed)
		node.set("upgrade_seed", 12)


func _bind(stage: StringName, hero_id: StringName) -> bool:
	_arena = _app.get("_screen") as Arena
	if not _check(_arena != null and _arena.definition.id == stage, "The selected stage enters the shared arena"):
		return false
	_hero = _arena.get_node("%Player") as Player
	_timeline = _arena.get_node("%RunTimeline") as Timeline
	_events = _arena.get_node_or_null("World/EventDirector") as EventDirector
	return _check(_hero.definition.id == hero_id and _events != null, "The selected hero enters with the event director")


func _find(expected: StringName) -> bool:
	var plan: Schedule = _events.get("_schedule")
	if not _check(plan.has_opportunity(), "The seeded run has a remaining event window"):
		return false
	var due := plan.due_at()
	_hero.global_position = Vector2(0, 55)
	_advance(due + 0.01)
	var spawner: Node = _arena.get_node("%WaveSpawner")
	spawner.call("clear_enemies")
	spawner.set("_time_until_spawn", 90.0)
	return await _wait_for(func() -> bool:
		var active: Resource = _events.get("_current")
		return active != null and active.id == expected, 460, "The stage places %s at a valid site" % expected)


func _approach() -> bool:
	var marker: Node2D = _events.get("_marker")
	if not _check(is_instance_valid(marker) and not paused and not _usable(_button("Interact")),
			"An out-of-range discovery can be ignored without pausing or activating"):
		return false
	var distance_before := _hero.global_position.distance_to(marker.global_position)
	var prompt: Button
	for index in 175:
		if not is_instance_valid(marker):
			break
		prompt = _button("Interact")
		if _usable(prompt):
			break
		_set_direction(_hero.global_position.direction_to(marker.global_position))
		await physics_frame
	_set_direction(Vector2.ZERO)
	await _ticks(3)
	return _check(_usable(_button("Interact")) and not paused
		and _hero.global_position.distance_to(marker.global_position) < distance_before,
		"Actual movement reaches the discovery and reveals an explicit prompt")


func _advance(seconds: float) -> void:
	_timeline.advance(maxf(0.0, seconds - _timeline.elapsed))


func _set_direction(direction: Vector2) -> void:
	var strengths := [maxf(-direction.x, 0.0), maxf(direction.x, 0.0),
		maxf(-direction.y, 0.0), maxf(direction.y, 0.0)]
	for index in DIRECTIONS.size():
		if strengths[index] > 0.05:
			Input.action_press(DIRECTIONS[index], strengths[index])
		else:
			Input.action_release(DIRECTIONS[index])


func _button(name: String) -> Button:
	var screen: Node = _app.get("_screen")
	return screen.find_child(name, true, false) as Button if screen != null else null


func _usable(button: Button) -> bool:
	return is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled


func _click(button: Button) -> bool:
	if not _usable(button):
		return false
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	return true


func _press(name: String) -> bool:
	var button := _button(name)
	if not _check(_usable(button), "Usable action: %s" % name):
		return false
	if name == "Interact":
		_click(button)
	else:
		button.pressed.emit()
	await _ticks(8)
	return true


func _touch_interact() -> bool:
	var button := _button("Interact")
	if not _check(_usable(button), "The cache has a touchable context action"):
		return false
	var stick := _arena.get_node("%MovementStick")
	var previous_position := _hero.global_position
	var point := root.get_final_transform() * button.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		if not _check(stick.get("_finger") == -1, "A contextual touch never claims the movement stick"):
			return false
	await _ticks(8)
	return _check(_hero.global_position.is_equal_approx(previous_position) and _events.completed == 2,
		"A real synthetic touch activates the cache exactly once without moving the hero")


func _choose(picker: Control, id := &"") -> bool:
	var offered: Array = picker.get("_offered_ids")
	var slot := 0 if id.is_empty() else offered.find(id)
	if not _check(slot >= 0 and slot < offered.size(), "The expected choice is offered"):
		return false
	var button := picker.get_node_or_null("%%Choice%d" % (slot + 1)) as Button
	if not _check(_click(button), "The offered card accepts rendered-window input"):
		return false
	await _ticks(8)
	return true


func _resize(size: Vector2i) -> void:
	if _folder.is_empty():
		return
	if _resize_during_run:
		root.size = size
		await _ticks(8)
		_check(root.size == size, "The desktop window renders at %s" % size)
	print("M12 viewport window %s logical %s" % [root.size, root.get_visible_rect().size])


func _wait_for(condition: Callable, frames: int, label: String, choose_level_ups := false) -> bool:
	for index in frames:
		if choose_level_ups:
			var upgrade := _arena.get_node("%UpgradePicker") as Control
			if upgrade.visible and not await _choose(upgrade):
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
	var frame := root.get_texture().get_image()
	_check(frame != null and frame.save_png(_folder.path_join(name + ".png")) == OK, "Rendered %s" % name)


func _aid(description: String) -> void:
	print("M12 QA aid: %s" % description)


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("M12 check failed: %s" % label)
	return condition
