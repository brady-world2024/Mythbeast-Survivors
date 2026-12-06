extends SceneTree

const TRIAL_PATH := "res://features/events/echo_trial.gd"
const Player = preload("res://features/player/player.gd")
const EnemyActor = preload("res://features/enemies/enemy_actor.gd")
const WaveSpawner = preload("res://features/enemies/wave_spawner.gd")
const WaveDefinition = preload("res://data/definitions/wave_definition.gd")
const EliteEncounter = preload("res://data/definitions/elite_encounter_definition.gd")
const SpawnEntry = preload("res://data/definitions/enemy_spawn_entry.gd")
const PLAYER := preload("res://features/player/player.tscn")
const EMERALD := preload("res://data/elites/emerald_slime.tres")
const SENTINEL := preload("res://data/elites/prismatic_sentinel.tres")
const HARD := preload("res://data/progression/hard.tres")
const BOUNDS := Rect2(-270, -480, 540, 960)

var _trial_script: Script
var _fixture: Node2D
var _spawner: WaveSpawner
var _hero: Player
var _wave: WaveDefinition
var _trial: RefCounted
var _event_random := RandomNumberGenerator.new()
var _spawned: Array[EnemyActor] = []
var _resolutions: Array[bool] = []
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if _check(ResourceLoader.exists(TRIAL_PATH), "Trial of Echoes has a run-local controller"):
		_trial_script = load(TRIAL_PATH)
		await _check_success_under_cap()
		await _check_reserved_slot()
		await _check_timeout()
		await _check_pause_and_cancellation()
		await _check_player_death()
		await _check_unsafe_spawn()
		await _check_blocked_paths()
	print("Echo trial smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _setup_fixture(difficulty: Resource = null) -> void:
	_fixture = Node2D.new()
	root.add_child(_fixture)
	var camera := Camera2D.new()
	_fixture.add_child(camera)
	camera.make_current()
	_hero = PLAYER.instantiate() as Player
	_fixture.add_child(_hero)
	_hero.basic_attack.set_physics_process(false)
	_spawner = WaveSpawner.new()
	_fixture.add_child(_spawner)
	_spawner.difficulty = difficulty
	_spawner.spawn_seed = 13
	var first := EliteEncounter.new()
	first.at_seconds = 0.0
	first.variant = EMERALD
	var encounters: Array[EliteEncounter] = [first]
	_spawner.configure_elites(encounters, 1)
	_wave = WaveDefinition.new()
	_wave.max_active = 1
	_spawner.use_wave(_wave)
	_spawner.start(_hero, _fixture, BOUNDS)
	_spawner.spawned.connect(_spawned.append)
	_event_random.seed = 17
	_trial = _trial_script.new()
	_trial.connect("resolved", _resolutions.append)
	await physics_frame


func _tear_down() -> void:
	_trial.call("cancel")
	_trial = null
	_fixture.queue_free()
	_resolutions.clear()
	_spawned.clear()
	await process_frame


func _check_success_under_cap() -> void:
	await _setup_fixture(HARD)
	_spawner.advance_elites(0.0)
	if not _check(_spawned.size() == 1 and _spawned[0].elite == EMERALD
			and _spawned[0].get("grants_elite_chest") == true, "A scheduled elite retains the ordinary chest policy"):
		await _tear_down()
		return
	var incumbent := _spawned[0]
	var clear_of_hud := Rect2(-170.0, -100.0, 340.0, 360.0)
	_trial.set("spawn_bounds", clear_of_hud)
	_check(_accept(SENTINEL) and not _accept(EMERALD),
		"Only one trial can be accepted at a time")
	_trial.call("advance", 1.0)
	_check(_spawner.active_count() == 1 and _spawned.size() == 1 and _resolutions.is_empty(),
		"The trial waits while a living elite occupies the shared capacity")
	incumbent.health.damage(incumbent.health.current)
	await physics_frame
	_trial.call("advance", 0.25)
	if not _check(_spawned.size() == 2 and _spawner.active_count() == 1,
			"Freeing the reserved slot permits exactly one trial opponent"):
		await _tear_down()
		return
	var opponent := _spawned[1]
	_check(opponent.elite == SENTINEL and opponent.get("grants_elite_chest") == false
		and opponent.xp_reward() == 36 and opponent.health.maximum == 266,
		"The trial retains actual Hard-scaled combat and XP while suppressing its ordinary chest")
	_check(clear_of_hud.grow(-SENTINEL.clearance_radius).has_point(opponent.global_position)
		and opponent.global_position.distance_to(_hero.global_position) >= _spawner.minimum_spawn_distance,
		"The opponent spawns within the HUD-safe bounds at a safe distance from the hero")
	_check(is_equal_approx(float(_trial.get("remaining")), 25.0), "Combat starts with a full 25-second timer")
	opponent.health.damage(opponent.health.maximum)
	opponent.health.damage(opponent.health.maximum)
	_trial.call("advance", 30.0)
	_check(_resolutions == [true] and not _trial.call("is_active"),
		"A real defeat reports exactly one trial success")
	await _tear_down()


func _check_reserved_slot() -> void:
	await _setup_fixture()
	var entry := SpawnEntry.new()
	entry.enemy_scene = EMERALD.enemy_scene
	_wave.entries.append(entry)
	_accept(EMERALD)
	_spawner.set("_time_until_spawn", 0.0)
	await physics_frame
	await physics_frame
	_check(_spawner.active_count() == 0, "Regular enemies honor the accepted trial's reserved wave slot")
	_trial.call("cancel")
	_spawner.set("_time_until_spawn", 0.0)
	await physics_frame
	await physics_frame
	_check(_spawner.active_count() == 1 and _spawned[0].elite == null,
		"Cancelling a warning returns the reserved slot to the ordinary wave")
	await _tear_down()


func _check_timeout() -> void:
	await _setup_fixture()
	_check(_accept(SENTINEL), "The available trial enters a warning phase")
	_trial.call("advance", 1.0)
	if not _check(_spawned.size() == 1, "The warning leads into real combat"):
		await _tear_down()
		return
	var opponent := _spawned[0]
	opponent.global_position = Vector2(200.0, 0.0)
	var shots := opponent.projectile_parent
	for frame in 75:
		if shots.get_child_count() > 0:
			break
		await physics_frame
	_check(shots.get_child_count() == 1 and shots.get_child(0).is_in_group(&"enemy_projectiles"),
		"A ranged trial opponent uses the trial's world-space projectile holder")
	var defeats: Array[bool] = []
	opponent.health.depleted.connect(func() -> void: defeats.append(true))
	_trial.call("advance", 24.5)
	_check(opponent.health.is_alive() and _resolutions.is_empty(), "The opponent remains active before the deadline")
	_trial.call("advance", 0.5)
	_trial.call("advance", 40.0)
	_check(_resolutions == [false] and opponent.is_queued_for_deletion() and defeats.is_empty(),
		"Timeout dismisses the opponent without emitting a combat defeat")
	_check(shots.is_queued_for_deletion() and not shots.visible and not shots.can_process(),
		"Trial timeout disarms and removes its outstanding projectiles")
	await _tear_down()


func _check_pause_and_cancellation() -> void:
	await _setup_fixture()
	paused = true
	_check(_accept(EMERALD), "The paused confirmation can reserve a trial")
	_trial.call("advance", 5.0)
	_check(_spawned.is_empty(), "A paused accepted trial cannot spawn or spend warning time")
	paused = false
	_trial.call("advance", 0.5)
	_check(_spawned.is_empty(), "The warning resumes at its original elapsed time")
	_trial.call("advance", 0.5)
	if not _check(_spawned.size() == 1, "The warning completes during active play"):
		await _tear_down()
		return
	var opponent := _spawned[0]
	paused = true
	_trial.call("advance", 30.0)
	_check(_trial.call("is_active") and is_equal_approx(float(_trial.get("remaining")), 25.0),
		"Pausing freezes the active combat deadline")
	paused = false
	_trial.call("cancel")
	_trial.call("cancel")
	_check(not _trial.call("is_active") and _resolutions.is_empty() and opponent.is_queued_for_deletion(),
		"Terminal cancellation is idempotent and grants no reward")
	await _tear_down()


func _check_player_death() -> void:
	await _setup_fixture()
	_accept(EMERALD)
	_trial.call("advance", 1.0)
	if _check(_spawned.size() == 1, "Death fixture starts an accepted trial"):
		var opponent := _spawned[0]
		_hero.health.damage(_hero.health.maximum)
		_trial.call("advance", 0.1)
		_check(not _trial.call("is_active") and _resolutions == [false] and opponent.is_queued_for_deletion(),
			"Player death ends combat without awarding a successful trial")
	await _tear_down()


func _check_unsafe_spawn() -> void:
	await _setup_fixture()
	_spawner.set_spawn_bounds(Rect2(-20, -20, 40, 40))
	_accept(SENTINEL)
	for attempt in 8:
		_trial.call("advance", 1.0)
	_check(_spawned.is_empty() and _resolutions == [false] and not _trial.call("is_active"),
		"Unsafe placement retries end without exceeding wave capacity or extending a run")
	await _tear_down()


func _check_blocked_paths() -> void:
	await _setup_fixture()
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var wall := StaticBody2D.new()
		var collision := CollisionShape2D.new()
		var footprint := RectangleShape2D.new()
		footprint.size = Vector2(180.0, 12.0) if direction.x == 0.0 else Vector2(12.0, 180.0)
		collision.shape = footprint
		wall.position = direction * 90.0
		wall.add_child(collision)
		_fixture.add_child(wall)
	await physics_frame
	_accept(EMERALD)
	for attempt in 8:
		_trial.call("advance", 1.0)
	_check(_spawned.is_empty() and _resolutions == [false],
		"Open spawn ground across solid walls is rejected without a walkable direct path")
	await _tear_down()


func _accept(variant: Resource) -> bool:
	return _trial.call("begin", _spawner, variant, _event_random)


func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(description)
	return condition
