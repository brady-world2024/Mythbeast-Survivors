extends RefCounted

const Health = preload("res://features/combat/health.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")


static func living_health(candidate: Node2D) -> Health:
	if not is_instance_valid(candidate) or candidate.is_queued_for_deletion():
		return null
	var health := candidate.get_node_or_null(^"Health") as Health
	return health if health != null and health.is_alive() else null


static func nearest(
	candidates: Array[Node],
	origin: Vector2,
	max_range: float,
	excluded: Array[Node2D] = [],
) -> Node2D:
	var best: Node2D
	var best_distance := max_range * max_range
	for candidate in candidates:
		var enemy := candidate as Node2D
		if enemy == null or excluded.has(enemy) or living_health(enemy) == null:
			continue
		var distance := origin.distance_squared_to(enemy.global_position)
		if distance <= best_distance:
			best = enemy
			best_distance = distance
	return best


static func densest(
	candidates: Array[Node], origin: Vector2, cast_range: float, impact_radius: float,
) -> Node2D:
	var enemies: Array[Node2D] = []
	for candidate in candidates:
		var enemy := candidate as Node2D
		if living_health(enemy) != null:
			enemies.append(enemy)
	var best: Node2D
	var best_count := 0
	var best_distance := INF
	var cast_range_squared := cast_range * cast_range
	var impact_radius_squared := impact_radius * impact_radius
	for enemy in enemies:
		var center := enemy.global_position
		var distance := origin.distance_squared_to(center)
		if distance > cast_range_squared:
			continue
		var count := 0
		for neighbor in enemies:
			if center.distance_squared_to(neighbor.global_position) <= impact_radius_squared:
				count += 1
		if count > best_count or (count == best_count and distance < best_distance):
			best = enemy
			best_count = count
			best_distance = distance
	return best


static func damage_area(candidates: Array[Node], origin: Vector2, radius: float, amount: int, source: Node = null) -> int:
	if radius <= 0.0 or amount <= 0:
		return 0
	var hits := 0
	for candidate in candidates:
		var enemy := candidate as Node2D
		var health := living_health(enemy)
		if health == null:
			continue
		var contact := Silhouette.circle_contact(enemy, origin, radius)
		if not contact.is_finite():
			continue
		var result := health.damage(amount, {
			"source": source, "category": &"area", "direction": origin.direction_to(enemy.global_position),
			"contact_confirmed": true, "position": contact,
		})
		hits += int(result.accepted)
	return hits
