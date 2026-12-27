extends Node2D
## Owns the stage's hazard positions, active clocks, and simultaneous pulse limit.

signal layout_changed

const HazardDefinition = preload("res://data/definitions/hazard_definition.gd")
const TimedHazard = preload("res://features/levels/hazards/timed_hazard.gd")
const Player = preload("res://features/player/player.gd")

const EDGE_MARGIN := 4.0
const SPAWN_MARGIN := 28.0
const BETWEEN_WARNINGS := 16.0
const WORLD_LAYER := 1

var _definitions: Array[HazardDefinition] = []
var _hazards: Array[TimedHazard] = []
var _player: Player
var _spawn_position := Vector2.ZERO
var _safe_bounds := Rect2()
var _pulse_limit := 2
var _random := RandomNumberGenerator.new()
var _layout_pending := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_physics_process(false)


func start(player: Player, definitions: Array, safe_bounds: Rect2, seed_value: int = 0,
		max_active_pulses: int = 2) -> void:
	stop()
	if not is_instance_valid(player) or not player.is_node_ready() or not player.health.is_alive():
		return
	_pulse_limit = maxi(0, max_active_pulses)
	if _pulse_limit == 0:
		return
	for entry in definitions:
		var config := entry as HazardDefinition
		if config != null and config.is_usable():
			_definitions.append(config)
	if _definitions.is_empty():
		return
	_player = player
	_spawn_position = player.global_position
	_safe_bounds = safe_bounds
	if seed_value == 0:
		_random.randomize()
	else:
		_random.seed = seed_value
	_player.health.depleted.connect(stop)
	_queue_layout()


func set_safe_bounds(bounds: Rect2) -> void:
	if _safe_bounds.is_equal_approx(bounds):
		return
	_safe_bounds = bounds
	if is_instance_valid(_player):
		_queue_layout()


func stop() -> void:
	set_physics_process(false)
	_layout_pending = false
	_clear_layout()
	if is_instance_valid(_player) and is_instance_valid(_player.health):
		if _player.health.depleted.is_connected(stop):
			_player.health.depleted.disconnect(stop)
	_player = null
	_definitions.clear()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player) or not _player.health.is_alive():
		stop()
		return
	if _layout_pending:
		_layout_pending = false
		_rebuild_layout()
		return
	var occupied := 0
	var first := Vector3.ZERO
	var second := Vector3.ZERO
	for hazard in _hazards:
		occupied += int(hazard.occupies_pulse_slot())
	for hazard in _hazards:
		var was_occupied := hazard.occupies_pulse_slot()
		hazard.advance(delta, occupied < _pulse_limit, _player, _random)
		if _player == null:
			return
		occupied += int(hazard.occupies_pulse_slot()) - int(was_occupied)
		if hazard.warning_contact().is_finite():
			var center := hazard.global_position
			var circle := Vector3(center.x, center.y, hazard.definition.radius)
			if first.z == 0.0:
				first = circle
			else:
				second = circle
	_player.show_hazard_contact(first, second)


func _queue_layout() -> void:
	_clear_layout()
	_layout_pending = true
	set_physics_process(true)


func _rebuild_layout() -> void:
	for config in _definitions:
		var area := _safe_bounds.grow(-config.radius - EDGE_MARGIN)
		if not area.has_area():
			continue
		for fraction in config.placements:
			if not Rect2(0, 0, 1, 1).grow(0.00001).has_point(fraction):
				continue
			var spot := area.position + fraction * area.size
			if _is_safe_position(spot, config.radius):
				_place_hazard(config, spot)
	set_physics_process(not _hazards.is_empty())
	layout_changed.emit()


func _is_safe_position(spot: Vector2, radius: float) -> bool:
	var spawn_clearance := radius + SPAWN_MARGIN
	if spot.distance_squared_to(_spawn_position) < spawn_clearance * spawn_clearance:
		return false
	for hazard in _hazards:
		var clearance := radius + hazard.definition.radius + BETWEEN_WARNINGS
		if hazard.global_position.distance_squared_to(spot) < clearance * clearance:
			return false
	var footprint := CircleShape2D.new()
	footprint.radius = radius + 2.5
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = footprint
	query.transform = Transform2D(0.0, spot)
	query.collision_mask = WORLD_LAYER
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func _place_hazard(config: HazardDefinition, spot: Vector2) -> void:
	var scene := config.hazard_scene.instantiate()
	var hazard := scene as TimedHazard
	if hazard == null:
		scene.free()
		return
	hazard.configure(config, _random.randf_range(config.minimum_interval, config.maximum_interval))
	hazard.position = to_local(spot)
	add_child(hazard)
	_hazards.append(hazard)


func _clear_layout() -> void:
	if is_instance_valid(_player):
		_player.show_hazard_contact(Vector3.ZERO, Vector3.ZERO)
	for hazard in _hazards:
		remove_child(hazard)
		hazard.queue_free()
	_hazards.clear()
