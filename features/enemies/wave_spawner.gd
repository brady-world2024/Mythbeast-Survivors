extends Node2D
## Places weighted wave enemies within the current arena and its live cap.

const EliteVariantDefinition = preload("res://data/definitions/elite_variant_definition.gd")
const EliteEncounterDefinition = preload("res://data/definitions/elite_encounter_definition.gd")
const EnemyActor = preload("res://features/enemies/enemy_actor.gd")
const Player = preload("res://features/player/player.gd")
const WaveDefinition = preload("res://data/definitions/wave_definition.gd")
const DifficultyDefinition = preload("res://data/definitions/difficulty_definition.gd")

signal spawned(enemy: EnemyActor)

const PLACEMENT_ATTEMPTS := 16
const LOCAL_ATTEMPTS := 12
const VIEW_SPAWN_MARGIN := 96.0
const ELITE_RETRY_INTERVAL := 0.25
const SPAWN_COLLISION_MASK := 1 | 2 | 4 # World, Player, and Enemy.

var spawn_interval: float = 1.8
var max_active: int = 12
@export_range(40.0, 400.0, 1.0) var minimum_spawn_distance: float = 135.0
@export var spawn_seed: int = 0
var difficulty: DifficultyDefinition

var _wave: WaveDefinition
var _player: Player
var _entities: Node2D
var _spawn_bounds := Rect2()
var _time_until_spawn := 0.0
var _random := RandomNumberGenerator.new()
var _active: Array[EnemyActor] = []
var _clearance := CircleShape2D.new()
var _query := PhysicsShapeQueryParameters2D.new()
var _elite_schedule: Array[EliteEncounterDefinition] = []
var _elite_limit := 0
var _elite_index := 0
var _elite_retry_at := 0.0
var _reserve_elite_slot := false


func _ready() -> void:
	_query.shape = _clearance
	_query.collision_mask = SPAWN_COLLISION_MASK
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
		if _spawn(encounter.variant.enemy_scene, encounter.variant.clearance_radius, encounter.variant):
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
	if spawn_seed == 0:
		_random.randomize()
	else:
		_random.seed = spawn_seed
	set_physics_process(_wave != null)


func set_spawn_bounds(bounds: Rect2) -> void:
	_spawn_bounds = bounds


func stop() -> void:
	set_physics_process(false)


func is_spawning() -> bool:
	return is_physics_processing()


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
	if active_count() >= max_active - int(_reserve_elite_slot):
		return

	var entry := _wave.pick_entry(_random)
	if entry == null:
		return
	_spawn(entry.enemy_scene, entry.clearance_radius)


func _spawn(scene: PackedScene, clearance: float, elite: EliteVariantDefinition = null) -> bool:
	var position_in_world := _find_spawn_position(clearance)
	if not position_in_world.is_finite():
		return false
	var instance := scene.instantiate()
	var enemy := instance as EnemyActor
	if enemy == null:
		instance.free()
		push_error("Enemy scenes must use EnemyActor.")
		return false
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
	enemy.configure_spawn(hp_scale, speed_scale, damage_scale)
	_entities.add_child(enemy)
	_active.append(enemy)
	spawned.emit(enemy)
	return true


func _find_spawn_position(clearance_radius: float) -> Vector2:
	var radius := maxf(1.0, clearance_radius)
	if _spawn_bounds.size.x <= radius * 2.0 or _spawn_bounds.size.y <= radius * 2.0:
		return Vector2.INF
	var bounds := _spawn_bounds.grow(-radius)
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	var nearby := bounds.intersection(view.grow(VIEW_SPAWN_MARGIN))
	var visible_footprint := view.grow(radius)
	var seek_offscreen := nearby.has_area() and not visible_footprint.encloses(nearby)
	var valid_visible_fallback := Vector2.INF
	var space := get_world_2d().direct_space_state
	var minimum_distance_squared := minimum_spawn_distance * minimum_spawn_distance
	_clearance.radius = radius

	for attempt in PLACEMENT_ATTEMPTS:
		var search := nearby if nearby.has_area() and attempt < LOCAL_ATTEMPTS else bounds
		var candidate := Vector2(
			_random.randf_range(search.position.x, search.end.x),
			_random.randf_range(search.position.y, search.end.y)
		)
		if _player.global_position.distance_squared_to(candidate) < minimum_distance_squared:
			continue
		_query.transform = Transform2D(0.0, candidate)
		if not space.intersect_shape(_query, 1).is_empty():
			continue
		if not seek_offscreen or not visible_footprint.has_point(candidate):
			return candidate
		if not valid_visible_fallback.is_finite():
			valid_visible_fallback = candidate
	return valid_visible_fallback
