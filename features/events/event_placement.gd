extends RefCounted
## Bounded, terrain-aware discovery placement inside the visible interaction band.

const TimedHazard = preload("res://features/levels/hazards/timed_hazard.gd")
const WORLD_LAYER := 1
const ENEMY_LAYER := 4
const OBJECT_CLEARANCE := 42.0
const WALK_RADIUS := 16.0
const SPAWN_NEAR := 140.0
const SPAWN_FAR := 350.0
const FALLBACK_DISTANCE := 112.0

var _shape := CircleShape2D.new()
var _query := PhysicsShapeQueryParameters2D.new()


func visible_sites(bounds: Rect2) -> Rect2:
	return bounds.grow(-OBJECT_CLEARANCE)


func find_site(hero: Node2D, bounds: Rect2, occupied: Array[Vector2], hazards: Array[TimedHazard],
		random: RandomNumberGenerator) -> Vector2:
	var visible := visible_sites(bounds)
	if not visible.has_area():
		return Vector2.INF
	var start := hero.global_position
	for attempt in 12:
		var offset := Vector2.from_angle(random.randf_range(0.0, TAU)) * random.randf_range(SPAWN_NEAR, SPAWN_FAR)
		var point := start + offset
		if is_valid_site(hero, visible, occupied, hazards, point):
			return point
	# A compact viewport can use a nearer, still deliberate detour on a clear ray.
	var angle := random.randf_range(0.0, TAU)
	for index in 8:
		var point := start + Vector2.from_angle(angle + TAU * index / 8.0) * FALLBACK_DISTANCE
		if is_valid_site(hero, visible, occupied, hazards, point):
			return point
	return Vector2.INF


func is_valid_site(hero: Node2D, visible: Rect2, occupied: Array[Vector2], hazards: Array[TimedHazard],
		point: Vector2) -> bool:
	if not visible.has_point(point):
		return false
	for other in occupied:
		if point.distance_squared_to(other) < 66.0 * 66.0:
			return false
	if not has_hazard_clearance(point, hazards):
		return false

	var space := hero.get_world_2d().direct_space_state
	_shape.radius = 27.0
	_query.shape = _shape
	_query.collision_mask = WORLD_LAYER | ENEMY_LAYER
	_query.transform = Transform2D(0.0, point)
	_query.motion = Vector2.ZERO
	if not space.intersect_shape(_query, 1).is_empty():
		return false
	return has_clear_route(hero, point)


func has_hazard_clearance(point: Vector2, hazards: Array[TimedHazard]) -> bool:
	for hazard in hazards:
		var clearance := hazard.definition.radius + 20.0
		if point.distance_squared_to(hazard.global_position) < clearance * clearance:
			return false
	return true


func has_clear_route(hero: Node2D, point: Vector2) -> bool:
	_shape.radius = WALK_RADIUS
	_query.shape = _shape
	_query.collision_mask = WORLD_LAYER
	_query.transform = Transform2D(0.0, hero.global_position)
	_query.motion = point - hero.global_position
	var clear := hero.get_world_2d().direct_space_state.cast_motion(_query)
	return clear.size() == 2 and clear[0] >= 0.999
