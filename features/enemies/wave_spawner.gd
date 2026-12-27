extends Node2D
## Places weighted wave enemies within the current arena and its live cap.

const EliteVariantDefinition = preload("res://data/definitions/elite_variant_definition.gd")
const EliteEncounterDefinition = preload("res://data/definitions/elite_encounter_definition.gd")
const EnemyActor = preload("res://features/enemies/enemy_actor.gd")
const Player = preload("res://features/player/player.gd")
const WaveDefinition = preload("res://data/definitions/wave_definition.gd")
const DifficultyDefinition = preload("res://data/definitions/difficulty_definition.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const Geometry = preload("res://features/combat/silhouette/silhouette_geometry.gd")

signal spawned(enemy: EnemyActor)

const PLACEMENT_ATTEMPTS := 16
const LOCAL_ATTEMPTS := 12
const VIEW_SPAWN_MARGIN := 96.0
const ELITE_RETRY_INTERVAL := 0.25
const SPAWN_COLLISION_MASK := 1 | 2 | 4 # World, Player, and Enemy.
const TRIAL_SPAWN_DISTANCE := 300.0
const TRIAL_EDGE_PADDING := 8.0

var spawn_interval: float = 1.8
var max_active: int = 12
@export_range(40.0, 400.0, 1.0) var minimum_spawn_distance: float = 135.0
@export var spawn_seed: int = 0
var difficulty: DifficultyDefinition
var play_area: Control

var _wave: WaveDefinition
var _player: Player
var _entities: Node2D
var _spawn_bounds := Rect2()
var _time_until_spawn := 0.0
var _random := RandomNumberGenerator.new()
var _placement_random := RandomNumberGenerator.new()
var _active: Array[EnemyActor] = []
var _clearance := CircleShape2D.new()
var _query := PhysicsShapeQueryParameters2D.new()
var _trial_path := PhysicsShapeQueryParameters2D.new()
var _elite_schedule: Array[EliteEncounterDefinition] = []
var _elite_limit := 0
var _elite_index := 0
var _elite_retry_at := 0.0
var _reserve_elite_slot := false
var _reserve_trial_slot := false


func _ready() -> void:
	_query.shape = _clearance
	_query.collision_mask = SPAWN_COLLISION_MASK
	var walking_footprint := CircleShape2D.new()
	walking_footprint.radius = 16.0
	_trial_path.shape = walking_footprint
	_trial_path.collision_mask = 1 # World solids only.
	set_physics_process(false)


func use_wave(wave: WaveDefinition) -> void:
	if wave == _wave:
		return
	_wave = wave
	if _wave == null:
		stop()
		return
	spawn_interval = _wave.spawn_interval * (difficulty.spawn_interval_multiplier if difficulty != null else 1.0)
	max_active = _wave.max_active
	_time_until_spawn = minf(_time_until_spawn, spawn_interval)


func configure_elites(encounters: Array[EliteEncounterDefinition], capacity: int) -> void:
	_elite_limit = capacity
	for encounter in encounters:
		if encounter != null and encounter.variant != null and encounter.variant.enemy_scene != null:
			_elite_schedule.append(encounter)
	_elite_schedule.sort_custom(func(a: EliteEncounterDefinition, b: EliteEncounterDefinition) -> bool:
		return a.at_seconds < b.at_seconds)


func advance_elites(elapsed: float) -> void:
	_reserve_elite_slot = false
	if not is_spawning() or _elite_limit <= 0 or not is_instance_valid(_player) or not _player.health.is_alive():
		return
	while _elite_index < _elite_schedule.size():
		var encounter := _elite_schedule[_elite_index]
		if elapsed > encounter.at_seconds + encounter.deferral_seconds:
			_elite_index += 1
			continue
		if elapsed < encounter.at_seconds:
			return
		var active := active_count()
		if _count_elites() >= _elite_limit:
			return
		_reserve_elite_slot = true
		if active >= max_active or elapsed < _elite_retry_at:
			return
		_elite_retry_at = elapsed + ELITE_RETRY_INTERVAL
		var position_in_world := _find_spawn_position(encounter.variant.clearance_radius)
		if _spawn(encounter.variant.enemy_scene, position_in_world, encounter.variant) != null:
			_elite_index += 1
			_reserve_elite_slot = false
		return


func _count_elites() -> int:
	var count := 0
	for enemy in _active:
		if enemy.elite != null:
			count += 1
	return count


func clear_elites() -> void:
	for index in range(_active.size() - 1, -1, -1):
		var enemy := _active[index]
		if is_instance_valid(enemy) and enemy.elite != null:
			enemy.dismiss()
			_active.remove_at(index)


func start(player: Player, entities: Node2D, spawn_bounds: Rect2) -> void:
	_player = player
	_entities = entities
	set_spawn_bounds(spawn_bounds)
	_time_until_spawn = 0.0
	seed_spawns(spawn_seed)
	set_physics_process(_wave != null)


func seed_spawns(value: int) -> void:
	if value == 0:
		_random.randomize()
	else:
		_random.seed = value
	# Different screens need different numbers of placement attempts. Keep wave rolls independent.
	_placement_random.seed = hash(["placement", _random.seed])


func set_spawn_bounds(bounds: Rect2) -> void:
	_spawn_bounds = bounds


func stop() -> void:
	_reserve_trial_slot = false
	set_physics_process(false)


func is_spawning() -> bool:
	return is_physics_processing()


func encounter_is_live() -> bool:
	return is_spawning() and is_instance_valid(_entities) and is_instance_valid(_player) \
		and is_instance_valid(_player.health) and _player.health.is_alive()


func reserve_trial_slot(reserved: bool) -> void:
	_reserve_trial_slot = reserved


func spawn_trial_elite(variant: EliteVariantDefinition, random: RandomNumberGenerator,
		safe_bounds := Rect2()) -> EnemyActor:
	if variant == null or variant.enemy_scene == null or not encounter_is_live() \
		or not can_process() or active_count() >= max_active \
		or _count_elites() >= _elite_limit:
		return null
	var position_in_world := _find_trial_position(variant.clearance_radius, random, safe_bounds)
	return _spawn(variant.enemy_scene, position_in_world, variant, false)


func active_count() -> int:
	for index in range(_active.size() - 1, -1, -1):
		var enemy := _active[index]
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.health.is_alive():
			_active.remove_at(index)
	return _active.size()


func clear_enemies() -> void:
	for enemy in _active:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			enemy.dismiss()
	_active.clear()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player) or not _player.health.is_alive() or not is_instance_valid(_entities):
		stop()
		return

	_time_until_spawn -= delta
	if _time_until_spawn > 0.0:
		return
	_time_until_spawn = maxf(0.05, spawn_interval)
	if active_count() >= max_active - int(_reserve_elite_slot or _reserve_trial_slot):
		return

	var entry := _wave.pick_entry(_random)
	if entry == null:
		return
	if _spawn(entry.enemy_scene, _find_spawn_position(entry.clearance_radius)) == null:
		_time_until_spawn = minf(_time_until_spawn, ELITE_RETRY_INTERVAL)


func _spawn(scene: PackedScene, position_in_world: Vector2, elite: EliteVariantDefinition = null,
		grants_elite_chest: bool = true) -> EnemyActor:
	if not position_in_world.is_finite():
		return null
	var instance := scene.instantiate()
	var enemy := instance as EnemyActor
	if enemy == null:
		instance.free()
		push_error("Enemy scenes must use EnemyActor.")
		return null
	enemy.position = _entities.to_local(position_in_world)
	enemy.target = _player
	var hp_scale := difficulty.enemy_hp_multiplier if difficulty != null else 1.0
	var speed_scale := difficulty.enemy_speed_multiplier if difficulty != null else 1.0
	var damage_scale := difficulty.enemy_damage_multiplier if difficulty != null else 1.0
	if elite == null:
		hp_scale *= _wave.health_multiplier
		speed_scale *= _wave.speed_multiplier
		damage_scale *= _wave.damage_multiplier
	else:
		enemy.configure_elite(elite)
		enemy.grants_elite_chest = grants_elite_chest
	enemy.configure_spawn(hp_scale, speed_scale, damage_scale)
	_entities.add_child(enemy)
	if _overlaps_spawn_body(enemy):
		enemy.dismiss()
		return null
	_active.append(enemy)
	spawned.emit(enemy)
	return enemy


func _overlaps_spawn_body(enemy: EnemyActor) -> bool:
	var proposed := Silhouette.pose(enemy)
	if proposed.is_empty():
		return true
	for actor: Node2D in get_tree().get_nodes_in_group(Silhouette.BODY_GROUP):
		if actor == enemy:
			continue
		var other := Silhouette.pose(actor)
		if not other.is_empty() and (proposed.bounds as Rect2).intersects(other.bounds) \
				and Geometry.intersects(proposed.mask, proposed.transform, other.mask, other.transform):
			return true
	return false


func _find_trial_position(clearance_radius: float, random: RandomNumberGenerator, safe_bounds: Rect2) -> Vector2:
	var radius := maxf(1.0, clearance_radius)
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var bounds := _spawn_bounds.intersection(view)
	if safe_bounds.has_area():
		bounds = bounds.intersection(safe_bounds)
	bounds = bounds.grow(-radius - TRIAL_EDGE_PADDING)
	if not bounds.has_area():
		return Vector2.INF
	var origin := _player.global_position
	var search := bounds.intersection(Rect2(origin - Vector2.ONE * TRIAL_SPAWN_DISTANCE,
		Vector2.ONE * TRIAL_SPAWN_DISTANCE * 2.0))
	if not search.has_area():
		return Vector2.INF
	var space := get_world_2d().direct_space_state
	_clearance.radius = radius
	_trial_path.transform = Transform2D(0.0, origin)
	var min_distance_squared := minimum_spawn_distance * minimum_spawn_distance
	var max_distance_squared := TRIAL_SPAWN_DISTANCE * TRIAL_SPAWN_DISTANCE
	for attempt in PLACEMENT_ATTEMPTS:
		var candidate := Vector2(random.randf_range(search.position.x, search.end.x),
			random.randf_range(search.position.y, search.end.y))
		var distance := origin.distance_squared_to(candidate)
		if distance < min_distance_squared or distance > max_distance_squared:
			continue
		_query.transform = Transform2D(0.0, candidate)
		if not space.intersect_shape(_query, 1).is_empty():
			continue
		_trial_path.motion = candidate - origin
		if space.cast_motion(_trial_path)[0] >= 0.999:
			return candidate
	return Vector2.INF


func _find_spawn_position(clearance_radius: float) -> Vector2:
	var radius := maxf(1.0, clearance_radius)
	if _spawn_bounds.size.x <= radius * 2.0 or _spawn_bounds.size.y <= radius * 2.0:
		return Vector2.INF
	var bounds := _spawn_bounds.grow(-radius)
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var nearby := bounds.intersection(view.grow(VIEW_SPAWN_MARGIN))
	var visible_footprint := view.grow(radius)
	var safe := get_canvas_transform().affine_inverse() * play_area.get_global_rect() if is_instance_valid(play_area) else view
	var seek_offscreen := nearby.has_area() and not visible_footprint.encloses(nearby)
	var hero := Silhouette.bounds(_player).expand(_player.global_position)
	var valid_visible_fallback := Vector2.INF
	var space := get_world_2d().direct_space_state
	var minimum_distance_squared := minimum_spawn_distance * minimum_spawn_distance
	_clearance.radius = radius

	for attempt in PLACEMENT_ATTEMPTS:
		var search := nearby if nearby.has_area() and attempt < LOCAL_ATTEMPTS else bounds
		var candidate := Vector2(
			_placement_random.randf_range(search.position.x, search.end.x),
			_placement_random.randf_range(search.position.y, search.end.y)
		)
		# A spawn measured only from the feet could touch a tall hero's head immediately.
		var nearest := candidate.clamp(hero.position, hero.end)
		if nearest.distance_squared_to(candidate) < minimum_distance_squared:
			continue
		# Keep the body above the feet clear of the HUD. Fully offscreen approaches are valid.
		if safe.has_area() and visible_footprint.has_point(candidate) and candidate.y < safe.position.y + radius * 2.0:
			continue
		_query.transform = Transform2D(0.0, candidate)
		if not space.intersect_shape(_query, 1).is_empty():
			continue
		if not seek_offscreen or not visible_footprint.has_point(candidate):
			return candidate
		if not valid_visible_fallback.is_finite():
			valid_visible_fallback = candidate
	return valid_visible_fallback
