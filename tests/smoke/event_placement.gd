extends SceneTree

const Placement = preload("res://features/events/event_placement.gd")
const Hazard = preload("res://features/levels/hazards/timed_hazard.gd")
const HazardDefinition = preload("res://data/definitions/hazard_definition.gd")
const HazardField = preload("res://features/levels/hazards/hazard_field.gd")
const Director = preload("res://features/events/event_director.gd")
const LevelDefinition = preload("res://data/definitions/level_definition.gd")
const EventPool = preload("res://data/definitions/event_pool.gd")
const EventDefinition = preload("res://data/definitions/event_definition.gd")
const Marker = preload("res://features/events/event_marker.gd")
const Player = preload("res://features/player/player.gd")
const PLAYER := preload("res://features/player/player.tscn")
const CACHE := preload("res://data/events/hidden_cache.tres")
const ALTAR := preload("res://data/events/risk_altar.tres")
const MITE := preload("res://data/elites/prismatic_mite.tres")
const RESONANCE := preload("res://data/hazards/resonance_crystals.tres")

const PLAY_AREA := Rect2(-240.0, -300.0, 480.0, 650.0)

var _world: Node2D
var _hero: Node2D
var _placement := Placement.new()
var _random := RandomNumberGenerator.new()
var _empty_sites: Array[Vector2] = []
var _empty_hazards: Array[Hazard] = []
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_world = Node2D.new()
	root.add_child(_world)
	_hero = Node2D.new()
	_world.add_child(_hero)
	await physics_frame
	_check_random_sites()
	await _check_obstacles()
	_world.queue_free()
	await process_frame
	await _check_discovery_lifetime()
	await _check_failed_and_late_sites()
	await _check_rebuilt_hazard()
	print("Event placement smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_random_sites() -> void:
	_random.seed = 73
	var first := _placement.find_site(_hero, PLAY_AREA, _empty_sites, _empty_hazards, _random)
	_check(PLAY_AREA.grow(-Placement.OBJECT_CLEARANCE).has_point(first)
		and first.length() >= Placement.SPAWN_NEAR and first.length() <= Placement.SPAWN_FAR,
		"An ordinary spawn is wholly inside the HUD-safe play area and far enough from the hero")
	_random.seed = 73
	_check(first == _placement.find_site(_hero, PLAY_AREA, _empty_sites, _empty_hazards, _random),
		"Repeating a placement seed reproduces the exact position")
	_random.seed = 74
	var different := _placement.find_site(_hero, PLAY_AREA, _empty_sites, _empty_hazards, _random)
	_check(different.is_finite() and first != different, "A different seed can vary a valid position")

	var compact := Rect2(-140.0, -140.0, 280.0, 280.0)
	var fallback_used := false
	for seed_value in range(1, 17):
		_random.seed = seed_value
		var fallback := _placement.find_site(_hero, compact, _empty_sites, _empty_hazards, _random)
		if fallback.is_finite():
			fallback_used = compact.grow(-Placement.OBJECT_CLEARANCE).has_point(fallback) \
				and is_equal_approx(fallback.length(), Placement.FALLBACK_DISTANCE)
			break
	_check(fallback_used, "A smaller viewport can use the documented reachable fallback distance")
	_check(not _placement.find_site(_hero, Rect2(-30, -30, 60, 60),
		_empty_sites, _empty_hazards, _random).is_finite(), "A viewport smaller than the placement margin safely skips the spawn")


func _check_obstacles() -> void:
	var wall := _body(Vector2(-98.0, 10.0), Vector2(16.0, 130.0), 1)
	var enemy := _body(Vector2(160.0, 0.0), Vector2(34.0, 34.0), 4)
	var config := HazardDefinition.new()
	var hazard := Hazard.new()
	hazard.configure(config, 30.0)
	hazard.position = Vector2(95.0, 197.0)
	_world.add_child(hazard)
	await physics_frame

	var visible := PLAY_AREA.grow(-Placement.OBJECT_CLEARANCE)
	_check(not _placement.is_valid_site(_hero, visible, _empty_sites, _empty_hazards, wall.position),
		"Solid world footprints exclude an overlapping discovery")
	_check(not _placement.is_valid_site(_hero, visible, _empty_sites, _empty_hazards, Vector2(-190.0, 0.0)),
		"Open terrain behind a solid barrier cannot be reached through a blocked line")
	_check(not _placement.is_valid_site(_hero, visible, _empty_sites, _empty_hazards, enemy.position),
		"An active enemy footprint excludes an overlapping discovery")
	var occupied: Array[Vector2] = [Vector2(5.0, -150.0)]
	_check(not _placement.is_valid_site(_hero, visible, occupied, _empty_hazards, Vector2(21.0, -176.0)),
		"An existing interactable or reserved position keeps the surrounding area clear")
	var hazards: Array[Hazard] = [hazard]
	_check(not _placement.is_valid_site(_hero, visible, _empty_sites, hazards, Vector2(95.0, 114.0)),
		"An idle crystal still excludes its future damage radius")
	_check(_placement.is_valid_site(_hero, visible, occupied, hazards, Vector2(42.0, 98.0)),
		"Terrain, actor, reserved-site and hazard checks preserve a reachable clear area")

	_random.seed = 73
	var found := _placement.find_site(_hero, PLAY_AREA, occupied, hazards, _random)
	_check(found.is_finite() and _placement.is_valid_site(_hero, visible, occupied, hazards, found),
		"The full search respects live obstacles and exclusions")
	wall.queue_free()
	enemy.queue_free()
	hazard.queue_free()
	await physics_frame
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var size := Vector2(170.0, 14.0) if direction.x == 0.0 else Vector2(14.0, 170.0)
		_body(direction * 86.0, size, 1)
	await physics_frame
	_check(not _placement.find_site(_hero, PLAY_AREA, _empty_sites, _empty_hazards, _random).is_finite(),
		"A sealed play area runs out of bounded placement attempts without allowing a blocked spawn")


func _check_discovery_lifetime() -> void:
	var director := await _director_for(CACHE, Vector2(40, 40), PLAY_AREA)
	var player := _world.get_node("Player") as Player
	var rewards: Array[StringName] = []
	director.reward_earned.connect(rewards.append)
	director.advance(0.1, 39.0)
	_check(director.spawned == 0, "No event appears ahead of its active-time window")
	paused = true
	director.advance(10.0, 40.0)
	_check(director.spawned == 0, "Events cannot spawn while gameplay is paused")
	paused = false
	director.advance(0.1, 40.0)
	var marker := _marker_at(director)
	if _check(marker != null and director.spawned == 1, "The due Hidden Cache becomes an actual world marker"):
		_check(director.reserve_interaction() == 0, "A distant marker cannot be activated")
		player.global_position = marker.global_position
		director.advance(0.1, 40.1)
		var first := director.reserve_interaction()
		_check(director.discovered == 1 and first > 0 and director.reserve_interaction() == 0,
			"Discovery and the range-gated ticket reject a concurrent interaction")
		director.release_interaction(first)
		var ticket := director.reserve_interaction()
		_check(ticket > 0 and ticket != first and not director.complete_interaction(first),
			"A stale confirmation cannot resolve the later reservation for the same marker")
		paused = true
		director.advance(30.0, 70.0)
		_check(ticket > 0 and director.kind_for_reservation(ticket) == EventDefinition.CACHE,
			"A reservation can be released and the next valid reservation survives a paused modal")
		_check(director.complete_interaction(ticket) and not director.complete_interaction(ticket)
			and rewards == [EventDefinition.CACHE] and director.completed == 1,
			"Consuming a Hidden Cache awards exactly one existing treasure opportunity")
		paused = false
	director.stop()
	_world.queue_free()
	await process_frame

	director = await _director_for(CACHE, Vector2(40, 40), PLAY_AREA)
	director.advance(0.1, 40.0)
	_check(_marker_at(director) != null, "A fresh run starts with its own event instance")
	director.advance(25.0, 65.0)
	_check(_marker_at(director) == null and director.reserve_interaction() == 0 and director.completed == 0,
		"An unclaimed event expires at its active lifetime without granting a reward")
	director.stop()
	_world.queue_free()
	await process_frame


func _check_failed_and_late_sites() -> void:
	var director := await _director_for(CACHE, Vector2(30, 65), Rect2(-30, -30, 60, 60))
	for second in range(30, 66):
		director.advance(1.0, float(second))
	_check(director.spawned == 0 and director.last_skip_reason in [&"no_safe_site", &"window_elapsed"],
		"An unplaceable opportunity logs a bounded skip without blocking Survival")
	_world.queue_free()
	await process_frame

	director = await _director_for(ALTAR, Vector2(146, 146), PLAY_AREA)
	director.advance(0.1, 146.0)
	_check(director.spawned == 0 and director.last_skip_reason == &"no_eligible_event",
		"Risk Altar is ineligible with fewer than 35 seconds before the guardian")
	director.stop()
	director.advance(1.0, 180.0)
	_check(_marker_at(director) == null and director.reserve_interaction() == 0,
		"The stopped director cannot produce an interaction at the Boss transition")
	_world.queue_free()
	await process_frame


func _check_rebuilt_hazard() -> void:
	var field := HazardField.new()
	var director := await _director_for(CACHE, Vector2(40, 40), PLAY_AREA, field)
	var player := _world.get_node("Player") as Player
	var hazard_config := RESONANCE.duplicate() as HazardDefinition
	hazard_config.placements.assign([Vector2(0.5, 0.5)])
	field.start(player, [hazard_config], Rect2(), 7)
	await physics_frame
	await physics_frame
	director.advance(0.1, 40.0)
	var marker := _marker_at(director)
	if _check(marker != null, "The discovery is visible before a hazard layout rebuild"):
		var old_position := marker.global_position
		field.set_safe_bounds(Rect2(old_position - Vector2(120, 120), Vector2(240, 240)))
		await physics_frame
		await physics_frame
		_check(field.get_child_count() == 1, "A rebuilt hazard disk reaches the original in-view marker")
		director.advance(0.1, 40.1)
		var clearance := hazard_config.radius + 20.0
		marker = _marker_at(director)
		_check(marker == null or marker.global_position.distance_squared_to(old_position) >= clearance * clearance,
			"Rebuilding hazards cannot leave an in-view discovery inside the new damage circle")
	director.stop()
	_world.queue_free()
	await process_frame


func _director_for(event: EventDefinition, window: Vector2, area: Rect2, field: HazardField = null) -> Director:
	_world = Node2D.new()
	root.add_child(_world)
	var player := PLAYER.instantiate() as Player
	_world.add_child(player)
	if field != null:
		_world.add_child(field)
	var director := Director.new()
	_world.add_child(director)
	var pool := EventPool.new()
	pool.entries.append(event)
	pool.weights[event.id] = 100
	pool.windows = [window]
	pool.trial_elite = MITE
	var level := LevelDefinition.new()
	level.id = &"crystal_caverns"
	level.world_id = &"caverns"
	level.event_pool = pool
	director.start(level, player, null, field, func() -> Rect2: return area,
		func() -> Array[Vector2]: return [], 31)
	await physics_frame
	return director


func _marker_at(director: Director) -> Marker:
	for child in director.get_children():
		if child is Marker:
			return child
	return null


func _body(at: Vector2, size: Vector2, layer: int) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	_world.add_child(body)
	return body


func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(description)
	return condition
